# ADR-012: Position diagrams between a dance's figures

- **Status**: Proposed (22 December 2026, narrowed 23 December 2026). A
  diagram line and stage 1 of §3.4, its monospace display, are built, with the
  line stored as ADR-014 §3.4 has it. As first written, this record also
  proposed a crib
  notation for whole dances. That is a different need, and the maintainer
  split it out (§2, D6) into
  [ADR-013](013-crib-text-for-a-whole-dance.md). How a diagram line is stored
  (D3, §5) was replaced on 26 December 2026 by
  [ADR-014](014-lines-that-are-not-steps.md). The maintainer has decided the
  line, its storage and monospace display (D1, D2, D4, and ADR-014's D4).
  Reading positions (§4, and stage 2 of §3.4) is still only proposed.
- **Roadmap item**: none yet.
- **Deciders**: @ibanner56
- **Relates to**:
  [ADR-006](006-english-country-dance-canonical-grammar.md) (its reading
  of position diagrams, §3.1 below),
  [ADR-008](008-rubric-choreography-assistance.md) §3.2 (positions drawn
  from Rubric, §3.5 below),
  [ADR-009](009-ecd-formations-aligned-with-ecddb.md) (import without
  loss), [ADR-013](013-crib-text-for-a-whole-dance.md),
  [ADR-014](014-lines-that-are-not-steps.md) (headings, comments and how all
  three are stored) and [the sync specification](../design/sync-spec.md).

## How to read this record

Each decision says who made it:

- **The maintainer decided** marks a direction the maintainer gave on 22 or
  23 December 2026, in the discussion that commissioned this record or in
  answer to its questions. §2 quotes each one. Two are from 26 December 2026:
  one in §5, which ADR-014 records, and the answer to question 2 in §9.
- **Author's call** marks a choice the author of this record made, with the
  alternative it rejected. The maintainer reviews these in the pull request.
- **Not established** marks something this record depends on and the author
  did not verify.

## 1. Context

### 1.1 The gap

A maintainer of Take a Dance (takeadance.org, the database ADR-009 calls
ECDDB) raised diagrams as a possible gap in Caller's Compendium. The author
looked at how that site handles them on 22 December 2026, signed in as an
ordinary user, and at the database snapshot its team shared on 10 December
2026 (not committed; proportions below are rounded and describe the data in
aggregate, as in ADR-009 §1.1).

The author saw no drawing, upload or animation feature for diagrams on Take
a Dance. (The form that edits a diagram is for editors only and was not
seen.) What it has is **a diagram line**. An instruction set is a list of
typed lines: text, heading, comment or diagram. A diagram line has no bars
or steps and holds a short block of rich text, nearly always preformatted.
The page shows it in a monospace font, across the full width of the
instruction table, between the timed lines. About one instruction set in 25
has one.

**What the diagrams show is where the dancers stand.** Of the diagram lines
that hold text:

- Nearly all contain only numbered dancers (`M1`, `W2`), arrows for the way
  they face, and a mark for the top of the hall.
- About five in six follow a step and say "you are now here". The rest come
  before the first step and show the starting set.
- None gives a bar count or an abbreviation for a figure.
- All are small: at most six rows, and under 40 characters wide.

So they are **position diagrams**, the name ADR-006 already uses. They are
not cribs, which show what everyone does through a whole dance. No
instruction set in the snapshot mentions crib diagrams.

Two related things on that site:

- **An image inside notes**, in a handful of instruction sets: a small
  picture embedded in the notes text. There is no upload field for one. The
  author did not examine what they show.
- **Formation as text.** The six formation fields ADR-009 describes are
  shown as text and never drawn.

*Not established:* whether positions are what the Take a Dance maintainer
meant by the gap. The evidence is how the site uses diagrams, not what was
said (question 2 in §9).

### 1.2 What the app does today

- **No diagram line.** A dance's sequence is `figures_json`, a list of
  figures (`packages/compendium_core/lib/src/serialization/figure_codec.dart`).
  There is no untimed line kind that holds text as written.
- **Figure text loses its layout.** `scrubFigureText` collapses every run
  of whitespace to one space
  (`packages/compendium_core/lib/src/imports/figure_text_scrub.dart`), so
  a text diagram that arrives on a figure line is flattened.
- **No image or attachment.** No table holds a binary or an image. A dance
  can link out: `DanceLinks` has the kinds source, video, related dance and
  other (`packages/compendium_core/lib/src/storage/tables.dart`).
- **No position is drawn.** ADR-008 §3.2 plans a small static diagram of
  the formation after each figure, drawn by the app from Rubric's values.
  It is not built, and ADR-008 leaves compiling English dances undecided.
- **The names are already read elsewhere.** The English figure parser reads
  `M1`, `W2` and `1M` as a couple's `role1` or `role2`
  (`packages/compendium_core/lib/src/imports/ecd_figure_parser.dart`).

## 2. What the maintainer decided

The first five are from 22 December 2026, before the split. This record
keeps the ones that concern a diagram between figures.

- **D1. Diagrams are stored with the dance, as Take a Dance stores them.**
  "I'm interested in just allowing users to store diagrams alongside their
  dances in the same way that Take a Dance offers it."
- **D2. A diagram can sit between figures.** Asked whether the text should
  live as lines between figures or as one diagram text per dance: "support
  both". The other place is ADR-013's.
- **D3. The storage in §5.** Asked whether a diagram line should be a
  reserved structural move with no beats, accepting that a build without
  the feature shows it as one word: "yes". *Replaced on 26 December 2026
  (ADR-014, D4 there):* a diagram line is stored like a heading or a comment.
- **D4. Monospace display comes first.** Asked whether to "ship both
  storage places and monospace display first", with generation later and the
  drawn crib left to a later record: "yes". The other storage place is now
  ADR-013's. The author reads the split as taking it out of this first
  change, which is therefore the diagram line and its display.
- **D5. An embedded image is skipped on import.** The recommendation was to
  record an import gap on the dance, rather than hold the import design
  until images have a home, and to amend ADR-006's reading of position
  diagrams to match when this is implemented: "yes".
- **D6. The split.** On 23 December 2026 the maintainer asked whether crib
  sheets address the gap at all: "That's not an invalidation of the
  proposal, but ADR-012 might be solving a different problem entirely." The
  author counted what the site's diagrams show (§1.1) and found that they do
  not. Offered a split or one record with two needs, the maintainer chose:
  "Split it".

Everything below is the author's proposal for carrying those out, except
where it cites one of them.

## 3. Decision

### 3.1 A diagram is text

*Author's call.* This record adds text only. Images stay out: an image
needs a binary record kind in Device Sync (a record is capped at 1 MB and a
store at 250 MB, sync specification §5.4), a share-file change, alternative
text, and a credit and licence per image. Rejected: adding image
attachments now for the handful Take a Dance has.

That leaves an import loss. ADR-006 records a maintainer's reading:
"Position diagrams are notes or attachments. An importer may skip the
graphics themselves". ADR-009 D1 says an ECDDB record "must come into
Compendium without loss" and that no import may lose information. A text
diagram is kept, in its place. An embedded image is skipped and leaves an
import gap (D5). That is an exception to ADR-009 D1: the picture is lost,
and the gap says so. The app has no dance-level import gap today
(`importGap` marks a custom figure), so where this one is kept is for the
importer's design.

When this is implemented, ADR-006's reading is amended to match (D5). The
author proposes adding a note of the exception to ADR-009 D1 in the same
change.

### 3.2 A diagram line

A diagram line sits in a dance's sequence between figures (D2). It has no
beats and keeps its position when figures around it are edited. One before
the first figure shows the starting set; one after a figure shows where
that figure leaves everyone.

### 3.3 Reading never fails

*Author's call.* Text the app cannot read as positions is not an error. It
is stored with its spacing and line breaks as typed and shown in a monospace
font. (Saving a dance, like reading a share file, removes invisible control
and text-direction characters and normalises Unicode: sync specification
§4.6.) So a diagram copied from a book, a web page or Take a Dance works on
the day the line ships, and one that is not a position diagram at all is
still kept. Rejected: validating on entry, which would refuse diagrams
callers already have.

### 3.4 Display in two stages

*The maintainer decided* that monospace display comes first (D4). The
details are the author's calls.

1. **Monospace text.** Shown as written, without wrapping, scrolling
   sideways when it is wider than the screen, at the user's text size. Perform
   first makes it smaller, down to the device's own text size (author's call).
   Print and PDF export use a monospace face, and make a picture wider than
   its column smaller, since paper doesn't scroll (author's call, made while
   building this). This stage needs no parser.
   The line's caption (§5) also serves as the picture's spoken alternative.
