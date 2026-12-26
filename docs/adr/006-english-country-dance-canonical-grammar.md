# ADR-006: English Country Dance canonical figure grammar

- **Status**: Accepted (19 November 2026). Proposed 30 September 2026, and
  revised 18 November 2026 after the first round of review. The maintainer
  answered the open questions on 19 November 2026 (§9) and made the
  implementation decisions in §12. The points left open on acceptance were
  answered the same day (§9.1). English formations (§12.1 F2, §9.2
  points 1, 2, 5 and 6) are revised by
  [ADR-009](009-ecd-formations-aligned-with-ecddb.md), proposed
  8 December 2026, which also corrects this record's account of ECDDB
  (§2). Of two questions raised on 10 December 2026, §9.6 is open. §9.5
  (headings in the figure list, alternatives and per-time variants) was
  answered on 26 December 2026 by
  [ADR-014](014-lines-that-are-not-steps.md), which also replaces §12.1 F4
  and lets a step keep its author's phrase label (§5.5). Four figures raised on 11 December 2026, and three more and two
  terms raised on 13 December 2026, are open (§9.8). A question about
  glossary text, raised on 13 December 2026, was answered on 22 December
  2026 (§9.9).
  Rulings made on 10 and 11 December 2026, after the taxonomy was checked
  against English dance sources, are recorded in §9.7 with the issues that
  track them. So are the head couples, the named figures, and the
  patterns from the coverage recount, ruled on 13 December 2026. §12.2 S1 is revised for figures borrowed
  between contra and English dances by
  [ADR-010](010-figures-borrowed-across-dance-forms.md), accepted
  11 December 2026 and implemented by 14 December 2026 (ADR-010 §9).
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: Maintainers, with community review

---

## Contents

