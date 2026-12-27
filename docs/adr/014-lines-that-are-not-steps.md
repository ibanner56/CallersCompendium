# ADR-014: Lines that aren't steps, and steps left out of the count

- **Status**: Accepted (26 December 2026), and built. The lines of §3.1 and §3.4 are
  built: they are stored, everything that counts, times, searches or compares
  figures skips them, and the editor, the dance page, Perform, print and the
  exports write and show them (§10, 1.1 and 1.2). So is §4 (§10, 1.3), and the
  stored lines can be made headings and comments (§10, 1.4), and the text
  importer keeps a Markdown heading over figures (§10, 1.5). The mark of §5 and
  the label of §6 are stored, and everything that counts, labels, searches,
  compares or exports steps goes by them (§10, 2.1). The dance editor sets both
  (§10, 2.2). The text and spreadsheet imports store an English dance's labels,
  and ask about a passage that may not count (§10, 2.3). A setting shows
  numbered headings one way (§10, 3).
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
  request, and where one has since been confirmed, the text says so.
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
- **A line of no beats that falls between two phrases takes the label of the
  first.** The text export prints a heading as `B2  Part 2 (0 bars)`, under the
  wrong phrase.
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
| **D1** | Adopt the second proposal? Heading, comment and diagram lines for every dance form, then steps left out of the count, then a setting for heading style. The stored names (`lineKind`, `drawing`, `uncounted`, `phraseLabel`) are hard to change once released. | Yes |
| **D2** | Change F4, so that a dance's tune structure is one time through the music? The stated cost: two copies of a dance entered under different rules won't match as duplicates. | Yes |
| **D3** | Keep an author's phrase label where the app's would differ: (a) on any step, with later labels carrying on from it, or (b) only on steps left out of the count? | (a) |
| **D4** | Store diagrams the same way, replacing ADR-012's D3? | Yes |
| **D5** | Ask Take a Dance's team before this is final: (a) yes, or (b) rule now and tell them afterwards? | (b) |
| **D6** | Write up the ruling, with a list of implementation issues to approve before any is filed? | Yes |

The answers follow the recommendations, except D5, where (a) was recommended.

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

*Author's calls:*

- **Such a line is stored as typed by the user**, even when it was imported.
  Rejected: marking an imported one as an import gap
  (`CustomOrigin.importGap`). Re-check re-reads import gaps, and in a test it
  turned a few comments into steps and dropped their marker.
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

*Author's calls* on that setting:

- **Plain numbered** is a number and nothing else: "Part 2", "Second Figure",
  "Fig. ii:", "II" (`partHeadingNumber`). "Part 2: slower" and "Chorus" keep
  their words. Rejected: changing the number inside a longer heading, which
  would mix the author's words with the app's.
- **Misnumbered** is any run of numbered headings that isn't 1, 2, 3 through the
  dance. It may start at 2 where steps come before that heading, which are then
  the first part. "Part 2: slower" and "II slower" count in the run, though they
  keep their words: without them, the figures inside "Part 1: slow" and "Part 2:
  fast" would read as parts of the dance. A dance with lettered parts ("Part A")
  is left alone for the same reason. Rejected: numbering the parts afresh, which
  would hide a slip in the source, or a figure counted inside a part.
- **What is shown** is the dance's page, Perform, and everything that prints.
  The dance editor and a comparison of two copies show the stored words, and a
  text, spreadsheet or file export keeps them, because it can be read back.
  Rejected: changing exports too, which would store the app's words in the next
  collection. Text selected on a dance's page and copied is what the page shows.
- **Always "Part 2" in English**, in every language of the app, as the
  dance's figures are.

### 3.3 Phrase labels

*Adopted.* A phrase label prints above the first **step** of a phrase, and
again above the first step after a heading. A heading, comment or diagram
never has a label, and a comment or diagram never causes one to print again.

This needs care where a label is printed when it differs from the last one:
giving these lines an empty label would print the phrase's label again after
every comment in the middle of a phrase.

*Author's call:* a label also prints on the first step of a passage left out of
the count (§5), and on the first counted step after it, even when it is the same
as the last one printed. Another B2 usually follows the dance's own B2, and
would otherwise show no label.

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

*Adopted.* The caption moves from the figure's note, where ADR-012 had it, to
`text`. *Author's call:* a `text` of exactly "Diagram" means there is no
caption. A build with this feature then shows only the picture, and a screen
reader hears its characters, as ADR-012 §7 describes. The rest of ADR-012
stands.

