# ADR-012: Diagrams on a dance, kept as text in a crib notation

- **Status**: Proposed (22 December 2026). No implementation exists. The
  maintainer set the direction (§2) and, the same day, answered questions 1
  to 5 of §9, which settle the scope of the first change and the storage,
  and set the direction for the notation outside the app. The syntax in §4
  is still the author's strawman, and the notation's name (question 6) is
  open.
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
  22 December 2026, in the discussion that commissioned this record or in
  answer to the questions in §9.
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
  label, a header line (in his example, the dancers involved), and either
  a standard figure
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

Each is quoted from the maintainer's messages of 22 December 2026.

- **M1. Diagrams are stored with the dance, as Take a Dance stores them.**
  "I'm interested in just allowing users to store diagrams alongside their
  dances in the same way that Take a Dance offers it." The maintainer then
  confirmed it by choosing where they are stored (M3).
- **M2. The notation is semi-structured free text, modelled on ABC, not
  tag-driven XML.** Of ABC notation: "what I would like is something like
  that: semistructured free-text rather than tag driven XML. That means
  that we depart from George's work, but hopefully we end up with a system
  that works for everyone" and one that sees "more widespread use long
  term."
- **M3. Both places.** Asked whether the text should live as lines between
  figures or as one diagram text per dance: "support both (since we're
  going to offer to generate this text)".
- **M4. The app offers to generate the text.** The same reply, and "yes"
  when asked whether the app should also generate this text from
  structured figures.

Everything below is the author's proposal for carrying those out, except
where it cites one of the maintainer's answers in §9.

## 3. Decision

### 3.1 A diagram is text

*Author's call.* This record adds text only. Images stay out: an image
needs a binary record kind in Device Sync (a record is capped at 1 MB and a
store at 250 MB, sync specification §5.4), a share-file change, alternative
text, and a credit and licence per image. Take a Dance has a handful of
them. Rejected: adding image attachments now for parity.

That leaves an import loss this record does not close. ADR-006 records a
maintainer's reading: "Position diagrams are notes or attachments. An
importer may skip the graphics themselves". ADR-009 D1 says an ECDDB record
"must come into Compendium without loss" and that no import may lose
information. Under this record a text diagram is kept, in its place. An
embedded image still has nowhere to go. *The maintainer decided* (question
5 in §9) that an importer skips it and records an import gap on the dance.
That is an exception to ADR-009 D1: the picture is lost, and the gap says
so. The app has no dance-level import gap today (`importGap` marks a custom
figure), so where this one is kept is for the importer's design.

### 3.2 Two places (M3)

- **A diagram line** sits in a dance's sequence between figures. It has no
  beats and keeps its position when figures around it are edited. Its text
  is a picture: it is shown as written and is never parsed. This is Take a
  Dance's diagram line, and this record proposes that an import maps one
  to the other.
- **A dance's diagram text** is one text field on the dance holding a
  whole crib in the notation of §4: every strain, in order. This is what
  generation (§3.5) fills.

*Author's call:* neither is dialect-aware. Calling notes and the
walkthrough have their role words substituted for the reader's dialect; a
diagram is shown character for character, because substitution changes
widths and breaks alignment. Generated text (§3.5) is worded in the dialect
in use when it is generated and stays that way.

### 3.3 Reading never fails

*Author's call.* Text that the app cannot parse is not an error. Every
character of it is shown as written, in a monospace font. So a diagram
copied from a book, a web page or Take a Dance works on the day the field
ships, before any of §4 is implemented, and a diagram written for a later
version of the notation still shows. Rejected: validating on entry, which
would refuse the diagrams callers already have.

### 3.4 Display in two stages

*The maintainer decided* the order (question 1 in §9). The details are the
author's calls.

1. **Monospace text.** Shown as written, without wrapping, scrolling
   sideways when it is wider than the screen, at the user's text size.
   Print and PDF export use a monospace face. This stage needs no parser.
2. **A drawn crib.** The app parses a dance's diagram text (§4) and draws
   boxes, dividers and symbols. Where a strain does not parse, that
   strain's lines fall back to stage 1, comments included.

Stage 2 is left to a later record and is not committed to here.

**Screen readers.** A screen reader reads the characters. For a crib of
abbreviations that is usable; for a picture it is not a description. A
diagram line is an entry in the sequence (§5.2), so it can carry a figure's
`note`, and this record proposes using that note as the picture's caption
and spoken alternative. The dance's figure list remains the accessible
equivalent of a whole crib.

### 3.5 Generating the text (M4)

The app writes a dance's diagram text from its figures on request. *Author's
call* on each mapping:

