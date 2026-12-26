# ADR-009: English Country Dance formations, aligned with ECDDB

- **Status**: Proposed (8 December 2026); amended 10 December 2026 with
  findings from an ECDDB database snapshot, and 22 December 2026 with the
  first stage of the implementation (§8). Revises ADR-006 §12.1 F2 and
  §9.2 points 1, 2, 5 and 6 for English dances only.
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: Maintainers, with review by ECDDB contributors

## How to read this record

Each decision says who made it:

- **The maintainer decided** marks a direction the maintainer gave on
  8 December 2026, in the discussion that commissioned this record.
- **Author's call** marks a choice the author of this record made, with the
  alternative it rejected. The maintainer reviews these in the pull request.
- **To confirm with ECDDB** marks a reading of ECDDB that its team has not
  yet confirmed. §6 lists them as questions.

## 1. Context

### 1.1 ECDDB

ECDDB, the English Country Dance Database, is a community database of
English country, ceilidh and barn dances. At the time of writing it is in
an invitation-only alpha. Its team asks that testers "not distribute
anything they obtain from the database" until it launches, so this record
describes the **shape** of its data, which is what alignment needs, and
reproduces none of its records. The maintainer reviewed it with tester
access on 8 December 2026, and ECDDB shared a snapshot of its database on
10 December 2026 (not committed). Where this record gives proportions from
that snapshot, they are rounded and describe the data in aggregate.

ECDDB records a dance's starting formation as six structured fields plus
free text, and a dance may have more than one starting formation ("variant
formations"):

| Field | Values |
| --- | --- |
| Shape | Longways, Circle, Square, Other |
| Set size | Many, or a number from 1 to 12, or 13+ |
| Unit | Couple, Person, Trio |
| Minor set size | blank, 2, 3, 4 |
| Arrangement (any number of) | 1s improper … 12s improper, Becket, Sicilian |
| Progression | blank, Single, Double, Triple, Quadruple, None, Reverse, Mixer, Other |
| Additional formation information | free text, one per dance |

A duple minor is Longways, Many, Couple, minor set 2. A Sicilian circle is
Circle with the Sicilian arrangement. Which couples start improper is
recorded couple by couple. The snapshot uses Becket on two- and
four-couple longways sets more often than on duple minors, and on a few
circles, so Becket is an arrangement of a set, not a kind of duple
minor.

ECDDB records instructions as text, phrase by phrase, with bars and steps
for each line. A structured list of the figures in each dance is on its
roadmap but not built: the snapshot's schema has a figure glossary (named
figures, which can name parent figures) and a dance-to-figure link, both
empty. ADR-006 §2 had assumed otherwise; its text is
corrected alongside this record.

### 1.2 The app today

A dance's formation is a `FormationShape`, a yes/no `improper`, and a
free-text `detail` (`dances.formation_shape`, `formation_improper` and
`formation_detail`). For English dances ADR-006 §12.1 F2 added the shapes
duple minor, triple minor, two-couple set, three- to six-couple longways,
longways, circle, square, Sicilian circle and other, with Becket kept in
the detail. `Dance.progression` (none, single, double, triple, quadruple,
other) and `Dance.mixer` sit on the dance, not the formation. Contra's
shapes did not change, by the maintainer's answer to ADR-006 §9.1 point 2.

Two things this model can't hold that ECDDB can: **which** couples are
improper, and a formation's set size, unit and minor set as separate facts
(a trio Sicilian circle, a two-couple Becket set, a longways set with no
progression).

### 1.3 What the Caller's Companion import does with English formations

Measured on the maintainer's Caller's Companion library (data only, not
committed) on 8 December 2026: 222 English dances. Caller's Companion
records a formation family (Duple Minor, Triple Minor, Triplet,
Quadruplet, Square, Other), a start (Proper, Improper, Becket) and a Type.
Until #2787 (merged 8 December 2026) the import:

- **dropped "Improper" silently** on triplets, quadruplets and formation
  Other: 12 dances (8 triplets, a quadruplet and 3 of formation Other),
  with no import note. A square keeps the word in its detail. The 4
  circle mixers marked Improper are left aside here: the word there looks
  like Caller's Companion's default rather than a statement;
- **read a Type of "Sicilian Circle" as a duple minor**: 3 dances, the
  Type kept only as a "Type: Sicilian Circle" note.

