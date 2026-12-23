# ADR-013: Crib text for a whole dance

- **Status**: Proposed (23 December 2026). No implementation exists, and
  nothing here is scheduled. Split out of
  [ADR-012](012-position-diagrams.md), where it was first written on
  22 December 2026. Whether to build it at all is question 1 in §9.
- **Roadmap item**: none.
- **Deciders**: @ibanner56
- **Relates to**: [ADR-012](012-position-diagrams.md) (diagrams of where
  the dancers stand),
  [ADR-006](006-english-country-dance-canonical-grammar.md),
  [ADR-008](008-rubric-choreography-assistance.md) and
  [the sync specification](../design/sync-spec.md).

## How to read this record

Each decision says who made it:

- **The maintainer decided** marks a direction the maintainer gave on
  22 December 2026, when this and ADR-012 were one proposal. §2 and §9
  quote each one. The answers then included shipping this in the first
  change. The author reads the split as reopening whether to build it, and
  so treats those answers as settling its shape if it is built. The
  maintainer has not said that; question 1 in §9 asks.
- **Author's call** marks a choice the author of this record made, with the
  alternative it rejected. The maintainer reviews these in the pull request.
- **Not established** marks something this record depends on and the author
  did not verify.

## 1. Context

### 1.1 What this is for

A **crib** shows a whole dance at a glance: every strain, and what everyone
does in it, in a few abbreviated boxes. A caller or dancer who knows the
dance uses it as a reminder. That is a different thing from a position
diagram, which shows where everyone stands at one moment (ADR-012).

This record closes no gap with Take a Dance. The maintainer, asking whether
it does, added that the question is "not an invalidation of the proposal".
Take a Dance's diagrams are positions, and none of them is a crib (ADR-012
§1.1).

*Not established:* that callers who use this app want cribs. The case for
them rests on their long use in Scottish dancing, on George Williams
drawing them for English dances (§1.2), and on the maintainer's interest in
a notation "that works for everyone" (§2, M2). The author has asked no
callers.

The app already has a compact view of a dance, its figure list. It has no
abbreviated one, and nothing that lays a strain out in a row.

### 1.2 Crib diagrams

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

### 1.3 ABC notation as the model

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

Take a Dance keeps a tune's score as ABC text and draws it in the browser.
The app does not read or write ABC today; a dance's tunes are a list of
names.

## 2. What the maintainer decided

Each is quoted from the maintainer's messages of 22 December 2026.

- **M2. The notation is semi-structured free text, modelled on ABC, not
  tag-driven XML.** Of ABC notation: "what I would like is something like
  that: semistructured free-text rather than tag driven XML. That means
  that we depart from George's work, but hopefully we end up with a system
  that works for everyone" and one that sees "more widespread use long
  term."