| In the dance | In the text |
| --- | --- |
| Section labels derived from the phrase structure | Strain labels |
| A figure's length | A box's count, in the unit the header states |
| A figure the notation has an abbreviation for | That abbreviation |
| Any other figure | Its rendered wording, quoted |
| A `meanwhile` container | A simultaneous group |
| A `sequence` container | A consecutive group |
| A `modifier` container | Its first figure, the rest as a quoted annotation |
| A figure's note | A quoted annotation |
| A diagram line | Picture lines, in place |

- **Unit.** Only an English dance counts figures in bars, and one in mixed
  metre has no single bar length (`barTimingFor` in
  `packages/compendium_core/lib/src/model/bar_count.dart`). Generation
  writes bars where the dance has one bar length and beats otherwise, and
  says which in the header (§4, `L:`).
- **Version.** Generated text always starts with the version line, so a
  later change to the notation can tell old generated text from new.
- **Fallback.** Any figure can fall back to quoted wording, so generation
  always produces something.

*Author's call:* generation is one-way. The figures stay the record of the
choreography; the diagram text is a view the caller may then edit by hand.
The app does not parse a diagram back into figures and does not keep the
two in step. Rejected: reading the notation as an import format for
figures, which would make it a second figure grammar beside ADR-006's.
*The maintainer decided* (question 4 in §9) that the first change does not
say when figures changed after the text was generated.

Generation writes abbreviations into callers' libraries, so it fixes the
syntax it uses. *The maintainer decided* (questions 1 and 3 in §9) that it
ships after the consultation on the notation, not with the first change.

### 3.6 Import

- **Take a Dance** diagram lines become diagram lines, in place. The
  importer is not designed yet (ADR-009); this is a proposal for it.
- **Text import.** A run of lines that the text adapter cannot read as
  figures and that looks preformatted could become a diagram line. *Not
  established:* how to tell one from prose reliably. Left to the
  importer's design.
- **George Williams's XML** is not an import format under this record. Its
  standard boxes could be converted to §4 by a table of abbreviations; its
  hand-drawn boxes could not.

## 4. The notation (author's strawman)

Every choice in this section is the author's, made to show that the shape
works. The working name is "crib text". None of it is settled. It applies
to a dance's diagram text; a diagram line is a picture and is not parsed
(§3.2). If the notation gets a repository of its own (§4.1), the definition
there replaces this section.

```text
%crib-0.1
T: Example Reel
M: 8x32 R
L: bars
C: A. Devisor, 2020
F: duple minor

A1 | 2 1s+2s S^ ; 2 TS ; 4 T.B |
A2 | 2 1s+2s S^ ; 2 TS ; 4 T.B |
B1 | 4 1s lead.down "wheel around" ;
> M1  W2
> W1  M2
     4 { 1s cast.up & 2s lead.up } |
B2 | 4 RHA ; 4 RL*1/2 |
```

The dance in the example is invented, and so is every figure, modifier
and dancer name in it: the vocabulary is not designed here.

- **Version line.** `%crib-0.1` as the first line, optional. It never
  changes what is shown (§3.3). With it, an editor may also list the
  strains it could not parse; without it, or with a version newer than the
  reader knows, it stays silent.
- **Comment.** A line whose first character is `%`. A `%` anywhere else is
  an ordinary character.
- **Header field.** A line of one capital letter, a colon and a value,
  anywhere before the first strain: `T:` title, `M:` music as repeats,
  count and tune type, `L:` the unit of every count (`bars`, the default,
  or `beats`), `C:` devisor and date, `F:` formation, `N:` note. A reader
  skips a letter it does not know. Text stored on a dance normally carries
  only `L:`, since the dance holds the rest; export writes them all.
- **Strain.** A label, then `|`, then boxes, then a closing `|`. It may
  run over several lines. A strain label never takes a colon, so it cannot
  be mistaken for a header field. A reader can check that a strain's
  counts add up. A strain is the unit of parsing: one with no closing `|`
  before the next label does not parse, and is shown as written.
- **Box.** A count, optionally who dances, a figure, and optionally a
  quoted annotation. Boxes are separated by `;`. A box may be a count and a
  quotation alone. A count may be a fraction.
- **Who dances.** One or more dancer names joined by `+`.
- **Figure.** An abbreviation, then `.` and a modifier (hand, shoulder,
  direction), then `*` and a fraction: `T.B` could be a two-hand turn and
  `RL*1/2` half rights and lefts.
- **Annotation.** Text in double quotes; a quote inside it is written
  `\"`. Every other character inside the quotes is literal, `|`, `;`, `&`
  and braces included.
- **Simultaneous group.** `{ … & … }`, after ABC's overlay. A count before
  the brace applies to every part.
