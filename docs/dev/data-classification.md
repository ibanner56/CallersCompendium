<!-- generated-by: packages/compendium_core/tool/generate_data_classification_doc.dart
     source: packages/compendium_core/lib/src/privacy/field_registry.dart
     The field-catalogue table below is generated; the surrounding prose is
     hand-written. Read the registry, not this rendering. -->

# Data classification catalogue

Every field Caller's Compendium persists, classified by what kind of data it is,
whose data it is, and whether it may leave the device.

This exists to answer one question mechanically: **may this field be
transmitted?** Before it, the answer lived in prose — a doc comment on
`Choreographer` said its `email` and `location` "MUST NOT be emitted in any
shareable export", nothing enforced it, and the same question had no answer at
all for the 22 columns of `venues`.

## The registry is the source of truth

The catalogue lives in [`field_registry.dart`][registry], not in this file. This
document is **generated** from it. Code that decides whether a field may be
transmitted reads [`EgressClass`][types] from the registry rather than carrying
its own allow-list, so there is exactly one place to change and no second list
to drift out of sync.

[registry]: ../../packages/compendium_core/lib/src/privacy/field_registry.dart
[types]: ../../packages/compendium_core/lib/src/privacy/data_classification.dart

## If you are adding a field

**Any new column, settings key, or data-entry surface must be classified in the
same pull request that introduces it.** This is not optional and it is not a
follow-up: `data_classification_coverage_test.dart` fails on an unclassified
column, and CI will stop you.

1. Add the column as usual.
2. Add an entry to `fieldClassifications`, keyed `table.column` using the **SQL**
   names. For a settings key built at runtime from a prefix rather than
   declared as an exact `const String somethingKey`, add the prefix to
   `settingsPrefixClassifications` instead (see `kDanceEditorDraftKeyPrefix`
   for the pattern) — `classifySettingsKey` resolves the longest matching
   prefix.
3. Pick the three axes (below) and say why in the `note` —
   a reviewer should never have to guess why a personal-data field is
   `shareable`. A test requires a note, in the three registries below, on every
   entry that is not `shareable`, every `shareable` entry whose subject is not
   `none`, and every third-party entry; the app-user preference settings, which
   share one note-free classification, are the only exemption. A `shareable`
   field that sync and backups carry but share files must leave out also sets
   `notInShareFiles: true` and gets a probe in
   `app/test/privacy/share_bundle_egress_test.dart` (see the egress section
   below).
4. Regenerate this document:

   ```sh
   fvm dart run \
     packages/compendium_core/tool/generate_data_classification_doc.dart
   ```

5. Run the guards:

   ```sh
   (cd packages/compendium_core && fvm dart test test/privacy/)
   ```

If you are adding a whole new *table* — including a raw/virtual one that drift
does not type — declare it in `untypedTables` in the coverage test, or its
columns escape classification silently.

## The three axes

Each field carries three independent classifications. Keeping them independent
is deliberate: a field can be personal data *and* still be shareable, and the
catalogue should record that as a decision with a reason rather than imply it.

### 1. Category — what kind of data

