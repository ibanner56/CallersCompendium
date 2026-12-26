# ADR-014: Lines that aren't steps, and steps left out of the count

- **Status**: Accepted (26 December 2026). Not implemented.
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: @ibanner56
- **Relates to**: issue
  [#3260](https://github.com/ibanner56/CallersCompendium/issues/3260);
  [ADR-006](006-english-country-dance-canonical-grammar.md) (answers §9.5,
  replaces §12.1 F4, and makes one exception to §5.5);
  [ADR-007](007-square-dance-canonical-grammar.md) §8.1 (breaks);
  [ADR-009](009-ecd-formations-aligned-with-ecddb.md) D1 (import without
  loss); [ADR-012](012-position-diagrams.md) (replaces D3, how a diagram line
  is stored).

## How to read this record

- **The maintainer decided** marks an answer the maintainer gave on
  26 December 2026. §2 records each question and answer.
- **Adopted** marks a detail that was part of the proposal the maintainer
  adopted in D1.
- **Author's call** marks a detail settled while this record was written, with
  the alternative it rejected. The maintainer reviews these in the pull
  request.
- **Not established** marks something this record depends on and nobody has
  checked.

## 1. Context

### 1.1 The gap

Written dance instructions hold lines that aren't steps: "Part 2", "All home",
a drawing of where everyone stands. They also hold steps that shouldn't add to
the dance's length: a livelier ending, or what to do the 2nd and 4th times.
A dance's figure list has nothing for either. A line of the first kind is kept
as free text with no beats, which the app treats as one more step, and a step
of the second kind is counted as more dance.

### 1.2 What the instructions hold

Counted in a snapshot of the dance tables of Take a Dance (takeadance.org, the
database ADR-009 calls ECDDB), about 1,600 instruction sets. The snapshot is
not committed. Proportions are rounded and describe the data in aggregate, as
in ADR-009 §1.1. They come from pattern matching, spot-checked by reading.

| Instruction sets with | Share |
| --- | --- |
| Any line that isn't a step | 40% |
| A comment ("All home") | 26% |
| A heading ("Part 2") | 16% |
| A position diagram | 4% |
| A passage that shouldn't add to the count | 2% |

- **Nearly nine headings in ten are numbered parts**, split evenly between
  "Part" and "Figure" and written about a dozen ways ("Part 2", "2nd Figure",
  "II"). The wording follows the collection a dance came from.
- **Parts start the tune again.** In about nine of ten dances with two or more
  numbered parts, the phrase labels go back to A1 in each part. In most of the
  rest a part is one strain of the tune, or the labels run on to A3 and A4.
- **About half the comments say where everyone is now.** Others teach, or say
  who leads the next time through.
- **An alternative comes after the dance it varies**, as a passage to swap in.
  A comment opens one about as often as a heading does.
- **Not every such passage is optional.** Some dances give "1st and 3rd times"
  and "2nd and 4th times", and both must be danced.
- **A step that points back** ("As in the first part") is common. A free-text
  step already holds one, with its own count, up to 64 beats.

### 1.3 What the app does today

Checked by running the core code of `main` at `0899acf70`, except where noted.

- **Labels are worked out from beats and wrap.** A dance of three parts to an
  AABB tune, with the structure set to one time through, labels each part A1
  A2 B1 B2. It also warns that the count is wrong. With the three parts joined
  by `+`, as ADR-006 F4 asked, there is no warning, and the second part is
  labelled C1 to D2.
- **A line of no beats takes the label of the phrase before it.** The text
  export prints a heading as `B2  Part 2 (0 bars)`, under the wrong phrase.
- **Extra `params` on a figure survive.** Device Sync accepts them, and the
  codec keeps them. A share file keeps them too (from reading
  `_sanitizeFigureJson`).
- **A `custom` line with extra `params` shows its `text`.** A use of a figure
  of your own (#1023) is already stored this way, so that every build can show
  the line.

## 2. What the maintainer decided

Three proposals were compared: lines that are only marked as not being steps;
those lines plus steps left out of the count; and a dance in structured parts,
each with a kind, a number and the times it is danced (§8). The maintainer was
sent six numbered questions, each with a recommendation, and answered on
26 December 2026: "Yes, yes, a, yes, b, yes".

| | Question | Answer |
| --- | --- | --- |
| **D1** | Adopt the second proposal? Heading, comment and diagram lines for every dance form, then steps left out of the count, then a setting for heading style. | Yes |
| **D2** | Change F4, so that a dance's tune structure is one time through the music? | Yes |
| **D3** | Keep an author's phrase label where the app's would differ: (a) on any step, or (b) only on steps left out of the count? | (a) |
| **D4** | Store diagrams the same way, replacing ADR-012's D3? | Yes |
| **D5** | Ask Take a Dance's team before this is final: (a) yes, or (b) rule now and tell them afterwards? | (b) |
| **D6** | Write up the ruling, with a list of implementation issues to approve before any is filed? | Yes |

F4 and ADR-012's D3 were earlier decisions of the maintainer's. Before the
proposals were written, the maintainer said that such decisions about English
dances, "particularly as it pertains to diagrams and representing data from
Take A Dance generally", were "changeable with justification". §4 and §3.4 give
the reasons.

## 3. Lines that aren't steps

### 3.1 What is stored

*Adopted.* A heading, a comment and a diagram are each a `custom` entry in the
dance's `figures`, with no beats and one more param, `lineKind`:

```json
{"schemaVersion": 1, "move": "custom",
 "params": {"text": "Second Figure", "beats": 0, "lineKind": "heading"}}
```

`lineKind` is `heading`, `comment` or `diagram`. No key is added to a figure
beside `params`, and no schema version changes. Nothing records what kind of
heading it is, or its number.

*Adopted.* Such a line is stored as typed by the user, never as an import gap
(`CustomOrigin.importGap`). Re-check re-reads import gaps, and in a test it
turned a few comments into steps and dropped their marker.

*Author's calls:*

- **A `lineKind` this build doesn't know** is read as a plain free-text line,
  so a kind added later is shown rather than hidden.
- **The marker decides, not the beats.** A marked line takes no time even if
  an older build has since given it a count. Rejected: letting a count turn
  the line back into a step, which would change a dance's length because of
  an edit on another device.
- **Only at the top level of a dance.** A container, a shorthand, a compound
  or a figure of your own can't hold one, as ADR-012 §5 has it for a diagram
  line. A `lineKind` anywhere else is ignored.

### 3.2 The words

*Adopted.* The app shows the words the author wrote. Role words follow the
reader's terms, as they do in every step and note, and import replaces the
terms it already replaces. Line breaks are kept.

*Adopted.* A reader can turn on a **heading style** setting that shows plain
numbered headings one way ("Part 2"). It is off by default, changes only what
is shown, and is the last of the three pieces of work. It reads English
headings only, and leaves a dance alone when its headings are misnumbered.

### 3.3 Phrase labels

*Adopted.* A phrase label prints above the first **step** of a phrase, and
again above the first step after a heading. A heading, comment or diagram
never has a label, and a comment or diagram never causes one to print again.

This needs care where a label is printed when it differs from the last one:
giving these lines an empty label would print the phrase's label again after
every comment in the middle of a phrase.

### 3.4 Diagrams

*The maintainer decided* (D4) that a diagram line is stored this way. It has
one more param, `drawing`, for the picture. `text` holds its caption, or the
word "Diagram" when it has none:

```json
{"schemaVersion": 1, "move": "custom",
 "params": {"text": "Facing down in lines of four", "beats": 0,
            "lineKind": "diagram", "drawing": "↓ M1 W1 M2 W2 ↓"}}
```

ADR-012 had rejected a custom figure because an older build rewrites and trims
its `text`, which would spoil a picture. That build doesn't touch other params.
In a test a drawing of several rows came through the codec and the clean-up a
save applies with its spacing and line breaks intact. So an older build now
shows the caption, where the reserved move would have shown the word
"diagram", and the app has one way to store these lines instead of two.
Everything else in ADR-012 stands.

## 4. One time through the music

*The maintainer decided* (D2) that a dance's phrase structure describes **one
time through the music**. A dance in three parts to an AABB tune has the
structure AABB. Components are joined with `+` only where the music itself
changes, such as a tune whose meter changes. This replaces ADR-006 F4.

The reason is §1.2: English sources start the labels again in each part, and
F4's structure can't.

*Adopted.* In a dance with a heading, the count is information, not a warning:
"64 bars, twice through the tune", or "8 bars more than twice through". A
warning would be wrong too often: about a quarter of the dances with headings
don't come to a whole number of times through, mostly for good reasons, such as
a coda or later parts that write out only what changes. A dance with no heading
keeps today's warning.

Structures already joined with `+` still work, and nothing converts them.

## 5. Steps left out of the count

*Adopted.* A step can be marked as not adding to the dance's length, with
`uncounted: true` in its `params`:

```json
{"schemaVersion": 1, "move": "ecd_hand_turn",
 "params": {"who": ["partners"], "hand": "right", "travel": 1, "beats": 16,
            "uncounted": true, "phraseLabel": "B2"}}
```

- It covers an alternative passage, a passage danced only some times through,
  a tag after the last time, and a summary of steps that are then written out.
- **The author's heading or comment says when it is danced.** The app never
  calls it an alternative and never fades it, because it may be required.
- **One action marks a whole passage**, and the mark is stored on each step,
  so moving or deleting a heading never changes the length of the dance.
- The editor shows a small "not counted" mark, and the total says how much was
  left out.
- An option of one step ("or arm right") stays in the step's note. A whole
  second version of a dance stays a separate, linked dance.

*Adopted*, as a condition of building it: `uncounted` and `phraseLabel` are
defined once, as something any step or container can carry, in the way a
container's title is. They are not undeclared extras. Today an unknown param
makes `validateFigure` report an error, and stops the silent upgrade of a
borrowed figure (ADR-010 §4.6): in an English dance a contra `swing` with an
extra param was not upgraded to `ecd_swing`.

*Author's calls:* both are read only at the top level of a dance, and on a
heading, comment or diagram they mean nothing.

## 6. An author's phrase label

*The maintainer decided* (D3) that any step can keep the phrase label its
author gave it, where the app's would differ. It is stored as `phraseLabel` in
the step's `params`.

Labels are still worked out from beats, and an import stores one only where the
two differ. Working them out fails in three ways that §1.2's sources show:

- about one set in five gives no counts, so every step would read A1;
- about one in twenty uses labels past two, such as A3 and B4, which a
  structure can't hold (a named phrase is played once or twice);
- a part longer or shorter than the tune puts every later label out.

Take a Dance keeps a label on each line, and ADR-009 D1 says its records must
come in without loss.

*Adopted.* Labels after a stored one carry on from it. Simulated on five
dances whose worked-out labels were wrong, this gave the source's own labels.
Four needed one to three stored labels each, and the fifth, which numbers
through to A5, needed nine.

*Author's calls:*

- **When the label names a phrase of the tune** (`B2`), the steps after it
  carry on from the start of that phrase. A label for several phrases (`A1+2`)
  counts as its first. Any other label (`A3`, `Tag`) is shown, and the steps
  after it are labelled as if it weren't there.
- **On steps left out of the count,** the label belongs to that passage. A step
  with none continues the one before it, and the counted steps after the
  passage are not affected. So a label is stored where a phrase starts, as a
  page prints it. Rejected: a label on every step of the passage, which says
  the same thing many times and can disagree with itself.
- **At most 50 characters on one line**, the length Take a Dance allows.
  Rejected: accepting only names like `B2`, which would lose "2nd A1".

A stored label can go stale when someone changes the steps above it, and a
label the app works out can't. That is the cost of D3.

## 7. What each part of the app does

*Adopted*, except where marked.

| Part | Heading, comment, diagram | Step left out of the count |
| --- | --- | --- |
| Total and phrase labels | Takes no time | Takes no time; shows its own label |
| Text search | Finds the words of a heading, a comment and a caption | Found |
| Figure search | Skipped | Found, under the label it shows |
| "X then Y" search | Skipped: the steps on either side are neighbours | Read in list order (see below) |
| Program matrix; first and last figure | Skipped | In the matrix; never the first or last figure (author's call) |
| Rubric (ADR-008) | Skipped, so such a line no longer stops the check | Left out of the check (author's call) |
| Comparing two versions | Ignored, as notes are | The mark is a difference; the label alone isn't |
| Duplicate detection | Part of the fingerprint, on every build | Part of the fingerprint |
| Display, Perform, PDF and print | A heading as a heading, a comment in its own style, a diagram in a monospace font | In place, with its label |
| Text export | On a line of its own, with no count | With its label |
| Device Sync, backup, share file | Kept | Kept |
| A build without this | Shows the words, or a diagram's caption, as a free-text line | Counts the step, as today; keeps the mark |

- **"X then Y" is not exact around a passage left out of the count.** It can
  pair the last step before the passage with the first step in it, and it can
  miss the join from the last counted step back to the first. *Adopted:* exact
  pairing needs another column in the index, for about 2% of dances.
- **Duplicates.** Every line stays in the fingerprint, so that all builds agree
  (ADR-012 §5). Two copies of a dance that differ only by a heading are then
  two dances to duplicate detection, though comparing them finds no difference.
- **The derived index.** *Author's call:* the release that adds these rules
  asks for a rebuild of the derived rows. A dance that reached a device before
  it was updated was indexed by the older rules.

**Which forms.** *The maintainer decided* (D1): every form. In a square, a
heading can name a break whose calls were copied in. Breaks stay records of
their own (ADR-007 Q6).

**Who leads the next time through** is a comment line. A finishing order
already has a field on an English formation (ADR-009).

**Import.** *Adopted.* One line in the source becomes one line in the dance, in
its place. A Markdown heading inside a dance, which the text importer leaves
out today, becomes a heading line when figures follow it. *Author's call:* one
that only names the list ("Figures", "Instructions") is still left out, since
it isn't a part of the dance. An import never marks a step as left out of
the count by itself. It asks: a test for phrase labels that come round again
flagged about 30 of Take a Dance's sets, and was right about half the time.

**Lines already stored as free text.** *Adopted.* Re-check offers to turn the
ones that read as headings into heading lines, and changes nothing silently.
The pattern tried recognised about 92% of real headings. Its only matches among
about 13,000 steps were headings that had been entered as steps. Any other
line has a "Make this a heading" action.

**Privacy.** There is no new column or setting for the lines, the mark or the
label: they travel inside `dances.figures_json` and take its classification.
The heading style is a new setting, and is classified when it is added.

**Limits.** A drawing keeps ADR-012's 4,000 characters.

## 8. Alternatives considered

- **Lines only.** The first of the three proposals: §3 without §5 and §6. An
  alternative ending would still count as more dance.
- **A dance in parts.** The third: a heading that stores its kind (part,
  chorus, coda), its number, and the times it is danced, with the app writing
  "Part 2" for the reader. It gives one style across a collection, and could
  show only what applies this time through. It would ask for a kind on every
  heading to help the few dances that need a different count, some headings
  have no kind, and a wrong one would be stored and shared. A kind can be added
  to §3's lines later with nothing to convert.
- **A switch on the heading** that leaves everything below it out of the count.
  Deleting a heading would then change the length of the dance, and a comment,
  which opens these passages as often, couldn't have one.
- **Named spans kept beside the figure list.** An older build that reorders
  figures would leave them pointing at the wrong ones, which is why ADR-012
  rejected the same shape for diagrams.
- **A reserved move** for each kind of line, as ADR-012 first chose for a
  diagram. An older build shows the move's name and hides the words, so "Part
  2", which every build shows today, would become "heading".
- **A new key beside `params`.** Device Sync on an older build refuses a dance
  with a figure key it doesn't know.
- **Turning the phrase labels back to A1 at every numbered heading.** Tried on
  the headed sets with full counts, it corrected seven and broke six, in which
  a part is one strain of the tune.

## 9. Consequences

- The app can tell a heading from a line it failed to read.
- Every place that lists or counts figures has to ask whether a line is a step,
  and whether it counts. One that forgets shows a heading as a step.
- Two copies of a dance entered under F4 and under D2 have different phrase
  structures, so duplicate detection treats them as two dances.
- Devices on different versions can show different totals for a dance with a
  step left out of the count.
- "Part 2" and "Second Figure" stay different words unless the reader turns on
  the setting.
- The app knows that a step isn't counted, not why.
- Perform can't say "3rd time through" or hide what doesn't apply.

## 10. Order of work

*The maintainer decided* the order of the three pieces (D1). How each is split
is a proposal. None of these is filed as an issue: each needs the maintainer's
approval (D6).

1. **Lines that aren't steps**
   1. The `lineKind` and `drawing` params, one shared test for "is this a
      step", and that test in the count, the index, the matrix, "X then Y",
      comparison and Rubric.
   2. Display: the editor, the dance page, Perform, print, PDF and text export.
   3. The count as information in a dance with a heading, and one time through
      as the structure (§4), with the user guide.
   4. Converting stored lines: Re-check's offer, and "Make this a heading".
   5. The text importer keeps a Markdown heading that starts a part.
2. **Steps left out of the count, and authors' labels**
   1. `uncounted` and `phraseLabel`, defined for every step, in the count, the
      labels, the index and comparison.
   2. The editor: marking a passage, and editing a label.
   3. Import questions about passages that may not count.
3. **The heading style setting.**

A Take a Dance importer isn't designed yet (ADR-009 §5). When it is, it writes
these lines and labels from the start.

## 11. Not established

- **An older release.** The behaviour of a build without this was read from,
  and run on, today's code, which also doesn't know these params. No released
  build was tried.
- **Any screen.** The labels and totals were simulated. Nothing was built.
- **How text and spreadsheet exports hold a comment, a drawing, the "not
  counted" mark or a stored label**, so that an import reads them back. A
  heading can be recognised by its words. This is for the export work (1.2,
  2.1) to design.
- **What Take a Dance's team thinks.** ADR-006 §9.5 planned to ask them first.
  The maintainer decided to rule now and tell them afterwards (D5).

## 12. Revisit triggers

- Take a Dance adds a way to mark an alternative, or a passage danced only some
  times through.
- Callers ask for Perform to show only what applies this time through.
- Headings in other languages become common enough that reading English ones
  isn't enough.
- Other structure needs a heading's kind, such as finding dances with a chorus.
