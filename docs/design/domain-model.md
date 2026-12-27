# Design: Domain model

*Roadmap item 1.7 · v0.1 (2026-07-10). Draws on docs/research/. Implemented as a
pure-Dart core package (no Flutter imports) per ADR-001.*

## Principles

1. **Canonical in storage, dialect at display.** All figure/role/move terms are
   stored canonically; user dialect is presentation (see design/dialect.md).
2. **Structured figures with named parameters.** No positional parameter arrays
   (ContraDB pitfall). Every persisted structure carries a schema version.
3. **Contra first, forms extensible.** `DanceForm` discriminates; figure
   taxonomies are per form, so English country dances (ADR-006) and squares
   (ADR-007) each have their own without schema surgery.
4. **Provenance everywhere.** Imported data keeps its source, external ID,
   permission/license, and import time. (The raw source payload was dropped
   at schema v21, #781 — see [Provenance](#provenance) below.)
5. **Soft delete over hard delete** for user-visible entities. The current
   contract covers all twelve syncable kinds: schema v25 (#898) introduced
   tombstones for the original eight, schema v34 added them for difficulty
   levels, the glossary's two tables were created with them in schema v40
   (#709), and event rules in schema v42 (#2340); see the delete model in [storage.md](storage.md).

## Entity overview

```mermaid
erDiagram
    Dance }o--o{ Choreographer : "authored by"
    Dance ||--|{ Figure : "ordered list"
    Dance ||--o{ DanceLink : "sources/videos/related"
    Dance ||--o{ CustomFieldValue : has
    CustomFieldDef ||--o{ CustomFieldValue : defines
    Dance }o--o{ Tag : tagged
    Dance }o--o| DifficultyLevel : "classified as"
    Dance ||--o| Provenance : "imported from"
    Program ||--|{ ProgramSlot : "ordered slots"
    ProgramSlot }o--o| Dance : "references (nullable)"
    Program }o--o| Venue : "held at (by id)"
    Program }o--o{ EventRule : "applies (by id)"
    EventRule }o--|| SavedSearch : "which dances"
```

## Entities

### Dance
| Field | Type | Notes |
|---|---|---|
| id | UUID | |
| title | string, required | |
| authors | ordered refs → Choreographer | multiple; "Traditional"/"Unknown" are real Choreographer rows |
| form | enum `DanceForm` | `contra`, `ecd` (English country dance, ADR-006) or `square` (ADR-007); each has its own taxonomy, formations and fields |
| alternateTitles | string[] | other names the dance is known by, in the order entered; shown under the title and found by a title search |
| formation | `Formation` value | see below |
| mixer | `bool`, default `false` | dancers change partners each time through; a flag orthogonal to `formation` — see below |
| progression | enum | none/single/double/triple/quadruple/other |
| phraseStructure | string, default `""` | empty = standard 4×16-beat (A1 A2 B1 B2); otherwise one or more ordered `phrases*bars*beatsPerBar` components, e.g. `6*8*2` or `3*8*2 + 1*4*2`, or named phrases for an English dance, each component prefixed `A:`, `B:` or `C:` (`A:2*4*2 + B:1*8*2`; all named or none, each name once, each played once or twice; labels `A` for once, `A1` `A2` for twice; ADR-006 §9.2 point 8), each number ≤ 1000, ≤ 64 components, ≤ 1000 phrases and ≤ 1,000,000 beats in all (larger values are rejected at parse; an out-of-bounds value already stored loads as the standard structure); section labels derive from each component's beat boundaries |
| figuresSource | `FigureSource`, a sealed type | the transcription. `DecodedFigures` holds an ordered `Figure[]`; `UnreadableFigures` holds the stored text verbatim when it cannot be decoded (#1347, landed in #1382). Sealed so the second case cannot be read as an empty list by accident, which is the whole point of it. The `Dance` constructor still takes `figures: Figure[]`. See design/figure-taxonomy.md |
| hook | string | one-line "why call this" description |
| callingNotes | text | teaching/history notes, dialect-aware free text |
| walkthrough | text | a step-by-step walkthrough, kept apart from the shorter `callingNotes` |
| status | enum | `active` / `deprecated` / `broken` / `draft` / `variation`. The first three mirror TCB; `draft` and `variation` are app-local additions (#1121) |
| difficultyLevelId | UUID-like stable ref → DifficultyLevel, nullable | `null` = unspecified; separate from `mixedLevel` |
| mixedLevel | `bool`, default `false` | the dance spans the difficulty scale rather than sitting at one level |
| rating | `int?` | 1 to 5, higher is better; `null` = unrated |
| composedOn, revisedOn | `PartialDate?` | when its author wrote and last revised it, at whatever precision is known; distinct from the record's own timestamps |
| sourceCitations | ordered `SourceCitation[]` | the published sources it appears in, each with an optional page and number; distinct from `links` |
| meter, musicalKey | string, default `""` | the tune's written meter ("3/2") and key ("G minor"), as typed (ADR-006 §12, F3). Where the meter states one meter and the dance states no `beatsPerBar`, an English dance whose phrases agree counts its bars by it (`danceBeatsPerBar`) |
| barnesReference | string, default `""` | where the tune is printed in the Barnes books ("BIII p. 92", or "NiB"); English dances only (`formHasBarnesReference`), never parsed |
| beatsPerBar | `int?` | how many beats (steps) a bar of an English dance is counted in, as its source states it, from 1 to 12 (`ecdMaxBeatsPerBar`); `null` = not stated. Outranks the meter in counting the dance's bars (`danceBeatsPerBar`, ADR-006 §5.5), and the editor sets the phrase structure's beats per bar to it. English dances only (`formHasBeatsPerBar`): the constructor reads a value out of range, or on another form, as `null` (#2970) |
| tempo | `int?` | an English dance's tempo, a whole number of beats per minute from 30 to 300 (`kMinDanceTempo`..`kMaxDanceTempo`); `null` = not stated. English dances only (`formHasTempo`): the constructor reads a value out of range, or on another form, as `null` (#2969) |
| interpreterIds, interpretedOn | ordered refs → Choreographer; `PartialDate?` | who reconstructed the dance from its original publication, and when, as ECD dances often are; stored for every form |
| squareKind, repeatOrder, repeatOrderText, newPartner, newPartnerText, singing, freeForm | enums, strings, `bool`, `bool?` | a square's record: main part, break or patter; how the main part repeats; who the new partner is; whether it is a singing call; whether it is free-form patter (`null` follows the kind). Kept for every form, so changing the form and back loses nothing; they mean something only for a square (ADR-007 §8.1) |
| tunes | string[], derived from `tunesSource` | suggested music. `tunesSource` is a sealed `TunesSource` on the same pattern as `figuresSource`: `DecodedTunes` holds the list, `UnreadableTunes` holds the stored text verbatim when it cannot be decoded (#1347, landed in #1391). The `Dance` constructor still takes `tunes: string[]` |
| customFields, tags, links, provenance | | see below |
| createdAt / updatedAt / deletedAt | timestamps | deletedAt = soft delete |

**Calling history** is derived (a query over ProgramSlots), not stored on the
dance. Optional settings (Settings ▸ Program ▸ Calling history) narrow the base query (each gates it,
AND-combined, and the per-dance counts stay in lockstep with the detail
history): *Require "mark performed"* restricts it to performed slots (off by
default, so the base includes unperformed slots), and *Track calling history for
all callers* (off + a default caller set) restricts it to programs whose host
caller matches that default caller (trim + case-insensitive; issue #583) or
whose host caller is unset (#850); *Require an event date for calling
history* (off) leaves out programs with no event date. Whatever the settings, an alternate slot
(`isAlt`) counts only once it is marked performed, while a primary counts as
soon as its program contains the dance (maintainer ruling, 2026-10-28). The
count, the Called filter, the detail history, venue repeats and the Last-called
sort share these SQL predicates from `calling_history_scope.dart`; half stats
apply the same alternate rule in Dart through
`ProgramSlot.countsTowardCallingHistory`.

A call is dated by its program's `eventDate` when the program has one, else by
the slot's `performedAt`, else by the program's `updatedAt`
(`DanceCallingRecord.effectiveDate`, and the same `COALESCE` in the history
order, last-called and the Last-called sort). `performedAt` is therefore a
"called" flag whose time matters only for an undated program: marking slots
days after the event, or past midnight during it, does not move the call, and
re-dating a program moves its history with no data migration (GIG-2,
maintainer decision 2026-10-29).

Four performance-tracking settings (`CallingHistoryTracking`, maintainer
2026-11-05) change only which slots carry a date, never which slots count. The
history order and Last called give a slot no date when "ignore undated" or
"ignore not marked performed" is on and the slot fails it
(`DanceCallingRecord.orderingDate`, `callingHistoryDateSql`): the slot stays in
the list and in "called ×N", sorts after every dated one, and gives Last called
nothing. A recency window uses `callingHistoryRecencyDateSql`, which applies the
same `COALESCE` but only to a slot that is eligible (dated if recency requires
an event date, performed if it requires performed), so the `updated_at` fallback
is reachable only with "recency only counts dated programs" off. The two global
gates (`require_event_date_for_history`, `require_performed_for_history`) still
decide what counts and override all four.

### Figure (value object, not a table-per-move)
```
{
  schemaVersion: 1,
  move: "swing",              // canonical move id from the form's taxonomy
  params: {who: "partners", prefix: "balance", beats: 16},  // NAMED params
  note: "scoop them up",       // optional, dialect-aware free text
  progression: true?           // marks progression point(s)
}
```
- `custom` move: `{move: "custom", params: {text: "...", beats: n}}` — the
  searchable free-text fallback; text is canonicalized on input.
- **Lines that aren't steps**
  ([ADR-014](../adr/014-lines-that-are-not-steps.md) §3): a `custom` entry with
  a `lineKind` param is a `heading`, a `comment` or a `diagram`:
  `{move: "custom", params: {text: "Part 2", beats: 0, lineKind: "heading"}}`.
  A diagram also has its picture in `drawing` (up to `kMaxDrawingLength`,
  **4,000** UTF-16 units), and its `text` is the caption, or exactly "Diagram"
  when there is none. Only `text` follows role words: `drawing` is never
  reworded or trimmed.
  - **`FigureLines.isStep` is the one test for "is this a step"**
    (`model/figure_line.dart`), with `figures.steps` for a list of the steps
    alone. Whatever counts, times, searches or compares figures asks it.
    `app/test/figure_line_readers_test.dart` counts, file by file, where the
    app, core and Rubric read a dance's whole list by name, and fails when a
    count changes. It doesn't follow a list that is handed on.
  - **The marker decides, not the beats**: such a line takes no time even with a
    count from an older build (`countedBeats`), and never moves a later step.
    A `lineKind` this build doesn't know reads as plain free text.
  - Only a dance's own top-level list has these lines. In a container, a
    shorthand, a compound or a figure of your own the marker is ignored
    (`FigureLines.asStep` for a child read on its own). The editor won't put
    a line in a container, or turn one into a container.
  - A heading or a comment with no words, or a diagram with no picture or
    caption, holds nothing unless it has a note or teaching text, so
    the editor doesn't save it and an import drops it
    (`withoutEmptyLines`), a share file's included. Restoring a backup and
    Device Sync copy every line, that one too.
  - **Every surface that lists a dance's figures shows each as what it is**:
    `FigureLineView` on screen, `program_figure_widgets.dart` and
    `calling_card_pdf.dart` in print, and `figureLineToText` in the text and
    spreadsheet exports, whose importers read it back
    ([imports.md](imports.md#headings-comments-and-diagrams-in-an-exported-text)).
    `PhraseHeadingWalk` says which entry a phrase label prints above, for
    `phraseHeadings` and the dance editor's rows: a phrase's first step, and
    again the first step after a heading, the first of a passage left out of the
    count, and the first counted step after one, never one of these lines.
    `FigureSteps.stepNumber` is a figure's number, with these lines left
    out.
  - The editor makes them, one at a time or from pasted text, and the text
    import makes a heading of a Markdown heading over figures. `figureAsLine`
    makes one of a stored free-text step, in the editor's row menu and in
    Re-check (`readsAsHeading`, `DanceRepository.applyImportRecheck`).
- **A step can be left out of the count, and keep its author's phrase label**
  (ADR-014 §5 and §6). Any top-level step, a container among them, may carry two
  more params: `uncounted: true`, which adds nothing to the dance's length, and
  `phraseLabel`, one line of at most 50 characters.
  - **Read them through `StepMarks`** (`model/step_marks.dart`): `isUncounted`,
    `isCounted`, `phraseLabel`. All are false or null on a heading, a comment or
    a diagram. On a container's child they mean nothing, and `FigureLines.asStep`
    takes them off. `countedBeats` is what a figure adds to its dance's length,
    and `stepBeats` how long it takes when danced.
  - **`TuneWalk` is the one place that knows the label rules**
    (`model/tune_place.dart`). It goes through a list in order and says where in
    the tune each entry is and which label it shows. `deriveSections`, the
    program matrix, the dance editor's rows and the importers all walk with it.
  - A label that names a phrase of the tune moves the place to that phrase, and
    any other moves nothing. A passage left out of the count has a place of its
    own, which starts with the phrase of the last counted step, and moves nothing
    after it.
  - Whatever puts one or more steps in place of a stored one passes its marks on
    (`withMarksOf`, `withMarksOfReplaced`): each is left out if it was, and the
    first gets the label.
  - `withNeededPhraseLabels` keeps, of the labels a source gives, only those that
    wouldn't be shown without being stored.
  - The dance editor sets both, on the rows of a dance's own list:
    `DanceEditorController.setUncounted` marks a step, or the steps under a
    heading or a comment, in one edit, and the open row has a field for the label.
    A row keeps them whatever is typed in its place. `FigureDraft.canGroup`
    refuses two rows that differ in the mark, or a second with a label;
    `FigureDraft.group` gives the group what the first had, and `passMarksTo`
    gives it back.
  - `TuneCount.leftOut` lists what is left out of a count, for the total: each
    stretch of such steps, with where it starts.
  - A text or spreadsheet the app exported brings them back
    ([imports.md](imports.md#a-steps-own-label-and-not-counted-in-an-exported-text)).
- `meanwhile` container (#590): `{move: "meanwhile", params: {beats: n,
  figures: [<sub-figure>, …]}}` — a first-class **simultaneity** figure. It
  groups **≥2** concurrent sub-figures (nested in `params['figures']`, each
  encoded with the **same** figure codec, recursively) that share **one** beat
  count (`params['beats']`, the authoritative total for section math — a
  sub-figure's own `beats` is display-only and never counted). It is
  **non-fabricating**: it records only "these happen at once," never a
  synthesized combined move. Issue #295 took this further: the previously
  fused `allemande_orbit` move was **retired** and its "X allemande while Y
  orbits" figure is now modeled as exactly such a `meanwhile[allemande,
  orbit]` container (with `orbit` promoted to a first-class move), so the
  simultaneity is recorded structurally rather than as one synthesized move.
  Structural caps: at most `kMaxMeanwhileSides` (**6**) children; a container
  may contain containers of the other kinds, one level deep. Same-kind and
  deeper nesting is rejected. Rides
  `figures_json` **additively** (like `customOrigin` / `assumedSubject` /
  `walkthroughOverride`) — **no `figureSchemaVersion` bump**. Because it is one
  flat list element, `deriveSections` counts its shared beats exactly **once**,
  and the search indexer **flattens** it so each concurrent side stays
  individually matchable (`filterByMove` + FTS). Untrusted on the import path:
  the archive/.ccshare sanitizer recurses into every nested side (scrubbing
  free text) and enforces the container depth + child-count caps
  defensively (drop invalid nesting, never throw).
- `modifier` container (#1198): `{move: "modifier", params: {beats: n,
  figures: [<core>, <modifier>, …]}}` — an ordered **composition** figure. The
  first child is the core action and each later child is a modifier rendered
  gerundively (an English movement may instead read "with a mad robin" or
  "turning right hands across", by its own wording: ADR-006 §5.6, #2945);
  the container's shared `beats` is authoritative for section
  math. Its children use the same recursive codec and remain structurally
  distinct from the concurrent sides of `meanwhile`. The importers build one
  from an `A while B` line when `A` is a whole-set core (`long_lines`,
  `forward_and_back`, `slice`) and `B` a `roll_away` or `give_and_take`
  (#1415, `whileModifierContainer`), and from a Caller's Box `Slice …; …
  give-and-take …` line or hole-in-the-wall trade (`tcbNamedModifier`,
  `tcbHoleInTheWall`, the maintainer's rulings on the T6 survey,
  2026-12-12).
  The `while` reading applies only when no whole-line recognizer already resolves the line
  and the split is well formed (two non-empty sides). Otherwise the existing
  reading stands: a `while` line splits into a `meanwhile` when
  either side reads as a figure, a
  Caller's Box one only when both sides read (else it stays custom), and a
  degenerate split
  (`while B`, `A while`) is left unchanged.
- `sequence` container: `{move: "sequence", params: {beats: n, figures:
  [<step>, …]}}` — an ordered run of **2–4** figures (`kMaxSequenceFigures`)
  danced one after another and shown on one line. Ordinary sequence is still
  the order of the dance's figure list; this container exists so a run can
  stand where one figure must, most often one side of a `meanwhile` ("ones
  balance and swing while twos box the gnat, pull by right, and orbit
  clockwise ½"). As for the other kinds, `params['beats']` is the count
  section math reads, but the editor keeps it equal to the **sum** of the
  steps' own counts: a step shows its own Beats field and the container shows
  only the total. That total must fit **the phrase it starts in**
  (`PhraseStructure.phraseBeatsAt`, 16 for every phrase of the standard
  structure; a sequence may start partway through that phrase and run over its
  line, so long as it is no longer than the phrase): the editor will not
  group, convert, ungroup into, or add a step past it. Until 23 November 2026
  the limit was the dance's longest phrase, which let a sequence overrun a
  shorter one unflagged; the maintainer changed it. Editing
  a step already in the sequence (its move or beats) or the phrase structure
  is not blocked, so `deriveSections` adds a `sequence_exceeds_phrase` warning
  for any sequence, top-level or nested, that is longer, and the dance can
  still be saved. A shorthand that expands to a sequence drops an inline count
  (`bs (20)`), as one expanding to several figures does. One importer builds
  a sequence: The Caller's Box, for a named compound block whose children all
  structure (`(8) Neighbor flutterwheel:` over its indented parts), titled
  with the block's name; see [imports.md](imports.md) §1. ADR-006 §5.4
  originally proposed no sequence container; it was added for contra on the
  maintainer's request in the PR that introduced it. ADR-006, accepted in
  November 2026, adopts it for ECD, with a variant whose steps may carry no
  timing of their own under one span the sequence states (ADR-006 §5.5,
  #2269), which ADR-007 Q10 opens to squares (`formHasSequenceSpan`); a
  contra sequence counts its steps.
- Containers accept 2–6 children (2–4 for a `sequence`) and may nest a
  container of **another** kind exactly once — for example `meanwhile →
  sequence`, `sequence → modifier` or `modifier → meanwhile`. Same-kind
  nesting and deeper container nesting are rejected by the model and dropped
  by tolerant decoders; ordinary leaf figures may appear at either level. This
  bounded rule applies consistently to persistence, archive sanitization,
  editing, and derived indexing.
- **Container title**: any container may carry an optional name in
  `params['title']` (`containerTitleKey`), read through
  `Figure.containerTitle`: a caller-meaningful name for the group
  ("flutterwheel") that every render, canonical included, shows before the
  group's own line as `"<title> - <rest>"`. It is single-line, at most
  `kMaxContainerTitleLength` (**80**) UTF-16 units, and normalized
  (whitespace collapsed, trimmed, clamped, never rejected) by the container
  factories and the codec; a blank one is not stored. It lives in `params`
  rather than as a `Figure` field so it is additive for older builds, whose
  codec and Device Sync carry a container's params through untouched (they
  keep it without showing it). A `title` param on an ordinary figure is never
  read as one. When two dances' figures are compared
  (`figuresCanonicallyIdentical`, `diffFigures`), a top-level sequence counts
  as its steps, so grouping or naming figures alone never makes a dance a
  "variation" (the maintainer's decision, made with container titles). A meanwhile
  whose sides are all text counts as the one line it makes, `A || B`. Headings,
  comments and diagrams are left out of that comparison, as notes are. A
  sequence with a destination (below) stands whole, since where the group
  ends belongs to no one step.

  The editor saves a title through the same role-word canonicalization as a
  figure's note and a custom figure's text, and shows it back in the reader's
  dialect. The change that added titles decided this, not the maintainer:
  a title names choreography, figure-like text that sits on the figure's
  line, and the Caller's Box importer already stores the names it titles with
  through `scrubFigureText` ("Open role2s chain to neighbor"), so a typed title
  and an imported one read alike in every dialect. The alternative, storing a
  typed title verbatim as dance titles are (#613), was rejected because an
  imported title would then follow the reader's dialect and a typed one would
  not. The cost #613 avoids for dance titles is accepted here: a title using
  a role synonym as an ordinary word, such as "Lady Walpole spin", is stored
  as "role2 Walpole spin" and reads "robin Walpole spin" under Larks/Robins.
  The editor's length limit measures a title after that rewrite, so Save
  never shortens what was typed. It is a name, not choreography, so the figure-diff
  key (`figureCanonicalKey`) leaves it out, as it does notes.
- **Container destination** (ECD taxonomy v2, #2875): in an English dance a
  container may say where the whole group ends, in its `params` beside its
  title: `destination`, with `destinationOf` beside `placeOf` and
  `destinationText` beside `custom` (`container_destination.dart`), ECD's
  destination values without cast's `top` and `bottom`. Read it through
  `containerDestinationOf`, which reads a value outside that list as none;
  it is kept, and the editor shows it as nothing chosen. Every render, `renderCanonical` included, adds ", " and the
  destination's words after the group's whole line (a title still opens
  it), so it is found by typing; a wording override
  replaces it with the rest of the display line. A child keeps its own
  destination. It is additive like the title: no container stored before
  has one, so no index row changes, and an older build keeps one without
  showing it. Unlike the title, it counts in `figureCanonicalKey`, keyed as a
  movement's destination is (`statedContainerDestination`), and a top-level
  sequence with one stands whole in `figuresCanonicallyIdentical` rather
  than as its steps; a group-wide one is first compared on the group's last
  step where that step's move takes it, as 0.11.2's line reader stored it
  (the implementer's calls). Only the editor of an English dance offers it,
  and only the ECD line reader writes one (the maintainer's rulings of 13
  December 2026); the editor of any dance shows a stored one, so it can be
  cleared; every renderer reads a stored
  one, whatever taxonomy it has, because the repository renders with
  `shippedTaxonomies.anyForm`. Structured filters do not see it: they read
  one row per leaf figure. Ungrouping a group moves its destination onto its
  last child (a modifier's core, where the line reader puts it), and
  collapsing a group to one side moves it onto that side, when the child
  states none and, for a movement, its `destination` offers the value and
  it has the param that holds a `placeOf`'s dancers or a `custom`'s words
  (`moveContainerDestinationOnto`). A destination that reads as no words
  does not move. Otherwise it goes with the group, as a title does. The
  maintainer agreed to the move on 13 December 2026, answering the report
  on #2933; when it moves is the implementer's call.
- **Display convention** (#594): every human-facing render
  (`FigureRenderer.render`/`renderVerbose`/`renderSummary` — the dance detail
  table, Perform, plain-text export, and PDF export all use these) joins a
  `meanwhile` container's sides with the caller-facing word **"while"**
  ("Larks allemande left 1 while Robins orbit clockwise ½"; 3+ sides chain the
  same separator). A `sequence` joins its steps as an English list — "A and
  B", "A, B, and C" — and a step whose stated subject (`who`) repeats the
  previous step's drops it, so the line reads "ones balance and swing".
  `renderCanonical` is **untouched** — it still joins sides
  with the structural `meanwhile` move id (`sequence` for a sequence, every
  step in full), so the dedupe/FTS key stays byte-stable. A titled container
  opens every render, `renderCanonical` included, with `"<title> - "`, so its
  name is searchable; no container stored before titles has one, so no
  existing index row changes. Every surface reads the shared beat count once from
  `deriveSections`, so the pair never double-counts on screen or in export.
- Section labels (A1/B2…) are **derived** from cumulative beats +
  phraseStructure, not stored — keeps reordering/beat edits consistent. The one
  exception is an author's own label on a step, where the derived one would
  differ (`phraseLabel`,
  [ADR-014](../adr/014-lines-that-are-not-steps.md) §6).

### Formation
Canonical enum (`FormationShape`) **plus** an optional free-text `detail`.
Enum-with-detail avoids ContraDB's regex-over-free-text weakness while never
losing information. Each form offers its own shapes (`offeredFormationShapes`):

- **Contra:** the TCB vocabulary (duple improper/progressed improper/reverse
  progression improper/becket(cw|ccw)/proper/indecent…, triple minor, 3-face-3,
  4-face-4, circle mixer, Sicilian circle, scatter mixer, longways, triplet,
  grid, quadruplet, other).
- **English country dance:** duple minor, triple minor, two-couple set,
  three- to six-couple longways, longways, circle, Sicilian circle, square set,
  other (ADR-006 §12, F2). An English formation also says whether the dance
  **starts improper** (`Formation.improper`), apart from its shape; the flag is
  cleared for any other form (`formHasImproperFlag`), whose shapes already say it.
  It can also state what no shape does, such as which couples are improper or a
  set of eight (`Formation.fields`, ADR-009). The dance editor's **More about
  the set** panel sets that, and `formationSetLabel` adds it to the formation
  wherever one is shown; search finds a dance by its shape
  (`FormationFilter`) or by any of these fields but the finishing order (`EcdSetFilter`).
- **Square:** square set, circle (a Southern big circle or big set), other
  (ADR-007 §8.1).

A stored shape outside its form's list is still read and shown.

### Mixer
A `bool` flag (default `false`) marking a dance in which dancers change
partners each time through the sequence. It is **orthogonal to `formation`**, not
a formation value — the same argument as `mixedLevel` sitting beside `level`
rather than becoming a level. The corpus proves the two axes are independent:
over the 24,107-file Caller's Box mirror, 830 dances have `Mixer? = Yes`, of
which only 654 are in a mixer-named formation and **176 are in some other
formation** (Duple Minor - Improper, Becket, Triplet, Three Facing Three, Circle
of Threesomes, …); conversely **628 dances in a mixer-named formation are NOT
mixers — 589 of them Sicilian Circles**. Adding a `mixer` value to the formation
enum would therefore be wrong in both directions, so mixer is a separate boolean,
exactly as The Caller's Box models it (schema v24, issue #732).

### DifficultyLevel
`id, label, position`. A collection-owned vocabulary for dance difficulty
(schema v34, issue #1200), replacing the fixed enum. New collections seed
immutable IDs for Beginner, Intermediate, and Advanced; custom entries receive
generated UUIDv4 IDs. A dance stores only its selected `difficultyLevelId`, so
renaming or reordering a vocabulary entry does not rewrite dances. A level
cannot be deleted while any live dance refers to it; a dance in Recently deleted
does not count (the maintainer's trash-policy decision, 2026-10-29), and keeps
its reference to the tombstoned level. A full backup sends such a dance without
its level; a program share does too for a custom level, while a shipped level
still resolves through `DifficultyLevel.knownForId` and travels.

### Choreographer
`id, name (unique), website?, notes?, email?, location?, deceased`. Imports create near-duplicates ("Gene
Hubert" vs "Hubert, Gene"); the Authors manager (Settings ▸ Collection ▸
Dances ▸ Authors) renames, merges and deletes them
([tags-and-people.md](tags-and-people.md)).

### Venue
`id, name, address1?, address2?, city?, stateProv?, country?, postalCode?,
plus4?, website?, sponsor?, eventName?, time?, genericSchedule?, price?, notes?,
contact1{Name,Phone,Email}?, contact2{Name,Phone,Email}?` (schema v14). A
first-class reusable entity faithful to CC's `Venue` table (minus its FileMaker
plumbing); many programs reference one venue by `Program.venueId`. CC's stored
`VenueDisplay_c` is reimplemented as a computed `displayName` (name + address1 +
city + stateProv + country), never persisted. A program's free-text
`Program.venue` label persists **independently** of `venueId`, so the two venue
modes coexist non-destructively: the display/export layer prefers a resolvable
`venueId`, falling back to the free text. A settings toggle governs the editor's
entry mode only (free-text field vs. picker); it never rewrites either column.
Besides the editor's picker (and import and sync, through the ordinary program
save), the only bulk writer of that link is `ProgramRepository.linkTypedVenues`
(GIG-7): the user is offered it when records are turned on or a venue is
created, and it sets `venueId` on live programs whose typed `venue` has the same `VenueKey`, leaving
the typed text and every trashed program untouched.
The program editor writes `venueId` only if the person changed it since the editor
loaded or last saved; otherwise the stored value stands, so a link made while an
editor was open (this offer, or sync) is not undone by that editor's next save.
A restored autosave draft follows the same rule: the draft records the link and
times the editor had loaded, and on restore an unchanged one takes the stored
value, so a sync that landed after the draft was written survives it.

A venue's free-text `time` (a Caller's Companion field such as "7:30–10:30pm")
is the series' usual schedule, edited on the venue. A program's own times
(`startMinute` and the others, below) are a different thing: when one evening
happens. The program editor shows a linked venue's `time` as a hint beside the
program's time fields, but never parses it into them, and nothing writes from
a program back to the venue (#2350). The set-list PDF's venue block leaves the
venue's `time` out when the program has a `startMinute` or `endMinute`, so the
page does not give two answers to when the dance runs.

### Program & ProgramSlot
| Program | ProgramSlot |
|---|---|
| id, title | id, programId, position |
| eventDate?, venue?, venueId?, notes | danceId? (nullable → free-text slot: break, waltz, announcement) |
| startMinute?, endMinute?, lessonMinute?, arrivalMinute? (minutes after midnight, 0–1439) | |
| band?, caller?, dancerLevel? | text? (used when danceId null, or per-slot caller note) |
| status: draft/finalized/performed | isAlt: bool (alternate dance, decided at event time) |
| createdAt/updatedAt/deletedAt | guestCaller?, walkthroughMinutes?, danceMinutes? (structured, not folded into `text`) |
| calendarEventKey? (calendar import, #2352) | performedAt? (set when marked performed → the "called" flag for dance calling history; its time dates the call only when the program has no eventDate) |
| eventRuleIds (applied event rules, #2340) | placeholderSearchId? (an unfilled placeholder's saved search, #2338) |
| hideAlternates, dialectName? (Perform's dialect), payMinorUnits?/payCurrency?, archivedAt? (#2218) | isPurgedDance (a purged dance's tombstone: text, no danceId) |

`band`, `caller` (primary/host caller), and `dancerLevel` are the CC-parity
event-metadata fields (schema v3). `dancerLevel` is nullable free text; a
dance's own [DifficultyLevel](#difficultylevel) is a different concept. Per-slot, `guestCaller` names who called that slot, usually a caller
other than the host (a Caller's Companion import keeps the host's name on
their own slots too when a set has several callers, #1976), and
`walkthroughMinutes` and `danceMinutes` are optional planned lengths, kept
structured rather than buried in the free-text `text` note (each is `>= 0`).
Callers' Companion's legacy `SetItem.Time` total maps to `danceMinutes`; the
combined planned length is the sum of non-null values.

`startMinute`, `endMinute`, `lessonMinute` and `arrivalMinute` (schema v42,
#2350) are optional times of day on `eventDate`: when the dance starts and
ends, when the beginner lesson starts, and when the caller needs to be at the
hall. Each is a whole number of minutes after midnight (the constructor rejects
anything outside 0–1439), a wall-clock time at the hall with **no time zone**,
and each can be set without an `eventDate`. An `endMinute` earlier than
`startMinute` means the next day (`endsNextDay`); an equal one does not. They
sync and travel in backups and program share files as integers, and stay
integers (sync-spec §6.9). `arrivalMinute` is the caller's own logistics
(subject `appUser` in the privacy registry): the set-list text and PDF leave it
out, though program share files keep it.

`venueId` (schema v14) optionally links a program to a reusable [Venue](#venue)
alongside the free-text `venue` label; the two persist independently (see Venue
above) so switching venue-entry modes is lossless.

`calendarEventKey` (schema v42) is set on a program a calendar import created:
a SHA-256 digest of the event's `UID` and recurrence id, never the `UID`, so the
next import (on any of the caller's devices, since it syncs) does not offer the
event again, once that device has pulled it. The startup import therefore
waits, with Device Sync on, for that launch's sync pass, for at most
`kCalendarStartupSyncWait`; a device that has not pulled the key (the other
device has not pushed it yet, this one is offline or held back by *Sync only
on Wi-Fi*, or the wait ran out) can
still import the same event, and nothing merges the two
programs. It is not shown anywhere, and share files drop it. A calendar
import matches equivalent UTC and wall-clock recurrence-id spellings within
the same UID, using the reader's local zone (like override replacement).
Moving one occurrence and later removing its override therefore still finds
the saved program, including keys written by older importers; no stored key
is rewritten. Ambiguous wall-clock times during a daylight-saving rollback
are not aliased, so distinct UTC occurrences stay distinct. This is not a
time-zone database lookup: a `TZID` start is still read as written, and
matching another spelling assumes the calendar's zone is the reader's.
A calendar
import also sets `startMinute` and `endMinute` from a timed event (#2423): a
floating or `TZID` time as written, a UTC time at the device's local time, and
the end only when the event lasts more than no time and less than a day. It
never sets `lessonMinute` or `arrivalMinute`. Beside the key,
the import keeps `calendarEventFingerprint` and `calendarWrittenAt` (#2354), to
tell what changed upstream and whether the caller has touched the draft since,
and `calendarFlag` (`cancelled`/`missing`), a label shown on the Programs list
and the summary. It also keeps `calendarFeedDigest`, which calendar the program
came from as a salted digest of its address (never the address; pre-release
audit finding E1-01), and compares a program, for changes and both flags, only
with the calendar whose address matches it: one from another calendar, or with
no digest, is left alone. The import never edits a program without the caller's
tick and never deletes one.

`eventRuleIds` (schema v42, #2340, Experimental) lists the
[event rules](#eventrule) the caller applied to this program, in order and
without repeats (`normalizeEventRuleIds`). It is empty by default. A program
made from a program template (New program, or a calendar import's draft from
the Default template) starts with that template's live rules while Event rules
is on (#2342): choosing the template is the caller adding them, and they are
copied. Duplicating or importing a program, or creating one any other way,
applies none. An id with no live rule is ignored. It syncs and is in backups; share
files, the programs CSV and the PDF leave it out.

Duplicate-program = deep copy of slots, as a Draft with performed marks, pay,
event date, calendar event key and applied event rules cleared (a copy is for a different event;
LIFE-7). The times are kept: the date changes between events, but the
schedule usually does not. The
programming matrix is a **view**
computed from structured figures (no manual "elements" checklist — the fix for
CC's biggest weakness).

### EventRule
An event rule (schema v42, #2340, Experimental) is a sentence about a program:
`savedSearchId` (which dances, by a saved search's id), `quantifier`
(`atMost`, `atLeast`, `none`), `count` (0 for `none`), `scope`
(`wholeProgram`, `beforeFirstBreak`, `afterFirstBreak`, `neighbouring`),
an optional `nickname` (#2341), and `position` in the caller's list. The
quantifier and scope are kept as names, so a rule a newer build wrote is kept
as it was (`isReadable` false) and never checked. A rule applies only to the
programs whose `eventRuleIds` name it. The program's rule picker lists rules
by `position` or by how many live programs apply each
(`EventRuleOrder`, `orderEventRules`; derived, never stored), and searches
them by nickname and sentence (`eventRuleMatchesQuery`).

Checking is `evaluateEventRules` (`analysis/event_rules.dart`), pure Dart:
the saved search is resolved, run once restricted to the program's dance ids
(a trashed dance counts, a purged one cannot match, `CalledFilter` excludes
this program), and the count, scope and neighbour pairing are this layer's,
above `DanceFilter`. It counts primaries; an alternate is checked as if called
instead of its primary. Neighbours are the matrix's (`programNeighbourIndices`:
a break separates, a note does not). A rule whose search is gone or cannot be
fully resolved is reported as needing attention and skipped, never checked
with criteria dropped. A broken rule is a warning: it never blocks saving,
Perform or export. While a live rule uses a saved search, that search cannot
be deleted (`SavedSearchInUse`, listing the rules). The other way round, a
rule cannot start using a saved search that is not stored: `create`, and a
`save` that changes the search, check it in the write's transaction and throw
`SavedSearchGone` (#2529). A rule from sync or a restore, an Undo, and an
edit that keeps a search deleted since are not checked.

### CustomFieldDef / CustomFieldValue
User-defined: `key, label, type (text|number|boolean|choice), choices?,
showInList, searchable`. Values attach to dances. Typed to keep search sane.
`searchable` off hides the field's facet *and* keeps its values out of the
search bar's text index; `boolean` values are never text-indexed (maintainer
decision search-index (a), 2026-10-29).

### Tag / DanceTag
Flat user tags with optional color. (System tags like "verified" not needed
locally — single-user app.)

### DanceLink
`danceId, kind (source|video|relatedDance|other), url? | targetDanceId?,
label?`. Covers CC's source area + related dances and TCB's video lists.

### Provenance
`danceId, source (callersbox|contradb|callersCompanion|manual|json|
publishedCollection), externalId?, importedAt, permission?, license?,
sourceVersion?` — drives
attribution display, honouring permission tiers, and re-import dedupe on
`(source, externalId)`.

Carried a `rawPayload` (the record as imported) until schema v21. It was
described here as enabling "re-import/diff". Diffing does exist — see
`figure_diff.dart` and the import review screen's variation prompt — but it
compares **parsed figures** and never read this column, and nothing else read
it either, so it was dropped (#781). Re-import re-fetches from the source,
which needs no stored copy.

### Settings (not per-dance)
Dialect config (see design/dialect.md), performance-mode prefs, import source
URLs. (Every settings key is classified in
[data-classification.md](../dev/data-classification.md).)

## Invariants (enforced in the core package, fully unit-tested)

- Dance title non-empty; figures list may be empty (stub/metadata-only import).
- A line of text becomes a figure only if the figure passes
  `Taxonomy.validateFigure` for `dance.form` (its `move` is in the taxonomy and
  its `params` fit the move's parameter schema); otherwise it stays `custom`
  (`parseFigureLine`). Shorthands and compound definitions are checked the same
  way. The structural containers (`containerMoves`: meanwhile, modifier,
  sequence) are deliberately not in the taxonomy, and the ContraDB dump adapter
  maps each move from its own table without this check. A stored figure is not
  refused: one whose move
  this build does not know, as sync or a restore can bring, is kept and shown by
  its move ID. The taxonomy
  is `TaxonomyRegistry.forForm(dance.form)`: the form's own taxonomy over
  contra's, since a move ID with no form prefix is a contra move in a dance
  of any form (ADR-006 §5.1). Until a form ships its own, it is contra's.
- Beats ≥ 0; per-phrase overflow is a **warning**, not an error (real dances
  bend phrasing; choreography validation is a later milestone). `TuneCount` is
  the one rule for it: a dance with a heading never has that warning, and shows
  how many times through its phrase structure its count comes to instead
  ([ADR-014](../adr/014-lines-that-are-not-steps.md) §4). A square
  dance also warns of each figure that runs past the end of a phrase
  (`figure_crosses_phrase`), since traditional squares are phrased call by
  call (ADR-007 §5.3); contra and English dances do not.
- ProgramSlot requires at least one of `danceId` or `text` to be non-null;
  both may be set simultaneously (`text` is a per-slot caller note when a
  dance is attached, or the full slot content for free-text slots like breaks).
- `ProgramSlot.walkthroughMinutes` and `ProgramSlot.danceMinutes`, when
  present, are each `>= 0` (structural, enforced at construction).
- `ProgramSlot.placeholderSearchId` (schema v42, #2338) is the id of the
  caller's saved search an unfilled **placeholder** is to be filled from
  (`isPlaceholder`); the slot's `text` is the placeholder's label. It is set
  only by a program template's slot rule, and the constructor drops it on any
  slot with a `danceId`, on a break (`isBreak`'s text), or when blank, so
  filling a placeholder clears it and a placeholder never becomes a break. A
  placeholder whose search is gone, cannot be read, or names something deleted
  stays a placeholder: it keeps the id, shows its label and offers Fill, which
  then opens the picker unfiltered with a notice saying which of the three it
  is. It syncs and is kept in backups (envelope v3), and
  is stripped from share files and the programs CSV; the set-list text and PDF
  show only the label.
- **ALT association** (intended invariant, *warning* not error): an `isAlt`
  slot alternates for the nearest preceding non-alt slot in position order;
  `Program.grouped` renders that structure (alts under their primary, per
  ux.md §4). A leading/orphaned alt (no preceding primary) is a **non-blocking
  warning** — surfaced by `Program.validate()` (`orphaned_alt`), never a
  construction error, so a program with bad ALT ordering (a reorder bug, an
  import, or marking the first slot as an alternate) always stays loadable and
  fixable. The builder does not create one by cutting a primary: its first
  alternate takes its place (`Program.removeSlotPromotingAlternate`). Nor by
  moving one: the builder reorders a primary and its alternates as one group
  (`Program.moveAlternateGroup`), and an alternate taken out of its group
  becomes a primary or another group's last alternate, as the caller chooses
  (`Program.moveAlternateOutOfGroup`).
  `grouped` is total: an orphaned alt renders as its own degenerate group.
- Deleting a dance (soft) keeps program slots valid. While the dance is in
  Recently deleted every program view shows its title marked as deleted
  (`resolveDeletedSlotDances` in the app); a dance id that resolves to nothing
  shows a tombstone. The builder and the summary, not Perform, offer Restore on
  such a slot (`restoreSlotDanceFromRecentlyDeleted`, the Recently deleted
  screen's own restore).

## Explicitly out of v1

Multi-user accounts (Device Sync syncs one person's devices; ADR-004),
choreography validation (external project), authoring back to online sources.

## CC parity backfill (2026-07-12 schema audit → ROADMAP Phase 4b+)

A direct parse of the shipped Caller's Companion `.USR`
(research/callers-companion.md "Schema-level addendum") surfaced native CC
fields/entities the original v0.1 model did not carry. **These have since
landed (Phase 4b in [ROADMAP-archive.md](../ROADMAP-archive.md) is complete)** and are now part of the model above;
the list is kept here as a record of what the audit added and why.

**Dance** — added:
- `level` (ordered enum) + a "mixed level" marker. **High priority**:
  primary filter/programming axis for callers. Feeds a `Level` search leaf
  (design/search.md) and the Collection facet panel.
- `mixer` (`bool`, default `false`, schema v24, issue #732) — a partner-changing
  flag orthogonal to `formation`; see the **Mixer** section above for the corpus
  asymmetry that makes it a flag rather than a formation value.
- `composedOn` / `revisedOn` (optional, partial-precision `PartialDate`) —
  distinct from `createdAt`/`updatedAt` record stamps.
- `rating` (optional `int? rating`, 1–5) — sortable curation signal, shipped as
  a first-class nullable column (ROADMAP-archive 4b.3).
- structured published-source `reference` (title + page/number), beyond a URL
  `DanceLink`.

**Choreographer** — added optional contact fields (email, location, deceased
flag) toward CC `Author`; privacy-aware, all optional.

**Program / ProgramSlot** — added:
- `Program`: `band`, `caller`, `dancerLevel` alongside `eventDate`/`venue`/
  `notes`; `venueId` linking to a reusable [Venue](#venue) (schema v14).
- `ProgramSlot`: structured `caller` (guest) and planned `time`/`length`,
  rather than folding them into the free-text `text` note.

**Venue** (shipped, schema v14) — a reusable, addressed venue entity (see
[Venue](#venue) above) replacing reliance on the free-text `Program.venue`
string, while keeping that free text as a coexisting fallback.

**UserGlossaryEntry** and **FigureNote** (schema v40, #709) — the user's own
glossary. A `UserGlossaryEntry` carries a name, definition, description,
optional keywords and notes, and a kind-specific payload; its `kind` is
`compound` (a named, parameterised sequence of shipped figures, #709),
`customFigure` (a figure of the user's own, #1023) or `term` (a word the user
defines with no figure, the former `GlossaryTerm` idea, #1023). A term's
payload is its dance `form` and, for one imported from Caller's Companion, its
`source` citation, plus any keys a newer build stored; a term can be
given a figure, becoming a `customFigure` under the same id. A `customFigure` payload is a `UserFigureDefinition`
(`user_figure_definition.dart`): the dance form, a #822 wording template,
default beats, and the declared parameters, a `choice` parameter's choices
carrying stable ids beside editable labels. Every kind's payload may name a
dance `form` (contra when it names none). Every kind's payload carries keys a
build does not know through an edit. A `FigureNote` is the user's note on one shipped figure.
Neither is part of a dance; both are carried by backups (`app.glossary`) and by
Device Sync (once every attached device can read them), not by archives, except
that a share file carries the user's own figures its dances use, without their
notes (see [storage](./storage.md), schema v40).
Together they are held to a total size budget when the user writes them
(`maxUserGlossaryBytes`), which keeps what the user adds from outgrowing a
backup file; rows that arrive by sync or a restore are exempt. See
[storage](./storage.md) (schema v40).

**Quick-entry snippets** — the question of user-defined quick-entry
**snippets** (CC "Insert Call" buttons) is closed: a CC import seeds them as
`ShorthandMapping`s (#562, `insert_call_shorthands.dart`).