W3C **Data Privacy Vocabulary (DPV) v2.3**, pinned. See [Vocabulary](#vocabulary).

### 2. Subject — whose data it is

| Value | Meaning |
| --- | --- |
| `none` | Not about a person: a dance's title, a figure's beat count |
| `appUser` | About the person using the app |
| `thirdParty` | About someone who does not use the app and has no relationship with it — a venue's contact, a choreographer, a caller billed on a program |

**No published taxonomy supplies this axis, and it is the one that matters most
here.** DPV, GDPR and both app-store vocabularies assume the data subject is the
person using the app. In this app the sensitive data is overwhelmingly about
people who have never touched it and cannot consent to a transfer they do not
know exists.

### 3. Egress — whether it may leave, and how

| Value | Meaning |
| --- | --- |
| `shareable` | May travel by any route the user chooses, including project-operated infrastructure: file export, share sheet, device sync |
| `deviceLocal` | Must never reach project-operated infrastructure. Leaves only by a transfer the user deliberately initiates between their own devices, or in a local backup file they control. Two recorded exceptions, each needing the user's tick for that one export: the venue contact columns (`venues.contact*`) go to another person in a program export or share when the user ticks them in the pre-share consent dialog, and the venue address columns (`venues.address1` … `venues.plus4`) go into a calendar (.ics) export when the user ticks "Include the venue's address" (maintainer decision, issue draft review, 2026-11-22, #2351) — see those rows' notes below. The recovery copy the "data too old to open" screen shares on a phone or tablet (`app/lib/src/data/recovery_copy.dart`) is a transfer between the user's own devices: it carries shareable columns, the `deviceLocal` columns a backup carries, shareable settings, and a `deviceLocal` setting only when a backup carries it — never `deviceScoped`, `protocolIdentifier`, `storeAddress` or `derived` data, nor a setting the registry does not know. The maintainer decided the route and its settings rule (2026-11-27, the audit's decision sheet, question 39); the rest of the rule, and who decided each part, is in `recovery_copy.dart` |
| `deviceScoped` | Never transmitted **by any route at all**, because the value is meaningless or actively wrong on another device — a window position, a per-device marker, a per-installation key. Distinct from `deviceLocal`: that is withheld for what it *contains*, this for what it *means*. |
| `protocolIdentifier` | May travel as opaque protocol metadata, only to the store it came from. Carries no user data by construction — random bytes a device minted, or a server-issued hash of data that server already holds — and is never taken as this device's own. Here: the per-attachment sync device ID, a peer's device id as the store lists it, and the `ETag` a kept peer manifest was served with |
| `storeAddress` | Names *where* a shared store lives on the configured endpoint — in effect a path on the sync server. It travels only to that endpoint, is never serialised as record content, and is never recoverably retained, logged, or adopted by the server or a proxy — here, the sync ID. **Not a credential or a secret:** the user is expected to hand it to another person so the two can sync together |
| `derived` | Never transmitted at all. Rebuildable from other fields on arrival, so sending it would be redundant as well as an extra copy to protect |

**Shareable, but not in share files.** A few `shareable` fields are the
caller's own business: pay, a program's dialect, archived date and calendar
fields, its applied event rules, a placeholder's saved search, a dance's rating,
and the notes on a figure of their own. Device Sync and the caller's own backups
carry them, so they cannot be `deviceLocal`. But the share files a caller sends
to another caller (a dance or program share bundle) leave them out. The
registry records this with `notInShareFiles` (maintainer decision, the
pre-release audit's decision sheet, question 70, 2026-11-29), and the catalogue
shows those fields as "shareable (not in share files)", with their count in the
summary. `app/test/privacy/share_bundle_egress_test.dart` derives its checks
from the flag: every flagged field must be absent from every share bundle that
carries its record. A share import leaves them out as well, whatever the file
holds (#3231);
`packages/compendium_core/test/privacy/share_import_ingress_test.dart` derives
that check from the flag too. Structural fields the archive format never writes
at all (such as `existence_at`) are not flagged. The flag says nothing about the
CSV exports, which have their own rulings: the dances CSV keeps the rating (#2332),
and the programs CSV keeps pay (ruling 2, 2026-11-22; see
`programs.pay_minor_units`).

## Vocabulary

Categories use the [W3C Data Privacy Vocabulary][dpv] (DPV) **v2.3**, pinned to
that version. Namespaces:

- `pd:` — <https://w3id.org/dpv/pd#>, personal data categories
- `dpv:` — <https://w3id.org/dpv#>, core vocabulary
- `cc:` — house terms, defined here, for the two things DPV has no word for

[dpv]: https://w3c-cg.github.io/dpv/2.3/dpv/

DPV is a W3C Community Group Report published under the [W3C Software and
Document License 2023][w3c-license], which permits copying, modifying and
distributing its material without fee, with attribution. Portions of this
catalogue's category names and definitions derive from DPV v2.3, © the
respective W3C Community Group participants.

[w3c-license]: https://www.w3.org/copyright/software-license-2023/

### Path rendering

DPV's top-level buckets are omitted when a path is rendered here. `Tracking`
sits above `Contact`, and `External` above `Identifying` — container names that
mislead a reader of these docs more than they inform. An app whose headline
promise is that it does no tracking should not print a table filing a venue's
city under `Tracking`. Leaf terms and their meaningful ancestors are kept
verbatim, so the mapping back to DPV stays exact.

### House terms

DPV v2.3 has no term for either of these; both were checked against all 235
`pd:` terms in the published vocabulary.

| Term | Meaning |
| --- | --- |
| `cc:DeceasedFlag` | Whether a person is deceased. Ordinary personal data under GDPR Art. 4(1), not an Art. 9 special category — but about someone who cannot exercise any rights over it |
| `cc:WebsiteUrl` | A website URL. Names an organisation's public page far more often than an individual's, so it is **not** treated as personal data |

DPV explicitly sanctions this: its personal-data extension is published
separately so that adopters may use other vocabularies or define their own.

## Why DPV, and not the alternatives

Recorded because the first choice was reversed, and the reasoning should outlive
the people who were in the room.

**ISO/IEC 19944-1:2020** was chosen first and rejected. Its abstract does confirm
it "provides foundational concepts, including a data taxonomy" — but the
category names could not be obtained from any public source: not ISO's Online
Browsing Platform (a JavaScript shell), not the EU Cloud Code of Conduct or
SWIPO (both domains defunct), not ITU-T, ETSI or CEN, not any national body
preview, and not any accessible paper. It is also framed, in its own words, as
"applicable primarily to cloud service providers, cloud service customers and
cloud service users" — a taxonomy for data a provider processes on a customer's
behalf, which is structurally backwards for a local-first app. The deciding
argument was neither of those: **we ask outside contributors to tag every field
they add, and a vocabulary nobody can read without buying it is a rule nobody
can check.**

**App-store categories** (Apple's privacy nutrition labels, Google Play Data
Safety) were rejected as the primary vocabulary because they classify
*collection*, and Apple defines collection as transmission: "'Collect' refers to
transmitting data off the device in a way that allows you and/or your
third-party partners to access it for a period longer than what is necessary to
service the transmitted request in real time." When this was chosen (#779) nothing
left the device, so every field would have been tagged "Not collected" — one
constant value across the whole catalogue. Device Sync has shipped since, so
that reason no longer holds for the fields it sends. The catalogue has no store
column, by the maintainer's decision of 22 December 2026; the store declarations are in
[`store-submission/listing-copy.md`](store-submission/listing-copy.md).

**GDPR Art. 4(1) / Art. 9** was rejected as the primary vocabulary because it
collapses to two values, and every field we care about lands in the same one.
None of our fields is an Art. 9 special category. It remains the right citation
for the legal line, and for the `cc:DeceasedFlag` note above.

**NIST Privacy Framework** classifies activities rather than data types, so it
supplies no vocabulary for this table.

## Decisions on record

Contested classifications, and who made the call. Recorded so a later reader can
tell an approved decision from an assumed one.

| Decision | Ruled by | Reasoning |
| --- | --- | --- |
| Performer names (`programs.caller`, `programs.band`, `program_slots.guest_caller`) are shareable | Maintainer | A program without its caller and band is useless, and event billing is already public |
| All notes fields are shareable, including those on person and place records | Maintainer | They are the user's own words about their own collection |
| `custom_field_values.value_text` is shareable | Maintainer | Custom fields are core collection data. Two obligations attached: (1) creating a custom field shows a one-time disclosure that its contents travel with exports — shipped in #780; (2) per-field exclusion from sharing via `custom_field_defs.shareable` — also shipped in #780; the archive encoder omits non-shareable defs and their values entirely |
| `venues.sponsor` is shareable | Maintainer | A sponsor is an organisation by intent and part of the venue's public identity |
| Venue identity (`name`, `website`, `event_name`, schedule, time, price) is shareable while the address block and contacts are device-local | Agent, ratified by maintainer | Lets a program stay readable after a transfer without moving the address book |
| `provenance.raw_payload` and `program_provenance.raw_payload` were **dropped** at schema v21 | Maintainer | Classified device-local when this catalogue was written, then removed entirely (#781). Nothing ever read either column; the program-side one was never even written. For an HTML import the dance-side column stored the whole source page — 7,492 bytes for this repo's own ContraDB fixture — per dance, round-tripping through every backup. Dropping deletes data irreversibly, which was the explicit trade accepted: unreadable data is not worth carrying forever |
| DPV top-level buckets are omitted from rendered paths | Maintainer ruled on `Tracking`; agent extended it to `External` | Same reasoning — an uninformative bucket name. The `External` extension is reversible |
| `choreographers.name` stays **third-party personal data** rather than being reclassified as published attribution metadata | Maintainer | Challenged directly: does every library treat every author name as personal data about a third party? Not every library has published an analysis, but the ones that have all land this way, and none of them get there by denying the data is personal. The National Library of Scotland's [privacy notice for catalogue records](https://www.nls.uk/privacy/catalogue-records/) states that bibliographic and NACO name-authority records contain personal data about authors, claims a lawful basis of "a task carried out in the public interest", grants the author a **right of objection**, and discloses the onward transfer to the Library of Congress. GDPR has no public-availability exemption, so publication is a lawful-basis question, not a classification one. Keeping `thirdParty` costs no behaviour — `egress` is already `shareable` — and it is what keeps `email` and `location` on the same person coherent. Narrow exclusions that genuinely are not personal data: a deceased author (GDPR Recital 27), and a name that identifies no natural person, such as a band or an untraceable pseudonym |

## Known limitations

- **Settings values are classified at the column, not the key.** `settings` is a
  key/value store, so `settings.value_json` is marked device-local at this layer
  to make a blanket sync of the settings table impossible by accident. Per-key
  classification is a separate registry in `packages/compendium_core`
  (`settings_registry.dart`), covering both keys declared as an exact constant
  and keys built at runtime from a declared prefix (`editor_draft:<id>`).
- **The catalogue classifies storage, not display.** A field marked
  `deviceLocal` can still be rendered on screen, printed, or copied by the user.
  This is a transmission boundary, not an access-control system.
- **Freeform fields are classified by intent, not by content.** A user who types
  a phone number into a dance's calling notes has put contact data into a
  `shareable` field, and nothing detects that. The rulings above accept this
  knowingly.

<!-- BEGIN GENERATED: field-catalogue -->

_Generated from `lib/src/privacy/field_registry.dart` and
`lib/src/privacy/settings_registry.dart`. Do not edit this block
by hand — run:_

```sh
fvm dart run packages/compendium_core/tool/generate_data_classification_doc.dart
```

### Database columns

**290 columns**: 209 shareable (13 not in share files), 21 device-local, 33 device-scoped, 25 derived, 2 protocol-identifier. 32 personal data by category.

| Table | Column | Category | Path | Subject | Egress | Why |
| --- | --- | --- | --- | --- | --- | --- |
| `baseline_entries` | `body_hash` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_entries` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_entries` | `record_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_entries` | `wire_hash` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_state` | `epoch` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_state` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_state` | `published_manifest_hash` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `baseline_state` | `published_verified_at` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `choreographers` | `deceased` | `cc:DeceasedFlag` | DeceasedFlag | third party | **device-local** | Personal data about someone who cannot exercise any rights over it. |
| `choreographers` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `choreographers` | `email` | `pd:EmailAddress` | Contact → EmailAddress | third party | **device-local** | Private contact data for someone who does not use this app. This registry replaces the prose rule that lived on Choreographer.email. |
| `choreographers` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `choreographers` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `choreographers` | `location` | `pd:Locality` | Contact → PhysicalAddress → Locality | third party | **device-local** | Freeform locality, e.g. "Portland, OR". |
| `choreographers` | `name` | `pd:Name` | Identifying → Name | third party | shareable | Personal data about a third party, shareable deliberately: authorship credit is the reason the field exists, and it is already published wherever the dance is published. Publication is why we may carry it, not a reason it stops being personal data — the same position library catalogues take on author names. See "Decisions on record" in docs/dev/data-classification.md for the citation. |
| `choreographers` | `notes` | `dpv:PersonalData` | PersonalData | third party | shareable | Unbounded freeform text attached to a person, place or source. Personal data by category, shareable by decision (maintainer ruling: this is the user's own commentary on their own collection). May incidentally contain contact details the user typed there. |
| `choreographers` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `choreographers` | `website` | `cc:WebsiteUrl` | WebsiteUrl | third party | shareable | A public page the author chose to publish. |
| `collection_import_events` | `archive_digest` | `dpv:NonPersonalData` | NonPersonalData | app user | **device-local** | The digest identifies the specific published archive the app user imported and is retained only as local import history. |
| `collection_import_events` | `collection_id` | `dpv:NonPersonalData` | NonPersonalData | app user | **device-local** | Published collection import history reveals the app user’s interests; it is not collection content and must remain on this device. |
| `collection_import_events` | `imported_at` | `dpv:NonPersonalData` | NonPersonalData | app user | **device-local** | The timestamp records the app user’s import activity and is retained only as local import history. |
| `collection_import_events` | `version` | `dpv:NonPersonalData` | NonPersonalData | app user | **device-local** | Published collection import history reveals the app user’s interests; it is not collection content and must remain on this device. |
| `custom_field_defs` | `choices_json` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_defs` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `custom_field_defs` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `custom_field_defs` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `custom_field_defs` | `key` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_defs` | `label` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_defs` | `searchable` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_defs` | `shareable` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Per-field flag: whether this field and its values may travel in a shared archive. Classified shareable because the flag is carried on the defs that *are* emitted in share mode and is preserved in the owner's full-fidelity backup mode. Share mode omits definitions whose flag is false and their values; backup mode includes both so restore can reproduce the setting. This is the only field that directly controls egress of another field (custom_field_values.value_text). Added in #780; backup preservation fixed in #1037. |
| `custom_field_defs` | `show_in_list` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_defs` | `type` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_defs` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `custom_field_values` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `custom_field_values` | `field_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `custom_field_values` | `value_num` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `custom_field_values` | `value_text` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Holds either unbounded free text or a user-defined choice value, for a field the user invented and named. Shareable by maintainer ruling: custom fields are core collection data. Egress in share mode is conditional on the field definition's shareable flag (custom_field_defs.shareable, added in #780): when shareable = false, neither this field def nor its values are emitted. Full-fidelity backup mode preserves the field and values regardless of that flag so restore does not lose owner data (fixed in #1037). The one-time disclosure notice on field creation (obligation 1) and the per-field exclusion control (obligation 2) were both implemented in #780. |
| `dance_authors` | `choreographer_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_authors` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_authors` | `position` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_figures` | `beats` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `canonical_text` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `group_idx` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `idx` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `move` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `params_json` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `progression` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_figures` | `section` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `authors` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `custom_values` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `figures_text` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `hook` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `notes` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `sources` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_fts` | `title` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_interpreters` | `choreographer_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_interpreters` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_interpreters` | `position` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_links` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_links` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_links` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_links` | `label` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_links` | `target_dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_links` | `transitive` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_links` | `url` | `cc:WebsiteUrl` | WebsiteUrl | — | shareable | Citation or video link attached to a dance. |
| `dance_sources` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_sources` | `number` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_sources` | `page` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_sources` | `position` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dance_sources` | `source_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_substring_fts` | `authors` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `custom_values` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `figures_text` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `hook` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `notes` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `sources` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_substring_fts` | `title` | `dpv:NonPersonalData` | NonPersonalData | — | derived | Rebuilt from authoritative columns on write; recomputed on arrival. |
| `dance_tags` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dance_tags` | `tag_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dances` | `alternate_titles` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `barnes_reference` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `beats_per_bar` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `calling_notes` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `composed_on` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `created_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `dances` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone. Must travel, or a device that has not synced recently will resurrect a dance the user deleted elsewhere. |
| `dances` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `dances` | `figures_json` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `form` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `formation_detail` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `formation_fields_json` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `formation_improper` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `formation_shape` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `free_form` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `hook` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dances` | `interpreted_on` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `level_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `dances` | `meter` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `mixed_level` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `mixer` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `musical_key` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `new_partner` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `new_partner_text` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `phrase_structure` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `progression` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `rating` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable (not in share files) | The caller's own curatorial star rating (1..5) of the dance: their opinion, not choreography, so the subject is the app user. Egress: own devices and backups yes, share files no. The app omits it from every dance and program share file (maintainer decision R2-out2-export, 2026-10-30), but Device Sync and Backup keep it. The one output the user sends on that carries it is the dances CSV export, which includes it by maintainer decision (#2332). Kept shareable rather than deviceLocal because deviceLocal data never syncs, although backups may include it, and the maintainer wants the rating to keep syncing; the share-file strip lives in the share bundle builders (sanitizeDanceForShare), not in the archive codec. Sync can still reach another person when a store is shared (ADR-004 storeAddress), so "travels in sync" is not "stays on my devices". |
| `dances` | `repeat_order` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `repeat_order_text` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `revised_on` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `singing` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `square_kind` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `status` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `tempo` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `title` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `tunes_json` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `dances` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `dances` | `walkthrough` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `difficulty_levels` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `difficulty_levels` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `difficulty_levels` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | One of the fixed ids the app ships its difficulty levels with, or a UUID for a level the user added (sync-spec §4.3): about no one. The level's identity, so it must travel for dances to keep their level. |
| `difficulty_levels` | `label` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `difficulty_levels` | `position` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `difficulty_levels` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `event_rules` | `count` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | Part of an event rule (#2340): how many dances it allows and where in a program it counts, or its place in the caller's list. The caller's own planning data: syncs to their devices and is kept in backups, but left out of a shared program file and the PDF. |
| `event_rules` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `event_rules` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `event_rules` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `event_rules` | `nickname` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | The nickname the caller gave one of their event rules (#2341), or NULL: a short name shown above the rule's sentence and matched by the rule picker's search. Free text the caller writes about their own planning, classified as the issue proposed and the maintainer approved (issue review, 2026-11-22): egress as the rest of event_rules, so it syncs and is kept in backups, but is left out of a shared program file and the PDF. |
| `event_rules` | `position` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | Part of an event rule (#2340): how many dances it allows and where in a program it counts, or its place in the caller's list. The caller's own planning data: syncs to their devices and is kept in backups, but left out of a shared program file and the PDF. |
| `event_rules` | `quantifier` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | Part of an event rule (#2340): how many dances it allows and where in a program it counts, or its place in the caller's list. The caller's own planning data: syncs to their devices and is kept in backups, but left out of a shared program file and the PDF. |
| `event_rules` | `saved_search_id` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | Which of the caller's saved searches (#2325) an event rule (#2340) counts: an id, never a copy of the search. A saved search may name a choreographer (AuthorFilter); that is the saved search's own classification (saved_search: prefix), and the rule only references it. The caller's own planning data: syncs to their devices and is kept in backups, but left out of a shared program file and the PDF, which carry no rule data. |
| `event_rules` | `scope` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | Part of an event rule (#2340): how many dances it allows and where in a program it counts, or its place in the caller's list. The caller's own planning data: syncs to their devices and is kept in backups, but left out of a shared program file and the PDF. |
| `event_rules` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `figure_notes` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Sync carries it, held back with the live rows until every attached device can read the glossary (sync-spec §6.15); backups export live rows only. |
| `figure_notes` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `figure_notes` | `figure_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The id of the shipped figure (taxonomy move or alias) the note is about: public vocabulary shipped with the app, about no one. The note's identity, so it must travel for the note to reach its figure. |
| `figure_notes` | `notes` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The user's own words defining or annotating figures (#709). Classified by intent, as program notes and calling notes are: choreography reference, not about a person, so subject none (see "Freeform fields are classified by intent, not by content"). The subject is the implementer's call, following those precedents; appUser was rejected as giving no reason the text is about the user, and thirdParty as classifying by what a user might type. Shareable because the maintainer decided it travels like custom shorthands (#709, comments of 2026-08-06 and 2026-10-14): in backups, and in sync as the glossaryEntry and figureNote record kinds, once every attached device can read them (the capability gate, sync-spec §6.15). |
| `figure_notes` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `id_aliases` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `id_aliases` | `losing_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `id_aliases` | `surviving_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `normalisation_skips` | `column_name` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Local collision-repair bookkeeping; never exported or synchronized. |
| `normalisation_skips` | `record_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Local collision-repair bookkeeping; never exported or synchronized. |
| `normalisation_skips` | `table_name` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Local collision-repair bookkeeping; never exported or synchronized. |
| `peer_manifests` | `body` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Record ids and content hashes another device published, as this device verified them, and that device's per-attachment id. It is never sent anywhere: it is the cached copy of what the server already serves. Never backed up, exported or synchronized. |
| `peer_manifests` | `epoch` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `peer_manifests` | `etag` | `dpv:NonPersonalData` | NonPersonalData | — | **protocol-identifier** | The server's content hash of a peer manifest: an opaque validator the protocol returns, in If-None-Match, only to the server that issued it. It carries no user data — it is a hash of a body that server already holds — and it is never adopted as anything of this device's. Not deviceScoped, because that class is never transmitted by any route; a value the protocol must put on the wire takes this class instead (EgressClass.deviceScoped). Never backed up, exported or synchronized. |
| `peer_manifests` | `peer_id` | `dpv:NonPersonalData` | NonPersonalData | — | **protocol-identifier** | A peer's random per-attachment routing id, read from the store's device list and sent back to the same store in a manifest request path. It names no person and carries no user data, and it is never adopted as this device's own id. Kept only beside that peer's cached manifest; never backed up, exported or synchronized. |
| `pending_deletions` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `pending_deletions` | `record_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `pending_deletions` | `tombstone_blob` | `dpv:PersonalData` | PersonalData | third party | shareable | Opaque serialized tombstone may contain third-party record content; shareable because pending deletion retransmits it to sync peers. |
| `pending_deletions` | `tombstone_hash` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `pending_deletions` | `tombstoned_at` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `program_provenance` | `external_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_provenance` | `imported_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `program_provenance` | `license` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_provenance` | `permission` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_provenance` | `program_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `program_provenance` | `source` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_provenance` | `source_version` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_slots` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `program_slots` | `dance_minutes` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_slots` | `guest_caller` | `pd:Name` | Identifying → Name | third party | shareable | Performer credit for a public event. Shareable by maintainer decision: see "Decisions on record" in docs/dev/data-classification.md. |
| `program_slots` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `program_slots` | `is_alt` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_slots` | `is_purged_dance` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_slots` | `performed_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_slots` | `placeholder_search_id` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable (not in share files) | The saved search an unfilled placeholder slot is to be filled from (#2338, schema v42): the id of one of the caller's own saved searches (a saved_search: settings value), NULL on every other slot. The caller's own configuration, so the subject is the app user; an id, not a person, so non-personal. Shareable so Device Sync carries it and Fill works on the caller's other devices, and kept in their backups. Dropped from a shared program file (sanitizeProgramForShare) and absent from the set-list text and the PDF, which carry only the slot's label, because the recipient cannot hold the caller's saved searches. Classification proposed by Claude and approved with the issue (maintainer, issue review, 2026-11-22). |
| `program_slots` | `position` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `program_slots` | `program_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `program_slots` | `text` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Freeform text attached to an event plan, not to a person, place or source, so it does not take _freeformNote's third-party subject. Classified by intent (running order, choreography), not by what a user might type — see "Freeform fields are classified by intent, not by content" in docs/dev/data-classification.md. Names on a program belong in programs.caller, programs.band and program_slots.guest_caller, which are third-party performer credits. Maintainer decision (2026 audit). |
| `program_slots` | `walkthrough_minutes` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `archived_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable (not in share files) | When the caller archived the program (schema v42); NULL means not archived. A lifecycle stamp like programs.deleted_at, classified the same way: it says when the program left the list, not anything about a person. Egress: own devices and backups yes, share files no (the maintainer chose "sync and backups keep it, share files drop it" when archiving was added, 2026-11-18, recorded in #2218; sanitizeProgramForShare), so a recipient always gets an unarchived program. Kept shareable because deviceLocal would stop sync. |
| `programs` | `arrival_minute` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable | When the caller needs to be at the hall for the program (#2350), as minutes after midnight. Unlike the other three times it is about the caller, not the public event, so the subject is the app user; it is a time of day, not a location, so non-personal. Egress: Device Sync and backups carry it, and so do program share files, because a guest caller receiving the program needs it too (issue drafting call, approved with #2350). The set-list text and the PDF leave it out: they are made for other people, and the maintainer ruled that Arrive by stays out of the PDF but in the caller's own calendar export (2026-11-22, #2350), whose event notes carry it. |
| `programs` | `band` | `pd:Name` | Identifying → Name | third party | shareable | Performer credit for a public event. Shareable by maintainer decision: see "Decisions on record" in docs/dev/data-classification.md. |
| `programs` | `calendar_event_fingerprint` | `dpv:NonPersonalData` | NonPersonalData | — | shareable (not in share files) | What the calendar import last wrote from an event (#2354, schema v42): truncated hashes of its title, date, venue label (the stored venue), and start and end times, all of which are already stored on the program. Shareable so another device applies the same untouched test; stripped from share files (sanitizeProgramForShare), since a recipient has no such calendar. Classification proposed by Claude and approved with the issue (maintainer, issue review, 2026-11-22). |
| `programs` | `calendar_event_key` | `dpv:PersonalData` | PersonalData | third party | shareable (not in share files) | The calendar event a program was imported from (#2352, schema v42): a SHA-256 digest of the event's UID and recurrence id, never the UID itself; NULL for a program not imported from a calendar. Possibly personal and third-party because UIDs are minted by whoever's calendar software created the event: most are opaque, but some generators build them from an email address or host name, and a digest of such a value is pseudonymous, still personal data. Storing the digest means the address itself is never stored. Shareable so Device Sync carries it and the caller's other devices do not offer the same event again; kept in the caller's own backups; stripped from share files (sanitizeProgramForShare), like pay, since a recipient has no use for it. Classification proposed by Claude and approved with the issue (maintainer, issue review, 2026-11-22). |
| `programs` | `calendar_feed_digest` | `dpv:PersonalData` | PersonalData | app user | shareable (not in share files) | Which calendar the program was imported from (pre-release audit finding E1-01, schema v42), so an import compares a program only with its own calendar and never labels one from another calendar cancelled or missing; NULL for a program not imported from a calendar, which is never compared. The value is a 128-bit salt drawn at random for each program and the first 128 bits of HMAC-SHA256, keyed with that salt, of the calendar address in a normal form (trimmed, webcal:// read as https://, scheme and host lower-cased, as Uri reads it; the path keeps its case), in hex; the import recomputes it with the program's own salt over the address it fetched and compares. Threat: the address is a secret (a private calendar's address holds an access token, which is why calendar_feed_url stays on the device and out of backups), and this column goes where the address does not: the sync server, which holds bodies as sent, the caller's other devices, anyone the caller gives the sync ID to (a co-caller sharing the library), and backup files. From it, nobody can recover the address or its token, or tell that two programs, or two libraries, came from the same calendar, because each program's salt differs. Someone who holds it and already knows or guesses an exact address, in practice a public calendar's, can confirm that a program came from that calendar, one program at a time; the program's own title, date and venue usually say as much. Personal data about the app user for that reason: it is linkable to their calendar by whoever has the address. Shareable so Device Sync carries it and every device judges alike; kept in the caller's own backups; stripped from share files and the programs CSV with the event key (sanitizeProgramForCsv), since a recipient has no such calendar. Rejected: a plain or library-wide hash, which would link programs and libraries; and an HMAC keyed by the sync ID, the one value a library's devices share, which is no secret by the maintainer's ruling (sync_id), reaches the server with every request, does not exist on a device that does not sync, and would change with the store, silently switching the judgement off. The column is the maintainer's decision (audit decision sheet, question 7); the construction and this classification were proposed by Claude and approved by the maintainer (audit decision sheet, question 49, 2026-11-28). |
| `programs` | `calendar_flag` | `dpv:NonPersonalData` | NonPersonalData | — | shareable (not in share files) | Why the calendar flags the program (#2354, schema v42): cancelled, missing, or NULL. A label about the program, not a person. Shareable so the flag shows on every device; stripped from share files (sanitizeProgramForShare), since a recipient has no such calendar. Classified like choreography fields, as the issue proposed and the maintainer approved (issue review, 2026-11-22). |
| `programs` | `calendar_written_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable (not in share files) | The updated_at the calendar import last wrote (#2354, schema v42), classified like the record stamps: it says when, not who. Shareable so another device applies the same untouched test; stripped from share files (sanitizeProgramForShare). |
| `programs` | `caller` | `pd:Name` | Identifying → Name | third party | shareable | Performer credit for a public event. Shareable by maintainer decision: see "Decisions on record" in docs/dev/data-classification.md. |
| `programs` | `created_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `programs` | `dancer_level` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. |
| `programs` | `dialect_name` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable (not in share files) | Name of a dialect from the caller's own library (user-authored text, like custom_dialects and active_dialect_ref, which are classified the same way). It names the caller's wording choice, not a venue contact or choreographer, so the subject is the app user. A soft by-name reference: a name that does not resolve on another device silently falls back to that device's app dialect. Egress: own devices and backups yes, share files no (the app omits it from program share files, maintainer decision R2-out2-export, 2026-10-30; sanitizeProgramForShare). Kept shareable because deviceLocal would stop sync. |
| `programs` | `end_minute` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `event_date` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `event_rule_ids` | `dpv:NonPersonalData` | NonPersonalData | app user | shareable (not in share files) | The event rules (#2340) the caller applied to this program, as a JSON array of event_rules ids. The caller's own planning data, classified as the issue proposed and the maintainer approved (issue review, 2026-11-22): syncs as a top-level field of the program record and is kept in backups, but stripped from a shared program file (sanitizeProgramForShare) and never in the PDF. |
| `programs` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `programs` | `hide_alternates` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `programs` | `lesson_minute` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `notes` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Freeform text attached to an event plan, not to a person, place or source, so it does not take _freeformNote's third-party subject. Classified by intent (running order, choreography), not by what a user might type — see "Freeform fields are classified by intent, not by content" in docs/dev/data-classification.md. Names on a program belong in programs.caller, programs.band and program_slots.guest_caller, which are third-party performer credits. Maintainer decision (2026 audit). |
| `programs` | `pay_currency` | `pd:Income` | Financial → Transactional → Income | app user | shareable (not in share files) | ISO 4217 code that programs.pay_minor_units is denominated in; meaningless without it, so it carries the same classification, including the share-file omission (sanitizeProgramForShare) and the programs CSV export that carries it (#2333). |
| `programs` | `pay_minor_units` | `pd:Income` | Financial → Transactional → Income | app user | shareable (not in share files) | What the caller is paid for the program (DPV pd:Income). The subject is the app user: it is their own earnings, not a fact about the venue, band or any other third party. Egress: own devices and backups yes, share files no. It follows the caller to their other devices (Device Sync) and into their own archive and backup, but the app omits it from program share files and Export JSON (maintainer decision R2-out2-export, 2026-10-30; sanitizeProgramForShare). It is never part of the shared set-list text or PDF. Besides the backup, the one export that carries it is the programs CSV export (#2333; sanitizeProgramForCsv), by ruling 2 (maintainer, feature triage, 2026-11-22), and only while the caller shows pay (show_program_pay, #2355). Kept shareable rather than deviceLocal because deviceLocal data never syncs, although backups may include it, and the pay must keep syncing. Sync can still reach another person when a store is shared (ADR-004 storeAddress), so "travels in sync" is not "stays on my devices". |
| `programs` | `start_minute` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `status` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `title` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `programs` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `programs` | `venue` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Free-text venue label, not an address. Coexists with venue_id. |
| `programs` | `venue_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `provenance` | `dance_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `provenance` | `external_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `provenance` | `imported_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `provenance` | `license` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `provenance` | `permission` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `provenance` | `source` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `provenance` | `source_version` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `published_records` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `published_records` | `record_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `published_sources` | `author` | `pd:Name` | Identifying → Name | third party | shareable | Published authorship credit; public by definition. |
| `published_sources` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `published_sources` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `published_sources` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `published_sources` | `notes` | `dpv:PersonalData` | PersonalData | third party | shareable | Unbounded freeform text attached to a person, place or source. Personal data by category, shareable by decision (maintainer ruling: this is the user's own commentary on their own collection). May incidentally contain contact details the user typed there. |
| `published_sources` | `title` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `published_sources` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `published_sources` | `url` | `cc:WebsiteUrl` | WebsiteUrl | — | shareable |  |
| `published_sources` | `year` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `retained_sync_fields` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `retained_sync_fields` | `payload` | `dpv:PersonalData` | PersonalData | third party | shareable | Opaque record content a newer app version added; unknown to this build, so it may contain third-party data. Shareable only because it is shared back to the sync store it came from, verbatim (maintainer decision, sync-spec §6.7); never backed up or exported. |
| `retained_sync_fields` | `record_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `retained_sync_fields` | `whole_record` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `candidate_blob` | `dpv:PersonalData` | PersonalData | third party | device-scoped | Opaque serialized sync candidate may contain third-party record content; held locally until review and never synchronized as queue state. |
| `review_queue` | `candidate_hash` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `counterpart_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `local_hash` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `queued_at` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `reason` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `review_queue` | `record_id` | `dpv:NonPersonalData` | NonPersonalData | — | device-scoped | Device Sync bookkeeping; never exported or synchronized. |
| `settings` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `settings` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `settings` | `key` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The settings table is a key/value store; classifying the column says nothing about an individual preference. Per-key classification lives in settings_registry.dart, beside this file. |
| `settings` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `settings` | `value_json` | `dpv:NonPersonalData` | NonPersonalData | app user | **device-local** | Opaque JSON whose meaning depends on the key. Device-local at this layer so a blanket sync of the settings table cannot happen by accident; per-key rules decide what actually travels. |
| `tags` | `color` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `tags` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `tags` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `tags` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `tags` | `name` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `tags` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `user_glossary_entries` | `created_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | When the entry was first created; never moved by an edit. Travels so every device agrees which of two entries sharing a name is the newer one, the one flagged for rename (#709 consolidated spec, decision 6). Judging "newer" by creation time, so that an edit cannot change which one is flagged, is the implementer's choice. |
| `user_glossary_entries` | `definition` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The user's own words defining or annotating figures (#709). Classified by intent, as program notes and calling notes are: choreography reference, not about a person, so subject none (see "Freeform fields are classified by intent, not by content"). The subject is the implementer's call, following those precedents; appUser was rejected as giving no reason the text is about the user, and thirdParty as classifying by what a user might type. Shareable because the maintainer decided it travels like custom shorthands (#709, comments of 2026-08-06 and 2026-10-14): in backups, and in sync as the glossaryEntry and figureNote record kinds, once every attached device can read them (the capability gate, sync-spec §6.15). |
| `user_glossary_entries` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Sync carries it, held back with the live rows until every attached device can read the glossary (sync-spec §6.15); backups export live rows only. |
| `user_glossary_entries` | `description` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The user's own words defining or annotating figures (#709). Classified by intent, as program notes and calling notes are: choreography reference, not about a person, so subject none (see "Freeform fields are classified by intent, not by content"). The subject is the implementer's call, following those precedents; appUser was rejected as giving no reason the text is about the user, and thirdParty as classifying by what a user might type. Shareable because the maintainer decided it travels like custom shorthands (#709, comments of 2026-08-06 and 2026-10-14): in backups, and in sync as the glossaryEntry and figureNote record kinds, once every attached device can read them (the capability gate, sync-spec §6.15). |
| `user_glossary_entries` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `user_glossary_entries` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `user_glossary_entries` | `keywords_json` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The user's own words defining or annotating figures (#709). Classified by intent, as program notes and calling notes are: choreography reference, not about a person, so subject none (see "Freeform fields are classified by intent, not by content"). The subject is the implementer's call, following those precedents; appUser was rejected as giving no reason the text is about the user, and thirdParty as classifying by what a user might type. Shareable because the maintainer decided it travels like custom shorthands (#709, comments of 2026-08-06 and 2026-10-14): in backups, and in sync as the glossaryEntry and figureNote record kinds, once every attached device can read them (the capability gate, sync-spec §6.15). |
| `user_glossary_entries` | `kind` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `user_glossary_entries` | `name` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | The user's own words defining or annotating figures (#709). Classified by intent, as program notes and calling notes are: choreography reference, not about a person, so subject none (see "Freeform fields are classified by intent, not by content"). The subject is the implementer's call, following those precedents; appUser was rejected as giving no reason the text is about the user, and thirdParty as classifying by what a user might type. Shareable because the maintainer decided it travels like custom shorthands (#709, comments of 2026-08-06 and 2026-10-14): in backups, and in sync as the glossaryEntry and figureNote record kinds, once every attached device can read them (the capability gate, sync-spec §6.15). |
| `user_glossary_entries` | `notes` | `dpv:NonPersonalData` | NonPersonalData | — | shareable (not in share files) | The user's own notes on a glossary entry (#709), classified as the entry's other text is (see user_glossary_entries.definition), for the same reasons. Shareable, so they travel in backups and sync, but a share bundle leaves them out (#1023, plan C12): it carries each of the sender's own figures its dances use, for someone else, and an entry's notes are the owner's own annotations, not part of the figure's definition. That omission is the implementer's call; carrying them was rejected as sending private annotations with a figure the recipient only needs to read the dances. |
| `user_glossary_entries` | `payload_json` | `dpv:PersonalData` | PersonalData | third party | shareable | The kind's payload: a compound's figures and parameters; a figure of your own's parameters, choice and flag labels, defaults and wording templates (#2996); or a term's dance form and source citation (#1023). Each kind also keeps keys a newer build wrote. The source citation, which a Caller's Companion import brings in (its `Source`, such as "Give and Take - Larry Jennings"), credits a published work and often its author by name: a choreographer or writer who never touches this app, so the column's subject is thirdParty, as published_sources.author's is. Its category is unclassified personal data, as published_sources.notes' is, not a name: a citation is free text that mixes a title with an author. The rest of the payload is choreography about no person. Shareable, as that published credit is: public by definition, and the entry travels as the glossary text does. This is the implementer's call; keeping subject none was rejected because the glossary text's rule (classified by intent) gives the citation an intent to credit a person, and a column of its own for one optional string was rejected as out of proportion. |
| `user_glossary_entries` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `venue_provenance` | `external_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venue_provenance` | `imported_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `venue_provenance` | `license` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venue_provenance` | `permission` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venue_provenance` | `source` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venue_provenance` | `source_version` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venue_provenance` | `venue_id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `venues` | `address1` | `pd:Street` | Contact → PhysicalAddress → Street | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `address2` | `pd:Street` | Contact → PhysicalAddress → Street | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `city` | `pd:City` | Contact → PhysicalAddress → City | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `contact1_email` | `pd:EmailAddress` | Contact → EmailAddress | third party | **device-local** | One exception to device-local: when the user exports or shares a program (PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each populated contact field unticked, and only the fields ticked there go to the recipient, with the user's explicit consent for that one export (sanitizeVenueForShare). Nothing is remembered for the next export, and the field still never reaches Device Sync or other project-operated infrastructure. Allowed because a program handed to another organiser is often unusable without the hall contact, and only the user knows whether that person expects to be passed on. The tick is the user's consent, not the contact's, which is why the subject stays third-party and nothing is ticked by default. |
| `venues` | `contact1_name` | `pd:Name` | Identifying → Name | third party | **device-local** | One exception to device-local: when the user exports or shares a program (PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each populated contact field unticked, and only the fields ticked there go to the recipient, with the user's explicit consent for that one export (sanitizeVenueForShare). Nothing is remembered for the next export, and the field still never reaches Device Sync or other project-operated infrastructure. Allowed because a program handed to another organiser is often unusable without the hall contact, and only the user knows whether that person expects to be passed on. The tick is the user's consent, not the contact's, which is why the subject stays third-party and nothing is ticked by default. |
| `venues` | `contact1_phone` | `pd:TelephoneNumber` | Contact → TelephoneNumber | third party | **device-local** | One exception to device-local: when the user exports or shares a program (PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each populated contact field unticked, and only the fields ticked there go to the recipient, with the user's explicit consent for that one export (sanitizeVenueForShare). Nothing is remembered for the next export, and the field still never reaches Device Sync or other project-operated infrastructure. Allowed because a program handed to another organiser is often unusable without the hall contact, and only the user knows whether that person expects to be passed on. The tick is the user's consent, not the contact's, which is why the subject stays third-party and nothing is ticked by default. |
| `venues` | `contact2_email` | `pd:EmailAddress` | Contact → EmailAddress | third party | **device-local** | One exception to device-local: when the user exports or shares a program (PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each populated contact field unticked, and only the fields ticked there go to the recipient, with the user's explicit consent for that one export (sanitizeVenueForShare). Nothing is remembered for the next export, and the field still never reaches Device Sync or other project-operated infrastructure. Allowed because a program handed to another organiser is often unusable without the hall contact, and only the user knows whether that person expects to be passed on. The tick is the user's consent, not the contact's, which is why the subject stays third-party and nothing is ticked by default. |
| `venues` | `contact2_name` | `pd:Name` | Identifying → Name | third party | **device-local** | One exception to device-local: when the user exports or shares a program (PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each populated contact field unticked, and only the fields ticked there go to the recipient, with the user's explicit consent for that one export (sanitizeVenueForShare). Nothing is remembered for the next export, and the field still never reaches Device Sync or other project-operated infrastructure. Allowed because a program handed to another organiser is often unusable without the hall contact, and only the user knows whether that person expects to be passed on. The tick is the user's consent, not the contact's, which is why the subject stays third-party and nothing is ticked by default. |
| `venues` | `contact2_phone` | `pd:TelephoneNumber` | Contact → TelephoneNumber | third party | **device-local** | One exception to device-local: when the user exports or shares a program (PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each populated contact field unticked, and only the fields ticked there go to the recipient, with the user's explicit consent for that one export (sanitizeVenueForShare). Nothing is remembered for the next export, and the field still never reaches Device Sync or other project-operated infrastructure. Allowed because a program handed to another organiser is often unusable without the hall contact, and only the user knows whether that person expects to be passed on. The tick is the user's consent, not the contact's, which is why the subject stays third-party and nothing is ticked by default. |
| `venues` | `country` | `pd:Country` | Location → Country | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `deleted_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer that has not synced recently resurrects a deleted record. Added to this kind. |
| `venues` | `event_name` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venues` | `existence_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Existence-transition stamp. A bare timestamp with no data subject; must travel or a receiver cannot decide which of two disagreeing copies is the later existence decision, and deletions resurrect. |
| `venues` | `generic_schedule` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venues` | `id` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Opaque identifier; meaningless alone, required for relational integrity across a transfer. |
| `venues` | `name` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | A hall or grange — an organisation, not a person. Shareable so a program keeps a readable venue after a transfer. |
| `venues` | `notes` | `dpv:PersonalData` | PersonalData | third party | shareable | Unbounded freeform text attached to a person, place or source. Personal data by category, shareable by decision (maintainer ruling: this is the user's own commentary on their own collection). May incidentally contain contact details the user typed there. |
| `venues` | `plus4` | `pd:PostalCode` | Contact → PhysicalAddress → PostalCode | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `postal_code` | `pd:PostalCode` | Contact → PhysicalAddress → PostalCode | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `price` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venues` | `sponsor` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | An organisation underwriting a series — part of the venue's public identity (maintainer ruling). Free text, so it can hold a personal name, but unlike a custom field its meaning is fixed and known. |
| `venues` | `state_prov` | `pd:Region` | Contact → PhysicalAddress → Region | third party | **device-local** | A venue's postal address, classified third-party like the venue's contacts: the people it identifies never use this app and cannot consent to a transfer. Never reaches Device Sync or other project-operated infrastructure, which carries only fields classified shareable. A program share file, Export JSON or PDF always clears it, with no opt-in (sanitizeVenueForShare, after issue #853 found shares carrying it). One narrower exception, decided by the maintainer (issue draft review, 2026-11-22, #2351): in the calendar (.ics) export only, the address goes into the event location when the user ticks "Include the venue's address" for that one export. It is unticked by default and nothing is remembered for the next export. The tick is the user's consent, not the venue's, which is why the subject stays third-party. Otherwise only the owner's own full backup holds it. |
| `venues` | `time` | `dpv:NonPersonalData` | NonPersonalData | — | shareable |  |
| `venues` | `updated_at` | `dpv:NonPersonalData` | NonPersonalData | — | shareable | Record stamp, not author-supplied. Required for ordering across devices. |
| `venues` | `website` | `cc:WebsiteUrl` | WebsiteUrl | — | shareable | The venue's own public page. |

### Settings keys

Declared as a `const String …Key` in `app/lib` or a `packages/*/lib` library; classified here so the catalogue has one source of truth. `settings.value_json` is `deviceLocal` at the column level so a blanket sync cannot happen by accident — these entries decide what actually travels.

**163 settings keys**: 104 shareable, 16 device-local, 41 device-scoped, 1 protocol-identifier, 1 store-address. 5 personal data by category.

| Key | Category | Subject | Egress | Why |
| --- | --- | --- | --- | --- |
| `__borrowed_twin_upgrade_fingerprint__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__callersbox_roll_away_role_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__callersbox_roll_away_stay_put_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__chain_hand_backfill_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__compact_dosido_seesaw_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__custom_field_index_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__custom_number_index_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__derived_rebuild_required__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__ecd_set_both_sides_backfill_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__ecd_taxonomy_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__ecd_taxonomy_v2_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__ecd_turn_single_facing_note_migration_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__grip_single_file_canonical_inclusion_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__inverse_pair_normalisation_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__modifier_container_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__normalisation_derived_index_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__promenade_turn_circle_wording_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__purge_corruption_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__roll_away_pre_v41_half_sashay_repair_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__section_rule_version__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__shareable_text_normalisation_scope__` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `__square_taxonomy_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__star_promenade_center_note_migration_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__star_promenade_hand_removal_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__taxonomy_v33_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__taxonomy_v34_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__taxonomy_v35_figure_normalization_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__taxonomy_v37_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__taxonomy_v38_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `__taxonomy_v39_canonical_rebuild_done__` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `active_custom_theme` | `dpv:NonPersonalData` | app user | shareable |  |
| `active_dialect` | `dpv:NonPersonalData` | app user | shareable |  |
| `active_dialect_ref` | `dpv:NonPersonalData` | app user | shareable |  |
| `active_dialect_ref_ecd` | `dpv:NonPersonalData` | app user | shareable |  |
| `active_dialect_ref_square` | `dpv:NonPersonalData` | app user | shareable |  |
| `aggressive_beats_update` | `dpv:NonPersonalData` | app user | shareable |  |
| `app_locale` | `dpv:NonPersonalData` | app user | **device-local** | Screen-bound: a phone and the laptop driving a projector can want different interface languages, and a synced change would re-render the other device mid-session. deviceLocal, not deviceScoped: it is withheld for what it means on another screen, not for what it contains, and deviceScoped would also drop it from the user's own backups, which should give it back on restore. Per-device by the maintainer's decision (settings-sync-scope, 2026-10-29). |
| `auto_commit_program_changes` | `dpv:NonPersonalData` | app user | shareable |  |
| `auto_size_perform_cards` | `dpv:NonPersonalData` | app user | **device-local** | Screen-bound: whether a Perform card should fit the screen depends on the screen, like perform_text_scale below. deviceLocal, not deviceScoped: it is withheld for what it means on another screen, not for what it contains, and deviceScoped would also drop it from the user's own backups, which should give it back on restore. Per-device by the maintainer's decision (settings-sync-scope, 2026-10-29). |
| `backup_reminder_cadence` | `dpv:NonPersonalData` | app user | shareable |  |
| `calendar_feed_url` | `dpv:PersonalData` | app user | **device-local** | The address of the online calendar the calendar import reads (#2352). Withheld for what it contains: a private calendar's secret address embeds an access token. deviceLocal, not deviceScoped: it means the same on another device. Never synced, so each device configures its own (one address per device, maintainer decision); kept out of backup files too, by the maintainer's decision (issue draft review, 2026-11-22), so a restore asks for it again (kBackupSettingsDenylist); redacted from diagnostics (collectSensitiveTerms) and never put into a message. |
| `calendar_import_on_startup` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `calendar_import_title_filter` | `dpv:NonPersonalData` | app user | shareable |  |
| `calendar_import_window_months` | `dpv:NonPersonalData` | app user | shareable |  |
| `calendar_last_result` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `calendar_startup_failures` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `calendar_startup_mode` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `calling_card_print` | `dpv:NonPersonalData` | app user | shareable | Whether calling cards are offered, the card size, whether they print several to a page, and the card layout: how the user likes their cards printed. The card stock is the same whichever device prints, and printing onto sheets is a habit more than a property of one printer, so it travels like any preference. The layout can hold free text the user typed for a text block; like walkthrough_snippets, that is configuration the user authored for their own use, classified by what the setting is for rather than by whatever words they choose to print. |
| `canonical_discouraged_terms` | `dpv:NonPersonalData` | app user | shareable |  |
| `canonical_figure_text` | `dpv:NonPersonalData` | app user | shareable |  |
| `capitalize_figures` | `dpv:NonPersonalData` | app user | shareable |  |
| `check_choreography` | `dpv:NonPersonalData` | app user | shareable |  |
| `collection_hidden_facets` | `dpv:NonPersonalData` | app user | shareable |  |
| `collection_tile_visible_fields` | `dpv:NonPersonalData` | app user | shareable |  |
| `colour_dance_theme` | `dpv:NonPersonalData` | app user | shareable |  |
| `compound_shorthands` | `dpv:NonPersonalData` | app user | shareable | The user's shorthands for their own compound figures (#709): tokens they chose, a figure's id and name, and values. Shareable like the figure shorthands; held back until every device can read it (SyncCapabilityPolicy.build). |
| `confirm_before_delete` | `dpv:NonPersonalData` | app user | shareable |  |
| `confirm_perform_exit` | `dpv:NonPersonalData` | app user | shareable | Whether leaving Perform asks first. A habit of the caller rather than a property of the screen, like confirm_before_delete, so it travels with their other preferences; unlike auto_size_perform_cards it does not depend on screen size. |
| `custom_dialects` | `dpv:NonPersonalData` | app user | shareable |  |
| `custom_dialects_ecd` | `dpv:NonPersonalData` | app user | shareable |  |
| `custom_dialects_square` | `dpv:NonPersonalData` | app user | shareable |  |
| `custom_fields.sharing.disclosed` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `custom_themes` | `dpv:NonPersonalData` | app user | shareable |  |
| `dance_details_side_panel` | `dpv:NonPersonalData` | app user | shareable |  |
| `date_format` | `dpv:NonPersonalData` | app user | shareable |  |
| `date_format_custom` | `dpv:NonPersonalData` | app user | shareable |  |
| `decimal_turns` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_collection_sort` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_collection_sort_direction` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_dance_detail_rendering` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_dance_figures_template` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_dance_form` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_dance_formation_shape` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_dance_phrase_structure` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_dance_progression` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_import_tag_names` | `dpv:NonPersonalData` | app user | shareable | User-chosen list of tag names added to dances imported on their own. The names reference the user's own tags by their natural key, so it survives tag re-identification on sync and merge restore; names with no live tag are ignored. |
| `default_meanwhile_side_figures` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_modifier_figures` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_move_param_overrides` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_program_band` | `pd:Name` | app user | shareable | A performer name the user pre-fills onto new programs — most often their own band. Personal data, shareable for the same reason as programs.band. |
| `default_program_caller` | `pd:Name` | app user | shareable | A performer name the user pre-fills onto new programs — most often themselves. Personal data, shareable for the same reason as programs.caller. |
| `default_program_sort` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_program_sort_direction` | `dpv:NonPersonalData` | app user | shareable |  |
| `default_starting_program` | `dpv:NonPersonalData` | app user | shareable | Legacy user-authored semantic slot template for manually created programs (the Starting program). No longer written: it is shown as the first program template and copied into one at the user's first change to their templates (#2337), and left in place so a device on an older build keeps it. It contains selected dance references and caller notes, so it travels with the user preference in local backups. |
| `ecd_convert_prompt_dismissed` | `dpv:NonPersonalData` | — | **device-local** | No longer read or written by this version (the on-launch "convert ECD-tagged dances" prompt was retired). Kept classified, and in the backup settings schema, so older builds and backups that still carry it round-trip it unchanged; non-shareable installation state retained in a user-controlled local backup, but not sent to project infrastructure. |
| `event_rule_order` | `dpv:NonPersonalData` | app user | shareable |  |
| `event_rules_check_perform_swap` | `dpv:NonPersonalData` | app user | shareable |  |
| `event_rules_enabled` | `dpv:NonPersonalData` | app user | shareable |  |
| `figure_count_format_contra` | `dpv:NonPersonalData` | app user | shareable |  |
| `figure_count_format_ecd` | `dpv:NonPersonalData` | app user | shareable |  |
| `figure_count_format_square` | `dpv:NonPersonalData` | app user | shareable |  |
| `first_day_of_week` | `dpv:NonPersonalData` | app user | shareable |  |
| `formation_color_overrides` | `dpv:NonPersonalData` | app user | shareable |  |
| `free_text_entry` | `dpv:NonPersonalData` | app user | shareable | No longer read or written by this version (the dance editor always has free-text entry). Kept classified and travelling so older-version peers and backups, which still use it, round-trip it unchanged. |
| `history_order_ignore_undated` | `dpv:NonPersonalData` | app user | shareable |  |
| `history_order_ignore_unperformed` | `dpv:NonPersonalData` | app user | shareable |  |
| `horizontal_top_nav` | `dpv:NonPersonalData` | app user | shareable |  |
| `horizontal_top_nav_size` | `dpv:NonPersonalData` | app user | shareable |  |
| `keep_bracketed_remarks` | `dpv:NonPersonalData` | app user | shareable |  |
| `last_backup_at` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `last_used_collection_sort` | `dpv:NonPersonalData` | app user | shareable |  |
| `last_used_collection_sort_direction` | `dpv:NonPersonalData` | app user | shareable |  |
| `last_used_dance_form` | `dpv:NonPersonalData` | app user | shareable |  |
| `last_used_program_sort` | `dpv:NonPersonalData` | app user | shareable |  |
| `last_used_program_sort_direction` | `dpv:NonPersonalData` | app user | shareable |  |
| `mark_all_sets_status` | `dpv:NonPersonalData` | app user | shareable | A behaviour preference: whether Mark all performed also sets the program's status (GIG-12). It names no person and holds no content, and it follows the caller rather than the screen, so it travels like the other calling-history rules beside it. |
| `matrix_exact_beat_collision` | `dpv:NonPersonalData` | app user | shareable |  |
| `no_backup_marker_written` | `dpv:NonPersonalData` | — | device-scoped | Records that this library has started beside the marker file this installation keeps outside device backup, so a library that has the flag and no marker was restored from a device backup, and gets a new Device Sync identity with sync turned off (sync-spec §3.3). Says something about this installation, not the user, and would be false on any other, so it never syncs and is left out of backup files. A device backup that copies the database does carry it: that is how the restored copy is recognised. |
| `numbered_part_headings` | `dpv:NonPersonalData` | app user | shareable |  |
| `perform_canonical_view` | `dpv:NonPersonalData` | app user | shareable | No longer read or written by this version (Perform lost its canonical toggle). Kept classified and travelling so older-version peers and backups, which still use it, round-trip it unchanged. |
| `perform_stage_mode` | `dpv:NonPersonalData` | app user | **device-local** | Screen-bound: the stage theme is chosen for the lighting a screen is read under, like perform_text_scale below. deviceLocal, not deviceScoped: it is withheld for what it means on another screen, not for what it contains, and deviceScoped would also drop it from the user's own backups, which should give it back on restore. Per-device by the maintainer's decision (settings-sync-scope, 2026-10-29). |
| `perform_swap_defaults` | `dpv:NonPersonalData` | app user | shareable |  |
| `perform_text_scale` | `dpv:NonPersonalData` | app user | **device-local** | Tuned to the screen it was set on. A scale chosen for a phone held at arm's length is wrong on a laptop driving a projector, but it may travel in a user-controlled local backup. |
| `program_dance_share_fields` | `dpv:NonPersonalData` | app user | shareable |  |
| `program_matrix_columns` | `dpv:NonPersonalData` | app user | shareable |  |
| `program_template_default` | `dpv:NonPersonalData` | app user | shareable |  |
| `program_template_order` | `dpv:NonPersonalData` | app user | shareable |  |
| `recency_require_event_date` | `dpv:NonPersonalData` | app user | shareable |  |
| `recency_require_performed` | `dpv:NonPersonalData` | app user | shareable |  |
| `reduce_motion` | `dpv:NonPersonalData` | app user | **device-local** | Screen-bound: an override set against one screen or one device's system Reduce Motion setting is not an answer for another. deviceLocal, not deviceScoped: it is withheld for what it means on another screen, not for what it contains, and deviceScoped would also drop it from the user's own backups, which should give it back on restore. Per-device by the maintainer's decision (settings-sync-scope, 2026-10-29). |
| `repeated_dance_handling` | `dpv:NonPersonalData` | app user | **device-local** | What the program builder does with a dance the program already holds. A new installation writes this on its first launch, so synced it would carry the newest timestamp and replace what the owner chose on their other devices. deviceLocal, not deviceScoped: a backup should give it back on restore. Keeping it off sync is the implementer's call, not a maintainer decision. |
| `require_event_date_for_history` | `dpv:NonPersonalData` | app user | shareable |  |
| `require_performed_for_history` | `dpv:NonPersonalData` | app user | shareable |  |
| `seed.initialCollection.completed` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `set_list_color_coding` | `dpv:NonPersonalData` | app user | shareable |  |
| `share_set_list_include_caller_band` | `dpv:NonPersonalData` | app user | shareable | A behaviour preference: whether a shared or copied set list (the text export) includes the caller and band. It names no person and holds no content. It never governs the .ccshare or JSON bundle, which always carries the whole program, and it follows the caller rather than the screen, so it travels like the other sharing preferences. |
| `share_set_list_include_date_venue` | `dpv:NonPersonalData` | app user | shareable | A behaviour preference: whether a shared or copied set list (the text export) includes the date, the program's start, end and lesson times, and the venue. It names no person and holds no content. It never governs the .ccshare or JSON bundle, which always carries the whole program, and it follows the caller rather than the screen, so it travels like the other sharing preferences. |
| `share_set_list_include_title` | `dpv:NonPersonalData` | app user | shareable | A behaviour preference: whether a shared or copied set list (the text export) includes the program title. It names no person and holds no content. It never governs the .ccshare or JSON bundle, which always carries the whole program, and it follows the caller rather than the screen, so it travels like the other sharing preferences. |
| `shorthand_mappings` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_custom_figures` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_glossary` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_individual_perform_timer` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_performed_toggles` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_program_pay` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_program_slot_caller_notes` | `dpv:NonPersonalData` | app user | shareable |  |
| `show_repertoire_dashboard` | `dpv:NonPersonalData` | app user | shareable |  |
| `soft_delete_retention_days` | `dpv:NonPersonalData` | app user | shareable |  |
| `sort_ignore_articles` | `dpv:NonPersonalData` | app user | shareable |  |
| `suggestion_settings` | `dpv:NonPersonalData` | app user | shareable | The user's chosen weights for the program builder's Suggested sort (Off / A little / A lot per factor, the difficulty curve's shape and the venue window), plus a reserved list of preferences that will hold saved-search ids. How the user likes dances suggested, the same on every device, so it travels like any preference. Ranking reads calling history and venues locally and stores nothing. |
| `suggestions_enabled` | `dpv:NonPersonalData` | app user | shareable |  |
| `suggestions_in_perform_swap` | `dpv:NonPersonalData` | app user | shareable |  |
| `sync_device_id` | `dpv:NonPersonalData` | — | **protocol-identifier** | Opaque per-attachment routing identifier, minted anew each time the device attaches so that the identifier itself never links one attachment to the next. Synced content and its blob hashes can still be correlated by the operator; this removes only the identifier as a link. It must travel in protocol metadata but must never be adopted from another device or restored from a backup file. A device backup copies it with the rest of the database; on Android and iOS, start-up erases it in a library it recognises as restored from a device backup, which needs the library to have started on such a build before the backup was taken (restored_copy_check.dart, sync-spec §3.3). Not on a desktop. |
| `sync_enabled` | `dpv:NonPersonalData` | — | device-scoped | Per-installation Device Sync consent. Never synced and never restored from a backup file: consent given on one device is not consent on another. A device backup copies it with the rest of the database; on Android and iOS, start-up turns it off in a library it recognises as restored from a device backup, which needs the library to have started on such a build before the backup was taken (restored_copy_check.dart, sync-spec §3.3). Not on a desktop. |
| `sync_endpoint` | `dpv:NonPersonalData` | — | device-scoped | The Athenaeum server this installation pairs and syncs with. Never synced, because a synced endpoint would let one device silently redirect another, and never restored from a backup. |
| `sync_exclude_imports` | `dpv:NonPersonalData` | — | device-scoped | Per-installation toggle that trims what this device publishes. It is a statement about this device's upload budget, not the library, so it never syncs or travels in a backup. |
| `sync_id` | `dpv:PersonalData` | app user | **store-address** | The address of the shared store this device syncs with — in effect a path on the sync server, which is how the server handles it. It is not a credential and not a secret: the user is expected to hand it to another person so the two can sync together. Being user-chosen it may contain personal information, so it leaves the device over the network only to the configured sync origin, and is never recoverably retained or logged by the server or a proxy — not because it is confidential, but because the operator has no use for it and it names where a user keeps their library. It is never adopted from a peer, which would repoint this device at another store. Local persistence is governed by this settings classification. The status surface can also show it and copy it to the system clipboard when the user asks, so the device that holds it can be joined by another without the phrase having been written down at pairing; that path is user-initiated and stays on the device. |
| `sync_last_success_at` | `dpv:NonPersonalData` | — | device-scoped | Time of this installation's last completed sync pass, used only for the local status surface and expiry warning. Never synced or restored from a backup. |
| `sync_last_used_fingerprint` | `dpv:PersonalData` | app user | device-scoped | A set of salted, slow verifiers for previously configured store addresses, used only to recognise one this device has already synced with after detach. They are salted and slow so the marker cannot be turned back into the address it stands for, which names where a user keeps their library; the derived values are never transmitted, adopted from a peer, or restored from a backup. |
| `sync_wifi_only` | `dpv:NonPersonalData` | — | device-scoped | Per-installation preference to sync only on WiFi. It is a statement about this device's connection, so it never syncs or travels in a backup. |
| `theme_mode` | `dpv:NonPersonalData` | app user | shareable |  |
| `track_history_for_all_callers` | `dpv:NonPersonalData` | app user | shareable |  |
| `undo_prompt_seconds` | `dpv:NonPersonalData` | app user | shareable |  |
| `update_auto_check` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `update_beta_channel` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `update_dismissed_version` | `dpv:NonPersonalData` | — | **device-local** | Non-shareable installation state intentionally retained in a user-controlled local backup, but not sent to project infrastructure. |
| `update_retirement_notice` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |
| `user_figure_shorthands` | `dpv:NonPersonalData` | app user | shareable | The user's shorthands for their own new figures (#1023): tokens they chose, a figure's id and name, values and beats. Classified as compound_shorthands is (the implementer's call, following that precedent): content the user authored for themselves, naming no one else. Held back until every device can read the figures themselves (glossary.v2, SyncCapabilityPolicy.build). |
| `venue_call_count` | `dpv:NonPersonalData` | app user | shareable |  |
| `venue_entity_mode` | `dpv:NonPersonalData` | app user | shareable |  |
| `verbose_figure_rendering` | `dpv:NonPersonalData` | app user | shareable |  |
| `walkthrough_snippets` | `dpv:NonPersonalData` | app user | shareable |  |
| `weekends_and_series_enabled` | `dpv:NonPersonalData` | app user | shareable |  |
| `window_frame` | `dpv:NonPersonalData` | — | device-scoped | Belongs to this installation, not the user. Applying it on another device would be wrong rather than merely useless. |

### Settings key prefixes

Some settings-table keys are built at runtime from a per-entity suffix rather than declared as an exact key (`editor_draft:<id>`), so they cannot appear in the table above. Each prefix below classifies every key it matches; `classifySettingsKey` resolves the longest matching prefix.

**7 settings key prefixes**: 5 shareable, 2 device-scoped. 0 personal data by category.

| Key prefix | Category | Subject | Egress | Why |
| --- | --- | --- | --- | --- |
| `editor_draft:` | `dpv:NonPersonalData` | app user | device-scoped | Transient dance-editor autosave draft, keyed per dance (editor_draft:<id>, or editor_draft:new:<editor id> for a dance not yet saved). Unsaved user-authored choreography text that must never leave this device by any route, including a local backup file — see backup_service.dart. The device's own backup copies it with the rest of the database, a known gap recorded on EgressClass. |
| `program_editor_draft:` | `dpv:NonPersonalData` | app user | device-scoped | Transient program-editor autosave draft, keyed per program (program_editor_draft:<id>, or program_editor_draft:new:<editor id> for a program not yet saved). Same rationale as editor_draft:. |
| `program_template:` | `dpv:NonPersonalData` | app user | shareable | A user-authored program template (program_template:<id>): its name and an ordered list of slots — dance references, caller notes, breaks and free text, which can contain whatever the caller types, and slot rules (#2338), each a label the caller types and a reference to one of their own saved searches (the id of a saved_search: value) — and the ids of the event rules (#2342) a program made from it starts with, references to the caller's own event_rules rows, which are classified there. The user's own planning data; it syncs to their devices and travels in local backups, like the Starting program it replaces. |
| `saved_search:` | `dpv:NonPersonalData` | app user | shareable | One saved search per key (saved_search:<id>): the user's own search text, filters and sort under a name they chose, with the ids of their tags, authors, sources, difficulty levels, venue records, custom fields and figures of their own, and the folded text of a venue typed by name (text:<venue>). Their own configuration, which follows them to their other devices. The search text and custom-field values are free text the user typed, so they can contain a name (an Author search for a choreographer): the subject is the app user, whose search it is, as the maintainer classified it, and nothing else here names anyone. A deletion is a tombstone that keeps the value until the record is purged. Held back from peers until every device advertises savedSearches.v1. |
| `sync_capabilities:` | `dpv:NonPersonalData` | — | shareable | Sync protocol metadata, keyed per attachment (sync_capabilities:<deviceId>): the names of the sync capabilities the device's build understands, nothing about the user. Travels so every device can see what the others can read (#709 capability gate). The device id in the key is the same protocolIdentifier every manifest already carries. Never restored from a backup (backup_service.dart denylists the prefix), since only its own device may write it, apart from the tombstone written when a device is removed from the store. Erased, not tombstoned, on detach (SyncLocalRepository.clearOnDetach), so the device ids of a store this device has left never reach the next one. |
| `wording_lesson:` | `dpv:NonPersonalData` | app user | shareable | One lesson per key (wording_lesson:<id>): a line of a dance as the caller wrote it, the figures they said it means, whether it is only for that line, the dance form and when it was taught. The line, and a note or a wording in its figures, are free text the user typed, so they can contain a name: the subject is the app user, whose configuration it is, and it is classified as saved_search: is (the maintainer's decision, ADR-015 §8, question 8). It follows them to their other devices and into their backups, never into a file they share with others, which holds no settings. A deletion is a tombstone that keeps the value until the record is purged. Held back from peers until every device advertises wordingLessons.v1. |
| `wording_lesson_used:` | `dpv:NonPersonalData` | app user | shareable | One date per lesson (wording_lesson_used:<id>): the day it last read a line, with no time, and not which line or which dance. It is written at most once a week for each lesson, to offer the caller those they no longer use when the list is nearly full. It says when the user worked on a dance, to within a week, and nothing of anyone else. Like the lesson it is for, it follows them to their other devices and into their backups, never into a file they share with others (the maintainer's decision, ADR-015 §8, question 17). Deleted with its lesson, unless another device first used that before it knew of the deletion; the tombstone keeps the date until the record is purged. Held back from peers until every device advertises wordingLessons.v1. |

<!-- END GENERATED: field-catalogue -->
