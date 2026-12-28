# Research: The Caller's Box data survey

*Roadmap item 1.3 · surveyed 2026-07-10 from `ibiblio.org/contradance/thecallersbox/`*

The Caller's Box (TCB) is the largest contra dance collection: **16,874 dances**
(DB update 2026-06-25). Volunteer project — **Chris Page** (data curation, since
2010) and **Michael Dyck** (code, search, hosting at ibiblio/UNC). Live since 2018.
The web DB is extracted from Chris's personal desktop database, which is not public.

<!-- section-index -->
> **Section index.** This document is long: read the section you
> need rather than the whole file. Follow the
> anchor. Keep this index current when you add or retitle a section.

- [Key findings](#key-findings)
- [Record format (JSON)](#record-format-json)
  - [Example (id=1, "The Nice Combination", Gene Hubert, CC-BY-NC)](#example-id1-the-nice-combination-gene-hubert-cc-by-nc)
- [Notation conventions (documented in Brief-glossary.htm / Glossary.htm)](#notation-conventions-documented-in-brief-glossaryhtm--glossaryhtm)
  - [Compound figures — `(beats) Name:` with indented children](#compound-figures--beats-name-with-indented-children)
  - [Grand right and left & flutterwheel — compound shorthands (2026-07-31, issue #295)](#grand-right-and-left--flutterwheel--compound-shorthands-2026-07-31-issue-295)
  - [Residual variance to handle in the snapshot pipeline](#residual-variance-to-handle-in-the-snapshot-pipeline)
  - [Figure-line sample: mad robin & butterfly whirl (2026-07-31, issue #295)](#figure-line-sample-mad-robin--butterfly-whirl-2026-07-31-issue-295)
  - [Gate lines (surveyed 2026-07-31 over the full 24,107-dance mirror)](#gate-lines-surveyed-2026-07-31-over-the-full-24107-dance-mirror)
- [Search capabilities (hints at internal schema)](#search-capabilities-hints-at-internal-schema)
  - [Title punctuation and query encoding (verified live 2026-10-08)](#title-punctuation-and-query-encoding-verified-live-2026-10-08)
  - [Results-page markers and paging (verified live 2026-08-06, issue #845)](#results-page-markers-and-paging-verified-live-2026-08-06-issue-845)
- [Permissions & rehosting (critical)](#permissions--rehosting-critical)
  - [Wave-balance corpus census (2026-07-31, issue #295)](#wave-balance-corpus-census-2026-07-31-issue-295)
  - [Figure-line census: courtesy turn (2026-07-31, taxonomy v23)](#figure-line-census-courtesy-turn-2026-07-31-taxonomy-v23)
  - [Figure-line census: walk forward (2026-08-01, issue #733)](#figure-line-census-walk-forward-2026-08-01-issue-733)
  - [Figure-line census: chain/promenade/right_left_through annotations](#figure-line-census-chainpromenaderight_left_through-annotations)
  - [Figure-line census: the remaining annotation drop (2026-08-04, issue #744)](#figure-line-census-the-remaining-annotation-drop-2026-08-04-issue-744)
  - [Figure-line census: cast (2026-11-19, issue #770, taxonomy v40)](#figure-line-census-cast-2026-11-19-issue-770-taxonomy-v40)
- [Open questions](#open-questions)
- [Coverage figures: correction (issue #769, 2026-08-04)](#coverage-figures-correction-issue-769-2026-08-04)
<!-- /section-index -->

## Key findings

1. **There is a per-dance JSON export**: `dance.php?id=NNNN&format=JSON` (since
   2020). No bulk export/API. Full collection requires iterating ids 1–~19,600
   (sparse; ~16.5% missing, "no dance with id=N" response for gaps).
2. **Notation is highly normalized by design** — far better than we assumed. The
   project's explicit goal is a shared searchable language; changes are applied
   globally (e.g. the Oct 2025 global gypsy → "shoulder round" rename). Figures are
   likely **machine-parseable into our structured model** with a rules-based parser
   plus a manual-review queue, rather than requiring heavy freetext sanitization.
3. **Permissions are per-dance and author-controlled** — this is the central
   constraint on rehosting (see below).

## Record format (JSON)

Fields: `ID, Name, Authors[], InterpretedBy[], Permission, Status, BasedOn[],
FormationBase, FormationDetail, Progression, Direction, Mixer?, Virtual?,
PhraseStructure, Music[], Tunes[], phrases[{name, figures[]}], CallingNotes[],
Appearances[{source,p,lo,vol,no,altnames}], OtherNames[], Videos[],
VirtualVideos[], VariantVideos[], VariantVirtualVideos[]`.

- `Status` may be `Deprecated`/`Broken` (author disavows / dance doesn't work).
  The export writes them in lower case (`deprecated` 8, `broken` 1, blank 163
  in a 172-dance sample taken 2026-12-04: every 97th id from 7, plus ids 1,
  8206 and 19001). The adapter
  maps them to `DanceStatus` (design/imports.md §1).
- `Videos[]` and the other three video lists hold `URL` optionally followed by
  `{variant description}` (variant lists), `<note> text` (`with walkthrough`)
  and `<r> +`/`<r> s`/`<r> -`. TCB's own page shows the URLs only, numbered,
  so the meaning of `<r>` is not published.
- `Appearances[]` entries also carry `date`, `notes[]` and `link` (an absolute
  URL), beyond the keys listed above. `lo` is a location *relative to* an
  address TCB holds per source and does not export: the HTML page for id
  19001 renders `{"source": "website contradb.com", "lo": "2443"}` as
  `http://contradb.com/dances/2443` and `"lo": "#page=37"` as a PDF URL ending
  `#page=37`. In the sample, 130 of 273 appearances had a relative `lo` (30
  of them ContraDB dance ids, which the adapter does link), 42 a bare
  fragment, 101 none, and none an absolute one; 6 had a `link`.
- `Mixer?` is `"Yes"` or `""` (the only two values in the mirror: 830 `"Yes"`,
  19,686 `""`). It **is** read on import (issue #732): it sets `Dance.mixer`, with
  a formation-based fallback for Circle/Scatter Mixer records whose `Mixer?` is
  blank — see design/imports.md for the inference rule and its Sicilian Circle
  exclusion. `Virtual?` remains unread (no model field yet).
- `PhraseStructure` empty = default `4*8*2`; else e.g. `6*8*2` for 48-bar. A formula may be
  followed by one parenthesised note, as in Hardiman the Fiddler (id 8206), `4*4*3 (slip jig)`:
  the adapter stores `4*4*3` and puts the note in the calling notes as `Phrase structure note: …`.
- **`License` (e.g. CC-BY-NC on some dances) appears only in HTML, not JSON** — a
  snapshot pipeline that cares about licenses must scrape HTML too.
- HTML pages are `windows-1252` encoded; JSON is the cleaner source (no gloss-link
  markup in figure text).

### Example (id=1, "The Nice Combination", Gene Hubert, CC-BY-NC)

```
A1: (4) Neighbor balance / (12) Neighbor swing
A2: (6) In a line of four, go down the hall (M1-W2-M2-W1) / (2) Neighbor turn as
    couples / (6) ...go up the hall (W2-M1-W1-M2) / (2) Bend the line
B1: (6) Circle left 3/4 / (10) Partner swing
B2: (8) Ladies chain to neighbor / (8) Star left 1
```

## Notation conventions (documented in Brief-glossary.htm / Glossary.htm)

- Every figure line: `(beats) text`. `(0)` = formation label, no beats.
- People: `N` neighbor (`N2`/`N3` future, `N0`/`N-1` past), `P` partner, `M`/`W`
  role, `S` shadow, `C1..C3` corners, `O` opposite, `TB` trail buddy, `1`/`2`
  ones/twos, `1CC/2CC` contra corners, `SRN` same-role neighbor. Since
  taxonomy v41 (#2907) `O`/`ON` read as `oppositeNeighbors`, `N5` as
  `fifthNeighbors`, and `TB` as `trailBuddies` in a four-face-four or
  three-face-three and `shadows` in any other stated formation.
- Operators: `;` then · `,`/`||` while (a literal `while` also appears in
  prose, e.g. `long lines … while N2 neighbor roll away (…)`; the importer reads
  the core+modifier pairings, #1415, and as a meanwhile `<role> balance while
  <move>` and any line both sides of which read) · `[]` who does it · `()` detail ·
  `~` partial hey pass (on a hey's last pass the importer keeps it as the note
  `last pass partial`) · `//` either-or (the importer reads the first
  alternative and keeps the rest as its note) · `&` in fractions (`1 & 1/2`) ·
  `" "` spoken vs `' '` literal-from-source.
- Rotation amounts: allemandes in quarters (`allemande left 1 & 1/2`), circles/
  stars in full turns (`Circle left 3/4`), heys in fractions with pass lists
  (`Hey 1/2 (WR;PL;MR;N2L~)`). Thirds and eighths also occur (`Star left 7/8`,
  `Ones allemande right 1 & 2/3`); the importer rounds these to the nearest
  quarter and keeps the source amount as the figure's note
  (`docs/design/imports.md`).
- Formation vocabulary (controlled, complete list on the search form): Duple Minor
  {Improper, Becket, Proper, Indecent, Reverse-progression improper, Progressed
  improper, Cross, Other}, Triple Minor, Three/Four Facing, Solo/Singlet/Doublet/
  Triplet/Quadruplet, Longways 5+, Circle Mixer, Circle of Threesomes, Sicilian
  Circle, Scatter Mixer, Grid Contra/Square, Zia, other.
- Progression: None/Single/Double/Triple/Quadruple/More/Virtual/Other-Weird.
- No difficulty/level field exists.

### Compound figures — `(beats) Name:` with indented children

A figure line ending in a **colon** whose beats are followed by **indented**
child lines is TCB's way of writing one named figure as its component
sub-figures; the children's beats **sum to the parent's**. The children are the
*definition*, not extra choreography. Verbatim example from *Right Where We
Belong* (Isaac Banner, id 19001) A1:

```
(6) Revolving door:
     (4) Partner star promenade 1/2 (WR)
     (2) Women allemande right 1/2
(10) Neighbor swing
```

`Revolving door` (6) == `Partner star promenade 1/2` (4) + `Women allemande
right 1/2` (2); A1 total = 6 + 10 = 16. The import parser must **collapse** such
a unit to the single parent figure carrying the parent's beats (see
`docs/design/imports.md` → *Compound figures*) — counting the children
separately would inflate the section's beat total. When the parent is a
shorthand the taxonomy does NOT model but every child structures, the parser
emits the **children** instead (#295) and keeps the parent's name in a note —
see *The decomposition rule is general* below; the children's own beats already
total the parent's, so the section total is identical either way.


### Grand right and left & flutterwheel — compound shorthands (2026-07-31, issue #295)

Both are represented as **sequences of moves the taxonomy already has**, so
neither adds a `MoveDef` and `contraTaxonomyVersion` is unchanged.

#### Decisive evidence: *334* by Diane Silver, in both databases

The same dance is transcribed in TCB (**#10042**) and ContraDB (**#3403**). TCB
writes the shorthand; ContraDB writes the decomposition:

| | TCB #10042 | ContraDB #3403 |
|---|---|---|
| A1 | `(4) N1 neighbor balance (RH)` · **`(4) Grand right and left (N1R;N2L)`** · `(4) N3 neighbor balance (RH)` · `(4) N3 neighbor box the gnat` | `[6] 1st neighbors balance & pull by right` · `[2] 2nd neighbors pull by left` · `[8] 3rd neighbors right hand balance & box the gnat` |
| A2 | **`(4) Grand right and left (N3R;N2L)`** · `(12) N1 neighbor swing` | `[2] 3rd neighbors pull by right` · `[2] 2nd neighbors pull by left` · `[12] 1st neighbors swing` |

A2 is the clean comparison (no balance folded in): TCB's **4 beats over 2
passes** is ContraDB's **2 + 2**, dancer-for-dancer and hand-for-hand. ContraDB's
figure index (~61 figures, fetched 2026-07-31) contains **neither** a
grand-right-and-left **nor** a flutterwheel, but does contain `pull by dancers`
and `pull by direction`.

#### Pass-code vocabulary (`Glossary.htm`, verbatim)

- **Neighbors** — "Your current neighbor is N1. Your next neighbor in the
  direction of progression is N2. This is followed by N3, N4, and so forth. Your
  previous neighbor is N0. The neighbor before that is N-1."
- **Shadows** — "Shadow S1 is the first shadow you encounter one hands-four away
  from your partner. S2 is one hands-four beyond that, and so forth… There is no
  shadow S0. That'd be your partner."
- **Partners (mixers)** — "Your current partner is P1. The next partner in your
  direction of progression is P2, then P3, and so forth. Your previous partner
  is P0."
- **Corners (square)** — "The non-partner next to you is your corner C1… The
  person across from you ("opposite") is your corner C2. The remaining person is
  your corner C3. … A standard grand right and left is notated
  `(PR;C3L;C2R;C1L)`."
- **First/second corners** — a SEPARATE glossary entry: "A convention from proper
  English Country Dance. First corners are man one and woman two. Second corners
  are woman one and man two."

The last two entries are why `C1`–`C3` were long **not** mapped: `ParamVocab`'s
`firstCorners`/`secondCorners` model the ECD *First/second corners*, a different
relationship from TCB's square corners. Since taxonomy v38 they are mapped
(#1975): the maintainer ruled that a square's corner is a contra first corner,
and added `opposites` and `thirdCorners`, so C1, C2 and C3 are `firstCorners`,
`opposites` and `thirdCorners`. `C4`+ is still declined.
`P0`, `P2`–`P5` have vocabulary tokens (taxonomy v24, issue #732) and the
importer now maps them (issue #732, PR E). `P6`+, every `P-n`,
`N6`+/`N-1`/`S3`+ have no token, and `Ph*` (phantoms) / bare `R`/`L` name no
representable dancer — every one of those declines the whole line to
`custom`. (`N5` and `TB` map since taxonomy v41, #2907, `TB` only in a dance
that states its formation.) (Since the maintainer's
rulings of 2026-12-11, a list of bare `R`/`L` after `In columns across the
hall,` reads as pull-bys that name no dancer, a grand right and left is a
sequence titled "Grand right and left", and a 10-count one of four passes
sharing its phrase with one 6-count figure is read at 8, the other figure
taking the remainder; see `docs/design/imports.md`. The measurements below
predate all three.)

#### Corpus measurements (full local TCB mirror, 24 107 dance files / 152 589 figure lines)

**`grand right and left`: 353 lines**, of which **157 decompose** to
`pull_by_dancers` sequences (128 before issue #732 PR E; +29 from P-series).
Top decodable shapes among the original 128 (N/S-series only):
`(N1R;N2L)` 32 · `(N3R;N2L)` 26 · `(S2R;S1L)` 15 · `(N1R;N2L;N3R)` 14 ·
`(PR;S1L;S2R)` 9 · `(N2R;N3L)` / `(N1L;N2R)` / `(N4R;N3L)` 4 each. The 29
new P-series shapes are documented in the PR E section below; the commonest
P-shapes by occurrence are `(P1R;P2L;P3R;P4L)` (21 occurrences — all
beats-blocked, not decomposing) and `(P1R;P2L;P3R;P4L;P5R;P6L)` (10
occurrences — out-of-range `P6`, still unmappable). The 29 that actually
decompose are distributed across P-series shapes with beat counts divisible by
their pass count. The 196 declines break down as:

| reason | lines | detail |
|---|---|---|
| unmappable pass code | 115 | square corners `C1`–`C7` 55 (`C1`–`C3` map since taxonomy v38, #1975; not re-measured) · mixer partner series `P6`+/`P-n` 18 · out-of-range neighbors `N5`+/`N-n` 25 (`N5` maps since taxonomy v41, #2907; not re-measured) · bare `R`/`L` with no dancer 11 · out-of-range shadows `S3`+/`S-n` 5 · trail buddy `TB` 1 (maps since v41 where the dance states its formation) |
| leftover prose outside the pass list | 56 | a second parenthetical 17 · a `[…]` qualifier 16 · other prose/`;`-tail 9 · `Progressive grand right and left` 8 · `Same-role grand right and left` 6 |
| no pass list at all | 3 | |
| degenerate list (`(N1R)`, `(N1R;;N2L)`) | 2 | |
| beats do not divide by the pass count | 20 | 1 original `(8) Grand right and left (N0L;N1R;N2L)` (3 passes, 8 beats) · 19 newly-surfaced P-series lines of the shape `(10) Grand right and left (P1R;P2L;P3R;P4L)` (4 passes, 10 beats) |

*(Before PR E: 128 decompose / 225 decline / 163 unmappable-pass-code /
P-series 66 / beats 1. Counts measured with the real adapter over the full
corpus at commit `5b05c4b3`; each line counted once, tie-broken by the first
unmappable code in the decoder's own order. One corpus line —
`(8) Grand right and left (TBR;L;R;L)` — qualifies for both trail-buddy and
bare-R/L; under this methodology it is counted as trail-buddy.)*

The **48 P-series pass-list lines** that left the unmappable bucket break into
three outcomes: **29 decompose** (pass-code mapping succeeds and beats divide
evenly), **19 surface in the beats-blocked row** (pass-code mapping now
succeeds, but 10 beats over 4 passes does not divide — the code check previously
fired first and hid the real blocker), **0 remain P-alone-blocked**. The 18 that
stay in the unmappable bucket each contain an in-range P code *and* an
out-of-range `P6` or `P-n` in the same list; since decomposition is
all-or-nothing, the out-of-range code still declines the whole line.

Beats vs. pass count over the **177 lines** that reach the beats check: **157 of
177 divide evenly** (all 20 exceptions fail); the 20 that do not are the 1
original N-series line plus the 19 newly surfaced P-series ones described above.

**Prose-figure lines containing a `P` token (issue #732 PR E, measured at commit
`5b05c4b3`).** Every figure line in the full corpus that contains at least one
`P`-prefixed dancer code (`P0`–`P5`, `P1`, etc.):

| population | lines before | lines still custom | newly structured |
|---|---|---|---|
| any `P` token | 1 956 | 771 | **1 185** |
| `P1` token | 929 | 374 | **555** |
| `P1` and no other in-range `P` | 916 | 368 | **548** |

The prose path is the main gain — **1,185 lines** become structured, of which
**548** involve only the current-partner `P1` mapping. The grand-right-and-left
path adds a further 29 lines. What still declines: ~89 mid-line `to P2` /
`face P2` forms whose trailing `partner` qualifier leaves leftover prose; the
deliberately-unmapped "new partner" prose forms (~95 lines in mixers); and any
line whose remaining constructs cannot be structured regardless of the P mapping.

**`flutterwheel`: 143 lines, 143 of them compound parents TCB decomposes
itself.** The children are always an allemande plus a star promenade, summing
exactly to the parent:

```
(8) Neighbor flutterwheel:
     (4) Women allemande right 1/2
     (4) Neighbor star promenade 1/2 (WR) (hand-in-hand with neighbor)
```

Variants seen: `Partner` 53 · `Neighbor` 29 · `Partner reverse` (men allemande
LEFT) 23 · `Neighbor reverse` 8 · `(along the set)` · `[with N2]` ·
`N2`/`N3 neighbor` · `Shadow` · `[Top two couples]` bracket prefixes · 6-beat
parents splitting `(2)+(4)` · and a `(7-12)` beat SPAN. Two
`(12) Grand partner flutterwheel:` blocks have a `(4) Women star right 1/2`
child that did not structure when this was measured, so they stayed
whole-custom. *(That child reads as a `star` now, so it no longer blocks
them; the two blocks were not re-measured.)*

`Glossary.htm` on **Flutterwheel**: "When facing across, the right-hand people
(typically the women) right-hand turn 1/2 to the other side… They then continue
to the other side, centers letting go of right hands and bending the line to
face across." · *History*: "This is an MWSD square dance figure. It appears often
in MWSD contras but has never successfully made the leap to traditional
contras." · *Notation*: "While one of the pieces is listed as a star promenade,
that's only a loose approximation of the hand-hold. There is no butterfly
whirl." — i.e. TCB's own children are an approximation TCB chose, which is
exactly what we re-emit.

#### The decomposition rule is general: 877 blocks across 81 parent names

Flutterwheel motivated the rule, but "unknown parent + every child structures"
is a property of TCB's compound convention, not of one figure. Measured over the
full mirror, the compound blocks split as:

| block class | blocks | behaviour |
|---|---|---|
| parent structures to a taxonomy move | 110 | **unchanged** — collapse to the parent (`revolving_door`, …) |
| parent does not structure, ALL children do | **877** | emit the children (#295) |
| parent does not structure, some child fails | 788 | **unchanged** — one whole-custom parent |

The 877 span 81 distinct parent names. The largest families, with a verbatim
corpus block each:

| parent shorthand | blocks | example (dance) |
|---|---|---|
| `interrupted square through 2` / `… 4` (+ `[with …]`) | 331 | `(8) Interrupted square through 2:` → `(4) Partner balance (RH)` + `(4) Square through 2 (PR;N1L)` (#19238) |
| `modified right and left through with partner/neighbor` | 141 | `(8) Modified right and left through with partner:` → `(4) Pass through across (N3R)` + `(4) Partner California twirl` (#6523) |
| `flutterwheel` (all variants) | 135 | `(8) Neighbor flutterwheel:` → `(4) Women allemande right 1/2` + `(4) Neighbor star promenade 1/2 (WR)` (#6489) |
| `open ladies/gents chain to partner/neighbor` | 66 | `(8) Open ladies chain to neighbor:` → `(4) Women allemande right 1/2` + `(4) Neighbor allemande left 3/4` (#6165) |
| `georgia rang tang` | 47 | `(16) Georgia Rang Tang:` → 4 children: allemande, pass, allemande, pass (#300798) |
| `hey along sides` | 34 | `(16) Hey along sides:` → 4 children: pass through, shoulder round, pass through, shoulder round (#6000) |
| `allemande x`, `catch all eight`, `corner trade 2`, `do paso`, `dixie style to a wave`, `ones reel up the set`, `vicious circle`, `modified revolving door`, … | ~123 | `(10) Catch all eight:` → `(4) Neighbor allemande right 1/2` + `(6) Neighbor allemande left 1 & 1/4` (#11487) |

Because the rule is this broad, the parent name is **preserved verbatim
(post-scrub) as a note on the first emitted child**. The qualifiers carry real
choreographic meaning — "interrupted", "modified", "open" — and `Georgia Rang
Tang` / `Catch all eight` are names a caller searches for, so dropping them would
be a genuine fidelity loss even though the movement is fully expressed by the
children. `Modified revolving door` (#19305) is the sharpest illustration: the
bare `Revolving door` collapses to the taxonomy move, while the "Modified"
variant decomposes and keeps its name in the note.

*Since container titles:* the name is now kept as the **title of one
sequence** holding the children (`Modified revolving door - …`) when the block
has two to four figures that come through the cross-line merge untouched and
fit the phrase of the dance they start in (the longest phrase before
23 November 2026), and the name fits a title. The first-child note above is the fallback for every other block
(`Interrupted square through 2`, whose balance child folds into its square
through, is one). See [imports.md](../design/imports.md) §1.

Whole-corpus effect of #295 (grand right and left + the general compound rule),
measured with `tool/tcb_coverage.dart` on the same mirror before and after:
**75.09% → 76.24%** of figure lines structured.


### Residual variance to handle in the snapshot pipeline

Pre-1900 historical transcriptions (special conventions, own FAQ section); free-text
`CallingNotes`/`FormationDetail`/variant descriptions; ad-hoc `[bracket]`
clarifications; non-default phrase structures; encoding quirks.

### Figure-line sample: mad robin & butterfly whirl (2026-07-31, issue #295)

Method: 900 random dance ids fetched via `dance.php?id=N&format=JSON`
(517 returned data; the documented ~16.5% id gaps account for only part of
the rest), yielding
**5,147 figure lines**. Used to source the taxonomy-v20 param enrichment.

| move | lines | share | states a direction | states the other fact |
|---|---|---|---|---|
| `mad robin` | 24 | 0.47% | 24/24 | 24/24 state an "around `<target>`" (neighbor 17, partner 7) |
| `butterfly whirl` | 18 | 0.35% | 18/18 | 18/18 name the pair (partner 13, neighbor 3, N2 neighbor 2) |

Attested wordings: `Mad robin clockwise around neighbor`, `Mad robin
counterclockwise around partner`, `Mad robin clockwise around neighbor N2`,
`Mad robin clockwise 1 & 1/2 around neighbor`, `Partner butterfly whirl
counterclockwise`, `N2 neighbor butterfly whirl clockwise`. A rotation amount
appears on 2/24 mad robin and 4/18 butterfly whirl lines. Note both N-tag word
orders occur — `around neighbor N2` and `N2 neighbor …` — for the same
relationship.

`Glossary.htm` is the controlled-vocabulary authority for what those words mean:

- **Mad robin** — "A sideways do-si-do / seesaw… While facing one person, you
  travel in an oval **around the person at your side**." · Notation: "**Who you
  go around is listed.** A clockwise mad robin begins with the left-hand person
  going in front, the right-hand person going behind." · Defaults: "The person
  you face is across the set. You are travelling around the person on the side
  of the set."
- **Butterfly whirl** — "Two people face the same direction, with nearest arms
  on each other's back, and **rotate clockwise or counterclockwise** about a
  common center. One person is going backwards. This typically follows a star
  promenade."

Both facts are therefore TCB *notation*, not caller flourish — which is what
justifies modeling them even though ContraDB's `libfigure` models neither (see
the v20 note in `docs/design/figure-taxonomy.md`). Critically, TCB's "around
`<X>`" is the pair you ORBIT, whereas ContraDB's mad robin `who` is the pair
that steps IN FRONT: different concepts, so they map to different params.

### Gate lines (surveyed 2026-07-31 over the full 24,107-dance mirror)

186 figure lines contain a gate. TCB and ContraDB describe the SAME figure from
opposite ends, which is why they merge cleanly into one taxonomy move (v22):
ContraDB states how a gate ends and never its amount; TCB states the rotation
sense and amount and never a facing.

- **Rotation sense** — `counterclockwise` 77, `mirror` 75, `clockwise` 34.
  `mirror` (the two-couple gate) has no ContraDB equivalent at all.
- **Turn amount** — `1` x96, `1 & 1/4` x34, `1/2` x27, `3/4` x16, `1/4` x6,
  absent x7.
- **Beats** — 8 x122, 4 x33, 6 x15, 2 x13, 3 x3. (Not the fixed 8 ContraDB
  pins.) The three 3-beat lines (#6819, #20257, #19476) are all the SAME real
  pattern rather than typos — a 6-beat compound split evenly into 3 + 3:
  `(6) Modified right and left through with partner:` →
  `(3) Pass through across (NR)` + `(3) Partner gate counterclockwise 1/2`.
- **Subject** — the *pairing*: `Neighbor`, `N0`/`N1`/`N2`/`N3 neighbor`,
  `Partner`, `P1 partner`, `Shadow`, `Same-role neighbor`. This is NOT
  ContraDB's subject, which names the side that backs up and whose chooser
  cannot even hold `neighbors`/`partners` — hence the separate `pair` slot.
- **Which side moves lives in a trailing parenthetical**, on 82 of the 186
  lines: `(ones forward)` x46, `(twos forward)` x13, `(men stay put)` x4,
  `(M1+W2 forward)` x4, `(ends forward)` x4, `(woman one and man two forward)`
  x2, `(threes forward)` x2, and singletons `(women are posts)`,
  `(centers are posts)`, `(twos and fours forward)`, `(ones and threes
  forward)`, `(women forward)`, `(twos split ones)`. This is the same fact
  ContraDB encodes in its subject/object split. A `"<dancers> forward"`
  annotation whose dancers resolve to a set we model (60 of the 82) maps onto
  the merged move's `whom`, which means precisely "walks forward". The rest are
  preserved verbatim as a note: the **stationary** phrasings
  (`(men stay put)`, `(women are posts)`, `(centers are posts)`) fit neither
  `whom` (walks forward) nor `who` (backs up — also moving), and the remaining
  "forward" phrases name sets we do not model.
- **TCB never states a cardinal ending facing for a gate.** The only "to face"
  wording found names a *dancer* (`to face N2`), not a direction.

## Search capabilities (hints at internal schema)

Substring search on title/author; controlled formation + progression filters;
positive/negative figure-line matching with any/all modes; **per-phrase (A1..B2)
figure search** (2023). Matches our roadmap search requirements almost 1:1.

### Title punctuation and query encoding (verified live 2026-10-08)

Title search matches punctuation exactly, and the catalogue stores only ASCII
`'` and `"`: `?title='` matches 2,713 dances and `?title="` 38, while `’` `‘`
`“` `”` `–` `—` `…` `` ` `` and `´` each match **0**, whether sent as UTF-8
or as their windows-1252 bytes. Ellipses are spelled `...` (13 matches).
`buildCallersBoxSearchUrl` therefore folds typographic punctuation to ASCII
(`foldTitlePunctuation`) before sending, so `Rory O’More` finds `Rory O'More`.

Accented letters are matched as **windows-1252** bytes: `?title=%E9` matches
5 dances (`Déjà vu`, `PokéCon`, …) and the UTF-8 `%C3%A9` matches 0. Case-folding
is ASCII-only: `d%E9j%E0` finds `Déjà vu` but `D%C9J%C0` finds nothing (ASCII
title, author and figure-line matching ignore case: `GENE HUBERT` and
`gene hubert` both match 178, `SWING` and `swing` both 14,657). Every accented
letter TCB stores is lower-case: probing all 34 accented capitals and 35
accented small letters of windows-1252 as `title=` and `author=` matched no
capital at all; titles use `à á ä æ è é î ñ ö ø ü ß` (33 matches) and authors
only `é ö` (7). So
`buildCallersBoxSearchUrl` lower-cases title, author and figure lines and
form-encodes them in windows-1252, the page's charset, rather than the UTF-8
`Uri.https` would produce. A character windows-1252 lacks is sent as `&#N;`,
which is what a browser submits through TCB's own form.

Neither TCB nor ContraDB folds accents: `Deja vu` does not find `Déjà vu`, and
ContraDB's `malort` does not find `Rory Malört`. ContraDB does case-fold
accented letters (`MALÖRT` finds it) and accepts UTF-8, so it needs no
encoding change.

### Results-page markers and paging (verified live 2026-08-06, issue #845)

The HTML results table carries three leading icon `<td>`s per row, whose legend
the page publishes verbatim:

```
&#x24bb; = we have permission to show the dance's figures
&#x24c1; = we have a link to a source for the dance's figures
&#x24cb; = we have one or more links to videos of the dance
```

They are independent, and an absent marker is an **empty cell**, not a missing
one. Only `Ⓕ` (U+24BB) implies the figures will be served: `Ⓛ` (U+24C1) says
only that an *external* source is known, so an `Ⓛ`-only row is still a `search`
-tier dance. Spot-checked against the JSON endpoint — id 5419 carries `Ⓛ` and no
`Ⓕ` and reports `Permission: search` with zero phrases; id 12037 carries `Ⓕ` and
reports `Permission: full` with four.

Rate on a live result set: `?title=moon` returns 50 rows of which 14 (28%) lack
`Ⓕ`; the full 68-row set has 21 (31%). Consistent with the corpus figure below
(12,001 `full` of 16,874 fetched, ≈29% non-`full`).

Because the page is `windows-1252`, which cannot encode any of these characters,
TCB has no choice but to emit them as entities — so a parser must match the
**decoded codepoint**, never the entity text.

**Paging.** A normal response is capped at 50 rows, but the page always states
the full total (`Of 16874 dances in the db, your query matches N.`, on both title
and by-phrase searches). Appending **`show_all`** returns the complete set;
`show_all=` with an empty value behaves identically to the bare flag. The cost is
payload: the moon delta works out at ~238 B/row on top of ~13 KB of page chrome,
and broad queries are large — `?title=a` states **12,805** matches (~3.0 MB) and
the by-phrase `balance` search states 10,287. Those two totals were read from the
cheap capped responses; the multi-megabyte `show_all` requests were deliberately
**not** issued against a volunteer-run host merely to confirm a size estimate.

## Permissions & rehosting (critical)

Four author-controlled tiers: **full** (figures visible), **search** (figures
searchable but hidden; JSON `phrases` comes back empty), **not searchable**
(index-only), **omit** (absent entirely). No site-wide license or ToU; a subset of
dances carry explicit CC-BY-NC (HTML only). Authors can downgrade permission at any
time, so a snapshot can go stale legally as well as factually.

**Conclusions for roadmap 6.2 / 1.13:**

> **Superseded (2026-07):** the hosted snapshot was cut, and the app imports
> directly from The Caller's Box instead (roadmap 6.2 and 6.3 in
> [ROADMAP-archive.md](../ROADMAP-archive.md)). The conclusions are kept as a
> record.

- Do not scrape-and-rehost unilaterally. **Contact Chris Page
  (chriscpage+thecallersbox@gmail.com) and Michael Dyck (jmdyck@ibiblio.org)**
  before building the public snapshot — discuss bulk access (possibly a direct dump
  from Chris's database, avoiding a 20k-request crawl), permission-tier handling,
  and license metadata. They are described as responsive volunteers.
- Snapshot must carry per-dance provenance: TCB id, permission tier at snapshot
  time, license if any, and appearances/attribution.
- Only `full`-permission figures can be redistributed; `search`-tier dances could
  be included as metadata-only stubs with a link back to TCB.
- Community extensions exist (Caller's Box Configurator does Larks/Robins term
  swapping in-browser) — evidence of user demand for our dialect feature.

### Wave-balance corpus census (2026-07-31, issue #295)

Method: full local mirror of the TCB JSON export — **24,107 files**, of which
20,516 are dance records, and 11,499 of those (`Permission: full`) carry
figures. Counted every figure line whose text
begins with `Balance` and names a wave.

**4,613 such lines** across **296 distinct wordings** — the single largest
`custom` bucket before taxonomy v21.

> **Note (issue #872, 2026-08-08):** The `Balance`-leading filter was shared
> by both the predicate (`_isBalanceWaveLine`) and this census, so dancer-set–
> qualified lines (`Men balance long wave in center` → scrubbed to `role1s
> balance long wave in center`) were excluded from both. The 4,613 figure
> therefore understates the true population. The widened predicate now folds
> such lines. #872 closed with that change on 9 August 2026, and no re-run of
> the census is recorded, so there is no updated total or per-bucket breakdown.

| bucket | lines | disposition |
| --- | --- | --- |
| `Balance wave of four …` | 2,764 | → `form_short_waves{balance}`; one whose dancers don't all decode → `balance` with its words as the note (see design/imports.md, "A balance that names its shape") |
| `Balance long wave …` | 1,595 | → `form_long_waves{balance}`, with what its fields don't hold as the note (or custom) |
| `Balance wave of two/three/five/six/seven/eight` | 181 | `wave of two` → `balance` by its pair since #3023, for `P`/`P1`, `P2`, `P3`, `O` and trail buddies (`TB`); a neighbor pair stays custom; three, five, six and eight → `balance` with the words as its custom formation since taxonomy v41 (#2809); seven stays custom (design/imports.md) |
| `Balance in­tersecting / interlocking waves` | 59 | stays custom (interlocking: → `form_a_long_wave` since 2026-12-09; see design/imports.md, "Interlocking long waves") |
| other (`Balance circular wave`, `Balance wave across`) | 14 | stayed custom; `Balance circular wave` → `balance` with a custom formation since taxonomy v41 (#2809) |

Top wordings: `Balance wave of four (NR,WL)` ×776, `Balance long wave (NR, women
face in)` ×292, `Balance wave of four (PR,WL)` ×285, `Balance wave of four
(NR,ML)` ×249, `Balance wave of four (NL,MR)` ×195, `Balance long wave (PR, men
face in)` ×145.

**The `()` detail is structured, not prose.** For a wave of four, **2,560 of the
2,764 lines (92.6%)** match exactly `(<relationship-code><Hand>,
<role-code><OppositeHand>)` — `(NR,WL)`, `(PR,ML)`, `(N2R,WL)`, `(SR,WL)` — and
of every pair that parsed, only **one** states the same hand twice. The role
pair (`M`/`W`/`1`/`2`) is the **centre** of the wave and the relationship pair
(`N`/`N0`–`N4`, `P`/`P1`, `S`/`S1`/`S2` as measured; `N5`, `O`/`ON` and `TB`
too since taxonomy v41, #2907 — the same `tcbPassPeople` map the hey
and grand-right-and-left decoders use) its **sides**, which is the same
centre/sides model ContraDB's ocean wave already uses. Long waves use
`(<relationship-code><Hand>, <role> face in)`: 858 `women face in`, 568 `men face
in`, 64 `twos face in`, 13 `ones face in`.

Adjacency (why the mapping is safe): ~44% of these lines are followed by a swing,
petronella, rory, box the gnat, box circulate or slide. Of those, the forward
balance-merge claims only the wave moves (box circulate, and slide via the
Rory O'More fold); a balance wave before a swing / box the gnat / petronella is
left to the promotion, because folding it would hand the wave's balance to the
move's pair (see design/imports.md, "Fold 1"); 1,091 are preceded by a wave-forming clause
(`Pass the ocean` ×395, `form wave of four …` ×~480, `form long wave …` ×~130);
the remainder is the implicit case, dominated by allemandes.

Forming wordings in the same corpus: `form wave of four` ×632, `form long wave`
×385, `form wave of four with N2` ×232, `form long wave in center` ×210,
`form wave of four with shadow` ×58. The **plural** `form long waves` occurs
exactly **once** in all 24,107 files (dance 2463 *Gypsy Star* B1) — TCB's
singular "long wave" is the overwhelmingly dominant forming wording.

86 balance lines name a formation the taxonomy has no model for
(`interlocking` ×43, `circular` ×27, `intersecting` ×16). These stay `custom`
on BOTH the promotion and the trailing-balance-fold paths, so the qualifier is
never dropped from a structured figure. Note that 86 is a census of the
WORDING, not of anything that was previously mis-structured: 85 of those lines
already fell to custom, and only **one** (dance 2463 *Gypsy Star* B1, the sole
plural `form long waves` line) was ever folded into a wave figure. *(Since
2026-12-09 an `interlocking` balance on its own line reads as
`form_a_long_wave`; see design/imports.md, "Interlocking long waves". Since
taxonomy v41, #2809, `Balance circular wave` reads as a `balance` with a
custom formation; `Balance long circular wave` stays custom. This census
predates both.)*

Effect of taxonomy v21 measured by running the real adapter over the whole
mirror: custom figures 24,775 → 22,272, structured share 76.24% → **78.69%**,
with per-dance beat totals byte-identical for all 20,515 dances and no
forward-merge move losing a balance.

### Figure-line census: courtesy turn (2026-07-31, taxonomy v23)

Method: the real `CallersBoxAdapter` run over the whole 24,107-file mirror
before and after the change (20,516 dance records). Every line mentioning
"courtesy" was extracted from `phrases[].figures[]` — **228** lines.

Before v23, **all 228 fell to `custom`**: the taxonomy had no such move, so
there was no existing reading to regress.

**Line shape:** `({beats}) {who} courtesy turn[, face N{n}][ clockwise]`.

`who`, over the 115 lines the recognizer claims:

| token | lines | | token | lines |
|---|---|---|---|---|
| `partners` | 53 | | `shadows` | 1 |
| `neighbors` | 39 | | `thirdNeighbors` | 1 |
| `nextNeighbors` | 13 | | `twos` | 1 |

**Beats: 4 x97, 2 x8, 3 x6, 6 x4.** Note this is the census over the *claimable*
lines, which is the only population `goodBeats` should be drawn from. A naive
grep for "courtesy turn" also turns up a `5` and five `8`s, but they belong to
lines that can never structure as this move — `(5) Neighbor promenade across;
courtesy turn 3/4` is a `;` compound, and the `8`s are
`right and left through …("courtesy fling")` lines. The marginal 2/3/6 values
were each checked in context and are genuine timing: dance 2957 writes
`(8) Modified ladies chain to partner:` → `(6) Women allemande right 1 & 1/2` +
`(2) Partner courtesy turn`, dance 174 `(5) Women allemande right 1` +
`(3) Neighbor courtesy turn`, dance 14823 `(10) Star left 1 & 1/4` +
`(6) Partner courtesy turn`.

**`direction`:** stated on 10 lines; **all 10 say `clockwise`**, and
`counterclockwise` is unattested. A source names the rotation only when it is
the unusual one, so those 10 lines are the mirrored turn (chiefly after a
role1s' chain); the ordinary turn, and the taxonomy default since v37, is
`counterclockwise`. (v23 read this census the other way and defaulted to
`clockwise`.)

**⚠️ The ending facing is a DANCER, not a direction.** Every in-line ending
facing is a neighbor relationship — `, face N2` x8, `, face N3` x4, `, face N0`
x1 — which `tcbPassPeople` maps to `nextNeighbors` / `thirdNeighbors` /
`prevNeighbors`. Despite the shared name, this is **not** the `in`/`out`/`up`/
`down` domain `swing.endFacing` and `gate.endFacing` (`gate.face` then) use.

The corpus **does** contain cardinal facings on courtesy-turn lines — `Ones
courtesy turn; face down`, `Partner courtesy turn (power turn); face out`,
`Partner courtesy turn 2; face clockwise around the major set` — and it is worth
being precise about why they do not contradict the finding. Every one of them
uses a **semicolon**, and at the time of this census the CallersBox
`;`-compound splitter was all-or-nothing: the `; face down` clause structures to nothing, so the whole
line stays `custom` and the cardinal never reaches a slot. That is a property of
the compound rule, not of the facing grammar — if the `;` handling is ever
loosened, cardinals would start arriving at a dancer-valued param. *(It has
been loosened since, with a guard: `; face down` and `; face out` are kept as
the courtesy turn's note, and only a dancer, as in `; face N3`, fills
`endFacing`. The `2; face clockwise …` line still stays custom, for its
amount.)*

**⚠️ There is no two-dancer form.** Searching for `<X> courtesy turn <Y>` finds
nothing: `who` always names the pairing, never a turner plus a turnee. So the
`whom` slot, though modeled for manual authoring, is never filled on import.

**Wordings that stay `custom` (and why).** 30 lines write a **chain** — or a
right-and-left-through / promenade, which end the same way — together with its
courtesy turn (`[W1+W2] Ladies chain, with half courtesy turn in center`,
`Ladies chain to partner with double courtesy turn`, `Right and left through
with partner with double courtesy turn`, `Neighbor promenade across with double
courtesy turn`). Emitting a standalone courtesy turn for one of these would
double-count both the figure and its beats. 7 lines say **"arky"** (roles
reversed — unmodeled here, and ContraDB has no such concept either). 6 state a
**rotation amount** the four-slot model has no param for. The rest name dancers
the vocabulary deliberately does not map (`phantom partner`, `P1`/`P2`/`P4
partner`, `next corner`, `opposite neighbor`, `bottom couple`, `fives`;
since then `P1`/`P2`/`P4 partner` map (#732), `opposite neighbor` and `fives`
have tokens (taxonomy v41, #2907), and an "arky" line reads as a courtesy
turn with the swapped sides in its note (#2848); none was re-measured). A
further 19 lines contain the word "courtesy" but no courtesy turn at all — the
`("courtesy fling")` variant of a right and left through.

**Annotations.** 7 claimable lines carry one (`(in center)` x4, `(continued)`
x3, plus bracketed subjects `[Ones and threes]` / `[Sides]`). The recognition
pass strips `()`/`[]`, so a structured match would have silently lost them; a
front-end pre-recognizer preserves them verbatim as the figure's note, the same
mechanism `gate` uses for `(ones forward)`.

**Whole-corpus effect of taxonomy v23**, measured with the same harness on the
same mirror: custom figures 22,272 → **22,180** (−92), structured share
78.69% → **78.78%**, per-dance beat totals byte-identical for all 20,516
dances. The figure count rises by 14 because **13 compound parents**
(`Modified ladies chain to partner:`, `Wheel chain to neighbor:`) now
decompose — their all-or-nothing child list was previously blocked by the one
child that could not structure.

### Figure-line census: walk forward (2026-08-01, issue #733)

Method: the real `CallersBoxAdapter` run over the whole 24,107-file mirror,
before (`22d5664b`, i.e. after #734) and after, restricted to the
**`Permission == "full"`** population (11,499 dances, 104,018 figure lines
before / 104,078 after). Line counts below are occurrences of a
`phrases[].figures[]` line over that same population.

**⚠️ Mixers (#732) are NOT excluded here, and that is why the structured share
below does not line up with the 80.96%/82.57% series #734 quotes.** That series
is measured over a non-mixer population (100,649 figures); this one includes
mixers (104,018). The two are not comparable as absolutes — the *deltas* are.
Whenever a figure here is set beside one from that series, check the population
before treating them as the same measurement.

**⚠️ Read the dance denominator carefully — it is narrower than the one the
v21/v23 sections above use, and that is not a shrinking corpus.** Of the
24,107 mirror files, 3,591 are `NOT_FOUND` placeholders, leaving **20,516**
parseable dance records — the denominator those sections quote. Only the
**11,499** `full` ones carry figures at all (`callersbox_adapter.dart`
returns `const []` for every other tier), so the remaining 9,017 are
metadata-only stubs with zero figures and are byte-identical under any figure
change, trivially. Only the *dance count* in the beat-total gate below is
stated over the narrower, figure-bearing 11,499.

**879** lines mention "walk forward". It is not one family, and none of the
three real families needs a taxonomy move:

| group | shape | lines | mapping |
|---|---|---:|---|
| 1a | `[<dancer>] walk forward; form long wave in center` | 142 | `form_a_long_wave` **only**, `who` transferred |
| 1b | `walk forward; form wave of four with <dancer>` | 127 | `pass_through()` + `form_short_waves(sides: …)` |
| 2 | `walk forward to <dancer>` | 181 | `pass_through()`, destination kept as the note |
| 3 | bare / qualified / diagonal | rest | left `custom` |

Group 1a's exact wordings: `Women walk forward; form long wave in center` x70,
`Men …` x66, `Ones …` x4, `Women walk forward; form long wave` x1 (since #2331
a bare `form long wave` is the side-of-set long waves, not the centre wave the
walk-forward fold absorbs into, so this one line stays custom),
`… form long wave [with phantoms]` x1 (`[…]` is stripped for recognition, so
this one line loses its bracket exactly as a standalone
`Form long wave [with phantoms]` line already does — noted for #729's audit;
since then the bracket is kept, in the custom line's words or, for a wave
`in center`, in the figure's note).

Group 1b: `with N2` x92, `with shadow` x19, `with N3` x9, `with partner` x3,
`with N0` x2, `with N1` x2. Group 2: `to N2` x139 (+1 annotated), `to shadow`
x18, `to N1` x6 (+1 paired with a wave clause), `to partner` x6, `to N0` x4,
`to N3` x4 (+1 annotated, +1 paired).

**⚠️ `walk forward to N2` names the DESTINATION, not a dancer you pass.** You
walk forward past your CURRENT neighbour and arrive facing N2 — the standard
contra progression — so it is exactly a pass through. Corpus lines that dance
with the same dancer on the next line (`(4) Walk forward to N1` /
`(12) N1 neighbor swing`) confirm the mapping rather than contradict it: a pass
through is what puts you facing the dancer you then swing.

**⚠️ The subject is the pass through's note, not its `who`.** `Women walk
forward to N2` imports as a pass through noted `role2s to n2`, and `Men walk
forward; form wave of four with shadow` as a pass through noted `role1s walk
forward` before the wave. The note keeps the source's own words, never the
token they resolve to. These stayed `custom` until 2026-11-26. The maintainer then ruled,
after reviewing real lines, that The Caller's Box uses the subject too unevenly
to say who passes whom, so `who` stays unstated and the note keeps the word. Of
14 dances found by searching the site for the exact lines `<Women|Men> walk
forward to <N2|shadow>`, `… form wave of four with <N2|shadow>` and `Ones walk
forward to N2` (2026-11-25), most state the walk as one side of a `||` line
while the other role turns (`Men allemande left 1 || Women walk forward to
shadow`); each side reads on its own, so the walk is the same pass through. A
walk with words between `walk forward` and its destination (`Men walk forward
on side to partner`) stays `custom`. Later `;` clauses and bracketed
qualifiers become the note, as they do on a walk with no subject: `Ones walk
forward to N2; face down; form two-faced line` is a pass through noted `ones to
n2; face down; form two-faced line`. That site search is a different
population from the census above, which was not re-measured: subject-led
lines of groups 1b and 2 now leave group 3. `who` DOES
transfer on group 1a, and it must: every subject-bearing line in that group
states the role on the WALK clause and none on the wave clause, while
`form_a_long_wave.who` defaults to `role2s` — absorbing without transferring
would render all 66 men's lines as women's figures. Measured after the change
over these lines specifically, `form_a_long_wave.who` is `role1s` x66,
`role2s` x72, `ones` x4 (the corpus-wide totals are 3 higher in each role,
from pre-existing lines this change does not touch).

**⚠️ The diagonals are declined, deliberately.** On **55** lines the
walk-forward clause itself carries a diagonal travel qualifier —
`walk forward on [slight|sharp] left/right diagonal [(optional spin)]`. (62
lines mention both "walk forward" and "diagonal"; on the other 7 the diagonal
is somewhere else, e.g. inside the `(…)` annotation of
`Walk forward to N2 (women going on slight right diagonal, …)`.)

**29 of the 55 are the actual cost of declining** — measured by flattening the
qualifier away and re-parsing: those 29 would structure end-to-end without it,
while the other 26 stay `custom` for independent reasons (`form wave of two`,
`form intersecting waves of four`, `form two-faced line`, a bare diagonal walk
with no formation clause). Of the 29, **28** are group-1b-shaped
(`…; form wave of four with <dancer>`) and **1** is group-2-shaped
(`Walk forward on left diagonal (optional spin) to N1`); **19** also carry
`(optional spin)`.

All 29 stay `custom` rather than being flattened into a plain `across` wave:
`form_a_long_wave` has no `dir` param at all, and `form_short_waves` does
(`axis` since taxonomy v35) but
its domain (`set_direction_acrossish`) describes the WAVE's orientation while
the source states the direction of TRAVEL. The recognizer already refuses
TCB's *explicit* `form diagonal wave of four` on the same prefer-custom
grounds, so inferring that value from a travel qualifier would be strictly
more aggressive than what the parser already declines. `(optional spin)` has
no slot on any of the three moves either.

**Whole-corpus effect**, same harness, same mirror: **451** of the 879 lines
newly structure end-to-end (**0 → 451**; no line shape stops structuring).

> **A harness caveat worth recording, because it nearly went into this doc as
> fact.** A first pass reported "193 → 643". That check tested only whether
> each top-level figure was non-`custom`, and a `meanwhile` container is
> non-`custom` even when every one of its concurrent sides is `custom` — so it
> counted 193 `||` lines as already-structured at base when in truth **none**
> of them was. Recursing into the sides gives 0 → 450. The *delta* was
> identical either way (643 − 193 = 450 − 0), which is exactly why it survived
> and the absolutes did not: **deltas are portable across harnesses, absolute
> counts are not.** Quote the delta; re-derive an absolute against the harness
> you are comparing to.

Custom figures 20,452 → **19,996** (−456), structured share
80.34% → **80.79%** (+0.45pp), per-dance beat totals **byte-identical for all
11,499 dances**. The figure count rises by 60 (group 1b emits two figures where
one custom stood; group 1a emits one). 424 dances see a per-FIGURE beat
sequence change, all of them a `custom` line becoming structured except **4**
where the existing trailing balance-wave fold (#577) now claims the
`Balance wave …` line that follows the newly-structured wave: 3 dances move a
balance off a following `box_the_gnat` and 1 off a following `swing`, onto the
wave the source line actually names.

**One line structures only because #733 and #734 combine**, and it is worth
recording as the shape of the interaction: dance 8166 B1
`(13-16) [Heads (ones+fours)] Pass through across (NR); face partner; walk
forward to partner` now yields `pass_through{dir: across}` (`where` since) carrying #734's
note-ified `face partner`, plus #733's `pass_through` carrying `to partner`.
Neither change alone structures it — #734 could not, because the trailing walk
clause failed; #733 could not, because the middle facing clause failed. Beats
are unchanged (8 + 0 = the source's 8). Its `[Heads (ones+fours)]` / `(NR)`
annotations were dropped, which is the pre-existing bare-`pass_through`
annotation gap under #729's audit item, reached by one more line (the group is
its note since 28 December 2026).
`atypical_beats` warnings rise by 340 (20,463 → 20,803), almost all a 4-beat
`pass_through` (`goodBeats: [2]`) — a leisurely pass through is a warning, not
an error, and no beats param is fabricated to suppress it.

### Figure-line census: chain/promenade/right_left_through annotations
(2026-08-01, issue #729)

**⚠️ Methodology differs from every other census in this document.** The
sections above are all measured against a **local file mirror** of the
24,107-ID TCB corpus (20,516 parseable records, 11,499 of them
`full`-permission dances; which one a section counts over is in the
denominator note above). This section
instead used a **live crawl** of `dance.php?id=N&format=JSON` for
`id` 1–20,500, because the local mirror was not available in this session:
**16,874 dances fetched**, 0 HTTP errors, ~3,626 IDs missing/gapped (`omit`/
`search`/`not searchable` tiers return no figures, or the id is simply unused).
Of those, **12,001 dances carry `Permission: full` figures**, yielding
**117,981** figure lines — noticeably fewer dances than the 20,516/11,499
figures elsewhere in this document. The gap between "24,107 IDs" and "16,874
fetched" was not resolved (a live HTTP crawl can miss records a database-level
mirror would not, e.g. transient permission flips or rate-limiting the crawl
did not surface as an error). Treat the **deltas** below as reliable (they
were reproduced against `origin/main` at the point of implementation, not just
the original prototype) and the population size as a lower bound, not a
precise count.

Method: `parseFigureLines(..., frontEnd: tcbFigureFrontEnd)` run over every
extracted line, before (`7aee635c`, i.e. right after #733/#737 landed) and
after wiring in `_chainAnnotation`/`_promenadeAnnotation`/
`_rightLeftThroughAnnotation`.

**0 move IDs, 0 beat totals, 0 custom/structured flips change** across all
117,981 lines — this pre-recognizer trio only ever adds or extends a `note`.

**1,061** figures gain or change a note:

| move | lines | why |
|---|---:|---|
| `right_left_through` | 594 | mostly a bracketed subject group (`[Ones and twos]`, `[Twos and threes]`) combining with the move's own `same-role` note — the LARGER of the two collision sites, contrary to the issue's initial framing |
| `chain` | 416 | mostly `(along the set)`/`(across the set)`/`[those who can]`/`[Groups of four]` combining with the move's own `to <dancer>` note |
| `promenade` | 51 | no collision (promenade emits no note of its own) — a straightforward add, including this issue's own two example lines |

Real before/after samples (verbatim from the corpus):

```
Ladies chain to partner (optional double courtesy turn)
  before: note='to partner'
  after:  note='to partner; optional double courtesy turn'

Partner promenade across (without courtesy turn)
  before: note=None
  after:  note='without courtesy turn'

[Ones and twos] Same-role right and left through with neighbor
  before: note='same-role'
  after:  note='same-role; Ones and twos'

Ladies chain to neighbor (along the set)
  before: note='to neighbor'
  after:  note='to neighbor; along the set'
```

**Audit of the same shape on other moves (report only — NOT expanded into
this change).** Filtering for a structured (non-custom) line carrying a
prose-like qualifier (a lowercase alphabetic word of 3+ letters inside `()`/
`[]`, as opposed to TCB's own compact shorthand — pass-list codes like
`(PR;NL)`, role-letter codes like `(M1-W2-M2-W1)`, hand codes — which
dedicated mechanisms like `hey`'s own pass-list decoder already consume, not
drop): **39 other moves, 9,726 figures total** currently drop such a
qualifier. Top offenders: `circle` 2,251, `star` 1,556, `balance_the_ring`
915, `slide_along_set` 822, `roll_away` 803, `meanwhile` 642, `swing` 385,
`do_si_do` 305, `up_the_hall` 292, `down_the_hall` 259, `allemande` 230, plus
28 more moves at lower counts. This is ~9.2x the figure count `chain`/
`promenade`/`right_left_through` touch — a follow-up issue, not this PR.

> **Superseded as a current figure — kept as the record of what #729
> measured.** Re-derived under #744 (next section): the corrected count is
> **9,483**, and `meanwhile` is **not** a contributor — its 642 are containers
> counted as structured without recursing into their sides.

### Figure-line census: the remaining annotation drop (2026-08-04, issue #744)

Re-derivation of the audit immediately above, on the **local mirror** rather
than #729's live crawl, with the `meanwhile` recursion the harness caveat at the
top of this section requires. Measurement only — no parser change accompanies
this section.

**Population (every figure below shares it).** 24,107 mirror files → 20,516
parseable records → **11,499** `Permission: full` dances, all of which carry
figures → **114,900** figure lines → 116,213 top-level figures →
**118,602 leaf figures** after recursing into `meanwhile` sides, of which
88,885 are structured and 29,717 custom. This reproduces the 20,516 / 11,499
denominators stated earlier in this document exactly.

Method: `parseFigureLines(..., frontEnd: tcbFigureFrontEnd)` over every
extracted line — the same entry point #729 used — with the `(beats)` /
`(START-END)` prefix stripped first, exactly as `CallersBoxAdapter` does.
**Stripping the prefix before extracting annotations is load-bearing:**
`_numericOnly` skips `(4)`, but `5-16` is not numeric-only, so a harness that
forgets the prefix counts every ranged beat span as a qualifier.

The harness was validated against eight pinned cases whose expected notes are
fixed by `callersbox_qualifier_annotations_test.dart` before being pointed at
the corpus; all eight reproduced, and the harness's annotation extractor found
8/8 bodies in the expected notes.

#### The inherited 9,726 reproduces — but only by counting `meanwhile` wrong

Run in a deliberately **top-level-only** mode (not recursing into `meanwhile`
sides — the flawed shape this document's harness caveat records as having
produced "193 → 643"), the audit's own filter yields **9,735** figures across
40 moves, against the 9,726 / 39 reported above: a **+0.09%** match, with
`meanwhile` present at **610** against the reported 642. Ten of the eleven named
contributors land within ±5%. That is strong evidence the earlier audit was
top-level-only, though it could not be confirmed directly: that harness was
never committed.

Corrected — recursing into the sides — the same filter yields **9,483**:

| | figures | `meanwhile` |
|---|---:|---:|
| reported by #729's audit | 9,726 | 642 |
| this harness, top-level-only | 9,735 | 610 |
| this harness, recursive (correct) | **9,483** | **0** |

The −252 decomposes cleanly: 610 `meanwhile` containers leave the count, and
~358 structured *sides* previously hidden inside containers enter it (`swing`
+78, `allemande` +61, `balance` +47, `star` +34, `down_the_hall` +33). So
**`meanwhile`, listed as the 6th-largest contributor, is not a contributor at
all** — on the Caller's Box import path the qualifier necessarily belongs to a
side. This is the same over-count issue #769 tracks in the coverage metric.

**That last claim depends on one call site, so state it precisely rather than
structurally.** `Figure.meanwhile` *does* take a `note`
(`figure.dart`), and three construction sites populate it: the ContraDB
allemande-while-orbit templates (`_allemandeOrbitMeanwhile` in `contradb_figure_dialect.dart`,
`contradb_adapter.dart`) and the in-app editor
(the meanwhile-group draft in `figure_draft.dart`), where a user hand-authoring a meanwhile group can
give it one. What makes the census's reasoning hold is narrower: the **TCB**
`||` fan-out (`meanwhileFromDoublePipe` in `callersbox_figure_dialect.dart`) constructs the container
with `figures`/`beats`/`progression` and no `note:`, as does the generic
ContraDB `whiles` fan-out (`parseContraDbFigureLine` in `contradb_figure_dialect.dart`). If a future
change teaches the TCB fan-out to annotate a container, a dropped qualifier
could then belong to the container and this section's reasoning would stop
holding — silently, since nothing tests for it.

Commit `903ebb9f` (#777), which touches the TCB front-end note path and landed
after #729 measured, was ruled out as a cause: an A/B of this harness at
`903ebb9f^` and at `cb9556aa` moved **none** of these numbers. The gap is
population and harness definition, not parser drift.

`swing` is the one contributor that does not reconcile (385 reported, 474
top-level, 552 recursive). Unexplained — the earlier harness is not available
to re-run on this population, so population composition and a harness difference
cannot be told apart.

#### What the dropped qualifiers actually are

18,313 annotation instances on structured leaves outside the six moves that
already have a pre-recognizer. **This table, not the figure count, is the
decision-relevant result:**

| shape | instances | dropped | share | example |
|---|---:|---:|---:|---|
| TCB shorthand code | 8,236 | 8,232 | **45.0%** | `WR;PL;MR;N2L~`, `M1-W2-M2-W1`, `rh` |
| dancer / subject | 6,786 | 6,672 | 37.1% | `with N2`, `Ones and twos`, `groups of four` |
| travel / place | 1,850 | 1,847 | 10.1% | `in center`, `across the set`, `past N` |
| per-role choreography | 777 | 777 | 4.2% | `W roll R, M side-step L` |
| free prose | 644 | 643 | 3.5% | `Middle eight`, `Ends` |
| negating | 7 | 7 | 0.0% | `men do not take hands` |
| formation restatement | 5 | 5 | 0.0% | `Line of three` |
| optional / variant | 5 | 5 | 0.0% | `Groups of two or more couples` |
| timing prose | 3 | 3 | 0.0% | `cross-hand hold` |

**Nearly half is TCB's own machine notation**, which dedicated decoders (the
`hey` pass list, wave codes) exist to consume rather than surface. A generic
"preserve every leftover annotation as a note" fallback applied unfiltered would
paste `wr;pl;mr;nl~` into user-visible notes on ~8,200 figures. The existing
`_numericOnly` skip inside `_annotations` is the precedent for filtering a shape
out before it can reach a note.

**The realistic target population is therefore much smaller than 9,483
figures.** Free prose (644) plus travel/place (1,850) is **2,494 instances,
13.6%**; adding per-role choreography (777) — `W roll R, M side-step L`, which
is choreographic content the custom fallback preserves today — gives **3,271,
17.9%**. The 45.0% shorthand class should not reach a note at all, and the
37.1% dancer/subject class largely restates what the structured figure already
encodes, so it needs a keep-or-structure decision before it is counted as
target.

436 of the dropping figures already carry a note, so any fix must combine rather
than overwrite — the `_withAnnotationNote` path #729 added.

#### The contradiction class is vanishingly rare at this scale

The negating shape — the `(without courtesy turn)` wording that motivated
#729, where a preserved note contradicts its own structured figure — is **11
instances corpus-wide across all moves**, 9 of them currently dropped, 7
distinct bodies. `without courtesy turn` itself occurs exactly twice, matching
"this issue's own two example lines" recorded for #729 above. Scaling the
preserve-everything ruling from 1,061 figures to ~9,500 therefore does **not**
scale the contradiction risk proportionally.

#### Preservation is per-ANCHOR, not per-move

#729's audit and #744 both exclude six moves as "already preserving": `gate`,
`courtesy_turn`, `pass_through`, `chain`, `promenade`, `right_left_through`.
The exclusion is by move; the mechanism is by anchor. `_walkForwardAnnotation`
is anchored on `walk forward`, "not on `pass_through` as a move" — so a line
on one of those six reached by a different wording still drops.

Measured: **3,637** annotations on those six moves, **1,168** preserved into the
note (32.1%), 51 consumed structurally by the gate path's `<dancers> forward`
→ `whom`, and **2,418 still dropped**. Those 2,418 are overwhelmingly
shorthand (2,267); only ~151 are prose (116 dancer/subject, 23 free prose, 10
travel/place, 2 negating). So the excluded set is not clean, but the actionable
residue inside it is small.

#### Not measured

No before/after import diff is quoted here, because there is no "after": this is
a measurement, not a change. #729's 0 move-id / 0 beats / 0 custom-flag result
cannot be carried forward to a differently-shaped fix. A note-only fallback
cannot alter move ids, beats or custom flags *by construction* — it writes one
field — but that is an argument from the code's shape, not a measurement, and
should be measured against the real implementation when one exists.

The harness itself was not committed, so this census is reproducible only by
rebuilding it — the same gap every earlier census in this document has.

### Figure-line census: cast (2026-11-19, issue #770, taxonomy v40)

**Population — a live fetch, not the mirror.** The local mirror was not
available, so this census fetched only the dances it needed. The by-line search
(`index.php?pos_lines=cast&pos_mode=any_any&show_all`, one request) states
**2,346** dances whose figures match "cast"; the **1,563** of them marked `Ⓕ`
(`Permission: full`) were fetched one at a time from
`dance.php?id=N&format=JSON`, at least 0.4 s apart, with no failures. Every
fetched record parsed and reported `Permission: full`. The search's match is a
substring match, so the population is every public dance with "cast" anywhere
in a figure line — complete for the cast family, but not a sample of the corpus
as a whole.

Method: each record through the real `CallersBoxAdapter`, every figure encoded,
once on `main` before v40 (`be3ff04c`) and once with all of v40 (the `cast`
move, the `hand_cast` alias, and the `threes`/`fours` groups and role-number
dancers), then compared figure by figure with containers recursed. "Cast
lines" are leaf figures; a custom one counts when its text matches `\bcast`.
The dances were fetched twice on 2026-11-19 (the second fetch measured the
dancer additions), and the first fetch's counts reproduce exactly on the
second.

| | before v40 | the cast move alone | all of v40 |
| --- | ---: | ---: | ---: |
| figure lines mentioning a cast | 2,066 | 2,066 | 2,066 |
| `custom` cast leaves | 2,060 | 469 | 443 |
| `cast` figures | 0 | 1,455 | 1,481 |
| `hand_cast` figures | 0 | 140 | 140 |

With all of v40, 1,293 of the 1,563 dances change. In every one, the only
figures removed are `custom` lines (1,673 of them), and the total beats of the
dance are unchanged. Besides `cast` and `hand_cast`, the figures added are of
two kinds:

- **The other clauses of cast lines that now split or decompose**, e.g.
  `Partner lead down; cast up to place`, `P1 partner roll away (…); women cast
  back`, and the compound parent `Butterfly double figure eight 1/2:` in dances
  7867 and 7868, which now decomposes into a sequence titled with that name.
- **Lines that name the threes or a role-number dancer.** 80 lines in 53
  dances that were `custom` only because of those dancers, e.g. `Threes
  swing`, `role1 one turn alone`, `Threes lead up (past twos)`, `role2 one
  orbit counterclockwise 1/2`. These name `threes` 39 times and a single
  dancer 41 times; `fours` does not appear in this population.

Together these are 26 `up_the_hall`, 10 `down_the_hall`, 7 `swing`, 7
`turn_alone`, 6 `figure_8`, 6 `pass_by`, 2 `orbit`, and one each of
`contra_corners`, `pull_by`, `balance`, `long_lines`, `do_si_do` and
`roll_away`.

The wording after the word `cast`, over all 2,066 lines: `down` 750, `off` 666,
`up` 240, nothing 152 (137 of them a bare `Hand cast`), `back` 101,
`clockwise` 58, `counterclockwise` 52, `right` 13, `around` 12, `left` 10.
Beats on the 1,481 casts: 4 on 1,018, 8 on 191, 2 on 128, 3 on 75, 6 on 46,
no other count above 3. Directions: `down` 1,234, `up` 155, `right` 63, `left`
26, unstated 3. 68 of the shoulders are the adapter's assumption for a role's
cast back that states none (21 `Women cast back to P2`, 17 `Women cast back ||
Men go forward`, 8 `Women cast back`, 7 `Men cast back`, and 15 more across 13
other wordings).

What stays `custom` (443), by shape (the first row's example has since been read as
one sequence; [imports.md](../design/imports.md), "A line of steps"):

| shape | lines | example |
| --- | ---: | --- |
| `;` lines whose other clauses do not structure | 207 | `Ones lead down through twos; separate; cast up to place` |
| "others follow" / "inverting lines" riders | 95 | `Ones cast down to bottom, inverting lines. Others follow` |
| inside a double figure eight | 26 | `Double figure eight (ones cross up, twos cast down)` |
| other single-clause wordings | 26 | `Ones hand cast`, `Star cast off: role2s trade by right` |
| `around the major set` | 25 | `Women cast counterclockwise around the major set (past N2) (men assist)` |
| dancers no move reads | 23 | `Ends cast back to P2`, `Inside ends cast to outside ends`, `role1 two cast up (past M3), role1 three move down` |
| an endpoint outside the destination list | 22 | `Twos cast up to ends of line of four` |
| `behind <dancer>` | 13 | `Men allemande left 1/2 \|\| Women cast clockwise behind partner` |
| a `(past …)` that is not a list of dancers | 6 | `Twos cast up (past ones and threes)`, `role2s cast up (past S; to partner)` |

These counts are as measured at v40. Since #2828, `and` separates `(past …)`
items and a number of couples counts as that many places, so `Twos cast up
(past ones and threes)` and `(past top couple)` now read; a trailing
`, inverting lines` is a cast's note, and since S8 (2026-12-12) so is a
trailing `. Others follow` (docs/design/imports.md, "Caller's Box relational
trailers").

The "dancers no move reads" rows are not a cast gap: they name ends, a pair of
named dancers, or a dancer and a second action, which no move reads either.
(Before the v40 dancer additions this row was 49, and also held `Threes` and
`role1 one` lines; those now read.)

Re-check and free-text entry read through the fan-out across every front end,
not the Caller's Box front end alone. Over the same lines, the fan-out and the
Caller's Box front end agree on every cast; the only lines on which they differ
are 3 promenade lines (`Ones promenade counterclockwise down to bottom (ones
cast left). Others follow`), which differ the same way on `main`. The adapter
alone then assumes the 68 shoulders above, by the maintainer's ruling, so a
re-check of an older import leaves those 68 unstated where a fresh import
states them.

The glossary entries this rests on (`Glossary.htm`, read 2026-11-19): **Cast**
("a rather fuzzy term … to individually go somewhere, on the outside of the
set"), **Cast off** (unassisted or assisted, "depends on your community"),
**Cast down** (the parenthesis lists the couples passed), **Hand cast** ("a cast
off figure done with hands … very similar to a gate") and **Gate** ("similar to
a hand cast"). ContraDB's `libfigure` defines no cast figure (0 matches for
"cast" in `figure.es6` at `master`, read 2026-11-19).

The harness was not committed, like the others in this document.

## Open questions

- Fraction of dances at each permission tier. *Answered for `full` only:
  12,001 of the 16,874 dances fetched on 2026-08-01, and 11,499 of the 20,516
  records in the local mirror. The other tiers were not split.*
- Whether the maintainers would prefer to publish an official dump we mirror,
  versus us hosting a derived snapshot. *Moot: the snapshot was cut (see
  [Permissions & rehosting](#permissions--rehosting-critical)).*
- How much of the figure corpus parses cleanly into our structured model.
  *Measured since: see the coverage correction below.*

## Coverage figures: correction (issue #769, 2026-08-04)

All coverage percentages recorded in this document and in issues #295, #712,
#718, #724, #728, #734, #737 were computed with a top-level-only check:
`f.isCustom` on the dance's figure list. A `meanwhile` container is never
`isCustom` even when every concurrent side inside it failed to structure, so
those containers were counted as structured.

The committed harness (`ParseQuality.ofFigures`, `structured_draft.dart`) was
corrected in #835 (closes #769) to use a recursive definition: a top-level
figure counts as custom when it is custom itself or any descendant of either
structural container kind is custom. This walks the alternating container
nesting now accepted by the model rather than assuming meanwhile is the only
container or that containers are flat. Future measurements using
`ParseQuality.ofFigures` use this definition; any measurement that does not
should say so.

The restated figures are taken from Isaac's measurement in the #769 issue body,
at `5af19a1b` on the local TCB mirror described in this document:

| Population | As published (top-level) | Recursive | Correction |
|---|---:|---:|---:|
| non-mixer @ `22d5664b` | 82.57% | 80.69% | −1.88pp |
| non-mixer @ `5af19a1b` | 83.03% | 81.15% | −1.88pp |
| all `full` @ `5af19a1b` | 80.79% | 78.94% | −1.85pp |

The `22d5664b → 5af19a1b` improvement (+0.45pp) is identical under both
definitions — deltas are portable across harnesses, absolute counts are not,
which is why this survived several review rounds (a metric that overstates the
level but reports change correctly looks right every time you check whether a
change helped).

**Non-finding to record:** the figures at main as of the correction were not
re-derived. The tool used to measure the corpus (`tool/tcb_coverage.dart` in
earlier internal sessions) was never committed to this repository. If the
main-branch numbers have moved since `5af19a1b` — several PRs merged between
that SHA and when #835 landed, at least two touching the Caller's Box import
path — a re-run will reveal it; the restated percentages above are the
`5af19a1b` values, which is what the issue measured and what this correction
is pinned to.