1. [Summary](#1-summary)
2. [Background: why a canonical grammar?](#2-background-why-a-canonical-grammar)
3. [Research basis](#3-research-basis)
4. [Terms used in this proposal](#4-terms-used-in-this-proposal)
5. [Design principles](#5-design-principles)
6. [Shared parameter vocabulary](#6-shared-parameter-vocabulary)
7. [The figure registry](#7-the-figure-registry)
8. [Worked examples](#8-worked-examples)
9. [Answers to the open questions](#9-answers-to-the-open-questions)
10. [Out of scope](#10-out-of-scope)
11. [How to respond](#11-how-to-respond)
12. [Implementation decisions](#12-implementation-decisions)
13. [Appendix A: how the contra grammar renders shared figures](#appendix-a-how-the-contra-grammar-renders-shared-figures)
14. [Appendix B: sources](#appendix-b-sources)
15. [Appendix C: changelog](#appendix-c-changelog)

---

## 1. Summary

Caller's Compendium is an app for callers to store, search, edit and print
dances. For contra dance it already stores each figure as structured data
("who does what, with which hand, how far") rather than free text. We would
like to do the same for English Country Dance, and this document set out
the vocabulary before any of it was built.

It defines a small set of named movements, each described by a fixed list
of named parameters. For example, a right-hand turn once around by partners
is stored as the movement `hand_turn` with `who = partners`, `hand = right`,
`travel = 1`. It is not stored as a separate "right-hand turn partners"
entry. Two-hand turns and arm turns are movements of their own (Q12).

The registry (§7) has **57 movements**, each with parameters and a draft
display, and three aliases (`swat_the_flea`, and `balance_ring` and
`hand_cast`, each listed as a movement of its own). The points left open on acceptance have been answered (§9.1).
One question raised since is open (§9.6), and so are seven named
figures and two terms (§9.8). Two others, about headings in the figure list
(§9.5) and about glossary text (§9.9), have been answered. Rulings made
since, and
the issues that track them, are in §9.7.
Movements left out on purpose are listed in §10.

### 1.1 Requirements

The maintainer set these requirements in November 2026, after the first
round of review, as recorded in the description of the pull request that
made this revision. They are inputs to the design, not proposals. The
wording of the table and of the definitions it relies on (§4) is this
ADR's.

| | Requirement |
| --- | --- |
| **R1. Structure as much as possible, never fail to store.** | A line the grammar can't express is stored as free text (a *custom* figure, as in the contra grammar), and a dance can mix structured and free-text lines. Representing every dance completely is **not** a requirement: several well-known ECD dances are made of movements no shared taxonomy will cover. Failing to structure a line is not failing to store it, but every line should be structured where it can be. |
| **R2. Never lose or change what the source states.** | A stored figure may drop wording that carries no information and restore it when displayed ("back to place" is stored as `destination = place`). It may never say something different from the source. If structuring a line would lose a stated detail, the detail goes in a note on the structured figure, or the line stays free text. What the source leaves out is stored as `unspecified` (§5.3), including who dances. The maintainer made one exception: `forward_and_back` with no stated distance is stored as a double (§7.5, §9.1). |
| **R3. Search.** | Dances can be found by a movement with any of its parameter values, by an alias ("arm right" finds turns stored with an arm hold), and by ordered runs of figures ("X then Y"). |
| **R4. Render as calling language, in any dialect.** | Every stored line reads back as a line a caller could say aloud, keeping its stated meaning ("Right hands across and back by the left"). The app's full [dialect system](../design/dialect.md) applies, as it does for contra: spelling, role and dancer terms, and per-movement display formulas, including the conditional `[if … then … else …]` groups. |
| **R5. Import without inventing, aimed at ECDDB.** | The main import target is ECDDB. It holds each dance's instructions as text, phrase by phrase with bars, rather than as structured figures, so its import reads every line with the ECD parser (*corrected 8 December 2026*, ADR-009 §1.1). Aligning on a shared taxonomy should keep the adapter small. Heywood's catalogue and the UpaDouble videos inform the vocabulary (§3), but are not import sources (§2). A line an importer can't resolve keeps its source text. |
| **R6. Minimal and canonical.** | One movement per pattern of travel (§4). Hand, hold, extent, direction, who dances and where they end are parameters. Familiar names are aliases that can be entered, searched and displayed, while the stored form stays compact. The `sequence` container (§5.6) groups runs without adding combined movements. |
| **R7. Timing in bars.** | Users enter timing in bars, imports bring bars where the source gives them, and the app shows bars. The app stores beats, converted by the beats per bar the dance states, else its meter, else its phrase structure (§5.5). In ECD, a sequence can give one span of bars for several actions without timing each step. |
| **R8. Independent of contra.** | ECD owns its movements. Stored IDs carry an `ecd_` prefix. Parameter names are shared with contra where the concept is the same, but definitions are not (§5.1). |
| **R9. No tracking of dancer positions.** | The app does not work out where dancers are or check that a dance works. A `destination` is stored because the source, or the person entering the dance, states it. It is never computed. |

## 2. Background: why a canonical grammar?

Dance instructions appear in many forms: historical prose (Playford, Walsh),
modern publications, caller's cards, database entries, and spoken teaching in
videos. The same movement is written in many ways ("RH turn", "turn by the
right", "right hands round"), and one word can mean different movements in
different places. Free text is fine for reading a single dance but poor for:

- **Search:** "find dances with a half poussette" or "dances with a circular
  hey for two couples."
- **Consistency:** printing a program where every card uses the same words.
- **Dialect-aware display** (via the app's
  [dialect system](../design/dialect.md)): showing the same stored dance with
  Honour/Honor spelling, or with role terms (larks/robins, leads/follows,
  or positional terms) chosen by the caller.
- **Import and exchange:** bringing dances from sources such as ECDDB into a
  caller's personal collection without losing detail or inventing any.

The contra grammar in Caller's Compendium was built to import from ContraDB
and The Caller's Box. Where ECD and contra share a concept, this proposal
reuses the contra **parameter names** (`who`, `whom`, `hand`, `travel`, ...)
so that tools and editors behave consistently. ECD still **owns its own
movement definitions**. An ECD `poussette` is not assumed to mean exactly
what a contra `poussette` means just because the words match. Where an ECD
movement is deliberately identical to its contra counterpart, §7 says so,
and Appendix A shows how the contra version displays.

**Import sources.** ECDDB, the English Country Dance Database, is the import
the app is designed for. *Corrected 8 December 2026:* this paragraph first
said ECDDB would come in as The Caller's Box does, with published figures
structured. In fact ECDDB records instructions as text, phrase by phrase
with bars and steps; a structured list of each dance's figures is on its
roadmap but not built. So its import reads every line with the ECD parser
and keeps any line it can't resolve as text (R2). Its formations are
structured, and [ADR-009](009-ecd-formations-aligned-with-ecddb.md) aligns
the app's English formations with them. The sources in §3 serve a
different purpose:

- Heywood's catalogue lists which figures a dance contains, but not their
  order or the choreography, so it informs vocabulary only.
- The UpaDouble teaching videos do contain the choreography. Extracting it
  takes OCR and caption analysis by AI agents, which doesn't fit inside the
  app. They are evidence for this proposal, not an import path.

**Alignment with ECDDB.** The more closely this grammar matches ECDDB's own
model, the smaller the adapter. *Updated 8 December 2026:* the maintainer
decided that the app aligns with ECDDB where ECDDB already has a feature,
keeps its own design where it goes further (as this grammar's structured
figures do, since ECDDB has no figure taxonomy yet), and proposes any
difference to ECDDB rather than diverging silently. The usage and
expertise of the ECD community, ECDDB's contributors among them, guide
this grammar (ADR-009 D1). That is the maintainer's policy, not yet an
agreement with ECDDB.

## 3. Research basis

Five kinds of source inform the grammar. Each has limits, and those limits
determine how much confidence each registry entry deserves.

**Antony Heywood's figure catalogue** at
[barndances.org.uk](https://barndances.org.uk/Antony/). Filtered to
English-style dances, it has **527 active figure labels**. **456** of those
appear in at least one English-style dance card and 71 do not. The catalogue
is an excellent inventory of *vocabulary*: which figure names exist and how
they are spelled. Its dance cards summarize which figures a dance contains.
They are not full transcriptions. They do not reliably give phrase or bar
order, repeats, who dances, or what happens at the same time.

**UpaDouble** ([upadouble.info](https://www.upadouble.info/)) figure
definitions and dance records. We matched **23,944** Heywood dance cards
against **3,680** UpaDouble records by title: 1,781 exact matches, 273 after
normalizing spelling, and 16 ambiguous. A title match shows that two records
refer to the same *title*. It does not show that the choreography or style is
the same. Some titles are shared by an English dance and a contra dance (for
example *Chrysalis*: Heywood
[5943](https://barndances.org.uk/Antony/dancecard.php?ID=5943) is English,
[7513](https://barndances.org.uk/Antony/dancecard.php?ID=7513) is contra).

**Video captions and spoken teaching.** A caption counts as evidence only
when it clearly paraphrases a specific occurrence and states at least two
facts about the figure (for example actor and hand, or extent and
direction). Keyword hits, garbled speech recognition and catalogue
co-listing don't count.

**Full transcriptions of teaching videos.** These are the strongest
evidence, because each records the exact on-screen caption for every figure,
in order, with its phrase label. The set has 16 dances. Fifteen are complete
and together give **131 figure captions**. *The Happy Pilgrim* is partial,
has no usable captions, and is excluded from the counts in §7.

| Dance | Heywood ID | Formation (as transcribed) |
| --- | ---: | --- |
| Alexander's Birth Day | [5286](https://barndances.org.uk/Antony/dancecard.php?ID=5286) | Facing couples |
| The American Husband | [184](https://barndances.org.uk/Antony/dancecard.php?ID=184) | Sicilian circle / triple minor |
| Barbarini's Tambourine | [198](https://barndances.org.uk/Antony/dancecard.php?ID=198) | Proper duple minor |
| Beach Spring | [5613](https://barndances.org.uk/Antony/dancecard.php?ID=5613) | 4-couple longways |
| Christina | [4525](https://barndances.org.uk/Antony/dancecard.php?ID=4525) | Improper duple minor |
| Double Jubilee | [14575](https://barndances.org.uk/Antony/dancecard.php?ID=14575) | 3-couple longways, mixer |
| The Eliza | [1044](https://barndances.org.uk/Antony/dancecard.php?ID=1044) | Proper duple minor |
| The Farmer's Joy | [14769](https://barndances.org.uk/Antony/dancecard.php?ID=14769) | Proper duple minor |
| Hambleton's Round O | [1461](https://barndances.org.uk/Antony/dancecard.php?ID=1461) | Proper triple minor |
| The Happy Pilgrim | [22537](https://barndances.org.uk/Antony/dancecard.php?ID=22537) | 4-couple Becket (partial transcription) |
| Helena | [1540](https://barndances.org.uk/Antony/dancecard.php?ID=1540) | 4-couple longways |
| Honeysuckle Cottage | [5299](https://barndances.org.uk/Antony/dancecard.php?ID=5299) | Improper duple minor |
| King of Poland | [1910](https://barndances.org.uk/Antony/dancecard.php?ID=1910) | Improper duple minor |
| Midwinter Maggot | [5895](https://barndances.org.uk/Antony/dancecard.php?ID=5895) | Proper duple minor |
| News from Tripoly | [2548](https://barndances.org.uk/Antony/dancecard.php?ID=2548) | Proper duple minor (originally triple) |
| The Shrewsbury Lasses | [3275](https://barndances.org.uk/Antony/dancecard.php?ID=3275) | 3-couple longways (originally triple) |

The dances range from a 1698 Playford publication to 2015. They cover duple,
triple, three-couple, four-couple and circle formations. The table gives each
formation as its transcription names it. The app's ECD shapes have no Becket
circle (§12, F2), but do have a Sicilian circle (§9.2, point 5). ADR-009,
proposed, would record a Becket arrangement on an English formation. Which ECD
shape *The American Husband* and *The Happy Pilgrim* would take is left to
whoever transcribes them; testers may want to revisit these two dances as
evidence. That is this ADR's call.

**Quotations.** Some sources name dancers with gendered role terms, which
this document never shows (§9.1). Where a quotation would, the default
dialect's role word takes its place in square brackets: "[Lark]" for the
first role and "[Robin]" for the second, as in "[Robins] cross" or "[Robin
2]".
That convention is this document's.

Limits of this evidence:

- **One interpretation per dance.** Each transcription describes one
  performance of one interpretation. None of them is proof of a universal
  rule.
- **One source.** Every video comes from UpaDouble, so the wording reflects
  that site's captioning style. Four of the fifteen complete dances are by
  one deviser, Gary Roodman.
- **Uneven timing.** Bar ranges come from video timing and are approximate.
  This proposal does not depend on them (§5.5).
- **Known gaps in three transcripts:**
  - *Double Jubilee*'s phrase labels were inferred, not shown on screen.
  - *Christina*'s bar ranges are unresolved.
  - Two of *The Shrewsbury Lasses*' captions are in uncertain order.

**Style filtering.** Every dance counted as evidence is confirmed as
`Style: English` on its Heywood card, not just matched by title or figure
name. The check matters. Of four videos that once looked like support for
"rollaway", two (*California Twirlin'*, *Marshmallows in Flight*) are
Heywood-classified **contra** dances. Only *The Happy Pilgrim* and *How
Great is the Pleasure* are English. Reviewers who know of mis-styled or
homonymous records are especially welcome to say so.

**Contra book transcriptions.** The companion
[Compendium Analect](https://github.com/ibanner56/Compendium-Analect)
project transcribes dance books into this app's contra grammar. It reports
about 5,200 book phrases translated in 776 dances from three contra books.
Two further volumes, entered by hand, are not in that count. None of this
is ECD,
so it says nothing about what an ECD word means. It does show how book
shorthand and the containers ECD shares with contra (§5.6) behave in
practice, and it shaped §5.3–§5.6:

- **"Return" and "and back"** were the most costly shorthand (about 380
  phrases). Where they were resolved, the returning figure was written out
  again, and nothing recorded that it ended where the first began.
- **One span of music for several actions.** When a book gave a single span,
  the transcribers had to split it between the figures. About 60 of those
  splits were guesses.
- **Groups of couples** that `who` couldn't name were put in notes. In one
  review, six figures passed validation while claiming that all six dancers
  did what the source gave to two.
- **Casting** was one of the largest families of untranslated lines (about
  200), because the contra grammar has no cast. It was most often a cast
  danced while another couple moves up.
- **"While" and commas.** Two transcribers of the same author's books
  disagreed on when a comma means "at the same time".

These counts are reported by that project from work it has not yet
released. They have not been re-derived for this document.

## 4. Terms used in this proposal

| Term | Meaning here |
| --- | --- |
| **Movement** (or *move*) | A canonical entry in the grammar, such as `set`, `hand_turn` or `poussette`, with a stable `snake_case` ID (stored with an `ecd_` prefix, §5.1). A movement is **a pattern of action**: for a movement that travels, who moves around or past whom, and along what path; for one danced in place (`set`, `honor`, `clap`), the action itself. Two descriptions are the same movement if a dancer could be taught the difference as "the same thing, but with X", where X is one variation: who dances, the hand, the hold, how far, which way, or where they end. Each such variation is a **parameter**. |
| **Parameter** | A named property of a movement, such as `who`, `hand` or `travel`. Each movement declares which parameters it accepts. |
| **Figure** | One stored item: either a movement with its parameter values, e.g. `hand_turn(who=["partners"], hand=right, travel=1)`, or a container holding other figures. A figure the grammar can't express is a *custom* figure holding its source text. |
| **Step** | A figure inside a `sequence`. |
| **Line** | A figure at the top level of a dance: one row of the dance as displayed. "Set and turn single" is one line made of two steps. |
| **Dance** | An ordered list of lines, with phrase and bar information held separately. |
| **Container** | A structural figure that groups other figures: `meanwhile`, `modifier` or `sequence` (§5.6). |
| **Alias** | Source wording that maps to a movement, sometimes fixing a parameter. "RH turn" maps to `hand_turn` with `hand=right`. "Arm left" maps to `arm_turn` with `hand=left`. An alias whose fixed parameters set it apart is shown and searchable under its own name, as "swat the flea" is (§7.2). Aliases that fix the same values, such as "RH turn" and "turn by the right", can't be told apart once stored, so how such a figure reads is a dialect choice. |
| **Discouraged term** | A word the app recognizes in imported or typed text but never offers, such as "gypsy". The [dialect system](../design/dialect.md) stores it as its canonical meaning and flags it in the editor. |
| **Selector** | A token naming dancers: `partners`, `neighbors`, `ones`, `firstCorners`, `role1s`, ... |
| **Role-neutral** | Stored dances use `role1`/`role2`. Role terms such as larks/robins or leads/follows, or positional terms, are applied only when the dance is displayed. Gendered role terms are never stored or offered as a choice; a caller's own dialect may use them (§9.1, point 7). |
| **Unspecified** | "The source did not say." A real stored value, different from any concrete default. |
| **Destination** | Where dancers end, when the source or the person entering the dance states it (§6.4). |
| **Defined** / **Open** | A defined movement has parameters and a draft display. Before acceptance, an open movement had neither and was listed in §7.6. Acceptance settled all of them: each was defined or split, except `line`, which was found not to be a movement (§7.6). |

**How the definition of movement plays out.** Its test is whether dancers
travel in the same pattern, differing in one variation at a time, not
whether two names exist. Keeping shoulder round separate is the
maintainer's decision; the reasoning below is this ADR's.

- **Turns: the maintainer's exception.** A right-hand turn, a two-hand turn
  and an arm turn all have two dancers turning around a shared center while
  connected, and differ only in hand and hold. By the test above they would
  be one movement, and the 18 November revision merged them as `hand_turn`.
  On acceptance the maintainer split them back into three movements:
  `hand_turn` (one hand), `two_hand_turn` and `arm_turn` (Q12, §7.2). The
  answer gives no reason, so this document doesn't supply one.
- **Separate: gate.** One dancer pivots in place while the other travels
  around them, moving the pair to a new facing. The path is different, not
  just the hold.
- **Separate: swing.** Its hold, footwork and rotation all differ from a
  hand turn's at once, so it isn't "a hand turn, but with X" for any one X.
- **Separate: shoulder round.** Dancers circle each other facing, without a
  hold, and keep a named shoulder towards each other. It is not a turn.
  Siding and back-to-back are likewise named by
  shoulder and stay separate movements.

## 5. Design principles

These principles are settled by the Caller's Compendium maintainer.
Reviewers are still welcome to challenge them. Where a detail inside a
principle is this ADR's own proposal rather than the maintainer's, it says
so.

### 5.1 ECD owns its movement IDs, but shares parameter names

Where ECD and contra describe the same *concept*, they use the same
parameter name. The allowed values and defaults may still differ. A
movement's ID, meaning and display belong to ECD. Where a source-specific
count has no contra equivalent (such as `changes` in rights and lefts), ECD
defines its own parameter.

**Stored IDs carry an `ecd_` prefix**: `ecd_set`, `ecd_hand_turn`,
`ecd_poussette`. The maintainer decided this in November 2026 (recorded
with the other decisions behind this revision). ECD dances imported or
entered before the ECD taxonomy existed hold contra moves (§12, F5), so a
plain `poussette` or `star` in an ECD dance would be ambiguous. The reasons
for the prefix, as this ADR sees them:

- an older build that receives an ECD dance shows an unknown move instead of
  silently reading it with contra's meaning and defaults;
- anything keyed by move ID, such as dialect wordings and shorthand, can't
  collide with contra;
- a plain ID in an ECD dance is known to be a contra move stored before the
  ECD taxonomy existed.

The prefix applies to movements only. The containers (§5.6) are structural
IDs shared by every dance form, and stay unprefixed. A square dance grammar
proposed in parallel makes the same choice with an `sq_` prefix. This
document writes IDs without the prefix to keep the tables readable.

A parameter name can mean different things in different dance forms. ECD's
`destination` names a *position* (§6.4), while contra's `promenade` has a
`destination` that names *people* ("to new neighbors"). Each form has its
own dialect, so the shared name doesn't cause confusion.

### 5.2 `who` is a list

In ECD, `who` is always stored as a **list** of selector tokens, even when it
names one group: `["ones"]`, or `["twos", "threes"]` in a triple-minor or
longways-set figure such as "2s and 3s circle left". The transcriptions use
such combinations often: "1s+2s", "2s+3s", "1s+3s", "middle two couples".
The order is kept as entered.

When the source never says *who* dances, `who` is stored as
`["unspecified"]`. When someone enters a dance by hand, the editor suggests
`everyone`. That is the maintainer's decision, which reversed the answer to
Q1 so that R2 holds for `who` (§9.1, point 5). `everyone` can't be combined
with another selector: the editor refuses `["everyone", "ones"]`, and an
importer keeps such a line as source text (Q1b). A line whose `who` is
`["unspecified"]` is displayed without a subject. A line whose `who` is
`["everyone"]` shows the dialect's word for everyone, such as "all", so "set
and turn single" and "all set and turn single" are stored and shown
differently. Both display rules are this ADR's proposal, as is the rule that
`unspecified`, like `everyone`, can't be combined with another selector.

The contra transcriptions (§3) show what happens without a list: groups such
as "ones and threes" end up in notes, and the figure claims more dancers
than the source named.

### 5.3 Store what the words say; never fill in what they leave out

Two different things can look alike in a source:

- **Meaning carried by the words.** "And back" means return to where the
  line began. "To place" names an endpoint. These are stated, and are stored:
  "and back by the left" becomes a step whose `destination` is `place`
  (§5.4, §6.4).
- **Details the source leaves out.** If a source omits a hand, shoulder, side
  or direction, the stored value is `unspecified`. The grammar never fills in
  a "usual" value and presents it as something the source said. That
  includes `who` (§5.2). The one exception is the distance of
  `forward_and_back`, which the maintainer decided is stored as a double
  when the source gives none (§7.5, §9.1).

When someone is *writing* a dance by hand, the editor may *suggest* the usual
choice (right, for `set` and `turn single`; everyone, for `who`). An
imported dance whose source was silent must not appear to have said
"right". The one place where it can is the exception above: a silent
source's forward and back is shown as "a double" (§7.5).

Storage may drop wording that adds nothing, and the display restores it
(R2): "turn single back to place" is stored as `destination = place`, and
"back to" is added again when it is shown. If structuring a line would lose a
stated detail, the detail goes in a note on the figure, or the line stays
free text.

### 5.4 Ordered runs: adjacent lines or a sequence

An ordered run of figures, such as "set and turn single", "cross and cast",
"right-hand turn, then left", "right hands across and back by the left",
"circle left and right", or "balance and swing", can be stored in two ways:

- **as adjacent lines**, each with its own timing; or
- **as one line**: a `sequence` (§5.6) of two to four steps, with one span
  of bars.

The maintainer decided that ECD uses the sequence container. When to use it
is this ADR's proposal. Use a sequence when any of these applies:

- the source writes the run as one line or clause;
- the source gives one span of music for the whole run ("bars 1–4");
- the run is one side of a `meanwhile`;
- a later step returns to where an earlier one began ("and back"). It
  **must** be a sequence then, because `destination = place` means where
  dancers were when the *line* began (§6.4). On a line of its own, it would
  mean where that step began.

Otherwise, use adjacent lines. Either way, search finds each step of a
top-level sequence, alone or in an ordered run. Ordered-run search ("X then
Y") does not yet look inside a sequence that is one side of a `meanwhile`
([search.md](../design/search.md)); R3 would need that extended.

Neither form is a combined movement. Values are not copied from one step to
the next unless the source states them. "Back by the left" does not imply
the same number of places as the first star. But "back" itself is
stated, so the returning step carries `destination = place` (§8.1).

There are two kinds of exception:

- **`set_and_link`** is one movement, distinct from a bare `set`, because
  the combined figure is a named unit of its own (§7.1). A link danced on
  its own is recorded as "trade places, turning single", with the note "as
  in set and link" (the maintainer's wording). It is stored as a `modifier`
  whose core is `change_places` (§7.5) and whose modifier is `turn_single`.
  The modifier form is this ADR's proposal.
- **A preceding balance** is recorded as a `balance` flag on
  `box_the_gnat` and on the two wave formations, matching the contra
  taxonomy. Contra also folds a preceding balance into `swing` (its `prefix`
  parameter). ECD's `swing`, as proposed here, does not: in ECD, "balance
  and swing" is a sequence or two lines (§7.2).

### 5.5 Timing is recorded in bars, and is not part of a movement

ECD dances are set to tunes of many meters, and callers time them in bars:
one line takes bars 1–2 and the next bars 3–6. Entering and showing bars,
storing beats, and the ECD-only span are the maintainer's decisions. The
other points below are this ADR's proposal.

- **Bars in, bars out.** Users enter timing in bars, imports bring bars where
  the source gives them, and the app shows bars.
- **Beats underneath.** The app stores beats, as it does for contra, so its
  existing timing and section arithmetic applies to lines as it does today.
  Where every part of the tune agrees in beats per bar, it converts between
  bars and beats by the beats per bar the dance states (`Dance.beatsPerBar`,
  such as 2 for a 4/4 dance counted in 2); with none stated, by its meter
  when the meter states one; and otherwise by its phrase structure
  (`danceBeatsPerBar` in `bar_count.dart`, and `ecdMeterForBars` in
  `ecd_bars.dart` for a typed bar range). The maintainer ruled on the stated
  count's storage only (option (b), 13 December 2026); the order is the
  agent's proposal, which the maintainer has not ruled on (#2970, "What
  changed when a stated beats per bar was added" in Appendix C). It replaces the maintainer's rule of 19 November 2026, under
  which the meter decided. The editor sets the phrase structure's beats per
  bar to the stated count, or to the meter's with none, so the phrases and
  the figures agree. The phrase structure records
  the number of phrases, bars per phrase and beats per bar for each part of
  the tune: for example `4*8*3` for four 8-bar phrases in triple time. A
  tune whose meter or phrase length changes is several components joined with
  `+`. A dance in
  several parts keeps the structure of one time through the music
  ([ADR-014](014-lines-that-are-not-steps.md) §4, which replaces §12.1 F4).
  Each bar is as long as the part of
  the tune it starts in, so a figure's bars are counted from where it starts,
  and one that runs across a change of meter counts each bar by its own part
  (#2303; a count that is not a whole number of half bars where it falls stays
  in beats). A figure can last half a bar only
  where half a bar is a whole number of beats, so not in triple time (Q16).
  The written meter and key are kept in their own fields (§12, F3).
- **Bar ranges are derived.** "Bars 1–4" and phrase labels (A1, B2) come from
  the order and length of the lines, as section labels do for contra. They
  are not stored. *Revised 26 December 2026:* a step may keep the phrase label
  its author gave it, where the app's would differ
  ([ADR-014](014-lines-that-are-not-steps.md) §6, not implemented). Bar ranges
  are still never stored.
- **One span for a sequence** (ECD only at acceptance; opened to squares
  by ADR-007 Q10, 24 November 2026). A sequence can carry a single span ("A, B and C in bars 1–4") while its
  steps carry no timing of their own. Contra sequences keep their current
  contract, where the total is always the sum of the steps.
- **Rules for the span.** If every step carries
  timing, the steps must add up to the span. Two parts of the app read each
  step's own timing today and would have to allow for untimed steps: the
  editor, which keeps a sequence's total equal to its steps' sum, and search,
  which places each step of a top-level sequence in the section where it
  starts ([search.md](../design/search.md)). *Note (22 December 2026): both
  now allow for them. The editor keeps the stated span and warns when the
  timed steps don't fit it (`sequence_span_mismatch`), and search places the
  untimed steps by sharing what the timed ones leave of the span.*

Timing is still not a movement parameter. `fraction`, `changes`, `places`
and `travel` describe *how far*, not *how long*. Progression results and
citations belong to the dance's transcription and provenance.

### 5.6 Three structural containers

The ECD grammar uses the app's three containers, which are shared across
dance forms:

- **`meanwhile`**: two or more figures that genuinely happen **at the same
  time**, e.g. "1s cast down **as** 2s lead up". Displayed joined by
  "while".
- **`modifier`**: one core action plus modifiers that describe it, rendered
  as "*X*, *Y*-ing", e.g. "up a double and back, *bending the line*". Each
  movement has its own modifier wording, ruled by the maintainer on 13
  December 2026 ([#2945](https://github.com/ibanner56/CallersCompendium/issues/2945)):
  "-ing" on the verb ("turning single", "passing through"), "with a" before
  a named figure ("with a mad robin", "with rights and lefts"), or a verb
  before the figure's own words ("turning right hands across", "going up a
  double and back"). A dialect's own wording for a movement is kept as it
  is, unless it is still exactly the text the editor started it from: that is
  no wording of the caller's, so the movement's modifier wording applies (the
  maintainer's ruling of 23 December 2026,
  [#2996](https://github.com/ibanner56/CallersCompendium/issues/2996)). A
  dialect may also give a movement a modifier wording of its own, stored beside
  its plain wording, and that goes before both (the same rulings). A mirror figure uses ECD's wording, not contra's "doing a" (the
  maintainer's ruling, also 13 December: "turning mirror shoulder round").
  The agent worded the others by the same reading, each by its movement's
  rule: "with a mirror back-to-back", "turning by mirror hands", "turning by
  mirror arms" and "siding by mirror shoulders". A circle with a stated step reads "slipping left". The wording
  is display only; the line reader still reads back only ", bending the
  line".
- **`sequence`**: two to four steps danced in order and shown as one line,
  joined as an English list ("set and turn single"). Its uses are in §5.4,
  and its ECD timing in §5.5.

`meanwhile` and `modifier` hold 2–6 child figures, and `sequence` holds 2–4.
Each has one authoritative timing, and a sequence must fit in one phrase. A
container may
nest one level inside a container of another kind, such as a `sequence` as
one side of a `meanwhile`. Ordinary sequence is still the order of lines in
the dance. Any container may carry a **title**, a searchable name for the
group shown before its line. In an English dance a container may also carry
a **destination**: where the whole group ends, shown after its line (§6.4).
Named one-off figures (§10) can therefore be
stored as a titled container with structured steps where that is possible,
rather than as plain text. The container contracts are specified in
[domain-model.md](../design/domain-model.md).

A `meanwhile` is used only when the source states concurrency, for example
with "as" or "while". Two actions joined by a comma ("2s cast down, 1s lead
up") are recorded as two figures in order, even where dancers would read
them as simultaneous (Q7). The contra transcriptions (§3) show that
transcribers diverge on this unless the rule is spelled out with examples,
so any ECD transcription guide should include them.

### 5.7 Shorthand is expanded only when it is unambiguous

`repeat`, `same`, `v.v.`, `similar`, "back again" and similar shorthand are
written out in full in a transcription **only** when the source makes clear
what is repeated and by whom. Otherwise the source text is kept as written.
In the transcriptions, the shorthand that does occur is resolvable: "That
again", "[Lark 2] & [Robin 1] the same", "others counter" and "continue
in the same direction" each refer to the immediately preceding figure. In the contra
books (§3), "same" meant three different things: the same dancer, the same
group, or the same formation. An expansion has to know which one it is.

Actor-number shorthand (such as `1C`) and one-off named figures (*Tiroir*,
*Lichfield hey*, *Four Winds*, ...) are set aside when *discovering
movements*. They are not deleted from any source.

## 6. Shared parameter vocabulary

### 6.1 Parameter names

| Name | Meaning | Example values |
| --- | --- | --- |
| `who` | The dancers performing the figure (a list, §5.2) | `["partners"]`, `["ones"]`, `["twos","threes"]` |
| `whom` | The counterpart: the dancers acted on, set to, or turned around | `neighbors`, `partners` |
| `who2` | A second, independently named group. No ECD movement uses it so far; contra's `circular_hey` does (§6.3) | |
| `pair` | The relationship a figure is danced with, when distinct from `who`/`whom` | |
| `where` | The spatial path | `up`, `down`, `across`, `along`, `diagonally`, `in`, `out`, `forward`, `back`, `left`, `right`; and, for `forward_and_back` only, `rightDiagonal` and `leftDiagonal` (§7.5) |
| `direction` | A side, rotation or way specific to the movement | `left`/`right` (set), `clockwise`/`counterclockwise` (poussette, two-hand turn); for `cast`, `left`/`right` (the shoulder turned over), `up`, `down` (§7.5) |
| `hand` | The hand used | `right`, `left`, `none` (change places only), `unspecified` |
| `shoulder` | The shoulder passed | `right`, `left`, `unspecified` |
| `travel` | The amount of turn, in full turns | `0.5`, `1`, `1.5` |
| `fraction` | A fractional extent of a figure | `quarter`, `half`, `threeQuarter`, `full` |
| `places` | Places moved around a ring or star, or up or down the set in a `cast` | a positive whole number, or `unspecified` |
| `changes` | Changes in a hey, chain or rights-and-lefts | a positive whole number |
| `endFacing` | Which way dancers face at the end | `up`, `down`, `in`, `out`; since v2, `facingDancer`, with the dancers faced in `endFacingWhom` (a selector, "and face first corners"), and `custom`, with the words in `endFacingText`. Each of those params is kept only beside its value. On every movement that takes a destination, and on the `face` step (§7.5, §9.7, [#2861](https://github.com/ibanner56/CallersCompendium/issues/2861)) |
| `singleFile` | Single-file variant (yes/no) | |
| `destination` | Where dancers end, when **stated** (§6.4) | The values in §6.4; a `custom` value, "place of" any selector and four set shapes are decided (§9.7, [#2860](https://github.com/ibanner56/CallersCompendium/issues/2860)) |
| `goBack` | The movement returns the way it came ("and back") (yes/no) | |
| `distance` | A named distance travelled | `double`, `single`, `unspecified` (not for `forward_and_back`, which stores `double` when none is stated, §7.5) |
| `formation` | The grouping a movement is danced in, where it varies | `linesOfThree`, `linesOfFour` |
| `step` | Prescribed footwork | `slipping`, `skipping`, `unspecified` |
| `style` | A named manner of performing a movement (siding only) | `straight`, `swirly`, `unspecified` |
| `switchPush` | The pushers change partway through (yes/no; poussette) | |
| `castShoulder` | The shoulder a casting pair turns over (chevron) | `left`, `right`, `unspecified` |

We avoid generic catch-all names (`target`, `extent`, `spin`, `turn`) where
one of the names above already fits. The draft had a `grip` parameter for
the star and the hand turn. Acceptance removed it: turns by the arm are now
`arm_turn` (Q12), and ECD stars are always hands across (Q13e).

**Stored spelling.** Stored values are camelCase, matching contra's
(`threeQuarter`, `full`, `secondPlace`, `originalPlaces`, `allImproper`).
The maintainer decided this on acceptance (§12, F1). Some tables in this
document write values as words, such as "second place", for readability.

### 6.2 Selectors (values for `who` / `whom`)

`everyone`, `role1s`, `role2s`, `ones`, `twos`, `threes`, `fours`, `fives`,
`partners`, `neighbors`, `sameRoles`, `shadows`, `secondShadows`,
`prevNeighbors`, `nextNeighbors`, `thirdNeighbors`, `fourthNeighbors`,
`prevPartners`, `nextPartners`, `thirdPartners`, `fourthPartners`,
`fifthPartners`, `firstCorners`, `secondCorners`, `corners`, `longCorners`,
`firstDiagonals`, `secondDiagonals`, `diagonal`, `actives`, `couples`,
`headCouples`, `sideCouples`, `headRole1s`, `headRole2s`, `sideRole1s`,
`sideRole2s`, `centers`, `top`, `bottom`, `ends`, `middles`, `endRole1s`,
`endRole2s`, `middleRole1s`, `middleRole2s`, `leftFile`, `rightFile`,
`unspecified`.

`ends` and `middles` name positions in the set ("at the ends", "middles")
(Q14). `leftFile` and `rightFile` were added by the maintainer's note on Q2:
"Also include leftFile and rightFile (similar to your wall/music sides but
more explicit)". They are the left-hand line and the right-hand line of the
set as the caller sees it, facing down the hall (the maintainer's answer,
§9.1). They name positions, not roles, so storage stays role-neutral.

`unspecified` is a valid value of both `who` and `whom` (§5.2).

`headCouples` are the head couples of a square set or a four-couple
English dance ("heads forward and back"), beside `sideCouples`.
`headRole1s`, `headRole2s`, `sideRole1s` and `sideRole2s` are the head and
side dancers by role ("head men cross"). They are the square taxonomy's own
tokens (ADR-007 §6.2), and their words follow the reader's dialect ("head
larks") as a square's do. All five were added in ECD taxonomy v2
([#2864](https://github.com/ibanner56/CallersCompendium/issues/2864), §9.7). The line reader also reads "head man" or
"side lady" for all of them, and "leads" and "follows" as the roles wherever
a dancer goes ("Head leads cross"; see "What changed when the head couples
were added", in Appendix C).

`endRole1s`, `endRole2s`, `middleRole1s` and `middleRole2s` are the end and
middle dancers by role ("end men cast", "middle ladies cross"), added in ECD
taxonomy v3 (§9.7). They name positions, as `ends` and `middles` do, and
their words follow the reader's dialect ("end larks").

For a single named dancer: `onesRole1`, `onesRole2`, `twosRole1`,
`twosRole2`, `threesRole1`, `threesRole2`, `foursRole1`, `foursRole2`,
`fivesRole1`, `fivesRole2`. The contra taxonomy added the third and fourth
couples' dancers in v39. The fifth couple's two were added in ECD taxonomy v2:
the maintainer asked on 13 December 2026 for single dancers in the selector
list, as contra's hey for three offers them, and then for the fifth couple's
too. Keeping them ECD's alone, last among the single dancers, is this ADR's
call: adding them to the list contra shares would change contra's taxonomy,
which nobody has asked for. The line reader reads them as it reads the others
("M5", "5W", "fifth role1", "role2 5").

`firstCorners`/`secondCorners` are treated as **lasting relationships**
established at the start of the dance. `firstDiagonals`/`secondDiagonals`
describe **whoever is currently** on that diagonal, which changes as dancers
move. Some communities use "corner" and "diagonal" interchangeably, but the
two stay distinct here (Q2).

Phrases that depend on the previous figure stay as source text (Q14):
"couple below", "others", "opposite-role neighbor" and "new partner". "Top
couple" is the existing `top`.

Single dancers are named in three-couple dances as well as duple ones
("[Lark 1]", "[Robin 2]"). Q14 stopped the tokens at the fourth couple; ECD
taxonomy v2 adds the fifth couple's (see above).

### 6.3 Display notation

The draft display formulas in §7 use this notation:

- `{who}` inserts the parameter's rendered value.
- `[ ... ]` is omitted when its contents are unspecified or absent.
- `{a | b}` means one of the alternatives, chosen by a stated rule.

Formulas marked "*as contra*" reuse the contra renderer; Appendix A shows
what those produce. Every formula can be reworded per dialect, as contra's
can (R4). *Note (22 December 2026): the ECD movements were built with
templates of their own (`ecd_taxonomy.dart`, worded by `ecd_display.dart`),
not on contra's renderer, so read "as contra" as where a formula was drafted
from. Several now read differently: contra's "mad robin clockwise around
twos" is "ones mad robin around twos clockwise".*

`circular_hey` is the exception to "ECD owns its definitions" in one respect:
contra gained its own `circular_hey` (taxonomy v36) with a different parameter
set (`who`, `changes`, `shoulder`, `where`, and since v37 `who2`). It is defined independently, so
the ECD entry in §7.4 is **not** "as contra", and Appendix A lists the contra
version for comparison only.

### 6.4 Destinations

Every movement in which dancers travel accepts an optional `destination`,
stated by the source or by the person entering the dance (R9). That is the
maintainer's decision; the §7 tables don't repeat it. Movements with no
movement implied don't take one: `set`, `honor`, `clap`, `balance`,
`balance_ring`, `arch`, `form_short_wave` and `form_long_wave`. A set
happens in place, or, in this ADR's reading, with a step forward in "set
forward" (§7.1). When
dancers set while falling back ("fall back setting"),
the set is a modifier on the travelling figure (§5.6), and that figure
carries the destination. `set` and `turn_alone` are the maintainer's
calls; the rest of the list is this ADR's reading, and reviewers may
disagree with individual entries. *Note (22 December 2026): as built,
`set_and_link`, `face` and `bend_line` don't take one either, and nor does
`forward_and_back`, though its dancers travel.*

A container (§5.6) also takes a destination, with the same values except
`top` and `bottom`: where the **whole group** ends, such as two couples
ending improper together. A child keeps its own destination, which is where
that child ends inside the group. It is shown after the group's whole line,
", " and its words: "1s cast down while 2s lead up, ending improper". The
line reader gives a `meanwhile` or `sequence` a group-wide destination (`all
improper`, `all proper`, or a set shape) that its last step ends with; any
other destination stays on its step, where `place` keeps meaning where the
line began. The maintainer's rulings of 13 December 2026
([#2875](https://github.com/ibanner56/CallersCompendium/issues/2875)).

When no destination is stated, none is stored, and that means the same as
`unspecified`.

`cast` also takes `top` and `bottom` of the set ("cast down to bottom"),
as contra's `cast` does. No other ECD movement takes them (§9.4).

**Display.** A stated destination is always shown (R2, R4), next to the
figure that carries it. Unless a movement's own display formula places it,
it is added at the end of that figure's own text: ", to {destination}". In
a sequence, that is the end of the step, not of the whole line, so "partners
cross to partner's place and fall back" reads "partner cross, to partner's
place and fall back", never "... fall back, to partner's place".
`place` reads "back to place". A movement may
word it differently, as `turn_single` does, and as `star` does when it ends a
sequence ("and back by the left"). Which movements reword it is part of
their draft display in §7.

`forward_and_back` records "and back" with its `goBack` flag (§7.5), which
already means the dancers end where the line began. It doesn't take
`destination = place` as well.

| Value | Meaning | Typical wording |
| --- | --- | --- |
| `place` | Where each dancer was when **the line began**. In a sequence, the line is the whole sequence. | "to place", "back to place", "and back" |
| `first place`, `second place`, ... `sixth place` | A numbered position in the set | "to second place" |
| `original places` | Where each dancer was at the start of **this time through** the dance, not the start of the whole dance | "to original places", "all home" |
| `progressed place` | Where each dancer ends after progressing, which also covers "all progressed and proper" | "to progressed place" |
| `partner's place` | Where the dancer's partner was when the line began | "to partner's place" |
| `neighbor's place` | Where the dancer's neighbor was when the line began | "to neighbor's place" |
| `diagonal's place` | Where the dancer on that dancer's diagonal was when the line began | "to diagonal's place" |
| `all improper` | Everyone ends improper: on the opposite side of the set from their proper side | "ending improper" |
| `all proper` | Everyone ends on their proper side | "ending proper" |
| `top`, `bottom` | The top or bottom of the set; `cast` only (§9.4) | "to the top", "to the bottom" |
| `place of` | The place of the dancers a selector names (§6.2), held in `destinationOf`: where they were when the line began (v2) | "to first corners' place" |
| `line of four` | The dancers end in a line of four. Its facing is the movement's `endFacing`, `up` or `down` (v2) | "and face up, into a line of four" |
| `square` | The dancers end in a square (v2) | "into a square" |
| `diamond` | The dancers end in a diamond (v2) | "into a diamond" |
| `becket` | The dancers end in a Becket arrangement (v2) | "into Becket formation" |
| `custom` | A place no other value names, in words held in `destinationText` (v2) | "to the middle of the set" |

- **Numbered places are offered in every formation.** The editor lists first to
  sixth place whatever the dance's formation. Sixth is the limit for now. Longer
  sets may extend it. *(Amended 2026-12-22: this ADR's own call was to offer
  only the places a formation has, two in a duple minor and so on, and none in
  circle and square sets. That was never built. The maintainer chose to leave
  the editor as it is and correct the record; ADR-009 expects numbered places to
  come from the set size, where a limit fits better.)*
- **"Back to" is display.** `place` is one value, whichever words the
  source used for it.
- **Added in ECD taxonomy v2 (§9.7, [#2860](https://github.com/ibanner56/CallersCompendium/issues/2860)):**
  `custom`, `placeOf` and the four set shapes. A shape here is where
  dancers end, not the formation the dance starts in (ADR-009), and not the
  `formation` a movement is danced in (`linesOfFour` on `forward_and_back`,
  §6.1). A `square` or `becket` destination partway through a dance doesn't
  change the dance's formation (the maintainer, 12 December 2026).
- **`custom` is a fallback.** In the maintainer's words: "a structured list
  with standardized values and a custom entry as a fallback". The editor
  shows the `destinationText` field only while `custom` is chosen, and clears
  it when another value is chosen, as it does a fraction's amount
  (`applyParamChange`). The line reader keeps a stated place it can't name
  ("to new places") as `custom` words rather than leaving the line unread;
  it reads only words that end in "place" or "position" this way, and after a
  `lead`, "to the top" and "to bottom", since the values `top` and `bottom` are a
  cast's alone.
- **`placeOf` names any selector.** `destinationOf` holds it, and the editor
  shows it only while `placeOf` is chosen. `partnersPlace`, `neighborsPlace`
  and `diagonalsPlace` stay, and `placeOf` with `partners`, `neighbors` or
  `diagonal` is stored as them, so each place has one encoding (the
  maintainer, 12 December 2026). The display makes the dialect's name for the
  dancers possessive as it stands ("to larks' place", "to prev neighbor's
  place"), and the line reader reads it back; that wording is this ADR's.
- **A line of four's facing is `endFacing`** (the maintainer, 12 December
  2026), shown in its own words: "two-hand turn and face up, into a line
  of four". Since v2, every movement that takes a destination takes
  `endFacing`
  ([#2861](https://github.com/ibanner56/CallersCompendium/issues/2861)).
- **The list may grow.** It ships as it is, and values are added as
  testers find gaps (Q3). Adding a value doesn't break stored dances.

## 7. The figure registry

Each movement below has parameters and a draft display, and was accepted on
19 November 2026 with the changes that the answers in §9 made, and updated
when the points left open were answered (§9.1). Notes say which answer
settled a point the draft had put to reviewers.
Display wording can still change through the dialect system (R4) without a
change to the stored form. Movements in which dancers travel, except
those §6.4 lists, also accept
`destination` (§6.4), and since ECD taxonomy v2 `endFacing` (§6.1,
[#2861](https://github.com/ibanner56/CallersCompendium/issues/2861)), shown
as "and face {endFacing}". The tables list `endFacing` only where a
movement had it before v2.

"Evidence" figures in the notes count captions in the 15 complete
transcriptions (§3). Each count is of captions, not of performances.

### 7.1 Setting, honouring and small gestures

| Movement | Parameters | Draft display | Notes |
| --- | --- | --- | --- |
| `set` | `who`, `whom`, `where`, `direction`, `bothSides` | `{who} set [{direction}] [{bothSides}] [{where}] [to {whom}]` | `direction` is left/right, the side the set goes to first, rendered only when not right. `bothSides` (ECD v2, #2850) is true, the default, for the usual set to that side and back to the other ("set left and right"), and false for a set to that side only ("set left", "set right"); a set to the right and back still reads "set". Canonical text holds the flag by its name. `whom` is used when dancers set to someone other than each other ("set to partner"). `where` is the line the dancers face along, or `forward`. Evidence: 13 captions in 7 dances. Only *The Shrewsbury Lasses* states a direction ("set right and honor, set left and honor to [Robin 2]"), and it names a single dancer as `whom`. A set takes no `destination` (§6.4). Setting while falling back ("fall back setting") is a `modifier` whose core is the travelling figure (§5.6). "Set forward" is `where = forward`: in the maintainer's words, "kind of the opposite of "fall back setting", but forward instead of backward" (§9.1). Making it a value of `set` is this ADR's call, and departs from the analogy, which points to a `modifier` like "fall back setting" with a forward movement as its core. The reason: `fall_back` has values of its own to record (`whom`, `distance`), while the step forward in "set forward" has none, so a modifier would add a figure that states nothing. |
| `honor` | `who`, `whom` | `{who} step and honor {whom}` | "Honour"/"Honor" is a display dialect, not two entries. |
| `clap` | none | `clap` | |
| `set_and_link` | none | `set and link` | One named movement, distinct from a bare `set` (§5.4). Everyone sets and everyone links: in the maintainer's words, "it's not a matter of who sets and who links though - everyone does both" (Q9), and "Everyone does it at once" (§9.1). So it takes no `who`, and no `tandem` flag either: in the maintainer's words, "You don't need an in-tandem flag, everyone does the thing all the time. If that changes, we'll make the update." Recording no facing is this ADR's proposal. |

### 7.2 Turns

| Movement | Parameters | Draft display | Notes |
| --- | --- | --- | --- |
| `turn_single` | `who`, `shoulder`, `destination` | `{who} turn single [{shoulder}] [{to \| back to} {destination}]`; "cloverleaf turn single" when `shoulder = cloverleaf`. A `loop right` or `loop left` reads as this movement with that side ([#2967](https://github.com/ibanner56/CallersCompendium/issues/2967)) | Renders "back to" when `destination = place`, otherwise "to". Evidence: 13 captions in 7 dances. 5 state a side, always as "turn single left/right", never as a shoulder. 2 state a destination. The side stays a `shoulder` parameter (Q13c, the maintainer's answer), so "turn single left" is stored as `shoulder = left`. Its values are `right`, `left`, `cloverleaf`, `towardPartner`, `awayFromPartner` and `unspecified`: the maintainer added cloverleaf to that list rather than as a yes/no flag (§9.3). A side relative to the partner ("turn single away from partner") is a mirror turn (§9.7, [#2829](https://github.com/ibanner56/CallersCompendium/issues/2829)): ECD taxonomy v2 holds it as `towardPartner` or `awayFromPartner`, by the maintainer's ruling of 12 December 2026, rather than as a mirror flag beside a stored side, since "away from partner" names neither side. It reads "turn single away from partner", or "away from each other" when partners are the subject. |
| `turn_alone` | `who`, `custom` | *as contra*: `{who} turn alone` | Identical to contra `turn_alone` apart from the optional `destination` ("turn alone back to place", §6.4). A separate movement from `turn_single`, not an alias of it. `custom` is contra's free-text note. |
| `hand_turn` | `who`, `hand`, `travel`, `endFacing` | `{who} {hand}-hand turn {travel}` | A turn of two dancers joined by one hand. `hand` is `right`, `left` or `unspecified`. Aliases, which can all be entered and searched: "right-hand turn", "turn by the right", "RH turn" (`hand=right`), and the same for the left. They fix the same values, so which of them a line shows is a dialect choice (§4). Two-hand and arm turns are separate movements (Q12). The parameters are modelled on contra `allemande`, but "allemande" is **not** an ECD alias. `endFacing` was added on acceptance (Q13d). Evidence: 6 captions in 3 dances, 2 with an extent ("right turn half"). `hand` may also be `mirror` (ECD taxonomy v2, §9.7): two pairs turn by opposite hands, as contra's mirror allemande does ("neighbors mirror turn"; "mirror handy hand turn", where each pair takes its handy hand), shown "mirror hand turn". A bare "turn" with no hand is still not read, unless the line says mirror: a two-hand turn has no side to mirror. |
| `two_hand_turn` | `who`, `travel`, `direction`, `endFacing` | `{who} two-hand turn [{direction}] {travel}` | Split from `hand_turn` on acceptance (Q12). `direction` is the rotation, worded clockwise or counter-clockwise; "anticlockwise" is a spelling the dialect can choose (Q13f). It is for sources such as Heywood's "two-hand turn anticlockwise". `endFacing` was added on acceptance (Q13d). Contra's `two_hand_turn` is a model, but the ECD movement is defined independently (§5.1). Evidence: 21 captions in 12 dances. 12 state an extent (9 half, 3 once and a half), 2 an ending facing ("and face down", "open to face new neighbors"), and none a rotation. |
| `arm_turn` | `who`, `hand`, `travel`, `endFacing` | `{who} arm {hand} [{travel}]` | Split from `hand_turn` on acceptance (Q12). `hand` is `right`, `left` or `unspecified`. Aliases: "arm right", "arm left". Q13d added `endFacing` to `hand_turn` while it still covered arm turns, so this ADR gives it to all three turns. Evidence: no arm-turn caption states an extent other than once around. `hand` may also be `mirror` (ECD taxonomy v2, §9.7), shown "mirror arm": the line has no move name for the word to go before, so the ECD template says it. |
| `shoulder_round` | `who`, `shoulder`, `travel` | *as contra* | Not a turn (§4). Alias: "gyre". "Gypsy" is **not** an alias. It is a discouraged term: the app recognizes it in imported or typed text, stores it as shoulder round, and flags it in the editor, but never offers it. Siding is a separate movement (§7.5). A mirror shoulder round ("mirror gypsy") stores `shoulder = mirror`, the token contra's shoulder round takes, and reads "mirror shoulder round" (ECD taxonomy v2, [#2829](https://github.com/ibanner56/CallersCompendium/issues/2829), §9.7). Unlike contra's, it has no `center`. |
| `swing` | `who`, `endFacing` | *as contra* | Rare in ECD, included for coverage. Unlike contra's `swing`, it has no `prefix`: "balance and swing" is a sequence or two lines (§5.4). |
| `box_the_gnat` | `who`, `hand`, `balance` | *as contra*: `{who} box the gnat` | Identical to contra `box_the_gnat`, including its `balance` flag (§5.4), apart from the optional `destination` (§6.4). Occurs as a figure in its own right (*Honeysuckle Cottage*). |
| `turn_as_couples` | `who` | `{who} turn as a couple` | ECD taxonomy v2 ([#2964](https://github.com/ibanner56/CallersCompendium/issues/2964)). Two dancers side by side turn together to face the other way: one walks forward round the outside while the other backs up. Also read as "turn as couples", "wheel as a couple", "couples wheel", and "wheel around" or "wheel round" (the maintainer, 13 December 2026, recorded in [#2964](https://github.com/ibanner56/CallersCompendium/issues/2964)). The twin of contra's `turn_as_couples` (ADR-010 §4.6). |
| `california_twirl` | `who` | *as contra*: `{who} California twirl` | ECD taxonomy v2 ([#2965](https://github.com/ibanner56/CallersCompendium/issues/2965)). Two side by side change places under their raised near hands. No `hand`: as in contra, the roles say who goes under. Also read as "Cal twirl" and "California turn". The twin of contra's `california_twirl`. |
| `courtesy_turn` | `who`, `whom`, `direction` | `{who} courtesy turn [{whom}] [{direction}]` | ECD taxonomy v2 ([#2966](https://github.com/ibanner56/CallersCompendium/issues/2966)). A couple side by side turns together to face back the way they came. `whom` is the dancer turned, which no source has yet named; the line reader takes it from dancers named after the movement when the same step names dancers before it too ("1s courtesy turn 2s"); "1s lead down, courtesy turn 2s" makes the 2s the pair. `direction` is the rotation, `unspecified` until stated (R2), where contra's defaults to counterclockwise. The twin of contra's `courtesy_turn`. A right and left through's own courtesy turn is that movement's `whom` (§7.5), so the line reader never makes a step of a courtesy turn that follows a chain or a right and left through. |
| `swat_the_flea` | as `box_the_gnat`, with `hand` fixed to `left` | *as contra*: `{who} swat the flea` | Identical to contra apart from the optional `destination`. A separately named entry stored as `box_the_gnat` with the hand fixed, so the two names never merge. |
| `gate` | `who`, `whom`, `pair`, `direction`, `travel`, `endFacing` | *as contra* | Not a turn: one dancer pivots while the other travels around (§4). A "hand cast" is a gate: `hand_cast` is an alias of `gate` that pins nothing, listed as a movement of its own so search can name it and a dialect's name for gate never renames it (the maintainer's decision, §9.4). |
| `orbit` | `who`, `whom`, `direction`, `travel` | `{who} orbit {direction} {travel} [around {whom}]` | Evidence: 3 captions in *The Shrewsbury Lasses* ("orbit outside, same direction, ending improper"). "Ending improper" is `destination = allImproper` (§6.4). |
| `mad_robin` | `who`, `whom`, `travel`, `direction`, `double` | *as contra*; renders "double mad robin" when `double` is set | In ECD the standard figure has one couple moving round while the other stands: `who` moves round `whom`. `double`, a flag stored only while set, means both couples move. A Mad Robin stored before ECD taxonomy v2 reads as not double. Contra's `mad_robin` has no such flag (§9.7, [#2862](https://github.com/ibanner56/CallersCompendium/issues/2862)). |

### 7.3 Rings, stars and balances

| Movement | Parameters | Draft display | Notes |
| --- | --- | --- | --- |
| `balance` | `who`, `where`, `hand`, `formation`, `formationText` | `{who} [{hand} hand] {move} [{where}] [{formation}]` | Captions include "partner right hand balance" and "balance forward and back". `formation` (ECD taxonomy v2, §9.7) is the shape the dancers balance in: `ring`, `lineOfFour`, `square`, `diamond`, `becket`, or `custom` with the dancer's own words in `formationText`, shown only then and cleared when another shape is chosen. Unstated by default. `where` and `formation` can both be stated: "balance forward in a diamond". |
| `balance_ring` | none | `balance the ring` | An alias of `balance` pinning `who = everyone`, `formation = ring` and an unstated hand and direction since ECD taxonomy v2, listed as a movement of its own so its stored figures and any dialect name for it are unchanged. |
| `petronella` | `who`, `places`, `direction` | `{who} petronella [{places}] [to the {direction}]` | Added from a caller's notes (§9.3): "Balance the ring, petronella", "petronella one place to the right". `direction` is `left` or `right`. The parameters are this ADR's. |
| `circle` | `who`, `direction`, `places`, `singleFile`, `step` | *as contra*; with `step`, the step word replaces "circle" ("slip left 3 places"); with `who`, prefixed "{who}, ..." | `who` is optional and offered in every formation ("2s and 3s circle left"). *(Amended 2026-12-22: it was to be offered only outside duple minor, which was never built; the maintainer chose to keep asking. Hiding it could hide a value an import stored.)* Evidence: 10 captions in 7 dances. 6 give the extent as "half" or "half way", not a number of places. One states a side ("circle six left"). Single-file circles are called clockwise/counter-clockwise. "Half" and "half way" are stored as `places`, derived from the size of the ring: half the number of dancers in it. The ring is normally set by the formation: two places in a duple minor (four dancers), three in a triple minor (six dancers). When `who` names only some of the couples, the ring is those couples: "1s+2s circle half" in a triple minor is two places. An unstated extent is `places = unspecified`. "Chase" ("chase single file CCW ¾") is a single-file circle, and a name it can be found by (§9.3). |
| `star` | `who`, `hand`, `places` | `[{who}, ] {hand} hands across [{places}]`; "and back by the {hand}" when it is the last step of a sequence and has `destination = place` | ECD stars are hands across, so the star takes no grip (Q13e). In the maintainer's words: "Pretty sure ECD only uses hands-across, so don't specify a grip for now and we'll add one if we need to later." The display always says "hands across"; that wording is this ADR's. The extent is `places` only (Q13b): "once around" is stored as the number of places in the ring, worked out as for `circle`. An unstated extent is `places = unspecified`. Evidence: all 3 transcribed stars say "hands across", and one gives the extent as "once around". |
| `form_short_wave` | `axis`, `balance`, `center`, `centerHand`, `sides` | *as contra* | `balance` is a yes/no flag ("wave and balance"). |
| `form_long_wave` | `who`, `whom`, `whomHand`, `balance` | *as contra* | Long and short waves follow contra (Q10d). Tidal waves stay out of scope (§10). |

### 7.4 Heys, chains and rights-and-lefts

| Movement | Parameters | Draft display | Notes |
| --- | --- | --- | --- |
| `circular_hey` | `who`, `whom`, `slow`, `changes`, `where`, `shoulder` | `[{who} dance] {changes} [slow] changes of a circular hey, {whom} pass {shoulder} {where}` | Alias: "square hey". Passes by shoulders rather than hands. Evidence: 5 captions in 4 dances, all stating `changes` and whom to start with. One is captioned "(no hands)", which suggests hands are what separate it from rights and lefts. |
| `rights_and_lefts` | `who`, `whom`, `slow`, `changes`, `where`, `hand` | `[{who} dance] {changes} [slow] changes of rights and lefts, {whom} pull by {hand} {where} to start` | Not contra's "right and left through". Closer to a contra square through without a balance. Evidence: 9 captions in 6 dances. 8 state `changes`, several name the starting partner or neighbor, and none states a hand. |
| `chain` | `who`, `hand`, `where`, `open` | `{who} {hand}-hand [open] chain [{where}]` | Always shows the hand. `open` is a yes/no flag. A full chain, over and back, is two chains (§9.7). |
| `figure_eight` | `who`, `whom`, `where`, `fraction`, `lead`, `double`, `crosses`, `casts` | *as contra `figure_8`*; renders "double figure eight" when `double` is set, then ", {crosses} cross and {casts} cast to start" when either is named | `double` means both couples move. Contra's `figure_8` gained the same flag in v39. `whom` names the couple danced around, which is ambiguous in non-duple dances. Evidence: "1s half figure 8 up through 2s", "Middles half figure 8 through nearest end". In a double figure eight, `crosses` and `casts` (ECD v2, §9.7, [#2863](https://github.com/ibanner56/CallersCompendium/issues/2863)) name the couple that starts by crossing and the couple that starts by casting: each a single selector, stored only while it names dancers, offered only while `double` is set, and set back to unstated when `double` is turned off. `who` still names the dancers as the subject, so the line names them twice ("1s & 2s double figure eight, 1s cross and 2s cast to start"), which the maintainer chose (12 December). |
| `dolphin_hey` | `who`, `whom`, `shoulder`, `where`, `fraction`, `endFacing` | `{fraction} dolphin hey {where}: {who} pass {whom} {shoulder} shoulder to start, end facing {endFacing}` | |
| `hey_for_three` | `who`, `whom`, `shoulder`, `where`, `fraction` | `[{fraction}] hey for three [{where}], {who} pass {whom} {shoulder} shoulder to start` | Heys are separate movements by the number of dancers (Q4, the maintainer's answer). `who` starts the hey by passing `whom` first. `where` is the path (`along`, `across`, `diagonally`). Heys danced at the same time by different groups are a `meanwhile`, and parallel or end heys are stored that way, or as source text where that would lose a stated detail. Those storage rules are this ADR's. Contra's `hey_for_three` (v39) is a starting point, but the ECD movement is defined independently. Evidence: "1s left shoulder heys with end couples". |
| `hey_for_four` | as `hey_for_three` | `[{fraction}] hey for four [{where}], {who} pass {whom} {shoulder} shoulder to start` | As `hey_for_three`, for four dancers (Q4). |
| `hey_for_five` | as `hey_for_three` | `[{fraction}] hey for five [{where}], {who} pass {whom} {shoulder} shoulder to start` | As `hey_for_three`, for five dancers: the pattern of a hey for three or four, extended. Search also finds it as "hey for 5" and "reel of five", as `hey_for_six` is found as "hey for 6" and "reel of six". Added in ECD taxonomy v2 ([#2873](https://github.com/ibanner56/CallersCompendium/issues/2873)); its parameters are those of the issue's proposal (the same as `hey_for_four`'s and `hey_for_six`'s), which the maintainer chose on 13 December 2026. |
| `hey_for_six` | as `hey_for_three` | `[{fraction}] hey for six [{where}], {who} pass {whom} {shoulder} shoulder to start` | As `hey_for_three`, for six dancers. Added from a caller's notes ("Hey for 6 halfway", §9.3). |
| `tandem_reel` | `who`, `whom`, `shoulder`, `where` | `{who} [{where}] tandem reel` | Alias: "Shetland reel". A reel is its own movement (Q4). The name and parameters are this ADR's. Evidence: "a Shetland (tandem) reel for three couples". |
| `mirror_hey` | `who`, `whom`, `fraction` | `[{fraction}] mirror hey, {who} splitting {whom} to start` | The maintainer's definition (Q10d): "Mirror heys have one couple splitting another to start, almost always along the set. We could probably go with always along the set for now and adjust later if we need to." So it has no `where`, and is always along the set. `who` is the couple that splits and `whom` the couple split. The parameters, and the alias "Grimstock hey", are this ADR's. |
| `grand_chain` | `who`, `whom`, `changes`, `hand` | `[{who} dance] {changes} changes of a grand chain[, {whom} pull by {hand} to start]` | A movement of its own, distinct from rights and lefts (Q5). *The American Husband* names grand chain, "[robins'] chain" and rights and lefts as distinct figures within one dance. Evidence: 2 captions in 2 dances, both counted in changes ("six changes of a grand chain", "three changes of a grand chain"), and one states a hand. |

### 7.5 Crossing, passing and travelling

| Movement | Parameters | Draft display | Notes |
| --- | --- | --- | --- |
| `cross` | `who`, `shoulder`, `where`, `endFacing` | `{who} cross [diagonally] passing {shoulder} shoulder [{where}] [and face {endFacing}]` | Roughly the union of contra *pass through* and *pass by*. `endFacing` was added on acceptance (Q13d). "Change places" is a separate movement (Q6). Evidence: 10 captions in 7 dances ("[Robins] cross", "Partners cross", "cross in middle left shoulder"). One gives an ending facing ("cross with partner and face right"). |
| `right_left_through` | `who`, `whom`, `where`, `withHands` | `[{who} dance a] right and left through [{where}], {with \| without} hands, {others} courtesy turning {whom}` | In a three-couple set, the choreography says which four dancers take part, usually as two couples, and `who` names them, such as `["ones","twos"]` (the maintainer's answer, §9.1). That `{others}` and `{whom}` come from those four dancers, never from the third couple, is this ADR's reading. |
| `fall_back` | `who`, `whom`, `where`, `distance` | `[{who}] fall back [with {whom}] [{where}] [a {distance}]` | An unstated `where` is `unspecified`, and is read as across, which is not shown. That wording is this ADR's: it keeps the reading of across from storing a value the source didn't state (§5.3). An unstated `who` is `unspecified` (§5.2). `whom` and `distance` were added on acceptance (Q13d). Evidence: 4 captions in 4 dances, all "fall back with neighbor", one "a double". "Fall back setting" is a `modifier`: `fall_back` as the core, `set` as the modifier (§6.4). |
| `forward_and_back` | `who`, `where`, `formation`, `distance`, `goBack` | `[{who}] [{formation}] {where} [a {distance}] [and back]` | Aliases: "up a double", "down a double" (`distance = double`), "forward and back", "lines forward and back". `where` is `up`, `down`, `forward`, `rightDiagonal` or `leftDiagonal`. A diagonal is danced "forward on the right diagonal" (ECD taxonomy v2, #2968): the shared direction vocabulary's strings, added to this `choice` param, and worded by the display in this movement's own template (canonical text reads "partners forward on the right diagonal a double and back"). A diagonal that names no side ("on the diagonal", "diagonally") is not read: the line stays source text, so no side is guessed, as The Caller's Box adapter keeps an unsided diagonal. "Advance and retire" is a forward and back in the phrasings a forward and back takes. `distance` is `double` or `single` (Q10a). When the source gives no distance, `double` is stored, and the editor suggests it when someone enters the line by hand. That is the maintainer's decision (§9.1), and the one exception to R2, so `distance` never stores `unspecified`. The stored distance is always shown, so "Lines of three forward and back" reads "lines of three forward and back, a double". That display rule is this ADR's. `goBack` records "and back": the return is the same movement reversed, with nothing of its own to state, so it is a flag rather than a second step (§5.4), and it replaces `destination = place` (§6.4). A bare "Forward" is `goBack = no`. `formation` names the grouping ("lines of three"). "Line" is not a movement: it is this `formation` (Q10c). A bend of the line is a `modifier` with `bend_line` (§7.5). Contra's nearest move, also `forward_and_back` since contra taxonomy v39, has `formation` and `goBack` (Appendix A). Evidence: 6 captions in 4 dances ("Up a double, and back", "Down a double, and back", "All up a double, and back", "Lines of three forward and back", "Line of four up a double and back, bending the line", "Forward"). |
| `back_to_back` | `who`, `shoulder`, `travel`, `where` | `{who} {shoulder}-shoulder back-to-back [{where}] {travel}` | Like contra dosido, but always named by shoulder, plus `where` (across/along). Evidence: 3 captions, none stating a shoulder. `shoulder` may also be `mirror` (ECD taxonomy v2, §9.7), shown "mirror back-to-back", as contra's do-si-do takes it. |
| `siding` | `who`, `shoulder`, `where`, `style` | `{who} {shoulder}-shoulder [{style}] siding [{where}]` | The parameters of `back_to_back` except `travel`, plus `style` (`straight` or `swirly`, Q13a). "Sharp siding" is an alias for `style = swirly` (the maintainer's ruling of 22 December 2026, §9.7) and "Playford siding" for `style = straight` (the implementer's call, §9.7). Until then this ADR paired them the other way round, its own understanding when Q13a was put to the maintainer. An unstated style is `unspecified`. Captioned "Left Siding" (*Alexander's Birth Day*), and "Right/Left shoulder siding" in later passes of the *Double Jubilee* video. `shoulder` may also be `mirror` (ECD taxonomy v2, §9.7), shown "mirror siding". |
| `pass_through` | `who`, `where`, `shoulder` | `[{who}] pass through {shoulder} shoulders {where}` | |
| `promenade` | `who`, `where`, `direction`, `fraction`, `places`, `singleFile` | `{who} [single file] promenade {fraction \| N places} {direction} {where}` | `fraction` when in couples, `places` when single file. Evidence: "promenade half round the minor set", "promenade across the set back to original places". The second is `destination = originalPlaces` (§6.4). |
| `poussette` | `who`, `whom`, `fraction`, `direction`, `style`, `switchPush` | *as contra*, adding "first" after the pushers when `switchPush` is set | An unstated extent or rotation stays `unspecified`. Contra's half, clockwise is not assumed (§5.3, Q8). `who` names the dancers who push, or push first. `switchPush` is a yes/no flag: the pushers change partway through, as in a source's "... push first" (Q8). The flag's name is this ADR's. Storage is role-neutral, and gendered role terms are never offered (§4, §9.1). Evidence: 3 captions in 2 dances, all half, all naming who pushes, none stating a rotation. Heywood's *The Parson's Cap* is the one source we know that states both extent and rotation (half, counter-clockwise). `style` is `push` or `draw` ("[robins] draw partners halfway"), added from a caller's notes (§9.3). A draw on its own ("1s draw 2s") also reads as this movement with `style = draw`, the drawn as `whom`; that filing is tentative and may change (the maintainer, 13 December 2026, [#2967](https://github.com/ibanner56/CallersCompendium/issues/2967)). `who` names the dancers who push or draw, and an unstated style reads as push, which is what Q8 has `who` name. |
| `arch` | `who` | `{who} arch` | "Arch and dive through" is not defined. |
| `rollaway` | `who`, `whom`, `where`, `halfSashay` | `{who} roll away {whom} {where} [with a half sashay]` | Contra's ID is `roll_away`. `halfSashay` is a yes/no *style*, not "half a rollaway". |
| `change_places` | `who`, `whom`, `hand`, `where` | `{who} change places [with {whom}] [{hand}]` | A movement of its own, distinct from `cross` (Q6). `hand` is `right`, `left`, `none` ("without hands") or `unspecified`. A link danced on its own is a `modifier` with `change_places` as the core and `turn_single` as the modifier (§5.4). Evidence: "change" is a standalone figure in 4 captions in 3 dances ("Change with partner (all home)", "[Robin 1]+[Lark 2] change", "[Larks] change"). None of those dances also uses "cross". |
| `pull_by` | `who`, `whom`, `hand`, `where` | `{who} [{hand} hand] pull by [{whom}] [{where}]` | Added from a caller's notes (§9.3): "Partner R hand pull by" occurs 10 times. Contra's `pull_by` is a model, but the ECD movement is defined independently (§5.1). The parameters are this ADR's. |
| `contra_corners` | `who` | `{who} contra corners` | Its own movement, by the maintainer's answer (§9.3), rather than a titled container of the turns it is made of. `who` names the dancers who turn their corners, usually the 1s. The parameters are this ADR's. Evidence: 3 uses in a caller's notes ("Contra corners: 1s R hand, turn first corners L hand"). |
| `lead` | `who`, `where`, `whom`, `destination` | `{who} lead {where} [through {whom}] [to {destination}]` | Defined on acceptance (Q7). `where` covers "up", "down", "out", "to the middle" and "back". `whom` is the route ("lead through 2s"). Evidence (counted together with cast, because the two often share a caption): 16 captions in 11 dances. They consistently state who, where and a destination ("to progressed place", "home", "to 2nd place", "to the ends of a line of four"). |
| `cast` | `who`, `direction`, `places`, `whom`, `destination` (with `destinationOf` and `destinationText` since v2, §6.4) | `{who} cast {back \| back {direction} \| {direction}} [{places}] [around {whom}] [to {destination}]` | Defined on acceptance (Q7), and given the parameters of contra's `cast` (contra taxonomy v40, #770) by the maintainer's decision of 19 November 2026 (§9.4). `direction` is `left`, `right`, `up`, `down` or `unspecified`. `left` and `right` are the shoulder the dancer turns over, not a side of the set: a cast clockwise is over the right shoulder, counterclockwise over the left. An unstated direction reads "cast back"; `left` and `right` read "cast back left" and "cast back right", always, even when the shoulder is the one a role usually turns over; `up` and `down` read "cast up" and "cast down". No shoulder is assumed from the dancers' role (§9.4). `places` counts places moved ("cast down one place" is `down` with `places = 1`). "Cast off" is `down` with `places = 1` unless a number is stated, and "cast off" stays a name it can be found by. "Cast around 2s" is `whom`. `destination` also takes `top` and `bottom` ("cast down to bottom"), which no other ECD movement takes. "Long corners cast" is `who = longCorners`. A cast while another group leads is a `meanwhile` only when the source says so with "as" or "while". Actions joined only by a comma are separate figures in order (§5.6, Q7). Evidence: the same captions as `lead`. One couple casting while another leads occurs in 9 captions in 7 dances: five join the two with "as", four with a comma. |
| `galop` | `who`, `where`, `goBack` | `{who} galop {where} [and back]` | A movement, not a travelling style (Q10b, the maintainer's answer). The parameters are this ADR's. |
| `spiral` | `who`, `inOut`, `direction`, `travel` | `{who} spiral [{inOut}] [{direction}] [{travel}]` | The set travelling single file round a ring while winding in towards the centre (`inOut = in`) or out of it (`out`). `direction` is `clockwise` or `counterclockwise`, and `travel` is how far round, in turns. Each is `unspecified` when the source leaves it out, and is then not shown. The maintainer ruled on 11 December 2026 that it be added with those three (§9.7), and on 12 December approved the proposed names and values. The display follows the proposal in this ADR's notation, and the default of 8 beats, as for `orbit`, is the implementer's. A spiral is danced by the set, so like a circle it never takes an earlier step's subject in the line reader. A fall back after a spiral is a `fall_back` of its own, in order. Added in ECD taxonomy v2 ([#2874](https://github.com/ibanner56/CallersCompendium/issues/2874)). |
| `chevron` | `who`, `shoulder`, `whom`, `castShoulder` | `chevron: {who} cross passing {shoulder} shoulder and back into {whom}'s places, as {whom} cast over the {castShoulder} shoulder into {who}'s places` | The maintainer's definition (Q10d), from FODA2 in the Compendium Analect archive: "One pair of dancers crosses passing by a specified shoulder, then backs up into the other pair's place while that pair casts over their left or right shoulder into the crossing pair's place." `who` is the crossing pair, `whom` the casting pair, and `castShoulder` the casting pair's shoulder. The parameter names are this ADR's. "Pothooks" is an alias. The draft wrote "Chevron/Pothooks", and the maintainer's answer was that it is "probably" another name for chevron (§9.1), so it can be split out if testers show otherwise. Whether it is a separate figure is now an open question (§9.8). |
| `face` | `who`, `endFacing` | `{who} face {endFacing}` | A facing step of its own: "all face up", "turn to face partner" (§9.7). Its `endFacing` starts at `up` in the editor. It counts 2 beats by default: the maintainer's ruling of 13 December 2026, which may change to 0 beats in light of user feedback. Added in ECD taxonomy v2 ([#2861](https://github.com/ibanner56/CallersCompendium/issues/2861)). |
| `bend_line` | `who` | `bending the line` | The modifier in a `modifier` container, as in "up a double and back, *bending the line*" (Q10c). It is not used as a line on its own. |

### 7.6 Movements that were open

The draft left nine movements open. Acceptance settled them all (§9):

- `lead`, `cast`, `change_places`, `galop` and `bend_line` are in §7.5;
- `grand_chain` is in §7.4, and `hey` became `hey_for_three`,
  `hey_for_four` and `tandem_reel` there, beside the new `mirror_hey` (Q4,
  Q10d);
- `set_and_link` is in §7.1;
- `line` is not a movement. It is the `formation` of `forward_and_back`
  (Q10c).

`chevron` (§7.5) was added on acceptance (Q10d).

## 8. Worked examples

These encodings illustrate the rules, updated for the accepted grammar.
They were written for this proposal and have not been reviewed as
transcriptions. Please correct them freely.
Bar ranges are shown in brackets; they are derived from the order and
length of the lines, not stored (§5.5).

### 8.1 *The Farmer's Joy* (Joseph Pimentel, 2012), A1 and B2

```text
A1  (1-4) 1st corners set forward and turn single back to place
    (5-8) 1st corners two hand turn
B2  (1-4) Right hands across...
    (5-8) ...and back by the left
```

Proposed storage:

```text
A1 [1-4]  sequence
            set          who=["firstCorners"]  where=forward  direction=unspecified
            turn_single  who=["firstCorners"]  shoulder=unspecified  destination=place
   [5-8]  two_hand_turn  who=["firstCorners"]  direction=unspecified  travel=unspecified
B2 [1-8]  sequence
     [1-4]  star  who=["unspecified"]  hand=right  places=unspecified
     [5-8]  star  who=["unspecified"]  hand=left   places=unspecified  destination=place
```

Displayed (default dialect):

```text
A1  first corners set forward and turn single back to place
    first corners two-hand turn
B2  right hands across and back by the left
```

Points to notice:

- **A1 is one sequence** because the source writes it as one clause, "set
  forward and turn single back to place" (§5.4).
- **B2 is one sequence** because its second star returns to where the first
  began ("and back"), which §5.4 requires. B2 is one 8-bar phrase. The
  source splits the sentence across its two 4-bar halves with an ellipsis,
  and gives each half its bars, so each star keeps its 4 bars. A sequence can hold a single span instead (§5.5),
  but here that would lose bars the source states (R2).
- **"And back" is kept.** The second star carries `destination = place`:
  dancers end where the line began, which is where the first star started
  (§6.4). The display turns it back into "and back by the left". Stating the
  return doesn't copy the first star's places, which stay `unspecified`. Search still finds both stars, alone or as "star right then
  star left".
- **Unspecified values.** The source gives no side for the set, shoulder for
  the turn single, or rotation or amount for the two-hand turn, so all are
  `unspecified`.
- **Two-hand turn.** It is a `two_hand_turn` (§7.2, Q12).
- **No subject on the stars.** The source names no dancers, so `who` is
  `["unspecified"]`, and the display shows no subject (§5.2).
- **Set forward** is a `set` with `where = forward` (§7.1).
- **Lead and cast.** B1 of this dance ("1s lead down, wheel around, cross up
  and cast down, **as** 2s lead up") uses `lead` and `cast` (§7.5), and,
  since ECD taxonomy v2, `turn_as_couples` for its "wheel around" (§7.2).
  Its "as" makes it a `meanwhile`. One side is a run of four actions, so it
  would be a `sequence` inside the `meanwhile`.

### 8.2 *The American Husband*, A2 (three couples)

```text
(1-4) 1s+2s face neighbors (diagonally) two changes of rights and lefts
(5-8) 2s+3s face neighbors (up and down) two changes of rights and lefts
```

```text
rights_and_lefts  who=["ones","twos"]   whom=neighbors  changes=2  where=diagonally  hand=unspecified
rights_and_lefts  who=["twos","threes"] whom=neighbors  changes=2  where=along       hand=unspecified
```

This shows why `who` must be a list.

### 8.3 *Alexander's Birth Day* (Gary Roodman, 2003), poussette

```text
With neighbor, half poussette, [robins] push
```

```text
poussette  who=["role2s"]  whom=neighbors  fraction=half  direction=unspecified
```

"[Robins] push" names the second role, so it becomes `who = role2s` in
role-neutral storage. It displays as "robins", "follows", or a positional
term according to the caller's chosen dialect. The rotation is not stated,
so it is `unspecified`.

### 8.4 *Midwinter Maggot* (Gary Roodman, 2012), B bars 1–8

```text
(1-2) Single file circle clockwise half
(3-4) Turn single left
(5-6) Single file circle counter-clockwise half (all home)
(7-8) Turn single right
```

```text
[1-2]  circle       who=["unspecified"]  singleFile=true  direction=clockwise         places=2
[3-4]  turn_single  who=["unspecified"]  shoulder=left
[5-6]  circle       who=["unspecified"]  singleFile=true  direction=counterclockwise  places=2  destination=originalPlaces
[7-8]  turn_single  who=["unspecified"]  shoulder=right
```

Points to notice:

- **`circle` extent.** "Half" becomes `places=2`. *Midwinter Maggot* is a
  duple minor, so the ring has four dancers, and half of it is two places
  (§7.3).
- **"All home"** is `destination = originalPlaces`: where the dancers stood
  at the start of this time through (§6.4). It is shown at the end of the
  line (", to original places"), so the circle's display doesn't drop it.
- **Four lines.** The source gives each action its own bars, so they stay
  adjacent lines rather than a sequence (§5.4).
- **`turn_single` side.** "Turn single left" is stored as `shoulder=left`,
  though the source says "left", not "left shoulder" (Q13c).
- **`who`.** No line names its dancers, so each stores `["unspecified"]`
  (§5.2).

## 9. Answers to the open questions

The draft put sixteen questions to reviewers. On 19 November 2026 the
maintainer answered all of them on a decision sheet, choosing among options
that this ADR's author had drafted, each with a recommendation. The answer
to each question is recorded below. Where the maintainer chose something
other than the recommendation, it says so. The maintainer's notes are quoted
as written, except where a paraphrase is marked. Outside reviewers can still challenge any answer after testing
the implementation (§11).

§9.6 and §9.8 are the exceptions: questions raised after acceptance
and not yet answered. §9.5 and §9.9 were two more, answered on 26 and
22 December 2026. §9.7 records rulings made after acceptance, each with the
issue that tracks it.

**Q1. Who dances, when the source doesn't say?** On acceptance the
maintainer chose `["everyone"]`, not `["unspecified"]`, which was the
recommendation. Afterwards the maintainer reversed that answer, to keep R2
without an exception for `who` (§9.1, point 5): an unstated `who` is stored
as `["unspecified"]`, and the editor only suggests `everyone` (§5.2).
A follow-up (Q1b) settled that `everyone` can't be combined with another
selector: the editor refuses it, and an importer keeps such a line as
source text.

**Q2. Positional versus role calling.** Storage stays role-neutral, with
`role1` and `role2`. Positional wording comes later through the dialect
(§10). Corners (a lasting relationship) and diagonals (whoever is there now)
stay distinct. The maintainer's note added two selectors: "Also include
leftFile and rightFile (similar to your wall/music sides but more
explicit)". What they name was answered later (§6.2, §9.1).

**Q3. Stated destinations and ending states.** This was answered in the 18
November revision. The §6.4 list ships as it is, and values are added as
testers find gaps.

**Q4. Heys and reels.** Heys are separate movements, not one `hey` with a
dancer count: `hey_for_three`, `hey_for_four` and `tandem_reel` (§7.4). The
recommendation was one movement. The parameters of each, and how heys at the
same time are stored, are this ADR's.

**Q5. Grand chain, chain and rights and lefts.** `grand_chain` is a movement
of its own, distinct from `rights_and_lefts` (§7.4).

**Q6. Cross versus change places.** `change_places` is a movement of its
own, distinct from `cross` (§7.5).

**Q7. Lead and cast.** Both are defined now, with the parameters the
recommendation listed (§7.5). Two actions joined only by a comma are two
figures in order (§5.6).

**Q8. Poussette.** An unstated extent and rotation stay `unspecified`. `who`
names the dancers who push, and a flag records that the pushers change
partway through. This ADR names it `switchPush` (§7.5). The maintainer's
note, in paraphrase: gendered role words are not used. A later answer
extended that to every display choice (§9.1, point 7).

**Q9. Set and link.** "Other", with the note: "Set and link is an everyone
figure, maybe it cares about which way you're facing? It's not a matter of
who sets and who links though - everyone does both." Later answers removed
its `who` and the `tandem` flag this ADR had given it (§9.1, point 4).
Recording no facing is this ADR's proposal.

**Q10. Other open movements.**

- *Forward and back:* `distance` was `double`, `single` or `unspecified`.
  The note: "But double is the default, idk if I've ever seen "up a single"
  but that doesn't mean it's not something that exists." A later answer
  settled that a double is stored when the source gives no distance, and
  suggested in the editor (§9.1, point 3).
- *Galop* is a movement, not a travelling style (§7.5). The recommendation
  was a style.
- *Line* is the `formation` parameter only. *Bend the line* is a movement
  used as a modifier (§7.5).
- *Waves, chevrons and mirror heys* are defined now, not deferred, which was
  the recommendation. The note:

  > chevron was defined in FODA2, the archive just merged to Analect. One
  > pair of dancers crosses passing by a specified shoulder, then backs up
  > into the other pair's place while that pair casts over their left or
  > right shoulder into the crossing pair's place.
  >
  > Mirror heys have one couple splitting another to start, almost always
  > along the set. We could probably go with always along the set for now
  > and adjust later if we need to.
  >
  > I really have no idea what a tidal wave is, but long and short waves you
  > can infer from contra.

  So `chevron` and `mirror_hey` are defined (§7.4, §7.5), and long and short
  waves follow contra (§7.3). Keeping tidal waves out of scope (§10) is this
  ADR's reading of the note. The draft wrote "Chevron/Pothooks". Pothooks
  is recorded as an alias of chevron (§9.1, point 8). That is now an open
  question (§9.8).
- *Single-file promenade and single-file circle* stay distinct.

**Q11. Aliases that must not merge.** These stay distinct until testers
show that two are the same: Jersey and Nevada twirl, Gay Gordons and
Varsouvienne hold, box circulate, "matchboxes", and chassé, slide, sashay and
slice. Box the gnat and swat the flea were already separate (§7.2). The
draft also asked what Heywood's "Back to back for four" means. That was not
on the decision sheet. Asked later, the maintainer didn't know either, so it
is not supported (§9.1, point 9; §10).

**Q12. What's missing?** Hand, two-hand and arm turns are split back into
three movements: `hand_turn`, `two_hand_turn` and `arm_turn` (§4, §7.2). The
recommendation was to keep the merge. No missing figures were named.

**Q13. Specific value questions.**

- *Siding:* `straight` and `swirly`, with "Sharp siding" and "Playford
  siding" as aliases (§7.5).
- *Star extent:* `places` only, with no turn amount (§7.3). The
  recommendation was to add one.
- *Turn single side:* `shoulder`, not `direction` (§7.2). The
  recommendation was `direction`.
- *New parameters:* `endFacing` on `hand_turn` and `cross`, and `whom` and
  `distance` on `fall_back` (§7.2, §7.5). When the question was asked,
  `hand_turn` still covered all three turns, so this ADR gives `endFacing`
  to `two_hand_turn` and `arm_turn` too.
- *Star grip:* "Other", with the note: "Pretty sure ECD only uses
  hands-across, so don't specify a grip for now and we'll add one if we
  need to later." The star has no grip parameter (§7.3).
- *Two-hand turn direction:* clockwise and counter-clockwise, with
  "anticlockwise" as a dialect spelling (§7.2).

**Q14. Selectors.** `ends` and `middles` are added. Phrases that depend on
the previous figure stay as source text (§6.2). The maintainer's note, in
paraphrase: such relationships are called same-role or opposite-role, and
this document should use only those terms. Single-dancer tokens stop at the
fourth couple for now.

**Q15. Extents defined by a goal.** The movement is structured, and the
wording is kept as a note on it (R2).

**Q16. Half bars.** Half bars are allowed only where half a bar is a whole
number of beats. The editor refuses them in triple time, and a note can
carry finer timing (§5.5).

### 9.1 Points answered after acceptance

Acceptance left these points open. They came out of the answers, or were
never put as questions. The maintainer answered them all on 19 November
2026, and each answer below quotes the maintainer's words. Where this
document still had to make a call to apply an answer, it says so.

1. **Dialects across forms.** The answer to S1 (§12) asked for "separate
   dialects per-form", while the answer to S3 chose one dialect with role
   terms overridden per form. Answer: "Each dance form gets the full
   dialect experience that contra has today." Each form has its own
   dialect, with the spelling, role and dancer terms, per-movement
   wordings, discouraged terms and presets that
   [dialect.md](../design/dialect.md) describes for contra. This
   document reads that as replacing the design chosen in S3.
2. **Formations.** Do the proper/improper checkbox and the new shapes from
   F2 (§12) change contra's shapes too, or only how ECD dances are stored?
   Answer: "ECD only, ECD does not have becket or Sicilian circles."
   Contra's shapes, such as `dupleImproper` and `becketCw`, don't change,
   and the ECD shapes have no Becket or Sicilian circle. A later answer
   added a Sicilian circle to ECD (§9.2, point 5). The point also
   noted that the numbered places the editor offers (§6.4) were not defined
   for circle and square sets. The answer doesn't address that, so this
   document offered none for those sets until testers show a need. (Never
   built: every formation offers them. See the 22 December 2026 amendment in
   §6.4.)
3. **"Double is the default"** (Q10a). Is "a double" stored when the source
   doesn't say, or only suggested when someone enters a dance by hand?
   Answer: "Double should be used when unspecified and suggested when
   entering one." Asked to confirm that "used" means stored, as R2's one
   exception, the maintainer chose "Yes, store a double". So
   `forward_and_back` stores `distance = double` when the source gives
   none, and the editor suggests it (§7.5). It is the one exception to R2
   and §5.3.
4. **Set and link** (Q9). Does it take `who`, a `tandem` flag, or which way
   dancers face? Answer: "Everyone does it at once." It takes no `who`
   (§7.1). A follow-up answer removed the `tandem` flag: "You don't need
   an in-tandem flag, everyone does the thing all the time. If that
   changes, we'll make the update." The answers don't address facing, and
   this document records none.
5. **R2 and Q1.** R2 says that what the source leaves out is stored as
   `unspecified`, while the answer to Q1 stored an unstated `who` as
   `everyone`. Four options were put: reword R2 to name the exception;
   leave R2 with the exception as a separate sentence; keep R2 strict and
   reverse Q1; or reword R2 and also record when a source literally said
   "all". Answer: "C", the option worded "Keep R2 strict and reverse your
   earlier answer: store "unspecified" and only suggest "everyone."" An
   unstated `who` is stored as `["unspecified"]`, and the editor only
   suggests `everyone` (§5.2, §5.3). "All set and turn single" and "set and
   turn single" are now stored differently.
6. **`leftFile` and `rightFile`** (Q2). What does each name, and left and
   right as seen facing which way? Answer: "the left-hand line and the
   right-hand line from the perspective of the caller facing down the
   hall" (§6.2).
7. **Gendered role terms** (Q8). Does the Q8 note also rule out gendered
   role terms as a choice for display? Answer: "Don't. show. gendered.
   role. terms. They're discouraged, explicitly." They are not in stored
   data, not in the app's preset dialects or as a choice it offers, and not
   in this document (§3, §4). A caller's own dialect is the caller's: on
   27 November 2026 the maintainer ruled, "If the user explicitly adds a
   gendered dialect, that's their prerogative, unfortunately, and we should
   not force them to a gender-free dialect without their permission. That
   does not mean ask for their permission, either - that just means don't
   overwrite a user's dialect." So a custom dialect, for any form, takes the
   words its caller types, gendered ones included, and shows them as
   written, with no prompt or warning; one already stored is never rewritten
   or renamed when it is read ([dialect.md](../design/dialect.md)). This
   replaces an implementer's reading, recorded here earlier, that a custom
   dialect refuses gendered role terms and that one saved earlier is
   repaired on read. Still open: with
   **Auto-convert all discouraged terms** turned off, a discouraged term in
   free text is shown as typed.
8. **Pothooks** (Q10d). Is it another name for chevron, or a separate
   figure? Answer: "yeah probably". It is an alias of `chevron` (§7.5),
   and can be split out if testers show it is a different figure. On
   11 December 2026 the maintainer reopened this (§9.8).
9. **Heywood's "Back to back for four"** (the draft's Q11). What does it
   mean? Answer: "no clue". It is not supported, and a line that uses it
   stays source text (§10).
10. **The new-dance form setting** (S2). Is it kept per device or synced?
    Answer: "sync". It syncs across the caller's devices (§12). The
    glossary still opens on the form it gives (S6).
11. **Two review points the draft marked but never asked as questions.**
    - Is "set forward" a `where` of `set`, or a different figure (§7.1)?
      Answer: "kind of the opposite of "fall back setting", but forward
      instead of backward". This document records it as `set` with
      `where = forward`. The answer's analogy points to a `modifier` like
      "fall back setting", with a forward movement as its core; §7.1 gives
      this document's reason for departing from it.
    - In `right_left_through`, "the others" in a three-couple selection is
      not always a single pair (§7.5). Answer: "The choreography should
      specify which four dancers participate, usually in terms of which two
      couples participte [sic]". `who` names those four dancers, usually as two
      couples.

### 9.2 Points answered during implementation

The maintainer answered these on 19 November 2026, while the dance record
was being built (workstream W3). Each was put with options and a
recommendation; the answer is quoted.

1. **How ECD shapes are stored.** (a) As new values of the formation shape
   the app already stores, with a list per form, `tripleMinor` shared with
   contra; or (b) a separate ECD shape field beside a shape older versions
   understand. Answer: "1a". The cost accepted with (a): a device on an
   older version skips a synced dance with a new shape until it is updated.
2. **The proper/improper checkbox.** Stored as a yes/no "improper" on the
   formation, with "Other, with a description" kept in the ECD list.
   Answer: "agreed, yes/no flag where proper is the default".
3. **ECD dances already stored with contra shapes.** Not rewritten when the
   app updates; the opt-in migration of F5 also maps their shapes. Answer:
   "yeah use the tag-driven migration".
4. **Meter and key.** Free text, empty when not given (F3). The maintainer
   added: "Meter and key need to be searchable."
5. **Sicilian circle in ECD.** One caller's dances include "Sicilian circle
   (Hands 4 in a circle) or LDM". Options: (a) offer Sicilian circle in the
   ECD list; (b) keep it out. Answer: "a". This reverses the "no Sicilian
   circle" part of §9.1, point 2; ECD still has no Becket.
6. **Sets not called longways.** The same caller writes "2 couple set",
   "3 couple set" and "4 couple set". Options: (a) add a two-couple set
   shape, and treat three- and four-couple sets as three- and four-couple
   longways, with the description for anything unusual; (b) no new shape;
   (c) separate three- and four-couple set shapes. Answer: "a".
7. **Original and interpreted credits.** Many ECD dances credit an original
   source and year and a later interpreter, for example "Walsh, 1731, Pat
   Shaw version". Answer: "Many ECD dances have a primary author and
   publication year AND a secondary author who interpreted the dance from
   the original publication in a later year. We'll want to make it easy to
   enter all four values for ECD." The follow-up put this proposal: keep
   the author list and the Composed date for the original author and
   publication year; add "Interpreted by", an ordered list from the same
   people list as authors, and "Interpreted in", a year or a fuller date
   like Composed; store both for every form and show them up front for ECD;
   ship them as a second change inside the same unreleased database
   version. Answer: "Go with your recommendation." They are stored as
   `Dance.interpreterIds` and `Dance.interpretedOn` (storage.md, v42). The
   dance editor shows them, with the Composed date, beside the authors for
   an English dance, and in More details for other forms. On 22 November
   2026 the maintainer added: "ECD composed/interpreted is a year. No one
   needs month/day granularity. If possible, have author + year share a
   line, as well as interpreted + year." So for an English dance the editor
   takes both dates as a year, each beside its names where the screen has
   room. The stored type is unchanged (a year is a partial date), and a
   month and day already stored stay until the year is edited.
8. **Named phrases** (20 November 2026). ECD music is not always the
   standard A1 A2 B1 B2: the maintainer's cards give bars per phrase and
   say whether a phrase repeats ("A=4, B=4, C=8", or "A=4, B=8" with an A1,
   an A2 and a single B). Asked: "Callers will want to enter bars per phrase
   and name their phrases themselves. … For now we need to support A, B,
   and C." Follow-up answers: a repeat comes straight after its phrase
   (A1 A2, never A1 B A2); named phrases are for English dances only; an
   import takes beats per bar from the meter. Storage (decision card):
   option A, the names in the existing phrase structure text, each
   component prefixed by its name (`A:2*4*2 + B:1*8*2`); rejected, a
   separate field that could disagree with the numbers. A phrase played
   once is labeled by its name alone (`B`), one played twice `A1` and
   `A2`; a structure with no names keeps §5.5's paired labels.
   **Older builds** (decision card, 20 November 2026). A build from before
   named phrases can't parse `A:`: it skips such a dance when it syncs or
   restores an archive. Asked whether to gate it; answer: "Accept it, like
   the new shapes" (point 1's cost), so nothing gates it (no sync
   capability, no archive version, no published-collection capability).
   Rejected: a sync capability that holds such dances back until every
   attached device can read them.
   **Phrases in different meters** (#2303, 22 November 2026). The structure
   text already gives each component its own beats per bar, so a tune that
   changes meter (`A:2*4*3 + B:1*8*2`) needs no new syntax and no format
   change: an older build reads it as it reads any named structure. The
   maintainer rejected a written meter per phrase (`A[3/4]:`), which would have
   changed the stored text and needed its own ruling for older builds. Each
   named phrase's row sets its beats to the bar, the figures count in bars
   phrase by phrase (§5.5), and the Meter field stays free text. A Meter that
   states one meter sets every phrase's beats only when it now states other
   beats to the bar than before (the author's recommendation, which the
   maintainer accepted), and a Meter that names two meters sets none. On
   23 November 2026, shown that typing a Meter a character at a time ("3",
   then "3/", then "3/4 and 6/8") would still flatten a structure that
   differs, the maintainer ruled that a Meter never rewrites phrases that
   differ in beats to the bar, and that Name phrases keeps such a
   structure's own beats. Rejected: rewriting whenever the stated beats
   change, with no exception for a structure that differs.
9. **Other titles and the Barnes reference** (22 November 2026). After a
   comparison with another ECD collection, the maintainer answered:
   "Alternate titles would be useful generally", and asked for "a
   free-text field tracking the book and page number for each dance (in
   one field)" for where a dance's tune is printed in the Barnes books
   ("BIII p. 92" is book III, page 92; "NiB" is Not in Barnes). They are
   `dances.alternate_titles` (plain text, one title per line), for every
   dance form, and `dances.barnes_reference` (free text), for ECD only,
   joining the unreleased v42 schema and archive v8. Asked on 23 November
   2026, the maintainer kept one title per line rather than a JSON list (so
   a stored value can never fail to decode), and the limits: at most 20
   other titles of 512 characters each and 100 characters of Barnes
   reference, held by every dance (the editor stops at them, so a synced or
   restored copy never differs from the one saved). Asked whether the
   Barnes reference was for every form, the answer was "ECD only": the
   `Dance` constructor clears it for any other form
   (`formHasBarnesReference`), as it clears the improper flag (point 2), so
   a dance moved off ECD loses it when saved. Asked whether it should
   instead be kept hidden in case the dance moves back, the answer was
   "Clear it" (23 November 2026). Also kept: an import that links over an
   existing dance keeps its other titles and Barnes reference when the
   record carries none (the record's form still applies). Implementer's
   calls, not yet ratified: a fresh-attach sync merge unions other titles and takes
   the latest copy's Barnes reference (since refined by the maintainer: only
   from a copy that can speak for it, sync-spec §6.7 "Which copy speaks for
   them", 2026-11-27); the choreography fingerprint
   ignores both, so a build from before them agrees on duplicates; the
   Title search scope reads other titles and All fields reads both. Also
   answered: a 4/4 bar keeps counting four beats, and an
   import from that collection waits for the ECDDB import.
10. **Tempo** (#2969, 13 December 2026). The maintainer decided that an
   English dance, and only an English dance, has a tempo: `dances.tempo`, a
   whole number of beats per minute from 30 to 300, `NULL` when not stated,
   joining schema v43 and archive v9. The range is the Perform metronome's
   (`kMinDanceTempo`, `kMaxDanceTempo`, pinned equal to
   `TapTempoMetronome.minBpm` and `maxBpm`), and the metronome itself is left
   alone: a dance's tempo does not start it. The `Dance` constructor reads a
   value out of range, or on another form, as not stated, as it clears the
   Barnes reference (point 9). Dance Organiser's `Tempo` column and a Caller's
   Companion user field labelled "Tempo" fill it when they hold a whole
   number in range; otherwise the value goes where it went before (Dance
   Organiser's calling notes, a CC custom field), so no import loses it
   ([imports.md](../design/imports.md)). Search has a Tempo range filter
   ([search.md](../design/search.md), "One-tap facet: Tempo"). Claude's
   calls while implementing it, not the maintainer's: a re-import does not
   fill an empty tempo from the incoming dance, and a fresh-attach sync
   merge takes the tempo of the most recent copy of the merged dance's form
   that holds one (sync-spec §6.7).
11. **A stated beats per bar** (#2970, 13 December 2026). An English dance,
   and only an English dance, can state how many beats a bar it is counted
   in: `dances.beats_per_bar`, a whole number from 1 to 12
   (`ecdMaxBeatsPerBar`), `NULL` when not stated, joining schema v43 and
   archive v9 while both were unreleased. Who decided what is set out in
   "What changed when a stated beats per bar was added" in Appendix C: the storage is
   the maintainer's choice, option (b), and the only part ruled on; the order
   (count, meter, phrase structure), the inputs and the display are the
   agent's proposal, which the maintainer has not ruled on. Point 9's answer
   that a 4/4 bar counts four beats still holds for a dance that states no
   count. The `Dance` constructor reads a count out of range, or on another
   form, as not stated, as it clears the tempo (point 10). Where the phrases
   differ in beats per bar they count phrase by phrase, so a count has no
   effect there and is not shown. The editor's **Counted in** field sits
   beside Meter; setting, changing or clearing it sets the phrases' beats per
   bar and keeps each figure's length in bars, as a Meter edit does
   (pre-release audit finding A2-02), in one undo step with the same notice.
   Where the meter states another count, or none, the dance's tune details
   read "Counted in 2" after the meter. A CSV **Beats per bar** column fills
   it, counts the row's bars by it and sets the row's phrase structure to it.
   The agent's calls while implementing it, not the maintainer's: a
   fresh-attach sync merge takes it as the tempo is taken (sync-spec §6.7);
   an English re-import takes the incoming phrase structure and count
   together, only onto a dance with the standard structure that states no
   count, and otherwise keeps both of the dance's own; a linked import takes
   the source's count and does not keep the linked-over dance's, since it
   takes the source's phrase structure, though it keeps the linked-over meter
   where the source states none; no Dance Organiser or Caller's Companion
   field fills it, as neither is known to state one.

### 9.3 Figures from a caller's notes

On 19 November 2026 the registry was checked against one caller's own
notation for her dances, as a data point rather than a template. Eight
points about figures it uses that this ADR didn't cover were put to the
maintainer, each with options and a recommendation. The answers, in the
maintainer's words where they say more than the option chosen:

1. **Pull by** (10 uses). "Add it": `pull_by` is a movement (§7.5).
2. **Cloverleaf turn single** (about 8 uses). "Add cloverleaf as an option
   in the list for turn single, not a yes/no flag": `cloverleaf` is a value
   of `turn_single`'s side, beside `right` and `left` (§7.2). Reading "the
   list" as the side's list is this ADR's, since it is the only list the
   movement has.
3. **Draw poussette** (about 6 uses). Chosen as recommended: push or draw is
   the poussette's `style`, and `who` names the dancers who push or draw
   (§7.5).
4. **Hey for six** (2 uses). As recommended: `hey_for_six` beside the heys
   for three and four (§7.4).
5. **Petronella** (4 uses). As recommended: `petronella` is a movement
   (§7.3).
6. **Contra corners** (3 uses). The maintainer chose its own movement over
   the recommendation, a titled container of the turns it is made of:
   `contra_corners` (§7.5).
7. **Chase** (4 uses). As recommended: a single-file `circle`, which can be
   found by the name "chase" (§7.3).
8. **Rarer figures**: wheel around, loop, side step, serpentine change,
   hole-in-the-wall cross and "meet". "a [option a: keep them as source
   text] for now, but some may gain definitions in time": they stay source
   text (§10). The bracketed gloss is this ADR's author's, added on
   13 December 2026: the original question isn't in this record, and the
   gloss reads "a" as the option chosen. *Amended 13 December 2026 (the maintainer):* loop and
   hole-in-the-wall are read as figures ECD already has ([#2967](https://github.com/ibanner56/CallersCompendium/issues/2967):
   a loop as a turn single, a hole-in-the-wall as a modifier), and
   "meet" is not a figure at all, only redundant wording (12 December 2026).
   Wheel around is turn as a couple (§7.2, [#2964](https://github.com/ibanner56/CallersCompendium/issues/2964), implemented in v2). Side
   step and serpentine change still stay source text.

### 9.4 Cast, aligned with contra's

On 19 November 2026 contra gained its own `cast` (issue
[#770](https://github.com/ibanner56/CallersCompendium/issues/770), contra
taxonomy v40). The maintainer decided that ECD's `cast` and contra's must share one parameter
shape from the start, so that re-reading a contra-imported English dance
(§12, F5) maps one to one. The decisions, with the maintainer's reasons:

1. **Parameters.** `cast` keeps `who`, `whom` and its 4 beats, drops
   `where` (off, up, down, around), and takes `direction` (`left`, `right`,
   `up`, `down`, `unspecified`), `places`, and `destination` (§7.5).
   `left` and `right` mean "the shoulder the dancer turns over, not a side
   of the set": "a cast clockwise is over the right shoulder and
   counterclockwise over the left". This replaces the earlier "`direction`
   is the side". "Cast around {whom}" is `whom`, which replaces `where =
   around`.
2. **Display.** The maintainer gave a rough template rather than an exact
   rule: `{who} cast {back | back {direction} | {direction}} [{places}
   place(s)] [around {whom}] [to {destination}]`. An unstated direction
   reads "cast back". A return to place then reads "to place" rather than
   §6.4's "back to place", so the line never says "back back"; that wording
   is this document's.
3. **Cast off** is `down` with `places = 1` unless a number is stated. The
   maintainer's reason: The Caller's Box glossary's "Cast off" entry
   describes "ones peel down the outside into second place", which is no
   different from "ones cast down 1 place". "Cast off" stays a name the
   movement can be found by. When a line says where the cast off ends ("cast
   off to the bottom"), no count is stored, since the count would then be
   more than the line says (R2); that reading is this document's.
4. **Top and bottom.** `destination` takes `top` and `bottom` as well as the
   §6.4 list, as contra's `cast` does: The Caller's Box writes "cast down to
   bottom" 104 times and "to top" 16 times. Giving them to `cast` alone,
   rather than to every movement's `destination`, is this document's call.
   Since ECD taxonomy v2, ECD's `cast` also takes the v2 destinations and
   their `destinationOf` and `destinationText`, which contra's `cast` does
   not. Every contra value is still an ECD one, so the re-read stays one to
   one. This document proposed taking them on 12 December 2026, and the
   maintainer accepted it the same day, after the pull request that
   implemented [#2860](https://github.com/ibanner56/CallersCompendium/issues/2860)
   merged. The acceptance is recorded in the pull request that added this
   sentence ([#2892](https://github.com/ibanner56/CallersCompendium/pull/2892)).
   The alternative, a cast without them, would leave "cast into a line of
   four" unread. Since contra taxonomy v41 there is one exception to "every
   contra value is an ECD one": contra's `places` also takes 0, a loop (the
   maintainer, 12 December 2026), which ECD's `places` does not take. The
   ECD migration (since retired) left a contra loop as it is. On 13
   December 2026 the maintainer first ruled that ECD's cast takes 0 as well, then, the same
   day, that an ECD loop is a turn single and ECD's cast is not changed
   ([#2967](https://github.com/ibanner56/CallersCompendium/issues/2967)).
5. **Hand cast** is a `gate`. The maintainer's reason: The Caller's Box
   glossary calls a hand cast "a cast off figure done with hands… very
   similar to a gate", and its Gate entry says the reverse. As in contra,
   `hand_cast` is an alias of `gate` that pins nothing and is listed as a
   movement of its own, so search can name it and a dialect's name for gate
   never renames it.
6. **The shoulder is always shown.** "Cast back left" and "cast back right"
   are shown even when they match a role's usual shoulder ("role2s cast
   back right"), unlike a chain's role-implied hand, which goes unsaid.
7. **No shoulder is assumed from a role.** In contra, the assumption that
   role2s cast back over the right shoulder and role1s over the left is
   limited to The Caller's Box import. ECD's line reader and editor assume
   nothing: an unstated shoulder stays unstated.

The taxonomy had not been released, so its version 1 was amended in place
([figure-taxonomy.md](../design/figure-taxonomy.md#ecd-taxonomy-versions)).

### 9.5 Answered: headings in the figure list, and alternatives

**Status: answered on 26 December 2026**, in
[ADR-014](014-lines-that-are-not-steps.md), which has the rejected options and
the reasons, and whose status line says what is implemented. In short:

- **Headings, comments and diagrams** become lines in the figure list that take
  no time and aren't steps.
- **Alternatives, and passages danced only some times through,** stay in the
  list as steps marked as left out of the count, with the author's phrase
  label. The heading or comment above them says when they are danced. An option
  of one step stays in the step's note, and a whole second version of a dance
  stays a separate, linked dance.

The question was to be followed up with ECDDB's maintainers before it was
decided. The maintainer chose instead to rule and tell them afterwards. The
rest of this section is the question as it stood.

Raised by the maintainer on 10 December 2026, while English dance sources
were being checked against the taxonomy.

English instructions often divide a dance into parts with a heading of
their own, such as "Part 2", "Second figure", "Chorus", or a heading that
introduces another version of a passage. Nothing in a dance's figure list
marks where a part starts.

A heading can be kept today in three ways, but none of them marks a part:

- as a note;
- as a free-text line (§5.3);
- as the title of a container (§5.6). A container holds only 2–6
  figures, so it can't hold a whole part.

In a Markdown file, the plain-text importer drops a section heading
(`##`) inside a dance and keeps its lines. In a file without headings, a
heading line after a blank line starts a new dance. The ECDDB importer
isn't designed yet (§10).

**The open question:** does the figure list need a heading or part marker
beyond these, or are they enough?

**Alternatives and per-time variants**, open with it since 13 December
2026, at the maintainer's request. English instructions often give another
way to dance a passage ("or ..."), or say that a passage changes the
second or last time through. Nothing in a dance's figure list holds an
alternative, or marks a figure as danced on one time through only. The
question: does the figure list need a way to hold them, or are a note and
a free-text line enough? How a dance stores its variants affects contra
too.

Linked points:

- **Headings that introduce another version** are part of the
  alternatives question above.
- **Headings that only say "repeat"** are not part of this question. On
  10 December 2026 the maintainer ruled that a repeat needs no special
  handling: with structured entry, an author copies the figures and
  changes their parameters. How shorthand is written out in a
  transcription is in §5.7.

### 9.6 Still open: the shape of a lead

**Status: open.** The maintainer opened this question on 10 December 2026,
to be put to ECDDB's maintainers for input before it is answered (§11).

`lead` (§7.5) holds `who`, `where` (`up`, `down`, `out`, `toTheMiddle`,
`back`), `whom` (the route, "lead through 2s") and `destination`. Measuring
the line reader against a large set of English dance instructions showed
wordings it cannot hold:

- **A distance.** "Lead up a double" is common, usually followed by "and
  fall back" or "and back". The distance stated is nearly always a double;
  a single is rare. `lead` has no `distance`, and `forward_and_back` is not
  always the same movement (the maintainer, 10 December 2026), so such a
  line stays source text.
- **More directions.** Callers also lead in, away, forward, across and
  between, which `where` does not list.
- **The dancer led.** "Lead partner up a double" names who is led, which
  is neither `who` nor the route `whom`.
- **"In the lead"** names who goes first in a chase or a hey. It is not the
  movement, and is out of scope here.

Questions for review:

1. Should `lead` gain `distance` (`double`, `single`), as `fall_back` has?
   Then "lead up a double and fall back" is a lead and a fall back, and
   "lead up a double and back" a lead and a lead back.
2. Or is "lead up a double and back" a forward and back led by the hand,
   better held by `forward_and_back` with a flag?
3. Which further `where` values does a lead need?
4. Does the dancer led need a parameter, or is "lead partner" always the
   partners leading together (`who = partners`)?

Any answer is a taxonomy change with a version bump
([figure-taxonomy.md](../design/figure-taxonomy.md#ecd-taxonomy-versions)).

### 9.7 Rulings and tracked items after checking the taxonomy against English sources

In December 2026 the taxonomy was checked against the instructions in
ECDDB, line by line. The maintainer ruled on what that found on 10, 11 and
13 December 2026.

Each taxonomy change below needs a version bump (loop, draw and
hole-in-the-wall, [#2967](https://github.com/ibanner56/CallersCompendium/issues/2967), are not a taxonomy change)
([figure-taxonomy.md](../design/figure-taxonomy.md#ecd-taxonomy-versions)).
The maintainer decided to hold the first of these ([#2850](https://github.com/ibanner56/CallersCompendium/issues/2850)) until the
assessment is done, and on 12 December 2026 ruled it done. The issues held
the rest the same way, which was this ADR's call, so the changes could share
one bump; on 12 December 2026 the maintainer ruled that they all ship
together in v2, in the next release, and are being worked on now. Spiral
([#2874](https://github.com/ibanner56/CallersCompendium/issues/2874)) was
implemented first, at the maintainer's request of 12 December 2026, and opened
that bump (v2); the rest join v2 while it is unreleased, as `crosses` and
`casts` ([#2863](https://github.com/ibanner56/CallersCompendium/issues/2863)),
the destinations
([#2860](https://github.com/ibanner56/CallersCompendium/issues/2860)), a
balance's shape
([#2809](https://github.com/ibanner56/CallersCompendium/issues/2809)), the
double Mad Robin
([#2862](https://github.com/ibanner56/CallersCompendium/issues/2862)), the
containers' destination
([#2875](https://github.com/ibanner56/CallersCompendium/issues/2875)), the
head couples ([#2864](https://github.com/ibanner56/CallersCompendium/issues/2864)), a
set to one side
([#2850](https://github.com/ibanner56/CallersCompendium/issues/2850)), the
hey for five
([#2873](https://github.com/ibanner56/CallersCompendium/issues/2873)) and
mirror figures
([#2829](https://github.com/ibanner56/CallersCompendium/issues/2829)) have. The
maintainer confirmed on 12 December that the assessment is done. The shapes in
each issue are
proposals; the rulings here are not.

| Ruling | Who decided | Tracked in |
| --- | --- | --- |
| **A set to one side only** ("set left", not left and right) gets its own value, apart from a set that starts on that side (`set`, §7.1). Implemented in ECD v2 as the flag `bothSides`, true by default. | The maintainer, 10 December. The shape, on 13 December in the request for the change: a flag held by its own name in canonical text, labelled "and right" or "and left" in the figure editor from the direction, true by default, with a one-time migration of the sets stored before it. The name `bothSides` is the implementer's. | [#2850](https://github.com/ibanner56/CallersCompendium/issues/2850) |
| **A `custom` destination:** a value of `destination` that opens a free-text field, which is cleared when another value is chosen. It is a fallback beside the standard values, not free text on every figure (§6.4). | The maintainer, 10 December. Implemented in v2. | [#2860](https://github.com/ibanner56/CallersCompendium/issues/2860) |
| **Destinations built from selectors:** "to the place of" any selector, not a value per relationship (§6.4). The names are `placeOf` and `destinationOf`. The existing per-relationship values are kept, and `placeOf` with their selector is stored as them. | The maintainer, 10 December, approving the author's recommendation. A flat list was rejected because it needs a value for every relationship. The names and the older values: the maintainer, 12 December, approving the author's recommendation. Implemented in v2. | [#2860](https://github.com/ibanner56/CallersCompendium/issues/2860) |
| **Set shapes as destinations:** only four shapes become destinations: a line of four, with an up or down facing; a square; a diamond; and a Becket arrangement (§6.4). A wavy line is `form_long_wave` or `form_short_wave` (§7.3). Every other shape, such as a triangle or a horseshoe, is a note on the figure or a custom figure, not a value. A line of four holds its facing in `endFacing`, rather than as two values. A square or Becket destination doesn't change the dance's starting formation (ADR-009). | The maintainer, 11 December. The author had proposed a wavy line as a value as well, and leaving square and Becket to formations; the maintainer chose otherwise. The facing and the formation: the maintainer, 12 December. Implemented in v2. | [#2860](https://github.com/ibanner56/CallersCompendium/issues/2860) |
| **A balance's shape:** `balance` gains `formation`, with `custom` and free text, as contra's `balance` does (contra taxonomy v41). Its values are the set shapes ruled on for destinations (a line of four, a square, a diamond, a Becket formation) and a ring; any other shape is `custom`, and a wavy line stays a wave movement. `balance_ring` becomes an alias pinning the ring. Implemented in ECD taxonomy v2. | The maintainer: the widening to ECD on 11 December ("ECD likely needs the same change"); the token list and shipping it now, with contra's change, on 12 December. The author proposed the list. | [#2809](https://github.com/ibanner56/CallersCompendium/issues/2809) |
| **End facing:** a structured list with a `custom` fallback, with values built from selectors ("facing first corner"). It is held on travelling movements, and also as a facing step of its own ("all face up") (§6.1). | The maintainer, 10 December. The list with a fallback is the maintainer's own; building it from selectors, and holding it on travelling movements and as a standalone step, approve the author's recommendations. On 13 December the maintainer chose the names (`facingDancer` with `endFacingWhom`, `custom` with `endFacingText`) over a value `facing` with `endFacingOf` (by analogy with `destinationOf`), and every movement that takes a destination, turn single included, over leaving turn single out. The maintainer also chose to migrate turn single's stored "end facing partners/neighbors" notes, and 2 beats for the `face` step over 0, with a note that it may change to 0 from user feedback. Implemented in v2. | [#2861](https://github.com/ibanner56/CallersCompendium/issues/2861) |
| **Mad Robin:** in ECD the standard figure has one couple moving while the other stands, so `mad_robin` needs a `double` flag like `figure_eight`'s (§7.2). **Implemented** in ECD taxonomy v2, with the issue's proposed shape, which the maintainer approved on 12 December (recorded in the description of the pull request that closes the issue). | The maintainer, 10 December | [#2862](https://github.com/ibanner56/CallersCompendium/issues/2862) |
| **Double figure eight:** the couple that starts by crossing and the couple that starts by casting are named `crosses` and `casts` (§7.4). Turning `double` off sets them back to unstated; an unstated one is not stored; and the line keeps `who` as well as naming them. Implemented in ECD v2. | The maintainer, 10 December (the names; the author had proposed reusing `who` and `whom`) and 12 December (the rest). | [#2863](https://github.com/ibanner56/CallersCompendium/issues/2863) |
| **Head couples** as a selector, beside `sideCouples`, and the head and side dancers by role (§6.2). `headCouples`, with the square's `headRole1s`, `headRole2s`, `sideRole1s` and `sideRole2s`. **Implemented** in ECD taxonomy v2. | The author's recommendation; the maintainer asked on 11 December for it to be tracked, and on 13 December chose the shape: `headCouples` and all four role tokens. Rejected: the square's `heads` and `sides`, because ECD already has `sideCouples` and would then mix two styles of name or need a migration; and `headCouples` alone, with the head dancers by role left to a later way of combining selectors, which would leave "head men cross" as text. | [#2864](https://github.com/ibanner56/CallersCompendium/issues/2864) |
| **Mirror figures:** mirror directions in English dances are tracked with contra's. They include a mirror shoulder round, and turn single "away from" or "toward" partner, which is a mirror turn (§7.2). **Implemented** in ECD taxonomy v2: shoulder round takes contra's `mirror` shoulder, with no `center`, and turn single's `shoulder` takes `towardPartner` and `awayFromPartner`. "Partners shoulder round, men by the right, women by the left" is a mirror shoulder round whose note keeps which role takes which shoulder. Siding and back to back take the same `mirror` shoulder, and hand and arm turns a `mirror` hand, each with no `center`. A line naming each role's side after a siding or back to back is read as for shoulder round; after a hand or arm turn it is not, since there a mirror is two pairs by opposite hands, which one pair's hands do not say. A set takes no mirror, nor does a cast ("cast up", "cast down" already say it). Stars and rings turning opposite ways are not yet ruled on. | The maintainer, 10 and 11 December. The shapes, 12 December: the turn single's two values (a mirror flag with a stored side was rejected); the `mirror` shoulder on shoulder round; and keeping each role's side as the note (storing the mirror alone, or leaving the line `custom`, were rejected). On 13 December: siding, arming, hand turns and back to back carry a mirror; cast is skipped, since up and down cover it; and a mirror set is dropped, since no candidate turned up in the dances reviewed (ECDDB's dance tables have none). Giving the four the shoulder round's shape (the same token, no `center`, and for siding and back to back the per-role note) is the implementer's call. | [#2829](https://github.com/ibanner56/CallersCompendium/issues/2829) |
| **A destination on the containers:** a `sequence`, `meanwhile` or `modifier` says where the whole group ends, with a movement's destination params, shown after the group's line and in canonical text; a child keeps its own (§5.6, §6.4). Only an English dance offers it. The line reader gives a `meanwhile` or `sequence` the group-wide destination its last step ends with. Implemented in ECD v2. | The maintainer: asked for on 11 December on the decision sheet; the shape on 13 December, approving the author's recommendation, and the line reader's rule for both containers. The issue's display ", ending {destination}" was rejected (it would read "ending ending improper"); offering it in every form was rejected for want of contra evidence. | [#2875](https://github.com/ibanner56/CallersCompendium/issues/2875) |
| **Hey for five:** a movement of its own, `hey_for_five`, beside the heys for three, four and six, with `hey_for_six`'s parameters (§7.4). Implemented in ECD taxonomy v2. | The maintainer: asked for on 11 December, on the decision sheet for this assessment; on 13 December chose a movement of its own over one hey with a count of dancers, which would have merged four shipped movements and rewritten stored figures, against Q4. | [#2873](https://github.com/ibanner56/CallersCompendium/issues/2873) |
| **Spiral:** a movement with parameters for direction, travel, and in or out (§7.5). Implemented in ECD taxonomy v2. | The maintainer, 11 December, on the decision sheet for this assessment. On 12 December the maintainer asked for it to be implemented and approved the proposed names and values. | [#2874](https://github.com/ibanner56/CallersCompendium/issues/2874) |
| **Turn as a couple, the California twirl and the courtesy turn:** each a movement of its own, twinned with contra's (§7.2, ADR-010 §4.6). "Wheel around" is a turn as a couple. Implemented in ECD taxonomy v2. | The maintainer, 13 December, asking for an issue for each, and ruling that "wheel around" is a turn as a couple (recorded in #2964). The shapes are the implementer's (see "What changed when three couple turns were added"); the maintainer ratified two of them on 13 December, the courtesy turn's `unspecified` rotation (a contra twin's stored counterclockwise is not carried) and keeping a courtesy turn after a chain or a right and left through as text (recorded in [#2966](https://github.com/ibanner56/CallersCompendium/issues/2966#issuecomment-7677193555)). | [#2964](https://github.com/ibanner56/CallersCompendium/issues/2964), [#2965](https://github.com/ibanner56/CallersCompendium/issues/2965), [#2966](https://github.com/ibanner56/CallersCompendium/issues/2966) |
| **Loop, draw and hole-in-the-wall** are read as figures ECD already has: a loop as a turn single, a draw as a draw poussette (tentative), and a hole-in-the-wall as a titled modifier of a pass through and a turn alone, like contra's "Hole-in-the-wall trade". No new movement and no version bump. | The maintainer, 13 December: "all of which can be expressed with figures in the ECD taxonomy in alignment with how the contra dance taxonomy handles them"; then, the same day, loop as turn single rather than cast, and draw as a draw poussette for now. | [#2967](https://github.com/ibanner56/CallersCompendium/issues/2967) |
| **Forward and back on a diagonal:** `forward_and_back`'s `where` gains a right and a left diagonal (§7.5). **Implemented** in ECD taxonomy v2: `rightDiagonal` and `leftDiagonal`, added to the `choice`. No other movement takes them, and no follow-up is filed for the 15 ECD movements whose `where` offers only `diagonally` (and the borrowed `roll_away`). A diagonal with no side stays source text. | The maintainer, 13 December: the values; that the unsided diagonal stays text (rejected: a note on a structured figure, which leaves the diagonal unfilterable; a third `diagonally` value, which widens the ask); that `where` stays a `choice` with its own ECD wording (rejected: a `direction` kind, which would word `up` as "facing up" and change existing canonical text; opposites for `choice`, a repo-wide change); and that no sibling movement takes sided values now. "Mirrored" was dropped from the issue's acceptance, as no mirror operation reaches a built-in ECD `where`. Reading "advance and retire" as a forward and back in the phrasings a forward and back takes, and the display wording, are the implementer's calls. | [#2968](https://github.com/ibanner56/CallersCompendium/issues/2968) |
| **Antony's Database** (Antony Heywood's catalogue, §3): a dance's ID there is recorded as a source citation, not as the import provenance. How the ID is held in the citation is proposed in the issue. | The maintainer, 10 December, approving the author's recommendation. The author rejected `Provenance.externalId`, because a dance has one provenance, which records where it was imported from. | [#2865](https://github.com/ibanner56/CallersCompendium/issues/2865) |

These need no change to the taxonomy:

- **Footwork and hold** are notes on the figure, not parameters (the
  maintainer, 10 December).
- **"Long cast"** is a note on a cast (the maintainer, 10 December).
- **A couple waltzing in ballroom hold** is a swing with a note when the
  couple turns round each other or round another couple. It is a promenade
  with a note when the couple travels round the room (the maintainer,
  11 December).
- **Repeats** need no special handling (§9.5).
- **How many changes a straight or mirror hey has** is not tracked, as a
  circular hey's `changes` is (the maintainer,
  13 December: "Tracking exact changes of a hey is silly and we can capture
  it with what we have today, probably, in the rough length descriptor").
  This ADR reads the rough length descriptor as a hey's `fraction`.
- **No trio selectors.** A group of three dancers ("the first man and the
  two women") is chosen by picking those dancers from the selector list:
  `who` holds a list of selectors (§5.2, §6.2). The maintainer, 13 December: "someone could just select the
  dancers they need from the list and anything more than that is just lazy
  data entry." The list already offers single dancers (`onesRole1` to
  `foursRole2`, §6.2), the same ones contra's hey for three offers, so "the
  first man and the two women" is picked dancer by dancer. The maintainer
  then asked for the fifth couple's too, which ECD v2 adds (`fivesRole1`,
  `fivesRole2`, §6.2).
- **"Meet"** ("forward a double and meet") is not a figure. Going forward
  already brings the dancers together, so it is redundant wording (the
  maintainer, 12 December).

Ruled on 13 December, from the agent's recount of the patterns no ruling or
issue covered. Each is the maintainer's reading, and "likely", "probably"
and "may" are the maintainer's own hedges. Sentences marked as the agent's
are not part of the ruling.

- **A canon, or timing per dancer** ("one after another", "in turn") is
  likely written with `meanwhile`. Otherwise it would need a canon
  container, which the maintainer would like to avoid.
- **Miscellaneous details** (who claps with whom, how a set and link is
  danced) can likely be notes on the figure.
- **Roles within a group** ("end men", "right-hand couples") may be added
  to the selectors (§6.2) case by case, over time. *Note (22 December 2026):
  the maintainer approved the first two pairs, the end and the middle dancers
  by role, which ECD taxonomy v3 adds. The centre men and the left-hand and
  right-hand couples are not added.*
- **An orbit round a group** is the existing `orbit` (§7.2) when the group
  is one the `whom` picker offers. `whom` takes one selector from the same
  list as `who` (the agent's reading of `ecd_taxonomy.dart`), so a group
  that needs several selectors, as `who` allows, would need `whom` to take
  a list instead: the maintainer, "we may need to update orbit's `whom` to
  use the people selector instead".
- **Sub-couples** ("1a", "1b") are probably transcription wording.
- **A couple-as-a-unit hey** (a "poussette hey" or "promenade hey") is
  likely a dolphin hey (§7.4).
- **A crossover hey** is "a modifier on a mirror hey" (`mirror_hey`,
  §7.4). Whether that is a `modifier` container (§5.6) or a parameter of
  `mirror_hey` is not said.
- **Weave, basket and double star** are probably expressible with today's
  figures, and are left as they are.
- **Grand square** "will be borrow-able from square dancing after ADR-10".
  It isn't in the square taxonomy today (the agent's check); the
  maintainer will see to that. *Note (22 December 2026): it is now
  (`sq_grand_square`, ADR-007 §12.6), and an English dance can borrow it
  (ADR-010 §9, "the flip").*
- **Fancy allemandes** (an overhead allemande, a turn under) are probably
  notes on the figure.
- **Phantom places** (a hey whose ends loop round empty places) are
  probably transcription wording, and need no cover.
- **Commentary and state lines**, such as a line saying where the dancers
  now stand, are likely notes on the figure, destinations (§6.4) or end
  facings (§6.1). *Revised 26 December 2026:* such a line can be a comment
  line of its own ([ADR-014](014-lines-that-are-not-steps.md) §3).
- **Position diagrams** are notes or attachments. An importer may skip the
  graphics themselves. *Revised 26 December 2026:* a text diagram is a line of
  its own (ADR-014 §3.4, [ADR-012](012-position-diagrams.md)).
- **Dip and dive** is not decided. The maintainer thinks it is probably
  related to contra's arch and dive (`arch_and_dive`) but isn't sure. The
  agent's note: until it is decided, the line reader keeps it as source
  text.

On 22 December 2026 the maintainer answered questions that writing the
Glossary text raised, in the session that wrote it:

- **Siding:** "Sharp siding is swirly siding". So "Sharp siding" now reads as
  `style = swirly` (§7.5). "Playford siding" now reads as `style = straight`:
  that half is the implementer's, since the ruling doesn't name it. Leaving it
  on `swirly`, the rejected alternative, would have given both names one
  style. A figure already stored keeps the style it was given.
- **Chain:** "A full chain is a chain over and a chain back as two separate
  figures". `chain` gains no extent.
- **Mad Robin** stays as ruled above: one couple moves unless it is double.
- **Shoulder round** is not found by "rhapsody", the Village Green manual's
  name for it.
- **Pothooks** stays a name `chevron` is found by, until ECDDB's maintainers
  answer (§9.8).

### 9.8 Still open: seven named figures and two terms

**Status: open.** On 11 December 2026 the maintainer asked for four named
English figures to be added, and on 13 December 2026 added two more
questions (points 5 and 6), then the Shetland reel and two terms (points 7
and 8). The maintainer doesn't know the first four well
enough to define their parameters, and asked for pivot and the Morris hey to
be added to the questions. Each is to be put to ECDDB's maintainers before
it is designed (§11). The maintainer will decide when to ask.

1. **Pothooks.** The maintainer: "Dilip has mentioned that Pot Hooks is
   different from a chevron but they're related. This may be a flag/toggle
   on a shared figure." Today Pothooks is an alias of `chevron` (§7.5,
   §9.1 point 8), and the line reader reads "pothooks" as a chevron. How
   does it differ from a chevron, in which one pair crosses and backs into
   the other pair's places while that pair casts? Is it the same path with
   one difference (this ADR's example: both pairs cross), or a different
   path? Would a flag on `chevron` hold it, or does it need a movement of
   its own?
2. **Exwood hey.** The maintainer: "We need to add an exwood hey but I
   don't know the figure well enough to define the structured parameters."
   What is its path, who starts it, and how many changes make a whole one?
3. **Schiehallion reel.** The maintainer: "We need to add an Schiehallion
   reel but I don't know the figure well enough to define the structured
   parameters." The same questions: its path, who starts it, and how many
   changes make a whole one.
4. **Cloverleaf hey.** The maintainer: "We need to add a cloverleaf hey but
   I don't know the figure well enough to define the structured
   parameters." The same questions again. Is it related to the cloverleaf
   turn single (§7.2)?
5. **Pivot.** The maintainer, 13 December 2026: "Add pivot and Morris hey to
   the list of questions we have for ECDDB folks." Is a pivot (or pivot
   turn) a figure of its own, or a way of dancing one ECD already has (this
   ADR's guesses: a two-hand turn, a swing or a gate)? If it is its own, who pivots
   round what point, and how far?
6. **Morris hey.** The same request. Is it a hey on the sides in which the
   end dancers enter by casting (this ADR's reading)? If so, is it a `mirror_hey` with a note,
   or a figure of its own? §10 leaves the Morris-derived hey families out
   of scope; this asks about the Morris hey alone.

7. **Shetland reel.** The maintainer, 13 December 2026: "Add Shetland reel
   to the list of figures we need help defining in the taxonomy." Today
   "Shetland reel" is an alias of `tandem_reel` (§7.4), and finds it by
   search. Is a Shetland reel the same figure as a tandem reel? If not,
   what is its path, and who starts it?
8. **"Presence" and "Hullichan".** The maintainer asked for the terms
   whose meaning is unknown to be put as one question. What does
   "Presence" mean in an English dance? What is a Hullichan hold, or a
   Hullichan turn?
   ("Long cast", once with them, is a note on a cast: §9.7.)

Until they are answered, Pothooks stays a chevron, a Shetland reel stays a
tandem reel, and a line that uses one of the three heys, a pivot, a Morris
hey, "Presence" or "Hullichan" stays source text, or is a titled container where its
steps can be structured (§5.6).

Once a figure is answered, with the answer cited, it is designed as a
movement or as a flag on an existing one. The design gives its parameters
and display, and the line reader learns to read it, so it stores as
structured data rather than as `custom`. That needs the ECD taxonomy, its
version
([figure-taxonomy.md](../design/figure-taxonomy.md#ecd-taxonomy-versions)),
the line reader, and a test that it round-trips through a dance link, and it
is recorded here and in §7.4 or §7.5. The dance link dictionary itself does
not change: it is frozen
([figure-taxonomy.md](../design/figure-taxonomy.md#dance-links-and-taxonomy-bumps)).

### 9.9 Answered: glossary text for the couple turns

**Status: answered on 22 December 2026.** Asked whether to put this question to
ECDDB's maintainers, or to ask them to correct the project's text instead, the
maintainer answered "Use Contra's definitions". The Glossary now shows contra's
text for all three, and a test fails if the two forms' texts differ. The
implementer reads the answer as also withdrawing the question, so §11 no longer
asks it. The rest of this section is the question as it stood.

On 13 December 2026, after turn as a couple, the
California twirl and the courtesy turn were added (§7.2,
[#2964](https://github.com/ibanner56/CallersCompendium/issues/2964),
[#2965](https://github.com/ibanner56/CallersCompendium/issues/2965),
[#2966](https://github.com/ibanner56/CallersCompendium/issues/2966)), the
maintainer added this question for ECDDB's maintainers. It was to be put to
them (§11).

**The question:** would ECDDB's maintainers be willing to write glossary
text for these three figures?

When the question was raised, the Glossary listed each ECD figure by name
but showed no definition for any of them. Since 22 December 2026 every ECD
figure has one
(`packages/compendium_core/lib/src/taxonomy/ecd_figure_definitions.dart`).
The project first wrote these three's from the public references that file
lists, and they became contra's with the answer above. None of the text has
been checked against ECDDB.

Before that text existed, the implementer suggested this: contra's
definitions of its three twins (ADR-010 §4.6), in
`packages/compendium_core/lib/src/taxonomy/contra_figure_definitions.dart`,
could be what ECDDB is asked to correct, rather than a blank page. That
suggestion was the implementer's, not the maintainer's. Some of contra's text
describes contra practice, though. Its courtesy turn "usually" turns
counterclockwise, while the ECD courtesy turn states no rotation unless its
source does. Its turn as a couple is the usual way for a line of four to
change direction, "most often at the end of a walk down the hall". Down the
hall is a contra movement that ECD's taxonomy does not have; an English line
of four leads (§9.6).

ECDDB's own schema has a figure glossary, but it is empty: a structured list
of figures is on ECDDB's roadmap but not built
([ADR-009 §1.1](009-ecd-formations-aligned-with-ecddb.md#11-ecddb)). Text
written for the app might be of use to ECDDB too.

## 10. Out of scope

- **ECDDB import.** It stays the import target (R5), but is not part of the
  first implementation round (§12, D1). Where its formations go is decided
  in ADR-009; the importer is not yet designed (ECDDB shared a database
  snapshot for research on 10 December 2026). Headings, comments, diagrams
  and authors' phrase labels have a place to go in
  [ADR-014](014-lines-that-are-not-steps.md).
- **Tracking dancer positions** (R9). The app won't work out where dancers
  are, compute a destination, or check that a dance works.
- **Specialized chain families.** Dixie, teacup, spin chain.
- **Specialized hey and reel families.** Interlocking, Morris-derived. The
  Morris hey itself is an open question (§9.8, point 6).
- **Wave topology.** Tidal wave and the ocean-wave/across-the-set
  distinction. Long and short waves follow contra (Q10d).
- **Footwork and gesture labels.** Jump/stamp, rigadoon, rant.
- **One-off named figures.** Tiroir, Yearn, Weathervane, Celtic knot,
  Lichfield hey, Four Winds, Serpentine (*Beach Spring*). These stay as
  source text, or as a titled container where their steps can be structured
  (§5.6). They are not movements. On 13 December 2026 the maintainer ruled
  the same for the one-off figures the coverage recount found: they "can
  remain customs" (§9.7).
- **Heywood's "Back to back for four".** Its meaning is unknown (§9.1,
  point 9), so a line that uses it stays source text.
- **Side step and serpentine change**, for now (§9.3, point 8). Some may
  gain definitions later. Loop and hole-in-the-wall, once on this list, are
  read as a turn single and a modifier
  ([#2967](https://github.com/ibanner56/CallersCompendium/issues/2967)). Wheel
  around, once on this list, is turn as a couple since ECD taxonomy v2
  (§7.2), and "meet" is not a figure (§9.7).
- **Mapping to positional calling** (Q2). `leftFile` and `rightFile` are
  stored, but how role terms map to positions waits for community input.

## 11. How to respond

Feedback is welcome at any time, and most will come from hands-on testing.
Partial answers help:

- Mark up a registry row: "keep", "rename to ...", "merge with ...", "split
  into ...", "needs parameter ...".
- Send counter-examples: dances whose instructions can't be expressed with
  these parameters, ideally with a link to an **English-style** source
  (ECDDB record, published book, or a video with clear teaching).
- Correct the worked examples in §8.
- Say what a lead needs to hold: a distance, more directions, the dancer led
  (§9.6).
- Describe Pothooks, the Exwood hey, the Schiehallion reel, the
  cloverleaf hey, the pivot, the Morris hey and the Shetland reel, and say
  what "Presence" and "Hullichan" mean (§9.8).
- Answer the questions about formations
  ([ADR-009 §6](009-ecd-formations-aligned-with-ecddb.md#6-questions-for-ecddb)).
- If you told us that this app has a gap in diagrams: did you mean pictures of
  where the dancers stand, or something else
  ([ADR-012 §1.1](012-position-diagrams.md#11-the-gap) says what we saw)? That
  record and the next call ECDDB by the name of its site, Take a Dance.
- Say how you would mark a passage danced to music the dance has already used,
  such as another ending, or what to do the 2nd and 4th times. This app will
  keep those steps where they are written, marked so that they don't add to the
  dance's length
  ([ADR-014 §5](014-lines-that-are-not-steps.md#5-steps-left-out-of-the-count)).
- Where ECDDB's own model decides something differently, please say so.
  The aim is to align with it (§2).

Where you know of style or homonym problems (the same title used by an
English dance and a contra or other dance), please mention them. That is the
error we are most likely to make without help.

## 12. Implementation decisions

The maintainer made these decisions on 19 November 2026, on the same
decision sheet as §9, about how the app stores and shows ECD dances. Some
draw on the requirements for squares in ADR-007, which was then a proposal,
so that both forms behave the same way. The goal they serve is the
maintainer's: the app supports ECD choreography and programming as fully as
it supports contra, and a caller can program a night that mixes the two, or
an all-English evening.

### 12.1 Stored data

- **F1. Value spelling.** Stored values are camelCase, as contra's are,
  with `full` rather than `whole` (§6.1).
- **F2. Formations.** New shape values are added. The maintainer's note:
  "Separate proper/improper as a new checkbox, shapes are duple minor,
  triple minor, three couple longways, four couple longways, five couple
  longways, six couple longways, circle, and square. Mixer toggle stays."
  The shape was to drive the numbered places the editor offers; it does not
  (§6.4, amended 22 December 2026). The
  checkbox and the new shapes are for ECD only, and contra's shapes don't
  change. ECD has no Becket circle (§9.1, point 2). Answers given while the
  record was built (§9.2) added a Sicilian circle and a two-couple set to
  the ECD list, stored the shapes as new values of the existing formation
  shape, and stored the checkbox as a yes/no "improper", proper by default.
  *Amended 27 November 2026 (the maintainer):* the ECD list also offers
  contra's existing `longways` shape, a longways set of no set number of
  couples, and an English dance given a contra Becket shape becomes
  `longways` with "Becket" as its formation detail; ECD still has no Becket
  shape. *Revised by ADR-009 (proposed 8 December 2026):* an English
  formation gains ECDDB's fields (shape, set size, unit, minor set,
  arrangement, progression), and these shapes are derived from them. *Partly
  built (22 December 2026; ADR-009 §8).*
- **F3. Meter and key.** A dance gains optional meter and key text fields,
  shown on the dance and the program sheet, and searchable. Phrase
  structure still records beats per bar, but a meter that states one decides
  a bar's length where the phrases agree (§5.5). A beats per bar that the
  source states may come to outrank the meter ([#2970](https://github.com/ibanner56/CallersCompendium/issues/2970), open). A tempo
  field is tracked in [#2969](https://github.com/ibanner56/CallersCompendium/issues/2969); the maintainer decided on 10 December 2026
  to add one. *Note (22 December 2026): both
  landed on 13 December 2026. A stated beats per bar outranks the meter
  (§9.2 point 11), and an English dance has a tempo field (§9.2 point 10).*
- **F4. Dances in several parts** use one phrase structure joined with `+`,
  with section labels derived as they are today. No part grouping is added.
  *Replaced on 26 December 2026 by
  [ADR-014](014-lines-that-are-not-steps.md) §4 (the maintainer's
  decision):* the structure is one time through the music, and `+`
  joins only the strains and meters of that one tune. English sources start the phrase labels again
  in each part, which F4 couldn't show.
- **F5. ECD dances already imported** with contra moves are left as they
  are, and still display through the contra taxonomy (§5.1). A migration
  that the caller runs for one dance or for all maps contra moves with a
  clear ECD meaning, re-reads custom lines with the ECD parser, and leaves
  anything else as it is. *(That migration, Settings' "Convert English
  dances", was retired in December 2026, after ADR-010 §9 step 5: the
  silent upgrade of borrowed figures covers its twins, and Re-check its
  re-reading of custom lines.)*
- **F6. Shared parts.** The ECD work builds the two pieces squares also
  need: choosing the taxonomy from the dance's form instead of always using
  contra, and a dance-form selector in the glossary. Both are designed for
  any number of forms, and ADR-007 builds on them.

### 12.2 Screens and settings

- **S1. Showing figures by form.** "Other", with the note: "As specified in
  ADR-007, I want users to toggle forms in the glossary to only show the
  figures in that form, have separate dialects per-form, and only show
  figures in the new dance form based on what the form of the dance is.
  There's no reason you can't contextually determine which figures to show
  or not show in the app." So the glossary has a form selector that shows
  that form's figures, and the figure editor offers only the figures of the
  dance's own form. This ADR reads the note as meaning there is no "dance
  forms I call" setting. Each form has its own dialect, with everything a
  contra dialect has today (§9.1, point 1).

  *Revised by [ADR-010](010-figures-borrowed-across-dance-forms.md)
  (accepted 11 December 2026): contra and English
  dances may borrow each other's figures where the dance's own form has
  nothing standing for them (ADR-010 §3).*

  *Note (13 December 2026): "the figure editor offers only the figures of
  the dance's own form" is superseded for contra and English dances by
  [ADR-010 §4.3](010-figures-borrowed-across-dance-forms.md#43-the-figure-picker):
  the picker also offers the other form's figures that the dance's own form
  has nothing standing for, after its own and labelled with their form. A
  square dance's picker still offers only square calls. (Since 14 December
  2026 it does not: squares joined borrowing, ADR-010 §9, "the flip", so
  a square dance's picker offers contra's and English figures in the same
  way, and contra and English dances square calls.)*
- **S2. A new dance's form** comes from a setting: "Make this a user
  setting with each dance form as an option along with "last used"". The
  recommendation was the last form used on the device, with no setting.
  The setting syncs across the caller's devices (§9.1, point 10).
- **S3. Role terms across forms.** The answer chose one dialect with role
  terms overridden per form. That conflicted with the S1 note, and a later
  answer gave each form its own dialect instead (§9.1, point 1). This
  ADR reads that as meaning a
  program that mixes forms shows each dance in its own form's dialect, with
  that form's role terms. How a program's own choice of dialect
  ([dialect.md](../design/dialect.md)) extends to several forms is left to
  the implementation.
- **S4. Difficulty levels** share one vocabulary across forms (ADR-005).
- **S5. Programs** have no form of their own. When a program mixes forms,
  each dance shows its form, and the dance picker can filter by form.
- **S6. The glossary's selected form.** Per device, as ADR-007 proposes,
  with the note: "The Glossary should contain all forms on all devices - if
  you just mean which one is selected by default, go with the form the user
  chooses for their new dance default." So every form is available on every
  device, and the glossary opens on the form the S2 setting gives.

### 12.3 Scope

- **D1. ECDDB import** is a later round, not part of the first
  implementation (§10). The recommendation was to survey ECDDB first and
  then build the importer in this round. The survey was made on
  8 December 2026; its findings are in ADR-009 §1.1.

---

## Appendix A: how the contra grammar renders shared figures

Several ECD entries in §7 say "*as contra*". These are the contra display
patterns in Caller's Compendium, taken from
[`contra_taxonomy.dart`](../../packages/compendium_core/lib/src/taxonomy/contra_taxonomy.dart).
Parameters in square brackets are shown only when set. ECD diverges where
its notes in §7 say so, and in its own templates (§6.3). The table follows
the acceptance of this record, with some later changes noted; the linked
file has each move's current parameters. A pattern is the move's template,
and contra's renderer words some of them further: "form short waves" also
names who is in the center and who is on the sides.

| Contra move | Contra parameters (default) | Contra display pattern |
| --- | --- | --- |
| `balance` | `who` (neighbors), `hand` (unspecified) | `{who} balance [{hand} hand]` |
| `balance_the_ring` | none | `balance the ring` |
| `allemande` (a model for ECD `hand_turn`) | `who` (neighbors), `hand` (right), `travel` (1.5) | `{who} allemande {hand} {travel}` |
| `two_hand_turn` (a model for ECD `two_hand_turn`) | `who` (partners), `travel` (1) | `{who} two hand turn {travel}` |
| `shoulder_round` | `who` (neighbors), `shoulder` (right), `travel` (1) | `{who} shoulder round {travel}` |
| `swing` | `who` (partners), `prefix` (none; or balance, meltdown), `endFacing` (in) | `{who} swing` |
| `turn_alone` | `who` (everyone), `custom` (free text) | `{who} turn alone` |
| `box_the_gnat` | `who` (neighbors), `hand` (right), `balance` (no; the editor seeds yes) | `{who} box the gnat` |
| `swat_the_flea` | stored as `box_the_gnat` with `hand` fixed to left | `{who} swat the flea` |
| `circle` | `direction` (left), `places` (3; may be unspecified since v39), `singleFile` (no) | `circle {direction} {places}` |
| `star` | `hand` (left), `places` (4; may be unspecified since v39), `grip` (none) | `star {hand} {places}` plus a "hands across" / "wrist grip" clause when grip is set |
| `circular_hey` (**not** the ECD §7.4 entry) | `who` (neighbors, passes first), `changes` (4; any whole number 1-10), `shoulder` (right), `who2` (unspecified; v37, passed second by the other shoulder), `where` (across) | `{fraction} circular hey, {who} pass {shoulder} {where}[, {who2} pass {other shoulder}]`; fraction (`changes`/4) shown unless `changes` is 4 |
| `figure_8` | `who` (ones), `where` (above / below / across / none), `lead` (a single dancer, ones' role2), `fraction` (half), `double` (no; v39) | `{who} {fraction} figure 8` |
| `forward_and_back` (**not** the ECD §7.5 entry; v39, with `long_lines` its alias) | `formation` (longLines; v41 adds `custom`), `formationText` (v41: a `custom` formation's words), `goBack` (yes) | `{formation} forward and back`, a `custom` formation reading its words there; the `long_lines` alias reads `long lines` |
| `poussette` | `who` (role1s), `whom` (neighbors), `fraction` (half), `direction` (clockwise) | `{who} poussette {whom} {fraction} {direction}` |
| `gate` | `who`, `pair`, `whom`, `direction`, `travel`, `endFacing` (all unspecified) | `{who} {pair} gate {whom} {direction} {travel} {endFacing}` |
| `roll_away` | `who` (role1s), `whom` (partners), `halfSashay` (no; yes since contra taxonomy v41, #2736), `where` (unspecified; across, along or diagonally, since v41) | `{who} roll away {whom}`; since v41, `{who} roll away {whom} [{where}] with a half sashay`, or without one `{who} roll away {whom} [{where}], {who} stay put` |
| `mad_robin` | `who` (role2s), `travel` (1), `direction`, `whom` | `{who} mad robin {travel} {direction} {whom}` |
| `form_short_waves` | `axis` (across), `balance` (no), `center` (role2s), `centerHand` (left), `sides` (neighbors) | `form short waves` |
| `form_long_waves` | `who` (role1s), `whom`, `whomHand` (both unspecified), `balance` (no; the editor seeds yes) | `{who} form long waves` |

Contra concrete defaults, such as poussette's "half, clockwise", are **not**
automatically ECD defaults. §5.3 applies, except for the distance of
`forward_and_back` (§7.5): an ECD source that doesn't state a
value is stored as `unspecified`.

## Appendix B: sources

- ECDDB, the English Country Dance Database (in alpha, by invitation, at
  the time of the 8 December 2026 corrections): <https://alpha.ecddb.org>
- Antony Heywood, figure catalogue and dance cards:
  <https://barndances.org.uk/Antony/>
- UpaDouble figure definitions, dance records and teaching videos:
  <https://www.upadouble.info/>
- Transcribed dances and their Heywood IDs: see the table in §3.
- Compendium Analect, contra book transcriptions:
  <https://github.com/ibanner56/Compendium-Analect>
- Other dance records cited for style checks (Heywood IDs):
  - California Twirlin' [12344](https://barndances.org.uk/Antony/dancecard.php?ID=12344) (contra)
  - Marshmallows in Flight [24257](https://barndances.org.uk/Antony/dancecard.php?ID=24257) (contra)
  - How Great is the Pleasure [17744](https://barndances.org.uk/Antony/dancecard.php?ID=17744) (English)
  - The Parson's Cap [2736](https://barndances.org.uk/Antony/dancecard.php?ID=2736) (English)
  - Lichfield's Ruby Surprise [14581](https://barndances.org.uk/Antony/dancecard.php?ID=14581) (English)
  - Along the Dee [21981](https://barndances.org.uk/Antony/dancecard.php?ID=21981) (English)
  - Chrysalis [5943](https://barndances.org.uk/Antony/dancecard.php?ID=5943) (English) /
    [7513](https://barndances.org.uk/Antony/dancecard.php?ID=7513) (contra)

## Appendix C: Changelog

### What changed when headings and alternatives were ruled on (26 December 2026)

The maintainer answered §9.5 with
[ADR-014](014-lines-that-are-not-steps.md). It replaces F4 (§12.1): a dance's
phrase structure is one time through the music. A step may keep its author's
phrase label where the app's would differ, an exception to §5.5. In §9.7,
commentary lines and position diagrams can be lines of their own. §11 no longer
asks how the app should hold headings and alternatives. It now asks what gap in
diagrams was meant, and how ECDDB would mark a passage danced to music already
used, both included at the maintainer's request, and it points to ADR-009's
questions.
Nothing is implemented yet, and the taxonomy doesn't change.

### What changed when the Glossary's questions were answered (22 December 2026)

"Sharp siding" reads as the swirly style, as the maintainer ruled, and
"Playford siding" as the straight one, the implementer's call: the reverse of
before (§7.5). A full chain is two chains. The three couple
turns show contra's Glossary text, which answers §9.9. Mad Robin, pothooks and
the names shoulder round is found by don't change (§9.7). The
taxonomy doesn't change, only how the line reader takes those two names.

### What changed when the end and middle dancers were added (22 December 2026)

ECD taxonomy v3 adds four selectors (§6.2): `endRole1s`, `endRole2s`,
`middleRole1s` and `middleRole2s`. The maintainer approved adding the end and
middle dancers by role (§9.7). The rest is the implementer's call: the names,
after `headRole1s`; no opposite for any of them in a custom figure, as the
head and side dancers have none; and how the line reader reads them. It reads
them as it reads the head and side dancers, with two differences. "Middle
leads" and "end follows" at the start of a step are the dancers only when a
movement comes straight after ("middle leads cross"); "middle leads, cast off"
stays text, because it may be the middle couple leading. And `end` is also a
verb, so "end men" names dancers only at the start of a line, after a
word that takes dancers ("set to end men"), or after a comma or a joining
word when a movement follows ("ones set, end men cross", but not "two-hand
turn, end men facing out").

### What changed when the ECD figures got Glossary definitions (22 December 2026)

Every ECD figure and alias now has a shipped definition and description
(`packages/compendium_core/lib/src/taxonomy/ecd_figure_definitions.dart`),
written in the project's own words from the public references that file
lists, and describing each figure as §7 models it. A test fails when an ECD
figure has none. The question in §9.9 was still open then: the text for the
three couple turns was not written or checked by ECDDB's maintainers. This changes
no figure, parameter or alias.

### What changed when the text was checked against the code (22 December 2026)

Nothing about the grammar changes. These places now say what was built:

- §5.5 no longer calls the stated beats per bar open
  ([#2980](https://github.com/ibanner56/CallersCompendium/pull/2980)
  implemented it), and notes that the editor and search allow for untimed
  steps
  ([#2269](https://github.com/ibanner56/CallersCompendium/pull/2269),
  [#2296](https://github.com/ibanner56/CallersCompendium/pull/2296)).
- §6.4 and §7 name the movements that take no destination as built in the
  figure registry
  ([#2250](https://github.com/ibanner56/CallersCompendium/pull/2250)).
- §6.4, §7.5 and §8.1 quote display lines as the app renders them.
- §6.1 says that no ECD movement uses `who2`, and §6.3 and Appendix A that
  each ECD movement has its own display template.
- §9.7 and §12.1 F3 carry notes on what has landed since, and pointers to
  entries in this appendix name it.

### What changed when loop, draw and hole-in-the-wall were read (13 December 2026)

The reader now reads all three as movements ECD already has
([#2967](https://github.com/ibanner56/CallersCompendium/issues/2967)), with
no new movement, parameter value or taxonomy version.

- **A loop is a turn single** (§7.2). The maintainer (13 December 2026): "for
  ECD use turn_single rather than cast when parsing \"loop\". Do not make
  changes to cast parsing or pull in the 0-place cast change from Contra
  dance." This replaces the same day's ruling that ECD's cast takes 0 places
  (§9.4 point 4).
- **A draw is a draw poussette** (§7.5). The maintainer (13 December 2026):
  route `draw` there for now. **The filing is tentative and may change.**
- **A hole-in-the-wall is a titled `modifier`**, "Hole-in-the-wall trade", of
  a pass through, or a cross where the line says one, and a turn alone, as
  contra's is.

The details are the implementer's calls and are not ratified:

- A loop needs its side straight after `loop`; `to <dancer>'s place` is kept
  as the note, as contra's reader keeps it, and anything else, a loop around
  someone included, leaves the line as source text.
- A draw reads only when it says who is drawn: the drawers are `who`, the
  drawn `whom`.
- A line that names part of a hole-in-the-wall or draw again beside it
  (`cross, hole-in-the-wall`, `half poussette, 1s draw 2s`), with no dancers
  or the same ones, stays source text rather than dancing it twice.
- The pair in a hole-in-the-wall pass across by the right shoulder when the
  line does not say otherwise. ECD's pass through has no left or right
  diagonal, so such a line stays source text.
- A contra dance does not borrow an English reading of a line that says
  `loop` (ADR-010 §4.4): contra reads a loop its own way.
  
### What changed when the coverage recount was ruled on (13 December 2026)

The agent recounted ECDDB's dances against the taxonomy as it stands after
the v2 work, and listed the patterns no ruling or issue covered. The
maintainer ruled on them the same day:

- **Two questions widen.** Alternatives and per-time variants ("or",
  "the second time") join part headings as an open question (§9.5). The
  Shetland reel, and the terms "Presence" and "Hullichan", join the
  questions for ECDDB's maintainers (§9.8, points 7 and 8).
- **The rest are the maintainer's readings, most of them hedged**, and are
  recorded with their hedges in §9.7: a canon is likely a `meanwhile`;
  miscellaneous details can likely be notes; roles within a group may be
  added to the selectors case by case; an orbit round a group is `orbit`
  when `whom` can name the group; sub-couples and phantom places are
  probably transcription wording, and fancy allemandes probably notes; a
  couple-as-a-unit hey is likely a dolphin hey; a crossover hey is a
  modifier on a mirror hey; weave, basket and double star are probably
  expressible with today's figures; grand square is to be borrowed from
  square dancing after ADR-010; commentary and state lines are likely
  notes, destinations or end facings; and position diagrams are notes or
  attachments.
- **Dip and dive** is not decided (§9.7).
- **One-off figures** can remain custom figures (§10).

None of these changes the taxonomy, and none is implemented by this entry.

### What changed when glossary text was opened as a question (13 December 2026)

The maintainer added a question for ECDDB's maintainers: whether they would
be willing to write glossary text for the three couple turns ECD taxonomy v2
added (§9.9). No ECD figure had a Glossary definition then. It was open until
22 December 2026.

### What changed when a stated beats per bar was added (13 December 2026)

A source can state how many beats (steps) a bar of an English dance is
counted in, and it can differ from what the meter suggests: a dance written
in 4/4 is often counted in 2. Until now the meter decided, so such a dance
counted every figure at twice the bars its source meant
([#2970](https://github.com/ibanner56/CallersCompendium/issues/2970)).
§5.5 records the new rule; §9.2 point 11 records the details.
- **The maintainer (13 December 2026, in the triage session recorded on
  #2970)** chose the storage, option (b) of the two the agent set out: a new
  nullable dance field, `Dance.beatsPerBar` (`dances.beats_per_bar`, schema v43 and archive v9),
  that outranks the meter and also sets the phrase structure's beats per bar.
- **The agent proposed, in the issue**, the rule order (a stated count, then
  the meter, then the phrase structure; a tune whose phrases differ in beats
  per bar still counts phrase by phrase), the inputs (the editor and a CSV
  column) and the display ("Counted in 2" beside the meter). The
  maintainer's recorded decision covers the storage only; these are the
  agent's proposal, which the maintainer has not ruled on.

This replaces the rule of 19 November 2026 that the meter decides how a bar
is counted. With no stated count, a dance counts as before.

### What changed when three couple turns were added (13 December 2026)

ECD taxonomy v2 adds turn as a couple (`turn_as_couples`,
[#2964](https://github.com/ibanner56/CallersCompendium/issues/2964)), the
California twirl (`california_twirl`,
[#2965](https://github.com/ibanner56/CallersCompendium/issues/2965)) and the
courtesy turn (`courtesy_turn`,
[#2966](https://github.com/ibanner56/CallersCompendium/issues/2966)) as
movements of their own (§7.2). Contra already had all three, and each ECD
movement is the twin of contra's (ADR-010 §4.6). On 13 December 2026 the
maintainer asked for one issue for each, from the assessment's list of
named figures the taxonomy lacked. Their shapes are the implementer's
calls. On 13 December 2026 the maintainer ratified two of them (recorded in
[#2966](https://github.com/ibanner56/CallersCompendium/issues/2966#issuecomment-7677193555)):
- a courtesy turn's rotation is `unspecified` until a source states it
  (R2, §5.3), rather than contra's counterclockwise default, which would
  make an English figure claim a rotation its source never named, and a
  contra courtesy turn's stored counterclockwise is not carried to its twin;
- the line reader keeps a courtesy turn after a chain or a right and left
  through as text, because that movement already includes the turn.

The rest are not yet ratified:
- each takes `who`, an end facing and a destination, and 4 beats;
- a California twirl has no `hand`, because the roles say who goes under,
  as in contra;
- a courtesy turn takes contra's `whom` and `direction`. Contra's dancer
  faced (`face N2`) becomes ECD's `facingDancer` when the twin carries it;
- the line reader reads dancers on both sides of a courtesy turn in one
  step ("1s courtesy turn 2s") as `who` and `whom`, as the display words
  them;
- a turn as a couple takes no dancers after its name: in "wheel around the
  2s" the 2s are who is gone round, so the line stays text.

"Wheel around" and "wheel round" are a turn as a couple: the maintainer's
ruling of 13 December 2026, recorded in [#2964](https://github.com/ibanner56/CallersCompendium/issues/2964). So "wheel around"
leaves §10's list of figures that stay source text, and §8.1's "1s lead
down, wheel around" reads as a lead and a turn as a couple.

### What changed when the named figures were ruled on (13 December 2026)

The maintainer ruled on the named figures the taxonomy lacks, as found when
it was checked against English sources (§9.7):

- **Turn as a couple, the California twirl and the courtesy turn** are
  ECD movements, each twinned with contra's (ADR-010 §4.6): [#2964](https://github.com/ibanner56/CallersCompendium/issues/2964),
  [#2965](https://github.com/ibanner56/CallersCompendium/issues/2965), [#2966](https://github.com/ibanner56/CallersCompendium/issues/2966). They were implemented in v2 the same
  day (see "What changed when three couple turns were added").
- **Loop, draw and hole-in-the-wall** are to be read as figures ECD
  already has (loop and draw not as contra reads them; see below): [#2967](https://github.com/ibanner56/CallersCompendium/issues/2967). (Implemented the same day; see
  "What changed when loop, draw and hole-in-the-wall were read".)
- **Forward and back** gains the right and left diagonal: [#2968](https://github.com/ibanner56/CallersCompendium/issues/2968).
  Implemented in v2 (§7.5).
- Under the 12 December 2026 ruling that every ECD taxonomy change from the
  assessment ships in v2, the four that change the taxonomy ([#2964](https://github.com/ibanner56/CallersCompendium/issues/2964), [#2965](https://github.com/ibanner56/CallersCompendium/issues/2965), [#2966](https://github.com/ibanner56/CallersCompendium/issues/2966), [#2968](https://github.com/ibanner56/CallersCompendium/issues/2968)) join
  v2, as the maintainer confirmed on 13 December 2026. [#2967](https://github.com/ibanner56/CallersCompendium/issues/2967) expects no
  taxonomy change.
- **"Wheel around"** is turn as a couple ([#2964](https://github.com/ibanner56/CallersCompendium/issues/2964)), so it no longer
  stays source text (§9.3 point 8, §10).
- **Trio selectors** are not added: a group of three is chosen by picking
  its dancers from the selector list (§6.2, §9.7), which already offers
  single dancers such as "first man", as contra's hey for three does.
- **Pivot and the Morris hey** join the questions for ECDDB's maintainers
  (§9.8).
- **How many changes a straight or mirror hey has** isn't tracked; the
  maintainer expects the rough length descriptor to cover it, which this
  ADR reads as the hey's `fraction` (§9.7).
- **"Meet"** is not a figure (the maintainer, 12 December 2026). It was
  listed with the figures that stay source text (§9.3 point 8, §10), and
  is now removed from that list.

Two changes outside the figures are tracked as well: a tempo field
([#2969](https://github.com/ibanner56/CallersCompendium/issues/2969), F3), and a stated beats per bar outranking the meter
([#2970](https://github.com/ibanner56/CallersCompendium/issues/2970), §5.5).

### What changed when end facing was implemented (13 December 2026)

ECD taxonomy v2 implements the end facing ruling of §9.7
([#2861](https://github.com/ibanner56/CallersCompendium/issues/2861)).
`endFacing` takes `facingDancer`, with the dancers in `endFacingWhom`, and
`custom`, with the words in `endFacingText` (§6.1). It is on every movement
that takes a destination, turn single included, and a standalone `face`
step holds "all face up" (§7.5). On 13 December 2026 the maintainer chose:
- those names;
- that every movement that takes a destination also takes an end facing;
- that a turn single's stored "end facing partners" or "end facing
  neighbors" note is migrated into the param;
- that the `face` step counts 2 beats.

The maintainer may later change that to 0 beats, in light of user feedback.

### What changed when the rest of v2 was scheduled (12 December 2026)

The maintainer ruled on 12 December 2026 that every ECD taxonomy change from
the assessment ships together in ECD taxonomy v2, and that all of them are
being worked on now, for the next release. It follows that ECD taxonomy v2
is not released until they have all merged. Before this ruling, sharing one
bump was this ADR's call (§9.7). The changes still open are:

- end facing ([#2861](https://github.com/ibanner56/CallersCompendium/issues/2861)), since implemented (13 December 2026);
- the hey for five ([#2873](https://github.com/ibanner56/CallersCompendium/issues/2873)), since implemented (13 December 2026);
- mirror figures on ECD's moves ([#2829](https://github.com/ibanner56/CallersCompendium/issues/2829)), since implemented (13 December 2026);
- turn as a couple, the California twirl and the courtesy turn
  ([#2964](https://github.com/ibanner56/CallersCompendium/issues/2964),
  [#2965](https://github.com/ibanner56/CallersCompendium/issues/2965),
  [#2966](https://github.com/ibanner56/CallersCompendium/issues/2966)),
  opened on 13 December 2026 and since implemented;
- forward and back on a right or left diagonal
  ([#2968](https://github.com/ibanner56/CallersCompendium/issues/2968)), opened on 13 December 2026
  and since implemented.

The hey for five
([#2873](https://github.com/ibanner56/CallersCompendium/issues/2873)) and a
destination on the containers
([#2875](https://github.com/ibanner56/CallersCompendium/issues/2875)) were
asked for on the maintainer's decision sheet for the assessment, on
11 December 2026, as their issues record. Both have since been implemented
(below), and §9.7's table lists both. *Added 13 December 2026:* the figures
ruled on that day join v2 too, as the maintainer confirmed; see "What changed
when the named figures were ruled on".

### What changed when the containers took a destination (13 December 2026)

A `sequence`, `meanwhile` or `modifier` in an English dance can say where the
whole group ends (§5.6, §6.4,
[#2875](https://github.com/ibanner56/CallersCompendium/issues/2875)). The
maintainer ruled on 13 December 2026: only an English dance offers it; it
takes a movement's `destination`, `destinationOf` and `destinationText`; it
reads ", " and the destination's words after the group's whole line, and is
in canonical text; a child keeps its own; and the line reader gives a
`meanwhile` or `sequence` the group-wide destination its last step ends
with. The issue's proposed display, ", ending {destination}", was rejected
because the destination's words already say "ending", "into", "to" or "back
to".

### What changed when the hey for five was added (13 December 2026)

`hey_for_five` is a new movement in §7.4, beside the heys for three, four
and six, with `hey_for_six`'s parameters and display. The maintainer asked
for it on 11 December 2026, on the decision sheet for the assessment, and
on 13 December chose a movement of its own over one hey with a count of
dancers (§9.7). It is in ECD taxonomy v2.

### What changed when the destinations were implemented (12 December 2026)

ECD taxonomy v2 implements the three destination rulings of §9.7
([#2860](https://github.com/ibanner56/CallersCompendium/issues/2860)): a
`custom` destination with words of its own, the place of any selector, and
the four set shapes (§6.4). On 12 December 2026 the maintainer decided what
the issue had left open: the assessment is done; a line of four takes its
facing from `endFacing`; the names; the older per-relationship values are
kept; and a square or Becket destination does not change the dance's
formation (§9.7). Spiral and a double figure eight's `crosses` and `casts`
are in v2 too; the other §9.7 rulings are not implemented yet.

**Feedback is still welcome.** Outside reviewers will mostly respond after
trying the implementation hands-on. Corrections, missing vocabulary and
community practice can change the taxonomy later through the versioning
process in [figure-taxonomy.md](../design/figure-taxonomy.md).

This ADR is longer than most because it began as a review document for
readers outside this repository. In the template's terms: §1.1 and §2–§3
are the *context* (§1.1 states the requirements), §5–§7 and §12 the
*decision*, §3 and §5 the *rationale*, and §9–§10 the *consequences* and
*revisit triggers*.

### What changed when the head couples were added (13 December 2026)

`headCouples` joined the selectors (§6.2), beside `sideCouples`, with the
head and side dancers by role: `headRole1s`, `headRole2s`, `sideRole1s` and
`sideRole2s`, the square taxonomy's own tokens. They join ECD taxonomy v2,
which the spiral opened (below). The maintainer chose this shape on
13 December 2026 ([#2864](https://github.com/ibanner56/CallersCompendium/issues/2864), §9.7). The line reader reads `heads`,
`head couples`, and the head and side dancers in the role words
it already reads, such as "head men" and "side larks".

The maintainer then asked, the same day, for "leads" and "follows" to be read
as roles and for "head man" and "side lady" to be read too. The line reader
reads the plural "leads" and "follows" wherever it reads a dancer ("Leads
cross", "Set to the leads", "Head leads cross", "Side follows lead out"), in
any dialect. The import scrub still leaves them as written, because they are
as often the verbs ("First couple leads down the middle"), so they are read
only where a dancer goes. A singular "lead" or "follow" there is read as the
role only through the Leads/Follows role words, as before; otherwise it stays
the verb ("Lead down the middle"). A singular head or side dancer ("Head man
cross", "Side lady cross") names them all, as a bare "Man cross" already
names every first-role dancer. A singular side dancer names the side
dancers only when a movement follows it, after any dancers joined on with
"and" ("Side man and head lady cross"); otherwise it is still siding ("Set
and side lady", "Side man, turn single", "Side man and lady"), as it read
before. Reading only where a dancer
goes, the plural only, a singular naming them all and the siding exception
are the implementer's calls: rewriting "leads" and "follows" in the scrub was
rejected because it would rewrite the verbs, and leaving the singulars as
text because "Man cross" already set the precedent.

The maintainer asked on 13 December 2026 for "Head man and lady set" to be
read as the head man and the head lady, not the head men and every lady. It
is stored as `headRole1s` and `headRole2s`, which, like a singular "head
man" above, name every head dancer of each role. How it is read is the
implementer's call: a head or side carries over "and" or a comma to a bare
role word of the other role ("Head men and ladies", "Side lady and man",
"Head leads and follows", "Head men, ladies"). It does not carry to anything
else ("Head man and partner"), after "the" ("Head man and the ladies"), or
to a role already named ("Head men and men", "Head men and ladies and men"),
which reads as everyone in that role, as before. So that a figure reads
back as itself, the display writes "the" before a bare role that follows a
head or side dancer: `[headRole1s, role2s]` shows as "head larks and the
robins", also the implementer's call. The rejected alternative was leaving
"Head man and lady" as the head men and every lady.

### What changed when the double Mad Robin was added (12 December 2026)

`mad_robin` gained `double` (§7.2): set, both couples move; unset, one
couple moves round the other, who stand, the ECD standard. It joins ECD
taxonomy v2, which the spiral opened (below). The maintainer said on
12 December 2026 to start it and approved the shape proposed in
[#2862](https://github.com/ibanner56/CallersCompendium/issues/2862); the
description of the pull request that closes #2862 records both. A device
still on v1 indexes a v2 figure, such as a double Mad Robin, with v1's
wording, so v2 also brings a one-time rebuild of the search index. The
maintainer ruled the same day that it covers every v2 change, as several
contra taxonomy bumps have had one
([figure-taxonomy.md](../design/figure-taxonomy.md#ecd-taxonomy-versions)).

### What changed when spiral was added (12 December 2026)

`spiral` is a new movement in §7.5: the set travelling single file round a
ring while winding in or out, with `inOut`, `direction` and `travel`. The
maintainer ruled on 11 December that it be added with those three (§9.7).
On 12 December the maintainer asked for it to be implemented, ahead of the
rest of the assessment, and approved the issue's proposed names and values.
The approval is recorded in the pull request that implemented #2874. It is
ECD taxonomy v2, the first change after v1 shipped. The other rulings in
§9.7 join v2 before it is released (see "What changed when the rest of v2
was scheduled").

### What changed when four named figures were opened as questions (11 December 2026)

The maintainer wants four named figures added: Pothooks, the Exwood hey,
the Schiehallion reel and the cloverleaf hey. They can't be structured until
ECDDB's maintainers say exactly what they are, so they are open questions
(§9.8).

### What changed when set shapes were ruled on (11 December 2026)

The maintainer ruled which set shapes become destinations: a line of four
facing up or down, a square, a diamond and a Becket arrangement (§9.7). A
wavy line is a long or short wave, and every other shape is a note or a
custom figure. It was implemented in ECD taxonomy v2 on 12 December 2026
(above).

### What changed when a balance took a shape (12 December 2026)

A balance can now name the shape the dancers balance in: a ring, a line of
four, a square, a diamond, a Becket formation, or a `custom` shape in the
dancer's own words (§7.3, §9.7, [#2809](https://github.com/ibanner56/CallersCompendium/issues/2809)). `balance_ring` became an alias of
`balance` that pins the whole set in a ring with no hand or direction
stated, so stored balances of the ring load and display as before, and a
ring that names a subset, a hand or a direction stays a `balance` that shows
them. It joins ECD taxonomy version 2, which the spiral opened, while v2
is unreleased.

### What changed when the assessment against English sources was ruled on (11 December 2026)

The taxonomy was checked against the instructions in ECDDB. The maintainer
ruled on what that found on 10 and 11 December 2026, and §9.7 records each
ruling with the issue that tracks it. They cover:

- a set to one side only;
- a `custom` destination and end facing;
- values built from selectors;
- a standalone facing step;
- a `double` Mad Robin;
- `crosses` and `casts` in a double figure eight;
- head couples (ruled on 13 December 2026 and implemented in v2);
- mirror figures;
- a citation for Antony's Database;
- set shapes as destinations (ruled on separately, above).

The maintainer held the one-sided set for a version bump after the
assessment. Holding the other taxonomy changes for the same bump was this
ADR's call (§9.7), until the maintainer ruled on 12 December 2026 that all
of them ship together in v2, in the next release (above), and confirmed the
same day that the assessment is done. Spiral opened ECD taxonomy v2 (above); `crosses` and
`casts` joined it
([#2863](https://github.com/ibanner56/CallersCompendium/issues/2863)), and so
did the destinations
([#2860](https://github.com/ibanner56/CallersCompendium/issues/2860)), a
balance's shape
([#2809](https://github.com/ibanner56/CallersCompendium/issues/2809)), the
double Mad Robin
([#2862](https://github.com/ibanner56/CallersCompendium/issues/2862)), the
containers' destination
([#2875](https://github.com/ibanner56/CallersCompendium/issues/2875)), the
head couples ([#2864](https://github.com/ibanner56/CallersCompendium/issues/2864)), a
set to one side
([#2850](https://github.com/ibanner56/CallersCompendium/issues/2850)) and
mirror figures
([#2829](https://github.com/ibanner56/CallersCompendium/issues/2829)). The
others are not implemented yet, and join v2 while it is unreleased
(CONTRIBUTING.md, "Versioned formats").

### What changed when the line reader met a lead with a distance (10 December 2026)

The maintainer opened a second question (§9.6): the shape of `lead`, which
has no distance, although callers write "lead up a double". It is to be put to
ECDDB's maintainers before it is answered. Until then the line reader keeps
"lead up a double" as source text.

### What changed when an open question was added (10 December 2026)

The maintainer raised a new question after acceptance: whether the figure
list needs headings or part markers (§9.5). It is open, and will be followed
up with ECDDB's maintainers.

### What changed when cast was aligned with contra (19 November 2026)

Contra gained a `cast` movement of its own in contra taxonomy v40 (issue
[#770](https://github.com/ibanner56/CallersCompendium/issues/770)). The
maintainer decided that ECD's `cast` takes the same parameters from the
start, so that a contra-imported English dance re-reads one to one (§12,
F5). The answers are in §9.4, and the sections they changed are:

- **`cast` has no `where`** (§7.5). Its `direction` is `left`, `right`, `up`
  or `down`, where `left` and `right` are the shoulder turned over, not a
  side of the set. It gains `places` ("cast down one place"), and its
  `destination` can be the top or bottom of the set. "Cast around 2s" is
  `whom`, and "cast off" is down one place.
- **A shoulder is always shown and never assumed** from the dancers' role
  (§7.5).
- **A hand cast is a `gate`**: `hand_cast` is an alias of `gate` that pins
  nothing and is listed as a movement of its own (§7.2).

### What changed when one caller's notes were checked (19 November 2026)

While the registry was being built, it was checked against one caller's
own notation for her dances, as a data point for which figures callers use
in practice (not as a template). Figures it uses that this ADR didn't cover
were put to the maintainer, whose answers are in §9.3. The registry gained:

- **`pull_by`**, **`hey_for_six`**, **`petronella`** and **`contra_corners`**
  as movements (§7.3, §7.4, §7.5).
- **Cloverleaf** as a value of `turn_single`'s side (§7.2).
- **Push or draw** on `poussette`, as its `style` (§7.5).
- **"Chase"** as a name for a single-file `circle` (§7.3).
- Wheel around, loop, side step, serpentine change, hole-in-the-wall cross
  and "meet" stay source text for now (§10). (Since ruled: wheel around,
  loop and hole-in-the-wall on 13 December 2026, and "meet" is not a
  figure; §9.7.)

### What changed when the last open points were answered (19 November 2026)

Acceptance left eleven points open. The maintainer answered them all the
same day. Each answer is recorded in §9.1 in the maintainer's own words,
and the sections it changed are:

- **An unstated `who` is `["unspecified"]` again** (§5.2, §5.3, §8). This
  reverses the answer to Q1, so that R2 has no exception for `who`. The
  editor suggests `everyone` when someone enters a dance by hand.
- **"A double" is stored when the source gives no distance**, and the
  editor suggests it (§7.5). It is the one exception to R2, which the
  maintainer confirmed (§9.1, point 3).
- **Each dance form has its own dialect**, with everything a contra dialect
  has today (§12, S1 and S3).
- **The proper/improper checkbox and the new formation shapes are for ECD
  only.** Contra's shapes don't change. ECD has no Becket circle. It had no
  Sicilian circle either, until a later answer added one (§9.2, point 5).
- **Gendered role terms are never offered**, not as a preset or as a
  choice, and not stored (§2, §4, §8.3); a caller's own dialect may use
  them (§9.1, point 7). Where a quoted source uses one, this document gives
  the default dialect's term in square brackets instead (§3).
- **`set_and_link` takes no parameters**: no `who`, because everyone
  dances it at once, and no `tandem` flag, because everyone does the thing
  all the time (§7.1, §9.1 point 4).
- **`leftFile` and `rightFile`** are the left-hand and right-hand lines as
  the caller sees them, facing down the hall (§6.2).
- **"Pothooks"** is an alias of `chevron` (§7.5).
- **"Set forward"** is a `set` with `where = forward` (§7.1).
- **In `right_left_through`**, `who` names the four dancers who take part
  (§7.5).
- **Heywood's "Back to back for four"** is not supported (§10).
- **The new-dance form setting syncs** (§12, S2).

### What changed on acceptance (19 November 2026)

The maintainer answered every open question and made the implementation
decisions in §12. Each answer is recorded in §9, with the maintainer's own
notes quoted. The sections those answers changed are:

- **Turns are three movements again** (Q12): `hand_turn` (one hand),
  `two_hand_turn` and `arm_turn` (§4, §7.2). This reverses the merge made in
  the 18 November revision.
- **An unstated `who` is `everyone`** (Q1, §5.2, §5.3). The maintainer
  reversed this after acceptance (§9.1).
- **Defined, where the draft left them open** (§7): `lead`, `cast`,
  `change_places`, `grand_chain`, `galop`, `bend_line`, `chevron`,
  `mirror_hey`, and the hey family as separate movements (Q4). `set_and_link`
  is defined in part (Q9). `line` is not a movement (Q10).
- **The star takes no grip** (Q13e), and **the turns, `cross` and
  `fall_back` gain parameters** (Q13d).
- **New selectors**: `ends`, `middles`, `leftFile` and `rightFile` (Q2, Q14).
- **Stored values are camelCase**, as contra's are (§6.1, §12).
- **The dance record, settings and screens** are decided in §12.

### What changed in the 18 November revision

The first round of review asked for stated requirements, a definition of
"movement" and of "figure", and pointed out that *The Farmer's Joy* lost the
meaning of "and back". This revision answers those points. Section numbers
are unchanged, so earlier references still find the same topic, but §5.3,
§5.4 and §5.6 now say something different from the draft. The maintainer's
decisions behind this revision are recorded in the description of the pull
request that made it.

- **Requirements are stated** (§1.1). Complete coverage of every dance is not
  one. Losing or changing anything the source states is ruled out.
- **"Movement" is defined** (§4) as a pattern of travel. Hand, arm and
  two-hand turns became one movement, `hand_turn`, with their familiar names
  as aliases. Acceptance reversed that merge (Q12). Gate, swing and shoulder
  round stay separate, and §4 says why.
- **"Figure", "step" and "line" are defined** (§4). "Set and turn single" is
  one line: a `sequence` of two steps (§5.4, §5.6). The draft stored it as
  two lines.
- **"And back" is kept.** Every movement in which dancers travel can carry a
  stated `destination` (§6.4). *The Farmer's Joy* is re-encoded (§8.1). This
  answers Q3.
- **Not stating a value is separated from what words carry** (§5.3). Wording
  such as "and back" or "to place" is stored. Only what the source leaves out
  is `unspecified`.
- **Timing is entered and shown in bars** (§5.5). A sequence can give one
  span of bars for several actions.
- **Stored movement IDs carry an `ecd_` prefix** (§5.1).
- **"Up a double" is defined**, as `forward_and_back` (§7.5).
- **"Gypsy" is no longer an alias.** It is a discouraged term (§7.2).
- **Import is aimed at ECDDB** (§2). Heywood's catalogue and the UpaDouble
  videos remain evidence, not import sources.
- **Evidence from contra book transcriptions** is added (§3).
- **Two new questions**: extents defined by a goal (Q15) and half bars in
  triple time (Q16).
