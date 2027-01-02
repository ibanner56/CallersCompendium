# ADR-015: Learning a caller's own wordings

- **Status**: Accepted (29 December 2026). Proposed the same day; the
  maintainer answered its open questions that day (§8). The learner of §3 is
  built in the core library, reasons included, and so are storage, sync and
  backup of the lessons (§6). What the app makes of them (§5) is built in the
  stages of §9, which says how far it is.
- **Roadmap item**: none.
- **Deciders**: @ibanner56
- **Relates to**: [the sync specification](../design/sync-spec.md) §6.15;
  [ADR-010](010-figures-borrowed-across-dance-forms.md) §4.4 (how a typed line
  is read); issues [#419](https://github.com/ibanner56/CallersCompendium/issues/419)
  (free-text entry) and
  [#420](https://github.com/ibanner56/CallersCompendium/issues/420) (figure
  shorthands).

## How to read this record

- **The maintainer asked** marks what the maintainer's request for this feature
  says. §1.1 lists it.
- **Author's call** marks a choice the author of this record made, with the
  alternative it rejected. The maintainer accepted the record with these in it
  (§8, question 9). The mark stays, to show whose choice each was.
- **The maintainer decided** marks an answer of §8.
- **Not established** marks something this record depends on that nobody has
  checked.

## 1. Context

### 1.1 What was asked for

The maintainer asked for the following:

- When a caller types a figure the app doesn't recognize, the app says so and
  asks which structured figure they meant. A button skips this and leaves the
  line as custom text.
- The app learns from the answers. The same text is read the next time, and
  **similar** text follows without a prompt: told what `robins half hey right`
  means, the app reads `larks full hey left`.
- What it has learned is kept where the caller can review and correct it.
- Wherever a built-in or a learned rule turned text into a figure, a tooltip
  says why, and offers to correct it.
- It works without a network session and without an agent at runtime.
- Nobody has to go into the settings first to set up what they might need.
- What it has learned syncs between the caller's devices and is part of a
  backup or export.

### 1.2 What the app has today

- One reader for typed lines, `parseFreeTextFigureEntry`. A line it can't read
  becomes a custom figure marked as unrecognized.
- [Figure shorthands](../user/authoring.md): an exact line the caller sets up
  in the settings beforehand, with its figures. Nothing is read from one for any
  other line.
- "Re-check unrecognized figures", which reads old lines again with a newer
  reader.

### 1.3 How callers write

Two Caller's Companion libraries were read with the app's importer. They are not
committed; the figures are aggregates.

| | Library A | Library B |
| --- | --- | --- |
| Contra dances | 370 | 975 |
| Figures left unread | 490 of 2,927 (17%) | 2,553 of 6,456 (40%) |
| Different lines among them | 358 | 1,989 |

In Library B, 1,858 of the 1,989 different lines occur once. Remembering lines
exactly can't help with those, which is the reason to learn from them.

## 2. What the research says

There are two families of language models that improve with use. **Statistical**
ones (neural networks, and the intent models in voice assistants) usually need
many examples, give no reason a person can check, and can't be corrected at one
point. **Rule-learning** ones work from one example at a time and keep rules a
person can read. A caller gives one example at a time, the maintainer asked for
reasons and corrections, and it has to work offline, so this record follows the
second family.

- **Learning a language from definitions.** Wang, Ginn, Liang and Manning
  ([Naturalizing a Programming Language via Interactive
  Learning](https://arxiv.org/abs/1704.06956), ACL 2017) let users define an
  utterance the system didn't know in words it did, and turned each definition
  into a general rule by finding the parts of the line that matched parts of its
  meaning. By the end, 85.9% of the last 10,000 accepted utterances used such
  rules. This is the closest work to this feature. Two of its choices are
  adopted here: new rules need a **higher bar of precision**, because wrong ones
  "degrade the user experience"; and the **core language is protected** from
  being redefined. It makes places of simple values, and of whole phrases where
  they match best. This record keeps to **simple values** (*author's call*): one
  caller's lessons are too few to show which phrases can stand for each other.
- **Words apart from sentence shapes.** Kwiatkowski, Zettlemoyer, Goldwater and
  Steedman ([Lexical Generalization in CCG Grammar Induction for Semantic
  Parsing](https://aclanthology.org/D11-1140.pdf), EMNLP 2011) learn what a word
  means separately from the patterns words are used in, and found that
  generalization "benefits greatly" from it. That is why §3 learns words and
  patterns separately: `nbr`, seen once, is then known in every pattern.
- **One example is ambiguous.** Work on programming by example (the research
  behind Excel's Flash Fill) found that a single example fits a very large
  number of programs. Singh and Gulwani ([Predicting a Correct Program in
  Programming by Example](https://doi.org/10.1007/978-3-319-21690-4_23), CAV
  2015) cut the examples needed with a learned ranking, from 4.17 to 1.48 on
  average. Le and others ([Interactive Program
  Synthesis](https://arxiv.org/abs/1703.03539)) argue that ranking "is not a
  complete solution" and that the system should ask. With no body of data to
  rank by, this design **asks** where an example leaves a doubt.
- **Explaining and correcting.** Kulesza and others ([Principles of Explanatory
  Debugging](https://web.engr.oregonstate.edu/~burnett/Reprints/iui15-elucidebug.pdf),
  IUI 2015) found that people who were shown why a learning system decided as it
  did, and could change those reasons, corrected it up to twice as efficiently.
  Their principles include being reversible and always honoring the user's
  feedback. Amershi and others ([Guidelines for Human-AI
  Interaction](https://www.microsoft.com/en-us/research/publication/guidelines-for-human-ai-interaction/),
  CHI 2019) add easy dismissal, easy correction, doing less when in doubt, and
  showing what an action will change later.

## 3. The learner (built)

`LearnedWordings` in
`packages/compendium_core/lib/src/imports/learned_wordings.dart`. It is plain
Dart with no storage, network or model file, and the same lessons in the same
order always give the same readings.

### 3.1 It keeps lessons, not rules

A **lesson** is one line and the figures the caller says it means. That is all
there is to keep. Every rule is worked out again from the lessons.

*Author's call.* Correcting or deleting a lesson then leaves nothing of it
behind, two devices' lessons merge by putting them together, and a better
learner later improves lessons already taught with nothing to migrate. The
alternative, storing the derived rules, would need all three to be solved.

### 3.2 What it learns from a lesson

1. **The line itself.** The same words are read the same way again. A count is
   part of the line, as §3.4 explains.
2. **Its pattern.** The words that state a value of the figure become places
   that take any value of the same kind. In `robins half hey right` those are
   who starts, how far, and which shoulder. Every other word has to be there. A
   new value is applied as the figure editor would apply it, so what depends on
   it follows: the full hey is 16 beats.
3. **Its words.** An unknown word that abbreviates what the figure says (`nbr`,
   `alle`) is known in every other line, for the app's own reader too. A single
   letter is not, nor are two that would do for something else as well. Nor is a
   word for a role: `lds` is the leads to one caller and the ladies to another,
   so it stays in its pattern.

Some of what a lesson's figures say belongs to its own line and goes no further:
beats set by hand and a note of the caller's. A lesson whose figure has wording
written for it is only read back exactly, and so is one whose figure the app's
own reader borrows from another dance form (ADR-010). A progression and a step's
marks say where the figure stood in its dance, so they aren't learned at all. A
lesson can't use a figure the caller made themselves (*author's call*): that
figure can change or be deleted, and nothing says yet how a lesson would then
follow it. `WordingLessonRepository.teach` refuses such a lesson, so the prompt
doesn't offer the caller's own figures, and says so to a caller who has Custom
Figures on.

### 3.3 The order of reading

The caller's corrections of the app's rules come first, then the app's rules, then
the caller's other lessons (*the maintainer decided*, 2 January 2027). In steps:

1. A line the caller explained.
2. The same line with another count, or a pattern, from a lesson that
   **corrects** the app's own reading of its line.
3. The app's own reader.
4. Step 2 for any other lesson.
5. The app's own reader again, with the caller's abbreviations spelled out.
6. A line that gives each of several figures a count (`balance the wave (4)
   neighbors swing (12)`), or has a `;` between them, a figure at a time, when
   one of them needs a lesson. For such a line this comes before step 5, and
   step 5 is not taken where it would pass over what a lesson says one of the
   figures means.

One of the caller's figure shorthands comes before all of these, as the line or as
one of its figures: they made it for just that text. Only a lesson for the very
line comes before a shorthand for one of its figures: the caller has said what
all of it means (*author's call*). Where a line needs both another lesson and a
shorthand for a compound or a figure of the caller's own, it stays text and is
asked about.

A line for figures danced at the same time that no lesson reads is read a side at a
time, and each side in this same order. The app's own rule for such a line then has
its say of the sides: `long lines while larks zork` is a figure and its modifier once
a lesson says that `larks zork` is a roll away, as the app reads `long lines while
larks roll away`.

A line the app already reads so keeps its reading, unless the
caller has corrected one like it, or a figure like one of those in it (step 6).
The alternative, lessons first, would let one careless lesson take over lines
that were right.

*Author's call.* In step 6 every count, if any, has to come **after** its
figure, as in the example, or every one before it, and nothing may leave in
doubt whose a count is. The app's own reader divides such a line at the same
places (`docs/design/imports.md`, "A count for each figure of a line"). A line
with a count at both ends, or at neither, is not divided. Of the 584 contra
lines of Library B (§1.3) with more than one count, 569 have one before each
figure, 14 have one at both ends and one at neither. The import takes the first
count off such a line, so a later stage has to give the learner the line as the
caller wrote it. Where a lesson's own line holds several figures, a count at its
start or end has to be the total of their beats.

Every figure after the first has to say its dancers, unless the figure leaves
them open or they are everyone, and no role or couple danced one before it. In
`circle left 3 to neighbor (8) swing (8)` the swing is hardly the usual one with
a partner. A line is also left alone if the app's own reader leaves words of a
figure over, because they may matter to the next. Neither goes for a line that
the app's own reader divides and reads by itself, with the caller's
abbreviations spelled out: a lesson for one of its figures then changes that
figure only.

### 3.4 Doubt is never read silently

A wrong reading that nobody is told about is worse than a question. So:

- **No word is ignored.** `larks full hey left twice` is not read, because
  nothing accounts for `twice`.
- **No value is made up.** Told `half hey, robins right`, the app doesn't take
  `hey, robins right` for a half hey. It offers its best guess in the prompt.
- **What the lesson's own line doesn't say is not assumed of others.** `N alle
  left 3/4 to a wave` can be taught with a wave that has the robins in the
  middle. Another turn may end in another wave, so for `N alle right 3/4 to a
  wave` that is offered, not read, until a second lesson shows it holds. Then it
  is read for dancers like those of the two lessons, and for no amount but
  theirs: what holds for partners and neighbors may not for larks, and half a
  turn more puts the other dancers in the middle. The same goes for who else is
  in the figure (whom the larks roll away) and for a note that the line doesn't
  have.
- **A count can say what a figure is**, not just how long it takes. `robins hey
  right (8)` is half a hey and `(16)` a full one, and a swing of 16 beats has a
  balance in it. So the two lines are two lessons, and another count, or none,
  is taken only where the usual beats of the app's own figures don't point to
  another value that the line leaves out. An amount that it leaves out needs the
  usual count in the lesson and the line: `right hand star (4)`, taught as half
  a star, says nothing about `right hand star (8)`. Where counts stand inside a
  line, lines like it are read only if their figures take the same beats.
- **Where a line of several figures is divided is part of it.** `alle left 1,
  1/2 hey` is not `alle left 1 1/2, hey`.
- **A word that could state two values is held to its lesson.** In `partner
  shoulder round and swing` one word gives both figures their dancers. The
  learner doesn't assume so. A second lesson with `neighbor` shows it, and from
  then on the line is read with other such dancers. In the same way `R ch` could
  be the robins or a right hand, and is kept to itself. So is a value that the
  figure's note repeats, that the line states twice (`circle left to partner,
  partner swing`), or that two parts of one figure share (`mad robin around
  larks, larks in front`). A line that puts one figure `after` another (`star
  left after neighbors allemande left`) is only read back exactly.
- **Lessons that disagree narrow the pattern** to what they agree on. That is
  how a correction works, too: it is another lesson, which outranks the pattern
  for its line and limits it for lines like it.
- **Patterns that disagree about a line** are all offered, and none is read.
- **Doubt about a line that the app reads itself** leaves the app's reading. A
  correction taught for one line may be true of that line only: `robins chain to
  partner` corrected to a diagonal chain says nothing sure about `larks chain to
  partner`. *Author's call*: the alternative, asking about every line like one the
  caller corrected, would turn lines that are read well into questions. The row
  says that the app's own rules read it (§5), and it can be corrected too.
- **A remark in brackets that no lesson has** is never passed over by a lesson.
  It can change what the rest means, in words nothing here knows: `(no
  balance)`, `(the whole way)`, `(WR;PL)`. The line is offered with the remark
  as the figure's note. *Author's call*: the alternative, reading it when the
  remark seems harmless, was tried, and every version let through remarks that
  weren't. The app's own reader does keep such words as a note and reads the
  rest, as it did before. The caller can choose not to be asked (§5, item 6).
- **A number that could be something else** is left alone: `(4)` is a count and
  never an amount, and the `2` of `2 hand turn` is no count. `circle left 3` can
  only be three places, but a `1` is once around and a `2` could be either, so a
  lesson with a `3` says nothing about those.
- **Bars at the start of a line** (`1-4 zork`, in an English dance) are words of
  it to the learner, so each range is a line of its own and is asked about. The
  figure lasts those bars, in the beats they have in the dance the line is in, and
  they outrank beats that the line also states. Several figures each keep their
  share of the bars, and a line read a figure at a time has to come to them. Where
  those aren't whole beats, the line explained is read as it was saved, and one
  like it is offered. So is one like a line whose figures were given other shares
  than their usual beats.
- **A bare number at the start of a line** (`4 zork`) may be beats or dancers. It
  is beats if the lesson's figure lasts that long, and then a line like the
  lesson's lasts them too. A line whose figure usually lasts another time than the
  lesson's is offered, not read, as with any other count. The line explained is
  read as it was saved.

All of this asks more often than a bolder learner would. *Author's call*:
accepting a suggestion in the prompt of §5 is quick, and a figure that is
quietly wrong may only be noticed at the dance. What the app does when in doubt
*the maintainer decided*: it asks, with the guess filled in (§8, question 7).

The work is bounded. A line, or a stretch of one between counts, of more than 24
words is only read back exactly, and so is a lesson of more than six figures.
There is a limit on the steps that comparing all of the lessons may take. Past
it some or all of them are only read back exactly.

### 3.5 Reasons

Each learned reading says which lessons it comes from, and one read by a pattern
says what each word was taken for. `explain` does that for any other reading,
the app's own included, by matching the line's words with the figures that came
out, and points out words that nothing accounts for. It works from the result,
so it says which words agree with which values, not which rule of the reader
fired.

## 4. What it achieves

`packages/compendium_core/tool/measure_learned_wordings.dart` reproduces the
first three measurements and the speed.

**Simulated callers**, 600 lines each, five runs. Each writes figures drawn from
the import corpus in a style of their own, and explains whatever isn't read. The
styles were made up, so this compares two ways of learning and doesn't predict
how often a real caller would be asked. The lines always say all that their
figure means and hold no counts, so they don't test the rules of §3.4 about what
a line leaves out.

| Explained per 600 lines | Remembering lines | Learner |
| --- | --- | --- |
| Full words, own order | 59 | 27 |
| Abbreviations | 116 | 68 |
| Single letters | 119 | 46 |
| Whole phrases | 86 | 36 |
| The first two and phrases mixed | 148 | 81 |

None of these 15,000 lines was read wrongly from a lesson. Earlier versions did
misread some, all over a single letter: a lone `R` or `L`, or a letter taken for
the same word in every line. The rules for those in §3.2 and §3.4 come from
that.

**Real lines in the import corpus.** With 20 of its unread lines explained by
hand, 19 other different lines were read from them. The tool prints them, and
the author found none wrong.

**Agreement with the app's own reader.** Each of the 1,370 corpus lines the app
reads was taught alone, with the app's own reading of it, and the rest were read
from that one lesson. Of the 7,541 readings this gave, 12 differ from the app's.
In all 12 the app itself treats the same words differently from line to line
(`face up` is a value in one and a note in another), and the learner does as its
lesson did. An earlier version, without the rules of §3.4 on counts, divided
lines and values the lesson leaves out, differed in 251 of 9,803.

**Library B of §1.3.** With 40 of its lines explained by hand, mostly the
commonest:

| Unread lines, of 2,553 | |
| --- | --- |
| The 40 lines themselves, wherever they recur | 436 |
| Other lines, read from them | 91 (46 different ones) |
| Other lines with a suggestion | 113 (89 different ones) |

This was measured before the app's own reader divided a line at its counts, on
lines without their first count. The author checked all 46 by reading them and
found none wrong. This library
helped to shape the rules (the first attempt misread a hey's length, which led
to one of them), so it isn't a test on lines the learner has never met. An
earlier version read 189 other lines. Most of the difference is lines with a
remark, which are now suggestions. Of 927 unread lines from a sample of The
Caller's Box, whose wording is its own, the same lessons read none.

So learning adds to remembering, and three quarters of Library B's unread lines
would still need an answer of their own. **Not established**: how often a real
caller is prompted, and whether they find the prompt worth it.

**Speed**: about 0.3 seconds to build from 489 lessons. After a change of one,
only what that lesson can change is worked out again, mostly in a few
milliseconds. Less than 0.1 ms to read a line, compiled on a desktop-class machine.
That is without the app's own reader, which takes most of the time, so a line asks
it for each text only once. Re-check keeps its readings from one dance to the next,
and skips it where no lesson could have a part (`LearnedWordings.mayRead`).
**Not established** on a phone.

## 5. In the app

All of this is built (§9).

Lessons apply to lines the caller types or pastes and to imports of their own
files, and not to published sources (*the maintainer decided*, §8, question 2).

1. **The prompt.** When a typed line isn't read, it is added as a custom line, and
   its row says so and asks which figure it is (`UnreadLineNotice`). The answer is
   given on a screen of its own (`ExplainLineScreen`), with the best guess filled
   in and what is in doubt named. **Accepting a guess teaches too**: it is kept as
   a lesson, the same as an answer the caller filled in (*the maintainer decided*,
   §8, question 7). **Keep as text** leaves the line as it is. Before saving, the screen
   says which words of the line can change in others, and offers to match "this exact line only".
   *Author's calls*: the row asks, not a dialog that opens by itself, so a caller
   who types a whole dance isn't stopped at each line; and the figures are chosen
   with the dance editor's own list, not a form that has to be learned. A count in the line
   goes to the one figure chosen for it; when several figures add up to another,
   the screen says so and still saves. The question stays with its row through an
   undo, another dance type or another dialect, until the dance is closed. An
   answer also reads the other lines in the dance that still wait and that it
   covers, as an edit of its own to undo; one the caller undid is left alone.

   *The maintainer asked on 1 January 2027* that the app ask about unknown text inside
   a meanwhile too. *Author's calls*: the row asks about each side that is text, one
   after the other, and not about the whole line, since what the caller says then goes
   for that side in other lines, and as a line of its own. Lessons read such a side
   when the line is typed, pasted or imported, and in "Re-check unrecognized figures"
   (`unreadSidesOf`). A side that the app reads by itself is changed only by a
   lesson that corrects a line like it (§3.3). Several figures
   on a side are a sequence there, and a meanwhile can't be on one, as the model has no
   group of a kind inside another. The steps of that sequence take their shares of a
   count that the line states for the side, or else for the group (*the maintainer
   agreed*, 2 January 2027); where those are no whole beats, a lesson doesn't read the
   side, and an answer given for it makes the group longer. An import, and a group that
   is stored, have only the sides and not the line, so there the app's rule for a
   figure and its modifier isn't asked, nor a correction of a side that the app read: a
   stored group doesn't say how its line joined the sides. A line no side of which the app reads stays one
   text, as the maintainer decided before, and is asked about whole, also where a
   lesson would read a side of it. Steps of a sequence, a side the caller typed in
   the group itself, and a side that only says which way its dancers face aren't asked
   about. In English and square dances the app's reader leaves no side of a typed line
   as text by itself, so the whole line is asked about there.
2. **Pasted text and imports.** The app first asks whether the caller wants to go
   through the unread lines at all, and whether now. Only then does it show them,
   in one list with the commonest first, which can be skipped (*the maintainer
   decided*, §8, question 5). Built for text pasted in the dance editor
   (`offerUnreadLines`, `UnreadLinesScreen`). The lines join the dance as text
   before the question, so none is lost while the caller answers, and the whole
   text is read again once they are done. *Author's calls*: a single line can be
   skipped too, and so can the rest of the list at any point; after **Not now** the
   rows don't ask again one by one, since the caller has just said no to that; and a
   contra dance's line that only says which way the dancers face isn't asked about,
   since it is part of the figure above it.

   An import is read with the lessons before it is reviewed
   (`ImportPipeline.plan`'s `reparse`), so the review counts what they read, and
   its unread lines are offered once the dances are saved (`unreadLinesStepFor`).
   The dances are then read again with the answers. *Author's calls*: the question
   comes after the import's result and not in the review, so that an import can be
   finished, or undone, without it; it is asked for a spreadsheet, a text
   document, a Caller's Companion library and a Dance Organiser database, but not
   for a dance or program another caller shared, whose words are theirs, though
   lessons do read one; it isn't asked for a dance that was opened in the
   editor from the review; and, as in pasted text, a contra dance's line that only
   says which way the dancers face isn't asked about, though an import leaves it as
   text.
3. **Why.** A row read from a typed or pasted line has a button until the dance being
   edited is saved. Its tooltip says what read the line: the app's own reader, or
   which rules. A tap also shows what each word was taken for
   (`showLineReading`). **Correct** opens `ExplainLineScreen` with the figures as
   they are now, and saving there puts the answer in the place of all the figures
   the line became and teaches a lesson. Nothing about the reason is stored with
   the figure (*the maintainer decided*, §8, question 4), so a dance opened again
   shows none. It is kept across undo (`FigureDraft.readFrom`). *Author's calls*:
   a row whose figure the caller has changed by hand keeps its button, which says
   so, since correcting such a line is how the app learns it; the alternative,
   taking the button away, would leave no way to. What the caller added to a
   figure's note, its wording or its walkthrough step stays out of the lesson, and
   with the dance, but for wording whose move is changed (as when a move is picked
   on the row). A line with a shorthand in it has no button, since the caller has
   said elsewhere what that means.
4. **Review.** A screen (`ExplainedLinesScreen`), opened from Settings beside the
   figure shorthands, lists the lessons, to edit, limit to their own line, or
   delete with an Undo, and the learned words with the lines each came from. It
   lists no rules to edit: a rule is changed by changing a lesson. *Author's
   calls*: a lesson that a later one replaces (§6) isn't listed, since it is not
   used and goes when the later one does; and those that this version can't read,
   or whose figures it doesn't know, are only counted, since the app can't say what
   deleting one would lose. One of those that a later lesson replaces does go with
   that lesson, as any other does.
5. **Lines saved before the lesson.** Teaching a lesson changes no line already
   saved, and the app doesn't offer to read any again. "Re-check unrecognized
   figures" uses the lessons when the caller opens it (*the maintainer decided*,
   §8, question 6), but not for a dance that came from a published source, even
   where it arrived in an app file, if its id there names the source
   (`GenericJsonAdapter.externalIdFor`; older ones may not): that is
   the author's reading of question 2. There a lesson is asked in the same order
   as when a line is typed (§3.3), and one line may become several figures.
   *Author's calls*: a reading that would change how many beats the stored line
   takes isn't used, since that count is the caller's too, and a line in a group
   stays text. Rejected: taking the lesson's count, which would change the length
   of dances the caller isn't looking at. A dance that is just being imported has
   one exception (`justImported`): a line that was explained with that very count
   takes the beats the caller gave it then, as it does when it is typed.
6. **Words in brackets as a note.** The caller can choose that the words in
   brackets that end a line are always kept as a note (*the maintainer decided*,
   §8, question 12). It is off until they turn it on, in the prompt for a line
   that has some or on the review screen, where it can be turned off again. A
   line that nothing else reads is then read without those words, by the app's own
   reader or a lesson. A lesson whose note is its line's own remark also says what
   the line means without it, and one where they differ doesn't, since the caller
   may have taken the remark to say something of the figure. *Author's calls*:
   with the choice on, the last figure chosen for such a line starts with the
   words as its note, but a rule that has no such note gets none by being changed;
   a remark with a count or an amount in it, as in `(12 beats)` or `(left 1 1/2)`,
   isn't one that the choice covers, since the line would lose what it says; nor
   does it cover a line that is a shorthand for one of the caller's own figures or
   compounds without its remark, which only they can read; only words that end the
   line count, not those after an earlier figure of it; and the text beside the choice says that such words are kept even when
   they change the figure, as `(no balance)` does, since nothing can tell (§3.4).

## 6. Storage, sync and backup

- One settings record per lesson, under a prefix, as saved searches have
  (`saved_search:<id>`): the line, its figures, "only this line", the dance
  form, and when it was taught, which orders the lessons on every device. *The
  maintainer decided* on one record per lesson (§8, question 1). The key is
  `wording_lesson:<id>`, `TaughtLesson` reads and writes the value, and
  `WordingLessonRepository` keeps the lessons. No database migration was needed.
- A line has one lesson for each dance form. Explaining it again replaces what
  it meant and removes any other lesson for it, which two devices can each have
  added (*author's call*). It is the same line when the words and the count are,
  whatever its capitals and punctuation, except that a line of several figures
  has to be divided at the same places (`areForSameLine`). Rejected: keeping
  both. The older one would never be used, and would come back if the
  caller deleted the newer. Until one of them is explained again or deleted, the
  newer is used; deleting it deletes the older with it.
- A device takes no more than 1,000 entries, and 2,000 lines in all (§8, questions
  18, 19 and 25), by
  explaining lines (*author's call*, which the maintainer confirmed, §8, question
  14), since §11 asks for the
  cost to be looked at again beyond that. A peer's lessons are never refused, and a
  correction of a line that was read is kept past the limit (§8, question 21). At
  the limit, the message points to the review screen, where lessons can be deleted.
- A lesson that a newer version of the app wrote, in a form that this one could
  not write back whole, is kept and not used, also by a restore of a backup
  (*author's call*). Rejected: refusing it there, as a saved search from a newer
  version is. The restore would delete it, and sync would then delete it on the
  device that has the newer version. One with a figure that this version doesn't
  know can be read, and isn't used either.
- The sync capability `wordingLessons.v1` holds the records back until every
  attached device can read them (sync specification §6.15). The app advertises it
  from the change that adds the prompt. The server has to be deployed before a
  client that advertises it.
- Whether words in brackets are kept (§5, item 6) is a setting of its own,
  `keep_bracketed_remarks`. It is classified as any other preference is, and waits
  for the same sync capability (*author's call*): alone it would change nothing on
  a device without lessons.
- When a lesson last read a line is a record of its own, `wording_lesson_used:<id>`,
  whose value is a date (§8, question 17). It waits for the same capability, and goes
  with its lesson when that is deleted. A first use on another device that hadn't
  synced by then leaves its date behind, which says nothing of any line and is not
  used. A lesson is used when it reads a line that the
  caller typed, pasted, imported or re-checked, once that is in the dance; the line it
  was taught for is no use (*author's call*). A re-import of one dance from the
  dance's own page isn't counted, nor is an import that is undone.
- Records under both prefixes are among the backup's validated settings, so an
  export holds them.
- Privacy: the line is text the caller typed, so it could contain a name. *The
  maintainer decided* (§8, question 8) that it is classified as a saved search
  is: the app user's own configuration, which syncs between their devices and
  goes into backups, but never into files a caller shares with others.

## 7. Alternatives rejected

All *author's calls*.

- **A small language model on the device.** It could read more of the long tail.
  It is a large download, differs between devices, can't give the actual reason
  for a reading, and can be wrong with nothing to correct.
- **A statistical classifier trained on the caller's lines.** A caller supplies
  tens of examples, not thousands, and one correction changes it unpredictably.
- **Nearest match** (read a line as the most similar known one). `robins half
  hey right` and `robins half hey left` are one word apart and different
  figures.
- **Letting callers write patterns.** That is the set-up beforehand that the
  maintainer asked to avoid.
- **Extending figure shorthands.** They are set up beforehand and are exact by
  design, and stored as one collection, which two devices can't both add to
  without a conflict.

## 8. Questions and the maintainer's answers

The maintainer answered on 29 December 2026. Text in quotation marks is theirs.
Questions 1 to 6 are the ones this record was proposed with. The rest were asked
with them.

1. **Storage.** One record per lesson, as saved searches have, or one record
   for the whole collection, as figure shorthands have? With one for all, two
   devices that both learned something would have the caller choose between them.
   **Answer: one record per lesson.**
2. **Where lessons apply.** Lines the caller types, text they paste, imports of
   their own files, or published sources such as ContraDB and The Caller's Box?
   **Answer: the first three**, as the author recommended. (A published source's
   wording isn't the caller's.)
3. **Free-text entry was off by default** when this was asked, so few would have
   met the prompt. Turn it on for everyone, for new installs only, or leave it
   off? **Answer:** none of these was picked: "I have a separate session working
   on enabling free-text entry for all installs". So the author doesn't count it
   as a stage of this record. It has been on in every install since
   [#3394](https://github.com/ibanner56/CallersCompendium/pull/3394).
4. **The reasons after a dance is saved.** The text a figure came from isn't
   kept. Show the reasons only while the dance is being edited, or store the
   text with every figure, and so in sync, share files and the privacy registry?
   **Answer: only while editing.** Nothing is stored.
5. **Pasted text and imports.** Collect the unread lines in one list to go
   through, ask about each in turn, or don't ask? **Answer: one list, commonest
   first, that can be skipped, and:** "The first step should be asking the user
   if they'd like to do this review at all / right now, rather than springing a
   list on them that they have to know they can skip."
6. **Lines already saved as custom.** After a lesson, offer to read them with it,
   change them at once, or leave them until the caller opens "Re-check
   unrecognized figures"? **Answer: leave them.** The author had recommended
   offering instead.
7. **When the learner isn't sure.** Ask with the guess filled in, use the guess
   and mark it to be checked, or ask without showing it? **Answer: ask with the
   guess filled in, and:** "The user confirmation should also be a learning
   moment, retained for the future".
8. **Privacy class.** Like a saved search, this device only, or something else?
   **Answer: like a saved search.** Lessons sync and are backed up, and are never
   in files shared with others.
9. **This record.** Accept it as the design to build on, with these answers?
   **Answer: yes.**
10. **What is built next.** **Answer:** storage, sync and backup, then the
    prompt, each as a pull request of its own.
11. **Tracking.** One issue for all the remaining steps? **Answer: yes**
    ([#3389](https://github.com/ibanner56/CallersCompendium/issues/3389)).

The maintainer answered these on 31 December 2026, after the research pass that
stage 6 of §9 asked for. It took two real libraries and simulated a caller who
explains the lines of one half: 318 and 165 lessons, of which none was
redundant. Many were for a figure already known, with a remark not seen before.
With remarks kept without asking, 95 and 84 lessons were enough, and read more
of the lines in the other half. That is the best case, since the simulation knew
where each remark began.

12. **A known figure with a remark not seen before.** Keep asking, but offer to
    always keep the extra words in brackets as a note, off until the caller turns
    it on; keep them without asking; or leave it as it was? **Answer: the first.**
13. **Rules that others make redundant.** Leave them alone, with none removed or
    merged by the app? **Answer: yes.**
14. **The limit of 1,000 rules.** Keep it, and point to the list of learned
    figures in the message that says it is reached? **Answer: yes.**
15. **Order.** May pasted text start before stage 6? **Answer: yes.**

The maintainer answered these on 31 December 2026, after the research of stage 6.
§9 says which of the answers are built.

16. **Lessons that haven't been used.** When the list is nearly full, should the app
    offer to remove those that no later line has used? **Answer: yes**, the longest
    unused first, and it removes only the ones that the caller confirms.
    *Author's calls*: nearly full is 900 entries, nine tenths of the limit; the offer
    is a notice on the review screen, which opens a list with nothing selected; and
    lessons whose last use is over a year ago are in it too, since otherwise one early
    use would keep a lesson out of it for good. It has whole entries (question 18),
    those none of whose lines was used, since only deleting all of an entry makes
    room for another; near the limit of lines (question 25) it also has single ones.
17. **When a lesson was last used.** May that be stored? **Answer: yes, shared
    between the caller's own devices.** Of each lesson only the date is kept, with
    no time and no dance, in a record of its own that is written at most once a week
    and is in backups. Inside the lesson's record, a use on one device could undo a
    correction made on another.
18. **Two overlapping rules as one entry** (`robins half hey right` and `robins half
    hey right with a ricochet`). **Answer: yes**, and each line in it can still be
    corrected or deleted by itself. Rejected: keeping only the combined rule. Two
    overlap where they mean the same moves and one line is the other with up to six
    words more, all in one place. Nothing about it is stored: the lessons stay as
    they are, and the entries are worked out from them (`lessonEntries`). *Author's
    call*: a line that only adds to an added one has an entry of its own, so that
    each row says what it adds to the line at the top.
19. **What the limit counts.** Those entries, or lines? **Answer: entries.** A line
    that joins an entry can be taught at that limit too, up to that of question 25. So deleting only an added line makes no
    room, and the added lines of a deleted one count by themselves.
20. **Timing on a phone.** The maintainer asked for a Linux build to be timed
    instead, for how one version compares with another.
21. **Corrections when the list is full.** **Answer: remember them**, even past the
    limit.
22. **What a deletion changes.** Deleting a lesson can change how other lines are
    read. **Answer: say so first, but only when something else would read
    differently.** The app asks before the delete, naming what the line is read as
    then, the other rules that read other lines, and the abbreviations it no longer
    knows (`LearnedWordings.effectOfRemoving`). *Author's call*: lines like the
    deleted one that are then not read at all aren't mentioned, since that is what
    deleting it means; nor is a change of what the app would only suggest, nor a line
    that two rules disagreed about, which the one left then reads.
23. **Words for a ricochet.** Should the app know phrases such as `larks ricochet`
    from the start? **Answer: yes, where they name the dancers.** They are read as
    part of a hey that the app or a lesson reads without them. *Author's calls*: only
    in a hey that a role starts and whose length is known, as an import already does;
    and in one where those dancers meet in the middle twice, only where the line says
    at which time, for the reason of question 24.
24. **`with a ricochet` in a full hey**, which doesn't say whether it is once or
    twice. **Answer: it varies, so the app keeps asking.**
25. **How many lines in all?** Since a line that joins an entry doesn't count toward
    the 1,000, nothing limited the lines, and each is compared with the others when
    the lessons are built. **Answer: 2,000**, and corrections are kept past that too.
    Every line deleted counts there. *Author's calls*: it has a message of its own,
    and the notice of question 16 also comes at 1,800 lines, for whichever limit is
    nearer. *The maintainer asked on 1 January 2027* that the list also offer an
    unused line of an entry that has others in use. *Author's calls*: only where
    the limit of lines is the nearer one, since deleting one makes no room under the
    limit of entries; and not the first line of an entry with several added, since
    each of those would then count as an entry. The list then counts lines, and the
    notice comes without it where it has none.

## 9. Stages

1. The learner, its tests and the measurements
   ([#3388](https://github.com/ibanner56/CallersCompendium/pull/3388)).
2. Storage, sync, backup and the privacy classification.
3. The prompt.
4. Showing the reasons, and corrections.
5. The review screen.
6. Merging and reducing rules. *The maintainer added this* on 30 December 2026, to
   start with a deeper research pass on how to merge and reduce learned rulesets.
   It led to the choice of §5, item 6 (§8, questions 12 to 14), and to the answers of
   questions 16 to 25. What they ask for is built, but for the timing of question 20.
7. Pasted text, imports, and "Re-check unrecognized figures" with lessons.

All of them are built. Issue
[#3389](https://github.com/ibanner56/CallersCompendium/issues/3389) has their
acceptance criteria. Stage 2 came before the prompt because a lesson that is lost
teaches callers not to bother.

## 10. Consequences

- The learner relies on the vocabulary the parser and the taxonomy already hold.
  A value they have no word for can't become a place in a pattern: a square's
  heads and sides have none yet, for one.
- Two amounts are the same kind only when they are written alike (§3.4), so a
  caller who writes `square through 2` and `square through 4` is asked twice.
- A pattern can still be too broad where the figures give no hint that a value
  depends on another. One more lesson, for a line it got wrong, narrows it.
- The app's own reader sometimes keeps words it can't read as a note. Such a
  line counts as read, so it brings no prompt. The reasons of §3.5 show those
  words, and the caller can correct it from there, until the dance is saved. For
  an import, which saves its dances, nothing points them out.
- Two readers of a line now exist. The order of §3.3 keeps the first one in
  charge.

## 11. Revisit triggers

- Callers skip most prompts, or turn the feature off.
- A lesson is found to have changed a line it shouldn't have.
- Building takes long enough to notice on a phone, or a caller has more than a
  thousand lessons.