Caller's Companion has no way to say **which** couples are improper. Six
of its triplets, quadruplets and squares marked Improper were checked
against their ECDDB records: one had the 1s improper, one the 2s, one the
1s and 3s, and three none. Callers using Caller's Companion for English
dances bent a contra tool to fit, and the word did not mean the same thing
each time.

## 2. Decision

### D1. ECDDB is the reference model for English dance data

**The maintainer decided:**

- **Align with ECDDB where it already has functionality**, and be at least
  forward-compatible with it: an ECDDB record must come into Compendium
  without loss.
- **Keep the app's own designs where they go beyond ECDDB**, such as
  structured figures (ADR-006). That ECDDB cannot hold all of a
  Compendium record is acceptable; the app never writes to ECDDB, as it
  never writes to The Caller's Box or ContraDB.
- **No import may lose information**, as for the Caller's Companion, Caller's
  Box and ContraDB imports.
- **The usage and expertise of the ECD community, Dilip Sequeira's and
  ECDDB's in particular, guide the figure grammar.** Where the app wants
  to differ from ECDDB, the maintainer proposes the change to ECDDB rather
  than diverging silently (§6).
- **ECDDB outranks Caller's Companion** in functionality and data shape.
  In the maintainer's words: Caller's Companion "never had true ECD
  support, so the folks using it for that purpose have made do with the
  limited tools available"; users "had to manipulate their data to fit the
  tool in the case of CC, rather than building the tool to fit their data
  in the case of ECDDB".

### D2. An English dance's formation has ECDDB's fields

**The maintainer decided** to expand the formation to the way ECDDB tracks
it, while keeping a projection from Caller's Companion's English records
into it. The fields, as stored values (camelCase, ADR-006 F1):

| Field | Values | Beyond ECDDB |
| --- | --- | --- |
| `shape` | `longways`, `circle`, `square`, `other` | `unspecified` |
| `setSize` | `many`, or a whole number from 1 | `unspecified`; no 13+ cap (13+ maps to the number when stated, else `many`) |
| `unit` | `couple`, `person`, `trio` | `unspecified` |
| `minorSetSize` | `none`, 2, 3, 4 | `unspecified` |
| `arrangement` | improper couples (a set of couple numbers), `becket`, `sicilian` | `improperUnstated`; Becket direction (D4) |
| `progression` | `single`, `double`, `triple`, `quadruple`, `none`, `reverse`, `mixer`, `other` | `unspecified` |
| `detail` | free text | one per formation, not one per dance |
| `permutation` | none | the order couples end in, such as `3142` (D4) |

`unspecified` exists on every field because an import must never state what
its source did not (ADR-006 R2, §5.3). It is the value a field has when
nothing set it. It is the app's addition: ECDDB's editors always choose.

**Author's call:** `arrangement` is stored as one structured value rather
than a list of words, so that "1s and 3s improper" is two couple numbers,
and searchable as such.

### D3. A dance may have variant formations

**Author's call**, following ECDDB: an English dance keeps an ordered list
of formations, the first being the primary one. A dance with one formation,
which is nearly all of them, stores a list of one. Rejected: one formation
plus a free-text "also danced as", which an ECDDB record with variants
could not come into losslessly (D1).

### D4. Where the app records more than ECDDB

Each of these is the app's addition, and **to propose to ECDDB** (§6):

- **`improperUnstated`**: some couples start improper and the source does
  not say which. It exists for Caller's Companion's "Improper" on
  anything but a duple minor (§1.3, D7), and for any source that says
  only "improper".
- **Becket direction** (`clockwise`, `counterclockwise`, `unspecified`) on
  the Becket arrangement. English dances record it today as "Becket CCW"
  in the detail (ADR-006 F2, amended 27 November 2026); it moves to this
  field.
- **`permutation`**: the order the couples finish in, for set dances that
  progress by permutation. The UpaDouble records, ADR-006 §3, state these.
- **`unspecified` values** (D2).

### D5. Progression and mixer

**Author's call:**

- The primary formation's progression **is** `Dance.progression`; the
  dance does not carry a second copy. `Progression` gains `reverse`,
  `mixer` and `unspecified`. For a contra or square dance nothing changes:
  its formation has no fields, and its progression is read and written as
  today.
