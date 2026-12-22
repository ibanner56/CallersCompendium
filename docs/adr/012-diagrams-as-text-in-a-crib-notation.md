# ADR-012: Diagrams on a dance, kept as text in a crib notation

- **Status**: Proposed (22 December 2026). No implementation exists. The
  maintainer set the direction (§2); the syntax in §4 and the storage in §5
  are the author's proposals, and §9 lists what the maintainer has to answer
  before any of it is built.
- **Roadmap item**: none yet.
- **Deciders**: @ibanner56
- **Relates to**:
  [ADR-006](006-english-country-dance-canonical-grammar.md) (its reading
  of position diagrams, §3.1 below),
  [ADR-008](008-rubric-choreography-assistance.md) §3.2 (formation
  diagrams drawn from Rubric),
  [ADR-009](009-ecd-formations-aligned-with-ecddb.md) (import without
  loss) and [the sync specification](../design/sync-spec.md).

## How to read this record

Each decision says who made it:

- **The maintainer decided** marks a direction the maintainer gave on
  22 December 2026, in the discussion that commissioned this record.
- **Author's call** marks a choice the author of this record made, with the
  alternative it rejected. The maintainer reviews these in the pull request.
- **Not established** marks something this record depends on and the author
  did not verify.

## 1. Context

### 1.1 The gap

A maintainer of Take a Dance (takeadance.org, the database ADR-009 calls
ECDDB) raised diagrams as a possible gap in Caller's Compendium. The author
looked at how that site handles them on 22 December 2026, signed in as an
ordinary user, and at the table definitions of the database snapshot its
team shared on 10 December 2026 (not committed; proportions below are
rounded and describe the data in aggregate, as in ADR-009 §1.1).

Take a Dance has no drawing, upload or animation feature for diagrams.
What it has:

- **A diagram line.** An instruction set is a list of typed lines: text,
  heading, comment or diagram. A diagram line has no bars or steps and
  holds a short block of rich text, nearly always preformatted. The page
  shows it in a monospace font, across the full width of the instruction
  table, between the timed lines. Under one instruction line in a hundred
  is a diagram line, and many of those use arrow or box-drawing
  characters.
- **An image inside notes**, in a handful of instruction sets: a small
  picture embedded in the notes text. There is no upload field for one.
- **Formation as text.** The six formation fields ADR-009 describes are
  shown as text and never drawn.

Its search and list filters know nothing about diagrams, and neither its
roadmap nor its field guide mentions them. The diagram editing form is for
editors only and was not seen.

Take a Dance already stores sheet music this way: a tune's score is kept as
ABC text and drawn in the browser.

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
- **No formation is drawn.** ADR-008 §3.2 plans a small static diagram of
  the formation after each figure, drawn by the app from Rubric's values.
  It is not built, and ADR-008 leaves compiling English dances undecided.

### 1.3 Crib diagrams

Scottish country dancing has a diagram convention that English dancing is
starting to borrow. F. L. Pilling published the first "crib diagrams" in
1955: a dance as a row of boxes, each holding a pictogram or abbreviation
for one figure. Keith Rose has drawn them for several thousand Scottish
dances.