- **M3. The text is stored with the dance.** Asked whether the text should
  live as lines between figures or as one diagram text per dance: "support
  both (since we're going to offer to generate this text)". The lines
  between figures are ADR-012's; the one text per dance is this record's.
- **M4. The app offers to generate the text.** The same reply, and "yes"
  when asked whether the app should also generate this text from
  structured figures.

The markers start at M2 because M1, storing diagrams as Take a Dance does,
belongs to ADR-012. The maintainer's answers to this record's questions are
in §9.

Everything below is the author's proposal for carrying those out, except
where it cites one of them or an answer in §9.

## 3. Decision

### 3.1 One text per dance

A dance's crib text is one text field on the dance holding a whole crib in
the notation of §4: every strain, in order. This is what generation (§3.4)
fills.

*Author's call:* it is not dialect-aware. Calling notes and the walkthrough
have their role words put into the reader's dialect; crib text is shown as
written. Generated text is worded in the dialect in use when it is
generated and stays that way. Rejected for now: substituting role terms in
the text, which needs the who-dances vocabulary that §4 leaves undesigned.

### 3.2 Reading never fails

*Author's call.* Text that the app cannot parse is not an error. Every
character of it is shown as written, in a monospace font, so a crib written
for a later version of the notation still shows. Rejected: validating on
entry.

### 3.3 Display in two stages

*The maintainer decided* the order (question 2 in §9). The details are the
author's calls.

1. **Monospace text.** Shown as written, without wrapping, scrolling
   sideways when it is wider than the screen, at the user's text size.
   Print and PDF export use a monospace face. This stage needs no parser.
2. **A drawn crib.** The app parses the text (§4) and draws boxes, dividers
   and symbols. Where a strain does not parse, that strain's lines fall
   back to stage 1, comments included.

Stage 2 is left to a later record and is not committed to here.

**Screen readers.** A screen reader reads the characters, which is usable
for a crib of abbreviations. The dance's figure list remains the accessible
equivalent.

### 3.4 Generating the text (M4)

The app writes a dance's crib text from its figures on request. *Author's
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
| A diagram line (ADR-012) | Picture lines, in place |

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
choreography; the crib text is a view the caller may then edit by hand. The
app does not parse a crib back into figures and does not keep the two in
step. Rejected: reading the notation as an import format for figures, which
would make it a second figure grammar beside ADR-006's. *The maintainer
decided* (question 5 in §9) that the app does not, at first, say when
figures changed after the text was generated.

Generation writes abbreviations into callers' libraries, so it fixes the
syntax it uses. *The maintainer decided* (questions 2 and 4 in §9) that it
ships after the consultation on the notation, not with the storage and
display.

### 3.5 Import

**George Williams's XML** is not an import format under this record. Its
standard boxes could be converted to §4 by a table of abbreviations; its
hand-drawn boxes could not.

## 4. The notation (author's strawman)

Every choice in this section is the author's, made to show that the shape
works. The working name is "crib text". None of it is settled. It applies to
a dance's crib text, not to a diagram line (ADR-012). If the notation gets a
repository of its own (§4.1), the definition there replaces this section.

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
  changes what is shown (§3.2). With it, an editor may also list the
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
  ADR-012 §4 describes how a position diagram could be read.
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
- **Paths.** A picture line is the only picture in this version. Paths
  between figure boundaries are what ADR-008 calls animation and leaves to a
  visualization plugin.

### 4.1 Where the notation lives

*The maintainer decided* (question 4 in §9) that the notation likely gets a
repository separate from this project. It defines the markup language and
offers compilers in several common languages, Dart among them, that people
can copy into their own projects.

George Williams and the Take a Dance team are consulted before generation
ships. Whether and when to contact them is the maintainer's to decide, and
nothing here authorizes anyone else to.

What follows from that is the author's proposal:

- **What a compiler does.** It parses the text and draws it as SVG, so one
  of them is the reference renderer question 4 asked about.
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

If the position notation of ADR-012 §4 is ever published for others, it
could live in the same repository. Nobody has decided that.

## 5. Storage, sync and privacy

*The maintainer decided* the shape (question 3 in §9): a new text column
and a new top-level key for a dance's crib text. The rest are the author's
calls. This is a persisted format, so it is built only if question 1 in §9
is answered yes.

- **Device Sync.** The key is written only when the text is not empty, and
  joins `omittedDanceDefaults`, so a dance without one keeps its wire hash
  (sync specification §6.7, "Sender/receiver contract"). A build since
  v0.7.0 that does not know a top-level key keeps it and sends it back; an
  older one reports the record as malformed and keeps the copy it had. So
  this needs no capability.
- **Share files.** A new archive schema version, stamped only when a dance
  holds a crib text, as the tempo field did.
- **Privacy registry.** Classified as the dance's other choreography text
  is (`dances.calling_notes`): non-personal, no data subject, shareable.
  It is freeform, so a caller can type anything into it; the registry
  classifies such a field by intent.
- **Duplicates.** *Author's call:* not part of the choreography
  fingerprint, as the walkthrough is not. (The hook and the calling notes
  are.)
- **Limit.** 20,000 characters, the walkthrough's limit.

## 6. Alternatives considered

- **Adopt George Williams's XML.** It exists, has a converter, and has
  been used on real dances. The maintainer chose free text (M2). The
  author's reasons for agreeing: XML is hard to type on a phone, is hard to
  read unrendered, and a box that needs a picture holds raw drawing
  commands. The vocabulary is shared, so conversion between the two stays
  possible for standard boxes.
- **Do nothing.** ADR-012 closes the gap that started this work without
  any of it. This is a real option, and question 1 in §9 asks about it.
- **Link to a crib elsewhere.** A dance can already carry a link, and George
  Williams publishes drawn cribs for English dances. That costs nothing and
  helps only for dances someone else has drawn.
- **Plain text with no notation.** Stage 1 of §3.3. Until generation or
  stage 2 ships, the notation commits the app to nothing, because every
  text is shown as written (§3.2).

## 7. Consequences

- The notation can change without a change to any persisted format: the
  app stores text, and generated text states its version.
- The crib text of a dance can disagree with its figures (§3.4), and
  generated wording stays in the dialect it was generated in (§3.1).
- A notation is only useful to others if it is specified outside this
  repository and has compilers they can use. Both are intended (§4.1) and
  neither exists. Until then this is an app feature with an aspiration.
- Generation waits on a draft specification and the consultation, so on
  other people's replies.
- Crib abbreviations are a convention dancers have to learn. The quoted
  fallback keeps a generated crib readable to those who have not.
- Monospace text does not reflow. At large text sizes a wide crib scrolls
  sideways.

## 8. Revisit triggers

- Callers ask for cribs, or say they would not use them.
- George Williams, the Take a Dance team or another project proposes a
  shared text notation, or objects to this one.

## 9. Questions, and the maintainer's answers

Question 1 is new with the split and is open. The maintainer answered 2 to 5
on 22 December 2026, when this and ADR-012 were one proposal. Each is given
with what the author recommended, which is what a plain "yes" agrees to.
The questions said "diagram text" where this record says "crib text". In 2,
"both storage places" means this text and ADR-012's diagram line; 3 asked
about the diagram line too. Those parts are in ADR-012 §2.

| Question | Answer |
| --- | --- |
| 1. **Build this at all?** The maintainer wants the notation (§2); no caller has asked for cribs, as far as the author knows (§1.1). Recommended: not now. Build ADR-012 first, and ask some callers, and George Williams, whether they would use it. | Open. |
| 2. **Scope of the first change.** Ship both storage places and monospace display first, generation after question 4's consultation, and leave the drawn crib to a later record? Recommended: yes. | "Yes." |
| 3. **Storage.** A new text column and top-level key for the text (§5)? Recommended: yes. | "Yes." |
| 4. **The notation outside the app.** Publish the specification and a reference renderer separately, and consult George Williams and the Take a Dance team before generation ships? Recommended: yes; whether and when to contact them is the maintainer's to decide. | "Yes, we'll likely want this in a repo separate from this project, defining the markup language and offering compilers in several common languages" (and Dart) "that folks can copy from in their own projects." See §4.1. |
| 5. **Generated text going stale.** Should the app note that a dance's figures changed after its crib text was generated? That needs one more stored value. Recommended: no for the first change. | "No." |
| 6. **The name.** "Crib text" is a working name. Scottish dancers also use "crib" for written instructions in words. It holds up only the separate repository and generation, which writes the name into the version line. | Open. |