2. **A diagram the app has read** (§4). Three things follow, for a diagram
   that reads completely:
   - **Role letters.** The reader's own letters replace `M` and `W`, so a
     caller who says larks and robins sees `L1` and `R2` (question 1 in
     §9). One letter replaces one letter, so columns stay aligned. This
     works only when the reader's two role terms start with different
     letters. A dialect may have terms that do not (raven and robin), or
     no terms of its own (the canonical one); there, the letters stay as
     written.
   - **A spoken description.** A screen reader hears "facing up, left to
     right: lark 1, robin 1", not a row of characters.
   - **A drawing**, in place of the characters.

   A diagram that does not read completely stays at stage 1.

Stage 2 is not part of the first change and gets its own decision. An
earlier draft of this record said a diagram line is never read and never
follows the reader's dialect, because substitution breaks alignment. What
the diagrams turned out to contain (§1.1) removes that reason.

### 3.5 Positions the app works out itself

ADR-008 §3.2 plans to show every dancer's place and facing after each
figure, worked out by Rubric. That is the same picture as a diagram line,
from a different source.

*Author's call:* the two share one drawing when both exist, and neither
replaces the other. A diagram line is what the caller or the source wrote;
Rubric's is computed when shown and not stored (ADR-008 §3.1). Rejected:
waiting for Rubric instead of storing diagram lines. Rubric compiles
contra, ADR-008 does not decide English dances, and a computed diagram
keeps nothing that an import brings.

