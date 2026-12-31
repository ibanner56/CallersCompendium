# Design: Import pipeline

*Roadmap item 1.10 · v0.1 (2026-07-10). Covers the source-adapter framework
(6.1) and per-source plans (6.2–6.6).*

<!-- section-index -->
> **Section index.** This document is long — read the section you
> need rather than the whole file. Follow the
> anchor. Keep this index current when you add or retitle a section.

- [Pipeline](#pipeline)
- [Author resolution (resolve-or-create seam)](#author-resolution-resolve-or-create-seam)
  - [Multi-author tokenization (issue #685)](#multi-author-tokenization-issue-685)
  - [Dedupe confident-match guarantee (issue #685)](#dedupe-confident-match-guarantee-issue-685)
  - [Re-import replaces only the choreography (INTAKE-7)](#re-import-replaces-only-the-choreography-intake-7)
  - [Possible matches under another title (issue #1907)](#possible-matches-under-another-title-issue-1907)
  - [Program-import path (issue #685)](#program-import-path-issue-685)
- [Sources](#sources)
  - [1. CallersBox — by link (primary)](#1-callersbox--by-link-primary)
  - [2. Caller's Companion migration (6.5)](#2-callers-companion-migration-65)
  - [3. ContraDB (6.4)](#3-contradb-64)
  - [Pass-list shorthands: grand right and left, weave the ring and weave the line (#295)](#pass-list-shorthands-grand-right-and-left-weave-the-ring-and-weave-the-line-295)
  - [Caller's Box T6 batch D: either-or, `Modified`, formation prefixes and trailing clauses](#callers-box-t6-batch-d-either-or-modified-formation-prefixes-and-trailing-clauses)
  - [Caller's Box facing and shape lines (survey family T5)](#callers-box-facing-and-shape-lines-survey-family-t5)
  - [Caller's Box T6 batch E: pull by turning, mad robin around, slices, hole-in-the-wall, couple heys](#callers-box-t6-batch-e-pull-by-turning-mad-robin-around-slices-hole-in-the-wall-couple-heys)
  - [Caller's Box relational trailers (survey family S8)](#callers-box-relational-trailers-survey-family-s8)
  - [Caller's Box broken heys (survey family S10)](#callers-box-broken-heys-survey-family-s10)
  - [Caller's Box glossed headings (survey family S7, batch F)](#callers-box-glossed-headings-survey-family-s7-batch-f)
  - [Caller's Box two heys for three at once (survey family T6, row 8)](#callers-box-two-heys-for-three-at-once-survey-family-t6-row-8)
  - [Caller's Box loops (survey family T6, row 23)](#callers-box-loops-survey-family-t6-row-23)
  - [A hall walk's closing facing (#2911)](#a-hall-walks-closing-facing-2911)
  - [4. Generic JSON (6.6)](#4-generic-json-66)
  - [Signed published collections (#862)](#signed-published-collections-862)
  - [5. A list of titles (#823)](#5-a-list-of-titles-823)
  - [6. A spreadsheet (CSV) (#2329)](#6-a-spreadsheet-csv-2329)
  - [7. A text or Markdown file (#2330)](#7-a-text-or-markdown-file-2330)
  - [8. A Dance Organiser database (#2806)](#8-a-dance-organiser-database-2806)
  - [Simultaneous-action fan-out (`meanwhile`) (#591/#572)](#simultaneous-action-fan-out-meanwhile-591572)
  - [Shared free-text figure parser (cross-cutting)](#shared-free-text-figure-parser-cross-cutting)
  - [Balance-a-wave lines (CallersBox, #295 / taxonomy v21)](#balance-a-wave-lines-callersbox-295--taxonomy-v21)
- [Error handling & testing](#error-handling--testing)
<!-- /section-index -->

## Pipeline

Every import, regardless of source, flows through the same stages:

```
fetch → RawRecord → parse → StructuredDraft → canonicalize → dedupe → review → commit
```

| Stage | Contract |
|---|---|
| **fetch** | Adapter obtains bytes (file pick, URL, snapshot archive). Never blocks on network for local work. |
| **RawRecord** | Source-native payload preserved verbatim in memory + source id/version. The payload feeds `parse` and is **not persisted** — it was stored in `provenance.raw_payload` until schema v21 dropped that column (#781), because nothing read it back. Re-import dedupes on `(source, externalId)` and re-fetches from the source, so it needs no stored copy. |
| **parse** | Adapter maps fields and parses figures into structured `Figure[]`. **Parsing never fails a dance**: any unparseable figure line becomes a `custom` figure carrying its beats and text. A dance can arrive 100% custom and still be searchable. A recognizer *bug* is not an unparseable line: an `Error` (`StateError`, `RangeError`, a failed cast) in a figure reader falls back to custom in a release build, but is rethrown while assertions are on (`dart test`, debug builds), so a test fails instead of every line it touches quietly going custom (#2998; `rethrowRecognizerError`). An `Exception` always falls back. Through an adapter, the pipeline's own per-record guard turns that rethrown `Error` into a parse error row for the record (a test sees the error row, not a thrown `Error`). |
| **canonicalize** | Free text through the dialect `canonicalize()` chokepoint; terms/synonyms (incl. legacy "gypsy") mapped to canonical vocabulary; recognized formation strings map to the enum, with only source-specific detail retained separately. |
| **dedupe** | Match by (source, externalId) first — re-import replaces only the matched dance's choreography (figures, formation, progression, with the form, meter, key and phrase structure they need) and updates its provenance; see *Re-import replaces only the choreography*. Otherwise fuzzy (NFC-composed, normalized title + author) → user chooses link/duplicate/skip, or variation for a confident match whose figures differ (#686). Each title is keyed as written and with any trailing article fronted (`dedupeTitleKeys`, #1976), and two titles match exactly when their keys overlap: a library dance stored as "Bastringue, La" matches an incoming "La Bastringue", while "Thanks, Les" still matches "Thanks Les". A title with a Caller's Companion date padded onto it (two or more spaces, then a year: `splitCcNameTail`) is keyed without the date too, fronted or not, so a dance imported as "Jack's Maggot   1702" before the importer took the date off matches the same dance pasted again as "Jack's Maggot" (implementer's call; the possible-match core keys drop the date the same way). In the fuzzy tier, only exactness uses the fronted and dateless keys: an exact entry scores as the same title, and every other entry is scored on the titles as written, so a near-miss is no closer for its article. `normalizeTitle` itself, the sync key, is unchanged. A title that normalizes to nothing (non-Latin or punctuation-only — `normalizeTitle` keeps `[a-z0-9]`) is never scored against another and never auto-linked: it carries no identity signal, and `'' == ''` once scored every such dance 1.0 against every other. The review screen labels a row whose title has letters but an empty key **Couldn't check for duplicates**, and **Skip all possible matches** sweeps it (#3119, the maintainer's option A, UI only). The index is a pre-batch snapshot, so `plan` also tracks `(source, externalId)` within the batch: a repeat is dropped and the kept record carries a `duplicate_external_id_in_batch` warning, so one batch can never commit two dances under one provenance key. Free-text imports feed their raw author names (see *Author resolution*) into this signal. An exact-normalized-title match with an overlapping tokenized author set is always a **confident match** (`DedupeCandidate.confident` / `DedupeVerdict.hasConfidentMatch`, issue #685) — it is guaranteed to surface as `ambiguous` regardless of how the score threshold is tuned, so inconsistent author-string formatting across sources can never silently resolve to `isNew`. Non-interactive callers never silently duplicate a confident match whose figures are identical: the title-list program import skips it, and the ContraDB program import links its slot to the existing dance (INTAKE-3; see *Program-import path*). Below the fuzzy tier, `DedupeVerdict.possibleMatchIds` lists dances that are **possibly** the same under a differently written title (see *Possible matches under another title*); it never changes the verdict. |
| **review** | Batch imports land in a review queue: per-dance parse quality score (% structured vs unrecognized figures), side-by-side raw vs parsed. *As shipped (2026-12-22):* a row shows how many of its figures structured, its metadata and its import notes; the raw source text is not shown beside them. Each row carries its own choice (new / re-import / link / duplicate / variation / skip); a re-import match or possible match defaults to **skip** (#446), and bulk controls set every matched dance to Re-import or Skip and every possible match to Skip in one tap. A row whose only matches are *possible matches under another title* (#1907) is not a possible match in this sense: it keeps the **new** default and the bulk controls leave it alone. Two warnings count the existing dances a commit would change: one the dances links replace, one the dances re-imports update (only their choreography, and how many of them also take the title and credit). A target named by both counts as replaced. Nothing silently mutates existing user data. |
| **commit** | Per-record: each dance commits in its own transaction and a failing record is rolled back on a best-effort basis (author writes and variation link-backs are separate operations, and a cleanup that itself fails leaves rows behind that Undo can remove); the batch as a whole is not one transaction. The commit reports `(done, total)` per record; the review screen shows that count while the dances of a generic, `.USR`, spreadsheet, published-collection or Dance Organiser commit are written, then an indeterminate spinner over "Finishing the import…" (`importReviewCommitFinishing`, announced like the count) once they are all written, as a `.USR` file's sets and a Dance Organiser file's events follow uncounted. Commits without progress callbacks show an indeterminate spinner with "Saving the shared collection…" (`sharedImportSaving`) for shared bundles, or "Finishing the import…" for a batch with no dances and per-row Edit; counts and statuses are localized live regions. Provenance row written (except for a spreadsheet's rows, which record none: see *6. A spreadsheet*); author names resolved to `Choreographer` associations (see *Author resolution*); import session log kept for undo, which reverts the records that did commit. A draft's links are in the source's id space (a shared file carries the sender's link ids and dance ids), so each gets a fresh id. A related-dance link names its target by the target's external id (the generic JSON and published-collection adapters rewrite the file's dance id to the target's record key when the file carries the target), and is added only after the whole batch is written: to the dance the batch wrote under that key, else a live dance already received from the same source under it, else a live dance whose id it is (a file this library wrote). One that resolves to neither is left out with an `archive_related_dance_unresolved` note on `ImportSession.issues`, which the import result lists with the rest of the commit's notes. |

Adapters implement a small interface (`discover() / fetch() / parse()`) in the
pure-Dart core → each adapter unit-tested against fixture files.

Between **parse** and **canonicalize**, `ImportPipeline.plan`'s `reparse` reads the
lines a draft has as `importGap` customs again (`StructuredDraft.reparsedBy`). The
app passes what the caller has taught it
([ADR-015](../adr/015-learning-a-callers-wordings.md) §5), which is asked about
those lines only and never for a published source (`hasCallersOwnLines`). The
draft's labels, repeated passages and quality score are those of the figures it
has then, so the review counts them as structured, and dedupe compares them.

## Author resolution (resolve-or-create seam)

Free-text sources (CallersBox, ContraDB — JSON and HTML — and Caller's Companion
text + `.USR`) supply author/choreographer **names**, not stable ids. Each adapter
carries those names verbatim on `StructuredDraft.authorNames` (in order, blanks
dropped) and **never fabricates ids** — names are data, not a parse failure. The
pipeline resolves them to real `Choreographer` associations (`Dance.authorIds`) at
**commit**:

### Multi-author tokenization (issue #685)

Every adapter that can carry more than one name in a single field (a
choreographer string, an `Authors[]` array element, a "by" line, `Author1`/
`Author2`) routes through **one** canonical splitter,
`splitAuthorNames()` (`packages/compendium_core/lib/src/imports/author_tokenizer.dart`),
instead of each adapter doing its own ad hoc split. Before this fix, mismatched
per-adapter tokenization (or no splitting at all) could make a re-imported
dance's author set score `0` similarity against the same dance already in the
collection — and combined with any title variance, that was enough to fall
below the dedupe threshold and silently create a duplicate.

`splitAuthorNames()` policy:

1. **Comma pass with suffix protection** — plain (non-regex) comma split,
   but a leading fragment that looks like a name suffix (`Jr`, `Sr`, `II`,
   `III`, `IV`, case-insensitive, optional trailing `.`) is re-attached to the
   previous name instead of starting a new author (`"Jane Doe, Jr."` stays one
   name; `"Jane Doe, Jr. and Bob Smith"` → `["Jane Doe, Jr.", "Bob Smith"]`).
   This is a deliberate trade-off: it protects the common suffix case at the
   cost of never treating an *actual* two-name comma-list entry as ambiguous
   with a suffix — accepted per the issue.
2. **Other-delimiter pass** — each comma-fragment is further split on `/`,
   `&`, `+`, `;`, or the whole words `and`/`with` (case-insensitive,
   word-boundary — so `Andy Davis` or `Ann Withers` are not over-split). The
   delimiter regex is a single fixed alternation with no repetition on
   attacker-controlled input, so it is **linear-time / ReDoS-safe** by
   construction (no nested or overlapping quantifiers).
3. Each resulting token is trimmed, re-sanitized (`sanitizeImportedText`,
   preserving the existing bidi/zero-width stripping from #444/#611 — a
   hostile field can't hide a spoofing character inside what used to be one
   opaque blob before splitting exposed the substring boundaries), and empty
   tokens are dropped.
4. Tokens are de-duplicated case/whitespace-insensitively within one call
   (first-seen casing wins), preserving order.
5. **Caps, never throws.** Each raw field is capped at `maxFieldLength`
   (default 500) chars before splitting, and the combined author list per
   record is capped at `maxAuthorsPerRecord` (default 20). Either cap firing
   truncates (rather than raising) and appends a non-fatal `ImportIssue`
   (`author_field_truncated` / `author_count_capped`) — untrusted remote
   input can never crash or hang an import (OWASP: fail closed, no raw
   parser detail surfaced to the UI).
6. The **raw, unsplit** field stays verbatim in `RawRecord.payload` while the
   import runs; it is not persisted (schema v21, #781). Splitting only affects
   the derived `authorNames`, and a re-import reads the field from the source
   again.

Acceptance: the same multi-author dance imported from Caller's Box (an
`Authors[]` array) and from ContraDB (a single combined string) now normalizes
to the **same** author set, so dedupe's author-overlap signal is consistent
across sources regardless of which adapter produced it.

**Caller's Companion "and others" (#1976).** Before splitting, the Caller's
Companion mapping (`mapCallersCompanionDance`, both the `.USR` columns and the
pasted "by" line) takes an unnamed-others credit off its author fields with
`peelUnnamedOthers()`: `And Others`, `& others`, `et al.`, a bare `Others`, or
one ending a field (`Rick Mohr and others.`, `Rick Mohr (and others)`). The
named authors are credited and the dance gets a `Choreography: Rick Mohr and
others` calling-notes line (`Choreography: others, not named` when nobody is
named), so no choreographer called "Others" is made. Scoping it to CC was the
implementer's choice, not the maintainer's: the decision was made on a CC
issue, and `splitAuthorNames` is shared, so ContraDB and The Caller's Box still
split "X and others" into `X` and `others`. The author set for dedupe
still overlaps across sources on the named authors.

- **Matching policy — exact, normalized, conservative.** A name matches an existing
  `Choreographer` iff its normalized form (NFC composition → trim → collapse
  internal whitespace → lowercase) equals an existing row's normalized name.
  **Punctuation is significant**
  (never stripped) and there is **no fuzzy matching** (v1): a wrong merge
  (miscrediting a dance) is worse than an occasional near-duplicate row. The seeded
  `Traditional`/`Unknown` rows are ordinary rows — a name normalizing to them
  matches and is reused, with no special-casing.
- **Create path.** A name with no match mints a new id and inserts a name-only
  `Choreographer` (no website/email). Blank/whitespace-only names are skipped
  entirely; a name repeated within one record collapses to a single authorship
  entry.
- **Batch de-dup.** A single normalized-name → id map is seeded from the collection
  at the start of a commit and newly-created ids are added to it live, so two dances
  crediting the same new author in one batch resolve to **one** created row.
- **Link replaces authors; re-import keeps them.** Because a link overwrites the
  dance's content wholesale, it also **replaces** the resolved author list — a
  manually-added co-author on the target dance is dropped. A re-import replaces
  only the choreography (see *Re-import replaces only the choreography*), so it
  keeps the dance's authors and resolves none of the record's names: a
  choreographer created for it would credit no dance. A re-import row with
  **Also update title and credit** ticked resolves them as a link does, and
  takes them.
- **Undo.** The import session tracks the ids of choreographers it created. Undo
  hard-deletes inserted dances (cascading away their `dance_authors` rows) and
  restores updated dances, then removes each created choreographer — but only those
  no surviving dance still references (the repository's referenced-guard is
  respected). Pre-existing choreographers are never touched. A record a Device
  Sync pass has already published (the undo window can outlast one) is
  tombstoned instead of erased, so peers receive the deletion
  (`sync-spec.md` §3.1); unpublished records are still erased. A venue a
  surviving program row still names, the tombstoned import program included,
  is kept live either way.
- **`callingNotes` behavior change.** Author names are **no longer folded** into
  `Dance.callingNotes` (except the Caller's Companion `Choreography: … and
  others` line, above, which records a credit no choreographer row can hold;
  #1976), and the old per-name `*_unresolved` info issues are removed;
  authorship now lives in `Dance.authorIds`. The per-record resolution outcome
  (matched vs created, per name) is surfaced structurally on
  `CommittedRecord.authorResolutions` for the review step.

### Dedupe confident-match guarantee (issue #685)

`DedupeIndex.fuzzyMatches` always includes a candidate whose normalized title
is exactly equal to the incoming record's (a shared `dedupeTitleKeys` key: the
title as written, with a trailing article fronted, #1976, or without a padded
Caller's Companion date) **and** whose tokenized author set
intersects it (`DedupeCandidate.confident = true`), even when its combined
score would otherwise fall under the active threshold. `DedupeVerdict.
hasConfidentMatch` exposes this at the verdict level. This is a deliberate,
future-proofed guarantee, not a threshold-tuning accident: an exact-title +
shared-author pair can never resolve to `isNew` (and therefore never silently
duplicate), regardless of how differently the two sides' author strings were
formatted or tokenized upstream.

**How the scan finds it, and what it skips.** `DedupeIndex` keeps an exact map
from each title key (`dedupeTitleKeys`, never empty) to the entries carrying
it, built once at construction. Confident matches can only come from that map,
because confidence requires a shared key; those entries are always scored. Every
other entry is scored only if it can still reach the threshold: Levenshtein
distance is at least the length difference, so
`titleSim <= 1 - |la - lb| / max(la, lb)`, and the combined score is at most
`0.8 * that + 0.2` when both author sets are non-empty (at most `that`
otherwise). A pair whose bound is under the threshold is skipped without
scoring. The skip is pure: it never re-scores or reorders, so candidates,
scores and order are identical to scanning every entry (pinned by the
randomised equivalence tests in `dedupe_test.dart`), and the guarantee above is
unchanged. `ImportPipeline.plan` yields to the event loop between records in
this loop as in the parse loop, so a large batch does not freeze the UI.

- **Interactive path unchanged.** `verdictFor`'s `isNew`/`ambiguous` branching
  and `ImportPipeline.commit`'s "no resolution supplied → skip" default are
  untouched — a confident candidate is, by construction, always present in
  the fuzzy list, so it can never fall through to `isNew` in the first place.
  The interactive review screen still lets the user resolve it (link /
  duplicate / skip) like any other `ambiguous` candidate, and since #686 as a
  variation when its figures differ.
- **Non-interactive path defaults to skip (Option 2, locked).** Callers with
  no user present to disambiguate (the program-import resolver, see below)
  treat `hasConfidentMatch` as a hard skip rather than importing a fresh
  dance or forcing a `duplicate()` resolution. *As shipped (2026-12-22):* that
  still holds for a match whose figures are identical, which is skipped or
  reused; one whose figures differ is imported as a variation of it (#686; for
  ContraDB, the maintainer, audit Q-3, 2026-11-05). *Program-import path* below
  covers a match whose figures cannot be read.
- **Several confident candidates (#3119).** Several editions of one dance
  can all be confident. The review computes the #686 comparison for each
  confident candidate against its own stored dance, and shows the one for the
  target the row has chosen (with only one differing candidate, it shows at
  once, until another target is chosen). Options whose targets share a title
  (ignoring runs of spaces) carry the target's credit, figure count and
  source, and so does the overwrite confirmation an Edit asks for. Targets
  that share all of those, or a same-title group where one target's facts
  could not be read, are offered for neither replace, link nor variation, as
  candidates or as possible title matches, and the row says why when that
  takes an option away. The commit and Undo were already by target id.
  Implementer's calls: no date is shown (a stored dance's dates are when it
  was saved here, not when its edition was written), and a withheld target
  loses its variation option too (its label would read alike, and it links
  the two dances). The comparison lines use
  `FigureRenderer.renderComparisonSummary`, which adds a stated hey `pass2`
  (F27 option A); `renderSummary`, which every other screen and export uses,
  is unchanged and pinned by a test. Showing the second pair there too would
  need the shared line reader (`parseFigureLinesFanOut`, behind
  `parseFreeTextFigureEntry` and the dance-card text reader) to read it back:
  today it keeps "- then partners pass left" as a note, and the spreadsheet
  reader shares it. An added line carries the
  incoming figure's note for the review to show on demand. Notes stay out of
  the canonical key (#686/#711). The non-interactive program imports still
  take the first confident candidate (the maintainer, on #3135: "program
  import stays as-is"), except that the ContraDB one first looks through all of
  them for a dance with identical figures (`confidentIdenticalMatchId`).
- **Several confident candidates in a single-dance online import (#3135).**
  The maintainer's decision: "importing from an online source should follow
  the new behavior". With two or more confident candidates and no resolution,
  `commitPreviewedOnlinePlan` returns
  `OnlineImportKind.needsConfidentMatchChoice` with their ids, writing
  nothing. `resolveAndImportOnline` lists them in a **Which of your dances is
  this?** dialog, each with the #3119 detail line where titles are shared,
  and withholds targets that look alike, using the same helpers as the
  review (`app/lib/src/data/import_target_facts.dart`). The chosen dance is
  compared with `compareWithOnlineTarget` and gets the #797 or #811 dialog for
  itself, so **Same dance**, the variation link and Undo act on its id. One
  confident candidate is asked about as before. Implementer's calls: a choose
  step before the existing dialogs, laid out like the #1907 possible-match
  dialog, rather than one combined dialog (it reuses both existing questions
  unchanged); and a same-source identical dance the user picks from several
  gets the #811 question instead of the silent second copy a lone match gets,
  since the user has just said it is that dance. A dance deleted while the
  choose dialog was open is not guessed at: the question is asked again
  about the dances left. When every match looks alike, the dialog says none
  can be chosen and offers only a new dance or Cancel.
- **Seam for #686.** `confident`/`hasConfidentMatch` is deliberately exposed
  as plain data with no UI/behavior branching baked into `dedupe.dart`. Issue
  #686's figure-diff "variation?" prompt (shipped: `figure_diff.dart`,
  `DedupeResolutionKind.variation`) is built on this same trigger, separate
  from the scoring logic.

### Re-import replaces only the choreography (INTAKE-7)

*Amended 2026-10-30.* A `CommitAction.reimport` — a record matched to a dance by
exact `(source, externalId)` — writes only the incoming **figures, formation and
progression** onto the matched dance, plus a fresh provenance row (the source
version, import time, permission and licence it now came from). Everything else
stays as the caller has it: title, authors, calling notes, walkthrough, status,
rating, tags, links, tunes, hook, custom fields, source citations and the rest.
The draft's links are not written, so a re-import holds none back for
related-dance resolution, and a `.USR` import adds no `Dance_Related` link to a
re-imported dance: one its batch re-imported, or one the review's **Import and
edit** re-imported earlier (named in `earlierReimportedCcIds`, *amended
2026-10-30*; before that, an `earlierDanceIds` entry did not say how it was
written, and such a dance still received the file's links).
`buildCcRelatedDanceLinks` takes the re-imported dances as
`skippedSourceDanceIds` and leaves out a pair whose source is one of them before
resolving its target, so no `cc_related_dance_unresolved` warning is raised for
a link that would be dropped anyway.

**Title and credit, per row** (*amended 2026-10-30*, maintainer decision "Ask
per import": "The review screen offers \"Also update title and credit\" as a
checkbox on re-import rows"). A re-import row offers **Also update title and
credit**, off by default. Ticked, the row's verdict is built as
`DedupeVerdict.reimport(id, alsoTitleAndCredit: true)`, and the commit also
takes the incoming title and the resolved author credit
(`withReimportedChoreography(alsoTitleAndCredit: true)`). Only credit resolved
from the record's author names is taken: unlike a create or a link, a draft
with no names does not fall back to its own `authorIds`, which are the
sender's ids and may name no choreographer here. An incoming record with no
resolved credit keeps the dance's. Ratings, tags, notes, links and status never
change. The choice rides on the verdict because the `.USR` and archive
importers rebuild each `ImportRecordPlan` before the pipeline commits it,
copying the verdict through. The implementer's calls, not the maintainer's:
- **One checkbox per row**, shown only while the row is set to Re-import. A
  single batch-wide box was the alternative; the decision names re-import
  *rows*, and one row can be a correction you want while another is not. The
  bulk Re-import / Skip controls keep each row's tick.
- **Never remembered between imports.** No setting stores it, so there is no
  privacy-registry entry. Remembering it would turn a per-import question into
  a standing overwrite of titles, which #446's "never a silent overwrite"
  default argues against.
- **Screen readers** hear it as one `CheckboxListTile`: the label, then a hint
  naming the dance it applies to ("Takes this file's title and author credit
  for "…""), then its state. Every re-import row has one, so the hint says
  which dance each box is for.
- The review's re-import warning and the Import and edit confirmation say what
  a re-import replaces, with the title and credit when ticked; a link keeps the
  "overwritten" / "Replace the existing dance now?" wording, which is still
  true of it. Those keys keep their names, since their meaning is unchanged; the
  re-import strings are new keys.

An unreadable incoming transcription keeps the saved figures, and so does one
that decoded to no figures (The Caller's Box serves none below its `full`
tier): a re-import never erases a transcription, an unreadable one included.

A share file's tags, custom-field definitions and published sources are
committed before the dances, as the archive references them
(`ShareMetadataImporter.commit`), reusing a live match or **reviving** a deleted
one, because a dance's write refuses an id that does not exist. *Amended
2026-10-30:* the archive importer first works out which rows will write a
dance (`resolveCommitAction` on each verdict and resolution: create,
duplicate, variation or link; not a re-import, which writes no tags, fields or
citations, and not a skip) and passes the archive ids those dances carry as
`ShareMetadataImporter.commit`'s `only`, so nothing else is created or revived.
Before this, a share whose matching rows were all re-imports or skips brought
back a tag the receiver had deleted. Reviving it and tombstoning it again
afterwards was rejected: the second deletion would carry a new stamp, which
outranks a peer's later revival in sync (sync-spec §6.4). After the dances and
programs are written, `ShareMetadataImporter.dropUnused` takes back what only a
row that then failed needed: a created entry is erased through the guarded
delete, a revived one tombstoned again (at `now`, as `undo` does), and the
ledger on the result names only what stayed. "Needed" is "carried by a dance
the commit writes", not the
repositories' `isInUse`, because a deleted tag keeps its joins: reviving it
showed it on the receiver's own dances again, which `isInUse` counts. The
`.USR` importer drops its unused definitions and sources the same way, by
`isInUse`, since it revives no tags. Dropping every created or revived entry no
written dance uses, including one the archive carries without any dance
referencing it, is the implementer's call; keeping such unreferenced entries
was the alternative, but a share file is built from its dances' metadata, and
the `.USR` path drops them too.

`withReimportedChoreography` (`compendium_core`) is the one helper both paths
use; the detail screen's **Re-import choreography** (`replaceDanceChoreography`,
moved into core from the app) adds a stale-preview check and writes no
provenance.

Figures and formation are written in their dance form's taxonomy, so the form
travels with them: when the incoming figures are taken, so is the incoming
form, and when they are not and the forms differ, the existing formation stays
too. Without this, a `.USR` dance imported as contra and re-imported as English
would hold ECD figures under a contra form. (Implementer's call for ADR-006 W6
part 3; the alternative, refusing a re-import whose form differs, would leave
the person no way to correct a wrong answer to the English question.)
When the incoming figures are taken, an empty meter or key is filled from
the incoming dance, because English figures are counted in bars of the meter;
a set one stays (implementer's call, keeping INTAKE-7's "never overwritten").
The standard phrase structure (`''`) is replaced by the incoming one the same
way, so a dance in 3/2 re-imported as English counts its phrases in 3-beat bars
(`4*8*3`) as a fresh import does, rather than labelling its figures against
16-beat phrases; a structure the dance already has stays (implementer's call
in the pre-release audit, finding C-01; the alternative, leaving the structure
for the person to set on each dance, kept the broken labels).
A re-import from a contra-only source (The Caller's Box, ContraDB) onto an
English dance makes it contra by the same rule, which drops its Barnes
reference, Starts-improper mark and tempo (only an English dance holds any
of them). The
dance page's re-import preview says so when the form will change, naming
those fields when the dance has them (`reimportFormChange` in the app's
`dance_reimport.dart`, read off `withReimportedChoreography`); the maintainer
chose the notice over keeping the reference (pre-release audit, finding
GAPC-02), and the tempo (#2969) is named the same way, in a sentence of its
own. A re-import never fills an empty tempo from the incoming dance, as it
never fills a Barnes reference: unlike the meter, no bar is counted by it
(Claude's call while implementing #2969). A stated beats per bar (#2970) is
dropped by a change of form too, and named in a sentence of its own. Within
English, it travels with the phrase structure it sets: a re-import takes the
incoming structure and the incoming count together, only onto a dance with
the standard structure that states no count; a dance with a count or a
structure of its own keeps both (the agent's call while implementing #2970:
the alternatives, filling the count like the meter or taking the structure
whatever the count, could each leave a count over a structure it did not
set, such as a 4/4 dance counted in 2 on `4*8*4`).

This applies to every source that reaches the pipeline: `.ccshare` and other
Compendium archives, published collections, Caller's Companion `.USR`, ContraDB
and The Caller's Box. For a published collection it means a newer version's
corrected notes do not reach a dance already imported, while its provenance
records the new version; a corrected title or credit does only on a row with
**Also update title and credit** ticked (above).

The maintainer chose the choreography-only update for batch re-import
(*batch-reimport*, 2026-10-29: "Batch re-import replaces only figures,
formation and progression, like the detail-page version") and then extended it
to archives (*R2-intake7-native*, 2026-10-30: "Every source, archives included.
Your own ratings, tags and notes are never overwritten by a re-import"). Before
this, a re-import rebuilt the dance wholesale from the draft, and sources that
carry no rating or tags (Caller's Box, ContraDB) erased them, as they did a
dance's links, which neither source carried then.

A **link** (`CommitAction.link`, a fuzzy match the caller chose to treat as the
same dance) still replaces the dance's content wholesale, with these
exceptions: it keeps the dance's **rating** whenever the incoming record
carries none (*B19 follow-up*, maintainer decision of 2026-10-30, "Keep my
rating"), and likewise its interpreters, interpretation date, other titles and
Barnes reference (implementer's call, extending the rating rule to fields many
sources never carry; the maintainer kept it on 23 November 2026), and its tempo
(#2969, the same call by Claude for the field added since), and its meter
and key (an agent's call in the pre-release audit, finding A1-04, like the
re-import, which keeps them too, though a re-import keeps a value the dance has
even when the record carries one, and a link takes the record's). Its square
fields (ADR-007 §8.1) are kept the same way, each while the record leaves it
at its default (this implementer's call, extending the same rule). A value the
record does carry replaces the existing one. The record's form still applies,
so a link to a record of a form other than ECD clears the Barnes reference
and the tempo, which only an ECD dance holds. A stated beats per bar
(#2970) is not kept this way: a link takes the record's phrase structure,
which the count sets, so it takes the record's count, or none (the agent's
call; keeping the linked-over dance's could leave it disagreeing with the
record's structure). The rule lives in
`_rebuildWithIdentity`'s `keepFrom`, beside the custom-field merge, so it holds
for every source that links: share files, archives, Caller's Box and `.USR`.
Otherwise a link is out of scope of the re-import decision. Provenance is refreshed on a re-import, unlike the detail-screen
path, because the record is the import's own: the choreography now on the dance
came from that version of the source. That is the implementer's call, not the
maintainer's; leaving the old provenance was the alternative, and it would keep
naming a version whose choreography the dance no longer holds.

### Possible matches under another title (issue #1907)

Archives write the same dance's title differently: The Caller's Box has
`A-1 Reel {variant}` where a Caller's Companion import has `A1 Reel (Imp Var)`.
`normalizeTitle` reads `A-1` as the article `a` plus `1`, and keeps the
annotations, so the pair scores about 0.5 and is `isNew`.

`DedupeIndex.possibleTitleMatches` adds a lower tier keyed on
`dedupeCoreTitleKey`: lowercased and folded, trailing `{…}`/`(…)`/`[…]`
annotations set off by whitespace dropped (unless what remains is a placeholder
title such as `New Dance`, whose bracket is the real name, or the bracket holds
only a part number such as `{#2}`), a leading article
dropped only before a letter, and every non-`[a-z0-9]` character deleted. A
possible match needs an equal non-empty core key, a shared normalized author on
both sides, and **no** shared `dedupeTitleKeys` key, which keeps the tier
disjoint from confident candidates. The core keys are taken of the title as
written and with a trailing article fronted (#1976), each also without a
padded Caller's Companion date; the no-shared-key check uses every
`dedupeTitleKeys` key, the dateless ones included. The ids ride on `DedupeVerdict.possibleMatchIds`.

- **Never changes the verdict.** `kind`, `candidates` and `hasConfidentMatch`
  are untouched, so every caller that branches on them, including every
  unattended path (`autoResolveAmbiguous`, the program resolvers, `.USR`
  `import()`), behaves exactly as before. Folding the tier into `candidates`
  would have flipped `isNew` rows to `ambiguous`, changing the review default
  to Skip and making `.USR` `import()` skip them; making it `confident` would
  have let the plaintext-program resolver auto-import a variation.
- **Offered, never applied.** The review screen lists each as a labelled
  "same dance under another title" link option while the row's default stays
  unchanged. `commitPreviewedOnlinePlan` returns
  `OnlineImportKind.needsPossibleMatchChoice` when no resolution is supplied,
  and `resolveAndImportOnline` shows a dialog, only when the plan has no
  confident candidate (those keep their #797/#811 dialogs, after a choice of
  dance when there are several, #3135). Unattended callers
  always pass a resolution, so they never see it. A `link` or `variation`
  resolution on an `isNew` plan is committed as `ambiguous`, since the pipeline
  reads a resolution only there.
- **Not the sync key.** `normalizeTitle` is unchanged: it is the sync
  protocol's normative title (`sync-spec.md`, "Normalized title"), and
  fresh-attach dedupe merges on it silently. The core key is exempt by name in
  `tools/ci/check_sync_invariants.py` as an import-only key.
- **Measured** with `packages/compendium_core/tool/measure_possible_matches.dart`
  (2026-10-26, judged by title; a version, variant or alternate counts as the
  same dance):
  - ContraDB self-join (2,432 dances): the placeholder rule cut 130 pairs to
    75, and all 75 were the same dance.
  - The Caller's Box self-join (20,516 dances): 4,693 pairs; 1 of 60 sampled
    was a different dance (`Rickett's Hornpipe {#2}` against
    `{No. 1, alternate 2}`), which the part-number rule now excludes.
  - ContraDB imported into a Caller's Box collection: 373 of 2,376 incoming
    dances (15.7%) are offered a possible match; 0 of 60 sampled pairs was a
    different dance.

### Program-import path (issue #685)

The non-interactive program-import resolver
(`app/lib/src/data/program_import_online_resolver.dart`,
`resolveConfidentOnlineDanceId`) already runs the previewed online dance
through the full local `DedupeIndex` via `OnlineSearchService.loadPreview`
(no second index build needed). Before calling `OnlineSearchService.import`,
it now checks `preview.plan.verdict.hasConfidentMatch`. A confident match whose
figures are canonically identical writes nothing: the plaintext-program resolver
leaves the line on the note-slot fallback, while `resolveConfidentOnlineDanceId`
returns the existing dance's id so the ContraDB program import's Caller's Box
fallback links its slot to it (INTAKE-3). One whose figures cannot be read, or
whose target cannot be loaded, returns `null` and also takes the note-slot
fallback, instead of importing. This is intentionally **not** the same as the interactive
`CallersBoxOnline`/`ContraDbOnline.import` behavior, which asks the user about
a confident match (#797, #811; since INTAKE-5 also when the existing dance was
entered by hand) and creates a second copy unasked only for a same-source
re-import whose external id has drifted.

The **ContraDB program import** (`contradb_program_import.dart`) resolves each
dance by its ContraDB id rather than by title, so a confident match there is
the same dance, not a guess. Before importing, it asks
`confidentIdenticalMatchId` whether a confidently matching dance has
canonically identical figures; if so it **links the slot to that dance** and
writes nothing (INTAKE-3, the #685 rule applied as reuse rather than as a
skip). A confident match whose figures differ, or cannot be read, is imported
as a **variation** of that match (`DedupeResolution.variation`, linked back to
it); the maintainer chose this on 2026-11-05 (audit Q-3). For differing figures
that is the outcome the Caller's Box path gives unattended (#686). For figures
that cannot be read, or a target that cannot be loaded, the Caller's Box path
declines and takes the note-slot fallback, while this path still imports the
variation, because it reads no figures. A plan with no confident
match is still imported with a `duplicate()` resolution. Either way there is
no per-dance prompt on a program import (#797).

Since #823 this resolver is no longer the only online-title→dance path. The
Collection-side title-list import shares its **search** step
(`lookupUniqueExactTitle`) but not its commit: it is interactive, so it plans
into `ImportReviewScreen` instead of importing unattended. See
[A list of titles](#5-a-list-of-titles-823) below for why that split is where it
is.

## Sources

### 1. CallersBox — by link (primary)
- Input: a single dance's JSON from `dance.php?id=N&format=JSON`. The app
  resolves a pasted TCB link or bare id, or an online-search result, to that
  endpoint and fetches it once (no crawl); core parses the payload string.
  The hosted NDJSON snapshot was cut (6.2/6.3 in ROADMAP-archive.md;
  design/callersbox-snapshot.md is retained as history).
- Field mapping is direct (research/callersbox.md documents the schema);
  figures parsed by a **TCB grammar parser**: `(beats) text` per line,
  hand-written recognizers per move (`callersbox_figure_dialect.dart`, then the
  shared `figure_parser.dart`), parameter extraction for the
  high-frequency moves (swing, balance, allemande, circle, star, chain,
  long lines, right left through, promenade, petronella, do si do, hey…).
  A line the TCB reading leaves unrecognized is read with the ECD grammar,
  as a figure borrowed into the dance (a TCB dance is a contra dance), and
  kept only under ADR-010 §4.4's rule (`readTcbBorrowedFigures`); a line
  the ECD grammar does not read either is read as a square call's name, the
  last lender (ADR-010 §9, "the flip": `Grand square` is
  `sq_grand_square`). A `||`
  line not borrowed whole has each side its own reading left unread read
  the same way, and a side is replaced by one figure or one container of
  figures, never by several (`withBorrowedSides`; the maintainer, 13
  December 2026: a line that mixes the forms borrows per side): `(4) Men
  allemande left 1/2 || Women turn single right` is contra's allemande
  beside ECD's turn single. Measured on the full-permission corpus against
  `main` at 607513205: 112 dances gain 125 English figures (arch 43, fall
  back 37, turn single 27, lead 13, face 2, cross 2, set 1); no beat totals
  change and no structured figure is lost. A line
  that only says which way the dancers face or what shape they form is not
  read again: this import's own facing rulings place it (a note, the figure
  before it's `endFacing`, a hall walk's `face` ender, or custom text), ahead
  of ECD's `face` step. A facing joined to a move (`Face neighbor and fall
  back`) is not such a line, and may be borrowed. A side of a meanwhile that
  only says which way its dancers face stays text, and a line whose every
  side does (`Men face down || Women face up`) is placed as one facing line
  is (ADR-010 §9, "A facing side of a meanwhile").
  Long-tail/complex notation that no reader covers (a hey pass list with a code
  that names no modelled dancer, say) falls to unrecognized figures —
  refined iteratively; parser coverage is measured against the full corpus and
  reported (target: ≥80% of figure lines structured in first release,
  improving over time). A top-level `||` (simultaneity — "Women allemande
  left 1 || Men orbit clockwise ½") is no longer opaque custom text: it fans
  out into a `meanwhile` container carrying the shared beat count, with each
  side independently run back through the same per-side parser (#591; see
  "Simultaneous-action fan-out (`meanwhile`)" below). One no side of which reads
  stays one custom figure.
- `Permission: search` stubs import as metadata-only with a link to TCB.
- Attribution: TCB id + appearances retained; UI shows "via The Caller's Box".
- **Links.** Every dance with a numeric `ID` gets a source link to its TCB
  page, labelled "The Caller's Box" (the same link a `.USR` record's
  `CallersBox_id` gives). Then, in this order: `Videos`, `VirtualVideos`,
  `VariantVideos` and `VariantVirtualVideos`, as video links; then each
  `Appearances` entry with an address the export carries, as a source link
  labelled with the appearance as the notes write it. A video entry is
  `URL [{variant}] [<note> text] [<r> mark]`: the label is the list's prefix
  (none, "Virtual", "Variant", "Virtual variant"), the `{…}` text after a colon
  and the `<note>` text, in parentheses when there is a prefix; any other tag
  (`<r>`, whose `+`/`s`/`-` TCB's own page does not show) is dropped with its
  text. Only a clean `http`/`https` URL (`ccLinkUrl`) is linked, and a URL is
  linked once, at its first occurrence, `http` and `https` counting as the
  same (TCB #16691 cites its own video as an `http` appearance and lists it
  as an `https` video; the videos come first, so it stays a video).
  An appearance's address is its `link`, or a `lo` that is a whole URL, or
  `https://contradb.com/dances/<lo>` when the source is `website contradb.com`
  and `lo` is a number. Any other `lo` (`#page=37`, `dance/acd_267.html`,
  `message/13498`) is relative to an address TCB keeps on its server for the
  source and does not export, so it gives no link. Of 273 appearances in a
  172-dance sample of the live site (December 2026: every 97th id from 7,
  plus ids 1, 8206 and 19001), 130 had a relative `lo` (30 of them ContraDB
  ids, which are linked), 42 a bare fragment, 101 none, and none a whole URL;
  6 entries carried a `link`. So 36 appearances were linked. Resolving the rest would mean fetching and
  reading TCB's HTML page as well, which the by-link import does not do (the
  implementer's call; a hand-kept table of TCB's source addresses was the
  alternative, rejected as one more thing to drift from TCB).
  The links are written on a new import and on a link (which replaces a
  dance's links with the record's, as for every source), never on a re-import,
  status likewise: a dance imported before this change gains neither by being
  re-imported (INTAKE-7 above).
  The label prefixes are English, as the calling-notes headings are.
- **Status.** `Status` `deprecated` and `broken` (any case; the export writes
  lower case) set `DanceStatus.deprecated` / `.broken`; blank is `active`. Any
  other non-blank value is `active` with `Status: <value>` in the calling notes.
- **Notes.** After the music and any phrase-structure note come `Based on:`
  (each `BasedOn` entry, verbatim) and `Appears in:`, each appearance written
  `source [vol no] (p. page; date; as "altname"; note)`, keeping every part the
  entry has, linked or not.
- **Other titles and interpreters.** `OtherNames` become `Dance.alternateTitles`
  (sanitized; one that only repeats the title as `normalizeTitle` compares
  titles is left out), and `InterpretedBy` becomes `StructuredDraft.interpreterNames`, split by
  `splitAuthorNames` as `Authors` is (an element can join two people with
  "and") and resolved at commit to `Dance.interpreterIds`, match-or-create.
  Neither goes into the calling notes any longer. Before this, both were notes
  lines, `Other names:` and `Interpreted by:`. Both fields are written on a new
  import and on a link, where the record's replaces the dance's own when it
  carries any (`_rebuildWithIdentity`), never on a re-import, even with
  **Also update title and credit**: a dance imported before keeps those notes
  lines and gains neither field. The maintainer decided the move on
  2026-12-04, answering a question that said an interpreter not already in
  the collection would be created as a choreographer.
- **Mixer inference (issue #732).** `Dance.mixer` is set `true` when **either**
  the source `Mixer?` field reads `"Yes"` (trimmed, case-insensitive — the corpus
  contains only `""` and `"Yes"`, so the vocabulary is not widened to `"1"`/
  `"true"`) **or** the mapped `FormationShape` is `circleMixer` or `scatterMixer`.
  The formation-based inference exists because 21 Circle Mixer and 18 Scatter
  Mixer dances in the mirror have a blank `Mixer?` despite the formation name — a
  data-entry omission we correct on import. `sicilianCircle` is **deliberately
  not** inferred: 589 of the corpus's Sicilian Circles are correctly non-mixers,
  so inferring from that shape would mislabel them wholesale (the opposite error).
  A Sicilian Circle that genuinely is a mixer is still caught, but only via its
  explicit `Mixer? == "Yes"`.
  - **Scope: The Caller's Box only.** This inference is **not** applied by the
    ContraDB adapter, which has no first-class mixer category to read. Caller's
    Companion was left out too until a real `.USR` confirmed mixers are a native
    CC concept: its `Type` holds "Circle Mixer" and "Scatter Mixer", and a
    square's `SubType` "Mixer, H H S S". It now reads those (#1972, see §2),
    from the stated type rather than by inference from a shape.

#### Compound figures (the `(beats) Name:` + indented-children convention)

TCB sometimes expresses one named figure as its **decomposition**: a parent
line `(beats) Name:` (trailing colon, which only a hole-in-the-wall heading
may leave out; see the T6 batch E section) followed by **indented** child lines
`(beats) …` whose beats **sum to the parent's**. The children are the
*definition* of the parent move, **not** additional choreography. For example
*Right Where We Belong* (#19001) A1 is:

```
(6) Revolving door:
     (4) Partner star promenade 1/2 (WR)
     (2) Women allemande right 1/2
(10) Neighbor swing
```

Parsing each line independently double-counts A1 (6 + 4 + 2 + 10 = 22 instead
of the true 16). A **compound pre-pass** in `callersbox_adapter.dart` (which
sees the raw, still-indented lines before `parseFigureLine` trims them) groups
such a unit and reads it in one of three ways, in order:

- **Known parent** (the parent name structures to a single taxonomy move, e.g.
  `revolving_door`) → emit that **one** structured figure carrying the
  **parent's** beats; children are subsumed and their scrubbed decomposition is
  preserved in `Figure.note`. A `revolving_door` also takes its params from
  the children that read: the centre `allemande` names `who` (role1s or
  role2s) and `hand`, and the `star_promenade` names `whom`, so `Partner star
  promenade 1/2 (MR)` + `Men allemande right 1/2` is role1s by the right,
  dropping off partners (maintainer, 2026-12-05, For All, There Exists, Such
  That); a child that does not read leaves its param as it was (an agent's
  call).
- **Unknown parent whose children ALL structure (#295)** → emit the
  **children**, each carrying its own source-stated beats. The parent is a
  shorthand the taxonomy deliberately does not model but TCB decomposes itself
  into moves we already have. The exact-sum guard already proves the children
  total the parent, so section beats are byte-identical to the collapsed
  reading.

  This rule is **general, not figure-specific**: measured over the full corpus
  it fires on **877 compound blocks across 81 distinct parent names**. The
  largest families are `interrupted square through 2`/`… 4` (331 blocks),
  `modified right and left through with partner/neighbor` (141),
  `flutterwheel` (135 — `(8) Neighbor flutterwheel:` == `(4) Women allemande
  right ½` + `(4) Neighbor star promenade ½ (WR)`), `open ladies/gents chain`
  (66), `georgia rang tang` (47) and `hey along sides` (34), with a long tail
  covering `allemande x`, `catch all eight`, `do paso`, `dixie style to a wave`,
  `modified revolving door`, `vicious circle` and others.

  **The parent's shorthand name is kept, verbatim after scrubbing.** That name
  is load-bearing at this breadth: it is what keeps a choreographically
  meaningful qualifier — the "interrupted" in `Interrupted square through 2`,
  the "modified" in `Modified right and left through with partner`, or a whole
  name like `Georgia Rang Tang` — from vanishing when the block is expressed
  as its parts. It is never truncated or normalized away (only
  `scrubFigureText`'s repo-wide gendered-term canonicalization applies,
  exactly as on any other stored text). Where it goes:

  - Normally the children become **one `sequence` titled with the name**
    (`params['title']`, see [domain-model.md](domain-model.md)), which every
    surface shows as `Neighbor flutterwheel - robins allemande right ½ and
    neighbor star promenade ½`. The sequence carries the parent's beats, which
    the exact-sum guard has already proven equal to the children's, so section
    totals are unchanged; each child keeps only its own note.
  - The block stays **flat**, the children emitted one by one with the name
    as a `note` on the FIRST child (the reading before container titles),
    when it cannot be a sequence: longer than the phrase it starts in, counted
    from the beats of the figures before it (a sequence must fit that phrase,
    as the editor requires), fewer than two or more than four figures
    (`kMaxSequenceFigures`), a figure that is itself a sequence or nests too
    deep, or a name longer than a title holds (80 units), which the title would
    have to shorten.
  - It also stays flat when the **cross-line merge** consumed any of its
    figures: a fold inside the block (`Interrupted square through 2`'s
    `(4) Partner balance` folds into its square through) or across its edge (a
    balance line before it folding into its first child, a balance-wave line
    after it folding into its last). Grouping runs after the merge and groups a
    block only when every figure it emitted came through untouched, in order,
    so grouping can never cost a fold: the choreography is exactly the flat
    reading's, and only its grouping differs.

  A dance imported from The Caller's Box before container titles is matched
  on re-import by its source and id, as always, and the re-import replaces its
  figures with the grouped reading. Where the grouping matters is an
  *ambiguous* match, by title and author: the same dance arriving from another
  source, through a share file without its source link, or entered by hand,
  with the compound as separate rows. The figure comparisons that decide
  those (`figuresCanonicallyIdentical`, `diffFigures`) compare a top-level
  sequence as its steps, so the import review shows no change and an
  unattended program import reuses the dance rather than saving a variation.
  That is the maintainer's decision, recorded in the pull request that added
  container titles; see `_comparableFigures` in `figure_diff.dart`, which also
  leaves out headings, comments and diagrams (ADR-014 §7). *Agent's call:* they
  also compare a meanwhile whose sides are all text as the one line it makes, so
  a dance stored while an import split such a line (`Left-hand side turn as
  couples || Right-hand side turn alone`) matches a copy that keeps it whole. Two
  unattended paths compare the exact choreography fingerprint instead, in
  which the name moved from the first step's note to the sequence's title,
  so they still see the two as different, and see such a pair and its one line as
  different too: Device Sync's fresh-attach dedupe
  asks about them rather than merging, and a received share file's
  `autoResolveAmbiguous` imports the incoming dance as a separate one unless
  the authors confirm the match.
- **Anything else** → one `customFigure` with the parent text (colon stripped)
  and the parent's beats, the scrubbed decomposition in its `note`. This is the
  fallback whenever **any** child fails to structure, so a block is never
  emitted half-structured (e.g. `(12) Grand partner flutterwheel:` over a
  `(4) Right-hand star left` child, which contradicts itself, stays
  whole-custom).

**The dance's lenders (ADR-010).** Under a parent contra does not read, or
reads only by keeping a qualifier as its note (`Modified ladies chain:`), the
children are read again with the lenders reading whole each one contra's grammar
leaves as text, as a line of its own is read (`readTcbBorrowedFigures`): if they
all read now and can be one sequence titled with the block's name, the block is
that sequence, never its children one by one (the maintainer, 25 December
2026). So a chain marked modified over `Partner pull by right` and `Turn single
left` is those two steps under its name (the maintainer, 23 December 2026: "The
modified chains are likely better entered as their parts rather than losing
information by calling them chains"). Failing that, a parent that reads as
another form's figures is those figures, the decomposition in the first one's
note as for a known parent (`P1 partner right shoulder siding:` is ECD's
siding), and otherwise the block is the one text figure. The sequence is made before the cross-line merge, so no line
beside the block folds into a child of it, and the phrase-length check
above is not made; no block of the corpus fails it *(agent's calls)*.
`(8) Hey 1/2 with phantoms:` over `(4) Partner pass right` and `(4) Turn
single left` is a sequence titled with the name, of contra's pass by and
ECD's turn single. A lender's reading of a child is taken only when its
figures count what the child counts, so the block's total stays the
source's: English reads `(0) Twos arch, ones lead up to place` with a
count of its own, and a block with that child keeps the fallback, as
`Modified corner trade 4 (Colonnade):` does, whose children are
sequences themselves *(agent's calls, recorded in ADR-010 §9, "Steps under a
title in the Caller's Box import")*. A title contra reads with no qualifier
keeps contra's figure.

**An unread side of a child.** In a block read as its children, whether
contra reads them all or the lenders read some, a child that is a
meanwhile has each unread side read by the lenders, as a `||` line of its
own has (`withBorrowedSides`): under `Twos figure eight down while ones
shuttle:`, `(4) Twos cross down || Ones go up outside` is ECD's cross
beside contra's walk up the hall. Where the block becomes one titled
sequence, a side is taken only where it reads as one figure. A side that
reads as a sequence (`Women set and turn single`) would sit deeper than
the model holds and cost the block its title, so it stays text there, as
Re-check leaves it; a block that stays flat takes it. The lenders read
no child under a title contra reads with no qualifier, nor in a block kept
as one custom figure: there the children are the figure's note.

**A parent that reads only by a T6 batch D note** (`Modified right and left
through with partner:`, `As threesomes, right and left through with
partners:`) is a known parent only when its children do not all structure,
with the lenders (above) or without: then the move, with `modified` (or the prefix) and the decomposition as its
note, replaces the whole-custom fallback above. When every child structures,
the block keeps the titled sequence it had, so the batch costs no structured
child *(agent's call; the rejected alternative let the note reading collapse
those children into the note)*. The adapter checks this by reading the parent
with the batch D readers switched off (`parseTcbFigureLineWithoutQualifierNotes`).

**Confidence guard (tolerant / OWASP).** The collapse fires only when there is
≥1 indented child, the parent beats are numeric and > 0, and the children's
beats sum **exactly** to the parent's. If beats are missing/non-numeric,
indentation is malformed or absent, or the sum doesn't match, the pre-pass
**declines** and the lines flow through the ordinary per-line path unchanged.
Grouping is single-level and bounded (deeper nesting simply fails the exact-sum
guard → safe decline); the untrusted TCB payload can never crash the parse.

Both the parent line and its children accept a `(START-END)` beat span (the same
inclusive `END - START + 1` rule `_beatsPrefix` uses), because TCB writes
positioned/simultaneous compounds that way — e.g. `(7-12) [Top two couples]
Neighbor flutterwheel:`. `_beatsPrefix` gained span support in #555 but
`_compoundParent` did not, so until #295 such a block was **not recognised as a
compound at all**: the parent became its own figure *and* its children were
emitted alongside it, so the block contributed parent + children beats
(6 + 6 = 12 instead of 6) and every later section label drifted. Both patterns
now share the one rule; a backwards span (`(12-7)`) yields 0 beats and safely
declines the collapse.

### 2. Caller's Companion migration (6.5)
- Input: user's `CallersCompanion2.USR` (FileMaker 12 container).
- Approach: FM12 parser (fmptools-style) extracting the `Dance`/`Set`/`SetItem`
  **and `Phrase`** tables. The figure transcription lives in the separate
  **`Phrase` table** (`PhraseText`, keyed by `zk_Dance_ID` + `PhraseNumber`
  A1..C2), not the `Dance`-row `A1..C2` columns (empty in real files), so
  `extractCcUsrArchive` joins `Phrase` per dance (grouped by `zk_Dance_ID`,
  ordered A1→A2→B1→B2→C1→C2 then others; primary `PhraseText` only — the
  gender-swapped `PhraseText_GenderSwap_*` variants are ignored) and populates
  each dance's body from it. The `Dance`-row `A1..C2` path is kept as a
  **fallback** for exports that carry it and for the CC text adapter. Each body
  line is routed through the **shared free-text fan-out**
  (`parseFigureLinesFanOut`: ContraDB > TCB > CC; a clean reading beats a
  note-bearing one, and among note-bearing readings the one leaving fewer letters
  and digits in its notes wins, precedence breaking a tie, #1971) — every line with content
  after scrubbing is retained: recognised moves structure into taxonomy
  figures, the rest as `importGap` customs (parse-never-fails); a line that is
  empty after scrubbing yields nothing (nothing to store). One CC-only retry sits
  on top (#1908): a line the fan-out misses that carries exactly one
  `left-hand`/`right-hand` is read again with the bare side, and the reading is
  kept only when it is a single figure with no note whose `hand` is that side
  (`Left-hand allemande` → allemande, hand left; `Left-hand circle` stays
  custom). A token that qualifies the next word is not a hand and is not
  retried: a diagonal (`on right-hand diagonal`) or a dancer by position
  (`your right-hand lady`, `left-hand neighbor`). It lives in
  `mapCallersCompanionDance`, not on the CC front-end, because free-text entry,
  call-button seeding and the reparse upgrade fan out across that front-end
  too. **Amounts (#1971, shared by every free-text path):** a reading never
  keeps a default amount while the amount the line stated sits at the start of
  its note. A reading whose note opens with an amount it did not take (`Circle Left 3/4,
  make short waves` → circle {3/4, …}) is not a structured win, so the line goes
  to another front-end's reading or stays custom; a number with a unit (`8
  beats`) is a count and keeps its note (#1863), and a figure that did take an
  amount may open its note with the source spelling of a rounded fraction.
  Decimal and hyphenated amounts are read (`1.0`, `0.5`, `1-1/2` turns;
  `1.0`/`0.5` circles, and `5/4` = 5 places). A number right after a dancer
  word is the dancer, never an amount: `Neighbor 0`–`Neighbor 5` read as the
  `N0`–`N5` tags (`5` since taxonomy v41, #2907), and any other (`Partner 2`,
  `Neighbor 6`) leaves the line custom.
  **Borrowed figures (ADR-010 §4.4, §9):** a line that the dance's own
  reading leaves unrecognized is read by its lenders in turn, each giving
  the reading a dance of its form would give it, and the first that reads
  the whole line decides; its reading is kept only when none of its figures
  is shadowed in the dance, and a contra dance's line that only says which way
  the dancers face is not borrowed (*End facing*, "The other imports"). A
  contra dance's lenders are English then
  squares, an English dance's contra then squares, and a square dance's
  contra then English (squares joined borrowing in ADR-010 §9, "the
  flip"); the square lender reads a square call's name, and the Caller's
  Box's glossed sweep a quarter and broken circle a quarter round with it. A
  square dance's
  own reading is that same reader's, and of contra's reading only what
  fits a square dance (contra's stand still, a line's split into unread
  sides); a line whose contra reading holds anything else goes to the
  lenders, so `California twirl` is contra's, borrowed, and `Swing partner`,
  which contra reads as a swing squares have a call for, stays custom (it
  was contra's swing before the flip). A contra dance's line not borrowed
  whole has each unread side of a meanwhile read the same way on its own:
  `(4) Men allemande left 1/2 || Women turn single right` is contra's
  allemande beside ECD's turn single (ADR-010 §4.4, `withBorrowedSides`).
  A side's English is read as every import reads it
  (`readEcdLineFigures`), not as this import reads an English line: the
  side `Women set (4); turn single right (4)` is read as two figures and
  stays text, where this import's own reading of a line would make it one
  sequence with one `4` for its note. A square dance's sides stay text (ADR-010 §9, "Per-side
  borrowing in every import"). The line cache keeps each form's
  contra or English reading of a whole line, never the borrowed choice, a
  borrowed side, a square dance's filtered reading, or a square call.
  Sets → Programs; user fields → typed custom fields (below).
- **Formation (#1972).** A `.USR` states the formation in separate `Dance`
  columns, and they are read together rather than taking the first non-empty
  one. `Type` "Circle Mixer"/"Scatter Mixer"/"Longways"/"Sicilian Circle"
  gives that shape (the two mixers with `mixer: true`). CC has no Sicilian
  circle family, so a library types one "Sicilian Circle" beside the Duple
  Minor family it fills in by default; the Type names the shape (until
  8 December 2026 the dance read as a duple minor, with a "Type:" note). Otherwise the `Formation` family decides: Four
  Facing Four, Triplet, Triple Minor (its `ContraForm` start as the detail),
  Square (`other`, detail "Square"; the dance form comes from `Type`; a
  square dance's formation is then one of a square's shapes,
  `_mapSquareDanceFormation`: `square`, read as an English square set is,
  when the source names a square or no shape (blank, a start alone, a duple
  minor), `circle` for a big circle, else `other`, such as a hexagon, always
  with the source's other words as the detail and no improper flag; ADR-007
  §8.1, pre-release audit finding B-02), Other
  (`other`). A blank family and start with only `FormationOther` is read as the
  text export's single string would be. A Duple Minor, or a blank family, is
  refined by `ContraForm` and `Direction`: Becket with `CCW` is `becketCcw`
  (else `becketCw`), Indecent, Proper, and Improper (or no start) with `Rev` is
  `reverseProgressionImproper`; other `Direction` values are ignored. A family
  or start outside those CC offers is read as the text export's single string
  would be, so "Sicilian Circle" keeps its shape and unrecognised text is the
  `other` detail with a `cc_unmapped_formation` warning. `FormationOther`, the
  caller's own description of the start, is the detail. A square whose `SubType`
  starts "Mixer" is a mixer (in a real file only squares have one), and a
  square's `SubType` names its repeat order after the comma: "H H S S" is
  `HHSS` and "H S H S" is `HSHS` (ADR-007 §8.1, §12.2); any other wording
  leaves it unstated. A formation
  type read this way adds no "Type:" line to the calling notes. The CC text
  export, which gives one formation string, keeps the single-string mapping (a set
  shape such as "Proper Triplet" is read as that shape, with the start word,
  and an ending order in brackets ("Proper (231)"), as detail, before the
  Proper / Improper words are tried), its
  "Type:" note for these types, and `mixer: false`. `SetItem.AlternateDance`
  marks an alternate "ALT" in a real file, which is read as true.
- **A date padded onto the Name.** Some libraries pad a date, and sometimes
  the tune's key and meter, onto the end of each `Name` ("Jack's Maggot
  1702", "Gypsy Round, The      1979    Am 3/4"). `splitCcNameTail`
  (`callers_companion_title_tail.dart`) takes off everything from the first
  run of two or more spaces, or a tab, that is followed by a four-digit year
  (optionally after `Circa`, `ca.` or `c.`). One space is not enough, since a
  title may end in a number of its own ("Trip to the Manors 2000"). The title
  is read without the tail, so a trailing article is fronted as usual, and the
  discovery labels of both adapters use the same reading (`ccDanceTitleOf`).
  A tail that is exactly one year is the composed date when `DateComposed` is
  blank. Every other tail (`1703/2009`, `2024?`, `Circa 1800`, `1750ish`, a
  year and a key and meter), and a year that differs from `DateComposed`, is
  kept in the calling notes as `From the title: …`, so nothing the name said
  is lost. Implementer's call: the second year of `1703/2009` is not read as
  an interpretation date, because a library may mean a reconstruction, a
  revision or a publication by it. An English dance whose Music states no
  meter, or no key, takes the missing one from what the tail says after its
  date. Both parts are sanitized before the date is looked for, so a
  zero-width character cannot hide the gap, a no-break space counts as a
  space, and a tab is read as two spaces once a date is found (in the title
  too, so `Foo\tBar  1702` is titled `Foo  Bar`; with no date a tab is dropped,
  as before). A re-import with **Also update title and credit** takes the
  title without its date, but changes neither `composedOn` nor the notes
  (*Title and credit, per row*), so a dance imported with the date in its
  title loses the date on such a re-import; the user guide says so.
- **Program slots link to dances the commit did not write (INTAKE-1).** A slot
  resolves its CC dance id through the records the commit wrote *plus*
  `existingDanceIdByExternalId`: the review passes each re-import row's target
  (the row defaults to Skip, #446, and is left out of the batch). A row
  committed through Import and edit is resolved by `earlierDanceIds` instead
  (see *Per-row Edit* below), which wins over this map. Without it a routine
  re-import turned every slot for a skipped dance into a "Dance not imported"
  note on a program it then updated in place. The map links slots only: a dance in it is
  not written and gets no `Dance_Related` link, since undo has no prior state
  for it. An id deleted since planning is dropped, keeping the note. The share
  importer (`CompendiumArchiveImporter.commit`) takes the same map.
- **A user field labelled "Tempo" → an English dance's tempo (#2969).** On an
  English dance, the first non-empty `UserDefined_N` whose `_Name`, trimmed
  and lower-cased, is `tempo` and whose value is a whole number from 30 to
  300 (digits only after trimming; `danceTempoFromImport`) fills
  `Dance.tempo` and does not also become a custom field. Any other value, or
  the same field on a dance of another form, becomes a custom field as
  below, as it did before, so nothing the file holds is lost. The maintainer
  decided that both imports fill the field (13 December 2026); reading "a
  whole number" as digits only, and leaving anything else where it went
  before, is the coordinator's reading of that decision, not the
  maintainer's. A `.ccshare` file carries the tempo as its own `tempo` key,
  so a custom field named Tempo in one is left a custom field.
- **`UserDefined_1..3` → text custom fields (#1890).** Each non-empty column
  becomes a `CustomFieldValue` on the dance; the column's `_Name` label (or
  `User field N` when blank) becomes `CustomFieldDef.label`. The mapper is pure
  and runs before any definition exists, so it writes a placeholder field id
  (`cc-user-field:<key>:<label>`); `CallersCompanionUsrImporter.commit` resolves
  every key to a real definition **before** the pipeline commits and rewrites
  the ids, and `undo` removes them after the dances.
  - **Key.** `ccUserFieldKeyForLabel`: lower-case, runs of non-`[a-z0-9]`
    collapse to `_`, `f_` prefix before a leading digit, 48-character bound. A
    label with nothing to slug (blank after trimming, or wholly non-Latin) gets
    `cc_<FNV-1a hash of the label>`, so the same label gives the same key in
    every dance and every import. Two labels in **one dance** that slug alike get
    `_2`, `_3`, … (a `cc_user_field_key_adjusted` warning on the draft; the
    no-slug fallback raises the same code as info). A column with no
    `_Name` (the reader calls it `User field N`) raises
    `cc_user_field_label_missing` as info. Across dances the key is the
    identity, so "Tempo" in one dance and "tempo!" in another share one field and
    the first dance seen names it.
  - **Existing key.** Keys compare case-folded (`naturalKeyMatchKey`), which
    is deliberately wider than the repository's byte-exact key check (so the
    custom-fields screen can hold both `Tempo` and `tempo`): a key typed as
    `Tempo` matches the column "Tempo". Among case variants a text definition
    beats one of another type, a live one beats a tombstone, and an exact key
    beats a case variant, so an exact text match is never passed over. A live
    **text** definition under the key is reused as it is (never edited); a
    tombstoned text one is revived. A definition of another type is never reused — storing text in a number or choice field would
    corrupt it, and `upsert` refuses to create onto a live key (#1348) — so the
    column is created as `<key>_2`, `_3`, … with a `cc_user_field_key_conflict`
    note on `CcUsrImportResult.customFieldIssues`. Matching is explicit, as in
    `ShareMetadataImporter`, not an upsert.
  - **Created definitions** are `text`, `showInList: false`, `searchable: true`,
    `shareable: true` (the default every new field gets). Shareable means these
    values travel in shared bundles and, with sync on, to the person's other
    devices, and CC user columns can hold personal notes; the person turns
    **Include in sharing** off per field in the custom fields settings. Decided
    by the repository owner while implementing #1890 (their answer to the
    question, not a ruling recorded elsewhere): keep the model default. The
    alternative, defaulting these to `false` so personal notes stay on-device
    until opted in, was recommended and not taken.
  - **Rollback.** Definitions created or revived by a failed commit are removed
    with it. A definition no committed dance ended up using (every dance that
    carried the key was skipped) is dropped straight after the commit.
    `undo` removes exactly the inserted definitions and re-tombstones the
    revived ones, each behind the repository's in-use guard so a definition a
    surviving dance holds a value for stays.
  - **Re-import** writes no custom-field values. *Amended 2026-10-30
    (maintainer decision R2-intake7-native, INTAKE-7):* a re-import from any
    source, archives and `.USR` files included, replaces only the dance's
    figures, formation and progression (see *Re-import replaces only the
    choreography*; the form, meter, key and phrase structure they need were
    added later, as implementer's calls recorded there), so every stored value stays and a column the file carries
    is not applied; a definition only re-imported dances carried is dropped
    with the other unused ones after the `.USR` commit. This supersedes the #1890 rule that a
    re-import replaced the dance's content from the file and merged the
    existing values under the draft's. That merge still applies to a **link**
    (`_rebuildWithIdentity`'s `keepFrom`): `DanceRepository.update`
    deletes every stored value and rewrites only what the dance holds, so a
    value the draft does not carry is kept and the draft wins for a field it
    carries.
  - **Not migrated:** dances imported before #1890 keep the `Label: value`
    lines in their calling notes.
- **Notes, links and sources (#1974).** The calling notes are assembled from
  `CallingNotes`, then `Music:`, the unmapped-type line, `Progression:` with
  `ProgressionOther` when `Progression` is also set (alone, `ProgressionOther`
  is still read as the progression), `Credits`, `Other notes:` with
  `NotesOther`, and last `Source:` with `From`, as the Caller's Box and ContraDB
  importers end with "Imported from …". `SourceURL` is a source link and
  `VideoURL` … `VideoURL5` are video links, each kept only when it is an
  `http`/`https` URL with a host and no whitespace or invisible characters
  (`ccLinkUrl`), so CC's empty `http://` placeholder is dropped. `CallersBox_id`
  is a source link labelled "The Caller's Box" to its
  `…/thecallersbox/dance.php?id=N` page; the dance's provenance stays CC's, which
  re-import matches on. `Reference` is a published source cited with
  `PageNumber` as the page: the mapper writes a placeholder source id
  (`cc-published-source:<title>`), and `CallersCompanionUsrImporter` resolves it
  before the pipeline commit, reusing a source with that title, compared
  normalised and case-folded (`naturalKeyMatchKey`), whatever else it has set,
  so a book entered with its author is not duplicated (a live one before a
  tombstone, which is revived, then an exact title, then the smallest id), or
  creating one.
  Created and revived sources are reverted with a failed commit, dropped
  straight after the commit when no live dance cites them (every dance citing
  one was skipped), and removed (revived ones tombstoned again) on `undo`, each
  behind the repository's guard against deleting a source a live dance cites,
  so a source a user's own dance has since cited stays.
- **Difficulty level (#1973).** CC's `Level` is a multi-select and stores each
  checked value on its own line. One value, or several that are the same step,
  maps to a shipped level as before (`Easy` to Beginner). Several steps name a
  level of their own, written lowest first on CC's scale (`ccLevelScale`:
  Beginner, Easy, Intermediate, Advanced), so `Intermediate⏎Easy` is
  "Easy/Intermediate" (maintainer decisions); a synonym takes the scale's
  word, so `Novice⏎Medium` is "Beginner/Intermediate". The mapper leaves the
  dance's level unset with a `cc_new_level` issue, which carries the name for
  the review's localized note; the pipeline points it at a level of that name
  the receiver already has, ignoring case and spacing (`ccLevelNameKey`,
  maintainer decision), and `CallersCompanionUsrImporter` resolves the rest
  before the pipeline commit: a live level of that name is reused (one an
  earlier per-row Edit made since the plan), a tombstoned one is restored (the
  author's call, as #1974 restores a source), and otherwise one is created,
  last for now. Once the import has otherwise succeeded, each created or
  restored level it kept is placed by CC's scale (`ccLevelScaleKey`: the
  shipped levels by id, a combined name at the middle of its span), after the
  last level below it, else before the first level above it, else last,
  reading "below" in the user's own direction (a list ordered hardest first is
  read hardest first). So the tester's levels read Beginner, Beginner/Easy,
  Easy/Intermediate, Intermediate, Intermediate/Advanced, Advanced (placement
  is the maintainer's decision). Levels the scale says nothing about keep
  their places, and the other levels keep their positions, gaps included: a
  placed level takes the position after the level before it, and a later level
  moves up only while it would collide.
  `DifficultyLevelRepository.setPositions` writes only those levels, so a
  skipped or failed import rewrites none, and a kept one restamps only the
  levels it had to move. Created and restored levels are reverted with a
  failed commit, dropped straight after the commit when no dance uses them,
  and on `undo` removed (restored ones tombstoned again) unless a live
  dance uses them: a dance in Recently deleted does not protect them (the
  maintainer's trash-policy decision, 2026-10-29, option b), though a created
  level it still names is tombstoned rather than erased. Undo keeps the
  moves the commit made rather than moving the other levels back, so their
  positions keep a gap. A value outside the scale still raises
  `cc_unmapped_level`, and its message joins the values with `/` rather than
  printing a line break. The text export has one-line levels, so it never
  meets a combined one.
- **Set flags (#1974).** `SetItem.Break` is a checkbox that CC's own set-list
  layout describes as "a break occurs after this dance", so the program gets a
  `Break` text slot after that dance and its alternates, unless the set already
  has its own break slot there (refined by *Dances that did not commit*,
  below). A slot with no dance that carries the flag is
  the break itself. `Set.SetList_HideALT` is `Program.hideAlternates`,
  re-applied from the file on re-import like the program's other fields.
- **Built off the UI isolate.** `buildCcPrograms` takes about 0.6 seconds for
  5,000 sets and 2.2 seconds for 20,000 (20 items each, desktop JIT run), so
  `CallersCompanionUsrImporter.runWork` builds them on the app's worker
  (`importWorkRunner`, shared with the Dance Organiser import; the maintainer
  asked for this on 2026-12-10, recorded in the pull request that made the
  change). Its static `_buildPrograms` hands over only the archive and plain
  values; `newId` and `newSlotId` run there too, so must not depend on state
  the UI isolate shares (the app passes `uuidV4`). A worker that fails takes
  the committed dances, fields, sources and levels back, as the steps before
  it do. The writes and the venues stay on the UI isolate.
- **A file with sets and no dances to import** (the same request) gets a
  review of its program count (`importReviewUsrProgramsOnly`), any dance rows
  that could not be read above it, Back and Import, rather than the "no
  dances" message: the review `_buildFileProgramsOnlyReview` that a Dance
  Organiser file with events alone gets. Its Import commits an empty dance
  batch, and the sets' programs follow; leaving it asks to discard it.
- **Dances that did not commit (#1976).** A set slot whose CC dance resolves to
  no dance (not in the batch's commit, an earlier Edit, or a skipped re-import
  row's target) is built by `buildCcPrograms` from what the importer passes it,
  per the maintainer's decisions on #1976 (2026-10-30): a dance the import left
  out (Skip, or an ambiguous row an unattended import skipped) becomes a text
  slot holding its title, with no marker or issue; one whose commit failed
  becomes its title, a blank line, then the `Dance not imported (Caller's
  Companion dance #N)` marker, with a `cc_program_unresolved_dance` warning
  (a plan-time fetch or parse error has no draft, so no title: the marker
  alone); and one whose `zk_Dance_ID` is not in the file's `Dance` table
  (`CcUsrArchive.danceRecordIds`: deleted in CC) is left out with a
  `cc_program_deleted_dance` info issue, its `Break` flag still placing the
  break and its first alternate taking its place (an empty dance item's does
  too). A Break flag's break falls due when the next item that is not an
  alternate in the file ends the flagged dance's group, kept or not, and goes
  in before the next slot kept (a promoted alternate included) unless that slot
  is a break already (the set's own, or a left-out dance titled "Break"); the
  import never adds a break at the start of a program or right after another
  break that is not an alternate. `CallersCompanionUsrImporter.
  commit` takes the titles from the batch's drafts and the failures from the
  session's failed records; the review screen commits only the rows it acts
  on, so it also passes every planned row's title (`danceTitleByCcRowId`).
  `danceRecordIds` is `null` for a cut-short file or one the reader warned
  about, one with no `Dance` table, or one with a `Dance` row lacking a
  `zk_Dance_ID`, whose slots keep the marker instead of being dropped. (A
  sector chain the reader stops walking without a warning is not caught.)
- **Per-row Edit.** The review's **Import and edit** commits one `.USR` dance
  before the rest through `CallersCompanionUsrImporter.commitDances`, which runs
  the same definition, published-source and difficulty-level steps as `commit`
  (a bare pipeline commit of a dance with a user-field value is refused by the
  repository) but builds no programs or links, and has no undo. The screen keeps
  each such dance's `zk_Dance_ID` → dance id and passes it to the batch `commit`
  as `earlierDanceIds`, so set slots and `Dance_Related` pairs naming it resolve
  to it rather than becoming "not imported" placeholders (see *Dances that did
  not commit*, above); an entry whose dance no longer exists is ignored, and the batch's own dance wins for a CC id it
  also commits. The CC ids among them that the Edit re-imported go as
  `earlierReimportedCcIds`, and those dances get no `Dance_Related` link, as a
  dance the batch re-imports gets none — unless another row of the batch
  created it or linked onto it, which writes it wholesale. A related-dance link the batch adds **to** such a dance is
  recorded (`CcUsrImportResult.linksAddedToEarlierDances`) and removed by id on
  undo or a failed commit, since that dance is not the batch's to restore.
- Library-scale behaviour (a ~20 000-dance `.USR` is ~240 MB and ~40 s of
  parsing): the app reads the file on a **background isolate** (the adapter takes
  an injectable `CcUsrArchiveReader`; the default source uses
  `readCcUsrArchiveInIsolate`), decodes it **once** — `plan` keeps the archive
  (`CallersCompanionUsrAdapter.discoveredArchive`, dances stripped) and commit
  builds programs from it — loads the file into a buffer sized up front instead
  of joining chunks (which held ~2× the file), the review screen **releases the
  file's bytes once planning succeeds** (its rows are in the batch and its
  programs in the kept archive, so the ~250 MB buffer is not carried through the
  review; going back to the input step asks for the file again), and
  `ImportPipeline.plan` yields
  to the event loop every ~25 ms and reports `(processed, total)` so the review
  screen shows real progress. Commit-side, a brand-new dance skips the FTS
  delete-by-scan (see `storage.md`), which had made commit O(N²). Planning
  against a non-empty library did **not** scale with library size when measured
  (unrelated or near-duplicate titles), so the fuzzy dedupe was left alone.
- Adapter wiring note: the `.USR` adapter round-trips each dance through a JSON
  `columns` payload holding the `Dance` columns the importer reads
  (`kCcDanceColumnsRead` plus the dance key); CC's derived search/display helper
  columns are never decoded (`readCcUsrArchive` passes the reader a table and
  column allowlist — only the `Dance`/`Phrase`/`Set`/`SetItem`/`InsertCall`/
  `Term`/`Dance_Related` tables, and on `Dance` and `Phrase` only the columns read — and
  the reader discards the index/media/layout sectors it never needs). The
  `Phrase` body is **not** in that per-dance column map,
  so the joined body is threaded through the `discover → fetch → parse` payload
  explicitly (legacy payloads without it fall back to the `A1..C2` columns).
- Beat-prefix parsing (#560): each body line's leading beats prefix is peeled by
  `splitCcBeatPrefix` before the fan-out. It accepts a lone `(16)`, a **compound**
  `(4,12)` / `(4, 12)` (whitespace-tolerant, each group ≤ 4 digits, mirroring the
  free-text inline-beat cap), and a bare/absent prefix (beats `0`); a **malformed**
  prefix (`()`, `(x)`, `(4,)`, `(,12)`) does not match and is left as ordinary text
  (`parse-never-fails`). **Compound-beat semantics:** a compound's parts **sum** to
  the line total; a line that structures as a **single** figure (e.g. balance-and-
  swing is one swing) carries that **total**, whereas a line the fan-out cleanly
  **splits** into exactly as many non-custom figures as parts has each part
  **distributed** in order. Any other case (part-count ≠ figure-count, or a custom
  fallback) keeps the splitter's Option-A allocation (total on the first figure),
  which is always lossless w.r.t. the cumulative total and never invents an
  allocation the source did not state.
- Security hardening (#561, OWASP — do not trust because it's local/community):
  the `Phrase` table is newly-surfaced untrusted free text + rows, so it is
  guarded consistently with the `.USR` reader's existing bounds.
  - **Sanitized at the ingestion boundary.** Every body line is scrubbed via
    `sanitizeImportedText` (single-line, issue #444) during the incremental line
    walk (`_appendCappedBodyLines`) *before* it reaches a `CcBodySection`, so
    control/bidi-override/invisible
    format spoofing characters can never enter the joined body, the in-memory
    JSON payload, or storage — defense in depth ahead
    of the parser's own `scrubFigureText` chokepoint (idempotent, no double-mangle).
  - **Bounded fail-closed.** `FmpReadLimits` gains CC-layer caps enforced in
    `extractCcUsrArchive`: `maxPhraseRows` (default 150 000; the sample is 162
    and a ~20 000-dance library ~82 000) and
    `maxFiguresPerDance` (512) throw `FmpResourceLimitException`, which the
    adapter's `discover` maps to the friendly "That file is too large to
    import." — never OOM/throw-through. The error carries
    `ImportErrorCode.fileTooLarge`, and the review screen shows the localized
    "too large" string for that code (never the error's `message`). The byte-level caps are sized together
    for a ~20 000-dance library (~237 MiB with FileMaker's own indexes): the
    app's `.USR` byte cap `kMaxImportUsrBytes` is 256 MiB, and the reader's
    `kMaxFmpSectors` (65 536 = 256 MiB / 4 KiB) and `kMaxFmpRecords` (500 000)
    are sized to admit it; raise the byte cap and the sector cap together.
    `maxBodyLineLength` (2 000 chars, matching
    the local `maxFreeTextEntryLength`) is the exception: a single over-long line
    is **dropped with a warning**, not fatal — mirroring the free-text-entry path
    so one over-long line can't abort a 40-dance import (the O(1) check does no
    unbounded work; the aggregate caps are the real DoS guard).
  - **Untrusted joins degrade, never throw.** A `Phrase` row with a
    missing/empty `zk_Dance_ID`, or an orphan id matching no `Dance`, is dropped
    with a warning; duplicate keys are grouped. (`Elements` is not ingested:
    the #563 spike deferred the only use for it, so there is nothing to harden there.)
- **Program-import parity (#611).** The #444/#561 `sanitizeImportedText`
  defense originally only covered dance imports; program imports (this CC
  `.USR` `Set`/`SetItem` → `Program` builder in `callers_companion_programs.dart`,
  and the ContraDB program HTML parser in `contradb_program.dart`) now route
  every imported free-text field through the same sanitizer at parse/build
  time — single-line fields (title, venue, band, caller, dancer level, guest
  caller, contributor) with `allowLineBreaks: false`, multi-line prose (notes,
  break text, program notes) with the default — so a program title or note
  can no longer carry bidi-override/zero-width spoofing characters into
  storage, matching the dance path exactly.
- **Shorthand seeding from `InsertCall` (#562).** After the dance/program commit,
  the review flow offers an **opt-in, previewed** step that turns CC's shipped
  default "call buttons" (`InsertCall`: label → call text + beats, with an ALT
  form) into figure shorthands (#420). Per maintainer direction we target the
  shipped defaults **as-is** — there is no user-vs-default discriminator. Core
  (`extractCcUsrArchive` → `insert_call_shorthands.dart`) reads `InsertCall` via
  the same tolerant table/column resolver, sanitizes each label/text through
  `sanitizeImportedText`, bounds the scan (`FmpReadLimits.maxInsertCallRows`,
  default 20 000), and — for each button whose text structures through
  `parseFigureLinesFanOut` to **non-custom** taxonomy figure(s) — builds a
  `ShorthandSeedCandidate{token = label, figures}`. Buttons that only parse to
  `custom` seed nothing (no raw-text shorthands). Where the ALT slot is a
  *distinct* call that also structures, it is offered as a **selectable alternate
  expansion for the same token** (CC toggles the two under one button; a shorthand
  token is unique, so exactly one mapping persists per token). Candidate figures,
  token length, and total count honour the shorthand-store bounds
  (`maxShorthandTargetFigures`/`maxShorthandTokenLength`/`maxShorthandMappings`),
  and candidates dedupe on the normalized token. The app step (`ImportShorthandSeedScreen`)
  previews each candidate's rendered figures; the user picks which to seed (and
  primary vs. alt). Tokens that collide with an **existing** shorthand are
  surfaced in a read-only "already defined — skipped" section — never overwritten
  — which also makes **re-import idempotent** (a second import of the same file
  finds those tokens present and adds nothing). Declining seeds nothing.
- **Terms from `Term` (#1023, maintainer decision 7).** CC keeps the user's
  glossary in a `Term` table: `Term`, `Definition`, `Source` and `Notes`, with
  CC's own timestamps and keys (columns confirmed against a real
  `CallersCompanion2.USR` the maintainer supplied, which holds 2 rows: one
  with a definition and the source "Give and Take - Larry Jennings", one with
  only a teaching note). `extractCcUsrArchive` reads it as `CcTerm`s through
  the same tolerant resolver: every field sanitized (the name single-line), a
  row with no name skipped, a row with a field over the glossary's bounds
  (`maxUserGlossaryNameLength`, `maxUserGlossaryTextLength`, measured after
  normalization, as the glossary measures them) skipped and counted in one
  warning the import review shows (`usr_terms_skipped`), a line break in a
  name read as a space, and the scan bounded fail-closed
  (`FmpReadLimits.maxTermRows`, default 20 000). A term is prose: nothing in
  it is read into a figure or a wording template. The source citation is kept
  whole, as the term payload's `source` (`glossaryTermSource`): one sample
  can't show that CC always writes "title - author", so it is not split. The
  opt-in, previewed step that adds them to the user's glossary
  (`ImportCcTermsScreen`, then `applyCcTermImport`, while the Glossary is
  shown) follows the shorthand seeding, its context read before that step
  because Done on the result dialog closes the review (#1819). It adds each as
  a `term`, with an Undo (maintainer, 2026-10-16:
  a row's description starts as its definition; one with no definition is
  offered unticked until it has one, its notes kept as the entry's notes; and
  a row whose name is taken is never added marked *Rename needed*). As this
  change decided (not the maintainer), a taken row can be left out, or renamed
  with **Edit** and then added. A term already in the glossary with the row's
  stored name, definition and source is taken to be an earlier import of the
  same file and is not offered again.
- Not planned: approximating dialect from `Elements`/button phrasing. The #563
  spike recommended deferring it and shipping nothing (`docs/research/callers-companion.md`).
- Fixture: the publicly downloadable demo `.USR` (kept out of the repo until
  redistribution permission is clarified; local test asset otherwise). CI runs
  against hand-built `.fmp12`/`FmpDatabase` fixtures shaped like the real schema.
- Fallback: parse CC's "copy formatted dance" clipboard/text format for
  one-at-a-time migration.

### 3. ContraDB (6.4)
- Input: the **server-rendered HTML** at `contradb.com/dances/N` (the page a
  normal visitor sees), parsed by `ContraDbHtmlAdapter`. ContraDB serves **no
  JSON** (`dances/N.json` → HTTP 406, no public API), so the rendered page is the
  only path a user can actually reach; they import a dance by pasting its URL.
  The adapter walks the dance table rows into `(section-label, beats,
  figure-text)` and routes each figure line through ContraDB's own reader. A row
  it leaves unrecognized, as a custom move's words often are, is read with
  contra's typed grammar, as Re-check reads a line, if that reads all of it
  (the maintainer, 23 December 2026); a star promenade is not, since its dancer
  is the center in ContraDB's words. A row still unread is read with the ECD
  grammar, as a figure borrowed into the dance (a ContraDB dance is a contra
  dance), and then as a square call's name, and kept only under ADR-010 §4.4's
  rule (`readContraDbBorrowedFigures`; squares lend since ADR-010 §9, "the
  flip"). A row that only says which way the dancers face is not borrowed: it
  joins the figure above or stays text (*End facing*, "The other imports"). A
  row not borrowed whole that reads as a meanwhile (`A while B`) has each side
  its own reading left unread read the same way (`withBorrowedSides`); the row's
  count and progression mark stay on the meanwhile.
  Formation text is normalized before classification; recognized formation text
  is stored as shape only unless the page's optional
  `div.dance-show-preamble` supplies normalized `Formation.detail`, or the name
  is a set shape (triplet, quadruplet, triple minor), which keeps its Proper /
  Improper / Indecent start word, and an ending order in brackets ("(231)"),
  as detail, ahead of any preamble and joined
  with `; `; unclassified
  formation text is retained as detail, after any preamble and with a warning.
- A second, **deprecated** adapter (`ContraDbAdapter`) maps ContraDB's internal
  `figures_json` positional move/parameter model move-for-move onto our taxonomy
  (positional→named table per move, gyre → shoulder_round term migration). It is
  **`@Deprecated` and wired into no live path** — that JSON input is unobtainable
  from the site — and is retained only as reference prior art plus its unit tests.
  Its recognized `start_type` is shape-only, except that a set shape (triplet,
  quadruplet, triple minor) keeps its Proper / Improper / Indecent start word,
  and an ending order in brackets ("(231)"), as detail, ahead of any preamble; normalized `preamble` is stored in
  `Formation.detail`, and only `notes` is stored in `callingNotes`. If an
  unclassified `start_type` and preamble coexist, both are retained in detail
  with the preamble first.
- **`star promenade` maps to the CENTRE params (taxonomy v41, #2789).**
  ContraDB's `who`+`hand` name, as a pair, the dancers with a hand in the
  CENTRE. Our `who` names the dancer you PICK UP on the side (owner ruling,
  2026-08-06, #843), which ContraDB never states. From v26 to v40 these lines
  were therefore declined to custom text; since v41 the centre has params of its
  own, so ContraDB's `who` fills `center` (`gentlespoons`/`ladles`/`ones`/`twos`/
  `first corners`/`second corners` → `role1s`/`role2s`/`ones`/`twos`/
  `firstCorners`/`secondCorners`), its `hand` fills `centerHand` (`*` or none
  states no hand, and nothing is stored), its `circling` fills `travel`, and
  `who` is written as `unspecified` (the maintainer's decision 2 on #2789).
  ContraDB's `who` never reaches ours. A centre, hand or amount the mapping
  cannot express still goes to custom text. Figures stored as custom by an
  earlier import are not rewritten on upgrade; a re-import structures them, and
  so does the re-check of import-gap customs for a whole line that reads as one
  star promenade (#2891, below).

  **Only a line known to be ContraDB's is read this way.** The HTML import
  parses with `contraDbImportFigureFrontEnd` (`parseContraDbFigureLine(…,
  fromContraDb: true)`), whose `_contraDbStarPromenade` reads the subject as the
  centre (none means `gentlespoons`, which libfigure leaves out) and sends any
  `star promenade` line it cannot read to custom, so the shared recognizer never
  sees it. `contraDbHtmlFigureFrontEnd`, first in the free-text fan-out, keeps
  its `declineToCustom` veto (`_declineStarPromenade`, added by #843): text typed
  into the app, its own display and reparsed customs of any dance not from
  ContraDB read the subject as `who`,
  through The Caller's Box front end, because the same words (`role2s star
  promenade ½`) mean a centre in ContraDB's wording and a `who` in the app's.
  For the same reason the re-check of import-gap customs reads a line naming a
  star promenade by the dance's provenance, since the stored text does not say
  which source wrote it (#2891): a ContraDB dance's through
  `parseContraDbFigureLine(…, fromContraDb: true)`, upgraded only for a line
  that is not a side and reads as one star promenade with no note, a Caller's
  Box or Caller's Companion dance's through the fan-out, and any other dance's
  not at all. That rule keeps custom the JSON import's reconstructed text (`star
  promenade twos right 0.5 8`, whose center the HTML grammar cannot find and
  would read as `role1s`) and text typed into the dance, whose subject is `who`:
  a line free-text entry kept custom, and a typed `while` line's side.

  **Deleting a recognizer is not sufficient, and this is the general lesson.**
  The shared recognizers in `figure_parser.dart` are source-neutral: a grammar a
  dialect file removes can still be claimed by the shared layer, silently. That
  is why the veto exists, and why the import front end's recognizer sends an
  unreadable line to custom itself instead of returning nothing. The deprecated
  JSON adapter's `_MoveMap` entry (`star promenade`) maps the same way, with
  `strict` set so an unconvertible value declines the figure.

### Pass-list shorthands: grand right and left, weave the ring and weave the line (#295)

Some source shorthands are best represented as a **sequence of moves we already
have** rather than as a new taxonomy move. `Grand right and left` is the
reference case, and the evidence is a single dance transcribed in **both**
sources — *334* by Diane Silver:

| | A1 | A2 |
|---|---|---|
| TCB #10042 | `(4) N1 neighbor balance (RH)` · **`(4) Grand right and left (N1R;N2L)`** · `(4) N3 neighbor balance (RH)` · `(4) N3 neighbor box the gnat` | **`(4) Grand right and left (N3R;N2L)`** · `(12) N1 neighbor swing` |
| ContraDB #3403 | `[6] 1st neighbors balance & pull by right` · `[2] 2nd neighbors pull by left` · `[8] 3rd neighbors right hand balance & box the gnat` | `[2] 3rd neighbors pull by right` · `[2] 2nd neighbors pull by left` · `[12] 1st neighbors swing` |

ContraDB carries **no** grand-right-and-left figure at all (its ~61-figure
index), but it does carry `pull by dancers` / `pull by direction` — both already
in our taxonomy. A2 settles the beats too: TCB's 4 beats over 2 passes is
ContraDB's 2 + 2. So **no `grand_right_and_left` move is added**;
`grandRightAndLeftFromPassList` (`imports/callersbox_figure_dialect.dart`)
lowers the line onto one `pull_by` per stated pass, carrying that pass's
`who` and `hand`.

**A titled sequence (maintainer's rulings, 2026-12-11).** The maintainer ruled
that a grand right and left is a "named sequence container of pull-bys", so the
pull-bys are wrapped in one `sequence` titled `Grand right and left`, which
carries the line's count. Asked whether the grand right and lefts that already
imported as a flat run of pull-bys should be wrapped too, so that re-importing
changes what those dances store, the maintainer said "Go ahead". Every flat
run of 2 to 4 passes is wrapped *(agent's call, accepted by the session,
2026-12-11)*. A sequence holds at most `kMaxSequenceFigures` (4) figures, so a
pass list longer than that keeps the flat run it had, the name as the first
pass's note *(agent's call, accepted by the session, 2026-12-11: splitting it
into several sequences would invent a grouping, and leaving it custom would
lose a reading the line has today)*. Only a plain line takes that flat
reading: one with a `[with N2]` or a formation, or hand-only codes, stays
custom past four passes, since the flat run has nowhere to keep the note or
the missing dancer. The same rulings read:

- a clause-final `[with N2]` naming dancers the notation resolves, kept as the
  sequence's note (`with N2`); a bracket that names no one it resolves
  (`[with phantoms]`) still stays custom;
- a leading `In columns across the hall,`, kept as the note `in columns across
  the hall`, since `pull_by` has no formation param (a ruling from another
  batch that also applies here). Only that wording is read *(agent's call: it
  is the only formation the corpus writes before a grand right and left)*;
- after that formation, hand-only codes (`(R;L)`), as the ruling asks when a
  formation names the pairs. No pull by states a `who`, since the line does
  not say who meets *(agent's call; guessing a dancer from the line before was
  rejected)*. Hand-only codes with no formation, a list that mixes coded and
  hand-only cells (`(PL;R;L)`), and a second parenthetical saying who starts
  with whom (`(ones and threes begin with neighbor, twos with partner)`, where
  each dancer starts with someone different, which one `who` per pass cannot
  say) stay custom.

`Weave the ring (<pass list>)` becomes a sequence titled `Weave the ring` of one
`pass_by` per pass, with the pass's `who` and `shoulder`: the maintainer's ruling,
2026-12-11, "weave the ring is probably a named sequence of pass-by's"
(`weaveTheRingFromPassList`). It takes the same codes, the same even split and
at most four passes; anything else (`P-n`, `C4`, `SRTBR`, prose inside the
list, a second parenthetical, `Progressive weave the ring …`) stays custom.

`Weave the line with neighbor N2 (L;R to S1; R;L to S2)` reads as `Weave the
line with N2 neighbor` would: `zig_zag` with `who: nextNeighbors` (the
maintainer's ruling, 2026-12-11, "weave the line is a zigzag"). `N0`–`N5` are
read (`N5` since taxonomy v41, #2907); a later neighbour stays custom. Since taxonomy v41 (#2705) a bracket that
is only the weave's path fills `slide`, `places` and `destination` and is not
kept as a note: this line is two places, `slide: left`, to `secondShadows`,
with the midpoint `to S1` dropped. A leg may also end `to partner` or `to
shadow` in words (`L;R to S1; R;L to partner` is two places, to `partners`; the
maintainer, 2026-12-29, for partner, and the agent's call for shadow, the same
form). A bracket that is not only a path (`R;L to N2; L`) keeps the first pair's slide and the
bracket as the note, as every weave did before v41, and one whose second leg
does not start where the first ended (`L;R to N2; L;R to N3`) is not read at
all. `_weavePath` in `callersbox_figure_dialect.dart` has the grammar.

`Veer left with partner` (dance 1060) reads as `zig_zag` with half a place
(`places: 0.5`, taxonomy v41, #2919; the maintainer's ruling, 2026-12-12, "this
is just a half zigzag"), `slide: left` and `who: partners`, keeping the line's
own beats (2 in 33 of the corpus's 36). `veer` must be followed straight by
`left` or `right`; a dancer set may follow `with`, or lead when it is a pair
(`Partner veer left`; a leading role or group such as `Ladies veer left` names
who moves and stays custom: the agent's call), not both; the display line's `to <dancers>` and ender are
read too, so the app's own "veer left with partner to third neighbors into a
ring" reads back in free text. A trailing `; face N3` is kept as the note, as
after any move. Anything else stays custom: `role2s veer left past P1 (role1s
step right)` names two groups moving differently (the maintainer, in the
issue). `_veer` in `figure_parser.dart` has the grammar.

- **Where it runs.** `parseFigureLines`' no-top-level-separator fall-through,
  i.e. after the `||` (meanwhile) and `;` (clause-split) branches decline. A
  `FigureMatch` pre-recognizer can only return ONE move, so this cannot live in
  `tcbFigureFrontEnd.preRecognizers`. Running it only on that fall-through is
  deliberate: a trailing clause is never silently dropped. The one exception
  is a trailing facing (`Grand right and left (PR;C3L;C2R;C1L); face opposite
  neighbor`), which is the sequence's note (T6 batch D, below); any other
  trailing clause keeps the line whole-custom. The
  plural free-text fan-out (`parseFigureLinesFanOut`) inherits it, so typing a
  figure (`demoteNoteTails: true`) and CSV import (without it) read the same
  sequence or flat run as the Caller's Box import. Re-check reads one line with
  the **singular** `parseFigureLineFanOut`, whose Caller's Box attempt now
  tries both readers too *(agent's call, accepted by the session,
  2026-12-11)*: a grand right and left or weave the ring is one sequence, so
  Re-check upgrades a stored custom of it, with four limits that keep it to
  what import reads. A grand right and left of more than four passes is
  several figures, which the singular path cannot return, so it stays custom
  there. A grand right and left or weave the ring that is one side of a
  meanwhile (dance 1834, `Square through 4 (PR;NL;PR;NL) || Grand right and
  left (PR;C3L;C2R;C1L)`) or one part of a modifier stays custom, as import
  leaves it: a side is read one figure at a time, and its beats are the
  container's, so no even split was checked. A stray top-level `;` (`Grand
  right and left (N1R;N2L);`) keeps the line custom on every path, as
  `parseFigureLines`' split does. And the sequence must fit the phrase it
  starts in, checked as below against the dance's phrase structure from
  where the figure starts; a stored line with no phrase structure to check
  against stays custom *(agent's call, 2026-12-11: the fail-safe; the app's
  Re-check always passes the dance's own)*. Re-check does not rebalance a
  10-count line: it reads one stored figure at a time, not the phrase entry
  with its 6-count partner, so the line stays custom there.
- **Trailing clauses wait.** `Grand right and left (R;L;R;L); face across`
  and the like stay custom; reading the trailer as a note is left to a later
  batch *(agent's call, accepted by the session, 2026-12-11)*.
- **Pass codes** are decoded with the SAME people-code map the hey pass-list
  decoder uses (one notation, one map). Glossary-backed:
  `N`/`N1`→`neighbors`, `N0`→`prevNeighbors`, `N2`→`nextNeighbors`,
  `N3`→`thirdNeighbors`, `N4`→`fourthNeighbors`, `N5`→`fifthNeighbors`
  (v41), `O`/`ON`→`oppositeNeighbors` (v41: the glossary's opposite in a
  four-face-four or three-face-three, the neighbor you begin facing, not `C2`'s
  `opposites`), `TB`→`trailBuddies` in a four-face-four or three-face-three and
  `shadows` in any other formation the dance states (v41; with none stated
  it declines), `P`/`P1`→`partners`,
  `P0`→`prevPartners`, `P2`→`nextPartners`, `P3`→`thirdPartners`,
  `P4`→`fourthPartners`, `P5`→`fifthPartners`,
  `S`/`S1`→`shadows`, `S2`→`secondShadows`, `M`/`W`→`role1s`/`role2s`.
  ContraDB reaches the same ordinal tokens by a different route (issue #945):
  its deployed `dialectForFigures` renders `3rd neighbors`/`4th neighbors`/
  `2nd shadows` unconditionally, and — only when a dance uses one of
  those — remaps plain `neighbors`/`next neighbors`/`shadows` to
  `1st neighbors`/`2nd neighbors`/`1st shadows` for every figure in that
  dance. `contradb_figure_dialect.dart`'s `_subjectPhrases` maps all six
  rendered forms back to these same taxonomy tokens, so the two dialects are
  visibly one convention despite the different surface notation.
- **Codes we deliberately do NOT map** (the run is declined rather than
  approximated — what that costs depends on the decoder: the line goes custom
  where the run IS its structure, as in a hey or a grand right and left, but
  merely keeps the taxonomy's defaults where the run only ADDS params, as in
  `square_through` since #799 and every side-slot move since #843): `C4`+
  (TCB's *"Corners (square)"* `C1`–`C3` map, since taxonomy v38, to
  `firstCorners`, `opposites` and `thirdCorners`: a square's corner is a contra
  first corner, maintainer decisions on #1975); `P6`+/`P-n` (mixer partners
  beyond the modelled depth); `N6`+/`N-1`/`N-2`, `S3`+/`S-n` (the
  maintainer's ruling on #2907); `Ph*` (phantoms), `SR*` (`SRTB` included);
  `TB` in a dance that states no formation; and a bare `R`/`L` cell, which states a hand but
  no dancer. One exception: the hey decoders alone (`_hey`, and `_eighthHey`
  for its single cell) read `SRN`/`SRN1` as `sameRoles`, through their own
  `_heyPassPeople` lookup rather than this map.
  Every other `SR*` code, and every other decoder, still declines.
- **Whole-line strictness.** Apart from the formation and bracket above, the
  text outside the pass list must be exactly `grand right and left` (modulo
  filler), so `Progressive grand right and left` (its own glossary figure),
  `Same-role grand right and left`, `… to place` and any second parenthetical
  all stay custom.
- **Beats: even split, or decline.** Each pass gets `beats ~/ passCount`, and a
  line whose beats do **not** divide evenly stays custom — an uneven split would
  invent a per-pass duration the source never states. The emitted figures
  therefore sum **exactly** to the source total, which is also the sequence's
  own count, so `deriveSections` is unaffected. When this was written exactly
  one corpus line hit the decline (`(8) Grand right and left (N0L;N1R;N2L)`);
  since the mixer partner codes mapped (taxonomy v24), the common
  `(10) Grand right and left (P1R;P2L;P3R;P4L)` hits it too. On a line of its
  own (typed entry, CSV import, Re-check, which read one line, not its
  phrase entry) it stays
  custom.
- **A 10-count, four-pass grand right and left in its phrase.** The
  maintainer's ruling, 2026-12-11: "Read them as 2 beats each and hand the
  extra remainder back to whatever 6-count figure shares the phrase with
  them". The Caller's Box importer does this in its phrase pass
  (`_rebalanceTenCountGrandRightAndLeft`), before the lines are read: when a
  phrase entry holds exactly two lines, a `(10)` grand right and left of four
  passes and one other line stating `(6)`, in either order, both are read as
  `(8)` (dance 17836: `(6) N2 C1 corner allemande left 1` / `(10) Grand right
  and left (PR;C3L;C2R;C1L) [with N2]` becomes a custom figure of 8 and a
  sequence of four 2-beat pull-bys). The phrase total does not change. Only
  that shape is rebalanced *(the coordinator's call, 2026-12-11)*: three
  passes in 8 or 10, 16 over 6 or 7, the `begin with` lines and 5 over 2 all
  stay custom. The pair is left as it was when the grand right and left would
  not read at 8 (negative partners, `C4`+, hand-only codes with no formation),
  when the other line states a span, or when the other line would read
  differently at 8 than at 6 but for its count (`Square through 2` is
  balanced in 8, not in 6). A custom 6-count line takes the remainder too
  *(agent's call, 2026-12-11: the ruling says "whatever" 6-count figure, and
  a custom figure's count is as much the dancers' time as any other's)*.
- **The sequence fits its phrase.** The Caller's Box importer keeps a grand
  right and left or weave the ring sequence only where it is no longer than
  the phrase it starts in (`_fitPassListSequences`), the check
  `_groupNamedCompounds` makes for a named compound, since the editor will
  not hold a longer one. One that does not fit becomes, for a plain grand
  right and left, the flat run it read as before 2026-12-11; for anything
  else (a weave the ring, or a grand right and left with a note or hand-only
  codes, read only since then), the custom line it was. A child of a
  compound (`(16) Mixer:` over `(12) Grand right and left (…)`) is never one
  of these sequences, since nothing there knows where it starts: a plain
  grand right and left child is its flat run, and any other keeps the block
  on its custom fallback *(agent's call, 2026-12-11: the corpus writes no such
  child)*. Re-check makes the same check (above). Typed entry and CSV import
  have no phrase structure, and do not check. So no grand right and left or
  weave the ring sequence the importer or Re-check makes is longer than the
  phrase it starts in.
- **Shorthand preserved.** The sequence's title is `Grand right and left`, and
  a titled container's canonical line opens with its title, so the
  caller-meaningful name stays searchable. A flat run of more than four passes
  keeps it as the first pass's note `grand right and left`, as every grand
  right and left did before 2026-12-11.
- **Security (OWASP).** Imported text is untrusted: the fan-out is capped at
  `kMaxPassListCells` (12; the corpus maximum is 8), mirroring
  `kMaxMeanwhileSides`. Over the cap — or on any malformed input — the line
  degrades to the unchanged whole-custom figure, never an unbounded fan-out or a
  throw.
- **Corpus outcome (at #295; see below for 2026-12-11):** 128 of the 353 `grand right and left` lines decompose; the
  rest decline honestly (163 on an unmappable code, 56 on leftover prose, 3 with
  no pass list, 2 degenerate, 1 on non-divisible beats). Whole-corpus structured
  share, with the compound-children change below: **75.09% → 76.24%**.
- **Corpus outcome of the 2026-12-11 rulings** (every `Permission: full` dance
  of the local Caller's Box mirror imported before and after, from main at
  `27ebaabeb`): 178 dances change. In 122 the only change is a flat run of
  pull-bys becoming the titled sequence (175 runs of 2, 3 or 4 passes across 124
  dances; the 2 six-pass runs, dances 12008 and 12009, stay flat). In 56, 61
  custom lines now read: the 6 `In columns across the hall, grand right and left
  (R;L)`, `Grand right and left (PR;C1L;C2R;C3L) [with N3]`, 9 weave the rings,
  8 weave the lines with a numbered neighbour, and 37 10-count grand right and
  lefts rebalanced with their 6-count figure (of the 43 phrases of that shape;
  the other 6 have passes that do not read). Custom figures go from 12,291 to
  12,230. No structured figure is lost, no dance's total beats change, and
  none of the new sequences was too long for its phrase in this corpus, so the
  phrase-fit check above changed nothing here.

#### The unified `gate` (taxonomy v22)

`gate` and `rotation_gate` are ONE move now, and the two importers fill
**different, non-overlapping halves** of it — which is the whole reason the
merge is lossless:

| slot | ContraDB | The Caller's Box |
|---|---|---|
| `who` (extends a hand, **backs up**) | `subject_pair` | — |
| `whom` (**walks forward**) | `object_pairs_or_ones_or_twos` | the `(ones forward)` annotation |
| `pair` (the pairing you gate **with**) | — | `Neighbor`/`Partner`/`Shadow`/`N2 neighbor`… |
| `direction` (cw / ccw / **mirror**) | — | stated |
| `travel` (amount) | — | stated |
| `endFacing` (the **ending facing**) | `gate_face` | — |

- **TCB's subject goes to `pair`, never `who`.** libfigure `figure.js:844` says
  ContraDB's subject backs up while its object walks forward, and
  `chooser.js:114` shows the subject domain (`chooser_pair`) cannot even hold
  `neighbors`/`partners`. TCB names the pairing, not a side, so reusing `who`
  would silently reinterpret every imported TCB gate. (Same class of bug as the
  `mad_robin` `who`/`whom` split.)
- **Nobody guesses the ending facing.** ContraDB states it literally
  (`figure.js:841` emits the words "to face"); no TCB gate in the corpus states
  a cardinal one, so `endFacing` stays `unspecified` for the user to fill in (a
  `; face up` clause would fill it; see *Caller's Box facing and shape lines*). It is no longer derived
  from rotation geometry — that derivation assumed a nominal across-the-set
  start and was wrong after any orientation-changing figure (see
  `docs/design/figure-taxonomy.md`).
- **The TCB `(ones forward)` annotation is no longer lost.** 82 of the corpus's
  186 gate lines carry one, and a structured gate used to drop it (the `()`/`[]`
  strip is recognition-only, so only the *custom* fallback kept it). A
  `tcbFigureFrontEnd` pre-recognizer now runs ahead of the shared recognizers and
  delegates the grammar to `recognizeSharedFigureLine`, then splits the
  annotations by whether the stated verb matches a slot's meaning:
  - `"<dancers> forward"`, dancers resolvable via `resolveDancerSetPhrase`
    (60 lines) → **`whom`**. `whom` means exactly "walks forward", so this is
    source-verified rather than inferred.
  - **Stationary** phrasings (`(men stay put)`, `(women are posts)`,
    `(centers are posts)`) fit NEITHER slot — `whom` walks forward and `who`
    backs up, so both move — and are never structured.
  - `"… forward"` naming an unmodelled set (`M1+W2 forward`, `ends forward`,
    `twos and fours forward`, and `(twos split ones)`) → note-only.
  Consumed annotations do not also become a note (notes render as their own row
  beside the figure line, so duplicating the words would read as a bug);
  everything unconsumed is preserved verbatim, so
  `[Ones and twos] Neighbor mirror gate 3/4 (twos forward)` yields
  `whom: twos` plus the note `Ones and twos`. Display: `whom` has no readable
  ContraDB position without a subject, so a TCB gate states it as a trailing
  `", ones forward"` clause while the ContraDB shape keeps `"<who> gate <whom>"`.
- **Security (OWASP).** The annotation extractor bounds every axis: at most 8
  annotations per line, at most 120 characters captured per annotation (a longer
  one simply doesn't match), and the joined note is truncated at 200 characters.
  Unterminated or empty brackets and purely-numeric annotations are skipped. A
  line the pre-recognizer can't fully resolve falls through untouched — never a
  half-structured figure, never a throw.
- **Counts after a figure.** A bracketed number of 1 to 64 at the end of a line,
  with or without `beats`, is the line's count, as `Circle Left (8 beats)` is in
  a beta tester's Caller's Companion library; at the end of a side of a
  meanwhile it is that side's own (the maintainer, 25 December 2026;
  `takeCountAfter`, and `parseFigureLinesFanOut` for a side). Typed entry,
  Re-check, a contra dance from Caller's Companion and the spreadsheet import
  read one so. A count the line states twice is read once, and two that disagree
  leave the line text. A number inside a line is not a count (`Neighbor (1)
  swing` names a neighbor). On a line with a `;` outside brackets or with a count
  inside it (`Women set (4), turn single right (4)`), the last count may be the
  last step's. Typed entry and a contra dance from Caller's Companion read a line
  that counts each figure a figure at a time (below). Any other such line reads
  as it did before: clause by clause at its `;`s in typed entry and in a
  spreadsheet line whose clauses each say `beats`;
  with the count the line's in a spreadsheet line with one count in `beats`, at
  its end (`partner swing; cast down (8 beats)`, as the text export writes two
  figures called with one count); and with the count as a note elsewhere *(agent's
  call, 26 December 2026; rejected: the whole line's count everywhere, which
  gives the first step the last one's)*. The
  Caller's Box writes no count after a figure, and its import still notes one.
  The text export writes the count of a side that differs from its group's
  (`danceCardFigureLines`; the maintainer, 23 December 2026), as a bare number,
  since a sheet reads the line's last count in the app's other languages but not
  a side's. It writes one only where contra's grammar takes each count on its
  side: not in `long lines forward & back while role1s give & take partner`, one
  figure with a modifier, which a count would make text, nor beside a side whose
  own words hold a `;`. It writes none in an English dance, whose reader takes no
  side's count. In a square dance most lines of contra figures come back as text,
  with the number in it or without *(agent's calls, 26 December 2026; rejected:
  the count in words, `(4 Schläge)`, which a sheet read into that side's text)*.
- **Annotations the readers read past.** The Caller's Box import drops an
  annotation it cannot decode that has no lower-case letter: a hand or pass code
  (#744's shape rule, measured on that corpus). Typed entry, Re-check and the
  Caller's Companion and spreadsheet imports read through the same readers, and
  there it is the caller's own words, so `parseFigureLinesFanOut` and
  `parseFigureLineFanOut` keep one as the note of the figure, or the side of a
  meanwhile, it is written on: `Cross trails (PR, NL)` keeps `PR, NL` (the
  maintainer, 23 December 2026). It is one the line reads the same without, so
  one with brackets inside it (`[Groups of three (ones+M2, threes+W2)]`) is
  kept too, as the Caller's Box import does. One beside a balance's hand (`[Ones and threes] Partner
  balance (RH)`, `Partner balance (LH) (on side)`) is a note in every import: the
  reader takes the hand off and reads the rest through every other entry
  (`_balanceBesideHand`; the maintainer, 27 December 2026: "This detail should
  not be lost"). A balance with two hand
  annotations stays text (no corpus line has either).
  A range at the start is taken off before the rest is read, and is the note:
  with it there, `(1-4) Ones pass through across (1R)` was text, since the
  readers take a hand code only on a line with nothing else in brackets. (A
  range on a line an English dance lends is read as its bars.) A line with more
  than eight asides becomes text, which bounds the re-reading *(agent's call; no
  line of the corpus has more than five besides its count)*.
- **An amount in brackets, typed.** Free-text entry reads the amount of `do si do
  (1 1/2)` as the figure's (`_readBracketedAmounts`), where the readers keep it as a
  note, or drop it on a side of a meanwhile. It does so only when that gives one
  figure an amount that it lacks and changes nothing else, so `swing (1/2)` and
  `allemande left once (1 1/2)` keep the note *(agent's call; the alternative,
  always reading the amount, would make text of the first)*. `balance while first
  corners gypsy (1 1/2)` still loses it: with the amount, the balance would be
  everyone's and not the neighbors'. A figure with two amounts in brackets, as in
  `circle left (half) (twice)`, gets neither. It tries lines of up to 150
  characters, or clauses in a line with a shorthand, and six amounts in each. In a
  square dance only a line that comes to the contra or the English reader is read
  so, since a side of a meanwhile that the square reader took would cost the other
  side its reading. Contra's reader comes first there, so an amount can make a
  line its figure instead of an English one, as it does without brackets. The editor's **Add figures from text**
  and the Dance Organiser import read their lines as typed entry does; no other
  import is changed. A whole number in brackets is a
  count, and one of 3 or more with a fraction stays a note: the English reader takes
  the 4 of `circle left 4 1/2` for hands.
- **An amount that starts a typed line** (`1 1/2 allemande left neighbor`) is not
  a count of 1 before a half. A figure that takes no amount there is text: `1 1/2
  hey, ladies start right shoulder` and an English `1 1/2 poussette` were read as
  half of one in 1 beat. A `;` line with such a clause is text whole, as it is
  with any other clause that isn't read
  *(agent's call; rejected: keeping a reading known to be wrong)*.

- **A count for each figure of a line.** Typed entry in a contra or an English
  dance, and a contra dance from Caller's Companion, read `partner do si do (8)
  partner swing (8)` and `(8) partner do si do (8) partner swing` as two figures
  (`readCountedFigures`). The Dance Organiser import does too, as it reads its
  lines as typed entry does. The maintainer asked for this on 29 December 2026;
  what follows is the author's call:
  - A line is read so only where nothing leaves in doubt whose a count is. One
    that is in doubt reads as it did. So does an imported one when dividing it
    would leave a part as text and fewer figures read, though it may have none of
    its counts then. *Rejected:* listing the wordings where a number
    is no count. Reviews of two versions that did found more of them each time.
  - Every count has to lead its figure, or every one follow it. With one missing
    at the end (`circle left (8) partner swing`), one too many, words after the
    last count, or a `;` between a figure and its count (`(12) balance (4);
    swing`), nothing says whose a count is. Nor with one count for two figures
    that a `;` divides (`(8) circle left; star left (8) partner swing`).
  - Every figure that reads has to read in full. Words that the app leaves
    over, which a figure read by itself keeps as its note, may say who dances
    it or the next, or when: `ones down the center (8) up the center with
    partner (8)`, `neighbor swing (ones end facing down) (8) down the hall
    (8)`, `women circle right (while men circle left) (8)`. Or they are a
    figure with no count, as in `ladies chain, star left (8) partner swing
    (8)`. So the line reads as it did. *Rejected:* splitting it and keeping the
    words as notes, with a rule for each kind of words that matters. Reviews
    kept finding more kinds. It would divide 40 more lines of Library B
    (ADR-015 §1.3), and 37 more of its 975 dances would come to 64 beats.
  - The count at the line's edge can be for the whole line: `(16) promenade across
    (8) ladies chain`, `promenade across (8) ladies chain (16)`. It is in doubt
    when it is 8, 16 or another multiple of 8 and more than the others together.
    That costs little: the counts of a figure each make a phrase or half of one,
    8 or 16 beats, in 496 of the 551 lines of Library B that have a count for each
    figure by these rules but this one, and no line with an 8 or a 16 in doubt
    comes to either. Seven of the 551 are in doubt.
  - So is a line of three counts or more that only rise, which may count on
    through it: `circle left (8) star left (16) partner swing (24)`. Library B has
    none. Counts that come to 16 are their figures' own, since they make a phrase:
    `(2) slide left (6) circle left 3/4 (8) neighbor swing`.
  - So is a line with only its last count in `beats`. The app's card writes a
    figure it kept as text that way, and that count is the first figure's: `(8)
    partner do si do (12) partner swing` is `A1  partner do si do (12) partner
    swing (8 beats)`. The **Add figures from text** sheet splits no line written
    the card's way at its counts, whatever they say, nor a figure's note, four
    spaces in under it (`readFigureTextLine`).
  - So is a line whose figures may not be danced one after the other: one with a
    `||` or a `//`, with a `while`, `as`, `meanwhile`, `at the same time` or the like
    beside a count, or with any other sign there that sets one figure against the
    next: `partner swing (8) / neighbor swing (8)`.
  - So is one with a number that may be no count of beats: one before `places`,
    `hands` and the like (`circle left (3) places`), a range (`(1-4)`), a count of
    bars, one over 64, or one outside brackets or written as nothing else reads a
    count (`circle left 8 beats`, `circle left (8 counts)`). No figure takes one
    beat, so a `(1)` is no count either.
  - A number up to 4 may say how far the figure before it goes: `square through
    (4)`, `ladies chain (2)`. It is in doubt when it isn't the beats that the
    figure usually takes, and the figure can go a number of places and its words
    don't say how many (`cast off`), or usually takes more than twice as long
    (`_haveOtherNumber`): `ladies chain (4)` is half a chain's time. Where the
    counts follow their figures and don't come to a multiple of 8, twice as long is
    enough: the 2 in `box circulate (2) neighbor swing (12)`, but not in `down the
    hall (6) turn alone (2)`. After a hey it may be how many dance it (`half hey
    (4)`). It is a count where it says `beats`, or where the counts lead their
    figures and come to a multiple of 8, but for an odd one: `(13) circle left (3)
    partner swing`. A 2 or 3 after `swing neighbor` may be which neighbor it is.
    After a dancer and before the figure (`neighbor (1) swing`) it belongs to the
    figure, as an amount does (`(1 1/2)`), and leaves nothing in doubt.
  - So is a line with a count inside a phrase: after words that only name
    dancers (`ladies (2) chain (8)`), or after or before a word that joins the
    two (`lines of (4) down the hall`, `partner swing (8) or neighbor swing (8)`).
    More words do so where the counts follow their figures. A count in front of
    its figure starts one: `(6) circle left 3/4 to (4) with shadow, box the gnat`.
    A remark in brackets behind a count may go with either figure: `partner swing
    (8) (end facing down) ladies chain (8)`.
  - Each figure is read as a line of its own. Where it doesn't say who dances it,
    or with whom, it gets the dancers it gets there, unless the line names others
    that it may be for (`leaveDancersOpen`). Then the line reads as it did:
    - Everyone, or a figure that has nobody to name, is in doubt after any figure
      that one role or couple danced: `women star right (8) star left (8)`, `ones
      down the hall (8) partner swing (8) up the hall (8)`. Not after a chain, which
      ends with everyone in a courtesy turn.
    - Partners or neighbors are in doubt after others named last, and before
      another pair: `neighbor gypsy (4) and swing (12)`, `box the gnat (4) neighbor
      swing (12)`, `men roll away (4) neighbor swing (12)`.
    - One role or couple is in doubt after another, anywhere before it: the second
      chain of `men chain (8), chain (8)` would be the ladies'.
    - All of them are in doubt after words that the app can't read, which an import
      keeps as text: `(8) Those facing out star right (8) star left`.

    It goes by what each figure was read as, and by the kind of each param in the
    taxonomy. *Rejected:* holding everyone in doubt only after some danced the like
    of the figure, and looking for dancers in the words of a part that can't be read.
    Both took lists of moves and words, and reviews kept finding one that was
    missing. This rule leaves 2 more lines of Library B whole. *Rejected* too: asking
    every figure after the first to name its dancers, since everyone circles after a
    neighbor swing; and dividing an imported line there when it was text. Library B
    has 23 of those, and 8 of them would give a box the gnat or a star through to the
    partner, right after a balance with the neighbor.
  - So does a line with a figure that leaves its count over, as a shorthand for
    several figures does.
  - A balance folds into the move after it by the rule of Caller's Companion
    comma lines (`foldBalance`), with both counts: `(4) N RH balance (4) Box the
    gnat` is the neighbors' box the gnat in 8 beats. Not across a `;`, which
    says that they are two figures. A move read with a balance for its count alone
    takes this one as that balance (`(4) balance (8) square through`). Where it
    can't, the line is in doubt: `(4) balance the ring (8) square through` would
    have two balances. So is one whose balance names nobody and comes after another
    figure, since it may be for that one's dancers or in the wave it ends in:
    `ladies form a long wave (4) balance (4) partner swing (8)`, `rory o'more right
    (4) balance (4) partner swing (8)`. And one whose balance is one role's or
    couple's, when the move names nobody: `women balance (4) swing (12)`. No balance
    takes longer than its move, so `(12) neighbor balance (4) swing` is in doubt too.
  - Where one figure's words don't read, nor those before them unless they are
    a balance, but the two together are one figure with nothing left over, they
    are that figure: `(4) Balance the ring (4) spin to the right` is a
    petronella in 8 beats. After any other figure such words may well be a
    second one: `partners siding (8) left shoulder (8)`, `petronella (8)
    reverse (8)`.
  - A typed line is taken only when every figure reads, and one with a `;` only
    when reading it by its `;`s leaves something unread. One that is a shorthand
    of the caller's, with a count of its own or without, isn't split, nor is a
    contra line with a part that only says which way its dancers face. Nor is
    one with a part that is a shorthand for one of the caller's compounds or own
    figures: the reader doesn't know those, and would take the words for a
    figure of the app's (`anyCountedFigure`). An import keeps the figures that
    read and leaves the others as text with their counts, as it does for an
    English line. Re-check changes one stored figure into one figure, so it does
    not split a line, except one that needs a line the caller has explained
    (ADR-015).
  - Contra and square lines of a spreadsheet, and a square dance's lines, aren't
    split. A line of up to 300 characters and 8 figures is, which is more than a
    line of a card holds.

#### Mirror figures (#2829, taxonomy v41)

TCB writes a mirror figure as the word `mirror` and, on most lines, who
splits whom: `Neighbor mirror allemande 1 & 1/2 (ones split twos)`,
`Mirror mad robin around neighbor (twos split ones)`. Before v41 every such
line on an `allemande`, `do_si_do`, `pass_through`, `shoulder_round`,
`mad_robin` or `pull_by` was `custom`.

- **The shared grammar** (`figure_parser.dart`, `_takeMirror`) reads `mirror`
  on those six moves into the side param (`hand`, `shoulder`, or the mad
  robin's `direction`), and a `<pair> split <pair>` in the words into
  `center`, so the display's own `neighbor mirror allemande 1½, ones split
  twos` reads back. A mirror line that also states a side (`mirror allemande
  left`, `mirror seesaw`) contradicts itself and stays `custom`. The
  `pass_by` alias reads `mirror pass by` too (`_passByNamed`), as the display
  writes it. A mirror pass
  through reads its leading dancer set as `who`; a plain one still does not
  (the walk-forward notes under the shared parser say why).
- **The `(X split Y)` annotation** is read by the `_mirrorSplitAnnotation`
  pre-recognizer, shaped like the gate's: it fires only on a line holding
  `mirror` with an annotation that the shared grammar reads as a mirrored
  figure of one of the six moves. Move aliases are resolved only for this
  lookup: `Neighbor mirror pass by (ones split twos)` extracts the same
  `center` as literal `pass through`, while keeping its `pass_by` identity.
  - `(ones split twos)`, `(women split men)`: the first pair goes to
    `center`. The split pair is derived from it (`invertPairDancerSet`), never
    stored, by the maintainer's ruling (2026-12-12).
  - A split whose pairs are not each other's inverse (`(ones split threes)`)
    declines the whole line to `custom`, so no figure shows the wrong split
    pair (the agent's call, recorded on #2829).
  - Every other annotation is kept verbatim as the note: per-group hands
    (`(Ones R, Twos L, Threes R, Fours L)`), a split naming dancers no token
    holds (`(right-end pair split left-end pair)`), and a split that changes
    during the figure (`(twos split ones to begin)`).
- **ContraDB** has no mirror figure, so its own wording never reads as one,
  and its structured params map to neither value
  (`contradb_advanced_params_test.dart`). Its text dialect does read the
  app's display of a mirror mad robin (`mirror mad robin around neighbor,
  twos split ones`), so a displayed figure reads back.

#### Square through pass list (#799)

TCB writes a square through's dancer sets and hands as a compact pass list —
`Square through 2 (N2R;SL)` is "pass N2 by the right, then the shadow by the
left". The `()`/`[]` strip is recognition-only, so before #799 that payload was
dropped **before** recognition and the line structured as a bare
`square through 2` with only `places` set. The other params then fell to their
`square_through` MoveDef defaults — `who: partners`, `who2: neighbors`,
`hand: right`, `balance: true` — which do not merely lose the pass detail: they
assert the **wrong** dancers, and the `balance: true` default renders a balance
the line never states. Inside the `interrupted square through` compound that
motivated the issue that balance is **doubled**, because the balance is already
its own sub-figure on the line above.

The `_squareThroughPassList` pre-recognizer (a `FigureMatch` decoder, mirroring
the `hey` pass-list decoder — same `tcbPassPeople` map) reads the codes:

- **Odd 1-based passes → `who`, even passes → `who2`,** and the two must each
  name a single consistent dancer (a square through of `n` alternates between
  two sets).
- **Hands alternate by position parity;** the base (`hand`) is position 1's, and
  every cell must agree with the alternation or the line declines.
- **`balance: false` is emitted explicitly** for import fidelity — TCB writes the
  balance as a separate line, never inline on a square-through line, so a
  standalone `Square through n (…)` carries none. This mirrors `rory_o_more`,
  which forces `balance: false` for the same reason. On a standalone line the
  beat rule then replaces it (see *Square through balance* below, #1975), so
  `(8) Square through 2 (PR;NL)` is balanced; inside a compound it stands.
  (The decoder does not itself
  fold a preceding balance line in. The adapter's cross-line Fold 1 does, but
  only a `<who> balance` whose stated subject equals the square through's
  effective `who`; a ring or wave balance stays its own figure.)

**Whole-line strictness / prefer-custom.** The text outside the pass list must be
exactly `square through <n>` (modulo filler), or `square through <n> without
hands` for the circular hey below, `n` in 2..10; the cell count must
equal `n`. A bare `square through` straight before a pass list takes its `n`
from the cell count: `Square through (NR;PL;NR)` is a square through three
(maintainer ruling, 2026-12-05, Out of Bounds: "neighbor pull by right, then
partner pull by left, then neighbor pull by right"), not the default square
through two with a balance, and so is a Caller's Companion comma list
`Square through (NR, PL, NR)` (maintainer, the same day), with no balance
either. A comma list with no count that does not decode is kept as the note
but not counted (an agent's call). Without hands the count is still required
(an agent's call), wherever `without hands` stands; every cell must be `<people-code><R|L>` with the code in
`tcbPassPeople`. A second parenthetical, an `interrupted`/`modified` qualifier, a
trailing clause, an unmappable code (`C4`+, out-of-range neighbors, a bare
`R`/`L`), an inconsistent dancer or a non-alternating hand all return `null`, so
the line falls through to the shared recognizer's bare, defaulted reading rather
than being half-structured. The exception is a Caller's Companion comma list
(below): words after it are a note unless they open another clause (#1971), and
on a square through with hands a list of pass codes that does not decode, such
as `(NR, PR)` whose hands do not alternate, becomes the note instead of
returning `null` (#1975). Any other comma bracket (`(W roll R, M side-step L)`)
still returns `null`, so the per-role and prose readers after it get it (#744).
Untrusted import text is length-capped **before**
the pass list is split into cells (`_boundedPassListCells`), so a hostile line
with millions of `;` is rejected in O(1) rather than allocating the oversized
list first — a bound shared with the hey and grand-right-and-left decoders (the
`n <= 10` cap then keeps the accepted count small).

The defect is the whole class of `Square through <n> (<pass list>)` lines, not
only the reported "2". This decoder changes no line's structured/custom status
(the line already structured, just with defaults), so the corpus structured
share is unchanged.

**Not full ContraDB parity.** ContraDB and TCB encode this dance's first dancer
**differently** — ContraDB's `square through two - neighbors …` gives
`who: neighbors`, while TCB's `N2R` gives `who: nextNeighbors`. This is a
source-level discrepancy, not something the importer reconciles, so the two
imports of *Tangled Yarns* remain distinguishable on `who` even after the fix;
what the fix removes is the fabricated dancers and the doubled balance.

#### Square through without hands → circular hey

TCB has no circular hey of its own. It writes one as a square through without
hands: `Square through 3 without hands (NR;PL;NR)` (dances 20273 and 527). With
`without hands` between the count and the pass list, the same pass-list decoder
yields a `circular_hey`: `changes` is `n`, `who` is the odd cells' dancers,
`who2` (taxonomy v37) is the even cells' dancers, and `shoulder` is the first
cell's side. So `(NR;SL)` is neighbors by the right, then shadows by the left.

The pass list names who passes and by which shoulder, not whether the first
pass runs across or along the set, so `where` is left to the taxonomy default,
as for TCB heys.

Caller's Companion writes the same list with commas, `Square through 3 without
hands (NR, PL, NR) to new Neighbor`; that list decodes the same way and the words
after it become the note (#1971), unless they open another clause (`, then
balance`, `and swing`), which leaves the line custom for this reader (the
Caller's Companion mapper may then split it at its commas, see *Caller's
Companion comma lines* below). A comma list on a square
through *with* hands is read the same way (maintainer decision on #1975), and its
cells may be spaced (`P R, N1 L`) or spell the relationship (`Neighbor R,
Partner L`). Before #1975 such a list was dropped when the line had only
capitals, as the Caller's Box front end strips a code-only bracket; a list of
pass codes that does not decode is now kept as the note, and any other comma
bracket is left to the per-role and prose readers. Without a pass list nothing says who starts, so
there is no circular hey: the line reads as a `square_through` with
`places: n`, `balance: false` and the note "without hands" (maintainer decision
on #1971). A `without hands` line with a pass-list-shaped bracket that does not
decode stays custom, as does one whose second group repeats the first (a ring of four never passes the same
group twice running), when that group is outside `who2`'s vocabulary, and on
any failure of the square-through checks above. Lines imported before this
change keep their custom text; there is no backfill (maintainer decision on the
PR that added this mapping).

### Caller's Box T6 batch D: either-or, `Modified`, formation prefixes and trailing clauses

Family P11 of the Caller's Box custom-figure survey (2026-12-11), read in
`tcbFigureFrontEnd` and `parseFigureLines`
(`imports/callersbox_figure_dialect.dart`). The `Modified`, formation
prefix, centre-wave and triangle readers read a line only when every other
reader and the shared grammar leave it unread. The either-or reader is listed
first and claims a top-level `//` line before the others, reading its first
alternative through them; no other reader read such a line before it. The
`;` tail notes, the `balance while` meanwhile and the grand right and left's
facing note each need a clause or side that does not read on its own, so
they read only lines that were custom before. Measured on the
full-permission corpus against `main` at 5845716b2: 192 dances change, custom
figures fall from 12,230 to 11,985, no dance's total beats change, and no
structured figure is lost. Seven balance lines in five dances now fold into
the figure they balance, kept as `balance: true`, as the existing cross-line
folds do: a `Balance ring` into the `As couples, petronella turn` after it
(dances 2573, 2574, 11956), and a role balance into the centre wave the line
before it now reads (9814, 14001).

Who decided each reading:

- **Either-or (the maintainer).** `A // B (dancer's choice)`: "Read the first,
  second as a note". The note is `or B` (`or B or C` for more). The line
  reads only when the first alternative reads cleanly, as a structured figure
  with no note of its own; otherwise it stays custom, as do `Person one and
  person five …` and `P-1 partner …` lines (the maintainer). An alternative
  that is only a bracket (`go down the hall (M1-W2-M2-W1) // (M1-W1-M2-W2)`)
  is another order of the same figure and keeps the line custom. An
  either-or figure takes part in no fold, as either line of a two-line fold
  or any line of a three-line one, so its note stays on its own line (both
  agent's calls; the rejected alternative let a `Partner balance // Neighbor
  balance` fold into the swing after it). A `//` that shares its line with
  a `;`, `||` or `while` clause reads as it did before batch D, the reader
  off for the whole line: `A // B || C // D` (dance 10157) does not mean the
  first alternatives danced together, and in `A // B; face across` the
  facing may belong to either *(agent's call, from a review)*.
- **`Modified` (the maintainer's ruling 2).** "'Modified' on any move …
  becomes a note, as on contra corners": the word is removed, the rest read,
  and `modified` goes before the notes of that reading. A line with the word
  twice and one where no word follows it stay custom (agent's calls), and
  so does one marked `(continued)` (the maintainer, 2026-12-12: such a line
  stays custom).
- **A formation prefix (the maintainer's ruling 1).** On a move with no
  formation param (`In lines of three, neighbor do si do`, `As couples,
  partner seesaw`), the prefix, lower-cased, is a note on the move. The
  prefixes are `In (a) line(s) of two`–`eight`, `In long lines`, `In (a) wave
  of four`, `In a two-faced line`, `In (a|two) big ring(s)`, `In a ring (of
  n)`, `As couples`, `As a couple`, `As twosomes`, `As threesomes` and `As
  long lines`, each before a comma *(agent's call)*. A balance, a balance the
  ring, a star and a circle keep the line custom: no param holds their shape
  with a group. A balance's `formation` (taxonomy v41, #2809) names the whole
  set's shape, so a balance reads only after a prefix that names one of its
  `formation` shapes, through the shared grammar (`In long lines, balance`), and a star's or circle's shape has
  no issue *(agent's call)*. `In a line of four, go down the hall` already read
  before batch D, without its prefix, which the maintainer confirmed on
  2026-12-11: "Just drop the 'In a line of four' - it's understood and
  standard for contra dance". The other hall prefixes (`In a line of two`,
  `In a line of three`) keep their line custom, as before *(the
  coordinator's call on the ruling's scope)*. The walk's order of dancers is its
  note (`(M1-W2-M2-W1)`: *A hall walk's closing facing*, below).
- **Trailing clauses.** On the Caller's Box only, a trailing clause that is
  not on the shared note allowlist is still a note after a `contra_corners`
  (any clause: the maintainer, "recognize the semicolon split as two separate
  figures when appropriate, otherwise parse to a note"), a `do_si_do`
  (`finish back-to-back …`, `<dancer> face …`), a `star` (those and `form
  arches`) or an `allemande` (`form diagonal wave of four …`) (the
  coordinator's proposed readings, approved for the batch). `Form long wave
  of <role> in center` reads as `form_a_long_wave` by that role. `<dancers>
  turn contra corners 1/2` is half a contra corners (taxonomy v41, #2847),
  its trailing clause a note as on a full one. `Center people` reads as
  `centers` wherever `Centers` does (#2893's acceptance criterion, the
  implementing agent's proposal); with another dancer
  (`Center people and right-end partner …`) the line stays custom, as
  `centers` does not name the pair.
- **The coordinator's calls.** `Right and left through in a triangle (…)` is
  `right_left_through` with the rest as its note; `<role> balance while
  <move>` is a meanwhile of the two when both read; a grand right and left
  followed by a facing is the sequence with the facing as its note.

**Forming a facing star (the maintainer, 2026-12-11).** "I imagine the next
figure *is* the facing star, so forming a facing star could just be a note on
the preceding figure." A `; form facing star` clause is the line's note after
any figure *(agent's call: the same ruling)*. A `Form facing star …` line of
its own becomes a note on the structured figure before it in its phrase only
when it takes no count. Of a forming line with its own count, the maintainer
said "Leave these custom", so it stays custom on every path and no beat
moves: every such line in the corpus has a count (dance 7595's `(1) Form
facing star`, 11400's `(4) Form facing star (MR, WL, free hand to
neighbor)`, 19511's `(2) Form facing star [with N2]`), so all of them read
as on main. A `Balance facing star` after the forming line (dances 6871,
11400, 16189, 16190) is the facing star the note refers to (the maintainer,
2026-12-11: "Yes"), and those lines read as they did.

For a 0-count line, the line must be `Form (a) facing star` with at most one
bracket after it, so nothing with a `;`, `||`, `//` or `while` takes part
*(agent's call, from a review's finding)*. These are the agent's calls too:
the line stays custom after a container, after an either-or figure, after a
figure the importer tracks for later handling (a bare long wave, a pass
list, a square through, which a copy would drop out of), and after a figure
itself made by a fold of two lines (a balance and the swing it folded into;
offering it to the folded figure would be a second pass no corpus line
needs). With no such figure before it, the line stays custom, as it does
when typed or stored, and it never reads as a `facing_star` of its own.

An either-or line, custom or not, also takes part in none of the folds
across a phrase boundary *(agent's call, from a review's finding)*.

These stay custom: a long wave `for all in center` (the 2026-11-23 ruling
says neither long-wave move can say "for all"; asked again, the maintainer
"agreed" on 2026-12-11); a long wave of one role `holding left hands` and
`finish on original side` after a star *(agent's calls)*; intersecting waves
(the maintainer). Row 38's other two readings, keeping a sequence when one
indented step stays custom and reading a header with no colon, are not built:
the maintainer, 2026-12-11, "neither for now". The first would change the
compound rule that a block is never half-structured, and the second 26
dances' total beats.

**Note order.** Each reader puts its note before the notes of the reading it
wraps. The batch D readers claim a line only after every other reader
declines it, so another reader that claims the line wraps them and its note
comes first (`Partner modified Jersey twirl` is `Jersey twirl; modified`);
between two of them the one listed first wraps the other (`modified; in
lines of three`).

**Folds.** In the importer, a figure read with a batch D note (`modified`, a
formation prefix, a trailing clause) may take in the line beside it, as the
petronella above takes the balance before it, but is never folded away into
another figure, which would then wear its note: dance 12702's `Neighbor
modified right shoulder round (keep …)` stays a shoulder round before its
swing rather than becoming a meltdown swing noted `modified` *(the
coordinator's call, from a review)*. A centre wave read this way that leaves
the role balance after it with nothing to read against (dances 4379, 5825) is
put back as the text it was, so the balance keeps its reading *(agent's
call)*.

**Parity.** Typed entry, CSV import and the Caller's Companion import read a
line through `parseFigureLinesFanOut`, which also tries ContraDB's front end
and takes the reading that leaves least unexplained. ContraDB reads `A // B`
as `A` with the note `// B`, so the tie-break does not count the `or` that
joins an either-or note's alternatives and counts a `//` left in a note as
two, and the Caller's Box reading, with its hand or subject (`Ones balance
(RH) // …` keeps `hand: right`), wins on every path. Of the corpus's 66
distinct wordings with a top-level `//` (beat count removed; the same 66 in
full-permission dances), the import reads 38 with no custom part (counted
2026-12-11), and CSV import reads all 38 as the import does. Typed entry
and Re-check (of a dance not from The Caller's Box) keep the leftover rule
(#1971), which keeps custom a line whose
note names a move or a turn amount: 11 of the 38 (`Partner allemande left 1
// Partner allemande left 1 & 1/2 (dancer's choice)`, `Circle left 3/4 //
Circle right 3/4`) and `Right and left through in a triangle (pull right by
current corner; courtesy turn next)` stay custom there; the other 27 read as
the import does (`Ones swing // Neighbor swing (ones' choice)`). Re-check
(`reparseImportGapFigures`, through `parseFigureLineFanOut`) reads one stored
line and does not split it at a `;` itself, so it reads the either-or,
`Modified`, prefix, `balance while` and grand right and left lines as typed
entry does, and leaves a stored custom with any other `;` tail as it is,
apart from the facing and shape tails and batch E's slice and give and take
(one figure), below.

### Caller's Box facing and shape lines (survey family T5)

Family T5 of the Caller's Box custom-figure survey: a clause, or a 0-count
line of its own, that only says which way dancers face or what shape they
form, after a figure that reads (`C1 corner swing; form square`, `Partner
swing; ones face down, others face up`, `(0) Face neighbor`). The
maintainer's ruling (2026-12-12): where the figure "already carr[ies] an
endFacing … fold the facing into those as a parameterized value, then fold
the rest into the figure note"; `form wave of four` "is an existing figure,
form short waves. The others can be notes".

- **What counts** (`isTcbFacingOrFormingStatement` in
  `callersbox_figure_dialect.dart`): `form` and a square, diamond, ring,
  column, line or lines, two-faced line, or a wave of some number, with
  whatever follows; `face …`, `all face …`, `individually, face …`; and one
  or more `<dancers> face …` joined by commas. A `<dancers> face …` clause
  with `and` in it is a move (`twos face each other and fall back`), and
  keeps its line custom *(agent's call)*; a `form …` clause is a shape
  whatever follows it (the corpus has four with `and`, all shapes), and a
  bare `face …` clause was already a note after any figure. `Form wave of four` is not one: it already reads as
  `form_short_waves` when it is a clause of its own, and a wave-of-four
  clause that does not read (`… with couple from another square`, `…
  without hands (NR,ML)`) keeps its line custom rather than hiding the
  figure in a note *(agent's call)*.
- **The param.** A bare `face <x>` after a swing or a gate is its
  `endFacing` when `<x>` is `up`, `down`, `out`, `in` or `along`, or
  `across`, which is `in` (the maintainer, 2026-12-12: "face across is a
  swing with endfacing=in"; `face in` and a gate's `across` the same, the
  agent's call). The display does not show a swing's `in`, its default.
  After a
  courtesy turn, a dancer (`face N3`) is its `endFacing`; a cardinal stays a
  note, since that param is a dancer. A figure that already states its
  facing keeps it, and the clause is a note (`tcbWithEndFacing`). This
  applies to every Caller's Box `; face …` clause, not only the T5 lines,
  so a swing that used to carry `face up` or the like as a note now carries
  it as the param; Re-check reads only custom figures, so it leaves a swing
  stored that way as it is.
- **A facing after a hey** (`Hey (WR;NL;MR;PL;WR;NL;MR;PL); face N3`) is the
  hey's `meetTarget` when its bracket lists every pass, four for a half hey and
  eight for a full one: the hey keeps its length and ends facing them (taxonomy
  v42). A half hey that lists three passes and ends `face N2` is
  `lessThanHalf`, until the next neighbors meet: it stops short of the fourth
  pass. Both are the maintainer's (2026-12-29; the three-pass reading 2026-11-24,
  for that wording only). `face next` is the next neighbors after every pass
  *(agent's call)*. Any other count of passes, and three with a ricochet or a
  pass marked `~`, keeps the length its words give and the clause as a note
  (`_heyWithFacing`; *agent's call*).
- **`form two-faced line` after a weave the line** is its `ender: allemande`,
  the ender that leaves that line (the maintainer, 2026-12-29). `form two-faced
  line with N2` sets the ender and stays a note too, for whom it names
  (`_weaveIntoTwoFacedLine`).
- **`finish proper` after a swing** sets `endFacing: up` and stays a note (the
  maintainer, 2026-12-29): a couple facing up is proper. A facing the line
  states wins, also one `endFacing` cannot hold (`finish proper; face partner`,
  dance 16845), which stays a note with nothing filled
  (`_swingFinishingProper`; *agent's call*).
- These three read a clause of the figure's own line, as it is imported. A
  figure stored before keeps its note, as with `face up` above.
- **Everything else is a note** on the figure before it, after any move
  (`_tcbHostTailNote`), as batch D's trailing clauses are, and held out of
  any fold that would move it, as they are.
- **A 0-count line of its own** becomes the note (or the param) of the
  structured, non-container figure before it in its phrase, under the rules
  for a 0-count `Form facing star` line above. A facing line with its own
  count stays custom after any figure but a hall walk; after a hall walk it
  is the walk's `face` ender (below, #2911).
- **The other imports** (ContraDB, Caller's Companion, spreadsheet, Dance
  Organiser), and the lines of the **Add figures from text** sheet, place a
  contra dance's facing line as this import does, with no count or, after a
  hall walk, with one (`addContraLine`), and do not borrow it as ECD's `face`;
  a line that only names a shape stays text there. Re-check leaves a stored
  facing line as text (the maintainer, 25 December 2026; ADR-010 §9, "A facing
  line in the other imports"). The last two read a line as typed, so
  `readContraFacingLine` first makes text of what typed entry reads as a `face`
  (the maintainer, 27 December 2026: "Align on a single import behavior"). Typed
  on its own in the Move box, `Face partner` is still ECD's `face`.
- **A side of a meanwhile** (`Ones go up outside || Twos swing; face up`)
  reads the same way when every clause after the first is a facing, a shape
  or a clause on the note allowlist (`finish proper`), and the side reads as
  one figure (`lineWithTrailingFacings`); a side that would be two figures
  (`Men orbit clockwise 1/4; form wave of four`) stays custom, since a side
  holds one figure *(agent's calls)*.
- **A side that is only a facing** (`Ones fall back || [Twos and threes]
  face neighbor`) stays custom in a contra dance, from every import, typed
  and in Re-check: the lenders do not make ECD's `face` of it (the
  maintainer, 25 December 2026; ADR-010 §9, "A facing side of a
  meanwhile"). A side that only names a shape (`Form a ring`) stays custom
  too: no lender reads one.
- **A line whose every side is a facing** (`(0) Men face down || Women face
  up`) is one line and not a meanwhile (`everySideFaces`): with no count it
  is the note of the figure before it, under the rules above, and custom
  text when no figure comes before it (the maintainer, 23 December 2026).
  The ContraDB, Caller's Companion and spreadsheet imports fold a `||` one the
  same way (*The other imports*, below). Typed entry keeps it as one custom
  line, as every path keeps a `while` one *(agent's call)*.
- **Parity.** Typed entry and CSV import read a line's trailing clauses through
  `parseFigureLines`, as the import does. Re-check's single-line reader does
  not split at `;`, so Re-check tries `lineWithTrailingFacings` first on
  every stored custom line and side *(agent's call)*, requiring the move
  before the clauses to read on its own as typed entry reads it: `Partner
  swing (and back); face up` stays custom there, as it does when typed.
- **Not built.** A 0-count facing after a figure made by a two-line fold (a
  balance and the swing it folded into) stays custom, as for the facing
  star (one corpus case, inside a meanwhile). `; face up; face down` keeps
  the first as the param and the second as a note *(agent's calls)*.

Measured on the full-permission corpus against `main` at 3d0bdf572: 729
dances change, custom figures fall from 11,111 to 10,775, and no dance's
total beats change. Of the 213 lines the survey found foldable, 204 read;
the other nine are the wave-of-four lines above and the `and` line. 36
structured figures in the dances that change fold into the move that now
reads after them, as they already do when that move reads: a balance into
a swing (`prefix: balance`) or a petronella (`balance: true`), a shoulder
round into a meltdown swing.

### Caller's Box T6 batch E: pull by turning, mad robin around, slices, hole-in-the-wall, couple heys

Rows of the T6 survey sheet the maintainer marked "Parser fix", and two of
their answers to the questions on it (2026-12-12), read in
`tcbFigureFrontEnd` and `parseFigureLines`
(`imports/callersbox_figure_dialect.dart`). The pull by, mad robin and
slice readers read a line only when every other reader and the shared
grammar leave it unread. The couple's hey for three is read in its place in
the list, after the dolphin hey. The hole-in-the-wall trade and the slice
and give and take are each read as one line first.

- **Pull by turning (row 41).** `Partner pull by right, individually
  turning counterclockwise 1/2` is the pull by with the turn as its note:
  "turning kept as note on the pull by". Only a pull by takes it *(agent's
  call)*.
- **Mad robin around (row 53).** `around shadow S1`, `shadow S2` and
  `partner P1` fill `whom` (`shadows`, `secondShadows`, `partners`): "mad
  robin `whom` can carry shadows, second shadows". A subject before `mad
  robin` (`Ones mad robin …`) is the note, since `who` is the pair that
  steps in front, which the parser leaves unspecified for The Caller's Box,
  and `around stationary neighbor` keeps `stationary` as the note *(agent's
  calls)*.
- **Slices (row 50).** `Reverse-order slice left`, `Slice left with
  neighbor` and `Half slice left` (in the corpus with a `; form line of four
  facing down the hall` tail, which the facing and shape reading above makes
  the note too) are slices with the qualifier as the note: "the rest are
  just standard slices with notes". `Double slice left` stays
  custom: as a compound's header it is a slice with a diagonal return only
  when its steps say so *(agent's call)*. `Slice right; role2s
  give-and-take neighbor N2` is one `modifier` of the slice and the give and
  take, where before it was two figures, the slice with the beats and a
  0-beat give and take: "This is a modifier, slice + take". A meanwhile
  side reads it too, on import and in Re-check *(agent's call)*.
- **A couple's hey for three.** `As a couple, ones hey for three with twos
  (ones pass M2R to begin)` is a dolphin hey, as the maintainer answered,
  read as `Dolphin hey (ones pass M2R to begin)` is. `with twos`, a
  fraction, `(across)` and a closing parenthetical (`(ones in tandem, …)`)
  are the note, since `dolphin_hey` has no place
  for them *(agent's call)*. A couple that is not the one in the pass code,
  or a `with` group that does not hold the dancer passed first, stays
  custom.

In both modifiers the children carry no beats and the container
carries the line's, as for a `while` modifier. Typed entry and CSV import
read these as the import does (`parseFigureLines`), and Re-check
(`_attemptLine`) reads both modifier lines too, with `tcbNamedModifier`.

- **Hole-in-the-wall trade (row 33).** `Hole-in-the-wall trade with
  partner` is "a modifier container with those two figures and the
  hole-in-the-wall title": a pass through across by the pair named, then a
  turn alone, titled "Hole-in-the-wall trade" (`tcbHoleInTheWall`). The
  Caller's Box writes it as a heading over its own steps (a go forward, a
  shoulder round 1/2 and a fall back); the maintainer ruled that "all of
  these are describing the same thing", so the heading reads as their
  figure and the steps are its note, as a known heading's always are. The
  pair is `with partner`, `with neighbor N3`, or a subject (`Twos … with
  partner`), and `on right diagonal` is the pass through's `where`. The
  heading is trusted over its steps: TCB 16879's `Hole-in-the-wall trade
  with neighbor` over a `Partner right shoulder round 1/2` is the
  neighbors' trade, the steps in the note. *Agent's calls*: steps that go
  round by the left make the pass through's shoulder left; a heading
  written without its colon (TCB 975, 10153) is a heading too, where its
  steps sum to its beats; a subject together with `with neighbor` or a code,
  or a code of another kind than its word, stays custom. A `Modified` heading reads
  as the trade, with the note `modified`, only when its steps are the
  ruling's (TCB 16953). The five whose steps end in `Men give-and-take
  neighbor` (10007, 205, 221, 312, 9972) end the neighbors side by side,
  which the trade does not, so they keep their reading on `main`, a
  sequence titled with the heading; a `Modified` line typed or Re-checked,
  with no steps to see, stays custom. The maintainer confirmed the five
  headings' reading on 2026-12-12; the typed and Re-checked line is the
  agent's call.

Measured on the full-permission corpus against `main` at 67b48fe00: 79
dances change and custom figures fall from 10,775 to 10,715. Total beats
change only in the two dances with a colonless hole-in-the-wall heading
(975, 10153), which counted the heading and its steps both; their two
shoulder rounds, now the heading's note, are the only structured figures
lost.

### Caller's Box relational trailers (survey family S8)

A Caller's Box line that is one figure the importer reads and then a
relational trailer that reads as nothing is that figure, the trailer its
note: `Ones cast down to bottom, inverting lines. Others follow` is the
ones' cast with the note `inverting lines; Others follow`, and `Partner
swing (in center); twos separate` the swing with `in center; twos
separate`. The maintainer asked for this on 2026-12-12 ("accept those lines
with the declined trailer passed through to a note on the recognized
figure"). It is read in `tcbFigureWithTrailerNote`
(`imports/callersbox_figure_dialect.dart`), which `parseFigureLines` tries
on a Caller's Box line it would otherwise leave custom; typed entry reads
through `parseFigureLines`, and Re-check's single-line reading
(`_attemptLine`) tries it on a line it leaves custom. They agreed, when it was
made, on every whole corpus line it reads except two, `Dolphin hey 1 (ones pass W2L to begin);
return to starting place of A1` (TCB 18904, 18905) and `Dolphin hey 1
(twos pass W1L to begin); return to starting place of 2A1 [with N2]` (TCB
18905), where typed entry and Re-check already set the head's `1` aside as
a leftover on `main`.

The figure is the longest part before a top-level `; `, `. `, `, ` or ` (`
that reads, and the trailer the rest (a trailer that is one `( … )` was
already the figure's note before S8). The trailer is read clause by clause, split at its own
top-level `; `, `. `, `, ` and ` (`. *Agent's calls*:

- Every clause must be on an allowlist, so no figure and no dancer's trip
  hides in a note, and any other trailing clause keeps its line as it was (a hall
  walk's closing bend and the words on how it goes have a reader of their own,
  *A hall walk's closing facing*, below).
  The trailer is either:
  - one `return` to where the dancers began, with no dancers of its own
    (`return to original places`, `return to starting place of A1`; not
    to a progressed or next place, a trip), and nothing else,
    after a star, a hey, a dolphin hey or a swing, which leave the dancers
    in a known place. After a lead, a cast, a forward and back or a
    promenade the return is the trip back, and a return with dancers of
    its own, or after another clause naming dancers, is their trip; or
  - clauses in which dancers `follow` (naming at most whom and the place
    they end at: `Ones follow to second place`), only after a cast, a lead
    up or down the hall or a figure eight, whose path they follow; in
    which dancers `separate`, with no destination; or positions (`past
    threes`, `in center`, `inverting lines`, `next empty position`, `polka
    step`), with at least one follow or separate; or
  - after a swing alone, clauses that say where it leaves the dancers: `finish
    next to partner`, `finish proper`, `improper` or `progressed`, `finish with
    ones on left`. *The maintainer ruled it for the Caller's Box import on 25
    December 2026 ("a swing with a manner, the manner as its note").*

  The same ruling covers a manner before any trailer, which `_swingWithManner`
  reads by taking it off the line: `Women swing cross-armed`, `Partner swing
  counterclockwise (in center)`, `Ones swing, shifting down to bottom`. What is
  left must read as one swing, so `Neighbor swing cross-armed; form wave of four`
  stays custom *(agent's call: the wave would be a step with no beats)*.

  So `role1s go forward; turn alone; return`, `Ones lead down; return`,
  `Ones lead up; return to place. role1 two follow`, `Partner swing; twos
  separate; return to original place`, `Partner swing; twos follow to
  second place`, `Partner swing; separate; bend the line`, `…; fall back to
  place` and `…; finish across from shadow` stay custom, and so do clauses
  that reach
  a formation (`twos separate to ends of line of four`) and the others'
  shift (`Ones sashay down (past twos; threes), others move up`). A clause
  the reader takes as a figure declines the line however it is worded.
- `Follows` is not the verb: it is the Leads/Follows dialect's role2
  (`Partner swing. Follows`).
- A line with `continued` stays custom: it marks the rest of a figure begun
  in the phrase before (`Dip and dive (continued)`), and read as a figure
  the dance would do it twice. The maintainer confirmed this on
  2026-12-12.
- It reads whole lines as `parseFigureLines` gets them: the steps under a
  compound heading, and each side of a `fall back` meanwhile. The import and
  Re-check read each side of an ordinary `||` line so too (*A side as a line of
  its own*, below); typed entry does not, so `Ones swing, shifting down ||
  Threes cast up (past ones)` (dance 1555) keeps its first side as text there. The
  reading with batch D's qualifier notes off (how a `;` line read before
  them) does not use it.

Measured on the full-permission corpus against `main` at 7b23abad9: 91
dances change and custom figures fall from 10,532 to 10,427, with no beat
total changed and no structured figure lost. Most are family S8's; the rest are lines of other families with the same kind of
trailer, most of them single dancers (`role2 one go down outside. role1
one follow`).

### Caller's Box broken heys (survey family S10)

The Caller's Box writes a hey that a turn interrupts as a pass list ending
in the turn: `Broken hey 1/2 (WL;PR;men allemande left 1)`. `tcbBrokenHey`
reads it as two figures, the hey until the turning pair meet and then the
turn, in `parseFigureLines` (import and typed entry) on a line otherwise
left custom.

- **The maintainer's reading** (2026-12-12), from TCB 17858: that line is
  `hey {length: lessThanHalf, meetTarget: role1s, pass1: role2s, shoulder:
  left, pass2: partners}` in 4 beats, then `allemande {who: role1s, hand:
  left, travel: 1}` in 4. The maintainer said the pass list decides the
  who, the shoulder and the length case by case.
- **The agent's calls:**
  - The passes are plain codes (`W`, `M`, `P*`, `N*`, `S*`, and since
    taxonomy v41 `O`, `ON` and `TB`, #2907, each as `tcbPassPerson` reads
    it, so a `TB` by the dance's formation) alternating between the centre
    pair (`W`, `M`, alternating) and a pair at the ends (also alternating,
    by the dancers each code names: `O` then `ON`, or `N` then `N1`, is one
    pair twice and stays custom), with
    alternating shoulders, at least two of them. `pass1`, `shoulder`, `pass2`, `where` and a
    `with hands` note are what the hey reader makes of the first two.
  - The turn takes the next centre pass, by that pair (its `who` is the
    `meetTarget`), and is an allemande or a shoulder round that states its
    own hand or shoulder, with its own distance and no note (so no `//`
    alternative).
  - The length is the turning pair's meeting: their first is
    `lessThanHalf` and must be on a `1/2` or `1/4` line; their second is
    `betweenHalfAndFull` and must be on a line with no fraction, `1` or
    `3/4` (TCB writes both `Broken hey (…)` and `Broken hey 3/4 (…)` for six
    passes and a turn). Rejected: the length from the pass count alone,
    which would read a `1/2` line as a second meeting.
  - Each pass is 2 beats and the turn takes the rest, from 4 to 8 beats.
    Rejected: any count, which gave `(9) Broken hey 1/2 with hands
    (NR;WL;PR;men allemande left 1)` a 3-beat allemande once around. The
    corpus's turns take 4 or 6.
  - Typed entry reads a broken hey only with its count (`(8) Broken hey
    …`): without one, the turn has no beats.
  - A leading `Broken` is optional: `Hey 1/2 (ML;NR;women allemande left
    1/2)` is the same shape.
  - A ricochet, a pull by, a turn by a pair at the ends, a clause after
    the turn and a `[with …]` stay custom.
- Re-check unrecognized figures does not read a stored broken hey: it
  upgrades one figure to one figure, but for a line the caller has explained
  (ADR-015).

Measured on the full-permission corpus against `main` at 8b8cf9e2c: 60
dances change and 62 custom figures become a hey and a turn (custom figures
fall from 10,373 to 10,311), with no beat total
changed and no structured figure lost. That measurement predates the `O`,
`ON` and `TB` end pairs (#2907).

### Caller's Box glossed headings (survey family S7, batch F)

The Caller's Box sometimes writes a figure's name, then a colon, then a gloss
saying what the figure does. Where the name is a figure the contra taxonomy has
and the gloss only describes it, `tcbGlossedHeading` reads the line as that
figure. It does so in `parseFigureLines` (import and typed entry) and in Re-check
unrecognized figures, on a line otherwise left custom. The petronella's gloss
(`Reverse petronella turn: move CW one place …`) is read by the shared parser
instead.

- **The maintainer approved both readings** (2026-12-12): the trade the wave
  gloss read into `trade_the_wave`, and the modified box the gnat gloss kept
  as a note.
- **Trade the wave.** `Trade the wave: Trade places with partner in arc (PR);
  form new wave (NL,MR), all facing other direction` is `trade_the_wave
  {sides: neighbors, center: role1s, centerHand: right}`. The new wave's codes
  give `sides`, `center` and `centerHand`. The dancers who trade are `sides`'
  opposite, as the move's display has it. `without hands` becomes the note.
  The agent's calls:
  - The traders must be `sides`' opposite. The arc's code must be the
    traders' by the right, because the move has no left trade. The wave's two
    hands must differ. So `Trade places with neighbor in arc (PR) … (PL,MR)`
    (18443, 18691) stays custom.
  - A gloss with no codes (`form new wave, all facing other direction`) is
    read only when partners trade. It gives `sides` neighbors, and the centre
    keeps the move's default, role1s by the right, which is The Caller's Box
    glossary's sample for that trade, and the centre of every partner trade
    that states its codes (6 lines). Rejected: keeping these lines custom,
    which would leave 16 of the 23 read. A neighbor trade with no codes
    (18832, 20247) stays custom: the three neighbor trades that state their
    codes disagree on the centre (19277 has role2s by the left; 18443 and
    18691, whose arc code is not the traders', have role1s by the right), so
    the default would be a guess.
  - No balance is read, because none of the glosses states one. The line's
    count is kept.
- **Modified box the gnat.** `Partner modified box the gnat: Trade places
  with joined right hands (…)` is the box the gnat its heading reads as. Its
  note is `modified: ` followed by the gloss. The agent's calls: the gloss
  holds no `,` or `;` outside parentheses and no `//`, `||` or `while`, so no
  second figure or alternative hides in the note, and the heading's only note
  is `modified`, so no other note is lost.
- **Sweep a quarter** is not read here. `Sweep a quarter: With partner,
  shift clockwise 1/4 around group of four` names no contra figure: it is
  the square call `sq_sweep_a_quarter`, which the square-call name reader
  reads with the gloss as its note (`readSquareCallName`, ADR-010 §9, "The
  Caller's Box's glossed sweep a quarter"), so a contra dance borrows it
  on every path. `Broken circle left 1/4 (women draw neighbor clockwise 1/4)`
  is that call too, with its direction and gloss as the note (ADR-010 §9, "The
  Caller's Box's broken circle").
- **Measured** on the full-permission corpus against `main` at 83370986e: 19
  dances change and custom figures fall from 10,196 to 10,168. That is 23 of
  the 27 trade the wave lines and all 4 modified box the gnat lines. The 28th
  is one 0-beat `Face center` line, which now folds into the trade before it
  as that figure's note. No beat totals change and no structured figure is
  lost.

### Caller's Box two heys for three at once (survey family T6, row 8)

The Caller's Box writes two heys for three danced at the same time, one
by each dancer of a couple. `tcbTwoHeysForThree` reads such a line as a
meanwhile of two `hey_for_three`s. It runs in `parseFigureLines` (import and
typed entry) and in Re-check unrecognized figures, only on a line otherwise
left custom.

- **The maintainer's readings** (2026-12-12):
  - `Hey for three across (ones pass NL to begin) [M1+threes, W1+twos]` is
    "a hey for three with who=firstLark and whom=thirdRobin alongside a hey
    for three with who=firstRobin and whom=secondLark". With `SRNL`/`SRNR`
    the `whom` is the same role as the `who`.
  - `Hey for three along (ones and twos pass right to begin)` is "[first
    lark + second robin] and [first robin + second lark]".
  - `L`/`R` is the shoulder of both heys, and each hey takes the line's
    full count, which the meanwhile carries.
  - `where` is the standard hey's (taxonomy v41, `figure-taxonomy.md`):
    along or across, as the line says.
- **The agent's calls:**
  - The two couples of an along line must differ.
  - `where` is stored only when it is along: `across` is its default, so a
    bracket line's heys hold no param a v40 build does not know.
  - A bracket names the passing couple's role1 and role2, in either order,
    and pairs them with two other couples that differ from each other. The
    bracket may come before the line or after it, but there must be only
    one.
  - `hey_for_three` has no length, so a fraction (`Hey for three 1/2 …`,
    `1 & 1/6 … (finish 213)`) keeps the line custom. So does anything else
    on the line, and an along line written with dancers rather than couples
    (`(M1+W2, W1+M3 pass right to begin)`).
- **Measured** on the full-permission corpus against `main` at e823e5d78
  (which has the glossed-heading reading above): 29 dances change, and 31
  custom figures become meanwhiles (custom figures fall from 10,168 to
  10,137). No beat totals change and no
  structured figure is lost.

### Caller's Box loops (survey family T6, row 23)

The Caller's Box writes a loop, a cast that turns out and comes back to the
same place, as `Men loop right`, most often as one side of a `||` line
(`Women allemande left 1 || Men loop right`, dance 2510). Since taxonomy v41
`cast.places` takes 0 (`figure-taxonomy.md`), and the shared parser's `_loop`
reads `<dancer> loop left|right` as that cast, so import, typed entry and
Re-check unrecognized figures all read it.

- **The maintainer's readings:** "`cast`, but updated to accept 0 places.
  When places is zero, the text goes from "larks cast back left" to just a
  plain "larks cast left". All loop lines with recognized named dancers
  parse to this, but unrecognized groups remain custom" (2026-12-12). Loop
  left and right are the cast's `direction`. `Men loop clockwise around
  partner` stays custom ("Leave looping around someone custom"), and `Men
  loop right to neighbor's place` (dance 130) is a loop with `to neighbor's
  place` as its note (the agent's proposal, approved).
- **A bare cast is a loop too** (the maintainer, 2026-12-13): `_cast` reads
  a shoulder with no `back` and no count (`Men cast counterclockwise`,
  dance 6153) as 0 places, so the app's own "role1s cast left" reads back
  as itself. `cast back left` keeps places unstated, as before.
- **The agent's calls:**
  - A bare cast around someone (`Women cast clockwise around neighbor`,
    dance 14650) or to a place keeps places unstated, as before. A loop
    around someone is not a loop, by the maintainer's ruling above.
  - So does one with The Caller's Box's `(past …)` run, `(cw)`/`(ccw)` or
    `, inverting lines` (`_tcbCast`): each says the cast travels, so the run
    still fills `places` (`Women cast clockwise (past N2)` is 1 place) and
    the others leave it unstated.
  - `loop` must be followed straight by its side. The only words it takes
    after that are `to <dancer>'s place`; a numbered place or `to the top`
    is a cast that travels, and stays custom.
  - `First corner positions` and `Others` are not dancer sets the parser
    knows, so those lines stay custom.
- **Measured** on the full-permission corpus against `main` at ce44d036b:
  39 dances change, and custom figures fall from 9,467 to 9,432. The 35
  lines include one side of a `Modified figure eight 1/2` whose stated
  sequence now reads whole. Ten casts that were already read, all bare
  (`Men cast counterclockwise`, `Women cast clockwise || Men pass left`),
  gain 0 places. No beat totals change and no structured figure is lost.

### A hall walk's closing facing (#2911)

The Caller's Box writes a line that turns to face someone at the end of a
walk down or up the hall as a counted line of its own: `(6) In a line of
four, go up the hall (W2-M1-W1-M2)` then `(2) Face neighbor` (dance 10090).
The maintainer's rulings (2026-12-13, on the issue):

- **It folds into the walk as its `face` ender** (contra taxonomy v41), with
  whom the line faces as `faceWhom`, a dancer, and the beats summed:
  `Face neighbor` → `neighbors`, `Face partner` → `partners`, `Face woman
  two` → `twosRole2`, `Face same-role neighbor` → `sameRoles`, and `Face
  neighbor N2` → `nextNeighbors`, read as `Face N2` is *(agent's call)*.
  A code reads as everywhere else in the dialect (`tcbPassPerson`): `Face O`
  and `Face ON` → `oppositeNeighbors`, and `Face TB` by the dance's
  formation, `trailBuddies` in a four-face-four or three-face-three dance and
  `shadows` in any other stated one but `other`; with no formation, or
  `other`, its words stay the note (#2907).
- **A facing that names no dancer folds too**, with `faceWhom` unstated and
  its words the note: `Face center of line of four`, `Face across`, `Face
  center`, `Individually, face across` (the last keeps its words as the
  note however it reads, since `individually` says more than whom).
- **Only a line where the whole line turns folds**: `Face …`,
  `Individually, face …`, `All face …`. `As couples, ones face out` stays
  its own figure (the maintainer), since the ender would say the whole line
  turned, and so does any `<dancers> face …` line *(agent's call, the same
  reasoning)*.
- **`Bend the line; face …`** folds as `ender: bendTheLine`, the facing the
  note (`face up`), when every clause after the bend is a facing; one with
  anything else after the bend (`Bend the line; pass through across (PR);
  face up`, dance 8239) or a shape (`; form ring`, *agent's call*) stays its
  own figure.
- **`(backwards)` on a walk** is its `facing: backward` (dance 1013), the field that
  `up the hall backward` fills when typed; it was only a note before.
  `(ones backwards, twos forwards)` (dance 11584) stays the note, as the field
  covers everyone in the walk. *Agent's call, from the maintainer on wave balances, 26
  December 2026: "consider what is already handled by the figure".*
- **A bend at the end of the walk's own line** is that ender too: `In a line of
  four, go up the hall (backwards); bend the line` (dance 1421). Words that say how
  or how far the line goes, `to new neighbors`, `to bottom`, `hopping` or `in
  shoulder/waist position with partner`, are the walk's note. *The
  maintainer, 25 December 2026: "Lines of four up or down the hall are the standard
  down/up the hall. Lines of three stay custom."*
- **The order the dancers stand in** (`In a line of four, go down the hall
  (W2-M1-W1-M2)`) starts the walk's note, in role words that every dialect shows
  as its own: `second role2, first role1, first role2, second role1` is "second
  robin, first lark, first robin, second lark". The maintainer, 27 December 2026:
  "This detail should not be lost", and that it be stored so, over a field for the
  letters in each dialect, which would change the dialect format. Typed entry,
  Re-check and the other imports read a line in these words the same way
  (`_tcbHallBrackets`); `down the hall (W2-M1-W1-M2)`, typed without `go`,
  keeps the letters. A line of three or of six stays text, in the source's own
  letters, and so does a line of four that is offered as either of two figures
  (`A // B`).
- **A facing along the hall's own axis stays its own figure** *(agent's
  call; no ruling covers it)*: `Face up`, `Face down the hall (in a line of
  four)`, `Face back up`, `Face the music`, `Face the other way`
  (`isAlongHallFacing`, a prefix match, so what follows the direction does
  not rescue it). It can mean the line turns around, which `turnAlone` or
  `turnCouple` says, not that it turns to face someone. The figure-text
  reader makes the same call: typed `down the hall and turn to face up`
  keeps `face up` in the note. No catalogue line takes this path: the
  measurement below is byte-identical with and without the check.

The facing line must be straight after the walk in the same phrase, have a
count (a 0-count one is the 0-count fold's, above), and have no top-level
`;`, `||` or `//`, no `while` and no `and`. The fold replaces only the
neutral `none` ender a hall line reads as, never one it states *(agent's
call)*. A walk whose own line ends with the bend states one (dance 1421), so a
facing line after it would stay a figure of its own; no corpus dance has the two
together. Re-check does not fold across figures, so a dance imported
before keeps its two figures until it is imported again.

Measured on the 382 dances of the live catalogue (database of 2026-06-25)
that have a `hall` line followed by a `face` line, imported on `main` at
b373af748 and on this change merged with it: 105 dances change, custom figures fall from
581 to 464 (105 facing lines of the ten wordings above, 3 of `Face across`
and `Face center`, and 9 `Bend the line; face …`), and no dance's total
beats change. The issue's own census, from the maintainer's mirror, counts
106 lines in 96 dances for the ten wordings.

### 4. Generic JSON (6.6)
- Our own canonical archive format (figures, programs, custom fields, provenance,
  dialect definitions). It serves both backup/restore and user-to-user sharing
  through explicit serialization modes: share mode omits custom fields marked
  `shareable = false`, while backup mode preserves every custom field and value.
  Versioned schema; forward-compatible reader.
- **A full backup is not imported.** A backup (a JSON object whose envelope
  key is `backupContainer`) opened as a share file, or chosen, pasted or
  fetched by URL on Import dances, is refused and pointed to Restore
  (`isBackupContainerJson` and `ArchiveIntakeRejectionReason.backup` in
  `app/lib/src/data/archive_intake_service.dart`; #2725). A file or
  response over its import cap but within `kMaxBackupFileBytes` (50 MiB),
  and any text longer than `importMaxResponseBytes` (8 MiB of UTF-16
  units, a close proxy for bytes) on any route, is judged from its opening bytes alone
  (`startsWithBackupEnvelope`), never parsed (#2759); shorter text is
  parsed to decide. A `.csv`, `.txt` or
  `.md` file is sniffed the same way at any size (see the spreadsheet's
  *Bounding untrusted input*).
- **Unreadable entries are counted (#3119).** The codec skips a dance or
  program entry it cannot read (not an object, or a decode failure) and records
  it as an `ArchiveError` with the in-memory `entrySkipped` flag; an entry
  dropped for a value a newer version wrote is listed in `droppedEntities`.
  `GenericJsonAdapter.discover` counts both (`unreadableEntryCount`), for
  dances and programs only (implementer's call: those are what the review
  offers as rows; a skipped choreographer or level is not), and raises one `archive_entries_unreadable` batch
  warning whose `data` holds only `count`. Both the dance path and a shared
  bundle plan through this adapter. The review shows it with the other batch
  warnings, and the completion summary shows **Couldn't read: N** on its own
  line, apart from Skipped. The text is localized from the count alone, never
  from the entry, whose text could echo the file. A problem noted on an entry
  that was still read (an unknown level reference) is not counted. Nothing new
  is read from or written to a file.
- **A dance's tempo (core archive v9, #2969).** A dance with a tempo carries
  it as `tempo`, written only when set; an archive holding one is stamped v9
  (`archiveSchemaVersionDanceTempo`), so a build that knows only v8 warns that
  the file is from a newer version, and reads it without the tempo. An
  archive without one keeps the version it had. A dance's stated beats per
  bar (#2970) joined v9 while it was unreleased: `beatsPerBar`, written only
  when set and stamped v9 (`archiveSchemaVersionDanceBeatsPerBar`) the same
  way.
- **An English formation's fields (core archive v10, ADR-009).** A dance whose
  formation states more than its shape does carries `fields` inside
  `formation`; an archive holding one is stamped v10
  (`archiveSchemaVersionEcdFormationFields`), so 1.0.0 warns that the file is
  from a newer version, and reads the dance with its shape alone. An archive
  without one keeps the version it had.
- Deleted tags (schema v7). Tags are soft-deleted and their `dance_tags` rows are
  kept, so restoring a tag brings its dances back; a dance's `tagIds` never lists a
  tombstoned tag. A **backup-mode** archive therefore carries a `deletedTags` array,
  one entry per tombstoned tag: the tag (`id`, `name`, `color`), its `deletedAt`, and
  `danceIds`, the dances (including tombstoned dances) whose retained join names it.
  Share mode never writes it. The array is separate from `tags` on purpose: a pre-v7
  reader ignores an unknown key and restores only live tags, whereas a marker inside
  `tags` would be ignored and the deleted tag would come back live. The archive is
  stamped v7 only when a tombstoned tag exists. On restore a tombstone is written
  and stamped like any other deletion, then its joins are re-attached to dances that
  exist; a tag the destination already holds **live** (by id or name) is never
  tombstoned by a backup, and its retained joins are not applied. Tombstoned
  choreographers, sources and custom-field definitions are not carried: they are
  referentially guarded, so no retained join can name one.
- Your own figures (#1023, plan C12). A **share-mode** archive carries a
  `userFigures` array: each of the sender's own new figures its dances use,
  attached, as `id`, `name`, `definition`, `description`, `keywords`, `payload`
  and `createdAt`. A figure's notes are left out. Backup mode never writes it;
  a backup carries the whole glossary in its own section. The reader
  (`decodeArchiveUserFigures`) keeps an entry only when:
  - a dance in the archive uses it, attached, so a use's own reference bounds
    its id;
  - its id is non-empty and in the glossary's normalised form;
  - its name, definition, description and keywords fit the glossary's own
    bounds, once scrubbed as every imported string is;
  - its payload fits the glossary's size and depth bounds and decodes as a
    figure's definition;
  - its `createdAt` is a parseable timestamp;
  - and it is the first entry for its id.

  Anything else, and anything past 500 entries, is left out with a warning,
  never an error, because the dances that use a figure still read, each as
  the line it carries.

  - **Receiving them** (maintainer decision 3). Once a shared file's dances
    are committed, and while Custom Figures is shown, the review offers its
    figures (`ImportUserFiguresScreen`), sorted by `planUserFigureImport`
    against this device's glossary: **add** (no entry has the id),
    **same** (a figure of the user's with the id and the same name,
    definition, description, keywords and payload), **differs** (the same id,
    other content: keep mine, the default, or take theirs, which keeps the
    user's notes and creation time), or **copy** (the id is held by another
    kind, or by a deleted figure, which an import never revives: added under a
    new id, and `DanceRepository.remapUserFigureUses` points the dances the
    import wrote at it). Nothing is offered when every figure is **same**. A
    figure whose name is taken is added and flagged *Rename needed*, as one
    arriving by sync is. A figure the glossary refuses (its budget, its
    bounds), or whose write fails, is counted and reported, never thrown, so
    what was written always reaches the Undo. The import's Undo takes back
    what was added, erasing it (`UserGlossaryRepository.delete(permanent:)`,
    so no tombstone makes a later import of the same file offer it as a
    copy, and sync has nothing to publish), and restores what was replaced,
    after its own undo restores the dances.
  - **Stamped v8 when written** (`archiveSchemaVersionUserFigures`, #1885):
    a share archive carrying the array is stamped at least v8, so a build that
    predates the array warns that the file is from a newer version instead of
    dropping the definitions without a word. A backup never writes the array
    and is never stamped on its account. Builds 0.8.0 to 0.10.0 read the array
    but know only v7, so they show the same warning for such a file although
    they lose nothing of it.
    It was written unversioned from #1804, by the maintainer's decision, until
    that gate was met: every build through 0.7.0 refuses a shared archive
    newer than it knows when it is opened from the share sheet or "Open with"
    (its Import screen still reads one, with a warning), so a stamp would have
    kept such a bundle out of those builds there. #1804 stopped that intake
    refusing a newer archive, and every release from 0.8.0 carries that, so
    the stamp waited for 0.7.0's end of life (2026-11-30) and is for releases
    cut after it. It joined archive v8 while v8 was unreleased.
- Received programs (audit F6, maintainer decision 2026-10-28). A program in a
  shared file is imported the way `Program.duplicate` copies one:
  `buildArchivePrograms` sets it to Draft and clears every slot's
  `performedAt` and the program's `eventDate`, so the sender's calling
  history never becomes the receiver's. Its `(json, externalId)` provenance
  records where it came from but is not a dedupe key:
  `CompendiumArchiveImporter.commit` always inserts, so re-receiving an
  updated program adds a new one beside the caller's copy rather than
  overwriting their date, marks and edits. Only a program id repeated within
  one file collapses onto the program that commit inserted.
- Difficulty levels in a shared file (#3231). The receiver's own definition
  always wins (maintainer decision, 2026-12-23): `CompendiumArchiveImporter`
  matches each level by id, then by label (ignoring case and Unicode form), and
  uses the match as it is, so an import never changes the label or position of a
  level the receiver has. A deleted match is restored under the receiver's own
  label and position. The id comes first because it is a level's identity
  (ADR-005), so a stock level the sender renamed lands on the receiver's stock
  level. Rejected: asking in the review, which needs new UI for a rare case. A
  level with no match is added after the receiver's levels, not at the sender's
  position (implementer's call: ADR-005 gives an outside label no trustworthy
  place on the receiver's scale). If the receiver has a level at the highest
  position an integer holds, the new one ties with it. When two levels of the
  file have one label and the receiver has neither's id nor that label, the
  second uses the one added for the first. Only the levels of dances the commit
  writes are considered: like the tags, fields and sources, one that only a
  skipped, re-imported or failed row carries is neither added nor restored, nor
  is one that a later row linked to the same dance replaces. Undo removes the
  levels it added and deletes again those it restored, unless a surviving dance
  uses one; a level restored and then deleted again carries a new deletion time,
  as in the `.USR` importer.
- Fields a share file leaves out are not brought in either (#3231, maintainer
  decision, 2026-12-23). A file from an older build, or one edited by hand, can
  still carry them. `buildArchivePrograms` drops a program's pay, currency and
  Perform dialect; `_venueWithId` drops a venue's seven address fields, after
  the venue has been matched on them; and `GenericJsonAdapter.parse` drops a
  dance's rating, which covers a file opened as dances alone too. So **Same
  dance — replace** keeps the receiver's own rating. A venue contact person the
  file carries is kept (the same decision): the sender ticked it. Rejected:
  keeping the rating, and dropping or asking about the contacts. The
  published-collection adapter drops a rating as well (implementer's call). The
  codec is not where this happens, since backups use it too. The cost is venue
  matching: an imported venue has no address to match on, so a later file that
  names the same hall under an id no venue here was added for adds a second one,
  as it already did for a file from a current build. Two ids for one hall within
  a file still become one venue, unless the receiver has since renamed or moved
  theirs, added a street or state the file's entry for it lacks, or deleted it
  and the file lists the other id first. A second id for a hall the sender has
  moved, under the same name, still joins the venue added for the old place
  unless that one's stored street, city or state differs. The guard,
  `share_import_ingress_test.dart`, takes its columns from the privacy registry.
- Receive key. A received dance is stored under `(json, externalId)`, where the
  external id is the dance's **upstream** provenance namespaced by its source —
  `contradb:457` — because upstream sources hand out overlapping small integer
  ids and the bare id made ContraDB #457 and The Caller's Box #457 one key
  (inside one bundle, the original-id correlation then pointed a program slot at
  the wrong dance). An upstream that is itself `json` is already a receive key
  and passes through unchanged, so a re-shared dance still matches the copy
  received directly; a dance with no upstream id is keyed on its archive id.
  Dances received before the namespace existed hold the bare id, so exact
  dedupe also tries that legacy key (`RawRecord.priorExternalIds`) and a
  re-received bundle still resolves as a re-import rather than a duplicate
  (`GenericJsonAdapter.externalIdFor` / `legacyExternalIdFor`). That legacy key
  is not unique once namespaced: a bundle can contain a *different* dance from
  each of two upstream sources that both used the same bare id, and each would
  independently resolve the alias to the one existing dance. `ImportPipeline.plan`
  therefore collects every record's legacy-alias claim across the whole batch
  before assigning any verdict, and only honors the fallback when exactly one
  current key claims it — a claim two distinct current keys share is dropped,
  and those records fall through to fuzzy matching instead of both reimporting
  the same dance.

### Signed published collections (#862)

Signed published collections are a separate trust boundary from generic JSON
sharing. The app fetches a static manifest and detached signature from the
pinned HTTPS origin, verifies the signature over the exact manifest bytes
before parsing, then streams each immutable archive to its signed byte count
and verifies its SHA-256 digest before decoding.

The manifest is app-owned and vendors must not silently expand its semantics.
Unknown metadata is tolerated, but unsupported schema majors, schema minors
newer than the app supports, unmet minimum-reader versions, and
unsupported required capabilities are refused. A capability that affects
membership, decoding, rights, provenance, or validation must be declared as a
reader requirement; an older client must not silently ignore it.

Version 1 is a dance collection boundary: dances and referenced choreographers
are accepted, while published-source records, source citations, programs,
venues, custom-field content, and unknown top-level entities are rejected
before planning. Published-source citation import is intentionally deferred
until the importer can namespace source identities and transactionally undo
source rows with their dances. Archive-embedded provenance is rejected. The
importer stamps every dance with `ProvenanceSource.publishedCollection`,
external id `<collection-id>/<dance-id>`, the manifest version, and the
manifest's permission and licence declaration. Collection-level consent is
required before commit, including when every dance is new; only potential
duplicate rows need individual decisions.

The catalog may list several versions of one collection id, but the app offers
only the newest by SemVer precedence (`latestPublishedCollectionEntries`), so a
re-import can never roll corrected figures back to an older release. The
import itself is also refused when its version is lower than the highest
version already imported for that id (`isOlderThanImportedPublishedVersion`):
the catalog disables the button, and the review screen declines to plan a
catalog or seed import that fails the same check. An equal version is a plain
re-import. Catalog text that is displayed and persisted into provenance
(`title`, `license`, `permission.grantor/holder/basis/license/fields`) is
stripped with `sanitizeImportedText(allowLineBreaks: false)` at parse time,
as on every other import path; a value that is empty after stripping is
refused. The catalog is expected to list only current versions as a matter of
repository hygiene; the client enforces latest-only regardless. Latest-only
is by version alone, not by capability support: if the newest version needs a
capability this build lacks, it is shown disabled as unsupported and no older
version is offered in its place. This is a deliberate choice (the alternative,
falling back to the newest supported version, would quietly hand a user on an
older app a superseded release); updating the app is the fix. The guard
covers the catalog and standalone-seed routes only: an archive pasted or opened
through the generic import sources carries no collection version and is not
checked. A publisher who withdraws a bad newest version must republish a higher
version number, since users who imported it cannot move back to an older one.

### 5. A list of titles (#823)

The only source whose input is **pasted text** rather than a file or a URL, and
the only one that does not plan through a `SourceAdapter`. A pasted blob of
titles is resolved by `resolveTitleList` (`app/lib/src/data/title_list_import.dart`),
which reuses the program importer's first two stages and skips its third:

| stage | reuse |
|---|---|
| `parsePlaintextProgram(...)` — local title match | verbatim |
| online title lookup | via the shared `lookupUniqueExactTitle` |
| `buildProgramSlots(...)` | **skipped** — the only program-coupled stage |

#### It plans; it does not commit

This is the load-bearing difference from the program path, and the reason
`resolveUnmatchedOnline` is **not** reused wholesale. That function commits as it
goes (`resolveConfidentOnlineDanceId` calls `OnlineSearchService.import` /
`ImportPipeline.commit`), which is correct for a program line — no user is
present to adjudicate it. Each of those commits is recorded in a
`ProgramImportRollback` (`app/lib/src/data/program_import_rollback.dart`), so
the program's Undo, or backing out before the program exists, reverts them
with `ImportPipeline.undo`. A Collection import *does* have a user present, so
every resolved title becomes an `ImportRecordPlan` handed to `ImportReviewScreen`
and written only on confirmation, where `_defaultChoice` already maps an
`ambiguous` verdict to skip. Routing through the review is therefore what keeps
#685's silent-duplicate risk out of this path rather than widening it.

What the two paths share is exactly one non-committing step,
`lookupUniqueExactTitle` (`app/lib/src/data/online_title_lookup.dart`): search a
title, return the unique exact-title hit or a typed reason there isn't one.
"Exact" compares `titleMatchKey`s (case, whitespace and quote/dash style
folded) because the sources disagree on `'` versus `’` (see
`docs/research/contradb.md` and `docs/research/callersbox.md`); it does not
drop punctuation or articles the way dedupe's `normalizeTitle` does.
Collapsing more than that into the shared function would drag an unattended
import into a flow that has a user watching; collapsing less would leave the two
paths as parallel implementations of the same search rule.

`OnlineSearchService.loadPreview` takes an optional `DedupeIndex` so the batch
plans against one snapshot. Without it each title rebuilds the index — two full
collection loads apiece — and this is the same one-index-per-batch discipline
`ImportPipeline.plan` already applies to every multi-record source.

#### Every pasted title is accounted for

The review lists all four groups, because "six imported" alone cannot tell a
caller which of the other six she already owned and which the app could not find,
and those need different follow-up:

- **to import** — an ordinary review row with its dedupe verdict and actions;
- **ambiguous online match** — multiple exact matches grouped under the pasted
  title in the shared review screen; each candidate shows its author,
  formation, and provenance, defaults to **Skip**, and at most one candidate
  may be committed;
- **already in your collection** — named with the matched dance's
  choreographer(s), since the local match is by title alone and two dances can
  share a title;
- **not found** — carrying *which* way it missed (`noResults`, `noExactMatch`,
  `fetchError`, `connectionFailed`, `lineTooLong`). Multiple exact matches are no longer classified
  as not found when at least one candidate preview succeeds.

A paste with nothing importable deliberately does **not** fall through to the
generic "no dances found" message: that answer is worth showing on its own.

#### Bounding untrusted input

The paste is untrusted text that turns into network requests, so
`preflightTitleList` — pure, synchronous, and enforced by the resolver rather
than only by the widget — applies: `kMaxTitleListChars` (65,536 UTF-16 code
units, not bytes) on the raw text;
`kMaxTitleListTitles` (100) **distinct** titles, refused before any request and
never silently truncated; `kMaxTitleLength` (200) per line, over which a line is
reported rather than searched; blank-line drop; and `titleMatchKey`
de-duplication (case and quote/dash style ignored) (first occurrence wins — unlike `parsePlaintextProgram`, which
must keep repeats because a program may legitimately call a dance twice).

An accepted paste issues requests serially with progress and a cancel. A unique
title costs one search plus one preview; an ambiguous title costs one search plus
at most `kMaxAmbiguousCandidatesPerLine` (6) previews, so the worst-case bound
is `kMaxTitleListTitles × (1 + kMaxAmbiguousCandidatesPerLine)` requests.
Candidates beyond the six-item per-title cap are not fetched. A per-title
`on Exception` boundary means one unreachable dance becomes one `fetchError` row
rather than an aborted batch — except a *connection-class* failure
(`isConnectionFailure` in `online_title_lookup.dart`: `callersBoxUnreachable`,
`contraDbUnreachable`, `unreachable`, `searchTimeout`, `timeout`, the
source-attributed `callersBoxTimeout`/`contraDbTimeout`, plus the
search-endpoint `callersBoxHttpStatus`/`contraDbHttpStatus`; the per-dance
preview's `httpStatus` is not, since a 404 there is about that dance). The first
such failure stops the batch (IMP-07): the title and every title not yet looked
up become `connectionFailed` rows — the failing title itself was requested; only
the later titles are skipped without a request (an ambiguous title's candidate
previews stop at the first connection failure too) — and
`TitleListResolution.stoppedAfterConnectionFailure` drives one batch-level
banner on the review screen. Titles already in the collection are still listed.
No new fetch path is introduced: the existing
`buildCallersBoxSearchUrl` / `buildCallersBoxJsonUrl` host allowlist (#621, #766)
still governs what is reachable.

### 6. A spreadsheet (CSV) (#2329)

The caller's own spreadsheet, saved as CSV: one dance per row, read through a
column mapping the caller chooses in a **map columns** step between choosing
the file and the plan (`CsvMappingStep`, `app/lib/src/screens/import_csv_mapping.dart`,
written to be reused by the plain-text import, #2330).

| piece | where |
|---|---|
| RFC 4180 reader, beside the export's writer | `packages/compendium_core/lib/src/csv/csv_reader.dart` |
| adapter (`SourceAdapter`) | `packages/compendium_core/lib/src/imports/csv_adapter.dart` |
| commit: tags and new custom fields, then the pipeline | `packages/compendium_core/lib/src/imports/csv_import.dart` (`CsvImporter`) |
| header pre-mapping and value vocabulary | `app/lib/src/data/csv_import_mapping.dart` |

#### The mapping travels in `ImportRequest.options`

The confirmed `CsvImportMapping` (separator, header row, one `CsvColumnMapping`
per column, the caller's custom fields, and a `CsvValueVocabulary`) rides on
`ImportRequest.options[CsvAdapter.mappingOption]`, so the adapter stays
transport-agnostic and is unit-tested without the app. The vocabulary carries
the app's labels for forms, formations, progressions, statuses and yes/no in the
UI language and in English; core knows only the enum names. A header names a
target when it matches the export's own column heading (#2332) or the editor's
label in either language, a phrase label (`A1`), or a custom field's label.
A built-in name takes the column before a custom field's label does. Every
column the dances export writes is read back: composed, interpreters,
interpreted, mixed level, rating and Barnes reference have targets of their own
(added with the maintainer's approval, pre-release audit E1-04), as does the
tempo (`CsvColumnTarget.tempo`, #2969: a whole number from 30 to 300, digits
only, on an English row; a value that is not, or a tempo on a row of another
form, is kept in the calling notes under its column's name, as any value
that does not fit is), and the stated beats per bar
(`CsvColumnTarget.beatsPerBar`, #2970: a whole number from 1 to 12, digits
only, on an English row, kept in the notes otherwise in the same way; it also
counts the row's bars ahead of its meter, as the export counted them, and sets
the row's phrase structure as an import does for a stated meter,
`ecdPhraseStructureFor`: `4*8*3`, or the standard structure at 2; a row that
states only a meter keeps the standard structure, an older mismatch left as
it is), and the
columns with no field to go back into (a square's kind, repeat order, new
partner and singing call, and the published sources; `csvNotesOnlyHeaders`)
start on `CsvColumnMapping.labelledNotes`, kept in the calling notes as
`Column: value`. There is no target for an author's email or location
(third-party, `deviceLocal`).

A row's form is its Type cell, read by `csvFormOf` (the vocabulary's labels,
the enum name, or `English`). With no form there, it is English when the row's
formation shape is one only English dances are offered (`dupleMinor`,
`twoCoupleSet`, the three- to six-couple longways sets), since no contra or
square is danced in one, or is stated improper, since only English records
that apart from the shape (`formHasImproperFlag`); then
`CsvImportMapping.defaultForm` where that form can hold the shape (English
holds any, below; a square no Becket or improper); then contra. A row taken as
English without a Type reads its contra shape by `ecdFormationFromContra`, as
the other importers read it, so a sheet the caller calls English keeps its
`Improper` and `Becket (CW)` rows English. A row whose Type states English
keeps its shape as written (the maintainer, 2 December 2026), so the app's
own export of an English dance not yet migrated from a contra shape (ADR-006
§12, F5) reads back unchanged rather than migrating its formation without its
figures. The mapping step asks for
`defaultForm` whenever some data row has no Type cell `csvFormOf` reads (no
column mapped to Type, or a cell that is empty or reads as no form) and holds
**Continue** until one is chosen (#2602). In the app the contra fallback is
then reached only where the caller chose Square and the row's shape is one no
square is offered (`becketCw`, `dupleImproper`, `tripleMinor`, `longways`,
`sicilianCircle`). The prompt was the maintainer's call. The order is the
implementer's, and the maintainer approved it for the cases put to them on
2 December 2026: a duple minor row, or one stated improper (`Triple minor,
improper`), is English even when the caller answered Contra; a `Becket (CW)`
or `Improper` (contra's duple improper) row follows an English answer; and a
Square answer gives way to contra for a `Becket (CW)`, `Improper` or triple
minor row. The rule as written: an English-only shape or a stated improper
outranks the caller's choice because no other form can hold it; a contra-only shape does
not outrank an English choice, because English sheets write `Improper` and
`Becket` too (an English Becket is a longways set with "Becket" as its
detail, the maintainer, 27 November 2026); and a Square choice gives way to
contra where a square can't hold the shape, rather than make a square in a
contra formation. A row with no Type whose shape contra doesn't offer
(`square`, `circle`) still falls back to contra when the caller chose none or
Contra, as before #2602; the implementer left it, as the caller's Contra
answer is the type the caller gave.

The text card's half of the round trip: `danceToPlainText` writes a `Type:`
line, in the UI language, above the formation, so the notes import above reads
the type back. A set list shared with figures writes it on each dance card.
The maintainer approved (2 December 2026) that it rides on the Formation share
field rather than a share field of its own, which would be a new persisted
settings key needing a privacy classification, and that it is on shared or
copied text only, not on a PDF or calling card.

#### Nothing is written before commit

The plan carries placeholder ids: `csv-tag:<name>` for tags and
`csv-field:<column>` for a new custom field. `CsvImporter.commit` resolves tags
by name (creating the missing ones), creates each new field once under a key
derived from its label (a choice field takes its choices from the committed
values, one option for values that differ only by `csvFold` over
`normalizeShareableText`, spelled as first met, and an existing field of that
name gains only the options it lacks by that comparison), rewrites the
placeholders, and only then calls `ImportPipeline.commit`. The first commit that
creates a field shows the custom fields screen's one-time notice that custom
fields travel with the collection (`showCustomFieldSharingNoticeOnce`,
pre-release audit PRIV-04).
A failed commit removes what it created; Undo reverts the dances and removes the
created tags and fields nothing else uses. As with `.USR` user fields, a
placeholder that reaches a repository is refused, so a path that skips the
importer fails closed.

#### No provenance

A dance from the caller's own file records no provenance, as for a hand-typed
dance (maintainer decision on #2329). `RawRecord.recordsProvenance` is `false`
on every row, and the pipeline then writes no provenance row; a link or
re-import onto an existing dance keeps that dance's own. No `ProvenanceSource`
value is added (it would travel in sync and archives). The adapter's `source` is
an in-memory label only, and the review row names the spreadsheet rather than
it. With no external id, dedupe uses the fuzzy title-and-author tier, so a
re-imported file's dances surface as possible matches defaulting to **Skip**.

#### Reading values

Figures go through `parseFigureLinesFanOut`, one line at a time: a cell's lines,
or its `;`-parts outside brackets (`splitTopLevel`) when it has no line break,
so a hey's `(PR;WL;NR;ML)` stays whole, or each phrase column in phrase
order; two columns for one phrase are read one after the other. A line indented
further than the figure line above it is that figure's note, as the export
writes one, when the figure line ends with the export's count (`(16 beats)`) and
the indented line has none; any other indented line is a figure, so a card that
indents a phrase's next figure under its first keeps both. A line longer than
`maxFreeTextEntryLength` is kept as an unrecognized figure without being parsed
(pre-release audit SEC-04: the parser's cost grows faster than the line, and the
cap bounds every line at once; the Caller's Box dialect's `(…)` and `[…]` strip
is also linear, `bracket_blank.dart`). A formation cell is a shape, or an
English shape marked improper, optionally followed by ` — ` and a detail, as
`commonFormationWithDetail` writes one in every language; a row with no
readable formation gets `offeredFormationShapes(form).first`. A leading
phrase label (a numbered dancer, `N2 swing`, is not one unless written with a
`:`, a `.` or the export's two spaces; what an English dance does with it is
[below](#a-sources-phrase-labels-and-repeated-passages)), a leading `(8)` count, and the export's own trailing
`(16 beats) ¶` or `(1½ bars) ¶` are read off first. A trailing bracket is read
off only when its unit is a beat or bar word (`CsvValueVocabulary.beatWords`
and `barWords`, in the export's languages and English), so `(3 places)` stays
in the figure. An English row's count in bars is read in beats by the beats
per bar its Beats per bar cell states (#2970), else by the meter its Meter
cell states (`ecdBeatsPerBar(meter).stated`, one bar length throughout), as
the export counted them. Neither, or a meter that names several, leaves it
unread: the sheet
holds no phrase structure, by which the export counted bars where the dance
states no meter or its phrases differ in meter, so a default would be a guess
(an English dance in `4*8*3` with no meter exports 12 beats as `(4 bars)`); the
dances CSV export writes a mixed-meter dance's counts in beats
(`danceCardFigureLines(mixedMeterInBeats: true)`), so a stated meter is not
misapplied to its other phrases.
So does a form with no bar length (a contra), a half bar that is not a whole
number of beats, or beats outside the range; the line's leading `(N)` count,
or the figure's default, stands. Within a line
of a cell that has line breaks, a `;` line's one count rides on its first
clause and its later clauses store `beats: 0` (`laterClausesShareLineCount`,
#2602), unless its clauses state counts of their own (a later clause that
opens with one, an earlier clause that ends with one, or a line that both opens
and ends with one; a count of 0 says nothing): then each clause's count in
beats is taken off its text, the line is read by the fan-out as usual, and the
count is put back on its clause's figure. Only a count leading the first clause
is the line's, which a later clause with no count shares (stores 0); one ending
the first clause is that clause's own. A clause counted in bars is read in
beats the same way; where it cannot be, it is given no count, its count left in
its text, where the fan-out keeps it as a note. That
needs one figure per clause, no custom, and every count within the beats range;
any other line (a clause kept as a note, a walk-forward fold into one figure, a
`||` line, a count over 64) reads as it did before. The export writes such a
clause on the line of the figure before it (`danceCardFigureLines`), when the
joined line reads back through the fan-out as the same moves, so a stored 0
reads back.
A cell with no line break is split on every top-level `;` first (at every
`;` if a bracket is left open), so each part is its own line, unless it is the
export's own line (a phrase label and two spaces, ending with the export's
count, reading with no custom), which is read whole. A named phrase's label
alone (`A`, `B`, `C`, the names a structure takes) is read off only with the
export's two spaces after it (`B  circle left`), since `A` with one space may
be the article. An English row's lines are read by `parseEcdFigureLine`, with
the row's meter and its formation's ring size (`ecdRingDancers`), as an
English dance reads a typed line: a `;` line is read clause by clause first
(`recognizeEcdLine`, as `parseFreeTextFigureEntry` reads one), unless it has a
bar range, which both keep whole; only when a clause does not read alone is the
line's whole reading taken, one figure: a custom, or a structured figure where
its `;`s join one sequence or, before a `while`/`as` clause (`1s cast down;
while 2s lead up`), a meanwhile. Its count goes on
the first figure; unlike the editor, and as this import reads any counted `;`
line, a later figure with no count stores 0 (a sequence keeps its span). Where
its clauses state their own counts, each clause is read as its own line (as
Caller's Companion reads `(4) X (4) Y`). A one-line cell in the export's form is
read whole once the row's form and dialect are known, or part by part when the
whole reads with a custom (a clause read as a note, `…; face down`, stays
whole). A line that reads
with a custom is read again with `CsvValueVocabulary.dialects`' role words for
the row's form (`canonicalizeText`; the app passes the caller's active
dialects, the ones its export words figures in), taken only when that reads in
full. A contra line that reads as a meanwhile (`A || B`, `A while B`) with an
unread side is read again so too. The second reading is taken when it reads in
full, and otherwise each side it reads is, where the sides it leaves unread
hold the same words in both (the maintainer, 23 December 2026; ADR-010 §9,
"Per-side borrowing in every import"). A titled sequence's last step is not taken
as a side, and a line without a `;` that is one text in that dialect is kept as
one (one with a `;` is one text when neither side reads, as any `||` or `while`
line is: "Only the dance's own form's calls", below).
A side still unread is the lenders' to read, as written and then with those role
words, or stays text in the sheet's own words. The export's
join check (`_readsBackJoined`) reads its joined line as the row's own
grammar reads a line, as written and then with those role words, and asks
no lender: an English dance's with `readEcdLineFigures`, the English reader the
import uses, with the dance's ring size and meter, and any other's with the
fan-out. An English dance stored with a `face` figure that shares the count of
the figure before it still joins: the line now reads back as the one figure
(*End facing*). A free-form dance's lines carry no label, so a joined line that would
be its only line, a one-line cell the import splits at its `;`s, stays one line
a figure; among other lines it joins, which a cell with line breaks reads back.
A cell with one figure line beside headings, comments or diagrams splits it the
same way, unless it ends with a count, as the export writes a free-text figure
with a `;` of its own. A Level cell
resolves through `CsvValueVocabulary.levels`, the caller's configured levels by
their own and localized label, into `difficultyLevelId`. Authors go through
`splitAuthorNames(backslashEscapes: true)`, which skips a `\,` in its comma pass (suffix protection and the word and symbol delimiters are unchanged) and unescapes `\,` and `\\` in each name afterwards; the option is the CSV import's alone, every other importer reads a backslash literally, and a cell with no backslash splits as it did. The escape protects the comma only, so an author named with `and`, `with`, `&`, `/`, `+` or `;` still splits. The interpreters column is read the same way, into `StructuredDraft.interpreterNames`, which the pipeline resolves as it does authors. Composed and interpreted are read by `PartialDate.parse`, mixed level as a yes or no, rating as a whole number 1 to 5; a Barnes reference is kept in the notes when the row's form has none or the dance would cut it short. Suffix protection still applies after an unescaped comma, so separate authors `Doe` and `Sr` export as `Doe, Sr` and read back as one. A field cut at the 500-character cap can end in a lone backslash, kept literally. Tags and tunes split on commas (tunes also on semicolons and line breaks) through `splitNameList` (`csv/csv_name_list.dart`), which reads `\,` as a comma and `\\` as a backslash in a name, as the dances export writes them (`joinNameList`); any other backslash stays literal. A sheet written before the escape reads the same unless a name held a backslash beside a comma or another backslash. Only the comma is escapable, so a tune name with `;` or a line break still splits. A value that does not fit
its field, and a second column for a single-valued field (everything but
figures, authors, interpreters, tags, tunes and notes) once an earlier column's value has
filled it, is appended to the calling notes as
`Column: value` with a `csv_value_kept_in_notes` issue. A number cell goes through
`parseCsvNumber`: in a `;`-separated sheet `,` is the decimal mark and `.` or a
space groups thousands (`1.234,5`, `1.000` is 1000, `1,000` is 1), a value that
is neither that nor a plain number (`1,234.5`) is kept in the notes (a first
group starting with 0 is not a group, so `0.500` is a half); any other
separator reads as `parseFiniteNumber` does, because a value alone cannot say
whether `1.000` is one or a thousand. A cell for an existing choice field matches its
option by `csvFold` over `normalizeShareableText`, so case, edge space, invisible
characters and Unicode form do not matter, and the field's own option is
written. Only a new **choice** field's values are spelled as the repository
stores an option, trimmed again and clamped to the choice length after that
(NFC can lengthen a cell) at commit, and one with nothing visible left is
neither an option nor a value (a column of such cells makes no field), and
such a cell is an empty cell in the adapter too, so it fills nothing and is not
kept in the notes; a new
text field's are stored whole. A new-field column counts as the field commit will give it:
an existing field of the same type and folded label (`CsvImporter` reuses the
first such), else the field every new column of that label and type shares, as
commit creates one and reuses it for the next. Two existing fields stay two
whatever their labels.

#### Bounding untrusted input

The file is untrusted: `decodeCsvBytes` refuses more than `kMaxCsvImportBytes`
(25 MiB, as a shared archive) and anything that is not UTF-8, with a message to
save it as "CSV UTF-8"; `readCsv` caps rows (`kMaxCsvImportRows`, 20,000),
columns (`kMaxCsvImportColumns`, 200) and cell length
(`kMaxCsvImportCellChars`, 65,536), and refuses an unterminated quote. Each
failure is a typed `CsvReadException` with its own localized message. More than
500 rows (the shared-bundle soft cap) is allowed with a warning. The separator
(`,`, `;` or tab) is detected from the header line and can be changed.

Before any of that, the app's reader for a `.csv`, `.txt` or `.md` file
(`readImportCsvTextBytesCapped`, `app/lib/src/data/import_io.dart`) checks
the file's opening bytes for a full backup's envelope
(`startsWithBackupEnvelope`), at any size up to `kMaxBackupFileBytes`
(50 MiB): a backup saved under one of these names throws
`ImportFileIsBackupException` and is sent to Restore rather than read as a
spreadsheet or text document (#2755, #2764).

### 7. A text or Markdown file (#2330)

The caller's own notes as a `.txt` or `.md` file, read into the spreadsheet
import's columns so the #2329 map-columns step, plan, review and commit apply
unchanged (Claude's design call on #2330; the alternative, a separate adapter
with its own field mapping, would have duplicated the value vocabulary, the
custom-field commit and the no-provenance rule).

| piece | where |
|---|---|
| reader: splitting, labels, figure lines; the file as CSV | `packages/compendium_core/lib/src/imports/text_document_adapter.dart` |
| `Label: value` and `by Name` lines, shared with the Caller's Companion text adapter | `packages/compendium_core/lib/src/imports/label_lines.dart` |
| source, picker, map-labels wiring | `app/lib/src/data/import_io.dart`, `app/lib/src/screens/import_review_screen.dart`, `app/lib/src/screens/import_csv_mapping.dart` |
| the text of a photo as such a file: the sheet, and the picture buttons it shares with **Add figures from text** (#2326) | `app/lib/src/widgets/import_photo_text_sheet.dart`, `app/lib/src/widgets/picture_text_buttons.dart` |

**From a photo of text…** (iPhone, iPad, Mac and Windows) has no reader of its
own: the text recognized in a picture, once the caller has corrected it, is held
as the bytes of a chosen file and enters at the map-labels step (Claude's call;
the alternative, opening the dance editor with the figures filled in, would
leave the title and details to be typed again). The review screen keeps the
corrected text until it is cleared or a file is chosen instead, so the sheet
can be reopened after Back, and Back and Close ask before leaving while it
holds any.

`readTextDocument` splits the text into `TextDocumentDance`s at a dance level:
a heading level (1 for `#`) or 0 for titles after blank lines. The caller
can choose it on the map-labels step (**Each dance starts at**, offering the
heading levels the file uses, `textDocumentHeadingLevels`, and blank lines);
the review screen reads the file again on a change and keeps the last good
reading when the new one passes a cap. This choice was added after four
review rounds each found a note layout the guess misread (Claude's call; the
alternative, guessing only, leaves those files split or merged wrongly with
no way to correct them). The guess, `detectTextDocumentDanceLevel`: headings
split the file when it has a `##` heading or more than one `#` heading. `#`
headings are the dances when there are several and they read as dances (a
detail or figure straight under one, unless one `#` holds timed figures under
two `##` headings; no `##` at all; or `##` titles that repeat, as
`## Figures` under each), and so is a single `#` heading with a detail or
figure straight under it whose timed figures (a phrase label or a count,
list marker aside) sit under at most one `##` heading and fewer than two of
whose `##` headings start with a detail (`##` headings that each hold timed
figures, or that each start with `Formation:` or a `by` line, are dances
under a file title, even one with an `Author:` line). `#` headings are the
dances too when the headings of the next level down only name parts of one, in
English (`namesDancePart`: `## Part 1`, `### Second Figure`), beside any that
name the list, a phrase or the notes, since none of those is a dance's title
(the author's call in #3336; the alternative, leaving the guess alone, read a
dance in parts as a dance to a part). With one `#` heading and no `##`, that
isn't so where a title after a blank line starts a dance (`_hasTitledDance`): it
has figures under it or, after the file's first figures, a detail. Nor is it with
one `#` heading and a part's number, or an introduction, that comes twice, as in
a file of two dances that each have a "Part 1". Otherwise `##` headings
are the dances. A heading deeper than the dance level is a section of the
dance: one with figures under it becomes a heading line above the first of them,
under the headings it is part of
([ADR-014](../adr/014-lines-that-are-not-steps.md) §7). One with no figure under
it, or that is over no part of the dance (`_isNoPart`), is left out with its
lines kept (the ADR author's call): it only names the list (`## Figures`), a
phrase, with or without its length (`### A1 (16)`), or the notes (`## Notes`),
in each of the app's languages, or has no word. A list marker makes a line a
figure anywhere, so a bulleted note under `## Notes` comes in as a figure; with
the heading kept, the figures after it would read as part of the notes. A phrase's
name goes above its first step as a line of its own (`_phraseLabelOf`: `A1`,
`B1 & B2`), as a file without headings writes one, for the CSV adapter to read.
For the same reason, a heading that names the list or the notes is kept where it ends a
part whose heading was kept (`## Figures` after `## Introduction`). A phrase's
never is, so in a dance with `### Intro` and then `### A1`, the figures of A1 are
under the heading "Intro" too. A one-dance file whose parts have names of their own (`## Lead couple`), each over
timed figures, reads as a dance to a part until **Each dance starts at** is set
to `#`. A heading shallower than it with no
figure under it is the file's title or a section of the file, and is
dropped, its details (as `Label: value`) and notes carried into the leading
notes of the next dance (the last dance's notes at the end), so nothing
is lost. Headings are scanned by hand (`_parseHeading`): a regular expression
with an optional closing `#` sequence backtracked quadratically, about 70 s
for one line at the cell cap, on the UI thread. At level 0, a dance
starts at the first line, at any heading, and at each line after a blank
line that does not start like a figure (a bare leading number does not, so
`12 Days of Christmas` is a title) and is not a detail of the dance before it
(a label line counts as a detail only before that dance's figures) and that
does not go on with a text of an export
([below](#a-dances-text-export-read-back)); a lone
`#` block with no figure and no detail is dropped the same way, and in a file
with one `#` block that has a detail or figure, a following non-heading
block with neither whose text is prose (it has notes, or its one line ends
like a sentence) is folded into that dance's notes (a one-dance file headed
`#`; a list of titles still reads as dances). A Markdown thematic break (`---`, `***`, `___`) reads as a
blank line, and ends such a text. Text before the first
dance becomes its own dance when the lines after its first hold a label or a
figure, else it goes into the first dance's notes. A label line is
`splitLabelLine` with up to `kMaxTextDocumentLabelWords` (3) words and 30
characters (a sentence in a language without spaces is not a label), at least
one letter (`10:30` is not a label), a value not starting `//`, Markdown
emphasis around the label removed and a full-width `：` read as `:`. A
`by Name` line counts only before the dance's figures and notes. `by Name` and
`Author:` are folded under `Authors`, the English name of the authors column, so the
header pre-mapping picks it. A figure line has a list marker, a phrase label or
a leading count, or follows a figure line directly (a wrapped line, read as a
figure of its own even with a colon); list markers are removed and the rest is left for
the CSV adapter's figure reading. Everything else is a note, as
written: Markdown is not otherwise interpreted.

`textDocumentToCsv` writes one row per dance: title, one column per label
(merged case-insensitively, first spelling kept), notes, figures, with the
headers in the UI language. `textDocumentDefaultColumns` starts the mapping:
title, notes and figures are fixed by position, and a label column takes its
header pre-mapping unless that is ignore, title or figures, in which case it
gets `CsvColumnMapping.labelledNotes`. That mapping is calling notes with
`labelled: true`, so `csvRowToDraft` writes `Label: value` rather than the bare
value; an unmapped detail is kept with its label rather than ignored
(Claude's call, so nothing is lost by default). In the step the separator and
header-row controls are hidden for this source.

Caps reuse the spreadsheet's: bytes (`kMaxCsvImportBytes`), dances
(`kMaxCsvImportRows` less the header row, counted after dropped title blocks
and with a dance before the first heading), a line and one dance's cell
(`kMaxCsvImportCellChars`, measured with the formula guard's apostrophe),
and labels (`kMaxCsvImportColumns` less the three fixed columns). A file that is
not UTF-8 is refused (`decodeTextDocumentBytes`). Each refusal is a
`TextDocumentReadException` the review screen shows by reason. As with a
spreadsheet, the dances record no provenance.

### 8. A Dance Organiser database (#2806)

Colin Hume's **Dance Organiser** keeps its data in one Microsoft Access
database, `DanceOrg.mdb`, and has no general export, so the import reads the
database itself (maintainer, 2026-11-26). The `Dances` and `Events` tables are
read (events from #2807, below); `OldDances` (undocumented, and as large
again) is ruled out.

| piece | where |
|---|---|
| reading the Access file (`mdb_reader`), on a background isolate | `app/lib/src/data/dance_organiser_mdb_reader.dart` |
| adapter (`SourceAdapter`), row mapping, review filters | `packages/compendium_core/lib/src/imports/dance_organiser_adapter.dart` |
| RTF to plain text | `packages/compendium_core/lib/src/imports/rtf_text.dart` |
| commit: level field and published sources, then the pipeline | `packages/compendium_core/lib/src/imports/dance_organiser_import.dart` (`DanceOrganiserImporter`) |
| building the events off the UI isolate (#2807) | `app/lib/src/data/import_work_runner.dart`, `app/lib/src/data/dance_organiser_events_worker.dart` |
| source, picker, cap | `app/lib/src/data/import_io.dart` (`ImportSourceKind.danceOrganiser`) |
| synthetic fixtures and their generator (Jackcess, run by hand) | `app/test/fixtures/dance_organiser/`, `tools/dance_organiser_fixture/` |

#### The core reads rows, not files

`compendium_core` has no Access reader. The app reads the file with the
maintainer's [`mdb_reader`](https://pub.dev/packages/mdb_reader) package
(maintainer decisions of 2026-11-26) and hands the core a
`DanceOrganiserDatabase`, the `Dances` rows as column maps, through the
`DanceOrganiserDatabaseReader` seam on the adapter. The read runs on a
short-lived isolate (`runOnIsolateWithBytes`, shared with the `.USR` reader).
`mdb_reader`'s typed exceptions become a `DanceOrganiserReadException`, which
the adapter turns into a typed `ImportError`: `MdbEncryptedException` is
`encryptedDatabase`; any other `MdbException` is `notAccessDatabase`; a file
with no `Dances` table (matched ignoring case, as Access names are) is
`notDanceOrganiserDatabase`. Anything else `mdb_reader` throws is not one of
its documented exceptions and is left to fail the plan loudly. The mapping,
`mapDanceOrganiserDance`, is a pure function over one row's column map, so it
is tested without a database.

#### The mapping

The column meanings were checked against Dance Organiser's help file
(`DanceOrg.chm`, 6.103), read for this work; only what it confirms is mapped.

| column | goes to |
|---|---|
| `Title` | title, a trailing article fronted (`frontTrailingArticle`; the help file says titles are filed "Phoenix, The") |
| `Author` | `authorNames`, through the author seam (above) |
| `Style`, `Format` | the form, by `danceOrganiserFormOf`: "American" is contra, or square when the format is a square; "Playford" is English. Every other style leaves the form undecided (below) |
| `Format` | the formation, by `danceOrganiserFormationOf`: the shapes Dance Organiser names (duple, triple, Becket, Sicilian circle, circle and scatter mixers, 3 facing 3, 4 facing 4, a square, a square dance's circle, "N couples", longways); an English dance's through `ecdFormationFromContra`, except that an English "Longways duple" is a duple minor not marked improper, since the format does not say; anything else, or a shape the form does not offer, an `other` formation with the format as its detail |
| `Rhythm` | meter, as written |
| `KeySig` | key |
| `Music` | tunes, one per line |
| `Lvl` | the level custom field (below) |
| `Collection` | a cited published source (below) |
| `Notes` | calling notes; each http(s) address in it, bare or in Dance Organiser's `Link="…"` form, is a source link instead (a bare address ends before a sentence's closing punctuation, which stays in the note; `ccLinkUrl` decides what is a safe URL; a local file link stays in the note) |
| `Instructions` | figures (below) |
| `Footer` | calling notes |
| `Barnes` | an English dance's `barnesReference`; another form's goes to the calling notes |
| `Tempo` (a metronome marking) | an English dance's `tempo` when it is a whole number from 30 to 300 (an integer cell, or text of digits only after trimming; `danceTempoFromImport`, #2969). Otherwise, or for another form, a whole number above 0 goes to the calling notes as `Tempo: N`, as every tempo did before; anything else is not imported, as before |
| `Timing` (minutes the dance takes) | calling notes |

Not imported: `Called` (a bare count, and Hume's own in a fresh install), and
the columns the help file leaves to the user (`Popular`, `Energy`, the swing
counts) or that describe Dance Organiser's own workflow (`Callit`, `Printed`,
`OwnTune`, `CD`); `DFilter` is undocumented. `Called` is read for the review's
filter only.

**An undecided form is not guessed** (the mapping table approved on #2806).
The draft is a contra, the row's Style and Format are kept in its calling
notes, and a `dance_organiser_form_undecided` warning shows on the review row,
so the caller decides: by **Import and edit**, or by editing the dance later.
"American" with a square format being a square is the implementer's reading
of the approved table, which names "American" + "Longways duple" only; the
alternative, a contra in an `other` formation, would store a square dance as
a contra.

#### Instructions: RTF, then the free-text parser

`Instructions` is RTF. `rtfToPlainText` is a small reader written for it
rather than a new dependency (approved on #2806): groups and control words;
the `\fonttbl`, `\colortbl`, `\*` and other non-text destinations skipped;
`\par`, `\line` as line breaks and `\tab` as a tab; `\'hh` in code page 1252 (exactly two hex digits; anything else is not an escape);
`\uN` with its `\ucN` fallback; `\~` as a non-breaking space; `\binN` skipped.
It is bounded like every reader of untrusted input: `RtfTextLimits.maxDepth`
(100) groups deep and `maxOutputLength` (100,000) characters out, a negative
or overlong `\binN` stops the read, and a parameter is read from at most ten
digits. It never throws: a read that stopped early is `complete: false`, and
the dance carries a `dance_organiser_instructions_incomplete` warning with
what was read.

The text's lines before the first phrase label (Dance Organiser's heading of
format and tunes, a set-up line) go to the calling notes. From the first label
on, each line's label (`A1:`, or Dance Organiser's `A1/2:` for two phrases) is
dropped and the rest is split at its sentences, since Dance Organiser ends
each phrase with a full stop; each sentence goes to `parseFreeTextFigureEntry`
with the dance's form, formation and (an English dance's `3/4`-style) meter.
A sentence it cannot read is a custom figure (`CustomOrigin.importGap`). In a
contra dance, one that only says which way the dancers face joins the figure
before it, as in the other imports ("Caller's Box facing and shape lines").

#### The review opens with nothing selected

Every user's file starts with Hume's shipped repertoire of about 3,000
dances, mixed with the caller's own and unmarked, so importing everything by
default would flood a collection (maintainer decision 1 on #2806). A Dance
Organiser row whose verdict is new starts at **Skip** (`_defaultChoice`,
recognising the row by `danceOrganiserFactsOf`). Each fetched record carries
its `DanceOrganiserRowFacts` (has instructions, `Called`, Format, Style) in its
payload; the review's filter card builds a `DanceOrganiserFilter` from them,
and `danceOrganiserRowsMatching` returns the rows it matches. **Select
matching dances** sets exactly those new rows to **New dance** and the other
new rows to **Skip**; rows matched to a dance already in the collection keep
their own choice. An empty filter matches nothing.

#### The level field, and collections

Nothing is written before commit. The plan carries placeholders:
`kDanceOrganiserLevelPlaceholder` for the level and
`dance-organiser-source:<title>` for a collection. `DanceOrganiserImporter`
resolves them before `ImportPipeline.commit`:

- **Level** (maintainer decision 2 on #2806): a number field keyed
  `dance_organiser_level`, labelled "Dance Organiser level", never mapped onto
  the caller's difficulty levels. A number field with that key is reused
  (restored from Recently deleted if it is there), so a re-import fills the
  same field; a key held by a field of another type moves the field to
  `dance_organiser_level_2` (or the next free suffix), where the same rule
  finds it next time. A commit that creates it shows the one-time notice that
  custom fields travel with the collection (pre-release audit PRIV-04), as a
  spreadsheet's new field does.
- **Collection**: a published source matched by `naturalKeyMatchKey` on its
  title, live before tombstoned, as a `.USR` reference is; otherwise created.

A failed commit removes what it created and re-tombstones what it restored;
Undo reverts the dances, then does the same for anything no surviving dance
uses. No new persisted field is introduced: the level field is an ordinary
custom field, classified as custom fields already are.

#### No provenance

The dances record no provenance, following the spreadsheet import's precedent
(#2329, above): `RawRecord.recordsProvenance` is `false` and no
`ProvenanceSource` value is added (proposed on #2806 and approved with it).
The reasons are the spreadsheet's and two of Dance Organiser's own: the file
is the caller's own data, not a published source to cite; a dance has no id
beyond its Format, Style and Title, which the caller edits freely, so an
external id would not identify it across exports; and a provenance row would
mark Hume's shipped dances and the caller's alike as "from Dance Organiser",
which says nothing true about either. Dedupe is therefore the fuzzy
title-and-author tier, and a re-imported file's dances surface as possible
matches at **Skip**. The review row names the source it was chosen under
(`importSourceLabel`), as a spreadsheet's does.

#### Events become programs and venues (#2807)

The `Events` table, when the file has one, is read with the dances
(`DanceOrganiserDatabase.events`) and built into programs at commit by
`buildDanceOrganiserPrograms` in
`packages/compendium_core/lib/src/imports/dance_organiser_programs.dart`;
`DanceOrganiserImporter` writes them after the dances and reverts them with
them. The mapping table Claude proposed on #2807, which the maintainer approved
with the rest of the issue (recorded on #2807 on 2026-12-10), as built:

| column | goes to |
|---|---|
| `Org`, `Event` | the title, `Org: Event` (the implementer's format) |
| `EDate` | `eventDate`, its calendar date at UTC midnight (the stored wall-clock date; no time zone) |
| `Venue`, `Town`, `Postcode`, `WebSite`, `Contact`, `Phone`, `Email`, and `Org` as `sponsor` | a venue (below); the program's `venue` text is `Venue` alone, since `programs.venue` is shareable and the town is device-local on a venue (`venues.city`) |
| `ETime` | `startMinute`/`endMinute` when `parseDanceOrganiserTime` reads it; otherwise `Time: …` in the notes, always (a venue may be text only, matched and not written to, or shared by events), and the new venue's `time` too |
| `Fee` | `payMinorUnits`/`payCurrency` when `parseDanceOrganiserFee` reads it; otherwise `Fee: …` in the notes |
| `Band` | `band` |
| `Programme` | slots and notes (below) |
| `Prv`, `Acknowledged`, `Updated` | not read: the help file confirms them as a private-event flag, the band's acknowledgement and the called counts' update, none of which a program holds |

**`Programme`.** `parseDanceOrganiserProgramme` splits the value at the
separator it starts with: the middle dot, or the euro sign and the corrupted
pair the help file names (so a note holding a euro sign is not split when
the dot separates). Each item is a code letter and `|`-separated fields:

- `D|Title|Format|Style` is a slot linked to the dance this commit wrote with
  that Dance Organiser identity (`DanceOrganiserDanceKey`, compared ignoring
  case and spacing; the help file says the `Dances` table is keyed on Format,
  Style and Title), then to the one dance with that title alone unless the
  exact source identity is known but unresolved, and
  otherwise a free-text slot holding the title, its article fronted. The
  identities come from the committed records' payloads
  (`danceOrganiserIdentityOf`) and from dances an earlier **Import and edit**
  wrote, and from dances already in the collection that a row left at Skip
  matches (`matchedDanceIds`: the row's one candidate, when it is confident,
  or, for a row that names no author, when it has the row's title under
  `dedupeTitleKeys`; a row naming an author never links through another
  author's dance of the same title), each kept only while it still exists. So a
  file imported again for its events, with its dances already in, still
  links its slots and its calling history; this was found in review.
  The review also carries every source dance's key, including skipped rows
  with no confident match. After resolving committed, earlier and matched
  dances, a known key with no live target stays a free-text title rather
  than falling through to a selected namesake. Title-only fallback remains
  available for an event's genuinely different format/style spelling.
- `N|text` goes into the program's notes, every one, in order, with no
  question in review (maintainer decision 1 on #2807). The review's events
  card and the user guide say that they become ordinary, shareable program
  notes.
- Any other letter (`O` among them, which the help file does not define)
  and text with no code are free-text slots as written.

It is bounded: 1,000 items, 5,000 characters a field and 200,000 a programme
(`DanceOrganiserProgrammeLimits`), and 20,000 events a file
(`kDanceOrganiserMaxEvents`). Past the item or programme bound the rest
is left out with a `dance_organiser_programme_incomplete` note; a field over
its bound is cut without one. The app's reader reads
the first 20,000 events (`getData(rowLimit:)`) and counts the rest
(`DanceOrganiserDatabase.eventsLeftOut`); a table `mdb_reader` cannot read
is `eventsUnreadable` (an `MdbException` from the `Events` table; anything
else `mdb_reader` throws is not one of its documented exceptions and still
fails the read loudly, so a reader bug is not mistaken for a damaged file).
Neither stops the dances: the adapter reports them as
whole-file warnings (`dance_organiser_events_skipped`,
`dance_organiser_events_unreadable`) above the review. The notes' `Time:`
and `Fee:` labels and the fallback title are the app's, in its language
(`DanceOrganiserEventLabels`).

**Times and fees.** `parseDanceOrganiserTime` reads the forms the help file
shows (`7.30-11pm`, `20:00 to 23:00`, `4-5pm`, `21.30 — 21:50`, a single
time). A start with no am/pm takes the end's when that keeps it before the
end, else the other half of the day; with no am/pm anywhere it reads only an
unambiguous 24-hour time, so `8-11` stays text. An end with no am/pm after
a start with one takes the start's half of the day when that keeps it after
the start, else the other half (`8pm-11` is 20:00–23:00, `11am-2`
11:00–14:00), unless it reads as a 24-hour time by itself. It does not depend on the
locale. A range ending at twelve whose start names no half of the day
(`9-12pm`) is not read either: it is written for nine to midnight as often
as nine to noon. `parseDanceOrganiserFee` reads one symbol or ISO code with
one plain amount; a code must be one of `kDanceOrganiserFeeCurrencies`, so
`80 tbc` stays text. The locale settles the two things a fee leaves to its
writer: `$` is the region's dollar (US, Canada, Australia, New Zealand) and
otherwise not read, and for a currency not always written with a decimal
point (`€`, not `£` or `$`), a language that writes a decimal comma reads
`25,50` as twenty-five fifty. The app passes `payLocaleTag`: its language
with the region from the platform locale when that speaks the same language,
as the program editor's default currency is found, since the app's own
locales name no region. These readings are the implementer's.

**Status.** An event dated before the caller's local date (`today`, injected)
is Performed and every other one a Draft (maintainer decision 2 on #2807).
Saving a Performed program stamps its dance slots performed
(`ProgramRepository`, #356), so the event counts in calling history either
way history is counted.

**Venues.** Venues are written only in venue-entity mode, as the `.USR`
import writes them; with the mode off a program keeps its venue as text and
no venue, and so no contact, is stored (the implementer's call; the
alternative, always writing venue records, would store third-party contacts
the caller has chosen not to keep as records). `planDanceOrganiserVenues`
matches each venue by name and town (`danceOrganiserVenueKey`: trimmed,
spaces collapsed, case ignored), as Claude proposed on #2807 and the maintainer
approved, against live venues:
one match is linked and never written to; two or more are not guessed
between, and the event gets a new venue; events sharing a name and town
share one new venue. The contact fields keep their classification
(`venues.contact*`, third party, device-local): sync bodies leave them out and
a shared program carries them only when the user ticks them.

**Undo** hard-deletes the programs, then the venues this import created
(`VenueRepository.hardDelete` leaves one a surviving program still names),
then the dances; venues it matched are untouched. A failed commit does the
same before rethrowing.

**No provenance, so no re-import.** Programs record no provenance, as the
dances record none (#2806), so importing a file again creates its programs
again. The review's events card has a box to leave the events out; it is on
by default.

**A file with events and no dances** (the maintainer asked for this fixed on
2026-12-10, replying to the #2807 implementation report; recorded in the pull
request that made this change), or with dances none of which could be read,
gets a review of the events card, with any unreadable rows above it under
their own heading (`importReviewDancesUnreadableProgramsRemain`), rather than the
"no dances" message (`_buildFileProgramsOnlyReview` in
`import_review_screen.dart`). It has Back, to choose another file, and
Import, which commits an empty dance batch with the events under a spinner;
leaving it asks to discard it. Offering the events beside unreadable dances is Claude's
call, as the reader reads either table without the other; the alternative was
the shared bundle's rule, which offers its programs only when nothing failed.

**Built off the UI isolate** (the maintainer asked for a look at how the
`.USR` import handles large files on 2026-12-10, in the same reply, recorded
in the same pull request; building on a worker is Claude's call, the
alternative being a review card that only counts rows, as
the `.USR` review counts sets). A file at the cap (`kDanceOrganiserMaxEvents`,
20,000 events) took about 1.2 seconds to build in a desktop JIT run, so the
review's events card (`summariseDanceOrganiserEvents`) and the commit
(`DanceOrganiserImporter.runWork`) build the programs on a short-lived
worker (`importWorkRunner`, `Isolate.run`, in
`app/lib/src/data/import_work_runner.dart`; the card's count is
`app/lib/src/data/dance_organiser_events_worker.dart`); widget tests swap in
`runImportWorkInline`, as a worker's reply never arrives under fake time. The importer hands the worker only the rows and plain values
(`_buildPrograms` is static), since its repositories hold a database that
cannot be sent; the venue plan and the writes stay on the UI isolate. The
commit's `newId` runs on the worker too, so it must not count from state the
UI isolate also uses; the app passes `uuidV4`. The `.USR` import builds
its sets' programs the same way (see **Built off the UI isolate** under
"Caller's Companion migration (6.5)" above).

#### Fixtures are synthetic

No real Dance Organiser database may be used, read or committed: the one in
Hume's installer holds his notes about named people, and a caller's own holds
their private data. `tools/dance_organiser_fixture/` writes two small Access
files with Jackcess (Apache-2.0, a developer tool whose licence notice sits
beside it, not in the app's notices; maintainer decision 3 on #2806):
`synthetic_danceorg.mdb`, six invented dances covering the mapping and three
invented events (#2807), and
`synthetic_not_danceorg.mdb`, an Access file with no `Dances` table. The
encrypted case is the first with one bit of its masked encoding key (offset
`0x3E`) flipped, which is what marks a Jet 4 file as encoded.

### Simultaneous-action fan-out (`meanwhile`) (#591/#572)
- Two source dialects write simultaneous action on one line instead of
  splitting it into two: CallersBox's `||` operator (e.g. `(6) Women
  allemande left 1 || Men orbit clockwise ½`) and ContraDB free-text prose
  joined by `while`/`whiles` (e.g. dances #1717, #1603, #326: `"ladles
  allemande left 1½ around while the gentlespoons orbit clockwise ½
  around"`). Both fan into the core model's `Figure.meanwhile` container
  (#590) instead of one opaque whole-custom figure.
- **CallersBox `||`:** `meanwhileFromDoublePipe`
  (`imports/callersbox_figure_dialect.dart`) splits the line on a top-level
  `||` (bracket-depth aware, mirroring the existing `;`-compound splitter),
  parses each side independently through the normal per-side `parseFigureLine`
  front-end (then, for a side left custom, as a forward and back:
  `parseMeanwhileSide`, #2808), and builds the container with the line's single combined beat
  count. `parseFigureLines` calls it before falling back to the pre-#591
  whole-custom behaviour.
- **CallersBox `while`:** a line whose two sides both read is a `meanwhile`
  too, read by the import after everything else has left the line custom
  (`readTcbWhileLine`; "Only the dance's own form's calls" below).
- **ContraDB `while`/`whiles`:** `parseContraDbFigureLine`
  (`imports/contradb_figure_dialect.dart`) runs the FULL existing recognizer
  pipeline first — so a line matching a dedicated named combined move (e.g.
  `box_circulate` via the `box circulate` head phrase or the bare `<subject>
  cross while <subject> loop` form) is returned completely unmodified, with
  named-recognizer precedence fully preserved (both box-circulate forms are
  regression cases, not fan-outs). The ContraDB combined
  `allemandeOrbitWords` line (dance #1717) is the one exception: since the
  fused `allemande_orbit` move was retired (issue #295), it is resolved by
  `_allemandeOrbitMeanwhile` into a `meanwhile[allemande, orbit]` container —
  handled right after the generic parse and preferred over it, so it keeps the
  same first-crack precedence while emitting a container. Only when the
  whole-line attempt degrades to custom — or its captured note
  swallowed a top-level `while`/`whiles` connective (mirrors the pre-existing
  `_noteSwallowedCompound` guard for `||`/`;`) — does it attempt a
  word-boundary split (`\bwhiles?\b`, so "whiles" is never cut mid-word) and
  build a container from the two sides: a `while` modifier when
  `whileModifierContainer` accepts them, else a `meanwhile`.
- **Prefer-custom, never fabricate:** each side is independently parsed by the
  same per-side front-end used for the whole line; a side that doesn't
  recognize becomes its own custom sub-figure beside one that does — nothing is
  dropped or invented. A line no side of which reads is one custom figure
  ("Only the dance's own form's calls", below). The container itself is built with a direct `Figure.meanwhile(…)`
  call in the import-layer wrapper, bypassing `parseFigureLine`'s taxonomy
  `validateFigure` step entirely: `meanwhileMove` is a structural id (like
  `customMove`) that is deliberately unregistered in the taxonomy, so routing
  it through `validateFigure` would always reject it.
- **Defensive bounds on untrusted input (OWASP):** side counts are clamped to
  `2..kMaxMeanwhileSides` at the import layer — a hostile/malformed line with
  more separators than the model allows safely degrades to the pre-#591
  whole-custom fallback rather than throwing or silently truncating sides.
  A side is never itself a `meanwhile`, so the direct construction cannot nest
  one in another. Most sides are ordinary figures; a Caller's Box side that
  reads as a named modifier (`tcbNamedModifier`: `Slice right; men
  give-and-take neighbor N2`) is a `while` modifier, and an unread side read
  with another form's grammar may be one container that holds no container
  (`withBorrowedSides`), within the model's bounded other-kind nesting.
  Each side is scrubbed via
  the same `scrubFigureText` pass as any other figure line, so
  bidi/zero-width sanitization parity (#444/#611) holds per-side by
  construction.
- **Shared beats, counted once:** the source states one combined beat total
  for the whole line, never per-side — it lands on the container's `beats`
  only (sides carry none), so `deriveSections` cumulative totals stay
  byte-identical to the pre-#591 whole-custom line.
- **Reparse upgrade:** the singular fan-out (`parseFigureLineFanOut`,
  `imports/reparse_custom_figures.dart`) gets the same `||`/`while` fan-out,
  so an old import-gap custom that predates #591 upgrades to a `meanwhile`
  container (or a `while` modifier, as `whileModifierContainer` decides) the
  next time reparse runs — the same low-risk mechanism already
  used to upgrade old customs when recognizer coverage improves.

### Headings, comments and diagrams in an exported text

`imports/figure_line_text.dart` is the one place that writes the lines of a
dance that aren't steps
([ADR-014](../adr/014-lines-that-are-not-steps.md) §3) as text and reads them
back:

```
— Part 2 —            a heading
» All home            a comment
│ and face the top    more of the heading or comment above it
┌ Facing down         a diagram: its caption, when it has one,
│   ↓ M1 W1 ↓         its picture, row by row,
└                     and its end
    » as in Part 1    a note on the line above it
```

- The text export and the dances spreadsheet write them (`figureLineToText`).
  The spreadsheet import, the text or Markdown import and the **Add figures from
  text** sheet read them (`readFigureLineText`), whichever line-break style the
  file uses. No other source's lines are looked at.
- The marks are the same in every language. Role words in a heading, a comment,
  a caption and a note are written in the reader's terms and read back in them,
  as in a figure's text. **The picture is never reworded**, and its spacing
  survives: everything after `│` and one space is the row. The words lose only
  the spaces at the ends of their lines, and a note its blank lines.
- A heading or a comment with a note and no words has nothing to mark, so its
  note is written as a comment.
- In a figures cell, an indented line under a figure that ends with its count is
  that figure's note, as before, even when it starts with a mark. A one-line
  cell that opens with a mark is one heading or comment, `;` and all, unless its
  first part is a whole heading (`— Part 1 —; …`) or a later part is a figure
  the app knows: then it is a list, read part by part.
- A mark needs a space after it, so the top of a table drawn in text (`┌──┐`)
  isn't one, and a heading needs a dash and a space at both ends. A heading's or
  a comment's marks with no words between or after them are an ordinary line,
  and so is a divider of dashes (`— — —`).
- **In a text file, a marked line is one of the figures only by the figures
  beside it**, since dashes may be a subtitle's or a credit's (`— Pat Example —`
  under a title) and `» An easy one` may stand above a dance's details:
  - before the first figure, straight above it, with no blank line between (of
    two lines in dashes there, the first is a credit);
  - straight after a figure;
  - once the dance has figures, a comment or a diagram anywhere, and a heading
    when a figure is next, blank lines aside, or any other line is straight
    under it (such a line goes on with the figures);
  - under a label that names the list and has no value (`Figures:`, or the
    app's word for it in any of its languages, `_figureListNames`). There the
    lines above and below it, up to a blank line, are figures too: the export
    of a free-form square gives no figure a phrase label. A list with no
    marked line in it is read as before, unless it is as an export writes one
    ([below](#a-dances-text-export-read-back)).

  Anywhere else it is a note. In a file split at titles after blank lines,
  `— Part 2 —` after a blank line starts a dance, as a title in dashes always
  has. The export writes none that way.
- **A line stored before this** stays free text until someone says otherwise.
  Re-check lists the import-gap lines that read as headings (`readsAsHeading`,
  `imports/heading_lines.dart`: the whole line is a part's name or number, with
  no progression mark, no phrase label and no mark that leaves it out of the
  count, and no count but the one the dance editor fills in, `filledInCustomBeats`) beside its upgrades, a checkbox each, and
  `DanceRepository.applyImportRecheck` makes the checked ones headings in the
  same transaction as the upgrades. A line that has moved since the scan, or
  whose words, count, progression mark, phrase label or place in the total have
  changed, is left alone. A heading has no import-gap origin, so a later Re-check doesn't read it
  (#3335).
- The marks above are the ADR author's calls, made while building
  [#3333](https://github.com/ibanner56/CallersCompendium/issues/3333). Rejected:
  `#`, `==`, `-` and `*`, which the text import already reads as titles and
  figures, `[…]`, which callers type in figures, and marks in words, which a
  file in one language would lose in another.

### A step's own label and "not counted" in an exported text

The same file writes and reads a step's two marks
([ADR-014](../adr/014-lines-that-are-not-steps.md) §5 and §6), beside the label
and the count its line has anyway:

```
A1  partner swing (16 beats)
[A3]  circle left 3 places (8 beats)          its author's label
[A3]  star left once around (8 beats)         the same label, still held
[Tag]  balance the ring (4 beats, not counted)
```

- **Brackets say a label is its author's** (`stepLineLead`), on every step the
  label holds for. An import keeps such a label only where the app wouldn't show
  it otherwise (`withNeededPhraseLabels`), so in the lines above `A3` is stored
  once. A label with no brackets is one the app worked out, or a source's: see
  the next section.
- **The count says that a step is left out of the total**, in the app's
  language (`DanceExportLabels.notCounted`). The spreadsheet and text imports read it
  in any of the app's languages (`CsvValueVocabulary.notCountedEndings`), and
  **Add figures from text** in English, as it reads a count.
- `readStepMarks` reads both, and only from a line that ends with a count, as
  every such line does. The spreadsheet import also wants the count to be one
  the app writes, and never looks at a figure's indented note, so `[A3]` or "not
  counted" in a source's own words stays words. In a text file that is not as an
  export writes one ([below](#a-dances-text-export-read-back)), a figure's note
  comes in as a line of its own, and one written like a marked step is read as one.
- Two steps are joined on one line with `;` only when both are left out or
  neither is, and the second has no label of its own.
- The set-list layout has no counts, so it shows the labels and can't be read
  back for the marks.

### A dance's text export, read back

`readTextDocument` reads files typed by hand, and what the app itself writes
(`danceToPlainText`) needs some lines read by where they stand. A dance is read
that way only when it has one of two shapes, of which the export leaves at least
one in nearly every dance:

- **Its figures.** Under the plain label the export writes (`Figures:`, in any of
  the app's languages), every line is a step with its count at the end and no
  list marker, a line of a step's note indented below it, or a marked heading,
  comment or diagram (`_isExportList`). A phrase with a count and nothing between
  (`A1 (16 beats)`) is no step, and a line indented below it is no note. The title
  may be a heading.
- **How it starts.** `Formation:` is straight below `Type:`, with no blank line
  and no bold, under a title that is not a Markdown heading. This knows a dance
  with no figures. It also knows one with a figure whose words have a line break,
  so that a line under `Figures:` ends with no count: one line that does is then
  enough for the list.

An export has neither when the caller leaves the formation out of it, and the
dance has no figures, has only headings and comments among them, is in the set-list
layout, which writes no counts, or has a figure whose words have a line break or
start like a list item. It is read by the rules above, as is any
other dance, even with a `Tunes:` or a `Walkthrough:` in it. In a dance with either shape:

- **The texts under the figures** (`_exportTexts`: the calling notes, the
  walkthrough, the tunes and the sources, as each language's export names them).
  Such a name with a colon, alone on its line after a blank line, is never a
  title. The lines under it are kept, also those that look like a figure or a
  detail, with one blank line between paragraphs. The calling notes go to the
  notes, with no label, and any other text becomes its label's value, line breaks
  and all, so the map-labels step offers it as one column. Where no figures come
  above, a line with a phrase label or a bracketed count is a figure, and so is a
  list item after a blank line; a label that names the list of figures ends the
  text.
- **Where such a text ends.** At a heading, a `---` or the next such name. The
  tunes and the sources, in which the export writes no blank line, end at one. In
  the calling notes and the walkthrough of a file split at titles after blank
  lines, a paragraph is more of the text unless it shows a dance
  (`_startsDance`). It does when a line under its first is a type, a formation, an
  author or the label of a list of figures, or when such a line, or the name of a
  text the export writes no later than this one, starts the paragraph after it.
  Unless its first line ends in `.` or `:`, as a title seldom does, it does too
  when `by Name` is straight below that line, when a line with a phrase label or a
  bracketed count is anywhere below it or starts the paragraph after it, or when a
  line below it ends with its count. A list with neither shows no dance: notes have
  lists too (`Teaching points`, then `- Watch the wave`), and the export's own
  texts are to come back whole.
- **A step's note.** Below a step that ends with its count, a line indented
  further than the list is written into the figures indented, and the spreadsheet
  reader takes it for the note. One that ends with a count is a figure. The export
  indents every line of a note (a note that came from another app may have
  several), and the lines come back joined with `; `.
- **Steps with no phrase label**, a free-form square's, are figures. The
  spreadsheet reader then reads their counts, as it reads every label and value,
  in the app's own language and English.

**The line about the music** (`Meter: 9/8 · Counted in 2 · Key: G`) is split at
its ` · ` in any file, when it starts with the meter, the beats per bar, the key
or the tempo and has another of them (`_musicDetails`). A part that is none of
them stays with the one before it (`Key: G · D`). `Counted in 2` has no label, and
goes under `Beats per bar`, the English name of its column, as `by Name` goes
under `Authors`: the counts of an English dance's figures are in bars of that
length. Alone on its line it is read so only in a dance that starts as an export.

What does not come back as it was: the authors' line, which has no label, and the
interpreters' and `Mixer` go to the notes, and the tempo (`112 BPM`, where the
import takes digits only), the phrase structure and the Barnes reference go there
with their labels. The set-list layout writes no counts, so its notes read as
figures. A free-form dance's one step is split at its `;`s, as any one-line cell
is. A line of a text that starts with `#` is a heading, as in any file. A
paragraph of the notes that reads as a dance by the rule above starts one, and a
dance typed below an export's notes that the rule does not know, such as a title
with a list of figures, is taken for more of them. Under a heading, where no
paragraph starts a dance, a detail typed below such a text (`Author: Pat Example`)
is part of it.

These are the author's calls. Rejected: taking any dance with a `Figures:` label
for an export, which lost dances typed by hand below another's `Tunes:`; a mark or
a version line in the export, which would show in every card a caller shares, and
which text shared before wouldn't have; reading `Notes:` and the other names of
`_notesNames` as the texts' names, since the export writes none of them; and
telling an author's line from a note by its place, since a note typed there would
become an author.

### A source's phrase labels, and repeated passages

The spreadsheet import, and the text import that goes through it, keep the
phrase labels of an **English dance** (`csvRowToDraft`; the maintainer's
decision, [ADR-014](../adr/014-lines-that-are-not-steps.md) §6). In a contra or
a square dance they are left out.

- **Where a label is read** (`imports/phrase_label_text.dart`). At the start of a
  step's line (`splitEnglishPhraseLabel`: `A1 `, `A1: `, `A1) `, `A1+2 `) or of a
  heading (`phraseLabelOfHeading`), alone on a line (`phraseLabelAlone`: `A1`,
  `B2:`, `B1 & B2`), or from a column mapped to a phrase, which adds its label as
  such a line. A label alone is over the next step and is never a step, in any
  form: a contra's or a square's cell reads as it would without it. One inside a
  `;` line starts a step of its own (`splitAtPhraseLabels`). After one in brackets
  (`[A3]`) the rest is the step's words.
- **Which codes are dancers.** With one space after it, only a letter from A to D
  is a phrase, and a C only where the dance's other labels show a C part
  (`englishCodesArePhrases`). Any other code (`C1 cast off`, `R1 set`) stays in the
  step's words, which may then not read as a figure.
- **In a text file** a line that is one letter (`B`) is a phrase only among the
  dance's figures, with no blank line above it. Anywhere else, and under a label
  (`Key:`), it may be the tune's key, and is a note.
- **Which are stored.** `withNeededPhraseLabels(carriedOn: true)` stores a label
  only on a step that would show another without it. A step with no label is
  under the one above it, until a heading.
- **Repeated passages.** `passagesUsedAgain` finds each run of steps under a
  heading or a comment that uses a phrase of the tune again (the test is in
  ADR-014 §7). `StructuredDraft.repeatedPassages` lists them, and
  `leavingOut(...)` gives the draft with some of them left out of the count and
  its labels worked out again, since such a passage has a place of its own in the
  tune.
- **The review screen asks** with a checkbox to a passage, off by default, on
  each dance it will import, and a note above **Import** counts those dances. The
  comparison with a dance you may have already is made again when a box changes.
  A variation already chosen stays on offer, with its link back, if that makes
  the two alike.
- **Add figures from text** reads an English dance's labels with the same
  functions, and asks nothing about them.
- The Caller's Companion and Dance Organiser imports store no labels.

### Shared free-text figure parser (cross-cutting)

#### Vocabulary: two overloaded words

Both terms below name more than one thing, with **different user-visible
outcomes**. Three of the four false claims corrected across #885 and #900 trace
to the first term alone, so they are defined here rather than left to context.

**"Decline" — say which kind.** "Declining" names three different things, and
which one applies is decided by where in the pipeline the decision is made, not
by the word.

| kind | who | what it costs |
|---|---|---|
| **front-end veto** | `FigureFrontEnd.declineToCustom` | the line goes **straight to `custom`**, skipping both layers below |
| **pre-recognizer decline** | anything in `FigureFrontEnd.preRecognizers` returning `null` | the line **falls through** to the shared recognizers and usually still **structures**, minus whatever that pre-recognizer would have added |
| **whole-line decline** | the shared recognizers in `figure_parser.dart` (`_recognizers`) returning `null`, reached after `_normalize` | the line becomes a **`custom` figure** — there is nothing else to try |

The rows are in **execution order**, which is the thing to hold on to: the veto
runs first and short-circuits everything, then the pre-recognizers, then the
shared core. `parseFigureLine` calls `frontEnd.declineToCustom` *before*
`_recognize`, so a vetoed line never reaches either recognizer layer.

`_recognize` (`figure_parser.dart`) implements the lower two rows: it walks
`frontEnd.preRecognizers` and returns the first non-null; only when all of them
decline does it normalize and walk the shared `_recognizers`. So a
pre-recognizer's `null` is "not mine", while a shared recognizer's `null` is
"not structurable". The veto is deliberately NOT part of it — `parseFigureLine`
applies that before calling in, so a vetoed line is never offered to either.

The practical consequence, and the reason this matters more than tidiness: a
comment saying an unmapped people code "declines the whole line to custom" is
**true** of the hey decoder — whose pass list *is* the figure's structure, so
without it there is nothing to build — and **false** of
`_squareThroughPassList` or `_decodeSideRunAnnotation`, whose runs only *add* params.
`Square through 2 (Ph1R;Ph2L)` still imports as a `square_through`, and
its pass list becomes the note, because `Ph` has a lowercase letter and
`_proseAnnotation` keeps it. A list of all-capital codes (`(P9R;WL)`,
`(1CCR;WL)`) is dropped without a note.
Prefer naming the outcome ("falls through to the
shared reading", "becomes an unrecognized figure") over the bare verb.

Which is which, derived from the code rather than from memory:

- `tcbFigureFrontEnd` registers the pre-recognizers listed in
  `tcbFigureFrontEnd.preRecognizers` (`callersbox_figure_dialect.dart`), whose
  comments say where their order matters. Most are the falls-through kind; the
  ones that can send a line to `custom` themselves are these.
  `_amountAlternativeAnnotation` (#2331 follow-up) reads
  `(1 or 2)` as the first amount, with the choice as the note, and sends the
  line to `custom` when its move has no place for the amount (`C1 corner
  promenade counterclockwise (3/8 or 5/8)`). `_squareThroughPassList` sends a `without hands` line
  whose pass list does not decode to `custom` (#1971),
  `_bracketAnnotation` does the same for a leading bracket that names no
  modelled subject, `_tcbCast` (taxonomy v40) does it for a `(past …)`
  list it cannot count, a count the line contradicts, or `(cw)`/`(ccw)` spins
  that disagree or repeat, `_tcbBareLongWave`
  (#2331) for a `form long wave` whose hold annotation does not decode, or
  that carries a square bracket (`[M1 with N2, W1 with N1]`, which names no
  hand; a decoded `(P2L,P3R, women face in)` reads as the holds), and
  `_singleFileWholeSetPromenade` (#2331) for a single-file promenade around
  the major set it cannot read whole (an unresolved destination, a places
  amount, or a counter-rotation annotation). `_tcbEitherOr` does it for a `//`
  line that neither it nor any other reader takes, and `_mirrorSplitAnnotation`
  for a mirror figure whose `(<pair> split <pair>)` names two pairs that are
  not each other's inverse (`(ones split threes)`). The front end also has a veto
  (`_tcbDeclineToCustom`): a single-file circle amount that is not a
  fraction, and a per-role amount (`(M 1 & 1/2, W 2)`). `_tcbNumberedRolePair`
  (`N2 Men allemande …`, read as `next role1s allemande …` since taxonomy
  v40 when the two larks (or robins) do the figure together; a turn alone
  or shift by the role alone keeps the number as a note; `N2 Men roll away
  neighbor`, done with a neighbour, as `role1s roll away` with `whom:
  nextNeighbors`; otherwise as
  `Men allemande … [with N3]`) is the falls-through kind too, and so is
  `_tcbBracketedRolePair` (`Men allemande … [with N2]`, read as `N2 Men
  allemande …` would be read, clause by clause): the two share one reading,
  which re-reads its rewritten line through the other entries (skipping
  both) as `_tcbCast` does, and passes on a `custom` result one of them
  returned, but never makes one itself. `_asCouplesDoSiDo` (`As couples,
  neighbor do si do`, read as the do si do with the note `as couples`) and
  `_jerseyTwirl` (`Partner Jersey twirl`, read as `Partner California twirl`
  with the note `Jersey twirl`) re-read the same way, and fall through unless
  the re-read gives that move. `_eighthHey` reads `Hey 1/8 (WR)` as one pass by
  (`pass_by`, note `1/8 hey`) and falls through on anything but a single cell
  it decodes, followed by nothing or by the annotations listed for it below.
  Five more (2026-12-08,
  from a run of the importer over the full-permission Caller's Box corpus) are
  the falls-through kind too, and none makes a `custom` result itself:
  `_tcbGroupForwardAndBack` reads `In lines of three, go forward and back`
  (and `In a big ring`, `In a square`, `As couples`, `Heads`, …) as
  `forward_and_back` with that `formation`, `[go] forward` alone as the same
  figure with `goBack: false` (long lines too, as `long_lines`), and `In a ring
  of six` as `inARing` noted `ring of six` (2026-12-09). Since contra
  taxonomy v41 (#2808) it reads the shapes no token names, and a subject in a
  formation's place, as the `custom` formation in the line's own words
  (`formationText`, its first letter lowercased): `In lines of eight`, `In a
  line of two`, `In lines of five at sides`, `In (other) diagonal lines of
  four`, `In a double square`, `In two big rings`, `In two concentric
  circles`, `Ones` / `role2s` (the scrub's `Women`) / `Top and bottom couple`
  / `Individually`. Any other phrase still falls through, so `In a ring of 6`
  and `Partners go forward and back` stay `custom`; a sized ring keeps its
  `inARing` reading and note (the agent's call: a listed formation is more
  than words, and figures imported before v41 are not migrated). The
  give-and-take and meltdown-setup folds in `callersbox_adapter.dart` read a
  role's `go forward` in either form. A side of a meanwhile, or a part of a
  `while` modifier, that its front end leaves custom is read by this reader
  too, and by the typed-line reading, whichever contra front end split it
  (`parseMeanwhileSide` in `while_container.dart`, after #2889), and Re-check
  reads a stored side the same way. Re-check keeps the container it finds: a
  stored meanwhile does not record whether it was a `||` line (a meanwhile
  when imported from Caller's Box or typed) or a `while` line, imported or
  typed (now a modifier when its core reads as a forward and back
  and its other side is a roll away or give and take), so it stays a
  meanwhile, and re-importing the dance or retyping the line gives the
  modifier (the agent's call). So `Lines of eight forward and back ||
  partners swing` keeps the forward and back in a Caller's Box import, and
  `Ones forward and back while twos balance` does in every import and typed.
  This reader takes a group going `forward` alone (`Women
  go forward while men go back`) on any such side, as on a Caller's Box line
  of its own, though the typed-line reading does not; `_tcbMoveUpOrDown` reads `Twos move up` / `Ones sashay
  down` as `shift` (a sashay noted `sashay`); `_tcbCouplePassThrough` reads
  `Ones pass through across (1R)` as a `pass_through` by the ones, only when
  the code names the subject's own couple or role; `_tcbNumberedCorner` reads
  `C1 corner swing` and `… corner C2` as `Corner 1` / `Corner 2` are read; and
  `_tcbDiagonalPrefix` notes `on right diagonal` before a move with no
  diagonal `where`, and otherwise sets that diagonal as the `where` (looked up
  through an alias, so `pass_by` takes `pass_through`'s), adding the note
  `slight right diagonal` for a slight one; a line the shared grammar already
  read with a diagonal comes out as the same figure. `Others move up` stays
  `custom`. Three more came
  from the 2026-12-09 re-survey: `_tcbToNumberedTarget` reads `role2s chain
  to shadow S2` and `role1s orbit … to corner C1` as the chain or orbit with
  the target as its note (no param holds it), and leaves any other move to
  read as before; `_tcbStandStill` reads `Do nothing` and a bare `Stand
  still` as `stand_still`; and a whole `Hey 1 (…)` is a full hey, its pass
  list decoded as for `Hey (…)` (so `(WR;N2L;MR;PL)` is `pass1: role2s`,
  `pass2: nextNeighbors`, as the maintainer read it), and a hey's trailing
  `, straightening out` is kept as its note. Six more came from the
  2026-12-10 survey, each a wording the maintainer marked "Parser fix", and
  each falls through unless the rest of its line reads:
  `_tcbShoulderRoundGroup` reads `All four right shoulder round 1` as a
  `shoulder_round` by `everyone`, and `First contra corner …` / `Second
  contra corner …` by `firstCorners` / `secondCorners` (a shoulder round
  that names its own dancer, `… shoulder round partner`, stays `custom`); `_tcbChainShifting`
  keeps a chain's trailing `, shifting right to N2` as its note, after the
  chain's own (`to partner; shifting right to N2`); `_tcbTwirlToSwap` reads
  `Partner twirl to swap (ML,WR) (arky star through)` as `turn_as_couples`
  (the maintainer's reading), its subject read as that move reads it (`N2
  neighbor` is `nextNeighbors`) and its brackets kept as the note in the
  source's words (`ML,WR; arky star through`); `_tcbTrailingPairCode` reads
  `Men give-and-take neighbor N2` and `Partner P2 pass right` with the code
  before the word, as `N2 neighbor` and `P2 partner` are read, for a give and
  take or a pass by only (`P-1` and `N?` have no token and stay `custom`);
  `_tcbArky` reads the line without `arky` and notes `role2 on the left,
  role1 on the right` (the maintainer's "robin on the left, lark on the
  right", stored in canonical role words so each dialect shows its own),
  and keeps a right and left through's `with neighbor` or `with partner` in
  the note, since the move has no dancer slot;
  and `_tcbStarburst` reads `Starburst counterclockwise 1 (arc past N1)` as
  a `starburst` with that direction and `travel` (the couples it arcs
  past), the bracket as its note and `who`/`whom` marked assumed, since the
  line names nobody. A trailing `[with shadow]` follows that note as a
  second one (maintainer, 2026-12-10), read as `_circulate` reads the same
  bracket, so one naming no dancer (`[with phantom]`) or with text after it
  keeps the line custom. A starburst of `1/2` stays `custom` *(agent's call: a
  count of couples passed is whole)*. These six sit in `tcbFigureFrontEnd`,
  which `figureFanOutFrontEnds` also tries, so a typed figure (free-text
  entry), call shorthands, a CSV import, Caller's Companion import and
  Re-check of custom figures read these wordings too, as they do every
  earlier entry of that front end.
  The same survey's hey rows (6, 12 and 26), also in `tcbFigureFrontEnd`
  (every fan-out reader tries them too; typed entry and Re-check keep no reading
  whose note opens with an amount, by the #1971 rule, so a dolphin hey with a
  fraction, a `5/8` or `7/8` hey, an eighth of a hey and a `1 pull by R` hey
  stay `custom` in typed entry and Re-check; the readers that do not demote
  a note's tail (CSV import, call shorthands, and Caller's Companion import
  outside its comma split) read one whose note opens with another clause, a
  diagonal or `Modified`, first. The readers that split a line (all but
  Re-check) split a hey past one whole hey only when both heys read, and Re-check, one figure per line,
  never splits it):
  `_hey` reads a pull by in its pass list (`Hey 1/2 (P pull by R;ML;NR;WL)`)
  as that pass, its hand the pass's shoulder, noted `P pull by R`; a trailing
  `(along the set)`, `(across the set)` or `(across the hall)` as `where`
  (`along` or `across`; with a diagonal too, the line stays `custom`;
  reading the hall as across the set is the agent's call, which the
  maintainer confirmed on 2026-12-10); a
  leading `Modified` as the note `modified` (the maintainer ruled
  "Modified" a note on any move; T6 batch D, below, reads it on every other
  move);
  and a ricochet by the ones or twos (`2 ricochet`) as it reads one by the
  men or women. The ricochet slots count the centre passes: the odd places
  in the list when its first pass is by a pair that can ricochet (`role1s`,
  `role2s`, `ones`, `twos`, `firstCorners`, `secondCorners`), the even places
  when only its second is
  (`Ricochet hey (NR;2 ricochet;NR;1L)`, `rico1`) *(the agent's call,
  matching how the display names a hey's ricochets, and confirmed by the
  maintainer on 2026-12-10; the rejected alternative left those lines
  `custom`)*. A ricochet must name the pair the display will
  name for its slot, the first centre pair on an odd slot and the other on
  an even one, or the line stays `custom` *(agent's call; before this a
  `Ricochet hey 1/2 (M ricochet;NR;M ricochet;NR)` read as a ricochet by
  the women on the second pass)*. `_eighthHey` takes the same trailing
  `(along the set)` as the pass by's `where`, and a `[with N2]` bracket as
  its note, as `_hey` does *(applying both to the eighth hey: agent's
  call)*. A `5/8` or `7/8` hey is `betweenHalfAndFull`, noted with its
  fraction (maintainer's ruling, 2026-12-10). A hey past one whole hey
  (`Ricochet hey 1 & 1/4 (<nine passes>)`) becomes two heys, by the
  maintainer's ruling of the same day: `parseFigureLines`'
  `_tcbHeyPastWhole` reads the first eight passes as a full hey with the
  line's head, and the passes after them as a hey of the fraction after `1 &`
  (`Ricochet hey 1/4 (ML)`), kept even if it stays `custom`. The first must
  read, or the line stays `custom`, and so does one leaving a whole hey's
  passes or more for the second; the second hey's length is the fraction's,
  not checked against its pass count. The line's beats are shared by the
  passes each hey has, the second keeping at least one on a line of two
  beats or more (the corpus's `(16)` lines give 14 and 2) *(the beat split
  and the upper bound: agent's calls)*.
  `_tcbDolphinHey` reads `Dolphin hey 1 & 1/6 (twos pass W1R to
  begin) [with N2]` as a `dolphin_hey` by `who` (`ones`, `twos`, `role1s`
  or `role2s`) passing `whom` (`W1` is `onesRole2`, through `M4`/`W4`) by
  that shoulder; `dolphin_hey` has no length, so the fraction is the note
  (`1 & 1/6; with N2`), as is a `[with …]` bracket naming dancers or the
  first or second contra corners, the corners' codes kept when the bracket
  gives them (`with first contra corners (W1+W3)`, agent's call). A
  diagonal before it is noted by `_tcbDiagonalPrefix`, since the move has
  no `where`. These stay `custom`: a pass code with no dancer (`N6`, `?R`,
  a bare `L`, `TB`, `O`), a compound code (`SRN2R`, `1SR`,
  `W1+M2R`); an `A // B (dancer's choice)` cell (every one in the corpus
  also carries a `?` code); a hey past one whole hey whose list leaves no
  pass after the first eight; prose in or after the
  list (`W ricochet to the left across the set`), other than the remarks
  that follow; `Ricochet hey 1/8 (W ricochet)`; a bare `Women ricochet`;
  `Double dolphin hey`; a dolphin hey started by `center two`; and a
  dolphin hey whose starters include the dancer they pass (`twos pass M2R
  to begin`, the agent's call; the maintainer agreed on 2026-12-10, reading
  it as likely a transcription error). `1C` and `2C` in a hey's list are the
  first and second corners (`Hey 1/2 (PR;2CL;SRNR;1CL)`, dance 4284), the
  meaning the maintainer gave them on a wave of four on 2026-12-14, and they
  can ricochet (`Ricochet hey 1/2 (2CL;PR;1C ricochet)`, dance 7116). A
  remark after the list that says how the hey begins or where it leaves the
  dancers is the hey's note: `(role1s begin by looping left)`, `finish
  progressed`, `finish in column of four`, `stay with N2`, `form left diagonal
  wave of four`. Any other clause keeps the line `custom`, so no figure is
  hidden in a note: `role2 one go down between twos` (dance 5035) and `form
  wave of four without hands (PR,ML)` (dance 10414), which is the figure form
  short waves *(agent's calls)*. `parseFigureLines` also keeps
  `Ones right shoulder round 1; woman one face out` as the shoulder round
  with the note `role2 one face out` (a two-clause line only, after a
  shoulder round only). `Ones do a right-hand Women chain to neighbor`
  stays `custom`: `chain.who` holds only the roles. `parseFigureLines`
  also reads a Caller's Box line ending `, <group> shift <direction>` as the
  same line written with `||`, a `meanwhile` (the maintainer's reading). The
  sashay lines with a destination (`Ones sashay down center`) stay `custom`
  by the maintainer's choice. A forward and back
  in any formation is also a core `whileModifierContainer` takes, so `In
  lines of four, go forward and back while partner roll away (…)` is a
  `modifier`, as the long-lines line always was.
  A chain's bare `to opposite(s)` or `to corner(s)` is not a front-end entry:
  the shared grammar keeps it as the chain's note, as it does a grand chain's
  (#2997), so `Robins chain to opposite` reads alike on import, in Re-check
  and in typed entry. It is read wherever it stands in the line, as `to
  neighbor` is, so `Robins chain across to opposite` is a chain going
  `across`, and a trailing `(…)` is joined to the note as it is after any
  other chain target. A target followed by more words (`to opposite N2`, `to
  first corner`, `to opposite role`) stays `custom` in the Caller's Box
  reading; typed entry and Re-check read those through ContraDB's front end,
  which keeps whatever follows `chain` as the note.
- `contraDbHtmlFigureFrontEnd` registers its **entire grammar** as
  pre-recognizers, **and** supplies a veto. Both halves matter, and they pull in
  opposite directions, which is why this front end is the one most likely to be
  described wrongly:
  - All **62** of its *recognizers* are the falls-through kind. None of them can send
    a line to `custom` on its own; that happens only when the shared core
    declines it too. So "this ContraDB recognizer declines the line to custom"
    is wrong about the mechanism even when it is right about the outcome.
  - Its *veto* (`_declineStarPromenade`) is the opposite: it does send a line
    straight to `custom`, ahead of both layers. Verified — `gentlespoons star
    promenade right 1` reads as `custom` under this front end while the
    canonical front end structures the identical line as `star_promenade`, so
    the veto alone is what changes the outcome. Since taxonomy v41 (#2789) a
    ContraDB import no longer uses this front end for that line:
    `contraDbImportFigureFrontEnd` adds one recognizer,
    `_contraDbStarPromenade`, which can send a `star promenade` line to
    `custom` itself and has no veto.

  A claim about ContraDB declines must therefore say *which* of the two it
  means. An unqualified "ContraDB has no whole-line decline" is false: the
  fan-out's front end has exactly one, and it is not a recognizer; the import
  front end's one (since v41) is `_contraDbStarPromenade`, a recognizer.
- `canonicalFigureFrontEnd` registers none, so for it every decline is a
  whole-line decline.
- `FigureFrontEnd.declineToCustom` is the veto row of the table above: it
  short-circuits ahead of both recognizer layers. It exists because deleting a
  source's own recognizer is not enough — the shared ones are source-neutral
  and will claim the line anyway. Both `contraDbHtmlFigureFrontEnd`
  (`_declineStarPromenade`) and `tcbFigureFrontEnd` (`_tcbDeclineToCustom`)
  supply one. A source can also force `custom` from a pre-recognizer that
  returns `FigureMatch.customFallback()`, as the TCB ones named above do,
  and, since v41, ContraDB's `_contraDbStarPromenade` in
  `contraDbImportFigureFrontEnd`.

**"Verbatim" — say verbatim *against what*.** The word carries at least three
senses here, and only one of them is ever wrong. The custom fallback stores the
**scrubbed** text, never the raw source: `parseFigureLine` computes
`scrubFn(rawText)` and hands that to `customFigure`, and scrubbing canonicalizes
role terms. `Gentlespoons star promenade right 1` is stored as
`role1s star promenade right 1`.

So "verbatim" is true only relative to a stated baseline:

- **The normalization sense — correct.** Verbatim against whatever
  `recognitionNormalize` removed. `figure_parser.dart` scopes it this way twice
  (the `FigureFrontEnd.recognitionNormalize` doc and `_normalize`'s own): what a
  *structured* match drops — annotations and the like — survives on the custom
  reading. A real and useful guarantee.
- **The template sense — correct.** Verbatim against a recognizer's own
  template: text trailing the part a recognizer matched "survives verbatim as
  the note". Most of `contradb_figure_dialect.dart`'s many uses are this one.
  Also true, also baseline-relative, and *not* the same claim as the above.
- **The source sense — never true.** Nothing preserves the source's own wording
  through the parser, because role canonicalization happens before recognition
  for every line.

This ambiguity has already reached users: `app/CHANGELOG.md` promised a declined
ContraDB figure kept "its own wording exactly as written" when the role names
are in fact dialect-mapped. That instance is fixed, but the word is still doing
several jobs across the repo, so state the baseline whenever using it.

**Neither term has been swept.** Many `verbatim` uses survive, most of them
correct, and a uniformity pass over them would be a mistake: a byte-identical
sentence can be true in one file and false in another. `dance_vocabulary.dart`'s
"P6+ and P-n … decline the whole line to custom" is **true** — that map holds
prose dancer tokens, and an unmapped one really does force custom — while the
same sentence about annotation cells in `callersbox_figure_dialect.dart` was
false and had to be corrected. Grepping a claim finds its instances; each still
has to be judged in its own context.

- Every adapter that reads free-text figures (CallersBox, ContraDB-HTML, CC-text,
  CC-`.USR`, the spreadsheet and text or Markdown imports, Dance Organiser)
  routes a contra dance's figure lines through one pure-Dart core parser,
  `parseFigureLine` (`imports/figure_parser.dart`), instead of each emitting
  `custom` directly. It runs **after** dialect scrubbing (`scrubFigureText` →
  `canonicalizeText(…, Dialect.canonical)` + the `gypsy`→`shoulder round`
  safety net), so recognition sees canonical `role1`/`role2` tokens.
- **In the dance editor**, `parseFreeTextFigureEntry`
  (`imports/free_text_entry.dart`) wraps the same parser with counts, `;`
  clauses and the user's shorthands. It reads one line typed into the Move
  box, and each line of the **Add figures from text**
  sheet (#2326). The sheet splits its text
  with `splitFigureTextLines` (`imports/figure_text_lines.dart`), which refuses
  text over `maxFigureTextLines` lines, `maxFigureTextLength` characters, or a
  line over `maxFreeTextEntryLength` (which the parser would read as nothing),
  skips a line that is only a phrase label, and takes a phrase label off the
  start of a line. An English dance keeps it as the step's own
  ([above](#a-sources-phrase-labels-and-repeated-passages)). In a contra or square
  dance a leading `A1`…`C2` label is dropped with `splitPhraseLabel`, the splitter
  the Caller's Companion text adapter reads its sections with, except a `C1` or
  `C2` followed by `corner(s)`, a corner dancer as The Caller's Box writes one
  (`C2 corner allemande left 1`). There, a line written as this app's card
  writes one (a dropped label, exactly two spaces, and an English `(N beats)`
  with an optional ` ¶` at the end; `FigureTextLine.sharedBeats`) is read by
  `readFigureTextLine` as the card meant it (#2602): `(N)` leads the text
  without its count, so typed entry gives it to the first figure, a later
  figure with no count stores 0, and the mark goes on the last figure. That
  reading is taken only where it gives one figure per top-level `;` part and
  no custom, or one English figure for them all (`A1  fall back; face down (4
  beats)`); otherwise (a shorthand of several figures, a clause with its own
  count) the line is read as typed (#1870 gives a `;` line's trailing count to
  its last clause). Either way it isn't split at its counts. A card in another language, or a square's unlabelled
  card, is read as typed. A contra dance's line that only says which way the
  dancers face joins the figure of the line above it in the sheet, as in the
  imports; one that cannot is text with the count it states, or none, not the
  default count another unread line gets.
- **A heading, a comment or a diagram** in the sheet's text, marked as an exported
  text marks one (above), is
  one line of the preview and one row, whatever the form. It is not read as a
  figure, and none of the user's own shorthands apply inside it.
- **Only the dance's own form's calls.** Free-text entry and the re-read of
  import-gap lines (`reparseImportGapFigures`) keep a figure only when it
  and every figure inside it belong to the dance's form (`figureFitsForm`,
  `taxonomy/form_figures.dart`): its own taxonomy's moves, a custom line,
  or, in a square, the stand still placeholder. Hudson ruled on 24 November
  2026: "we should not parse out figures from the wrong taxonomy - we need
  to match the selected dance type". Squares have no grammar yet (ADR-007
  phase 3). Until they have one, a square's line that is just a square call's
  name is read as that call first, by free-text entry, the re-read and every
  importer (`readSquareDanceLine` and `readTypedSquareCall`, ADR-010 §9);
  of contra's grammar a square dance's own reading keeps only what fits a
  square dance (`squareDanceOwnFigures` in the Caller's Companion and
  spreadsheet importers). The ruling was revised (ADR-010 §4.4, and for
  squares §9, "the flip"): a line the dance's own reading leaves unread is
  read again with its lenders' grammars, contra's then English's for a
  square dance, and kept as that form's figures only when the whole line
  reads and none of them is shadowed in the dance (`readBorrowedFigures`,
  `imports/borrowed_figure_reading.dart`); otherwise it stays a custom
  line. Before the flip the Caller's Companion and spreadsheet importers
  kept every contra figure contra's grammar gave a square's line; now they
  read it as every path does. Free-text entry given the dance's
  form, the re-read, the spreadsheet import (and the text or Markdown file
  import, which reads through it), the Dance Organiser import, and the
  Caller's Box, ContraDB and Caller's Companion importers do this. A line
  not borrowed whole that the path's own reading splits into a meanwhile
  has each unread side read the same way (`withBorrowedSides`): in a
  contra dance by its lenders, in every one of them and in Re-check
  (ADR-010 §4.4); in a square dance as a square call's name and then by
  its lenders, in free-text entry, the Dance Organiser import and Re-check
  (ADR-010 §9). The Caller's Companion and spreadsheet imports leave a
  square dance's sides as text (ADR-010 §9, "Per-side borrowing in every
  import"). Which lines a path
  splits is its own reading's:
  ContraDB's own reading splits a row at `while` alone. The Caller's Box
  import splits a line at `||`, and at `while` where both sides read
  (`readTcbWhileLine`): `Neighbor do-si-do while ones arch` is a do si do
  beside ECD's arch, and `Partner right shoulder round 1 & 3/4, while falling
  back from center` stays one line of text (the maintainer's ruling, 23
  December 2026). The two are a `while` modifier where any other path makes
  one, and `;` clauses after them that only say which way the dancers face or
  what they form are the pair's note. Re-check of a Caller's Box dance reads
  such a line the same way. A line that is read in two sides, at a `||` in any
  import and at a `while` in typed entry, a pasted card and the other imports,
  stays split when either side reads as a figure, and is one text when neither
  does, once each side has been offered to the lenders: the maintainer, 27
  December 2026, of a `while` ("if neither side reads the whole thing should stay
  text") and then of a `||`. `Stomp; stomp; stomp while falling back from
  partner` (dance 6590) and `Left-hand side turn as couples || Right-hand side
  turn alone` (dance 12616) are each one text, with the line's count
  (`withUnreadSidesWhole`). The Caller's Box import reads some sides by the figure
  before the line, so it joins the sides again when the whole dance has been read
  (`withUnreadPairsWhole`). *Agent's calls:* a side that would read only as a line
  of its own doesn't count as read. Re-check splits a stored line itself, so in a
  contra dance it finds in the one text what it found in the two: the roll away of
  `partner roll away (M roll L, W side-step R)` (dance 16357), and nothing in `Men
  walk forward; form long wave in center || Women stay` (dance 10834). A step of a
  titled block in the Caller's Box keeps its two sides of text, as before. By the
  rule for a titled block (above), a step of text would make the whole block text.
  In four of the ten blocks with such a step another step reads, and would be
  lost: `Bottom couple courtesy turn || Center couple allemande left 1` follows a
  pull by (dance 17611). In the other six, such as `Shuttles:` (dance 4915), none
  does. A caller's shorthand that stands for two such texts keeps them. A line with a `||` and a `while` (`Men petronella turn ||
  Women trade by left while spinning right; …`, dance 10171) is split at the `||`
  and not at the `while`.
  Re-check doesn't join two sides of text that an import before this rule stored
  as a meanwhile. It leaves a line stored as one text as it is when no side of it
  reads as a figure, by the maintainer's ruling of 23 December 2026: `"Tag the
  line": as couples, trade while facing down; individually, turn alone`. An English dance's line does not
  borrow per side: its grammar reads a meanwhile only when every side
  reads. Each
  importer reads again a line its own reading, after its source's scrubbing
  and dialect, leaves unrecognized: the Caller's Box and ContraDB, whose
  dances are all contra dances, with the ECD grammar as an import reads an
  English line (`readEcdLineFigures`), and Caller's Companion with its own
  English or contra reading of the line, whichever is not the dance's
  (ADR-010 §9 step 4), a square dance's with contra's and then English's;
  each then reads it as a square call's name, the last lender of a contra or
  English dance (ADR-010 §9, "the flip"). None of these imports, nor the
  spreadsheet one, makes ECD's `face` of a contra dance's line that only says
  which way the dancers face (*End facing*, "The other imports"). A line that
  says `loop` outside a bracketed aside is never read with the ECD grammar into
  a contra dance (#2967): contra's reading of a loop stands.
- **Conservative, whole-line, single-move matching.** A line structures only
  when exactly one covered move plus its recognized modifiers (dancer set,
  direction, hand/shoulder, rotation/fraction, places) account for the *entire*
  line; any leftover prose forces the `custom` fallback. Every structured
  candidate is validated against the taxonomy — an error-severity issue also
  forces custom. A wrong structured match misrepresents choreography, so when
  in doubt it stays custom. **Parse-never-fails** is preserved (unrecognized →
  `custom`, never throws, never drops text; a recognizer `Error` is rethrown
  only while assertions are on, never in a release build, #2998); source beats and the progression
  flag are preserved exactly. Section labels (`A1`…) are **not** embedded in the
  figure text — they derive from cumulative beats via the domain model
  (`deriveSections`), and the beat count is already a structured field, so a
  `'$label: $scrubbed'` prefix would duplicate structured data that can drift
  out of sync. Both the structured and custom paths therefore store clean text
  only. (This intentionally drops the previous CallersBox/ContraDB phrase-label
  prefix on unrecognized figures.)
- **Non-quarter amounts round to the nearest quarter** (maintainer ruling).
  Rotation (`travel`) and places counts are quarter-granular, so a stated
  `2/3`, `7/8` or `1 & 1/8` used to decline the line to custom. The shared
  decoders (`_takeRotation`/`_takePlaces`, and the CallersBox single-file
  circle's `_parsePlaces`) now round it via `roundFractionToQuarters`: ties
  (every eighth) round half up, and nothing nonzero rounds to zero. The
  source amount is kept as the figure's note (`1 & 2/3`), ahead of any
  annotation note, so a structured figure never silently claims 1¾ where the
  source said 1⅔. Every free-text source routed through `parseFigureLine`
  shares these decoders, but where the leftover rule (#1971) applies (typed
  entry, which Dance Organiser's import also uses, Re-check, and the pieces of a
  Caller's Companion comma line) the noted amount counts as unread text, so
  `Star left 1 & 1/8` stays custom there. The maintainer chose to keep that
  difference on 2026-12-22.
  ContraDB's own structured `_rotationStrings` table is
  separate and unchanged. A rounded total outside the param's domain (past
  2½ turns, past 10 places) still declines. The CallersBox single-file circle
  decoder treats fractions as turns only without an explicit `place`/`places`
  unit; fractional counts with that unit stay custom instead of rounding.
- **A single-file circle's bare whole number counts times around**
  (maintainer ruling, 2026-12-04, Frannie's Alarm Clock: "the 1 here means
  once around, not one place"). `Single file promenade counterclockwise 1`
  is four places, as `Circle left 1` is, and a mixed number joined by `&`,
  `and`, `-` or a space (`1 & 1/4`, `1 1/4`) is five, a non-quarter part
  rounding as above; an integer followed by `place` or `places` (`1 place`,
  `3 places`) is still a count of places. Fractional places (`1 1/2 places`,
  `3/8 place`, `½ places`) stay custom with the source text preserved, not
  converted to turns. A bare or mixed number past 10 places declines.
- **First-cut coverage (in):** swing (+balance/meltdown prefix), balance,
  balance the ring, do si do / see saw, shoulder round (+gypsy), box the gnat /
  swat the flea, allemande, circle, star, chain, long lines, right left
  through, pass through, promenade, petronella. **Enriched for Caller's
  Companion (#1975):** `ring balance` is balance the ring, and a ring balance
  then a spin to the right (`Ring balance, spin to the right`, `balance the
  ring and spin right`) is one petronella with `balance: true`; the words must
  come in that order and the spin must be to the right. The stated balance is
  kept even in a 4-beat line (only an unstated one is withheld, #1969). A note
  that only names the figure's own move (`(petronella)`) is not a leftover for
  free-text entry's note-tail demotion. **Petronella, contra v41:** a
  leading dancer set is its `who` (`Ones petronella turn`, `Women petronella
  turn`), `two-person` its `twoPerson` (`Partner two-person petronella
  turn`), `reverse` or `to the left` its `direction` (`Reverse petronella
  turn`), and a whole `N places` (with an optional `around (the) ring`) its
  `places`, so the app's own line (`ones two-person petronella 2 places to
  the left`) reads back too. The balance is written both ways: `balance and
  petronella` is `balance: true` and a line that states none `balance: false`,
  as the flag's default is true and an import must not show a balance its
  source did not give. `balance and` counts only opening the line: in
  `Neighbor balance & petronella` the dancers are the balance's, and the line
  stays text, as before v41. The ContraDB dialect reads `N places` (2 to 10, optionally
  `around the ring`) and then `to the left` or `to the right` after its
  `[balance] petronella`; a single place, `reverse` and the gloss are left to
  the note. The Caller's Box's gloss after a colon, `move CW
  one place around ring while spinning CCW`, is dropped when it says what the
  line does (counterclockwise, spinning clockwise, for a petronella to the
  right; the reverse for one to the left; its count matching `places`). A
  gloss that disagrees, or names another shape (`around square`, `around
  star`, `around partner`), a fractional count (`1 & 1/2 places`, `1/2
  places`), `reverse` with `to the right`, and `around entire set` leave the
  line custom, as before. **Enriched for CallersBox
  (#553):** roll away, cross trails, figure eight, form (a) long wave(s), trade
  (→ pass by), pass/cross-by left/right (→ pass by), `[who] pass by [[the] left/right
  [shoulders]] [direction]` (→ pass by, the direction as the display words it:
  `across`, `along`, `facing in`, `on right diagonal` and the like; in that
  order with nothing else on the line; the side is optional because the line names the move, and a stated
  hand or a dancer after the move keeps the line as text, #2591), lead down/up & go down/up
  outside (→ down/up the hall `moving`), circulate (→ box circulate with the
  crossing subject as `who` and explicit loop direction as `hand`, scrubbed/
  canonicalized clause retained as a note, balance folded), hall + turn as couples
  (→ `ender: turnCouple`), hall + turn alone
  (→ `ender: turnAlone` when dancer subjects agree), hall +
  `Form cozy line[: …]` / `Form cloverleaf[: …]` (→ `ender: cozy` /
  `cloverleaf`, the words after the colon kept as the note), hall + a whole
  `"Tag the line"` (→ `ender: slidingDoors`, below), hall +
  `<dancer> right hand high and left hand low || <dancer> turn alone`
  (→ `ender: rightHandHigh` when the dancer raising the hand is a role1, or the
  line names no role, such as `Twos right hand high …`, or both, and
  `rightHandHighRole2` when a role2, taxonomy v42, #3191, the hand-high clause
  kept as the note; a left hand high stays its own figure), hall + a counted facing line
  (→ `ender: face`, taxonomy v41, #2911; see "A hall walk's closing
  facing" below), hall + `Bend the line; face …` (→ `ender: bendTheLine`,
  the facing kept as the note, #2911), shoulder round + swing
  (→ meltdown swing with adjacent source beats), balance wave + slide
  (→ balanced Rory O'More; a slide whose role or ends `slide two places`,
  TCB #1797's `Slide left, women slide two places (…)`, fills `twoPlaces`
  and keeps the bracket as its note, taxonomy v40; a slide naming only one
  role, TCB #10679's `Women slide right (past W)`, with no bracket,
  `past each other`, or a bracket naming a dancer of that role, is that
  role's Rory O'More, `who: role2s`, bracket kept as the note (maintainer's
  choice, 2026-12-03; `ends`, a bracket naming anyone else, or a balance
  naming another centre or hand keeps `twoPlaces`; the ones' or twos'
  slide past their partner, `Ones slide right (past P)`, is theirs the same
  way, and a couple's slide after a wave centred on other dancers is not
  folded)), and directed promenade around the major set
  (→ structured `direction` plus a preserved note; a `to <dancer>` tail or
  `(to <dancer>)` annotation also fills `destination`, and its words stay in
  the note because the v30 render gate hides the clause at the `across`
  default; a SINGLE-FILE promenade `clockwise`/`counterclockwise` around the
  major set (#2331) is `promenade{singleFile, where: along, direction,
  destination}`, whose `along` renders the destination and, since the #2331
  follow-up, always the rotation, so only `around the major set` stays in the
  note — one it cannot read whole stays custom, never
  a single-file circle), pass the ocean +
  trailing balance wave (→ `pass_the_ocean` / `form_short_waves` /
  `form_a_long_wave` / `form_long_waves` with `balance: true`, beats summed;
  #577; a balance line whose annotation does not all decode — `(N-1R,WL)`,
  `(1CCR, twos face in)` — is folded where it names the wave just formed, with what
  does decode in the figure's fields and the rest as its note, and is not folded
  otherwise; an
  unannotated balance line that says more after its wave
  phrase keeps those words as the figure's note (`Balance long wave in center
  and slide left` → note `and slide left`, the maintainer's ruling,
  2026-11-28), and one whose phrase names a wave the figure is not stays
  custom; since taxonomy v38 a square corner decodes, so `(C2R,WL)`
  folds with `opposites` as the sides; since #2331 a bare `form long wave` is
  `form_long_waves` with an unstated facing (its own line's beats aside, a
  bare wave states nothing else), its `Balance long wave (…, <role>
  face in)` fills the facing and the holds — also when the balance opens the
  next phrase, a fold that crosses a section (as a 0-beat centre wave's
  and a 0-beat wave of four's do, below), since the wave takes no beats — a
  balance whose other words that wave cannot carry (`Men balance
  long wave`, `… for all`) stays custom, and one that says `in center` makes
  the pair the centre wave (or, when that balance cannot be read into it,
  leaves the wave's line as text, decision sheet question 67), `form_a_long_wave`, as `form long wave in center`
  reads; when that balance names a role (`Men balance long wave in center`),
  that role forms the centre wave and balances it, maintainer ruling
  2026-11-24; when a slide follows the balance of a `form_short_waves` or
  `pass_the_ocean`, as in TCB #1206's `…; form wave of four` / `Balance wave
  of four (NR,WL)` / `Slide right, men slide two places (…)`, the wave keeps
  the balance line's holds but not the balance (codes that don't all decode are also
  the Rory O'More's note, dance 10052), and the balance and slide are
  the balanced Rory O'More they read as without the forming line, two-place
  slide included), diagonal chain /
  hey
  / right-&-left-through (→ `where: left/rightDiagonal`), same-role right & left
  through (variant kept as a note), weave-the-line `with <dancer>`, relationship
  N-suffix (`with/to neighbor N2`, in either word order; a right and left
  through has no dancer slot, so its `with neighbor N2` is kept as the note
  `with N2`, the bracket notes' spelling, since it is the only place the line
  names the neighbours it meets — 2026-12-02, agent's call), explicit dancer codes
  (M1/W1/M2/W2 →
  ones/twos single-dancer identities, and since taxonomy v39 M3/W3/M4/W4 →
  the threes'/fours' single dancers `threesRole1` … `foursRole2`), the same
  dancers named by role and couple number (since taxonomy v40: `Woman one` →
  `onesRole2`, `Man three` → `threesRole1`; a digit, `Woman 1`, stays
  custom), the third and fourth couples as groups (since v40: `Threes` →
  `threes`, `Fours` → `fours`), same-role neighbor subjects
  (`Same-role neighbor swing` → `who: sameRoles`; maintainer ruling that
  same-sex = same-role; `N2 same-role neighbor` has no ordinal token and stays
  custom), S-prefix shadow subjects (`S1`/`S-1 shadow` → `shadows`, `S-1` by
  maintainer ruling; `S2 shadow` → `secondShadows`; `S3`+ and `S-2`… stay
  custom), and `(A-B)` beat ranges. A line stating a different turn amount per
  role — `allemande left (M 1 & 1/2, W 2)` — stays custom: no move models it,
  and structuring would render the move's default amount. **Mad robin &
  butterfly whirl (#295, taxonomy v20):** both moves gained the params TCB
  states — `mad robin` a rotation `direction` plus the "around `<whom>`" target,
  `butterfly whirl` a `who` plus the same `direction` — so "Mad robin clockwise
  around neighbor N2" and "Partner butterfly whirl counterclockwise" now
  structure. Each recognizer requires BOTH stated facts, so a bare "mad robin" /
  "butterfly whirl" (ContraDB's own phrasing), or a butterfly whirl carrying an
  unmodeled rotation amount ("… counterclockwise 1 & 1/2"), still stays custom.
  Taxonomy v34 now stores an explicit `who: unspecified` for TCB mad robins,
  because their "around" pair is `whom`, not the in-front pair; legacy assumed
  figures are backfilled only when `who` was absent and then rebuilt in
  canonical/FTS indexes.
  **Directed promenade (#771):** TCB's `clockwise`/`counterclockwise`
  qualifiers now populate `promenade.direction` instead of causing the complete
  line to fall to `custom`. The shared parser accepts TCB's supported
  rotation-word forms; an unstated rotation keeps the taxonomy default.
  **Per-role roll-away annotations (#1192):** when CallersBox supplies exactly
  one complementary `W`/`M` roll assignment, the non-rolling role is stored
  in `roll_away.who`, the explicit relationship remains in `roll_away.whom`,
  and the synthesized role-action note is preserved. Ambiguous annotations
  remain note-only. Existing imported figures are repaired only when their
  CallersBox provenance and exact legacy shape prove the same interpretation;
  the source-scoped migration also rebuilds the derived indexes before marking
  the repair complete.
  **Roll away with a relationship (#1975, maintainer decision):** a
  relationship that is the line's only dancer set (`Neighbor Roll Away`,
  `Partners roll away`, `N2 neighbor roll away`, `roll away neighbors`) is
  `whom`, the pair the roll away is with; `who` is left to the taxonomy
  default and marked assumed. Before this it was `who`, which says the
  neighbors roll one another away. The shared reader and the ContraDB dialect
  (which claims `Neighbors roll away` first; ContraDB itself always writes
  both dancers) read it the same way, from one list of relationships
  (`roll_away_relationships.dart`). A role, a couple or everyone there still
  rolls (`Larks roll away`), and with a dancer on each side the first is `who`
  (`Ones roll away neighbors`). The #1192 annotation then states the roller,
  with any of those relationships, and clears the assumption. Caller's
  Companion's wording of that note (`Robins roll R, Larks step L`: one role
  rolls, the other steps) states the roller the same way (maintainer
  decision); any other note stays a note only, and `Rob roll L` is not read as
  the robins. A leading Caller's Box bracket that names a dancer set (`[Larks]
  Neighbor roll away`) states the roller too, so it is not assumed (this
  applies to any move whose `who` the bracket fills); one that names none
  (`[All four]`) leaves the line custom unless a note names the roller, and a
  bracket never overrules the roller a note names. Structured figures already
  stored keep their old `who`: the #1192 repair is unchanged and nothing
  re-reads them, so re-importing the same dance can differ from the stored
  copy. An import-gap custom that **Re-check unrecognized figures** re-reads gets
  the new reading. `rollaway` and `w/ half sashay` read too.
  **Roll away that stays put, and its direction (#2736, maintainer
  decisions; taxonomy v41):** the Caller's Box `(W roll R, M stay put)` and
  its three siblings (`M roll R, W stay put`, and both with `L`) read as
  `halfSashay: false` with the role that stays put as `who`, alongside the
  #1192 note; a `side-step`/`step aside` clause reads as before and stores no
  flag, so the roll away keeps the default half sashay. The Caller's Box is
  the one source read for the flag. ContraDB never yields `false`: the
  adapter drops a `half_sashay` of false (ContraDB defaults it to false and
  rarely sets it), and the dialect reads "with a half sashay" as the flag
  instead of a note. The shared reader takes a trailing `across`, `along` or
  `diagonally [across]` as `where` (it used to discard them), and the
  display's `, <who> stay put` clause as `halfSashay: false`; a stayer that is
  not the line's roller, or a line that also says "half sashay", is not read
  that way. A Caller's Box roll away imported before v41 from such a line
  (stored with no `who`, an assumed subject and the annotation only as a
  note, or with the stay-put role as a `who` the line named) is repaired once
  at startup, and on restoring a backup, to the same reading
  (`callersBoxRollAwayStayPutRepairDoneKey`; the maintainer's decision of
  2026-12-12 that stay-put dances import without a half sashay). Neither the
  reader nor the repair takes a bracketed `[W roll R, M stay put]`, role words
  such as `Ladies`/`Gents`, or a roll away with no partner or neighbour: none
  is in the issue's examples (the implementer's call).
  **Box circulate balance from beats (#1975, maintainer decision):** a box
  circulate that is a whole line gets `balance: true` in 8 beats and `balance:
  false` in 4 (explicitly, because the renderer shows a box circulate's
  balance when the flag is absent); other counts, and a balance the line
  states, are left alone. `withBeatImpliedBalance` applies it once the line's
  beats are settled, and only to a line with no top-level `;` that produced
  that one figure: a `;` line spreads its total over its clauses, or keeps it
  on one figure while a clause becomes a note, and neither says what the box
  circulate's own beats are. It runs in the Caller's Companion mapper, the
  Caller's Box per-line parse, the re-parse upgrade and free-text entry (a
  typed `(8) Box circulate`; applying it there too, so typing and importing
  agree, was my call, not a separate maintainer decision). It does not run in
  ContraDB import, whose rendering states the balance, nor for a Caller's Box
  compound parent or its children, nor for an inserted call shorthand. Fold 1
  never folds a balance line into a move that already has a balance, so a
  balance line before an 8-beat box circulate would now stay its own figure;
  that follows from the code, no such pair is in the beta tester's file, and
  the Caller's Box measurement above does not record the box circulates'
  beats. A 4-beat box circulate's explicit `false` does not stop the fold. A
  repetition is not told apart: `(8) Box circulate (twice)` gets a balance.
  **Square through balance (#1975):** a balance the line states is kept.
  Otherwise the beats decide it (decision 8 on #1975): a square through is
  balanced when its beats are at least twice its places plus 4, so square
  through 2 in 8 beats is, and square through 3 in 8 or 2 in 4 is not. A line
  that says `without hands` keeps no balance (#1971). `withBeatImpliedBalance`
  applies it under the same `;` and one-figure limits as the box circulate, in
  the Caller's Companion mapper, the Caller's Box adapter, the re-parse
  upgrade and free-text entry; running it in the last two, so typing and
  re-checking agree with importing, was the author's call. The rule applies
  to The Caller's Box too (decision 10), and the maintainer limited it there
  to a standalone line: a compound names the square through more than once
  (`(8) Interrupted square through 2:` with a balance child and a 4-beat
  square-through child), and inside one nothing changes, so the balance child
  still folds in. On a standalone line it replaces the pass-list decoder's
  `balance: false`, and it runs after the cross-line merge, only on a square
  through that no balance line folded into. So `(4) Partner balance` +
  `(12) Square through 4 (…)` still folds into one balanced square through of
  16 beats, as before. Caller's Companion states the balance in the line:
  `Partner R-hand balance, square through 2` and `Neighbor Right-hand balance
  and square through two` are one square through, `who` the pair that
  balances and `hand` its hand (maintainer decision). The count may be a digit
  or `two` to `four` (the author's range). A comma pass list after it gives
  `who2` when it agrees with that pair and hand, and is otherwise the note
  (maintainer decision); any other bracket is the note (the author's call), as
  is a trailing `, to <whom>` that names one dancer set; anything else keeps
  the line custom for this reader (the Caller's Companion mapper may then
  split it at its commas, see *Caller's Companion comma lines* below). The
  Caller's Box front end reads this wording
  (`_handBalanceSquareThrough`), next to the pass-list decoder it shares. A
  decoded comma list after a count says nothing about the balance, so unlike a
  Caller's Box `;` list it does not write `balance: false`; one with no count
  stands in for the count and does. Square throughs already
  structured in a collection keep their balance; an import-gap custom that
  **Re-check unrecognized figures** reads again gets the new reading.
  ContraDB HTML's source-rendered `on the left`/`on the right` promenade tail
  is likewise promoted from the existing figure note to `direction`, using the
  maintainer mapping `on the left` → `clockwise` and `on the right` →
  `counterclockwise`. Unrelated trailing text remains a note.
  **Grand right and left & flutterwheel (#295, NO taxonomy change):** both are
  compound shorthands, so neither becomes a move — `Grand right and left
  (<pass list>)` becomes a sequence titled `Grand right and left` of one
  `pull_by` per stated pass, or past four passes the flat run (see
  "Pass-list shorthands" above) and `flutterwheel` emits the
  `allemande` + `star promenade` children TCB itself writes, as one sequence
  titled with the block's name (see "Compound figures" above). A pass code the taxonomy cannot faithfully represent, any
  leftover prose, or a child that fails to structure all keep the line custom.
  **Balance a wave (#295, taxonomy v21):** see *Balance-a-wave lines* below.
  **Courtesy turn (taxonomy v23):** TCB writes a standalone courtesy turn on
  **115** of the 24,107-dance corpus's figure lines, and until v23 every one of
  them fell to `custom` — the taxonomy had no such move, and ContraDB models
  none (0 hits for "courtesy" repo-wide; it treats the courtesy turn as an
  unparameterized sub-component of `chain` / `right left through`). The
  recognizer reads
  `[<dancer>] courtesy turn [<dancer>] [clockwise|counterclockwise] [face <dancer>]`
  and fills only what the line states: the pairing (`who`), a stated rotation
  sense (`direction` — 10 lines, all `clockwise`), and the `, face N0/N2/N3`
  ending facing (13 lines), which is a **DANCER**, not one of the cardinals
  `swing.endFacing` uses. `whom` is never filled on import: no corpus line
  writes the two-dancer form. A TCB annotation (`(in center)`, `(continued)`,
  `[Ones and threes]`) is preserved verbatim as the figure's **note** by a
  front-end pre-recognizer, so a structured match loses nothing the `custom`
  fallback kept — the same mechanism `gate` uses (7 lines).
  *Whole-line contract, so the following all stay `custom` with no exclusion
  logic written:* a **chain** (or right-and-left-through / promenade) that also
  names its courtesy turn (30 lines — emitting a standalone `courtesy_turn`
  would double-count both the figure and its beats, and neither model has a slot
  for the qualifier); a **rotation amount**
  (`courtesy turn 3/4`, `… 2` — 6 lines; the move has no `travel` param);
  `without hands`; and every unmappable dancer (`phantom partner`,
  `next corner`, `bottom couple`; `P1`, `P2` and `P4 partner` map since
  taxonomy v24, #732, and `opposite neighbor` and `fives` since v41, #2907).
  An **"arky"** courtesy turn (7 lines) stays custom in the shared grammar, but
  `_tcbArky` reads it with the reversed roles as its note (above).
  A `;` compound's cardinal facing (`Ones courtesy turn; face
  down`) is the figure's note, and its facing toward a dancer (`Partner
  courtesy turn (in center); face N3`) the `endFacing` (see *Caller's Box
  facing and shape lines* below), so a **cardinal** ending facing stays out
  of the dancer-valued slot.
  *Secondary effect:* 13 dances' **compound parents** (`Modified ladies chain
  to partner:`, `Wheel chain to neighbor:`) now decompose, because their
  all-or-nothing child list was previously blocked by the unstructurable
  courtesy-turn tail.
  **Cast (taxonomy v40, #770):** the shared reader takes
  `[<dancer>] cast [off [n] | up | down | back [<shoulder>] | <shoulder>]
  [<n> place(s)] [around <dancer>] [to <destination> | to <dancer>]`, where a
  shoulder is `right`/`clockwise` or `left`/`counterclockwise`, `off` is down
  one place unless a count follows, and `to <dancer>` (`to P2`) becomes a
  note. It also reads the display's own wording ("cast back right 2 places
  around twos to partner's place"). The front end's `_tcbCast` adds TCB's
  `(cw)`/`(ccw)` annotation on a cast (its shoulder) and `(past twos;
  threes)`: when every item (split on `;` or `and`) is a dancer or a number
  of couples (`top two couples`), the count fills `places` and the list is
  kept as a note; otherwise the line stays `custom`. A trailing `, inverting
  lines` is kept as the note. **Only the adapter**
  then assumes a shoulder for a role's cast that states none (role2s right,
  role1s left; `CallersBoxAdapter._assumeCastShoulders`, the maintainer's
  ruling). A re-check of stored lines, a Caller's Companion import and
  free-text entry leave it unstated, so on those lines a re-check of an older
  import differs from a fresh one. *(Later, v41: a shoulder with no `back`,
  no count, no `around` and no destination, `Men cast counterclockwise`, is
  a cast of 0 places, a loop; `back` keeps places unstated. See "Caller's
  Box loops" below.)* A bare `Hand cast` is the `hand_cast` alias of `gate`. Over
  the 1,563 public dances whose figures mention a cast, the `custom` cast
  lines fell from 2,060 to 443 (469 before the v40 `threes`/`fours` and
  role-number dancers). See the v40 entry in
  [figure-taxonomy.md](figure-taxonomy.md#taxonomy-version-history) for what
  stays custom and why.
  *Secondary effect:* a `;` line whose only unstructurable clause was a cast
  now splits (`Partner lead down; cast up to place`), and a compound parent
  whose children include casts can now decompose (`Butterfly double figure
  eight 1/2:` in dances 7867 and 7868, a sequence titled with the parent's
  name). Dance 19800's two-beat `Women cast back || Men go forward` still
  folds into the following meltdown swing; the fold now recognizes the
  structured cast-back side (a cast up or down is not the setup).
  **Walk forward (#733, NO taxonomy change):** TCB writes `walk forward` on 879
  figure lines; it is three families, none of which needs a move. A bare
  `[<dancer>] walk forward` clause is read TOGETHER with the clause that follows
  it, since it states the inbound travel to a formation the next clause names:
  `[<dancer>] walk forward; form long wave in center` emits **only**
  `form_a_long_wave` with the walk clause's dancer transferred onto `who`
  (the move's `in` defaults to true and its rendered line already says "dance in
  to a long wave in the center", so a separate travel figure would state the
  travel twice), and `walk forward; form wave of four with <dancer>` emits
  `pass_through()` + the `form_short_waves` figure that already parsed. A
  directed `walk forward to <dancer>` is itself a `pass_through` — the `to
  <dancer>` names the DESTINATION you arrive at after passing your current
  neighbour, the standard contra progression — with the destination preserved
  verbatim as the figure's **note** (`to n2`), the same shape `chain` uses for
  its `to <dancer>` target, so `to n0` / `to n1` / `to shadow` stay
  distinguishable from the ordinary progression target. `where` and `shoulder` are
  never written: both are `pass_through`'s own taxonomy defaults, and stating
  them would assert a direction and a shoulder the source did not.
  *A stated subject* on either pass-through reading (`Women walk forward to
  N2`, `Men walk forward; form wave of four with shadow`) is the pass
  through's note (`role2s to n2`, `role1s walk forward`), in the source's own
  words, never its `who`: The Caller's Box uses it too unevenly to say who
  passes whom (the maintainer's ruling, 2026-11-26). Before that ruling such a
  line stayed custom. The shared parser reads it, so typed free text does too;
  in the dance editor a typed one then asks for `who`, as any new pass does.
  *Stays custom:* a genuinely bare `walk forward` (nothing anchors an
  interpretation); every travel qualifier the mapping cannot carry
  (`one step`, `slowly (step; step)`, `until right shoulders are adjacent`,
  `towards partner`, `(out of the set)`); non-dancer or qualified destinations
  (`to center`, `to next star`, `to second person`, `to shadow S1`); and
  **every diagonal** (`walk forward on left/right diagonal [(optional spin)]`),
  because `form_a_long_wave` has no `where` at all and on the short-wave side the
  source states the direction of TRAVEL rather than the wave's orientation —
  the recognizer already declines TCB's explicit `form diagonal wave of four`
  for the same reason, and `(optional spin)` has no slot either.
  *Secondary effect:* a newly-structured wave lets the existing trailing
  balance-wave fold (#577) claim the `Balance wave …` line after it, which it
  could not while the walk line was custom — 4 dances change which figure that
  balance attaches to (see "Balance-a-wave lines" below). Beat totals are
  unaffected.
  **The general `;`-run consume (#843 Parts B and C, NO taxonomy change):** TCB
  writes handedness and dancer identity in a `;`-separated run of
  `<people-code><R|L>` cells — `(NR)`, `(NR;PL)`, `(SR;NL)`. Four decoders
  already consumed it for the moves that LOWER it onto a bespoke structure (the
  hey's pass/ricochet slots, grand-right-and-left's one figure per pass, square
  through's pass list, the balance-a-wave annotation). Everywhere else
  `_stripAnnotations` dropped it and the taxonomy filled a default — which on
  **116** corpus figures was the OPPOSITE of what the source said.
  `_decodeSideRunAnnotation` closes that, consuming **2,504** previously-dropped runs
  (`pass_through` 2,136, `square_through` 159, `cross_trails` 98,
  `pass_through + turn_alone` 88, plus a short tail across seven more keys).
  It runs LAST, so no existing decoder loses a line.
  *The slot is found by `ParamKind`, not by name.* Many of the moves with
  a side slot name it `shoulder`, `centerHand` or `whomHand`, so the name check
  #870 used would miss them.
  *Values are written even when they equal the default* (owner ruling): the
  decode either fires or it does not, and storing what the source SAID rather
  than what we assumed means the value survives a future change of default. This
  is byte-identical at both identity layers, so the 2,388 same-value cases raise
  no #686 "Variation?" prompt; the 116 inverse cases do, correctly.
  *Dancer identity* fills `who`/`who2` where declared — odd 1-based positions
  name `who`, even name `who2`. `pass_through` declared no `who` until
  taxonomy v40, so its dancer code was dropped then (preserving it as a note
  was left open). Since v40, when pass by and pass through became one figure,
  the maintainer's direction is that The Caller's Box's dancer code on a pass
  through is imported as its `who`: `Pass through along (NR)` is neighbors
  passing right shoulders. That is ~2,048 figures across 1,773 dances, as
  measured when the code was first dropped. A dance imported before keeps its
  unstated `who`; re-importing it offers each such pass through as a
  variation, because the new import states a dancer the stored figure does
  not.
  *Declines (→ the ordinary annotation-stripped reading):* any unmapped people
  code (`Ph`, `SRN`, `C4`+, out-of-range neighbours/shadows, `TB` in a dance
  that states no formation; `O` reads as the opposite neighbors since taxonomy
  v41, #2907); a run
  whose sides do not alternate by position parity; a run stating more passes
  than the move models — a `square_through` cell count that disagrees with
  `places` (which is #799's ruling, and this decoder must not undo it by the
  side door), a `cross_trails` run past two cells, or any multi-cell run on a
  single-pass move; and a non-periodic `square_through` 4-list. A run
  CONTRADICTING a prose-stated side falls through with the PROSE value intact
  rather than declining to custom — forcing custom would regress a line that
  structures today.

  **Hey starts (#1975):** besides `half hey, ladies start by the right`, the
  shared `_heyStartBy` reads Caller's Companion's `Half Hey, Robins start right
  shoulder(s)` (or `starts`) into `pass1`, `shoulder` and `length`; this
  wording must state a length, since the half-hey default could contradict the
  line's beats. Lengths are half (`1/2`)
  and full, plus `1/4` → `lessThanHalf` and `3/4` → `betweenHalfAndFull`, as the
  TCB pass-list decoder maps them. A leading `left/right diagonal` is `where`.
  A trailing `<role> ricochet` sets a ricochet flag only on a half hey started
  by a role: the flags count the same-role passes through the centre, so the
  starting role's is `rico1` and the other role's `rico2` (maintainer
  decision); any other ricochet keeps the line custom. A bracketed pass list,
  which this reader does not decode, is the note.

  **Caller's Companion dancer names (#1975):** `_takeDancer` (and
  `_takeLeadingDancer`) read `new neighbor(s)` as `nextNeighbors` and a
  singular `corner` as `firstCorners`, with `1st`/`first`, `2nd`/`second` and
  `3rd`/`third` corner(s) naming each one. They do so for every source, not
  only Caller's Companion: the maintainer ruled (2026-10-29) that a first
  corner is the same in contra and squares, so a square's `Allemande left your
  corner` from The Caller's Box reads the same way. `resolveDancerSetPhrase`
  shares the reader, so a Caller's Box `[with corner]` bracket on a
  balance-the-wave line now keeps a note, `with corner`, as `[with partner]`
  keeps `with partner` (the source's words since the pre-release audit,
  finding C-07; the dancer-set token before), where it was dropped before. The bare
  `Corner` and the `1st`/`2nd` ordinal readings are the maintainer's decisions
  (#1975; the ordinals and the scope on 2026-10-29); `3rd`/`third` is the
  author's extension of them. A bare plural (`allemande left the corners`,
  ContraDB's contra-corners text) may mean both corners in turn, so it is not
  read. Since taxonomy v38 a numbered corner is read like TCB's C1–C3
  (maintainer decision): `_foldDancerNumbers` turns `Corner 1`, `2` and `3`
  into the first corners, the opposites and the third corners, even though the
  tester's own `Corner 3 (next to you)` disagrees, and still marks any other
  number after a corner word, so `Corner 5 swing` stays custom rather than
  reading the number as an amount. `third`/`3rd corner` is the third corners,
  and `opposite(s)` is the opposites unless the next word is role, side,
  direction, way or hand (`opposite role pull by L` stays text; today that
  word is never read, so the line would stay text anyway, and the check is a
  safeguard). These are context-dependent two-word names, so they live in the
  reader rather than in `dancerWords`.

  **Bare sides and `R&L` (#1975):** the maintainer decided on #1975 that a
  bare `L`/`R` straight after a move is its direction, hand or shoulder, that
  one inside a position note is not, that `alle` is the allemande, and that
  Caller's Companion's `R&L` is right and left through. `_normalize` spells a
  bare `l`/`r` as `left`/`right` only straight after `circle`, `pull by`,
  `pass`, `pass by` (#2591), `slide`, `slice` or `allemande`: `Circle L`, `Larks pull by L`,
  `Slice L`, `Larks pass R shoulder`, `Neighbor alle R 1.5`. That closed list
  is the author's reading of the maintainer's examples: the other words they
  listed (`loop R`, `cross R`, `step R`) name no move the parser reads with a
  side, so spelling them changed no figure, and they were left out. The
  ContraDB dialect's zig-zag reader takes `Zig L, Zag R` itself, and its pass
  by reader takes `pass by L` (#2591, below). Anywhere else
  a lone letter stays as written, so a position note such as `(Rob R, Lar L)`
  or `Balance the Wave (R, L)` is not read as directions. `R&L thru` reads as
  `R&L` does, and so, by the author's call, does a spaced `R & L`. `Grand
  R&L` stays text: the line reads as `grand` followed by a right and left
  through, and the leftover word keeps it custom. `pass by L` was not read
  either until #2591, when the shared grammar learned `pass by` with a side:
  it is now the left shoulder, in the shared grammar and the ContraDB
  dialect's pass by reader alike. A bare side (one with no `shoulder` word
  after it) counts only when nothing but a direction follows it: in the
  shared grammar, a direction as the display words it (`across`, `along`,
  `facing in`, `on right diagonal`, …); in the ContraDB reader, `across` or
  `along` only. So `neighbors pass by L in front`, `ones pass by left hand`
  and `ones pass by left of center` stay text, since the side cannot be told
  from the words after it. The ContraDB reader used to keep such a line as a pass
  by with the default shoulder and the rest as a note. A side stated as a
  shoulder (`ones pass by [the] left shoulder in front`) is read as one, and
  the ContraDB reader keeps what follows as a note, as it always has for its
  `<side> shoulders` phrase; the shared grammar keeps that line as text. When
  the ContraDB pass by or trade by reader reads no shoulder, a side named
  straight after the move (`neighbors pass by along left`, `… on the left`,
  `… left-hand`) keeps the line as text rather than as the default right
  shoulder beside that note. Leftover words that name no side there stay a
  note (`neighbors pass by twice`, and `neighbors pass by then right hand
  balance`, whose side belongs to the next movement). In the pass by reader a
  display direction that ends the line (`on left diagonal`) is read as `where`
  first; the trade by reader reads none, so `ladles trade by on left diagonal`
  stays text, as does `ladles trade by L`, a lone letter it does not read.
  (A ContraDB import then reads `ladles trade by L` as ECD's change of places
  by the left hand, a figure borrowed into its contra dance, ADR-010 §4.4.)

  **Caller's Companion comma lines (#1975):** a body line that names several
  figures separated by commas is split into them
  (`splitCallersCompanionCommaLine`), in the Caller's Companion mapper only. It
  is tried when the line did not read whole, or read with a note holding the
  line's last piece (`noteSwallowsPieces`): `Larks pull by Left, Partner pull
  by Right, Robins allemande Left 1.0` read as a pull by noting the rest. The
  maintainer's decisions on #1975 (decision 9 and the comment of 2026-10-30):
  - **Beats:** every figure but the last keeps its default beats and the last
    takes the rest (a figure whose default is 0 beats takes none, below), so
    `(8) Slide Left, Circle Left 3/4` is 2 + 6. When
    nothing is left for the last, the line stays text rather than becoming
    figures danced at the same time: `(8) Larks allemande Left 1.5, Robins
    Orbit CW 0.5`. The rule can leave the last figure an odd count: `(16)
    Square through 3 without hands (NR, PL, NR), Partner balance and swing`
    gives the circular hey its 8 and the balance and swing 8, where the
    taxonomy's balanced swing is 16.
  - **A roll away or give and take** after another figure modifies it: the two
    become a `modifier` container sharing their beats (`Circle Left 3/4,
    Partner Roll Away with half sashay`). No other move does.
  - **A balance before a move that carries one** folds into it: `Partner
    R-hand balance, box the gnat` is one box the gnat with its balance, `who`
    the pair that balances and `hand` its hand.
  - **A last piece that says where the dancers end up** fills the figure's end
    facing when it has one and the value fits (`Partner swing, face down` is a
    swing ending facing down; `face N2` after a courtesy turn), and is
    otherwise the figure's note (`Circle Left 1.0, face New Neighbors`).

  The rest is the author's:
  - The pieces are grouped from the left, longest run first, so `Ring balance,
    spin to the right` stays one petronella. A run of several pieces must read
    with no note, and a single piece is read as free-text entry reads it, so a
    note holding another move's name or an unread amount (`Balance and
    California Twirl`, `Right-hand star 7/8`) does not count as a figure.
  - The balance fold uses The Caller's Box's move list (`balanceFoldMoves`) but
    not its subject rule, which needs the balance and the move to name the
    same dancers: here the move takes the pair the balance names when it names
    none itself, a balance that names no pair (a bare `Balance` reads as
    everyone) leaves the move's own, and a move that names other dancers, or
    cannot hold the pair (a Rory O'More's `who` takes no relationship), keeps
    the balance as its own figure. A petronella never takes the balance's
    pair, since its balance is the ring's: a pair's balance folds only into a
    petronella that already names that pair (its `who`, contra v41), and a
    bare balance or a ring balance only into one the whole ring dances (not
    two-person, `who` everyone), as Fold 1 has it. A hand the move has no slot for (a
    swing) is kept as the figure's note (`left hand`), as Fold 1 keeps it
    (`balanceHandNote`, #2810).
  - A figure's default is its taxonomy beats for the params it has, so a
    balanced swing counts 16; a folded balance counts at least the balance's
    and the move's defaults added up, as Fold 1 adds its two lines' beats
    (the taxonomy gives a balanced box the gnat only its own 4). A compound
    prefix with one group per figure (`(4,4)`) gives each its group, as #560
    does for a clean split, and a line with no beats leaves them unset.
  - A figure whose default is 0 beats takes none, and the last figure that
    takes beats takes the rest. The maintainer decided this for form short
    waves without its balance (a zero-count figure, see below), so `(8) Circle
    Left 3/4, make short waves` is the circle in 8 and a 0-beat form short
    waves; that every 0-beat default (`form_long_waves`) counts the same is the
    author's call.
  - A place to end is a last piece opening with `face`, `facing`, `end` or `to`,
    scrubbed like the rest of the line, so `form ring` after a figure still
    keeps the line text. Any other piece that reads as nothing keeps the whole
    line text, and a line of more than six pieces is not tried.
  - Free-text entry and **Re-check unrecognized figures** do not split at commas.

  The shared balance reader also reads the hand Caller's Companion writes
  before it (`R-hand balance`, `Right hand balance`, `RH-balance`).

  **Rory O'More, box circulate and short waves (#1975):** the maintainer's
  decisions 2 and 11 on #1975 and the comment of 2026-10-30:
  - `Balance wave and slide to the right` is one Rory O'More with its balance
    and the slide, and `Balance long wave and slide` the same, with the long
    wave as the note. A line that names a role sliding (`Balance wave and
    Larks slide to the right`) stays text.
  - `Wave balance, circulate` is one box circulate with its balance, and so is
    `Wave balance, box circulate`. `Wave balance, Circulate 8 (Robins L-sh
    circulate, Larks R-sh circulate around the set)` is not a box circulate
    and stays text.
  - `make short waves`, `make short wave` and `make wave of 4` are form short
    waves.
  - Form short waves without a balance is a zero-count figure: taxonomy v38
    gives its beats a `paramBeats` rule, 4 with the balance and 0 without, and
    its default stays no balance. A stored form short waves that states no
    beats therefore counts 0 rather than 4.

  The rest is the author's:
  - The shared recognizer reads the Rory O'More (`_balanceAndSlide`) and the
    short waves (`_formShortWaves`), so imports and typed figures agree.
    `Balance wave of 4 and slide` reads as the Rory O'More too (decision 11
    itself names `Balance and slide`). Requiring the side, so that a bare
    `Balance and slide` stays a balance noting `and slide`, is the author's
    call (#2088), not the maintainer's: the Rory O'More's `slide` defaults to
    `right` and would invent a direction the line never gave. Anything after the side keeps the line
    text, as the role-named slide does. Free-text entry,
    which demotes a note naming another move, leaves the long-wave line text.
  - `make a short wave`, `make a wave of four` and `form wave of 4` read as
    form short waves, the same wordings with an article or the digit. A bare
    `make a wave` names no kind of wave, and a diagonal one names an axis the
    decision did not cover, so neither is read.
  - The box circulate is a Caller's Box front-end reader on the raw line
    (`_waveBalanceCirculate`), because only there can it see the bracket: the
    whole line must be the balance then the circulate, so `Box circulate,
    balance the wave` is not read, and `Balance the wave, circulate` reads the
    same as `Wave balance`. A bracket must say who crosses, as `_circulate`
    reads The Caller's Box's definition: `(Larks cross)` gives `who` and
    `(Larks cross, Robins loop R)` also `hand`. The bracket leaves no note
    since #2089 (below). Any other bracket keeps the line text, so the
    around-the-set line stays text however its count is written.
  - `goodBeats` is `[0, 4, 8]`: The Caller's Box folds `(4) Form a wave` and
    `(4) Balance the wave` into one balanced form short waves of 8, which keeps
    raising no `atypical_beats` warning.

  **Box circulate brackets and a balance after it (#2089):** the maintainer's
  decisions on #2089:
  - `Box circulate (Larks cross)` and a bare `Circulate (Robins cross, Larks
    loop L)` are a box circulate whose bracket gives `who` and `hand`, as after
    `Wave balance,` (`_circulateCrossBracket`, through the same bracket reader).
    No balance is stated, so the line's beats decide it, by the rule above
    from #1975.
  - A bracket read whole leaves no note, here and after `Wave balance,`: the box
    circulate's display already says who crosses and who loops. A note would
    also lose the line to ContraDB's reader, which keeps the bracket as its
    note and leaves `who` at its default; the two readings would tie on
    unexplained text, and precedence gives a tie to ContraDB.
  - Any other bracket reads as before: a box circulate noting it, or, after a
    bare `Circulate`, text.
  - `Box circulate, balance the wave` stays text. A box circulate's balance
    can only come first, and a line's 8 beats would turn it on. The fan-out
    has no reading for a box circulate whose note holds a balance, at its
    start or after a comma, `;`, dash, `and` or `then`
    (`_balanceAfterCirculate`), for imports and typed figures alike.

  **Caller's Box `Circulate:` and a trailing bracket (#2160):** this is the
  Caller's Box colon form (`_circulate`), not the Caller's Companion forms
  above. `Circulate: Women cross, men loop right [with N2]` is a box circulate
  with `who` and `hand`, so the preceding balance folds into it as it does
  without the bracket. The bracket must be the one `[…]` that ends the line and
  must say `with` or `around` and a dancer the strict resolver accepts
  (`[with N2]`, `[with shadow]`, `[around N2]`). `[with phantom]`, any other
  head, a second bracket, text after the bracket and the non-inverse or
  malformed definitions that decline without a bracket all stay text. The
  figure's note is then the bracket's text in the source's words (`with N2`;
  `with nextNeighbors` until the pre-release audit, finding C-07, where the
  maintainer ruled for the source's words because a note shows a dancer-set
  token raw) and not the definition, which `who` and `hand` already carry; a line with no
  bracket keeps the definition as its note, as before. Either note goes on with
  who the preceding balance holds hands with (Fold 1 below). (#2160 suggested keeping
  the raw bracket in the note; this reading does not.)

  The author's calls:
  - The rule covers any balance written after it (`balance the ring`,
    `Neighbor balance`), one after a bracket, and one later in the note (`Box
    circulate to a wave, balance the wave`), but not a note that says there
    is none (`no balance`, `without balance`) or that the box circulate's own
    balance is there (`with balance`, a `balance first` that ends its clause;
    `balance first corners` is a balance after it). A box circulate whose
    note says there is no balance is given `balance: false`
    (`_noBalanceWhereStated`), because an absent flag renders as a balance and
    a line's 8 beats would turn it on. Free-text entry still keeps `balance
    first` as text, as it keeps any note that opens with a move's name.
  - Without the fan-out's reading, a Caller's Companion import splits the line
    at the comma when the balance reads alone, as any comma line: `(8) Box
    circulate, balance the ring` is a box circulate in 4 then a ring balance in
    4, in the order written. `balance the wave` does not read alone, so that
    line stays text.
  - The rule covers only the box circulate. A square through, the other move
    whose balance its beats give, already keeps `Square through 2, balance the
    wave` text.

  **Star promenade centre (#843, taxonomy v26; params since v41, #2789):** TCB writes the
  centre in a trailing parenthetical — `Neighbor star promenade 1/2 (WR)` — on
  **all 626** of the corpus lines that import as `star_promenade` (measured
  against `c9a0185f`). It does **not** qualify `who`: `(WR)` says *the women
  have right hands in the centre*, while `who` names the dancer you PICK UP on
  the side. Both facts appear in one figure in TCB's own flutterwheel
  decomposition (`(4) Women allemande right 1/2` + `(4) Neighbor star promenade
  1/2 (WR)`), so they cannot share a slot — which is why taxonomy v26 removed
  the `hand` param rather than re-pointing it.
  Since taxonomy v41 the first annotation that is one mapped cell fills the
  figure's own `center` and `centerHand` params (`(WR)` → `center: role2s,
  centerHand: right`), via the same annotation-preserving pre-recognizer
  mechanism `gate` and `courtesy_turn` use; from v26 to v40 it became the
  **note** `role2s by the right in the center`, which a one-time pass
  (`starPromenadeCenterNoteMigrationDoneKey`) moves into the params. Either way
  it stores **canonical tokens**, so it renders under the active dialect
  ("robins…", "follows…") instead of freezing the source's gendered `W`
  forever. `who` is never written or overwritten from the annotation. A cell
  whose hand contradicts a hand the line's words state, and a second cell, stay
  in the note as that phrase.
  *Stays verbatim (never approximated):* an unmapped people code (1 corpus line
  when measured, a `c` square-corner prefix; `C1`–`C3` map since v38), a
  multi-cell `;` run (a star promenade has one
  centre, so a run states something this phrasing cannot express), and any
  annotation with no `R`/`L` tail. *Secondary effect:* other annotations on
  these lines — `(hand-in-hand with neighbor)`, `[with N1]` — were previously
  dropped outright and are now kept as the note.
  Prefix mix across the 626: `m` 358 → `role1s`, `w` 265 → `role2s`, `n`/`n1` 2
  → `neighbors`, 1 unmapped. **Zero** lines state a prose hand, so the visible
  change at v26 was the removal of a DEFAULTED "right" that used to render on
  every one of these figures. A prose hand (`star promenade right 1/2`) fills
  `centerHand` since v41; from v26 to v40 it was read and discarded.
  **Out (→ custom):** promenade
  CW/CCW around the major set when the line cannot be recognized, non-duple
  formations, and
  anything with leftover prose. Coverage improves iteratively — measured against
  the full corpus (design target ≥80% of lines structured over time). (`||`
  simultaneity is no longer in this list — see "Simultaneous-action fan-out
  (`meanwhile`)" above; where a side reads, it fans into a `meanwhile` container
  one layer above this per-move recognizer, #591.)

#### English Country Dance lines (ADR-006 W6)

A line of an ECD dance is read by its own grammar, `ecd_figure_parser.dart`
(`parseEcdFigureLine`, `recognizeEcdLine`), not by the contra front-ends
above: read through them, an English line became a contra move with a value
the line never stated. Only a line this grammar leaves unread is read again by
the contra grammar, and kept as contra's figures when the whole line reads and
none is shadowed in an English dance (ADR-010 §4.4, `readBorrowedFigures`);
that is the one way new entry creates an unprefixed move in an
ECD dance, a figure borrowed from contra. It is used
by free-text entry when the dance's taxonomy is ECD's
(`shippedTaxonomies.forForm(DanceForm.ecd)`), by a Caller's Companion dance
whose Type is English (or every dance, squares included, of a `.USR` file the person
says holds English dances), and by **Re-check unrecognized figures** for an
ECD dance.

- **Same contract.** A line not read in full is a custom `importGap` figure
  with its scrubbed text; nothing throws; every structured leaf this parser
  produces is validated against `ecdTaxonomy` alone, with no contra under it
  (a borrowed contra reading is the contra grammar's, taken whole or not at
  all).
- **Store what the words say** (ADR-006 §5.3). An unstated value is not
  stored, so it reads as `unspecified` (`who` included). The one exception is
  ADR-006's own: a forward and back with no distance is a double. A
  bracketed aside (`(on the side)`) is the figure's note.
- **Steps.** One to four steps joined by `and`, `then` or a comma make one
  `sequence` (§5.4), its span the line's count (or, with none, the sum of its
  steps' usual beats); the steps carry no timing of their own (§5.5). So do
  sentences and `;` clauses (`Partners set. Turn single right.`, `star right;
  circle left`): each is read on its own, a sentence's own sequence is opened
  into the line's, and a sentence takes no subject from the one before it
  (implementer's call: the words do not say whose it is). A sentence that
  opens with `while` or `as` and holds no comma is the other side of the
  sentence before it. A stop after an abbreviation the grammar reads (`fig.`,
  `R.`, `ptr.`) ends a sentence only before a capital, so `half fig. 8` is one
  figure. When the sentences do not each read, the line is read again with
  its stops ignored, as it was before stops ended sentences, so no line that
  read then stops reading (`partners set. Then turn single`, `1s turn R.
  Hand`). A `;` line read whole here (Re-check unrecognized figures, a Caller's
  Companion line) is one sequence, where the CSV import and the editor, which
  split at `;` first, make a figure of each clause. A `:` is not read (the maintainer agreed, 10 December 2026): callers write it after a
  heading or a name (`Chorus: circle left`), so splitting there
  would add a figure the line names rather than dances. `as` or `while` makes
  a `meanwhile`, of up to six sides (`2s cast up as 1s lead down as 3s set`);
  a line that opens with `as`/`while` (`As 1s cast, 2s lead up`) has its first
  side end at the first comma. `, bending the line` makes a `modifier`. A
  subject on the first step is each later step's too ("1st corners set and
  turn single", §8.1), unless a later step names other dancers, which leaves
  whose the rest are unclear, so none is given. A ring movement (circle,
  star, chain, rights and lefts, the heys, poussette, spiral) never takes it: "1s set
  and circle left" does not say the 1s circle alone. `and back` after a star is a
  star back to place (§8.1), and after a chain a chain back to place, as a
  chain crosses back as a star turns back (the maintainer, 10 December 2026);
  after a lead, whose `where` holds `back`, it is a second lead with `where =
  back` (`lead down the middle and back`); after a balance forward it is the
  balance's own return, so `balance forward and back` is one balance with
  `where = forward` (the maintainer, same day); after a forward and back or a
  galop it is that movement's `goBack`.
- **Words the display writes before a figure** (#2995). A step may open with
  an article, `a circular hey`, `a slow circular hey`, `a mad robin`, or, after
  its subject, with `dance`, then an optional article: `ones dance a circular
  hey`, `ones dance slow rights and lefts`, `ones dance 3 changes of a
  circular hey`. The article is read only before the figures a modifier words
  "with a" (`ecdArticledFigures`, which the renderer's modifier wording also
  reads, so one list serves both), by the verb's rule, so each alias reads
  (`a square hey`). The maintainer ruled that this is the list to honour, in
  the #2995 triage, 13 December 2026; the alternative, an article before any
  verb, was rejected, since `a set` and `a cross` would read. `dance` is read
  after a subject, before any movement (`ones dance circle left` reads as
  `ones circle left`), though the display writes it only before a circular
  hey, rights and lefts, grand chain and right and left through. Both are
  read at any step of a sequence (`partner set and a circular hey`), not only
  the line's first. `a set`, `a rights and lefts`, `ones a circular hey` and
  `dance a circular hey` stay custom. A contra dance borrows these readings
  as it does any other of this grammar (ADR-010 §4.4). A modifier child's
  "with a mad robin" is not read back (ADR-006 §5.6).
  - **Still text.** A circular hey that names whom (`ones dance a circular
    hey, partner pass left shoulder`) stays custom: the tail would read as a
    second step, a pass through. The tails the display writes for a right and
    left through (`, with hands`, `, courtesy turning partners`), a grand
    chain and rights and lefts (`, starting with partners`) are not read
    either, nor is `ones role1` for a single dancer or an Oxford comma in a
    subject. They were not read before.
- **Not guessed.** A bare `hey` (no number of dancers), a turn with no hand,
  `up` or `down` without a distance (`robin up`), and a bare side after
  `cross` (hand or shoulder?) stay custom. So does a word the movement has no
  place for: dancers named both before and after a turn (`1s turn 2s`), a
  preposition other than the one the movement shows its partner dancers with
  (`cast around 2s` reads, `cast to 2s` does not), `to the right` as a
  hand or a cast's shoulder (it is a way to travel: `circle to the left`
  reads), a cast's shoulder beside `up` or `down`, a bare `improper`
  (`ending improper` reads), and a subject before a poussette, whose `who` is
  the dancers who push (`half poussette, 2s push` reads; "all" adds nothing).
- **Callers' shorthand** (a beta tester's Caller's Companion library of English
  dances; the maintainer asked that free text learn these wordings). `P`/`Ps`
  and `N`/`Ns` are partners and neighbors, as in the contra grammar. `trade` is
  `change` (`First corners trade by right` reads as `change by the L` does, a
  `hand`). `pass X by L` is `pass_through` with that `shoulder`; a stated hand
  (`pass by the right hand`) is not read, and `pass right shoulder` before
  another movement is still that movement's shoulder. A leading `all`/
  `everyone` before other dancers, or `all` after them (`Partners all 2-hand
  turn`), adds no one (`everyone` is never stored beside another selector), and
  a couple's `partner` (`Ones Partner Set`) is the couple itself, so `who` is
  `["ones"]` (a couple naming `Neighbor` stays custom). `set right and left` /
  `set L & R` is the side set to first, to both sides; `set left`, `set to the
  left` and `set left only` are that side only (`bothSides: false`, ECD v2,
  #2850). `go forward and back` is `forward and
  back`. `go below` after a cross is a cast down one place, and the cross
  before it is a change of places by the right, or by the side the cross
  states (`cross by left`): `1s cross and go below` is that trade, then that
  cast (the maintainer, 26 November 2026); when the line's asides name one
  side (`(take left hands)`), that is the side, and asides naming both, or
  one the cross contradicts, keep the cross (implementer's call). `go outside
  below` and `go below the twos who move up` (`the Twos 2 moving up`) are
  read as `go below`, with the words after `go` kept verbatim as the note. A couple passing its own partner by a side (`Ones pass P by R`) is a
  change of places by that side (the maintainer, same day); with no couple,
  `pass P by R` is still a pass through. A detail the movement has no
  parameter for is the figure's note: `forward` on a turn single and who follows a
  cast (`cast partner follow`, `followed by partner`). In rights and lefts
  and a circular hey, a note that is only a list of passes (`(PR, NL, PR,
  NL)`, partner right then neighbor left; commas or semicolons) sets `whom`
  and the first `hand` (rights and lefts) or `shoulder` (circular hey) and is
  dropped, when there are two or more passes, they alternate dancers and
  sides, and their number matches an explicitly stated count of changes.
  Without that count, or when it differs, the whole pass list stays as the
  figure's note: `Circular hey (PR, NL, PR)` must not lose the third pass or
  acquire an inferred count. The passes may be one part of
  a note with other asides, which stay; any other note stays whole
  (implementer's call).
  `lefts and rights` is rights and lefts by the left. `cross by <side>` sets
  a cross's side. `trade by right`, and `trade by right shoulder`, store `hand = right`:
  change places' `hand` names the side the dancers pass by, not a hand they
  give (the maintainer, 26 November 2026). Implementer's calls, not the
  maintainer's: (1)
  `pass P by L` is `pass_through`, not `cross` (which ADR-006 §7.5 calls
  roughly the union of pass through and pass by): `cross` would state a
  crossing the words do not. (2) `go below` is a cast rather than a `lead
  down`, which travels down the middle, and is read only after a cross: after
  a lead down or a cast it would add a cast the words do not dance, so such a
  line stays as text. (3) A couple's partner is absorbed
  rather than stored as `set`'s `whom`, which ADR-006 §7.1 keeps for setting to
  someone other than each other. `Ones cross and go outside below the twos
  while the twos WAIT` says more of what the twos do and stays custom, as do
  lines joining figures with a count (`X (4) Y`) when the grammar reads them
  whole (the Caller's Companion importer splits them first).
- **Cast** reads the shape ADR-006 §9.4 gives it: `up`, `down`, a bare
  `left`/`right` (the shoulder turned over) or `clockwise` (right) /
  `counterclockwise` (left) is its `direction`; no shoulder is assumed from
  the dancers' role (`robins cast back` states none); and `back`
  states nothing (`cast back left` is `left`), so a displayed cast reads
  back in. `N places` is its `places`, and `to the bottom`/`to top` its
  `destination`; a lead holds the same words as its `custom` destination, and any
  other movement still reads `to top` as dancers (`set to top`). `cast off` is
  down one place unless the line states a count (`cast off two places`) or where
  it ends (`cast off to the bottom`). A bare `cast around`, with no dancers, has
  no parameter to hold it and stays custom.
  `hand cast` is a gate, stored under its own alias `ecd_hand_cast`.
- **More shorthand** (wordings found when measuring the grammar against a
  large set of English dance instructions; the maintainer's go-ahead of 10
  December 2026 to fix the parser before revising the taxonomy). `M`/`W` are
  role1s/role2s, and `M1`, `W2`, `1M` one couple's (`onesRole1`, `twosRole2`).
  `RHT`/`LHT` are a hand turn by that hand, `RHA`/`LHA` a star by that hand,
  `Rsh`/`Lsh`/`R-sh` a shoulder, `ptr` partners, `R-file`/`L-file` the files.
  `the` before dancers adds nothing (`3s gate the 2s`); `to the top` after a
  movement is still where it ends. `to left` is `to the left`. A ring's size
  may be written with `hands` (`circle 4-hands`, `hands six halfway`), and,
  as before, a size with no fraction is not read. `slip up`/`slip down` is a
  galop; `slip left` stays a slipping circle. `lead up a double` stays
  custom: a lead holds no distance, and is not always a forward and back
  (the maintainer, 10 December 2026); its shape is an open question
  ([ADR-006 §9.6](../adr/006-english-country-dance-canonical-grammar.md#96-still-open-the-shape-of-a-lead)). `down the middle` after
  a lead or a galop adds nothing to `down`. `Lines fall back` states no
  dancers, as `lines` before a forward and back does not (§7.5). `with X` after
  a movement whose `who` is the pair and which has no `whom` (back to back,
  siding, a turn, a swing) names `who` as `X` straight after it does, and a
  subject of `all` beside it adds no one (`Everyone siding with neighbor` is
  neighbors); `with` two sets (`with partners and neighbors`) is not read. A
  comma may come before the side passed (`cross, passing by the left
  shoulder`) or where a movement ends (`, ending in original places`), and
  `and` before an ending that says so (`and end in original places`);
  `finishing in`/`ending in`/`end in` take `place` (`same places`, `own
  places`), `original places`, `progressed places`, a numbered place or
  partner's place. Not read: `#1L`/`#1R`, which name a dancer by position in
  the couple rather than by role (no selector holds that; the maintainer
  agreed, 10 December 2026). Since ECD taxonomy v2 (#2860), `to {dancers}'s
  place` is `placeOf` (`to first corners' place`), or the older value for
  partners, neighbors and a diagonal; `into a line of four`, `a square`, `a
  diamond` and `Becket formation` are the set shapes, a line of four's
  `facing up` its `endFacing`; and a place no value names (`to new places`)
  is a `custom` destination with those words (`to the middle place`), as an end
  of the set is after a lead (`lead down to bottom`). Otherwise only
  words ending in `place` or `position` are read so, and only after every
  other reading of the step: `cast to 2s` stays custom, `to change places`
  (a movement) and `to face partner's place` (a facing) leave the line
  unread, and `to the left three places` is still a side and a count.
  Since #2875 (also ECD taxonomy v2), a whole line read as a `meanwhile` or
  `sequence` whose last step ends everyone improper or proper, or in a set
  shape (`1s cast down as 2s lead up, ending improper`), gives that
  destination to the outermost group rather than the step
  (`groupWideDestinations`); a place or a numbered place stays the step's,
  and a `modifier` keeps it on its core. Only the line's very last step is
  looked at, so a group inside a longer line keeps it on its step, and the
  CSV import and the editor, which read clause by clause, give it to a
  clause's own group. Comparing two dances moves it back onto the step
  where that step's move takes it, so a line stored by an earlier build
  matches the same line read now.
- **End facing** (#2861, ECD taxonomy v2). After a movement that takes
  `endFacing`, `and face {facing}`, `end facing {facing}` and `ending facing
  {facing}` set it, where a facing is `up`, `down`, `in`, `out` or a selector
  (`face P`, `face first corners`: `facingDancer` with those dancers as
  `endFacingWhom`). Before v2, `turn single right face P` was a turn single
  with the note "end facing partners" (the maintainer, 26 November 2026);
  turn single now takes `endFacing` (the maintainer, 13 December 2026), so the
  line reads it, and a one-time migration moves a stored note of exactly that
  form into the param (figure-taxonomy.md, ECD v2). After a movement without
  `endFacing`, `and face ...` is its own `ecd_face` step (`partners set and
  face partner`), as are `face ...`, `turn to face ...` and `turn and face
  ...` on their own; `face` with no facing after it is not a step. `custom`
  words (`and face the music`) are not read, so such a line stays unread
  (implementer's call: a free-text tail would swallow whatever follows the
  facing).
  A `;` clause that is only a facing belongs to the figure before it (the
  maintainer, 25 December 2026; `foldEcdFacings`): it is that figure's
  `endFacing` where the figure takes one and states none (`fall back; face
  down`), and otherwise its note (`go forward; face partner`). A clause that
  names its dancers (`ones lead up; all face up`), or has a count or an aside
  of its own (`women cast back; face P2 (form two circles)`), is still a
  `face` step, and so is a facing after a sequence, which leaves no one
  figure to take it (*agent's calls*). The rule holds wherever the English
  reader reads a line, in an English dance or one that borrows it.
- **Heys by their number of dancers** (#2873, ECD taxonomy v2). `hey for`,
  `hey of`, `reel of` or `reel for`, followed by `three`, `four`, `five` or
  `six` or the numeral, is that hey (`straight hey` is a hey for four too).
  A hyphenated `reel-for-5` reads as `reel for 5`. A reel of couples
  (`reel for three couples`) stays custom: `couples` has no place to be
  held.
- **Spiral** (#2874, ECD taxonomy v2). `spiral`, and `spiral`, `spiralling`
  or `spiraling` followed by `in` or `out`, is `ecd_spiral` with that
  `inOut`. A spin (`clockwise`, `ACW`) is its `direction`, an amount
  (`once and a half`, `1½`) its `travel`, and a destination is where it
  ends, so its display reads back. `spiral in, fall back` is two figures,
  and a spiral, danced by the set, never takes an earlier step's subject.
  A hand or a `where` (`up the set`) has no place to be held, so such a
  line stays custom.
- **Mirror figures** (#2829, ECD taxonomy v2). `mirror` right before a
  shoulder round (`mirror gypsy`, `partners mirror shoulder round`), a
  siding or a back to back is its `shoulder: mirror`; before an arm turn
  (`mirror arm`) or a hand turn (`mirror hand turn`, `mirror handy hand
  turn`, or a bare `mirror turn`) it is its `hand: mirror`. A bare `turn`
  with no hand and no mirror is still not read, and a `mirror two hand
  turn` stays custom: two hands have no side to mirror. No other movement
  reads the word (`mirror set` stays custom), and a `mirror hey` stays
  `ecd_mirror_hey`. A mirror beside a stated side (`mirror arm right`)
  stays custom. A shoulder round, siding or back to back followed by two
  clauses giving the two roles opposite shoulders (`partners shoulder round, men by the
  right, women by the left`; `M1 by the right, W1 by the left`) is a mirror
  too, with the clauses' own words, after the scrub, as its note (`role1s by
  the right, role2s by the left`), so the import keeps which role took which
  shoulder (the maintainer, 12 December 2026, for shoulder round; siding and
  back to back follow it, the implementer's call). Not after a hand or arm
  turn (`partners turn, men by the right, women by the left` stays custom):
  their mirror is two pairs by opposite hands, which one pair's hands do
  not say. A siding's style may stand between (`mirror swirly siding`), and
  a turn's end facing after it (`neighbors mirror turn and face up`). A
  lead-in after the movement
  (`neighbors mirror turn, 1s in and down to begin`) keeps the line custom,
  as it does without the mirror. A clause naming anything but
  one role (`partners by the right, neighbors by the left`), the same role
  twice, or the same shoulder twice is not read. A turn single `toward` or
  `towards` partner (`your` or `their` partner), or `away from` one, is its
  `shoulder: towardPartner` or `awayFromPartner`; so is `toward` or `away
  from` `each other` or `one another`, but only when the subject is partners,
  one couple, or unstated (`neighbors turn single toward each other` stays
  custom). With a side or `cloverleaf` as well, or toward anyone but a
  partner, the line stays custom.
- **Couple turns** (#2964, #2965, #2966, ECD taxonomy v2). `turn as a
  couple`, `turn as couples`, `wheel as a couple`, `wheel as couples`,
  `couples wheel`, and `wheel around` or `wheel round` (the maintainer, 13
  December 2026, recorded in #2964) are `ecd_turn_as_couples`; in `couples wheel`, `couples` is
  the movement's name, not its subject, and the `as` inside these names
  never starts the other side of a `meanwhile`. `California twirl`, `Cal
  twirl` and `California turn` are `ecd_california_twirl`. `courtesy turn`
  is `ecd_courtesy_turn`, with its dancers before or after it (`partners
  courtesy turn`, `courtesy turn with partner`), a rotation (`clockwise`,
  `cw`), and an end facing (`, face next neighbors`). Dancers named on both
  sides in one step (`1s courtesy turn 2s`) are its `who` and `whom`, as
  the display words them; after a subject an earlier step names (`1s lead
  down, courtesy turn 2s`), the dancers after it are the pair. A turn as a
  couple takes no dancers after its name (`wheel around the 2s` stays
  custom: the 2s are gone round, not turning). A courtesy turn straight after a chain or a right and left
  through (`right and left through, courtesy turn`, `ladies chain.
  Courtesy turn.`, or typed as `right and left through; courtesy turn`,
  whose `;` clauses would otherwise be two rows) stays custom: it is that
  movement's own turn, and two steps would dance it twice. The sides of a
  `meanwhile` are danced at once, so `1s right and left through as 2s
  courtesy turn` reads.
  - **Lines no longer borrowed (implementer's note).** In an English dance,
    contra's three figures are shadowed from v2 on (ADR-010 §4.4), so a line
    the ECD grammar does not read in full is no longer taken from contra's
    grammar and stays custom. Lines that read through contra's grammar
    before and are custom now include `arky` (`Partner arky courtesy
    turn`) and a `;` clause contra's reader keeps as a note (`Partner
    courtesy turn (in center); form ring`). The Caller's Box's numbered
    dancers (`N2 neighbor courtesy turn`, `partners courtesy turn, face N2`)
    were among them until the ECD reader took them in its own grammar
    (below, #2981). Typed with `;`, `ones courtesy
    turn; face down` is one courtesy turn that ends facing down.
- **Loop, draw and hole-in-the-wall** (#2967) are read as movements the
  taxonomy already has, on every path that uses the ECD grammar.
  - `loop right`, `1s loop left` (also `clockwise`, `counterclockwise`) is a
    turn single to that side; `to <dancer>'s place` is the note. Anything
    else after the side, and a loop around someone, leaves the line custom.
    ECD's cast is unchanged (the maintainer, 13 December 2026).
  - `1s draw 2s`, `role2s draw partners halfway` is a poussette with
    `style: draw`, the drawers as `who` and the drawn as `whom`. **This filing
    is tentative and may change** (the maintainer, 13 December 2026). With no
    one drawn the line stays custom; in one step with a poussette, `draw`
    stays its style.
  - `hole-in-the-wall` (also `trade`, `pass through` or `cross`) is a
    `modifier` titled "Hole-in-the-wall trade": a pass through, or a cross
    where the line says one, across by the right shoulder unless the line
    says left, and a turn alone. `with partner` names who trade. A diagonal
    stays custom.
  - A line that names part of one again straight before or after it (a
    cross, pass through or turn alone beside a hole-in-the-wall, a poussette
    with no one drawn beside a draw), with no dancers or the same ones, stays
    custom, across commas, sentences, `;` clauses and typed rows
    (`ecdStepsRepeat`).
- **An amount written with `&`.** `1 & 1/2`, `1 & 1/4` and `1 & 3/4`
  after a movement that takes an amount are that amount, as `1 1/2`,
  `1 1/4` and `1 3/4` are: `Ones arm right 1 & 1/2` is `ecd_arm_turn`
  with `travel` 1.5. It is how The Caller's Box writes them. The reader
  takes `&`, `+` and `and` for one word, so `1 and 1/2` and `1 + 1/2`
  read too, as the worded `once & a half` already did. An amount it has
  no words for is not read (`2 & 1/2`, `1 & 1/3`), nor one that comes
  before the movement, and a movement that takes no amount leaves the
  line custom, as for any word it does not read. A `1 and 1/2` that ends
  one step and starts the next (`lead up through couple 1 and 1/2 figure
  eight down`) reads as it did. Borrowing (ADR-010) reaches contra and
  square dances too: measured on the
  full-permission Caller's Box corpus, read by the Caller's Box import,
  16 lines in 11 contra dances that were text are now an English arm
  turn, and no other line reads differently; counted as the survey counts
  (its exclusions leave 11,208 dances), custom lines fall from 7,909 to
  7,893.
- **A bare `1` or `2` after a turn is how many times round** (the
  maintainer, 23 December 2026), as contra's grammar reads `Neighbor
  allemande right 1`: `Partner arm right 1` (dance 2267) is `ecd_arm_turn`
  with `travel` 1. It is read after an arm turn, a hand turn and a shoulder
  round, the turns a line of the corpus writes so *(agent's call; rejected:
  every movement with an amount, which no line there needs)*. Measured on
  the same corpus, read by the Caller's Box import: text in 39 dances is now
  arm turns, in four of them as the steps of `Ones reel down the set`, and the
  `Face out` after dance 18371's is that turn's note. No other line reads
  differently; counted as the survey counts, custom lines fall from 7,891 to
  7,803.
- **The Caller's Box's numbered dancers** (#2981). `N0`–`N4`, `P0`–`P5`, `S1`,
  `S-1` and `S2` are dancers in the ECD reader as they are in contra's. The
  reader takes them from `dancerWords` (`taxonomy/dance_vocabulary.dart`),
  the keys whose selector is one of ECD's, so the two readers cannot
  disagree about which code names which dancers: `N2` is `nextNeighbors`,
  `P2` `nextPartners`, `S2` `secondShadows`, `S1` and `S-1` `shadows`. A code
  reads wherever a dancer does: a subject, a `whom`, the dancer an end facing
  names (`partners courtesy turn, face N2`, the same figure as `face second
  neighbor`, which reads back in those words) and a place (`to N2's place`).
  A numbered code takes the word that repeats it, in any slot, as contra's
  reader does: `N2 neighbor`, `P2 partner`, `S2 shadow`. The bare `P` and `N`
  do not, so `P partners swing` stays custom *(agent's call, not a ruling:
  contra's reader lets the bare `P` take it, and mirroring that would read
  about two dozen more lines and turn the one misreading `partners courtesy
  turn, face P partner` into custom; the ruling named the numbered codes)*. As the dancer faced only the neighbors' code takes it
  (`face N2 neighbor`); `face P2 partner` and `face S2 shadow` stay custom,
  since read as `P2` alone the `partner` would be taken for the dancer
  turned. A code that owns a place is its owner, not a `whom`: `to N2
  neighbor's place` is the place of the second neighbors, as `to second
  neighbor's place` is, and `to N2 place` stays the custom destination it was.
  `S-1`'s hyphen is a space by the time the line is read (`_innerHyphen`), so
  `S 1` reads as it does, which contra's reader does not *(agent's call: the
  alternative, keeping the hyphen through the lexer, changes every hyphenated
  word)*. `N5` is not read as a dancer: `fifthNeighbors` is not an ECD
  selector (the maintainer, 13 December 2026, rejecting a selector for it),
  and `N5's place` stays the custom destination it was; `N6`+, `P6`+, `S3`+
  and the other negative codes (`N-1`, `P-1`, `S-2`) have no token in either
  reader. `M1`–`W4` and `1M`–`4W` read as before, and so do the bare `N` and
  `P`. A test walks `dancerWords`, so a key added there reads in ECD or is
  named as declined.
  Borrowing (ADR-010) reaches contra dances too: where the contra reader
  leaves a line, `ones set to N2` is now borrowed as an English `ecd_set`
  (it was not read), and `ones cross to N2's place` is borrowed with the
  `placeOf` destination it names, where it had the custom destination `n2's
  place`.
- **Rings.** A circle's or star's fraction ("half way") is a number of places
  from the size of the ring (§7.3): a size the line states (`circle six left
  half way`), the couples the subject names, or the dance's formation
  (`ecdRingDancers`: four in a duple minor, six in a triple minor). A stated
  size with no fraction (`circle six`, `4 hands across`) has nowhere to be
  held, so that line stays custom. When none settles it, the
  fraction's words are the note and `places` is unstated. Free-text entry gets
  the formation from the editor; the re-check does not see it.
- **Free-text entry** keeps its count, `;`-clause and shorthand handling, and
  retries a line with the dialect's role words as for contra. A line that
  starts with a bare number is read whole first (`2 changes of rights and
  lefts`, `2 hand turn`), then with the number as its count, unless the
  number counts hands or dancers (`4 hands across`, `3 couples circle left`,
  `2 men turn single`, in any `;` clause; of one role only one to three, so
  `8 ladies chain` and `8 corners cross` keep their beats): such a line stays
  custom with no count (pre-release audit finding C-04, an agent's call over reading it
  without a count).
- **Bars** (`ecd_bars.dart`; the rule is ADR-006 §5.5's, #2970). ECD
  notation counts in bars of the tune, so a leading bar range (`1-4`,
  `(5-8)`, `9 – 12`, after a section label as in `A1 1-8` or `A1&2 1-4`,
  which is dropped) is the line's count: its bars times the beats in a bar.
  A bar holds the beats per bar the dance states (`Dance.beatsPerBar`: a 4/4
  dance counted in 2 holds 2; `ecdMeterForBars` names it as a meter, `2/4`),
  else the beats of the dance's meter (`ecdBeatsPerBar`). A simple meter counts its
  top number (`3/2` is 3), a compound one its dotted beats (`6/8` and `6/4`
  are 2, `9/8` and `9/4` are 3); no meter, one it cannot read (`3/12`,
  a date), or meters of different bars in one text (`2/4 and 3/4`) count 2
  and say it was not stated. Where the dance's phrase structure gives one beats per bar, that is
  the fallback for an unstated meter (`ecdMeterForBars`: `4*8*3` reads as
  `3/4`, a `4*8*6` one as `6/2`), as for the editor's bar timing (`barTimingFor`,
  which takes the stated count first, then the meter, too). Where the phrases of a structure differ in
  beats per bar (`A:2*4*3 + B:1*8*2`, #2303) the meter text does not count it:
  `BarTiming.byPhrase` counts each bar as long as the phrase it starts in, from
  where the line starts, so the range's numbers give a number of bars and not a
  position (Caller's Companion numbers bars within each section). The start is
  the end of the figures before the line, as stored or as re-read; for a
  sequence's steps the end of the steps before it, for a meanwhile's sides and
  a modifier's parts the container's start. A line Re-check keeps as text (several ranges, or a count in beats as well)
  keeps its stored count and is not recounted, and that count carries into the
  start of the figures after it. The typed entry and Re-check count this
  way; Caller's Companion import does not, since
  it builds the phrase structure from the counted lines (#2365). A range that runs backwards, spans more than 32 bars, would come to
  more than 64 beats, or has nothing after it is not one, and a lone number is
  never a bar (`2 changes of rights and lefts`). The bars are the count, over
  a count the line was given (a Caller's Companion `(8)`, a re-checked
  line's stored count) and over a count the figure takes by default; a line
  whose rest also states a count in beats (`1-4 (6) …`, `… 6 beats`,
  `ecdRestStatesBeats`) is kept as text, so that count stays in its words.
  So is a Caller's Companion line whose beat prefix (`(6)`, `(4,4)`)
  disagrees with its bars, prefix included (`_ecdLineFigures`); a compound
  prefix that agrees is spread on a sequence's steps. A
  section label may be `A1`, `a1`, `A1:` or `A1&A2`; brackets must pair. A
  line kept as text keeps the range in its words and the
  count. The meter comes from the editor in free-text entry and from the
  stored dance in Re-check (`FigureReparser`'s `meter` and
  `phraseStructure`). Only an English
  dance's lines are read for bars; `1-4` in a contra line is untouched. A
  line that goes on to further ranges, each starting the bar after the last
  ended (`(5-8) X (9-12) Y`), is counted from its first range's start to its
  last range's end and kept as text, since it names several figures
  (`EcdBarRange.several`); when all of them would come to more than 64
  beats, the first range's count is kept (`EcdBarRange.firstBars`). A later
  range that doesn't follow on is part of the words. The grammar does not
  split the line, so free-text entry and Re-check keep it as text; the
  Caller's Companion importer splits it first (below).
- **Caller's Companion English lines are split at their counts.** A caller
  may write two figures on one line, each with its count:
  `(4) First corners trade by right  (4) Second corners trade by right`,
  `(1-2) First Corner Set (3-4) First corners right-hand turn half way`.
  `splitCcEcdCountedLine` splits the line before each bracketed count or bar
  range that follows its start and is followed by a word, and each piece is
  read as a line of its own (`(8)` prefix, bars, grammar), so a piece kept as
  text keeps its own count and the others still read. Only a line that
  starts with a count (a bracketed count or compound count, a bar range
  alone or bracketed, after an optional section label) is split: in one that
  does not, its counts follow their figures (`Set (4) Turn single (2)`,
  `Partners set (4) and turn single (4)`), and a split would give each to
  the next figure, so the line is read whole, as before the split existed.
  A count that ends a
  piece (`… into (6) (3-4) Ladies …`) stays with it, as does one with no
  space before its word (`(7-8)and link`) or followed by what it counts
  (`circle (3) hands`, `cast (2) places`, `slip (8) steps`, `lead up (2)
  doubles`, `hey for three (3) dancers`, `turn (1) and a half`). The words
  for steps and dancers leave out those that start figures, which still
  split: a dancer word (`(4) Ladies cross`, so `(8) Circle (3) ladies only`
  splits too) or a step's singular (`(8) Slip left`, `(8) Double figure
  eight`). Some older words can start a figure too (`Hands across`, `Change
  places`, `Couples cross`), and a count before one stays with the piece
  before it, so the line is not split there. A line whose text starts with a
  bar range splits only at further bracketed ranges: a count in beats right
  after the range (`1-4 (6) circle left`) or inside the line (`(5-8) join R
  hands (5) then L hands (6)`) is part of its words. A piece with no words of
  its own (a section label, `A1 (1-4) …`) joins the piece after it. The
  cc_bars_meter_unstated warning looks at every piece's range. A leading prefix that
  totals the counts after it, when the first piece starts with a bar range
  and the line splits at a further bracketed range (`(16) 1-4 partners set
  (5-8) turn single`), counts the line, not the first piece, and is dropped;
  over a line that does not split (`(16) 1-4 circle left (8) circle right`)
  it stays in the text, and in `(4) X (4) Y` the prefix is X's. Unbracketed
  counts mid-line (`1-4 X 5-6 Y`, `[6]`) do not split: they are harder to
  tell from words, and a real library uses them on 17 of 1,437 lines against
  195 bracketed. The maintainer approved splitting imported English lines
  at their counts (26 November 2026); where and how is the implementer's
  call. Rejected: splitting in the grammar itself, which would change
  free-text entry and Re-check as well, beyond what was approved then. A contra
  line is split at its counts by other rules, which typed entry shares (see "A
  count for each figure of a line" above), and then at its commas.
- **Caller's Companion English dances** also take the ECD shape their contra
  shape names (`ecdFormationFromContra`: duple proper → duple minor, duple
  improper → duple minor, improper; triplet and quadruplet → three- and
  four-couple longways). Contra reads a formation that states no start as
  improper; an English dance is improper only when its source says so, since
  ECD's flag defaults to proper (ADR-006 §9.2). Its lines are cached apart
  from contra's and per ring size, since a `half way` circle is two places in
  one dance and three in another, and per beats in a bar. A compound prefix
  (`(4,4)`) whose parts match the sequence's steps keeps each part on its
  step. An English dance takes `Dance.meter` and `musicalKey` from the Music
  field (`ccMusicMeterAndKey`: `Key: G, Meter: 3/2`, `Key Dm Meter 6/8`,
  `Em 3/4`); a contra dance keeps Music as a note only. A number after a
  track, disc or page word, or one followed by `of` (`Track 3/4 of CD`), is
  no meter unless its own word names it (`Meter 3/2 of Playford`), and an
  opening `A` before a meter and a lower-case word or a kind of tune
  (`A 3/2 hornpipe`, `A 3/2 Hornpipe`) is the article, not key A; such a text
  may give its key as `in G`. A Music text naming meters of different bars
  (`Meter: 3/4 and 6/8`, #2365) keeps them as its meter as written, from the
  first to the last (`3/4 and 6/8`), which states none, so its bars count 2
  beats; meters of the same bar (`2/2 or 6/8`) keep the first. When a bar
  range is counted with no stated meter, the dance gets the info issue
  `cc_bars_meter_unstated`, or `cc_bars_meter_mixed` when its Music names
  meters of different bars.
- **Caller's Companion English phrase structure** (ADR-006 §9.2 point 8).
  An English dance whose sections are all labeled `A`, `B` or `C`, alone
  or numbered `1` then `2`, each letter's sections together, takes them as
  named phrases (`ecdPhraseStructureFor`): `A1 A2 B1` of 4, 4 and 8 bars is
  `A:2*4*2 + B:1*8*2` in 2/2. Each section's bars are its figures' beats at
  the meter's beats per bar, taken only when they add up to every count its
  lines state (`ecdStatedBeats`: bracketed beats and bar ranges), so a
  count lost in a line kept as text, or a figure's default count where the
  line states none, names no phrases. A second time (`A2`) must count the
  same bars as the first. A section that counts none, such as an `A2` of
  only "Repeat to places", names no phrases: its figures add no beats, so
  naming would label every later figure a phrase early (B1's as `A2`).
  Named phrases that are only A and B of 8 bars, each played twice, label
  as the unnamed structure does, so they stay unnamed. With no named
  phrases, a stated meter of other than two beats a bar
  gives `4*8*N` (any N, so 5/4 gives `4*8*5`); else the standard
  structure. Measured on Hudson's library (data only, not committed) on
  20 November 2026: of 220 English dances, 31 named, none of them with a
  phrase warning; 61 more given their meter's beats; 128 standard.
- **Is the file English?** A Caller's Companion library often types its
  English dances "Contra", so the import screen asks once per `.USR` file,
  before reading it, whether its dances are English (Hudson, 19 November
  2026; `.USR` only, since an ECDDB source is always English, a ContraDB one
  always contra, and a Compendium file states each dance's form). The answer
  rides on the request (`CallersCompanionUsrAdapter.englishDancesOption`)
  from discover to parse; yes reads every dance as English
  (`mapCallersCompanionDance(englishDances: true)`, which raises no
  "imported as a contra" note for an unknown Type). A square comes across as
  an English dance in a square set (`FormationShape.square`), as does a dance
  of another Type whose formation is Square: an English library's squares are
  English dances such as Newcastle (the maintainer, 26 November 2026; until
  then a square stayed a square dance). What the source said of the
  formation past the word "Square" stays as the detail (Newcastle's
  "Quadruplet; Four couples…", an unknown family such as "Hexagon", a
  `ContraForm` start and `Direction`, or a text "Square set"; a `.USR` with no
  family and no start is read from its `FormationOther`, as #1972 reads it;
there the word "square" makes a square set only when the text starts with it
or names no shape besides a start word, so "Sicilian circle; square through
to start" stays a Sicilian circle with the text in its detail, while "Four
couples in a square, improper" is a square set; the text export's single
string still takes any "square"), so an unknown family is kept as its `cc_unmapped_formation`
  warning says, and a Square formation raises no such warning. A square in a
  big circle (`Circle` family) keeps the `circle` shape, which squares use for
  it (ADR-007 §8.1). A square keeps its SubType's repeat order and its
  "Mixer" SubType's mixer flag. A contra `circleMixer`, which ECD has no shape
  for, is an ECD `circle` (implementer's call; rejected: keeping the
  contra-only shape, which is not one of `ecdFormationShapes`), and the dance
  is a mixer only when its Type says so (`Circle Mixer`) or, in the text
  export, which has no such Type, when its formation says "mixer": the text
  export reads any "circle" as a circle mixer, and a circle alone must not
  make Sellenger's Round a mixer. A contra `scatterMixer`, which ECD has no
  shape for either, is ECD `other` with the detail "Scatter mixer" (and any
  description after it), a mixer by its Type (implementer's call; rejected:
  a shape the source does not name). A contra `longways` stays `longways`,
  which English offers too, and a Becket (`becketCw`, `becketCcw`) is
  `longways` with the detail "Becket" or "Becket CCW" before any detail it
  had (the maintainer, 27 November 2026; `ecdFormationFromContra`, so the
  dance editor's change of Type from contra to English reads it the same
  way). Here it also states its minor set and direction in the formation's
  fields (ADR-009 §8.6), and a Becket or Indecent start of any other set
  stays as a word in the detail (implementer's call). Its ring is still a
  Becket's four dancers: `ecdRingDancers` reads a longways set whose detail
  starts "Becket" as four, so "half way" is two places on import and in
  free-text entry, which takes the formation detail too.
  A Becket starts with partners side by side, neither proper nor improper, so
  its **Starts improper** stays off (implementer's call). A stated
  "Improper" turns **Starts improper** on every shape but a square set,
  which keeps the word in its detail, and a circle or scatter mixer, whose
  Improper is Caller's Companion's default: until
  8 December 2026 only a duple minor kept it, and a triplet, quadruplet or
  Other formation marked Improper lost the word, with no warning (ADR-009 §1.3).
  A start the source states otherwise (a `ContraForm` of Proper, Becket or
  Indecent) wins over "improper" in its description. Caller's Companion
  does not say which couples are improper, and the flag says no more than
  that. These formation rules belong to the English
  reading, so they hold for a dance typed English whatever the answer. Closing the question
  plans nothing. The answer is held per file bytes in an `Expando`, so
  trying a file again after a failed plan does not ask again, and the
  screen can still release a planned file.

Measured on 19 November 2026 against one caller's own notes for about 100
English dances (split into 1,475 fragments at counts and full stops; most
fragments are teaching prose), the grammar read 554 fragments; the rest stay
text. That corpus is not in the repository; the tests use generic lines.

#### Converting English dances stored with contra moves (retired)

An ECD dance imported or tagged before the ECD taxonomy existed holds contra
moves and a contra shape; they still display through the contra taxonomy
(§5.1). Until ADR-010 §9 step 5, **Settings → General → Import → Convert
English dances** (`migrateEcdDance`, ADR-006 §12.1 F5) was the opt-in
migration that turned them into ECD figures: it converted each contra move
with an ECD twin, re-read the displayed words of any other contra move with
the ECD grammar, re-read import-gap lines with the ECD grammar alone, and gave
the dance its ECD shape. The maintainer retired it (12 December 2026, ADR-010
§9) once the silent upgrade landed, which covers what it did:

- a contra move a twin maps fully becomes that twin when the dance is saved,
  imported or synced, and in a pass over the collection when the shipped twin
  tables change (`upgradeBorrowedTwins`, ADR-010 §4.6).
  `ecdTwinOfContraMove` remains, in `figure_counterparts.dart`, as the
  contra-to-ECD conversion of one figure with no bar length;
- Re-check reads an import-gap line with the dance's own grammar, as stored and
  then in the dance's dialect (the maintainer, 23 December 2026), and then the
  other borrowing forms' (ADR-010 §4.4, §9). In a dance from The Caller's Box
  its own grammar is that import's (*Re-check of a Caller's Box dance*, below).

Re-reading a contra move's words with the ECD grammar, and converting a
contra shape to its ECD one across the collection, are retired with it: such
a move stays a borrowed contra figure, and a dance's shape changes when its
Type changes in the editor (`ecdFormationFromContra`) or when the caller
changes its formation.

#### Re-check of a Caller's Box dance

Re-check reads a stored line of a Caller's Box dance with that import's own
reader (the maintainer, 23 December 2026; `_callersBoxLine` in
`reparse_custom_figures.dart`): a line through `parseFigureLines` with
`tcbFigureFrontEnd`, a side of a meanwhile through `parseMeanwhileSide`, and
what they leave as text as the import's passes over the lines together read it,
by the figure before it (`readTcbStoredLineAfter`, `readTcbLineAfter`). So it
finds nothing in a dance just imported, and in one imported earlier finds what
the import has learned since. It had read these lines as it reads any other
dance's, and offered to change 538 figures in 360 of the full-permission
corpus's 11,499 dances straight after their import: `Ladies chain to partner with
power turn (along the set)` (dance 17586), which the import keeps as text, became
a chain with a note.

Where this document says what Re-check makes of a line through the fan-out or
with typed entry's rules, it is of a dance from anywhere else.

In a dance an earlier version imported, Re-check does not always make of a line
what importing it again would:

- A stored line is one figure and can't join another. One the import's own
  grammar makes two figures of (`Circle left 3/4; form wave of four`, dance
  10229) stays text, and so does a balance it joins to the wave before
  (`Balance wave of four (NR,WL)` after `Pass the ocean`, dance 442). The
  import doesn't join the two across the start of a phrase; Re-check doesn't
  look where a phrase starts, so that balance stays text too (dance 13631). So
  does a balance whose codes don't all decode before its slide (`Balance wave of four
  (PR,?L)`, dance 4571): it is part of one Rory O'More. One whose codes do decode
  is a balanced wave beside the slide, as it was. A
  swing the import joins to the balance before is read on its own (`Partner
  swing; ones face down, others face across`, dance 10592): a balance and then
  a swing.
- Words in brackets the import leaves out (`(W1 to M3, W2 to M2, W3 to M1)`,
  dance 10488) are kept as a note: the stored text is their only copy.
- A role's cast back keeps the shoulder it states or none (`Women cast back`,
  dance 10270): the assumed one is the import's alone, by the maintainer's
  ruling (#770).
- A titled block kept as one line of text (`Hey with phantoms:`, dance 16661)
  stays text, and so does a line no side of which reads (above).

The first two are the agent's calls. So is reading a line typed into a Caller's
Box dance and left as text with the same reader: the stored text does not say
that it was typed.

#### Parse cost: what is cached, and what must stay true

Parsing a figure line is the dominant cost of planning a large import (a
~20,000-dance `.USR` spent almost all of its planning time here: ~1.9 ms per
dance, roughly 7 figure lines each, before the caches below). The ContraDB
attempt runs first on every line and tries ~55 recognizers in turn, so the cost
was tokenizing and normalizing the same line ~55 times and rebuilding the same
scrub tables per attempt. What is cached now, all of it a pure function of the
line text (the parse **result is unchanged** — checked cell for cell against the
uncached parser over a 20,516-dance corpus and ~200k mutated lines):

- **The last line's tokenization** (`_Tokens.of` in `contradb_figure_dialect.dart`),
  with each token's normalized form filled in lazily, shared by every recognizer
  that scans the line. One entry, keyed on the text.
- **The last `scrubFigureText` result**, since one line is scrubbed once per
  front-end it fans out across. One entry, keyed on the text.
- **The canonical-dialect `Substitutor`s** (`canonicalize.dart`), built once for
  `Dialect.canonical` with no extra synonyms — the only configuration the import
  path uses. Any other dialect, or any `extraRoleSynonyms`, is built per call.
- **The figures a body line parsed to**, per `CallersCompanionUsrAdapter`
  (`CcFigureLineCache`): a library repeats its stock calls thousands of times.
  Keyed on the trimmed raw line **including its beats prefix**, bounded (50,000
  lines; past that new lines are just parsed each time), and safe to share
  between dances because `Figure` is immutable. An English dance's lines are
  kept in a map of their own (`lookup(line, ecd: true)`), keyed on the ring
  size and the beats in a bar too: the same text reads as an ECD figure there
  and a contra one elsewhere, and `1-4` is 8 beats in 2/2 and 12 in 3/2.

Everything above is static or per-adapter state, so it is **per isolate**. Two
things keep it honest: a cache must never hold anything but a pure function of
its key, and any change to a parser stage that is *not* pure (reads a global,
the clock, a setting) has to take that stage out of the cache. The tests in
`figure_parse_cache_test.dart` compare against an isolate that parsed only the
line in question, because a function compared only with itself cannot reveal a
cache that ignores its key.

**Clause notes hang on the figure emitted before them.** A `;` clause that
fails to structure but is note-eligible is kept as a note on the last figure
emitted *before* it. That figure is read off the emitted list at the moment the
clause is declined, not derived from clause counts: the walk-forward fold above
consumes two clauses for one figure, so counts and figures diverge after one.
(Counting used to throw `RangeError` for a trailing note after a fold — dropping
the whole dance from an import — and hang a note between two figures on the
figure *after* it.)

### Balance-a-wave lines (CallersBox, #295 / taxonomy v21)

The Caller's Box writes "balance an existing wave" as its own figure line —
`(4) Balance wave of four (NR,WL)`, `(4) Balance long wave (NR, women face in)`
— **4,613 lines** across the 24,107-dance corpus, formerly the single largest
custom bucket. There is **no `balance_the_wave` move and none was added**: the
taxonomy expresses "a wave exists and is balanced" as the wave-FORMATION move
carrying its `balance` flag, so such a line maps onto that move. It is a
**1 line → 1 figure** mapping — the line keeps its own beats and no extra 0-beat
form figure is ever emitted. One line is the exception: a role's `balance long
wave in center` that nothing claimed becomes a plain `balance` (see **Role
balances in a centre wave** below), because `form_a_long_wave` would assert the
role stepping in.

**Where it happens, and why nothing is stolen.** The line still parses to
`custom`; the mapping is a FINAL pass of the CallersBox cross-line merge
(`_promoteBalanceWaveLines`), so by construction it only ever sees leftovers:

1. **Fold 1 (forward)** — a balance line immediately BEFORE a swing /
   petronella / rory o'more / box the gnat / swat the flea / box circulate /
   square through folds into that move (`prefix: balance` / `balance: true`),
   but only when the merged figure balances the same dancers in the same
   formation as the source line (`_balanceMatchesMove`). A balance-WAVE line
   folds only into a WAVE move (box circulate, Rory O'More): folded into a
   swing, box the gnat, swat the flea, square through or petronella it would
   render `<who> balance & <move>`, erasing the wave's sides, centre and hands
   and handing the whole wave's balance to the move's pair (`Balance wave of
   four` / `Ones swing` lost the twos' balance outright). Those lines fall
   through to the promotion below instead. The same rule keeps `Balance ring`
   out of a swing (it folds only into petronella), keeps a bare `Balance` —
   whose subject the recognizer assumed — out of every subject move, and folds
   a stated subject (`Partner balance`) only into a move with the SAME
   effective `who` (a petronella's is `everyone` unless the line names its
   dancers, contra v41, so `Partner balance` / `Partner two-person petronella
   turn` folds and `Partner balance` / `Petronella turn` does not), and keeps a balance in a stated shape (`Balance diamond`,
   taxonomy v41, #2809) out of every move: no move it could fold into holds
   that shape, nor one whose subject's shape is its note (`Partner balance
   diamond`); `Balance ring of three` is such a shape, so it no longer folds
   into a petronella (#2809's follow-ups). The Caller's Companion comma split (`foldBalance`) applies the
   same rule (`balanceStatesShape`). Measured over the 11,499 full-permission dances: of the
   3,773 balance-wave lines that reach the merge, Fold 1 claims **211** (all
   before a box circulate; 288 since #2160 reads a circulate's trailing
   bracket); it claimed 353 before this rule, the other 142
   being swings (124), box the gnats (14), swat the fleas (2) and square
   throughs (2). A box circulate has a hand and who crosses, and no field for
   the pair whose hands the balance holds, so the hold is its note, worded as a
   two-hand balance's is: `Balance long wave (NR, women face in)` before
   `Circulate: Women cross, men loop right` (dance 10630) adds `neighbors by the
   right` (`tcbCirculateBalanceNote`; keeping it is the maintainer's ruling of
   27 December 2026, the wording the agent's call). A wave of two or of four is
   named before the hold, who faces in only where they are not the ones who
   cross (dance 961), and a code that names no known pair stays as written
   (`SRN2R`, dance 18635). All 288 circulates have the note.
2. **Fold 4 (backward, #577)** — a balance-wave line immediately AFTER a
   structured `pass_the_ocean` / `form_short_waves` / `form_a_long_wave` /
   `form_long_waves` folds into that figure with the beats summed, so an
   explicitly-formed-then-balanced wave yields exactly ONE form figure. The
   balance line's annotation now also **enriches** the merged figure with any
   hand/pair it states that the forming line did not, instead of being
   discarded. A balance naming an **unmodeled formation** (`intersecting`,
   `circular`) is refused here, exactly as the promotion refuses it: it is not
   a balance of the wave the previous line formed, and folding it would drop
   the qualifier from a structured figure that then asserts something the
   source never said. `interlocking` was refused for the same reason (#718);
   when the guard was added, exactly **1** qualified line was actually being
   folded and losing the word: dance 2463 *Gypsy Star* B1, `form long waves in
   center` / `Balance interlocking long waves in center`. Interlocking long
   waves now have a reading of their own (below), but their balance still
   never folds into the wave before it.

   A forming line that already states its centre or centre hand (`Pass the
   ocean (to wave of four (NR,WL))`, readable since 2026-11-24) refuses a
   balance that states a different one: the two lines describe different
   waves, and folding would keep one and drop the other. `sides` is
   deliberately not compared: after a forming line that says `with N2`, the
   balance writes those same dancers as `N`, and the forming line's
   `nextNeighbors` has always won there.

   A balance line with no annotation that says more than the balance keeps
   the rest as the merged figure's note, so no word is lost (the maintainer's
   ruling, 2026-11-28, on `Balance long wave in center and slide left` after a
   bare `form long wave`): the fixed phrase `[dancer] balance [the|a]
   [long|short|ocean] wave[s] [of four] [in [the] center]` is taken off and
   the rest, less the punctuation that joined it, becomes the note. The fold
   is refused, and the line stays custom, when that phrase names a wave the
   figure is not (`long` on a short wave or pass the ocean, `short` or `of
   four` on a long wave, `in center` on anything but `form_a_long_wave`),
   when the line's head is not that phrase, or when the rest is longer than
   `kMaxClauseNote`. A dancer on the phrase is left to the dancer guard where
   the figure has a `who`; a move with no `who` (`pass_the_ocean`) still
   takes such a balance, and keeps the dancer word as the note's first part
   (`Women balance wave of four` → note `role2s`, decision sheet question 66),
   stored as its canonical token so every surface shows it in the reader's
   dialect.

   When the in-centre balance that would decide a bare `form long wave`
   (#2331) is refused (an annotation that does not decode, a role's line
   with more on it, a leftover the wave cannot hold), the wave's whole
   source line stays custom text, as the `for all` ruling keeps it, rather
   than taking the centre wave's defaults (decision sheet question 67; dance
   8066's `Ones balance long wave in center (1R)`). Where that line cannot be
   found whole, the wave stays the bare long waves, stating no role.
3. **Promotion** — whatever is left becomes the form figure on its own. This is
   the implicit case (an allemande or shoulder round leaves the dancers in the
   wave the very next line balances): the forming is a fact the source implies,
   so representing it is inference from adjacent evidence, not fabrication.

A promotion is additionally **skipped** when the preceding figure is a still-
custom wave-FORMING line, so a form figure is never emitted beside an
unstructured "form …" line.

**Decoding TCB's annotation.** The parenthetical is the wave's payload, not a
droppable note, so it is decoded rather than discarded (structuring the line
without it would destroy detail the custom text preserved verbatim):

| line shape | maps to |
| --- | --- |
| `Balance wave of four (<pair><H>, <role><H'>)` | `form_short_waves{balance, sides: <pair>, center: <role>, centerHand: <H'>}` |
| `Balance wave of four` (no annotation) | `form_short_waves{balance}` (MoveDef defaults, as a bare "Form a wave" line already does) |
| `Balance long wave (<pair><H>, <role> face in)` | `form_long_waves{balance, whom: <pair>, whomHand: <H>, who: <role>}` |
| `Balance long wave (<pair><H>, <pair'><H'>, <role> face in)` (#2331; the hands opposite, the pairs different) | the same plus `whom2: <pair'>`, the pair held by the other hand |
| `Balance wave of four (SRN<H>, <role or 1C/2C><H'>)` (#3023) | the same with `sides: sameRoles`, or the centre `firstCorners` / `secondCorners` |
| `Balance long wave (<role> face in)` (#3023) | `form_long_waves{balance, who: <role>}` |
| `Balance long wave (1<H>)`, `(2<H>)` (#3023) | `form_long_waves{balance, whom: ones/twos, whomHand: <H>, who: unspecified}` |
| `Balance wave of two (<pair><H>)` (#3023, no subject) | `balance{who: <pair>, hand: <H>}`, note `wave of two` |

The same holds on the forming line itself, `form long wave (<pair><H>[,
<pair'><H'>][, <role> face in])`, read the same way through the one decoder
(`tcbLongWaveHolds`, #2331 follow-up); with no facing stated, `who` is
`unspecified`. The balance after such a wave folds in only when the two
lines' holds agree — together at most two pairs, by opposite hands, and one
facing — and otherwise stays text; it is never promoted into a second
long-waves figure beside the first, within a phrase or across one. Two
forming lines in a row (`form long wave (release left hands)`, then `(0) Form
long wave (P4R,P5L, women face in)`, dance 15461) are one figure.

The role pair is the wave's **centre** and the relationship pair its **sides**,
with the two hands OPPOSITE — verified on the corpus (2,560 of 2,764 wave-of-four
lines match that shape, and only one of the parsed pairs states the same hand
twice), and the same centre/sides model ContraDB already uses. `who` on
`form_long_waves` is the facing-IN role, matching ContraDB's own subject.
Roles reach the decoder already canonicalized ("women face in" is stored as
"role2s face in").

**A balance in a shape no wave models** (taxonomy v41, #2809): `Balance wave
of three/five/six/eight`, `Balance circular wave`, `Balance magic wave`,
`Balance two-faced line`, `Balance line(s) of three/four`, `Balance ring of
three` (#2809's follow-ups, below) and `Balance alone`
read as a `balance` of everyone with `formation: custom` and the shape's words
as `formationText`; a `(…)` annotation, whose pair codes the balance has no
slot for, is kept whole as the note (`_balanceCustomShapeAnnotation`). The
named shapes read as their tokens: `Balance ring` is still `balance_the_ring`,
and `Balance star`, `facing star`, `diamond`, `cloverleaf` and `long lines` set
`formation`, with a star's stated hand (`Balance star (RH)`) kept as `hand`.
The shared grammar reads the app's own wording (`in a diamond`) after any
subject, so its display text reads back.

**Follow-ups to #2809 (the maintainer's rulings, 2026-12-12).**

- A subject with a bare shape (`Partner balance diamond`, `Neighbor balance
  star (RH)`) is the subject's balance with the shape as its note: a bare
  shape is the whole set's and the taxonomy cannot say a subset's, so the
  shape moves to the note when the line would read without it. A stated hand
  is kept as `hand`, and other `(…)` words join the note (`diamond; facing
  in`), beside a stated hand too (the maintainer, 27 December 2026). Such a
  balance never folds into the next figure, which
  would carry its note onto another move (`balanceStatesShape` through
  `isSubsetShapeBalance`). That test reads the figure, not the line, so it
  also holds a stated subject's bracketed shape (`Partner balance (ring)`
  before `Partner swing`, which folded before); a bare `Balance (ring)`,
  whose subject is assumed, still folds as it did *(agent's call)*. Typed
  entry and Re-check read it too, though `star` and `long lines` name moves:
  a subset's shape is not a word left unread (`_withoutSubsetShape`). A
  subject's `balance wave of two` is not this: it is left to what read it
  before, the row 56 reader (`Men balance wave of two (L;R)`), and the pair
  reader of #3023 (`Balance wave of two (PR)`), or custom.
- `Balance ring of three` (`[Ones+W2] balance ring of three`, 14 clauses in
  5 dances by #2809's count) is a balance in the custom shape `ring of
  three`, the bracketed group its note, and no longer folds into the
  petronella after it: the maintainer asked for the balance, then the
  petronella without one. A balance in a shape is held out of every fold
  (`balanceStatesShape`), and the petronella keeps the balance its own line
  states, as every Caller's Box petronella does since contra v41: a line that
  states none is `balance: false`. *(Agent's call: a custom shape, not a
  ring with the size as a note, which would say a ring of the whole set.)*
  The balance's `who` stays
  `everyone`, as `[Groups of four] balance ring` reads as the whole set's
  ring balance, though the bracketed group names a subset (the
  maintainer's ruling, 2026-12-13); the group is its note.
- `Balance the star` reads as `Balance star`, and `Balance the star while
  neighbors swing` is the `balance while` meanwhile, its balance `who:
  everyone` as on a line of its own (`Balance star while …` already read so).
  The other half must still read on its own, so `Balance the star while men
  cross` stays custom.
- A `[…]` group before a balance in a shape leads its note, in source
  order, ahead of any `(…)` codes kept there (`[Ones+W2] balance ring of
  three (PR)` is `Ones+W2; PR`), and after the shape on a subset's balance,
  whose shape must head the note (`[Ones+W2] Partner balance diamond`
  is `diamond; Ones+W2`). A role-set descriptor (`[Heads (ones+fours)]`) is
  kept as the source writes it (the maintainer's ruling, 2026-12-13). So it is
  on any other move (`[Groups of three (W1+twos, M1+threes)] Star right 1`,
  dance 12856), by `_bracketAnnotation`, reversing the first ruling, which left
  it out there: the maintainer, 27 December 2026, for a star and a circle, and
  28 December for the last four lines known to lose one (dances 1583, 5684, 8166
  and 19805). A rule for every move, before the figure or after it, is the
  *agent's call*; it takes in dance 8168's `[Other four (left-end couples)] C2
  corner roll away (W roll L, M side-step R)`. On any move but a balance,
  a line whose reading supplies who dances stays text with such a group before it,
  as with one that has no parentheses: `[End two (W2,M3)] Orbit clockwise 1/2` (dance 1583)
  read as the ones' orbit *(agent's call; rejected: the note beside a dancer it
  contradicts)*. `_tcbBalanceShapeGroups` reads
  the rest of the line without the groups, through every other TCB entry,
  and claims the line only when that reading is a balance in a shape (a
  `formation`, `balance_the_ring`, or a subset's shape note), or a balance in
  no shape with a role-set descriptor before it (`[Second corners (W1+M2,
  W3+M4)] Neighbor balance (RH)`, dance 8226; the maintainer, 27 December
  2026), so `[Ones+W2] balance star (RH)`, which the hand reader used to claim
  without its group, keeps it too. `_tcbBalanceShapeGroups` takes only a group
  before the word `balance`; one after it follows the `(…)` codes
  (`_balanceCustomShapeAnnotation`: `Balance two-faced line (WR) [with N2]`,
  dance 20208, is `WR; with N2`). Two lines read
  as before, by the maintainer's ruling of 2026-12-13 ("keep them as on
  main"): a group naming a dancer that fills a `who` the rest of the line
  leaves open (`[Ones] balance ring`, `who: ones`), and an either-or line,
  whose first alternative must carry no note (`[Heads (ones+fours)] balance
  ring // Balance star`); one whose first alternative also states a hand stays
  text, since its bracket is a note *(agent's call; no corpus line has both)*. A
  bare number (`[8]`) is dropped, as before
  *(agent's call, as on every other move's line)*. A balance's note goes with it when a fold takes it in, as any
  note does, so `[Heads (ones+fours)] balance ring` before a petronella
  leaves the descriptor on the petronella.
- A bracketed group before a ring balance (`[Groups of four] balance ring`)
  and `In long lines, balance` were already read (as `balance_the_ring` with
  the group as its note, and as a balance of everyone in long lines); the
  balance tests now pin both.

**Deliberately still custom** (prefer-custom — the whole line must be accounted
for): wave sizes we do not model (`wave of seven`; a
`balance wave of two` is the plain balance below), exotic formations
(`intersecting`), a diagonal wave of four
that does not say which diagonal (`axis` has no value for it), two
hand-holds by the same hand or with the same pair (`(N2R,N1R, women face in)`)
and people codes with no
taxonomy slot (`1CC` and `2CC`, `TB` with no formation stated, `?` — the
omissions documented on `tcbPassPeople`, whose map this decoder reuses
through `tcbPassPerson`; `O` maps since taxonomy v41, #2907, and `SRN` and
`1C`/`2C` on a wave of four, below) on a line that forms the wave (its
balance reads part by part, below), and `Balance long
wave for all in center`. After a bare `form long
wave`, that `for all` balance keeps the wave's whole line as text too (dance
1033, maintainer ruling 2026-11-23), as `…; form long wave for all in center`
already is. The singular
`form_a_long_wave` sense (ONE long wave in the centre formed by a subset) is
never guessed at either — a line meaning that reaches it through Fold 4 from the
preceding `form long wave in center` line, or from a bare `form long wave`
whose balance says `in center` (#2331).

**Interlocking long waves** (maintainer ruling, 2026-12-09). `Balance
interlocking long waves [in center] [(…)]` on its own line becomes
`form_a_long_wave` with `in: true`, `out: false`, `balance: true` and the
line's beats. Its `who` is `everyone`, because both roles stand in the
interlocking waves and the move's default `role2s` would say one role formed
them; the holds (`(Men (R;L), Women (L;R))`, `(ML)`) have no param on the
move and are kept as the note. *(The `who` and the note are the agent's call,
not the maintainer's.)* The pass runs over the whole dance, after the
per-phrase merge. The line stays custom when a dancer leads it, when it says
anything more, and straight after a figure that forms a wave or a custom line
that leads with `form` and names a wave: the source already states a forming
there (dance 2463 *Gypsy Star* B1). A walk-forward line before it (`Walk
forward; form interlocking long waves in center`, or the same in a `||`
branch) does not stop it, so the step in is stated by both figures there
(maintainer decision, 2026-12-09, on #2815: keep `in: true` there).

**Diagonal waves of four** (same ruling). `Balance right diagonal wave of four
(…)` and `Balance left diagonal wave of four (…)` read as `Balance wave of four
(…)` does, plus `axis: rightDiagonal` or `leftDiagonal`. The trailing-balance
fold carries the `axis` into a preceding `form_short_waves` and refuses a
`pass_the_ocean`, which has no `axis`; the Rory O'More fold refuses a diagonal
balance for the same reason. `Balance diagonal wave of four (…)` without a side
stays custom: `axis` has no value for an unstated diagonal, and adding one is a
taxonomy change.

**Role balances in a centre wave.** A `<role> balance long wave in center` line
that no fold or promotion claimed becomes `balance` with that role and the note
`long wave in center`: the role balances where it stands, and a balance moves
nobody, so no forming is asserted. The free-text dialect already reads the line
this way. The pass runs over the whole dance, after the per-phrase merge, so
the figure before a phrase's first line is the previous phrase's last. The line
stays custom straight after a `form_a_long_wave` the fold refused it for (the
role differs from the wave's, the line carries a code other than the role's
own one-hand code, the wave has beats of its own and ends the previous
phrase, or an empty phrase lies between them); straight after the same role's wave already balanced, it is that
role's balance again (dance 4483, `Ones balance long wave in center (1R)`
twice) *(agent's call, 2026-12-11: it was read so before the first one
folded in)*. It also stays custom after a
wave-forming line the importer could not structure, and after a `form long
wave` that states holds (`form_long_waves`): holds and a facing such as
`(P2L,P3R, women face in)` name the long waves across the set, never a centre
wave (maintainer ruling 2026-11-24), so a centre-wave balance after it
contradicts it. After a bare `form long wave` the role's balance has already made the pair
that role's centre wave, balanced (maintainer ruling 2026-11-24), except when
the wave carries its own beats and ends the previous phrase: that pair is not
folded across the boundary, so the balance stays custom. Nothing checks that a wave is standing: a balance
moves nobody, so the reading asserts no formation *(2026-11-24, Hudson: "try it and see"; the reading is
the agent's call)*.

Since the 2026-12-10 survey, where the maintainer marked these wordings
"Parser fix", the ones and twos balance the same way (`Ones balance long wave
in center (1R)`), and a one-hand code fills `balance.hand` (`R` right, `L`
left) when its dancer is the subject's own (`1` the ones, `2` the twos, `M`
the role1s, `W` the role2s) or is left out. A code naming other dancers, a
numbered neighbour on the code (`(N1WL)`), or forward and back (`(F;B)`)
keeps the line custom *(agent's call: only the subject's own codes were asked
for on this wave)*. A two-hand code (`(R;L)`) sets no `hand` and follows the
note in its brackets (`long wave in center; (R;L)`), as on a wave of two
(maintainer, 2026-12-10). The same pass reads a subject's `balance wave of two` as
`balance` with the note `wave of two`, the maintainer's "the specified
dancers balance, with hand set if specified": a one-hand code fills `hand`
by the same rule, and a two-hand code (`(L;R)`) sets none and follows the
note in its brackets (`wave of two; (L;R)`). A wave of two with no subject is read in the next
paragraph.

**A balance that names its shape.** A balance in a long wave, a wave of four
(with the diagonal it states, if any) or a big ring is read even where no figure
holds every word of it. *The maintainer ruled it for the Caller's Box import on 25
December 2026, "only when the shape is one we support"; intersecting waves stay
text.* A wave's is the wave figure balanced. Each part of its brackets the figure has
a field for goes in that field, and only the rest is the note (*the maintainer, 26
December 2026: the long wave balance annotation "has details that form long waves can
already carry"*). `tcbBalanceWaveInPart` reads those, for the import, typed entry and
Re-check. The last two rows are the import's, and a Caller's Box dance's Re-check's
(`_balanceInNamedShape`); typed, the wave of four reads the same through the shared
grammar, and the big ring is a balance of everyone with the same note, as it was:

| line | reads as | note |
| --- | --- | --- |
| `Balance long wave (1CCR, twos face in)` (dance 3691) | `form_long_waves{balance, who: twos}` | `1CCR` |
| `Balance long wave (NR)` (dance 8160) | `form_long_waves{balance, whom: neighbors, whomHand: right}` | |
| `Balance long wave (PR,ML)` (dance 12378) | `form_long_waves{balance, whom: partners, whomHand: right, whom2: role1s}` | |
| `Balance long wave (P0L,P-1R, women face in)` (dance 12454) | `form_long_waves{balance, whom: prevPartners, whomHand: left, who: role2s}` | `P-1R` |
| `Balance long wave (SRN2R, M1+W2 face in)` (dance 1122) | `form_long_waves{balance, who: firstCorners}` | `SRN2R` |
| `Balance wave of four (N2L,MR) (L;R)` (dance 11950) | `form_short_waves{balance, sides: nextNeighbors, center: role1s, centerHand: right}` | `(L;R)` |
| `Balance wave of four (PL,?R)` (dance 352) | `balance{who: everyone}` | `wave of four (PL,?R)` |
| `Balance big ring (forward; back)` (dance 12265) | `balance_the_ring` | `big ring (forward; back)` |

Agent's calls:

- The shapes are those three. A circular wave of four, a wave of seven and a
  diagonal wave that does not say which diagonal stay text, and so does a bare
  `Balance long wave`, as typed (rejected: a balance with nothing but the words
  of the wave before it).
- A long wave with no facing, or no hold, states neither (`who` is `unspecified`). A
  wave of four on a line of its own whose sides or centre don't read is a plain
  balance, since the app shows a `form_short_waves` that doesn't state them with
  robins in the centre and neighbors on the sides (rejected: the wave figure with half
  its dancers, which would name dancers the line does not).
- Joined to a wave of four just formed, the half that reads is in that wave's fields
  and the other is its note (`Balance wave of four (ON2R,WL)`, dance 17830: robins by
  the left in the centre, note `ON2R`). The app shows the unread half with the usual
  dancers there too, as it already does for a wave whose forming line names none
  (rejected: the wave and its balance as two steps).
- `M` and `W` are that role's hold in a long wave, as the maintainer ruled a couple's
  (`(1R)`, 14 December 2026), and `SRN` is `sameRoles`, as on a wave of four's sides.
- `M1+W2` and `man one and woman two` face in as the first corners, `W1+M2` and
  `woman one and man two` as the second: the Caller's Box glossary's own definition of
  the two.
- With a slide after it, a wave of four's balance is one `rory_o_more{balance}`
  with the slide, as one whose codes read is: `Balance wave of four (PR,?L)` and
  `Slide right (past P)` (dance 4571), with the codes as its note.
- Straight after the wave it names, the balance is that figure's, read part by part
  in the same way: `…; form wave of four with N3` and `Balance wave of four
  (SRN3R,2CL)` (dance 14181) are one `form_short_waves{balance}` with the second
  corners in its centre and the note `SRN3R`. Straight after a wave already
  balanced, it is a second balance (dance 11168). Where the wave
  is a figure and the two can't be one, as
  when a wave of four is followed by `Balance long wave (PR,WL)` (dance 494), the
  balance stays text (rejected: a balance beside the wave, which is one balanced
  wave as two steps). A balance that opens the next phrase is read the same way
  (dance 15052; "A wave that ends a phrase", below).
- After a forming line that stayed text (`Partner allemande left ?; form long wave
  with someone facing in`, dance 14536), or one that is the note of the figure before
  it (dance 2941), the balance is read, since no figure there is the wave.
- A balance whose codes do read stays text where it disagrees with the wave
  before it, as it did.

**An arch and dive by any two groups.** In the Caller's Box import, `Threes
arch, fours dive` is `arch_and_dive{who: threes}` with `fours dive` as its note, since the move has no
slot for the divers; ones and twos, and the two roles, are each other's divers and
need none. *The maintainer ruled the reading on 25 December 2026; agent's call:
only two whole groups, so `Ones arch, role2 two dive` and `Twos arch, ones dive and
cross over` stay text.* Typed entry reads `Threes arch, fours dive` without the
note, as it did.

**Wave-balance codes (survey family T2, #3023).** A balance line's code
reads where it names a dancer set the taxonomy holds. Who decided each:

- *Maintainer, 2026-12-13:* `Balance wave of four (SRNL,1R)` is `form_short_waves`
  with `sides` sameRoles, `center` ones, `centerHand` right; long waves take
  a `who`; a wave of two is a paired balance, `who` partners and the code's
  `hand` (`Balance wave of two (PR)`, `(PL)`), which reverses the earlier
  "stays custom". The line keeps the note `wave of two`, so the words survive
  where the display and the canonical text do not state them.
- *Maintainer, 2026-12-14:* `1C` and `2C` are the first and second corners
  (`firstCorners`, `secondCorners`), a wave's centre; a couple code on a long
  wave, `(1R)`, is that couple holding that hand in the wave (`whom` ones,
  `whomHand` right, `who` unspecified); `1CC` and `2CC` (contra corners) are
  not decoded until the maintainer rules; `Balance long wave for all in center`
  stays custom (the 2026-11-23 ruling, above).
- *Agent's call:* every other reading below.
  - A long wave's facing alone (`Balance long wave (twos face in)`) is
    `form_long_waves{who}`, and a couple code with a facing
    (`(1R, twos face in)`) is the hold with that `who`. The forming line
    (`form long wave (…)`) shares the
    decoder (`tcbLongWaveHolds`) but not these readings (`balanceReading`,
    off by default): its `(twos face in)` stays the note and its `(1R)` stays
    text.
  - `SRN` is `sameRoles` on a wave of four's sides only. It is not added to
    `tcbPassPeople`, which every decoder reads; a hey reads it through its
    own `_heyOnlyPassPeople` (rejected: the shared map, which would turn on
    every other decoder at once).
  - A wave of two with no subject reads `P`/`P1` (partners), `P2`
    (nextPartners), `P3` (thirdPartners), `O` (oppositeNeighbors) and `TB`
    by the dance's formation (text when it states none), with the facing
    words (`role2s face cw`, also `in`, `out`, `ccw`) after the note. A phantom
    (`Ph`), a mixer `P4`+, `P9`, `P0` and `P-1`, `N` and `ON2` stay custom, as
    do a `?` code and a second parenthetical (`(L;R)`) beside a code. The
    reading runs after the folds, so a wave of two before a swing stays
    its own `balance`; before a Rory O'More in the same phrase the fold takes it as it takes
    every balance wave, keeping the Rory's own `who` and slide and none of
    the wave's centre or sides (across a phrase boundary it stays its own
    balance) *(proposed by the agent and approved by the maintainer in the
    plan review of this change, chat, 2026-12-14, over teaching the fold the
    new codes; the issue does not record it)*.
  - A wave of two is not read on the sides of a `||` meanwhile.
  - A balance that reads a code first read here (a facing alone, a couple's
    hold, `SRN` sides, a corner centre) is not folded into a wave that cannot
    take every param it decodes to (`Form long wave in center` then `Balance
    long wave (twos face in)`, `Pass the ocean` then `Balance long wave
    (1R)`), nor into a wave whose stated sides or facing it contradicts: it
    keeps its own line, which the promotion reads as its own wave figure,
    except that a long-wave balance after a `form_long_waves` it disagrees with
    stays text. A balance that read before #3023 keeps folding as
    it did, dropping what the wave cannot take (`Form long wave in center`
    then `Balance long wave (P2R, twos face in)`); that older loss is not
    changed here *(agent's call; rejected: refusing every lossy fold)*.

The decode is a post-parse adapter step, kept in
`callersbox_wave_balance.dart` so the import and the two other surfaces read
one decoder. Typed entry and Re-check read these lines through
`tcbWaveBalanceFrontEnd`, a pre-recognizer that runs the same four decoders
(`tcbBalanceWaveAsFormMove`, `tcbBalanceWaveInPart`, `tcbRoleBalanceInWaveOfTwo`,
`tcbPairBalanceInWaveOfTwo`) on the line and returns that figure's move,
params and note. Before this, `Balance wave of four (NR,WL)` typed or
re-checked read as a balance of everyone with the line's words as the note;
it now reads as the import reads it
*(the maintainer approved reading these lines on both surfaces, and Re-check
for every source, in the plan review of this change, chat, 2026-12-14; the
issue does not record it)*.

  - The front end is passed to typed entry and Re-check only
    (`typedFigureFrontEnds`). The shared `figureFanOutFrontEnds`, which the
    CSV, Caller's Companion and export paths read, does not hold it, and the
    corpus golden's `fanOut` column is unchanged; only its `freeText` column
    moved, on the lines these decoders read *(agent's call; rejected: adding
    it to the shared list, which would change every consumer of the fan-out at
    once)*.
  - It reads a line that has a `(` and that the import's own gate reads: `balance`
    first (after at most one dancer word) and `wave` or `waves` as a word of
    its own, so `Balance-wave of four (NR,WL)` and `Balance long-wave (twos
    face in)`, which the decoders alone would take, stay as they were. An
    empty bracket (`Balance wave of four ()`) reads as the import reads it.
    `Balance wave of four` or `Balance long wave` with no code is not read
    (typed, it stays text, as it did). A line the decoders give no wave figure of its
    own (`for all in center`, a wave of four with a `?` code or `1CC`, a wave of two
    with a mixer's `P4`) is not given a wave
    reading: typed entry and Re-check read it as
    they did, which is the shared grammar's balance of everyone with the
    line's words as the note, or text. The import and Re-check of a Caller's Box
    dance read a wave of four and a big ring the same way (*A balance that names its
    shape*, above) and keep the others text *(agent's call; rejected: reading the
    bare lines too, which the issue does not ask for)*.
  - Re-check reads it on a top-level figure only, and not straight after a
    figure that forms a wave (`pass_the_ocean`, `form_short_waves`,
    `form_a_long_wave`, `form_long_waves`, or a custom line that leads with
    `form` and names a wave), where the shared grammar reads it: the import joins
    most such balances to that figure, which a stored line cannot do. A side of a
    meanwhile is not read either, as in the import *(agent's call; rejected:
    reading the line wherever Re-check finds it, which built a second formation
    after the first)*. In a Caller's Box dance the import's own pass decides
    instead, so a balance it would not join is read there (above, *Re-check of a
    Caller's Box dance*).
  - Typed entry reads each line on its own and has no figure before it, so a
    balance typed or pasted straight after `Pass the ocean` is a wave
    figure of its own: the user wrote both lines, and the guard the import and
    Re-check apply is for a source that already states the forming *(agent's
    call; rejected: a previous-figure parameter on `parseFreeTextFigureEntry`
    filled by the Add figures sheet, a change to the app's reading of text
    that the ruling did not ask for and that core's gates cannot test)*.
  - The Dance Organiser import calls typed entry for each sentence of its
    prose. It reads inside `withoutWaveBalanceReading`, so its figures are as
    before: no ruling reads a Caller's Box code in its prose, and it has no
    figure-before-it check *(agent's call; rejected: letting it read the lines,
    which would have changed an import nobody asked about)*.
  - `declineToCustom` keeps it inert on any other line; a front end with no
    recognizer would otherwise read every line through the shared grammar and
    win ahead of ContraDB's and Caller's Companion's readings.
  - A compound line joined with `;` (`Balance wave of four (NR,WL); swing`) is
    not read: the front end reads one figure, and the fan-out's check that
    demotes a note with a top-level `;` still applies to every other front end.
    The wave-of-two note `wave of two; (L;R)` is the front end's own joiner,
    which the check exempts for it alone *(agent's call)*.
  - Re-check reads these lines whatever the dance's source. The decode does not
    depend on the source (`wave_balance_surfaces_test.dart` holds import, typed
    entry and Re-check to the same move, params and note for every line).

The issue's survey counts (429 custom lines in T2: 113 waves of four, 140
long-wave lines, 113 waves of two) were measured on the corpus mirror and are
not re-measured here.

The two balance readings also apply to each side of a `||` meanwhile
(`Women balance long wave in center (L;R) || Men balance wave of two (R;L)`,
dance 2478). The figure before a
side is the figure before the meanwhile, never a sibling: the sides happen at
the same time. So a side's centre-wave balance straight after the same role's
`form long wave in center`, not yet balanced, stays custom, as it would at the top level
*(agent's call, 2026-12-10; the alternative, no figure before a side, would
make that balance a figure beside the wave it belongs to)*. The interlocking
reading is not applied to a side.

A long wave in the center whose line states no balance is stored with `balance:
false` (`withoutUnstatedWaveBalance`), as a slide is, since the move's default is
a balance and the Caller's Box writes one on the next line: dance 331's `Men walk
forward; form long wave in center || Women stay`, then `Balance interlocking long
waves in center`, is balanced once. The import does this last, when a balance has
been joined to the wave it belongs to, and Re-check of a Caller's Box dance does
it too *(agent's call; it also corrects 35 waves in 32 dances the import already
read, such as dance 135's)*.

**A side as a line of its own.** *The maintainer ruled* (23 December 2026) that a
side left as text is read again as the import reads the same words on a line of
their own, where that gives one figure or one sequence: `Men slide right (past M)
|| Women slide left (past W)` (dance 244) is two Rory O'Mores, `Twos lead up; turn
as couples` (dance 1235) up the hall ending with the turn, `Men walk forward; form
long wave in center || Women stay` (dance 331) a long wave beside the text, and an
either-or (`Women allemande left 1 // Men allemande right 1`, dance 10158) its
first choice with the other as the note. It runs after the two balance readings
and after a lender has been asked, with the same figure before it, and Re-check
of a Caller's Box dance reads a stored side the same way (`_sideAsLine`).
A side of several figures is one sequence of them, as a line is (next). *Agent's
call:* a list of passes stays text (`Grand right and left (PR;C3L;C2R;C1L)`, dance
1834), since a side has no count to divide among them.
*Measured* on the corpus: 43 dances, 55 lines.

**A line of steps.** *The maintainer ruled* (26 December 2026) that a line with
several figures imports as one sequence: `(8) Ones lead down through twos; separate;
cast up to place` (dance 985) is an English lead, a square's separate and a contra
cast, in one figure of 8 beats. `readTcbSteps` does it for a line that contra's
grammar leaves as text, and for a side of one. Each part between `;`s is read by
contra's grammar, then by the lenders, and every part must be exactly one figure:

- A step that names no dancers has the last couples or role named, where it reads
  with them: the ones who lead down are the ones who cast up. Partners, neighbors
  and two groups named together are not carried on *(agent's call)*: `Partner swing (in center); change places`
  (dance 17511) does not say who changes places, and neither does the sequence.
- Which way the dancers face (`face up`, dance 10795) goes with the step before, and
  steps the import joins across lines (`Ones lead up (past twos); turn alone`, dance
  18263) are one figure.
- A line English alone reads whole, as several figures, is one sequence of them too
  (`Face neighbor; clap (own knees; own knees; own knees; self; self; self)`, dance
  18837).
- A line contra reads as figures of its own (`Circle left 3/4; form wave of four`,
  dance 10229) keeps them.

*Agent's calls*, each taken over reading more lines:

- The first step holds the line's beats and the others 0, as a line's later figures
  do. A contra sequence is the sum of its steps (ADR-006 §5.5), so steps with no
  count get their moves' usual ones when the dance is next saved, and an 8-beat line
  becomes 16. Rejected: a count of the sequence's own, which contra does not have.
- The line stays text where a step forms a wave (`Ones cast off; go forward; form long
  wave in center`, dance 10701), since the next line's balance is that wave's and the
  wave would come twice; where a facing would be a step beside contra's figure (`Middle couple
  face up; ladies chain to neighbor`, dance 6565); where a step would keep its dancers
  only as its note (`Men turn single right; walk forward to neighbor`, dance 5915); and
  where there are more steps than a sequence holds.
- A `turn right` or `turn left` with no hand is the dancers' own turn, so it is not
  read as English's hand turn (`Partner lead down; turn right`, dance 15495) and the
  line stays text.

Re-check reads a stored line or side of text the same way, while the dance is a
contra: another form's dance does not take contra's own figures as steps. A step in a
titled block is not read so: its figures are the block's own steps. *Measured* on the
corpus: 95 dances; 107 lines and sides of text are read, 18 lines that were two loose
figures are one sequence, and the five body turns that were hand turns are text.

**A centre wave formed after a role's clause.** In `Men allemande left 1 &
3/4; form long wave in center` (dance 135) the wave clause names no dancers.
When the clause straight before it is an allemande or a do si do with one
role or couple as its subject (`role1s`, `role2s`, `ones`, `twos`), the wave
is that subject's: the men who turned in the centre form the wave there. After
any other move (`Ones swing; form long wave in center`) the wave keeps its
default *(agent's call, 2026-12-11: the corpus has this wording only
after an allemande, a do si do or a walk forward, and a swing or a chain does
not leave its dancers in the centre)*. Without this the wave took the
move's default, `role2s`, and the men's balance on the next line disagreed
with it and stayed custom; now Fold 4 folds it as it does for any wave with
that `who` *(agent's call, 2026-12-10; the alternative was keeping the
default, which gives the wave to the other role)*. `N2 men` (`nextRole1s`)
gives the wave to the role1s: the maintainer's ruling, 2026-12-11, "N2 men is
the Callers Box wording for next role1s. Yes, the long wave goes to the
role1s." `N2 women` (`nextRole2s`) gives it to the role2s by the same reading
*(agent's call, not ruled)*. Any other subject (`partners`) is not carried, a
wave clause with its own subject keeps it, and a clause kept as a note between
the two stops it. The reading belongs to the Caller's Box front end, so the
readers that split a line and try every front end (`parseFigureLinesFanOut`)
reach it too: typing a figure, call shorthands, CSV import, Caller's Companion
import, and the plain-text export's check that joined figures read back
*(agent's call, 2026-12-11: the wording means the same wave wherever it is
read)*. Re-check does not: it reads a line whole, never
splitting it at `;`. The folds after it are the Caller's Box importer's only.

A role's balance with a one-hand code of its own (`Ones balance long wave in
center (1R)`, `Women balance long wave in center (WL)`) folds into that role's
centre wave, and the code is kept as the wave's note, `(1R)`: the maintainer's
ruling, 2026-12-11, "Yes", keep the code as the note. A two-hand code
(`(R;L)`) or a code naming other dancers still keeps the balance custom.

**A centre wave that ends a phrase.** A 0-beat `form_a_long_wave` that is the
last figure of its phrase (`Men allemande right 1 & 1/4; form long wave in
center`, dance 953 A1), followed by its own role's balance as the first figure
of the next (`Men balance long wave in center`, A2), moves into the next phrase
as one `form_a_long_wave` with `balance: true` and the balance's beats; the
allemande stays where it was. The maintainer's ruling, 2026-12-11: "in this
case the allemande would remain in B1 but the form long wave would move to the
B2 to join the balance - this is preferable to multiple "form long/short
waves" lines where the first one is a 0 beat form-a-wave figure and the
immediately following line is the same wave but with a balance." The wave
takes no beats, so no section moves. The pair stays apart when the balance is
another role's or names none, when the wave is already balanced, when the wave
has beats of its own (`(2) Men walk forward; form long wave in center`, dance
15285), and when an empty phrase lies between them *(these last three limits
are agent's calls, 2026-12-11, not the ruling's: each keeps a pair the
ruling did not describe custom rather than guess)*.

**A wave that ends a phrase.** A 0-beat `form_short_waves` that is the last
figure of its phrase (`Petronella turn; form wave of four`, dance 10434 A1),
followed by its balance as the first figure of the next (`Balance wave of four
(NR,WL)`, A2), is one balanced `form_short_waves` in the next phrase: the
maintainer's ruling, 27 December 2026, "These should be one figure, included in
the phrase where the balance happens". Whether the two are one wave, and what the
figure takes from each line, is Fold 4's decision, as within a phrase
(`_foldShortWaveAcrossPhrases`), so the pair the forming line names wins (`form
wave of four with N2`, dance 18416). The pair stays apart when the wave has beats
of its own (`(2) Form wave of four with N2`, dance 6161), which the fold would
move into the next phrase, and when an empty phrase lies between them *(agent's
calls, the limits the centre wave has)*. A wave that is the last step of a titled
block (`Right and left by:` … `(2) Women pass left; form wave of four`, dance
6417) leaves the block, which keeps its title, beats and other steps where two or
more are left. A `pass_the_ocean` that ends a phrase stays there *(agent's call)*.
A wave that ends the dance, whose balance opens it the next time through (dance
18416), stays two figures: the import folds no last line into the first *(the
maintainer's ruling, 27 December 2026)*.

Here and within a phrase, a forming line's note that only names who is in the
center (`form wave of four (men in center)`, dance 1000) goes once the balance has
put them in `center`.

**A group's slide alone** (maintainer's ruling, 2026-12-10: a one-role slide
reads as that role's Rory O'More). `Women slide right (past W)` on its own
line, which no balance-wave fold took, becomes `rory_o_more` with that role
as `who`, the slide's side, the bracket as the note, and `balance: false`
stated (the move's default is a balance, which this line does not have). It
is the slide the balance-wave fold reads, under the same rules: the bracket
names no one, `each other`, or a dancer of that role, and a couple's
(`Ones slide right (past P)`) names their partner. `;` clauses after the slide
that only say which way the dancers face or what they form join the note
(`Men slide right (past M); face next; form diamond`, dance 150, *agent's
call*). The fold still takes the
slide when a balance wave precedes it. The slide stays custom straight after
a wave whose stated centre is other dancers *(agent's call)*. The pass runs
with the centre-wave balances above, over the whole dance.

**Tagging the line after a hall walk.** `"Tag the line": as couples, trade while
facing down; individually, turn alone` (dance 10175) and `Tag the line (Face
center; pass through two across); face up` (dance 4367), each a counted line
straight after a walk down the hall, are that walk's `ender: slidingDoors`, with
both lines' beats: the maintainer's ruling, 27 December 2026, "Tag the line is the
'sliding doors' ender". *Agent's calls:* the walk's note is `Tag the line`, the name
a dance's calling notes use (13 of the 23 dances' do), and in the second wording
`Tag the line (Face center; pass through two across)`, another way to the same
places; a walk up the hall would take the ending too, though no dance has one. A
line that isn't the whole figure stays text: a trade with no turn alone (dances
18636 and 12616), a `1/2` (dance 17596), a `Modified` one (dance 16172). So does one
after anything but a walk. Where a turn as couples closes the line instead (`…; N3
neighbor turn as couples`, dance 16776), the walk ends `turnCouple`, as it did, now
with the trade as its note.

**Two-line give and take.** `<role> go forward` followed by `<role> bring back
partner` (or `neighbor`), the same role on both lines, folds into one
`give_and_take` with that role as `who`, the brought-back dancers as `whom`,
and both lines' beats *(2026-11-24, Hudson: "some of these are probably just
give+take"; folding every such pair is the agent's call)*. Any other pairing
stays as it was.

**Supporting recognizer change.** `form (a) wave of four [with <dancer>]` — TCB's
dominant forming wording (~1,000 clauses) — now structures as `form_short_waves`
(the `with` tail sets `sides`), so the explicit-forming merge can actually fire.
`form new wave …`, `form diagonal/intersecting/interlocking …` and other wave
sizes still degrade to custom.

**Measured effect** (real adapter over the full mirror, 20,516 parseable dances):
unrecognized figures 24,775 → 22,272 (−2,503), structured share 76.24% → **78.69%**;
every forward-merge move's count is unchanged or higher (none lost a balance);
and **per-dance beat totals are byte-identical for all 20,515 dances**, so
`deriveSections`' cumulative section placement cannot drift.

## Error handling & testing

- Every stage yields structured errors with source context (never stack-trace
  UX); errors carry typed codes (`ImportErrorCode`); messages are
  diagnostic-only, never rendered. Partial batch failure imports the rest and
  reports.
- Adapter test fixtures (`test/imports/`): one real TCB JSON file
  (`support/callersbox/right_where_we_belong_19001.json`) plus inline TCB JSON
  in `callersbox_adapter_test.dart` (ids 1, 1006, 10882); ContraDB HTML
  captures under `support/contradb/`; hand-built `FmpDatabase` fixtures from
  `support/fmp_fixture_builder.dart` — the CC demo `.USR` is not in the repo
  (see §2), and `callers_companion_usr_real_file_test.dart` skips without a
  local copy; synthetic edge cases inline (`(0)` beats, non-standard
  `PhraseStructure`, non-`full` permission stubs, windows-1252 search pages).
- Round-trip property: export→import of our generic JSON is identity.