*Author's call:* a diagram line with no picture shows its caption. One with
neither isn't saved, and a source's line that is wholly empty isn't imported,
because it holds nothing. Rejected: keeping it, which would leave an empty line
on every screen. One with a note or teaching text of its own is kept, since
dropping it would lose words (author's call, made while building this). A
heading or a comment with no words is treated the same way, for the same
reason (author's call, made while building the editor for it). A
source's line that held only an embedded image isn't empty: it leaves an import
gap, as ADR-012 D5 decided.

## 4. One time through the music

*The maintainer decided* (D2) that an English dance's phrase structure describes
**one time through the music**. A dance in three parts to an AABB tune has the
structure AABB. `+` still joins the strains of one tune, its phrases of
different lengths, and a change of meter. It no longer adds another part of the
dance. This replaces ADR-006 F4.

The reason is §1.2: English sources start the labels again in each part, and
F4's structure can't.

*Adopted.* In a dance with a heading, the count is information, not a warning:
"64 bars, twice through the tune", or "8 bars more than twice through". A
warning would be wrong too often: about a quarter of the dances with headings
don't come to a whole number of times through, often for good reasons, such as
a coda or later parts that write out only what changes. A dance with no heading
keeps today's warning.

*Author's calls:*

- **English dances only.** F4 is a rule for English dances, so this is too.
  Contra and squares keep their structures, where a tune played twice carries on
  to C and D. Rejected: changing every form, which the question didn't ask. The
  maintainer confirmed this on 26 December 2026, after D2.
- **The count as information** applies in any form that shows a count. Rejected:
  English only, which would keep a wrong warning in another form's dance with
  headings.
- **Where it shows** (`TuneCount`): in the editor in place of the total, and on
  the dance's page under the figures, always, not only when it is uneven.
  Rejected: on the page only when something is left over, which would read as
  the warning this replaces.
- **In beats where a label has moved a step** (§6) and the tune's phrases differ
  in beats per bar (`TuneCount.moved`). The count read in bars from the top of
  the tune can be another number than the steps' own bars come to. Rejected:
  adding up each step's bars, since what is over or missing has no place in the
  tune to be read from.
- **Less than once through** says what is missing, "28 bars, 4 bars less than
  once through the tune".
- **Another form's dance** says "phrase structure" where an English one says
  "tune". A contra's eight phrases may be a tune played twice, so "once through
  the tune" could be wrong there. Rejected: the same words for every form.
- **Structures already joined with `+` for several parts** still work, and
  nothing converts them. With headings, such a dance reads "once through
  the tune" for all its parts together. Rejected: converting them, because the app
  can't tell a second part from a longer tune.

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
  left out. The dance's page, Perform and print show the mark too (*author's
  call*, below).
- An option of one step ("or arm right") stays in the step's note. A whole
  second version of a dance stays a separate, linked dance.

*Adopted*, as a condition of building it: `uncounted` and `phraseLabel` are
defined once, as something any step or container can carry, in the way a
container's title is. They are not undeclared extras: an unknown param makes
`validateFigure` report an error, and stops the silent upgrade of a borrowed
figure (ADR-010 §4.6). In an English dance a contra `swing` with an extra param
is not upgraded to `ecd_swing`.

*Author's calls:*

- **Both are read only at the top level of a dance**, and mean nothing on a
  heading, comment or diagram.
- **Grouping.** The editor groups steps into a container only when all of them
  are left out of the count, or none is, and only the first has a stored label.
  The group takes the mark and that label, and ungrouping gives them back. Where
  two versions are compared step by step, a marked group's steps count as marked.
  Rejected: a group holding a marked step, which would count it again without
  saying so. A build without this can still make such a group, and the step then
  counts.
- **A free-form square** shows a total but no phrase labels. A marked step is
  left out of the total. A stored label is kept, but isn't shown and places nothing.
- **What one action marks**, settled while building it (§10, 2.2). In the menu
  of a comment, the steps under it up to the next heading or comment, which are
  the passage it opens (§6, rule 5). In a heading's, the steps under it up to the
  next heading, whatever comments are among them. In a step's, that step. When
  all of them are left out already, the same place in the menu counts them again.
  Rejected: selecting rows first, which the editor has no way to do; and one
  range for headings and comments alike, which would leave the end of a part
  counted because of a remark in the middle of it.
- **The total** says what is left out in the unit it is in itself: "64 bars,
  twice through the tune; 8 not counted". The dance's page has that line under
  the figures too, with a heading or without, except in a free-form square, whose
  page has no total. Beside bars, steps that don't come to half bars are given
  in beats, and it says so. Steps that have no beats leave nothing out of it.
- **Where the mark shows.** Under the step's words on the dance's page and in
  Perform, as in the editor. In the printed dance and a program's figures it is
  with the count, in the words and brackets of a text export (§7), so that a
  line copied from the page reads back (but not one with a progression mark,
  which print puts before the count). On a calling card it follows the words on
  their line, since a line more for each step would push steps off a full card.
  It says something about a count, so a card that leaves the counts out leaves
  it out too, and only the heading or the comment tells such a passage apart
  there; and text selected on the dance's page copies neither (**Copy dance**
  writes both). Added after the rest of this section was built. Rejected: the
  mark in the editor and the exports alone, as first built, since the dance's
  page, Perform and a printed dance then showed a count that the total left out,
  and didn't say so.