### 3.6 Import

- **Take a Dance** diagram lines become diagram lines, in place. The
  importer is not designed yet (ADR-009); this is a proposal for it.
- **Text import.** A run of lines the text adapter cannot read as figures
  could become a diagram line when every line reads as positions (§4). That
  test is much narrower than "looks preformatted". *Not established:* how
  often it would misfire on real text imports.

## 4. Reading positions (author's strawman)

Position diagrams are already written almost the same way by everyone who
types them, so this describes that habit and invents as little as it can.
It is needed only for stage 2 and is not settled here. Both examples were
written for this record. A set of three couples, each dancer facing across:

```text
   Top
M1→   ←W1
W2→   ←M2
M3→   ←W3
```

A line of four, all facing down:

```text
↓ M1 W1 M2 W2 ↓
```

- **Dancer.** A role letter and a number, in either order: `M1` or `1M`.
- **Place.** The row and column a dancer is written in. Rows and columns
  are relative; the spacing carries no measurement.
- **Facing.** An arrow touching a dancer, with no space between, is that
  dancer's facing. The same arrow at both ends of a row, each set off by a
  space, is the facing of everyone in the row. An arrow touching two dancers
  (`M1→W1`) could mean either, so that diagram is not read.
- **Top of the hall.** `♫` or the word `Top`.
- **Joined hands.** A hyphen between two dancers.
- **Edge of a minor set.** A `|` between dancers.
- **The set goes on.** `...` at the end of a row.
- **Anything else** means the diagram is not read, and stage 1 shows it.

Not designed here: which side the top is on when a diagram does not say,
arrows on a line of their own, letters other than `M` and `W` (an `L` could
be a lady, a lark or a lead), and ASCII spellings for the arrows.

## 5. Storage, sync and privacy

*The maintainer decided* on 26 December 2026 that a diagram line is stored like
a heading or a comment
([ADR-014](014-lines-that-are-not-steps.md) §3.4, D4 there). As adopted there,
it is a `custom` entry in `figures` with `beats: 0` and three params: `lineKind: diagram`,
`drawing` for the picture, and `text` for its caption, or the word "Diagram"
when it has none. It keeps its place through every edit to the sequence with no
bookkeeping. No key is added to a figure and no schema version changes. This
replaces D3, a reserved structural move of its own. The rest of this section is
the author's calls.

**What a build without this feature does with it.** Checked by running the core
code of `main` at `0899acf70`, which has no diagram line. ADR-014 §11 has what
the released 1.0.0 did with one, which was the same:

- Device Sync applies the record. It refuses a dance only for a figure
  key, a `customOrigin` or a figure `schemaVersion` it does not know
  (`unsupportedFigurePath` in
  `packages/compendium_core/lib/src/serialization/figure_codec.dart`); a
  param it does not know is not among them.
- All of the entry's params are kept. `drawing` came back with its spacing and
  line breaks as they were.