- **Consecutive group.** `( … ; … )`, for a run that must sit where one
  box does, such as one side of a simultaneous group.
- **Picture line.** A line starting with `>` is kept verbatim, and
  consecutive picture lines form one picture. One space after the `>` is
  dropped. A picture may sit between strains or between the lines of one.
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

### 4.1 Where the notation lives

*The maintainer decided* (question 3 in §9) that the notation likely gets a
repository separate from this project. It defines the markup language and
offers compilers in several common languages, Dart among them, that people
can copy into their own projects.

George Williams and the Take a Dance team are consulted before generation
ships. Whether and when to contact them is the maintainer's to decide, and
nothing here authorizes anyone else to.

What follows from that is the author's proposal:

- **What a compiler does.** It parses the text and draws it as SVG, so one
  of them is the reference renderer question 3 asked about.
- **Its own licence.** This project is AGPL-3.0-only, so a compiler copied
  from here would bring those terms with it. For people to copy one freely,
  the new repository needs a permissive licence. The simplest order is to
  write the Dart compiler there and copy it into this app with its licence
  notice, as CONTRIBUTING.md asks for ported code. Which licence is the
  maintainer's choice, made when the repository is created.
- **One set of examples for every compiler.** The repository holds sample
  texts with their expected parse, and each compiler is tested against
  them. Without that, compilers in several languages drift apart.
- **Specification first.** The consultation needs a draft to react to, so
  the text of the specification comes before any compiler.

The first change (§9, question 1) needs none of this: it stores and shows
text and parses nothing.

## 5. Storage, sync and privacy

*The maintainer decided* (question 2 in §9) the shape of both: a new text
column and top-level key for a dance's diagram text, and a reserved
structural move with no beats for a diagram line. The limits, the treatment
of duplicates and the other details are the author's calls.

### 5.1 A dance's diagram text

A new text column on `dances` and a new top-level key in the dance record
and the share file.

- **Device Sync.** The key is written only when the text is not empty, and
  joins `omittedDanceDefaults`, so a dance without one keeps its wire hash
  (sync specification §6.7, "Sender/receiver contract"). A build since
  v0.7.0 that does not know a top-level key keeps it and sends it back; an
  older one reports the record as malformed and keeps the copy it had. So
  this needs no capability.
- **Share files.** A new archive schema version, stamped only when a dance
  holds a diagram text, as the tempo field did.
- **Privacy registry.** Classified as the dance's other choreography text
  is (`dances.calling_notes`): non-personal, no data subject, shareable.
  It is freeform, so a caller can type anything into it; the registry
  classifies such a field by intent.
- **Duplicates.** *Author's call:* not part of the choreography
  fingerprint, as the walkthrough is not. (The hook and the calling notes
  are.)
- **Limit.** 20,000 characters, the walkthrough's limit.

### 5.2 A diagram line

A diagram line is an entry in `figures` with a reserved structural move, as
`meanwhile`, `modifier` and `sequence` are, written with `beats: 0` and its
text in `params`. It then keeps its place through every edit to the sequence
with no bookkeeping. No key is added to a figure and no schema version
changes.

**What a build without this feature does with it.** The author read these
paths in the current code and did not run an older build. The handling of
a move a build does not know dates from issue 358, first released in
v0.1.0-beta.2:

- Device Sync applies the record. It refuses a dance only for a figure
  key, a `customOrigin` or a figure `schemaVersion` it does not know
  (`unsupportedFigurePath` in
  `packages/compendium_core/lib/src/serialization/figure_codec.dart`); a
  move id it does not know is not among them.
- The move and its `params` are kept and sent back unchanged; a stated
  `beats` is respected (`effectiveParams` in
  `packages/compendium_core/lib/src/taxonomy/taxonomy.dart`).
- The figure renders as its raw move id
  (`packages/compendium_core/lib/src/dialect/renderer.dart`), and the
  editor shows it read-only as an unrecognized move that can be reordered
  or deleted (`app/lib/src/widgets/figure_list_editor.dart`).

So on an older build the line survives, in place, and reads as the one
word of its move id with no picture. The maintainer accepted that
(question 2 in §9). The move id is permanent once written, so it is a plain
word, `diagram`, and does not depend on the notation's name (author's
call).

A diagram line belongs to a dance's sequence only. A compound figure or a
shorthand may not hold one: both validate their figures, and a build
without the feature would reject a move it does not know there.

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

**Limit.** 4,000 characters, the limit of a figure's walkthrough snippet.

Rejected:

- **A new figure `schemaVersion`**, to make older builds refuse the dance
  instead. `figureSchemaVersion` is one constant: it is stamped on every
  figure a build writes and is the ceiling a reader accepts. Raising it
  would make older builds refuse every dance edited on a newer build,
  diagram or not. The refusal also exists only in Device Sync; a share
  file is decoded without it.
- **A custom figure holding the text.** An older build would show the
  text, but as a figure, and would change it: its editor rewrites a custom
  figure's text through role-word canonicalisation on save
  (`app/lib/src/editor/figure_draft.dart`), and the renderer trims it and
  words it for the reader's dialect. A picture would not survive an edit
  on that device.
- **A separate list of diagram lines on the dance**, each anchored to a
  figure's index. An older build would keep the list (it is a top-level
  key) but would not move the anchors when it reorders figures, so
  diagrams would drift to the wrong place without notice.

## 6. Rationale

### Alternatives considered

- **Adopt George Williams's XML.** It exists, has a converter, and has
  been used on real dances. The maintainer chose free text (M2). The
  author's reasons for agreeing: XML is hard to type on a phone, is hard to
  read unrendered, and a box that needs a picture holds raw drawing
  commands. The vocabulary is shared, so conversion between the two stays
  possible for standard boxes.
- **Image attachments.** §3.1.
- **Draw everything from structure and store nothing.** ADR-008 §3.2
  already plans this for formations. It closes no import loss, covers
  contra only today, and gives a caller nowhere to keep a diagram from a
  book. It complements this record.
- **Plain text with no notation.** This is stage 1 of §3.4 and is what
  ships first. Until generation or stage 2 ships, the notation commits
  the app to nothing, because §3.3 shows every text as written.

## 7. Consequences

- A Take a Dance diagram line can be imported in place, with its layout.
- The notation can change without a change to any persisted format: the
  app stores text, and generated text states its version.
- The diagram text of a dance can disagree with its figures (§3.5), and
  generated wording stays in the dialect it was generated in (§3.2).
- A notation is only useful to others if it is specified outside this
  repository and has compilers they can use. Both are intended (§4.1) and
  neither exists. Until then this is an app feature with an aspiration.
- Generation waits on a draft specification and the consultation, so on
  other people's replies. The first change does not.
- Crib abbreviations are a convention dancers have to learn. The quoted
  fallback keeps a generated crib readable to those who have not.
- Monospace text does not reflow. At large text sizes a wide picture
  scrolls sideways.
- A device on a build without the feature shows a diagram line as one
  word (§5.2).

## 8. Revisit triggers

- Take a Dance adds a diagram feature beyond text lines.
- George Williams, the Take a Dance team or another project proposes a
  shared text notation, or objects to this one.
- Rubric compiles English dances, so positions could be generated as
  pictures.
- Callers ask for images often enough to pay for a binary record kind.

## 9. Questions, and the maintainer's answers

The maintainer answered questions 1 to 5 on 22 December 2026. Each
question is given with what the author recommended, which is what a plain
"yes" agrees to.

| Question | Answer |
| --- | --- |
| 1. **Scope of the first change.** Ship both storage places and monospace display first, generation after question 3's consultation, and leave the drawn crib to a later record? Recommended: yes. | "Yes." |
| 2. **Storage.** A new text column and top-level key for a dance's diagram text (§5.1), and a reserved structural move with no beats for a diagram line, accepting that a build without the feature shows it as one word (§5.2)? Recommended: yes to both. | "Yes." |
| 3. **The notation outside the app.** Publish the specification and a reference renderer separately, and consult George Williams and the Take a Dance team before generation ships? Recommended: yes; whether and when to contact them is the maintainer's to decide. | "Yes, we'll likely want this in a repo separate from this project, defining the markup language and offering compilers in several common languages" (and Dart) "that folks can copy from in their own projects." See §4.1. |
| 4. **Generated text going stale.** Should the app note that a dance's figures changed after its diagram text was generated? That needs one more stored value. Recommended: no for the first change. | "No." |
| 5. **An embedded image on import.** ADR-009 D1 allows no import loss, and this record has nowhere to keep an image (§3.1). Skip it and record an import gap on the dance, or hold the import design until images have a home? Recommended: the recorded gap, and amending ADR-006's reading of position diagrams to match when this is implemented. | "Yes", to the recommendation. |
| 6. **The name.** "Crib text" is a working name. Scottish dancers also use "crib" for written instructions in words. | Open. |

Question 5's answer also needs a note in ADR-009 D1, which it makes an
exception to. The author proposes adding it with the ADR-006 amendment.

**What the name holds up.** Only the separate repository and generation,
which writes the name into the version line. The first change uses the word
"diagram" throughout and can ship without it.