- **A copy of a step** keeps the mark, and not the label, since one that names
  a phrase, stored again, would start the phrase over. The copy reads as the next
  step does: with the same label while the phrase goes on (§6, rule 3), or the
  next phrase's.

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

*The maintainer decided* (D3) that later labels carry on from a stored one.
Simulated on five dances whose worked-out labels were wrong, this gave the
source's own labels, and most needed one to three stored labels.

*Author's calls*, the rules that make this exact. A step's **place** is how far
through the tune its count has reached.

1. **A label that names a phrase of the tune** (`B2`) moves the place to the
   start of that phrase, and later steps are labelled from there. A label for
   several phrases (`A1+2`) is shown as written, and moves the place to the
   first of them.
2. **Any other label** (`A3`, `Tag`) doesn't move the place, because the tune
   has no such phrase to carry on from. After it, labels go on as they would
   have without it. D3 has later labels carry on from a stored one, and here the
   tune gives nothing to carry on from. Rejected: guessing the next label from
   the name. In the sources A4 follows A3 most often, but B3 or A1 can too. The
   maintainer confirmed this rule on 26 December 2026, after D3.
3. **A stored label holds** for the steps after it until the count reaches the
   next phrase or another label is stored. One for several phrases holds to the
   end of the last. So a step with no count keeps the label above it, and the
   second step of an `A3` phrase still reads A3.
   Rejected: showing a label on its own step only. Tried on about 1,400
   instruction sets, that gave a later step the wrong label in about 4% of
   them, and holding the label in about 1%.
4. **An import stores a label on any step that would otherwise show a different
   one from the source**, including a step the source leaves unlabelled. That
   covers the last 1%. It compares them after the person importing has said which
   passages are left out of the count.
5. **A passage left out of the count has a place of its own**, and follows the
   same rules. A passage is a run of marked steps, and a heading, a comment or a
   counted step ends it. It starts at the beginning of the phrase that the last
   counted step before it is in, or of the tune when there is none. So two
   endings in a row both start at B2. The counted steps after it are not
   affected. Marking a passage in the editor works the labels out again: it
   stores none, and keeps those already stored. Rejected: letting a passage run
   on across a comment, which would label the second of two endings A1.
6. **At most 50 characters on one line**, the length Take a Dance allows.
   Rejected: accepting only names like `B2`, which would lose "2nd A1".

*The maintainer decided* on 26 December 2026, after D3, which imports store a
label by rule 4: the text and spreadsheet imports, for an **English dance** only.
In a contra or a square dance they leave a source's labels out, as before.

*Author's calls*, made while building that (§10, 2.3):

- **A step with no label of its own is under the label above it**, until the next
  heading. That is how rule 4 reads "a step the source leaves unlabelled".
  Rejected: comparing only the steps that have a label, which would show a long
  A1's last step as A2. In **Add figures from text** a combination of the user's
  own is one row, with one label, for the first of its figures. Where it runs past
  the end of its phrase, the figures there show the labels the app works out.
- **A label may be on its step's line, on a line above it, at the start of the
  heading above it (`B2 (last time)`) or in the name of a spreadsheet's column.**
  On a line of its own it is never a step, in any form of dance.
- **`C1` or `C2` with only a space after it** is a phrase only where the labels
  show that the tune has a C part: C1 and then C2 come after a B phrase, with no A
  or B after them, and each A and B is written the same way (`B1 set`, not `B1:
  set`). Anywhere else it may be a couple or a corner (`C1 cast off`), so it stays
  in the step's words. So does the code of any other dancer (`R1`, `L1`).
  Rejected: reading it as a label anywhere, or once there is a B phrase; either
  would give a couple's steps the label C1.