- The line reads as free text: its caption, or the word "Diagram". The picture
  is not shown.

A diagram line belongs to a dance's sequence only. A compound figure or a
shorthand may not hold one.

**Cost.** Every consumer of a dance's figures on a build that has the
feature must skip the line or show it as a diagram: analysis, search
indexes, the walkthrough, Rubric, exports and every screen that lists a
dance's figures.

**Duplicates.** The choreography fingerprint covers the whole `figures`
list, and a build without the feature cannot leave the line out. *Author's
call:* the line stays in the fingerprint on every build, so all builds
agree: two copies of a dance that differ only by a diagram line are
different dances to duplicate detection. Rejected: leaving it out on newer
builds only, which would make devices disagree about what is a duplicate.

**Privacy registry.** The text travels inside a dance's figures and takes
their classification. It is freeform, so a caller can type anything into
it; the registry classifies such a field by intent.

**Limit.** 4,000 characters, the limit of a figure's walkthrough snippet
and far more than any position diagram needs.

Rejected:

- **A new figure `schemaVersion`**, to make older builds refuse the dance
  instead. `figureSchemaVersion` is one constant: it is stamped on every
  figure a build writes and is the ceiling a reader accepts. Raising it
  would make older builds refuse every dance edited on a newer build,
  diagram or not. The refusal also exists only in Device Sync; a share
  file is decoded without it.
- **A custom figure holding the picture in its `text`.** An older build would
  show the text, but as a figure, and would change it: its editor rewrites a
  custom figure's text through role-word canonicalisation on save
  (`app/lib/src/editor/figure_draft.dart`), and the renderer trims it and
  words it for the reader's dialect. A picture would not survive an edit
  on that device. Keeping the picture in a param of its own avoids this.
- **A reserved structural move**, `diagram`, as `meanwhile`, `modifier` and
  `sequence` are. This was D3. An older build would show the word "diagram"
  and never the caption, and headings and comments, which need their words
  shown, would have to be stored another way.
- **A separate list of diagram lines on the dance**, each anchored to a
  figure's index. An older build would keep the list (it is a top-level
  key) but would not move the anchors when it reorders figures, so
  diagrams would drift to the wrong place without notice.
- **Storing places and facings as data**, a grid instead of text. It would
  draw and translate without a parser, but would refuse what it has no cell
  for, need an editor of its own before anyone could type a diagram, and
  turn every import into a parse that can fail.

## 6. Alternatives considered

- **A crib notation.** This record's first form. It describes what the
  dancers do through a whole dance, and none of the diagrams in §1.1 does
  that. It is [ADR-013](013-crib-text-for-a-whole-dance.md), to be judged
  on its own merits.
- **Image attachments.** §3.1.
- **Only positions the app works out.** §3.5.
- **Using a figure's note.** A note is prose, sits under one figure, and
  has its role words put into the reader's dialect. It has no monospace
  display, and no place before the first figure.

## 7. Consequences

- A Take a Dance diagram line can be imported in place, with its layout.
- The stored text does not depend on §4, so how positions are read can
  change without a change to any persisted format.
- Until stage 2, a diagram shows the letters it was typed with, whatever
  role terms the reader uses, and a screen reader hears its characters or
  its caption.
- A diagram can disagree with the figures around it. Nothing checks it.
- Monospace text does not reflow. At large text sizes a diagram can scroll
  sideways.
- A device on a build without the feature shows a diagram line's caption, or the
  word "Diagram", and not the picture (§5).

## 8. Revisit triggers

- Take a Dance adds a diagram feature beyond text lines.
- The Take a Dance team says the gap they meant is a different one.
- Rubric compiles English dances, so their positions can be worked out.
- Callers ask for images often enough to pay for a binary record kind.

## 9. Questions for the maintainer

Neither holds up the first change, which is the diagram line and monospace
display. The first is open.

1. **Role letters.** Once the app can read a diagram, should it show the
   reader's own role letters in place of `M` and `W`, where the two role
   terms start with different letters (§3.4)? The author recommends yes:
   the app words every figure for the reader, and a diagram in other
   letters beside them is harder to follow.
2. **Asking Take a Dance.** Should their team be asked whether positions
   are the gap they meant? The author recommended yes. *The maintainer decided*
   on 26 December 2026 that they should, along with the other questions for them
   (ADR-006 §11). When to contact them is the maintainer's to decide.