- `Dance.mixer` stays. A dance can be a mixer and progress by a single
  place; ECDDB records only one of the two. Going to ECDDB's shape, a
  mixer is `Mixer`; coming from it, `Mixer` is `mixer = true` with the
  progression `unspecified`. Rejected: dropping the flag for the
  progression value, which would lose what a Caller's Companion or
  Compendium record states.

### D6. `FormationShape` stays, derived for English dances

**Author's call.** English dances keep writing `formation_shape` and
`formation_improper`, now **derived** from the fields, so that contra and
square code, search, sync with older builds and the archive keep working.
The fields are the record; the shape is a projection of them. Contra's and
squares' formations don't change (ADR-006 §9.1 point 2, ADR-007 §8.1).

| Fields | Derived shape |
| --- | --- |
| longways, many, minor 2 | `dupleMinor` |
| longways, many, minor 3 | `tripleMinor` |
| longways, many, minor none (ECDDB's blank) | `dupleMinor` (D8) |
| longways, many, minor `unspecified` | `longways` |
| longways, set of 2 | `twoCoupleSet` |
| longways, set of 3 to 6 | three- to six-couple longways |
| longways, any other set size | `longways` |
| circle with `sicilian` | `sicilianCircle` |
| circle | `circle` |
| square | `square` |
| anything else, or unit `trio` or `person` | `other` |

`formation_improper` is true when any couple is improper or the
arrangement is `improperUnstated`.

### D7. Projections into the fields

**From the shapes English dances have today**, a one-time migration.
Nothing is lost, and nothing is stated that the shape did not state. Each
row derives back (D6) to the shape it came from, so the migration leaves
every existing English dance's `formation_shape` unchanged:

| Stored today | Fields |
| --- | --- |
| `dupleMinor` | longways, many, couple, minor 2 |
| `dupleMinor`, improper | the same, 1s improper |
| `tripleMinor` | longways, many, couple, minor 3 |
| `tripleMinor`, improper | the same, `improperUnstated` |
| `twoCoupleSet` … `sixCoupleLongways` | longways, set of 2 to 6, couple, minor none |
| … improper | the same, `improperUnstated` |
| `longways` | longways, many, couple, minor `unspecified` |
| `longways`, detail "Becket" / "Becket CCW" | the same, Becket clockwise / counterclockwise |
| `circle` | circle, set `unspecified`, couple |
| `sicilianCircle` | circle, many, couple, minor 2, Sicilian |
| `square` | square, 4, couple, minor none |
| `other` | other, the rest `unspecified` |

"1s improper" for an improper duple minor is the English convention, and
the only reading a duple minor's improper flag has had. A detail keeps
whatever it said beyond the words a projection read.

**From Caller's Companion**, on import:

| Caller's Companion | Fields |
| --- | --- |
| Duple Minor, Proper | longways, many, couple, minor 2 |
| Duple Minor, Improper | the same, 1s improper |
| Duple Minor, Becket | the same, Becket counterclockwise when `Direction` is CCW, else clockwise; direction `unspecified` from the text export, which has no `Direction` |
| Triple Minor | longways, many, couple, minor 3 |
| Triplet / Quadruplet | longways, 3 / 4, couple, minor none |
| … Improper (on anything but a duple minor) | the same, `improperUnstated` |
| Square | square, 4, couple, minor none |
| Type "Sicilian Circle" | circle, many, couple, minor 2, Sicilian |
| Type "Circle Mixer" | circle, `mixer = true` |
| Other | other, the source's words as the detail |

#2787 stopped both losses in §1.3 within today's shapes, as an improper
flag and a Sicilian circle; these projections keep them, and say with
`improperUnstated` that the source names no couples.

**From ECDDB**, on import: field for field. Its 13+ is `many` unless the
instructions state a number; its additional formation information is the
primary formation's detail.

### D8. A blank minor set reads as a duple minor

**The maintainer's assumption, to confirm with ECDDB.** In ECDDB a
many-couple longways with no minor set is the convention for a duple
minor, "assumed unless otherwise stated". The field is **stored** as ECDDB
gives it (blank is `none`), and the app **reads** it as a duple minor in
the derived shape (D6) and the display. If ECDDB's answer differs, only the
reading changes, not stored data. Only `none` reads this way: a minor set
that is `unspecified` says nothing, and derives `longways`.

The snapshot does not settle it. Most many-couple longways dances there
**state** a minor set of 2 (about four in five; most of the rest state 3),
and the blanks are few, about one in twenty. More than half of the blanks
come from four or five transcription sources; otherwise they look like
the dances that state the 2. That reads as much like an entry left
incomplete as like a convention, so the question stays open (§6).

### D9. When sources disagree

- **A value imported from Caller's Companion gives way to ECDDB** (D1): a
  dance linked to its ECDDB record takes ECDDB's formation without a
  "Variation?" prompt. **The maintainer decided.**
- **A value the person entered by hand** still goes through the variation
  prompt (#686), as today. **The maintainer decided.**
- **ECDDB stating less is not a disagreement.** `unspecified` never
  overwrites a stated value.

**Author's call:** to know which case applies, each formation records
where it came from: `ccImport`, `ecddb`, another import, or `entered`.
Editing a formation by hand makes it `entered`.

## 3. Rationale

- **Fields, not more shapes.** Every combination ECDDB can express would
  otherwise need its own `FormationShape` value: shape × set size × unit ×
  minor set × arrangement. The F2 list already spells out three- to
  six-couple longways one by one. Fields keep every combination
  expressible and make each fact searchable on its own, which ECDDB's own
  roadmap wants ("search by … formation").
- **English only, for now.** The maintainer ruled that contra's shapes do
  not change (ADR-006 §9.1 point 2), and ECDDB does not cover contra.
  Rejected: one formation model for every form, which reopens that ruling
  and migrates every contra dance for no contra gain. §7 says when to
  revisit.
- **Derive the shape rather than drop it.** Older builds, Device Sync,
  the archive and contra-oriented code all read `formation_shape`.
  Writing it from the fields costs one function and keeps them working.
  Rejected: a new formation column that replaces the shape for English
  dances, which an older build would read as an unknown shape and skip.
- **Store the blank, read it as duple minor.** Storing "duple minor" would
  state something ECDDB did not, and be wrong for good if ECDDB's answer is
  different.

## 4. Consequences

- **Storage.** New columns on `dances` for the variant formation list and
  its fields, and a schema version. `Progression` gains three values; a
  build that predates one skips a dance that carries it, with a warning,
  as for formation shapes today.
- **Privacy registry.** Each new column is classified in the same PR,
  as the existing formation columns are: non-personal, about no one,
  shareable (`_choreography`).
- **Archive, `.ccshare` and Device Sync** carry the fields; the sync
  allow-list and archive key versions change with them.
- **Editor.** An English dance's formation is chosen field by field,
  starting from the common cases (duple minor, triple minor, a numbered
  longways set), with a way to add a variant formation.
- **Numbered places** (ADR-006 §6.4) come from the set size and minor set,
  not the shape.
- **Imports.** The Caller's Companion import changes as D7 says; that
  change fixes data loss and can ship before the rest.
- **Debt accepted.** Two representations of an English formation exist,
  the fields and the derived shape, until contra adopts the fields or the
  shape is retired.

## 5. Out of scope

- Figures. Dilip Sequeira's review of ADR-006's figure registry is a
  separate revision of ADR-006.
- Importing from ECDDB. This record defines where its formations go; the
  importer is not yet designed. ECDDB shared a database snapshot on
  10 December 2026 for research.
- Contra and square formations.

## 6. Questions for ECDDB

The other questions for ECDDB are listed in
[ADR-006 §11](006-english-country-dance-canonical-grammar.md#11-how-to-respond),
which points here for these.

1. **A blank minor set.** Is a many-couple longways with no minor set a
   duple minor by convention (D8)? Most many-couple longways dances state
   the 2, so are the blanks deliberate, or entries left incomplete? And how does ECDDB
   record a longways dance for as many as will that has no minor set at
   all?
2. **Improper couples not stated.** Would ECDDB take a value for "some
   couples improper, which not stated" (D4)? It is what most older sources
   and Caller's Companion libraries say.
3. **Becket direction, permutations and `unspecified`** (D4). Are these
   worth fields in ECDDB, or better left to the free text?
4. **Progression per variant formation.** Does a variant formation keep
   its own progression, as ECDDB's form allows?
5. **Mixers.** Is a mixer a progression in ECDDB's model, or would ECDDB
   record it beside the progression, as the app does (D5)?

## 7. Revisit triggers

- ECDDB answers any question in §6 differently from this record's reading.
- ECDDB publishes its data, fills in its figure glossary, or changes its
  formation fields.
- Contra or square dances need a formation the shape list can't express,
  which would argue for one model for every form.

## 8. Implementation status (amended 22 December 2026)

**The maintainer decided** on 22 December 2026 to start implementing with the
parts that don't depend on ECDDB's answers (§6), and to incorporate the
answers later. The ADR stays Proposed until those answers are in. The staging
and everything else in this section are the **implementer's calls**, for the
maintainer to review.

### 8.1 What is built

Stage 1 is the record underneath: `EcdFormationFields`
(`ecd_formation_fields.dart`) holds shape, set size, unit, minor set, improper
couples, `improperUnstated`, Becket and its direction, Sicilian and
permutation. A dance stores, backs up, shares and syncs them.

Stage 2a (23 December 2026) sets and shows them (§8.4), and stage 2b
(24 December 2026) finds dances by them (§8.5). A spreadsheet import writes
them, from the words this app's own export uses (§8.4). Stage 3 (24 December
2026) writes them from Caller's Companion (§8.6).

### 8.2 Where it differs from §2

- **No one-time migration (D7).** The D7 table is applied when a formation is
  read, not written into every dance. A dance stores fields of its own only
  when they say more than its shape does. An existing dance therefore keeps
  its bytes, its sync hash and its `updatedAt`, and D7's promise that nothing
  is lost or invented holds because nothing is rewritten. Rejected: migrating
  every English dance, which would make each device republish its whole
  English library to say what the shapes already say.
- **A change of shape made without the fields wins.** Version 1.0.0 can
  change a shape and send the dance back with the fields as they were. Fields
  that disagree with the shape, the improper flag or the Becket words are
  ignored when read, and removed when the dance is next saved in this
  version's editor. **Limits:** other words typed into the detail are not
  read, so a detail of "1s improper" does not correct fields that say the 2s;
  and fields apply again if the shape they describe is put back. Fields only a
  newer version can read are kept by a save that leaves the English form, the
  shape, the improper flag and the Becket words alone, and dropped by any
  other.
- **Fields are kept as received**, even on a dance 1.0.0 has moved off ECD,
  or holding a value only a newer version knows. Dropping them on arrival
  would leave two devices holding different versions of a dance under one
  `updatedAt`, which Device Sync can only ask the user to settle.
- **An import changes only the fields it states beyond the shape**, where the
  dance's own still agree with it, by D9's rule that `unspecified` never
  overwrites a stated value. What the source's shape implies by itself, such
  as a longways set being for as many as will, does not count as stated.
  Fields only a newer version can read are kept whole. Where the two together
  would describe another shape, the import's formation is taken whole.
- **The Becket words stay in the detail (D4).** The direction has its field,
  and `detail` still starts "Becket" or "Becket CCW", because 1.0.0 shows
  only the detail. A Becket longways of any size derives `longways` for the
  same reason, not the numbered or duple shape D6's table would give.
- **`unspecified` is written by leaving the key out**, as every optional field
  in the sync format is.
- **Set size stops at 99**, a bound on what a file can hold, not a rule about
  dancing.

### 8.3 What waits for ECDDB's answers

- Variant formations (D3; §6 question 4).
- A progression per formation and the new `Progression` values (D5; §6
  questions 4 and 5).
- D8 is built as written: a blank minor set derives a duple minor. Nothing
  writes a blank yet. The derived shape is stored, so if the answer differs,
  changing the reading must also accept the shape stored under this one.

D9's record of where a formation came from is needed only once there is an
ECDDB import, and is left to that work.

### 8.4 The editor and the display

These are the **implementer's calls** too.

- **The Formation field stays the starting point** (§4), and a folded **More
  about the set** panel holds the rest: set size, unit, minor set, Becket,
  the couples that start improper and the finishing order. Picking a formation
  starts the panel over from what that formation says. Rejected: a field per
  value on the page, which most dances, whose shape says it all, would only
  have to scroll past.
- **"No minor sets" is not offered for a set of as many as will**, because it
  would read as a duple minor (D8). So the app still writes no blank.
- **A set of trios or of single dancers is stored as `other`** (D6) and shown
  by its set, such as "Circle, trios".
- **A Becket is set in the panel, which writes its words into the detail**, or
  by typing those words on a longways set, the one shape on which they speak
  (§8.2). Picking a formation takes the words away with the Becket, and so does
  a change to a type that does not have the set's shape.
- **A formation is shown as its shape, then what the shape leaves out**, as in
  "Longways, 8 couples, 1s and 3s improper". A spreadsheet cell keeps the shape
  as every version writes it, with the rest as words in the detail, so the file
  still imports into 1.0.0, which leaves the words there. This version reads
  them back into the fields, in the app's language or English, only where the
  result would be written as the same cell; otherwise they stay in the detail,
  as a caller's own words do. What the words leave out reads as the shape's
  name says it: "no minor sets" and a Becket's unstated direction are not
  stated in the file, a longways set of no stated size reads as one for as
  many as will unless its minor sets show otherwise, and a numbered set of no
  stated unit reads as couples. A Becket in a circle or a square stays a word.
- **Only an English dance is shown by its fields** (`Dance.shownFormation`):
  1.0.0 can change a dance's type and leave them behind.
- **Two versions that read alike in a sync conflict say which field differs**,
  since the label leaves out "no minor sets", a Becket's direction and whether
  a numbered set's unit is stated.
- **A set smaller than its couple numbers is noted, not refused**: the panel
  says which of the improper couples and the finishing order a set of that size
  does not have. Rejected: dropping them when the size changes, which would
  lose them to a slip, and refusing to save, which would stop a dance being
  kept as its source gives it. The numbered-place checks (§4) are a later
  stage.
- **A dance whose shape English does not offer**, such as one an old import
  left, does not show the panel until its formation is changed: the fields
  cannot say such a shape, and setting one would lose it. Nor does one whose
  fields only a newer version can read, for the same reason.

### 8.5 Search

These are the **implementer's calls**, except where one says otherwise.

- **One filter section, More about the set**, with a labelled group for each of
  set size, unit, minor set, Becket and the couples that start improper. The
  finishing order (`permutation`) is not one: few dances are likely to state it.
- **It finds a dance by what its formation says, however it is stored**: a
  four-couple longways states a set of 4, though it stores only its shape
  (§8.2). The database calls the same function the labels use rather than
  repeating the rule in SQL. Rejected: columns for the fields, which would need
  a schema version and could fall out of step with the shape.
- **The Formation filter still goes by the derived shape** (D6), so a set of
  trios is under Other there.
- **A choice of couple finds every dance where that couple starts improper**,
  whichever others do.
- **What is not stated is not a choice**, except where a dance states half of
  a fact: improper without saying which couples, or Becket without a direction.
- **A saved search keeps the choices under one optional key.** The maintainer
  approved this on 23 December 2026: 1.0.0 lists a search that uses it as
  unreadable and keeps it, and every other saved search is unchanged.

### 8.6 Caller's Companion

Every row of D7's Caller's Companion table but one says what a shape, the
improper flag and the mixer flag already say, so those dances store no fields
(§8.2). The exception is a **Becket**, which stores its minor set of 2 and its
direction. The rest of this section is the **implementer's calls**.

- **The words that name a Becket are read whole or not at all.** Where they say
  only a Becket, one direction and a set ("Becket triplet, CCW"), the fields
  take them. Where they say anything more ("Becket; ladies turn clockwise"),
  they stay in the detail and give no direction, and no minor set unless they
  name the set. Rejected: picking a direction out of longer text, which can
  store the opposite of what it says.
- **A Becket goes the way `Direction` says**, else the way those words say. A
  `.USR`'s Becket start with neither is clockwise (D7), and that counts as
  stated; one named only in words, as in the text export, states no direction.
- **A Becket is a duple minor's unless the words name another set**: a triple
  minor gives a minor set of 3, a triplet or quadruplet a set of 3 or 4.
- **A Becket or Indecent start on any other set is kept as a word in the
  detail**, where all but a triple minor's was dropped. Only a longways set
  takes it as a Becket. Rejected: the Becket field on a triplet, which would
  store the shape as a plain longways (§8.2) and show 1.0.0 less than the
  triplet it shows now.
- **Four facing four stays the contra shape it is imported as.** D7 does not
  place it, and what it is in ECDDB's fields is not settled here.
- **Dances imported before this are not changed.** Importing one again changes
  the fields the source states (§8.2), its minor set included, and never turns
  round a Becket whose direction the source does not give.