- **A label starts a step**, so `A1 lead up; B1 set` is two, except in a line whose
  one count is at its end, as the app exports a step.
- **Add figures from text**, in the dance editor, does the same.
- **The Caller's Companion and Dance Organiser imports are unchanged**: they
  store none.

A stored label can go stale when someone changes the steps above it, and a
label the app works out can't. That is the cost of D3.

## 7. What each part of the app does

*Adopted*, except where marked.

| Part | Heading, comment, diagram | Step left out of the count |
| --- | --- | --- |
| Total and phrase labels | Takes no time | Takes no time in the dance; has a place of its own (§6) |
| Text search | Finds the words of a heading, a comment and a caption | Found |
| Figure search | Skipped | Found, under the label it shows (see below) |
| "X then Y" search | Skipped: the steps on either side are neighbours | Read in list order (see below) |
| Program matrix | Skipped | In the matrix, but never marked as the dance's first figure (author's call) |
| Matrix collisions, bars, and warnings about crossing a phrase | Skipped | Use the passage's own place (author's call, see below) |
| Rubric (ADR-008) | Skipped, so such a line no longer stops the check | Left out of the check (author's call) |
| Comparing two versions | Ignored, as notes are | The mark is a difference; the label alone isn't (author's call) |
| Duplicate detection | Part of the fingerprint, on every build | Part of the fingerprint |
| Display, Perform, PDF and print | A heading as a heading, a comment in its own style, a diagram in a monospace font | In place, with its label and a "not counted" mark (the mark is the author's call, §5) |
| Text and spreadsheet export | On a line of its own, marked for what it is, with no count (see below) | With its label and "not counted" beside its count (see below) |
| Device Sync, backup, share file | Kept | Kept |
| A build without this | Shows the words, or a diagram's caption, as a free-text line | Counts the step, as today; keeps the mark |

- **"X then Y" is not exact around a passage left out of the count.** It pairs
  the passage's first and last steps with the counted steps beside them, and
  misses the join between the counted steps on either side, or from the last back
  to the first. *Adopted:* accept this. Exact pairing needs another column in the
  index, for about 2% of dances.
- **Searching by phrase.** *Author's call:* the list of phrases to search in also
  offers stored labels that no phrase structure gives, such as A3.
- **Timing inside a passage left out of the count.** The matrix compares when
  two neighbouring dances use a figure, a step's bars depend on where it starts
  when the tune's meter changes, and the editor warns about a call that crosses a
  phrase or a sequence longer than one. Each uses the passage's own place, in the
  same time through as the last counted step before it.
  Rejected: leaving the passage out of collisions, which would hide a clash in
  one that is danced every second time.
- **In an exported text** a heading, a comment and a diagram are marked, so that
  an import reads each back as what it was: `— Part 2 —`, `» All home`, and a
  diagram's caption after `┌`, its rows after `│` and `└` to end it.
  *Author's call*, made while building it (§10, 1.2). The marks are the same in
  every language, and a picture's spacing survives. Rejected: Markdown's `#` and lists, which the text
  importer already reads as a dance's title and as a step, and words such as
  "Heading:", which would have to be read back in every language. The format is
  in [imports.md](../design/imports.md#headings-comments-and-diagrams-in-an-exported-text).
- **A step's label and mark in an exported text.** Every step's line starts with
  the label shown for it. *Author's call*, made while building it (§10, 2.1):
  where that label is an author's, it stands in brackets, `[A3]  circle left
  (8 beats)`, on each step it holds for, and the count of a step left out of the
  total says so: `(8 beats, not counted)`. An import stores a label in brackets
  by rule 4 of §6. Rejected: brackets only on the step that stores the label,
  since the text import would then read the next step's `Tag` as words of the
  step; and no brackets at all, since an import couldn't tell an author's label
  from one the app worked out. The words "not
  counted" are written in the app's language, as the count beside them is. The
  spreadsheet and text imports read them in any of the app's languages, and
  **Add figures from text** in English, as it reads a count.
- **Numbers of figures.** Where a warning or a check names a figure by its
  number, the number leaves these lines out (author's call), so it is the number
  a caller would count to.
- **Duplicates.** Every line stays in the fingerprint, so that all builds agree
  (ADR-012 §5). Two copies of a dance that differ only by a heading are then
  two dances to duplicate detection, though comparing them finds no difference.
- **The derived index.** *Author's call:* the release that adds these rules
  asks for a rebuild of the derived rows. A dance that reached a device before
  it was updated was indexed by the older rules.

**Which forms.** *The maintainer decided* (D1): every form. In a square, a
heading can name a break whose calls were copied in. Breaks stay records of
their own (ADR-007 Q6).

**Who leads the next time through** is a comment line (*adopted*). A finishing order
already has a field on an English formation (ADR-009).

**Import.** *Adopted.* One line in the source becomes one line in the dance, in
its place (a diagram line that is wholly empty is left out: §3.4). A Markdown
heading inside a dance, which the text importer left out before, becomes a
heading line when figures follow it. *Author's call:* one that only names the
list ("Figures", "Instructions"), a phrase ("A1") or the notes is still left
out, since it isn't a part of the dance. The list's and the notes' are kept where
what is under them would then read as the part before. An import never marks a step as left out of the
count by itself. It asks: a test for phrase labels that come round again
flagged about 30 of Take a Dance's sets, and was right about half the time.

*Author's calls* on how it asks, made while building it (§10, 2.3):

- **The test.** A heading or a comment opens the passage, and its first label is
  one the dance had moved on from, or, under a heading, the one it was in. A
  numbered part ("Part 2") starts the tune again, so labels above it don't count
  as used, unless its heading says which time or version it is for. The passage
  goes as far as the dance editor's own action would (§5): under a heading, past
  any comment to the next heading. One with no count isn't asked about, since
  leaving it out changes nothing.
- **The question is a checkbox** on the dance in the list of what will be
  imported, and a note above **Import** says how many dances have one. The
  passage counts unless the box is ticked. Rejected: holding the import until
  each is answered, for a test that is wrong half the time.
- **It is asked where labels are kept**, so of English dances, in the text and
  spreadsheet imports. **Add figures from text** doesn't ask, since the editor
  marks a passage in one action.

**Lines already stored as free text.** *Adopted.* Re-check offers to turn the
ones that read as headings into heading lines, and changes nothing silently.
The pattern tried recognised about 92% of real headings. Its only matches among
about 13,000 steps were headings that had been entered as steps. Any other
line has a "Make this a heading" action. *Author's call:* the same action offers
"comment". *Author's calls*, made while building it: Re-check offers only lines
an import left unread, each with a checkbox, and in English only, the language
of the sites it reads. "Figure 8" is never offered, since it is a step's name.
Nor is a line with a count, unless it is the 8 beats the dance editor fills in
for a line with none: that one's checkbox starts unchecked, with the count
shown, where the others start checked. The editor's action works on any
free-text line, in any language and with a count, which it drops. Either way a
walkthrough step written for the line goes into its note, since the walkthrough
skips these lines.

**Alternatives already stored**, as free text or as steps, stay as they are and
keep counting until someone marks them. *Author's call:* the app doesn't look
for them. Rejected: offering to mark them. The test above reads the source's phrase
labels, and a stored dance has only those the app wouldn't show by itself, or
none if it was imported before labels were stored.

**Privacy.** There is no new column or setting for the lines, the mark or the
label: they travel inside `dances.figures_json` and take its classification.
The heading style setting (`numbered_part_headings`) is a preference of the app's
user, and is classified as one.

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
- **An alternative attached to the steps it replaces.** The app could then say
  which steps those are, and swap them. It would need links between steps, which
  an older build that moves a step would break, and someone to supply them:
  sources give a label and a sentence. The label and the words say it to a
  reader, though not to the app. Nesting the alternative inside the step it
  replaces would survive a move, but an older build would hide its words.
- **A condition on a step** ("2nd and 4th times"). Only Perform would use it, for
  a few dozen dances at most, and the heading or comment already says it. It can
  be added to a marked step later.
- **Named spans kept beside the figure list.** An older build that reorders
  figures would leave them pointing at the wrong ones, which is why ADR-012
  rejected the same shape for diagrams.
- **A reserved move** for each kind of line, as ADR-012 first chose for a
  diagram. An older build shows the move's name and hides the words, so "Part
  2", which every build shows today, would become "heading".
- **A new key beside `params`.** Device Sync on an older build refuses a dance
  with a figure key it doesn't know.
- **Turning the phrase labels back to A1 at every numbered heading.** Tried on
  the headed sets with full counts, it broke about as many as it corrected:
  those in which a part is one strain of the tune.

## 9. Consequences

- The app can tell a heading from a line it failed to read.
- Every place that lists or counts figures has to ask whether a line is a step,
  and whether it counts. One that forgets shows a heading as a step. The same
  goes for a reader that looks at the step before a line, as Re-check does.
- Two copies of a dance entered under F4 and under D2 have different phrase
  structures, so duplicate detection treats them as two dances. The maintainer
  was told this cost before deciding D2.
- Devices on different versions can show different totals for a dance with a
  step left out of the count.
- "Part 2" and "Second Figure" stay different words unless the reader turns on
  the setting.
- The app knows that a step isn't counted, not why, and not which steps it
  replaces.
- Perform can't say "3rd time through" or hide what doesn't apply.

## 10. Order of work

*The maintainer decided* the order of the three pieces (D1). How each is split
was the author's proposal. The maintainer approved the nine issues on
26 December 2026 before they were filed, as D6 asked, and each item names its
own.

1. **Lines that aren't steps**
   1. [#3332](https://github.com/ibanner56/CallersCompendium/issues/3332):
      the `lineKind` and `drawing` params, one shared test for "is this a
      step", and that test in the count, the index, the matrix, "X then Y",
      comparison, the walkthrough and Rubric.
   2. [#3333](https://github.com/ibanner56/CallersCompendium/issues/3333):
      display in the editor, the dance page, Perform, print, PDF and text export.
   3. [#3334](https://github.com/ibanner56/CallersCompendium/issues/3334):
      the count as information in a dance with a heading, and one time through
      as the structure (§4), with the user guide.
   4. [#3335](https://github.com/ibanner56/CallersCompendium/issues/3335):
      converting stored lines: Re-check's offer, and "Make this a heading".
   5. [#3336](https://github.com/ibanner56/CallersCompendium/issues/3336):
      the text importer keeps a Markdown heading that starts a part.
2. **Steps left out of the count, and authors' labels**
   1. [#3337](https://github.com/ibanner56/CallersCompendium/issues/3337):
      `uncounted` and `phraseLabel`, defined for every step, in the count, the
      labels, the index, the matrix and comparison.
   2. [#3338](https://github.com/ibanner56/CallersCompendium/issues/3338):
      the editor: marking a passage, editing a label, and grouping.
   3. [#3339](https://github.com/ibanner56/CallersCompendium/issues/3339):
      import: asking about passages that may not count, and storing labels.
3. **The heading style setting**
   ([#3340](https://github.com/ibanner56/CallersCompendium/issues/3340)).

A Take a Dance importer isn't designed yet (ADR-009 §5). When it is, it writes
these lines and labels from the start.

## 11. Not established

- **How §5 works for the people who type dances.** The dance editor marks a
  passage and takes a label (§10, 2.2). Tests cover both, and no caller has tried
  them yet.
- **The labels of a passage left out of the count** (§6, rule 5). The test behind
  rule 3 counted every step, so it doesn't cover them. A label an import stores
  makes up for a wrong one.
- **What Take a Dance's team thinks.** ADR-006 §9.5 planned to ask them first.
  The maintainer decided to rule now and tell them afterwards (D5). On
  26 December 2026 the maintainer asked for a question to go with that: how
  Take a Dance's team would mark a passage danced to music already used
  (ADR-006 §11).

One thing listed here at first has since been tried. **An older release** was
opened with these lines on 26 December 2026: the dance editor of 1.0.0 (tag
`v1.0.0`), in a widget test, with an invented dance that held a heading, a
comment and a diagram of several rows.

- Each line showed as a free-text figure of "0 bars". The diagram showed its
  caption, not its picture.
- Editing the heading's words and the caption, then saving, kept each
  `lineKind`, and kept `drawing` exactly, with its spaces at the ends of lines,
  a tab, blank lines and the role words in it. The role words typed in the
  caption were replaced, as in any free text.
- Giving the heading 4 bars stored `beats: 8` beside its marker. That is the
  count §3.1 says a build with this feature ignores.
- *Not tried:* choosing another move for the line there. From reading the code,
  that clears its params, so the marker and the picture are lost.

## 12. Revisit triggers

- Take a Dance adds a way to mark an alternative, or a passage danced only some
  times through.
- Callers ask for Perform to show only what applies this time through.
- Headings in other languages become common enough that reading English ones
  isn't enough.
- Other structure needs a heading's kind, such as finding dances with a chorus.