- **Keith Rose's diagrams have no source format the author could find.**
  The Scottish Country Dancing Dictionary publishes each as a raster image
  with a prose [key to the symbols](https://www.scottish-country-dancing-dictionary.com/krdiagram/keith-rose-symbols.html).
  The Scottish Country Dance Database also serves them as vector images;
  the one the author inspected is plain shapes and text with nothing that
  names a figure or a dancer.
- **George Williams has a markup.** His site, upadouble.info, extends the
  symbols for English dances
  ([his additions](https://upadouble.info/krcd/symbols.html)) and
  documents [an XML format](https://upadouble.info/dancexml/krcdxml.html)
  with a converter that draws it. A box has a bar count, an optional strain
  label, a header saying who dances, and either a standard figure
  (abbreviation, modifier, half) or hand-written drawing commands. Two
  grouping elements mark simultaneous and consecutive actions. He says he
  has not written a schema for it. The author saw the drawn diagrams on his
  dance pages but not the XML behind individual dances.

In the one diagram the author studied, about a fifth of the boxes were
hand-drawn pictures and the rest were abbreviations.

### 1.4 ABC notation as the model

ABC is the plain-text notation for tunes
([standard 2.1](https://abcnotation.com/wiki/abc:standard:v2.1), Chris
Walshaw, December 2011). The properties that matter here:

- The text is readable by a person with no software.
- A header of one-letter fields, one per line, then a terse body.
- Software ignores what it does not recognise: an unknown directive is
  skipped, and a `%` comment is always ignored.
- A version line (`%abc-2.1`) selects strict reading; text without one is
  read loosely, so old text keeps working.
- Quoted annotations carry free text inside the body.
- An `&` operator writes simultaneous voices within a bar.
- UTF-8 by default.

The app does not read or write ABC today; a dance's tunes are a list of
names.

## 2. What the maintainer decided

- **M1. Diagrams are stored with the dance, as Take a Dance stores them.**
  A caller can keep a diagram alongside a dance's figures.
- **M2. The notation is semi-structured free text, modelled on ABC, not
  tag-driven XML.** This departs from George Williams's XML knowingly. The
  aim is a notation that works for everyone and could see wider use.
- **M3. Both places.** A diagram can sit as a line between figures, and a
  dance can hold one diagram text of its own.
- **M4. The app offers to generate the text** from a dance's structured
  figures.

Everything below is the author's proposal for carrying those out.

## 3. Decision

### 3.1 A diagram is text

*Author's call.* This record adds text only. Images stay out: an image
needs a binary record kind in Device Sync (a record is capped at 1 MB and a
store at 250 MB, sync specification §5.4), a share-file change, alternative
text, and a credit and licence per image. Take a Dance has a handful of
them. Rejected: adding image attachments now for parity.

ADR-006 records a maintainer's reading: "Position diagrams are notes or
attachments. An importer may skip the graphics themselves". ADR-009
requires that a Take a Dance record "come into Compendium without loss"
(D1 there).
*Author's call:* under this record a text diagram is kept, in its place,
and only an image may be skipped, with the gap recorded on the dance.
Whether to amend ADR-006's wording is question 5 in §9.

### 3.2 Two places (M3)

- **A diagram line** sits in a dance's sequence between figures. It has no
  beats, holds text as written, and keeps its position when figures around
  it are edited. This is Take a Dance's diagram line, and an import maps
  one to the other.
- **A dance's diagram text** is one text field on the dance holding a
  whole crib: every strain, in order. This is what generation (§3.5)
  fills.

Both hold the same notation (§4). A diagram line usually holds only a
picture; a dance's diagram text usually holds a whole crib.

### 3.3 Reading never fails

*Author's call.* Text that the app cannot parse is not an error. It is
shown exactly as written, in a monospace font. So a diagram copied from a
book, a web page or Take a Dance works on the day the field ships, before
any of §4 is implemented, and a diagram written for a later version of the
notation still shows. Rejected: validating on entry, which would refuse the
diagrams callers already have.

### 3.4 Display in two stages

*Author's call.*

1. **Monospace text.** Shown as written, without wrapping, scrolling
   sideways when it is wider than the screen, at the user's text size. A
   screen reader reads the text. Print and PDF export use a monospace
   face. This stage needs no parser.
2. **A drawn crib.** The app parses §4 and draws boxes, dividers and
   symbols. The text stays available as the alternative for a screen
   reader and for copying. Where a line does not parse, that line falls
   back to stage 1.

Stage 2 is a later decision and is not committed to here.

### 3.5 Generating the text (M4)

The app writes a dance's diagram text from its figures on request. *Author's
call* on each mapping:

| In the dance | In the text |
| --- | --- |
| Section labels derived from the phrase structure | Strain labels |
| A figure's beats, with the dance's beats per bar | A box's bar count |
| A figure the notation has an abbreviation for | That abbreviation |
| Any other figure | Its rendered wording, quoted |
| A `meanwhile` container | A simultaneous group |
| A `sequence` container | A consecutive group |
| A figure's note | A quoted annotation |
| A diagram line | Its text, in place |

Because any figure can fall back to quoted wording, generation always
produces something.

*Author's call:* generation is one-way. The figures stay the record of the
choreography; the diagram text is a view the caller may then edit by hand.
The app does not parse a diagram back into figures and does not keep the
two in step. Rejected: reading the notation as an import format for
figures, which would make it a second figure grammar beside ADR-006's.
Whether the app should say that figures changed after the text was
generated is question 4 in §9.

### 3.6 Import

- **Take a Dance** diagram lines become diagram lines, in place. The
  importer is not designed yet (ADR-009); this binds it when it is.
- **Text import.** A run of lines that the text adapter cannot read as
  figures and that looks preformatted could become a diagram line. *Not
  established:* how to tell one from prose reliably. Left to the
  importer's design.
- **George Williams's XML** is not an import format under this record. Its
  standard boxes could be converted to §4 by a table of abbreviations; its
  hand-drawn boxes could not.

## 4. The notation (author's strawman)

Every choice in this section is the author's, made to show that the shape
works. The working name is "crib text". None of it is settled.

```text
%crib-0.1
T: Example Reel
M: 8x32 R
C: A. Devisor, 2020
F: DM

A1: 2 1s+2s S^ ; 2 TS ; 4 T.B |
A2: 2 1s+2s S^ ; 2 TS ; 4 T.B |
B1: 4 1s lead.down "wheel around" ; 4 { 1s cast.up & 2s lead.up } |
B2: 4 RHA ; 4 RL*1/2 |

> M1  W2
> W1  M2
```

The dance in the example is invented.

- **Version line.** `%crib-0.1`, optional. With it, a reader reports what
  it cannot parse. Without it, a reader is silent and shows the line as
  written (§3.3).
- **Comment.** `%` to the end of the line.
- **Header.** Present only when the first line that is not a comment is
  `T:`. It ends at the first blank line. Fields: `T:` title, `M:` music as
  repeats, bars and tempo letter, `C:` devisor and date, `F:` formation,
  `N:` note. Text stored on a dance normally has no header, since the
  dance holds those values; export writes one.
- **Strain line.** A label and a colon, then boxes, then `|`. A reader can
  check that the bars in a strain add up.
- **Box.** A bar count, optionally who dances, a figure, and optionally a
  quoted annotation. Boxes are separated by `;`. A box may be a bar count
  and a quotation alone.
- **Figure.** An abbreviation, then `.` and a modifier (hand, shoulder,
  direction), then `*` and a fraction: `T.B` is a two-hand turn, `RL*1/2`
  half rights and lefts.
- **Simultaneous group.** `{ … & … }`, after ABC's overlay. A bar count
  before the brace applies to every part.
- **Consecutive group.** `( … ; … )`, for a run that must sit where one
  box does, such as one side of a simultaneous group.
- **Picture line.** A line starting with `>` is kept verbatim, and
  consecutive picture lines form one picture. One space after the `>` is
  dropped.
- **Characters.** UTF-8. Every symbol has an ASCII spelling so the text
  can be typed on a phone.

Not designed here:

- **The vocabulary.** The abbreviations dancers already read are Pilling's
  and Keith Rose's, with George Williams's additions for English dances.
  The table of abbreviations, and its mapping to the app's figure ids, is
  work for the specification.
- **Who dances.** Numbered couples are easy. Individual dancers need role
  terms, and callers differ on those; Take a Dance records the role terms
  of each instruction set.
- **Structured pictures.** A grid of dancers with facings, and paths. A
  picture line is the only picture in this version. Paths between figure
  boundaries are what ADR-008 calls animation and leaves to a
  visualization plugin.

## 5. Storage, sync and privacy (author's proposal)

These are persisted formats, so none of this is built until the maintainer
answers question 2 in §9.

### 5.1 A dance's diagram text

A new text column on `dances` and a new top-level key in the dance record
and the share file.

- **Device Sync.** A build that does not know a top-level key of a dance
  keeps it and publishes it back unchanged (sync specification §6.7), so
  this needs no capability.
- **Share files.** A new archive schema version, stamped only when a dance
  holds a diagram text, as the tempo field did.
- **Privacy registry.** Classified as the dance's other choreography text
  is (`dances.calling_notes`): non-personal, no data subject, shareable.
  It is freeform, so a caller can type anything into it; the registry
  classifies such a field by intent.
- **Limit.** *Author's call:* 20,000 characters, the walkthrough's limit.

### 5.2 A diagram line

*Author's call:* a diagram line is an entry in `figures` with a reserved
structural move, as `meanwhile`, `modifier` and `sequence` are, with zero
beats and its text in `params`. It then keeps its place through every edit
to the sequence with no bookkeeping.

- **Older builds.** The sync specification (§6.7) makes a build refuse a whole
  dance record whose figures carry a key, a `customOrigin` or a figure
  `schemaVersion` it does not know. It has no rule for a move id it does
  not know. *Not established:* what a build without this feature does
  with such a figure, in sync or on screen. *Author's call:* write a
  diagram line with a new figure `schemaVersion`, so that an older build
  refuses the record under the rule that exists, and reports it, instead
  of doing something untested.
- **Cost.** A dance with a diagram line does not reach a device on an
  older build until that device updates. And every consumer of a dance's
  figures has to skip the line or show it as a diagram: analysis, search
  indexes, the walkthrough, Rubric, exports and every screen that lists a
  dance's figures.
- **Limit.** *Author's call:* 4,000 characters, the limit of a figure's
  walkthrough snippet.

Rejected: a separate list of diagram lines on the dance, each anchored to a
figure's index. An older build would keep the list (it is a top-level key)
but would not move the anchors when it reorders figures, so diagrams would
drift to the wrong place without notice.

## 6. Rationale

### Alternatives considered

- **Adopt George Williams's XML.** It exists, has a converter, and has
  been used on real dances. The maintainer chose free text (M2): XML is
  hard to type on a phone, cannot be read unrendered, and a box that
  needs a picture holds raw drawing commands. The vocabulary is shared, so
  conversion between the two stays possible for standard boxes.
- **Image attachments.** §3.1.
- **Draw everything from structure and store nothing.** ADR-008 §3.2
  already plans this for formations. It closes no import loss, covers
  contra only today, and gives a caller nowhere to keep a diagram from a
  book. It complements this record.
- **Plain text with no notation.** This is stage 1 of §3.4 and is what
  ships first. The notation costs nothing until stage 2, because §3.3
  makes every text valid.

## 7. Consequences

- A Take a Dance diagram line can be imported without loss.
- The notation can change without a change to any persisted format: the
  app stores text, and the version is inside the text.
- The diagram text of a dance can disagree with its figures. That is
  accepted (§3.5).
- A notation is only useful to others if it is specified outside this
  repository and has a free renderer. Neither exists. Until then this is
  an app feature with an aspiration (question 3 in §9).
- Crib abbreviations are a convention dancers have to learn. The quoted
  fallback keeps a generated crib readable to those who have not.
- Monospace text does not reflow. At large text sizes a wide picture
  scrolls sideways.

## 8. Revisit triggers

- Take a Dance adds a diagram feature beyond text lines.
- George Williams, the Take a Dance team or another project proposes a
  shared text notation, or objects to this one.
- Rubric compiles English dances, so positions could be generated as
  pictures.
- Callers ask for images often enough to pay for a binary record kind.

## 9. Questions for the maintainer

1. **Scope of the first change.** Ship stage 1 only (both storage places,
   monospace display, generation with quoted fallback and a first table of
   abbreviations), and leave the drawn crib to a later record? The author
   recommends yes.
2. **Storage of a diagram line.** A reserved structural move in `figures`
   with a new figure `schemaVersion` (§5.2), accepting that older builds
   refuse such a dance until they update? The author recommends yes.
3. **The notation outside the app.** Publish the specification and a
   reference renderer separately, and consult George Williams and the Take
   a Dance team before the syntax hardens? The author recommends yes;
   whether and when to contact them is the maintainer's to decide.
4. **Generated text going stale.** Should the app note that a dance's
   figures changed after its diagram text was generated? That needs one
   more stored value. The author recommends no for the first change.
5. **ADR-006's reading of position diagrams.** Amend it to say text
   diagrams are kept and only images may be skipped (§3.1)? The author
   recommends yes, in the pull request that implements this.
6. **The name.** "Crib text" is a working name. Scottish dancers also use
   "crib" for written instructions in words.
