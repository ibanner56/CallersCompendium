# ContraCompiler — Grounding Fundamentals

> Living reference for the core domain model. Captured to retain fidelity across the
> project. **The user defines all decisions**; this doc records only what has been
> explicitly decided, plus clearly-labeled open questions. Update it as decisions land.

---

## 1. Purpose

ContraCompiler is a "compiler" (written in Dart) that:

1. Takes an **ordered list of operations** ("figures") drawn from a predefined taxonomy.
2. Applies each operation, in order, to a **matrix** representing dancers on the floor.
3. Confirms whether the resulting matrix is a valid **output state** matching a named
   **success criterion** supplied alongside the operations.

Example request: operations `[A, B, A, C, B, D, A]` with success criterion `DI-SINGLE`.
(Operation names and success-criterion names are illustrative until defined.)

> The compiler's **execution model** (stateless functional core, fold over operations,
> independent success-state oracle, precondition error exits) lives in `architecture.md`.
> This doc covers the **domain state-model** (formations, encoding, progression mechanics).

### 1.1 Standing rule — this model is the source of truth

There is a **separate, older project** — `ContraDanceVerifier` (C#), a sibling of this repo —
that solves an adjacent problem. It is a legitimate source of *domain* learnings, and its figure
handlers and triage reports are worth mining. It is **not** an authority on this compiler.

The two differ at the foundations, not just in style:

| | ContraDanceVerifier | ContraCompiler |
|---|---|---|
| Grid | 2×2 local hands-four (`Nx2` extended) | 6×5 side-column matrix, centre cells c1–c3 |
| Dancer | `Role {Man, Woman}` + couple number | role1/role2 + couple identity |
| Facing | `{Up, Down, Left, Right, Center, Out}` | adds **`flexible`** (genuinely unresolved) |
| Input | **free text**, ~60 regex handlers, first match wins | **structured params** from the taxonomy |
| Oracle | **row only** — "column doesn't matter"; Becket passes on *total error ≤ 3* | **exact placement** |
| Progression | implicit in some figures (e.g. arch-and-dive bakes it in) | **explicit `progression` flag**, verified |

The oracle row is the one that matters most. A dance "passing" over there is a much weaker claim
than compiling here, so **their passing corpus cannot be used as an expected-output oracle.**

**The rule, therefore, with zero exceptions without the user's explicit confirmation:**

> When a learning, claim, or implementation in the legacy project **contradicts** this project's
> model — or cannot be reconciled with it — **assume this implementation is correct** and **ask
> the user** whether that assumption holds. Do not "fix" this project to match theirs, and do not
> silently adopt a behaviour that countermands these fundamentals.

The reasoning is that a contradiction is far more likely to be an artifact of their different
representation than a defect here: a transformation that is right on a 2×2 grid with a row-only
oracle can be wrong on an exact 6×5 one, and vice versa, without either being a bug. Read their
work for *what the dance figure does in the real world*; keep the geometry ours.

---

## 2. Scope

**In scope now:** **Duple** formations only.

- A "hands four" (a.k.a. **hands 4** / **h4**) is the duple grouping: **4 dancers**.
- A contra **line / set** is made of multiple such groups stacked down the hall.

**Deferred (stubbed, future work — will NOT reuse duple definitions):**

- **Triple** formations (6 dancers per group).
- **Three-facing-three** (6).
- **Four-facing-four** (8).
- Any other / unrecognized formation.

> Rationale: for nearly every operation, non-duple formations produce **different**
> results than duple, so each will need a complete, separate set of definitions. Until
> then, they are stubbed as pending tasks.

---

## 3. Terminology

| Term | Meaning |
|---|---|
| **Hands four / h4** | One duple group of 4 dancers (2 couples). |
| **Set / line** | The whole line of dancers = multiple h4 stacked down the hall. |
| **Lark / Robin** | The two **roles** (gender-free). Other dialects: Gent/Lady, Man/Woman, Lead/Follow. |
| **#1 couple / #2 couple** | The couple **number**. Historically "Actives"/"Inactives"; that distinction is weaker today. |
| **Couple A / B / C / D …** | Stable **identity** of a couple, tracked as it moves through the set. |
| **Top / bottom of the hall** | Top = above the first row; bottom = below the last row. |
| **Progression** | An explicitly-flagged operation that moves couples on to new neighbors (see §10). |

A couple is two dancers: e.g. couple 1-A = **L1-A** (Lark) + **R1-A** (Robin).

---

## 4. The Matrix

- **Empty rows are not represented** — the matrix holds only rows that contain dancers.
  (Empty **columns** c1–c3 **are** kept; see below.)
- Each **h4 occupies 2 rows × 5 columns**: the #1 couple on the upper row, the #2 couple
  on the lower row (no gap row between them, no buffer rows at the ends).
- **N** hands-four stacked vertically ⇒ full matrix is **(2·N) rows × 5 columns**.
- **Cell = decimal value** of a per-dancer bitmask (see §5). **`0` = empty space.**

Row layout within an h4 block (2 rows, block-relative, **at the standard start**):

```
 block row 0 (upper)   #1 couple      (faces DOWN the hall)
 block row 1 (lower)   #2 couple      (faces UP the hall)
```

> **Important:** h4 boundaries are **not** simply fixed row pairs — after a progression the
> first h4 can begin at row 1 instead of row 0. The boundary is determined by the couple
> **numbers**, per the governing rule in §10. Absolute row `2i`/`2i+1` pairing only holds
> while the first h4 begins at row 0.

The **middle columns (c1, c2, c3)** are retained to give figures room to resolve coherently
(only c0 and c4 hold dancers at the standard start; the precise reasons for the middle
columns emerge as operations are defined).

### Orientation (fixed / derived)

Derived from the user's start + normalization rules (see §8):

| Axis | Low index | High index |
|---|---|---|
| Rows | **r0 = top / North** | last row = **bottom / South** |
| Cols | **c0 = West** | **c4 = East** |

---

## 5. Dancer Encoding

Each dancer is a bitmask; the matrix stores its **decimal** value. Bit semantics are
computed on demand (avoids a dynamically-sized enum type as couple count grows).

Bit layout (read from the **right**; the couple-id field grows with the number of couples):

```
   … [ couple-id one-hot ] [ number ] [ role ]
        (N bits)             (1 bit)    (2 bits)

   role   (bits 1..0): 01 = Lark,  10 = Robin      (00 only for empty cell = 0)
   number (bit 2):      0 = #1 couple, 1 = #2 couple
   couple-id (bits 3+): one-hot, ascending powers of two:
                        A = …0001, B = …0010, C = …0100, D = …1000, …
```

**Decode helpers** (value `v`, `0` = empty):

| Property | Test |
|---|---|
| Empty | `v == 0` |
| Lark | `v & 1 == 1` |
| Robin | `(v >> 1) & 1 == 1` |
| #1 couple | `(v >> 2) & 1 == 0` |
| #2 couple | `(v >> 2) & 1 == 1` |
| Couple-id | `v >> 3` (one-hot: bit index 0→A, 1→B, 2→C, 3→D, …) |

Because couple-id is one-hot from the low end, a couple's id value is **stable regardless
of set size** (A always contributes 8, B 16, C 32, D 64, E 128, F 256, …). Bit width =
**N** (couple-id) + **1** (number) + **2** (role), where N = number of couples.
- Single h4 (2 couples) ⇒ 5-bit values (e.g. L1-A = `01001` = 9).
- Two h4 (4 couples) ⇒ 7-bit values (see §11).
- Three h4 (6 couples) ⇒ 9-bit values (see §10.3).

### Invariant vs. mutable

- **Invariant:** `role` (Lark/Robin) and `couple-id` (A/B/C/D). The one-hot couple-id is
  what lets us follow a specific couple as they move up/down the matrix.
- **Mutable:** `number` (#1 ⇄ #2). A couple's number changes at progression when it reaches
  an end of the set (§10).

> Note on the initial pairing: at the standard start, odd-lettered couples (A, C, …) are
> #1 and even-lettered (B, D, …) are #2. This is a **starting** condition, not a fixed
> rule — `number` is mutable.

---

## 6. Facing

Facing **is tracked** — it affects position normalization after some figures and the
handling of progression at the ends of the set.

**Facing values:**

| Facing | Toward | Compass |
|---|---|---|
| **Up** | top of hall / r0 | North |
| **Down** | bottom of hall / last row | South |
| **Across →** | higher columns / c4 | East |
| **Across ←** | lower columns / c0 | West |
| **Flexible** | context-dependent — resolved by the following figure | — |

**Initial facing:** all **#1 couples face DOWN**, all **#2 couples face UP**. Facing can
change as a result of operations.

**Flexible facing.** Some figures (e.g. `circle`) leave dancers in a **flexible** facing —
the direction is not yet fixed and is **resolved by the following figure**, which pins it to
whatever it requires (up / down / across). Flexible facing propagates until a figure consumes
it (by normalizing relative to facing) or a progression sets a concrete facing (§10.2).
Because facing is excluded from success-state equality (architecture §3.5, D4), a dancer left
flexible at the end of the sequence does not affect the match.

> **Open decision (§12):** the bitmask encoding does **not** carry facing. How facing is
> stored (parallel matrix, augmented cell/object, separate dancer record, …) is a data-
> structure decision still to be made — and it must be able to represent the **Flexible**
> value in addition to the four directions.

---

## 7. Left / Right relative to facing (geometric reference)

Objective geometry used by the normalization rule (§8). A dancer's left/right depends on
which way they face:

| Facing | Dancer's LEFT | Dancer's RIGHT |
|---|---|---|
| Up (N) | West / c0 | East / c4 |
| Down (S) | East / c4 | West / c0 |
| Across → (E) | North / top (toward r0) | South / bottom |
| Across ← (W) | South / bottom | North / top (toward r0) |

---

## 8. Position Normalization

When standing as a couple, dancers **normalize** their side **relative to their facing**:

- **Lark → to their LEFT.**
- **Robin → to their RIGHT.**

This is **not** a hard rule that every figure ends normalized, but several figures resolve
to normalized positions based on the direction the dancers face (up / down / across → /
across ←).

**Confirmed cases (up/down), consistent with the standard start and the example matrix:**

- **1s face DOWN** ⇒ Lark→left = **c4**, Robin→right = **c0**.
- **2s face UP** ⇒ Lark→left = **c0**, Robin→right = **c4**.

**Resolved case (across → / ←):** a couple facing **across** the set stands **stacked in a
single column** (both dancers in the same column, adjacent rows). Applying §7 directly:

- **Facing Across →** ⇒ LEFT = toward r0, so **Lark takes the upper row** (lower index),
  Robin the lower row.
- **Facing Across ←** ⇒ LEFT = toward the bottom, so **Lark takes the lower row** (higher
  index), Robin the upper row.

Instantiated in a hands four facing **in**: the **c0** pair faces Across → (Lark r0, Robin r1)
and the **c4** pair faces Across ← (Lark r1, Robin r0). Worked example: `swing` with
`where:sides, face:in` (taxonomy). See also `courtesy_turn`, `chain`, `right_left_through`.

> **Note:** it is the **up / down** case — not the across case — in which a couple falls along
> a **row** rather than a column: that is the line-of-four form produced by `swing`
> `face:down` / `face:up`.

> **Caveat — normalization is not universal.** Several figures *preserve* handedness rather
> than imposing it. The courtesy turn of `right_left_through` wheels the couple rigidly, so
> **the turned dancer ends on the RIGHT and the turner on the LEFT**; lark-left/robin-right is
> the common case there, not the rule, and a couple arriving cleanly inverted ends inverted. A
> standalone `courtesy_turn` does impose it: each couple ends facing in, the turner on the left
> *(user-ruled 2026-12-05; see the `courtesy_turn` entry)*. A `chain`
> instead places the turned dancer by its pull-by hand: on the right after a right-hand chain,
> on the left after a left-hand one (`taxonomy.md`, `chain`).

### 8.1 The line of four (transient formation)

The **line of four** is the first structure that uses the middle columns §4 reserved. It is a
*transient* formation — dancers pass through it mid-dance; no dance starts there (§9), except
where the Swingline Stapler starts a dance from the line its last swing leaves (§10.10).

**Shape.** All four dancers of one h4 stand in a **single row**, spanning the hall:

```
 slots:   s0    s1   (—)   s2    s3
 cols:    c0    c1    c2    c3    c4
                      ^ empty: the set's centre line
```

**Side preservation.** The column pair standing on c0 occupies `{c0, c1}`; the c4 pair occupies
`{c3, c4}`. Dancers do not change sides of the set merely by forming a line.

**Which row (facing-derived).** A line facing **Down** occupies its h4's **upper** row; facing
**Up**, the **lower** row — i.e. the row it would travel *from*. When a figure reverses facing,
the line **migrates rows** accordingly. This holds without exception, including when facing and
travel disagree (`down_the_hall` with `facing: backward`).

> The row index of a line is a **normalization slot, not a hall position.** Travel up or down
> the hall is *not* a matrix transformation — it is a movement of the entire matrix, so it
> produces no displacement (see `down_the_hall`). The row therefore carries no information
> beyond orientation, and deriving it from facing keeps one exception-free rule.

**Normalization on formation.** When a line is *formed*, each pair normalizes lark-left /
robin-right relative to **facing** (§7) — never relative to travel. (`swing`'s `where:sides`
entry says "relative to travel" only because there the two always coincide.)

> **Normalization is a property of forming the line, not an invariant of it.** Figures that
> reverse facing while leaving slots in place — `turn_alone`, and the `slidingDoors` ender —
> necessarily leave the line **inverted**, which is physically correct: about-face without
> moving and the dancer on your left is now on your right. A line of four may therefore be
> non-normalized, and figures **must not** silently re-normalize one (see `down_the_hall`,
> conditional gather).

**Leaving a line by a swing.** A swing that finishes across the set (`face: in` or `out`) danced
from a line of four takes each half of the line as one of its pairs, and each pair finishes on the
side its half stood on, so the swing returns the line to the side lines. The halves must be the
swing's `who`, as the side-column pairs must; a swing naming anyone else is refused. A swing
finishing up or down the hall leaves the line as it stands, which keeps the hall figures' gather
conditional *(agent's call, generalised from Hudson's 2026-12-04 positions for Kindred Spirits,
whose partner swing out of a down-the-hall line ends with each couple on its own side)*.

**Worked instances.** `swing` `where:sides` `face:down` / `face:up`; `down_the_hall` /
`up_the_hall` and their enders.

---

## 8.5 Waves (formation geometry)

> **Status:** the geometry below is **user-ruled and confirmed**, and
> `form_short_waves`, `form_long_waves` and `form_a_long_wave` now implement it. The
> remaining wave figures (`pass_the_ocean`, `rory_o_more`) and every quarter-turn amount
> are still deferred. See §12.

A wave is a line of dancers with **joined hands and alternating facing**. It was the single
largest gap in the model: it gated five held figures outright, and every quarter-turn refusal
in the taxonomy exists because a quarter turn lands in a wave. Three of those five are now
built (§8.5.1–§8.5.6 below are what they implement).

### 8.5.1 The offset rule (short waves)

Two dancers facing each other cannot join *matching* hands while squarely aligned — my right
hand is on my right side, yours is on yours, and facing each other puts those on opposite
sides of the space between us. Joining them requires a **sideways offset**:

> **To join RIGHT hands, each dancer steps toward their own LEFT.**
> **To join LEFT hands, each dancer steps toward their own RIGHT.**

In the matrix the offset is a **single column**, and because the outer lines sit on the grid
edge, only one of each facing pair can actually move:

> **The dancer whose step would leave the matrix HOLDS; their opposite absorbs the whole
> offset.**

Rows never change (except where §8.5.10 trades a side's rows to seat the wave named). **c2 is never occupied** — it stays the true centre line of the set,
which is precisely what §4 reserved the middle columns for.

**Worked example — a short wave from the standard duple-improper start** (2 h4, 4 couples).
Left/right are read off the §7 table.

*Right-hand wave* (everyone steps to their own left):

```
 .   R1-A  .    .   L1-A
L2-B  .    .   R2-B   .
 .   R1-C  .    .   L1-C
L2-D  .    .   R2-D   .
```

| Dancer | Faces | Own left | Result |
|---|---|---|---|
| R1-A (r0,c0) | Down | East | steps to **c1** |
| L2-B (r1,c0) | Up | West | off-grid — **holds c0** |
| L1-A (r0,c4) | Down | East | off-grid — **holds c4** |
| R2-B (r1,c4) | Up | West | steps to **c3** |

*Left-hand wave* (everyone steps to their own right) is the mirror:

```
R1-A  .    .   L1-A   .
 .   L2-B  .    .   R2-B
```

**At the standard start the effect reads role-uniformly** — right-hand ⇒ the Robins step in,
left-hand ⇒ the Larks step in — because facing is role-uniform there. That is a *consequence*,
not the rule. The rule is facing-relative, and away from the standard start (after a
progression, in Becket, or mid-figure) the two readings diverge. **Implement the facing rule,
never the role shorthand.**

### 8.5.2 The hand is not stored — it is geometry

Because the offset direction differs between the two hands, **which hand a wave uses is
recoverable from the positions alone.** There is therefore **no wave flag and no stored
handedness**: the offset positions are the whole truth.

> This is a deliberate divergence from `ContraDanceVerifier` (§1.1), which stores a wave as a
> `("wave", dancerOrder, "RH"|"LH")` overlay that **never modifies grid positions** and is
> flattened by `MapWaveToGrid()` the moment any non-wave figure runs. That is a bookkeeping
> dodge around a 2×2 grid with nowhere to put an offset dancer. Our matrix has the room, so
> we model the geometry instead. Per §1.1 this divergence is intentional and ours governs.

### 8.5.3 Facing

Forming a wave sets **concrete alternating facings**, not `flexible`. A wave's defining
property is that adjacent dancers face opposite ways; leaving that unresolved would discard
the very thing that makes it a wave.

### 8.5.4 Leaving a wave

When a **non-wave figure** runs against dancers standing in wave offsets, the offsets are
**automatically normalized back to c0/c4** before it executes. Exiting is not the departing
figure's responsibility.

Two consequences worth spelling out, because both are load-bearing:

**A line of four is not a wave.** Both shapes occupy `{c0, c1, c3, c4}`, so they have to be
told apart, and the discriminator is the row count: a line of four puts all four dancers of a
band in **one** row and leaves the other empty (§8.1), while a wave leaves **two per row**. A
band holding a line is skipped untouched, and so is any single row holding four dancers even
when the band's other row is occupied: a wave never puts more than two in a row (three for a
centre wave), and a line formed beside a still-occupied row, as at an end of the set in Garden
Gate (Caller's Box #18216), must not be collapsed. `c2` is never used by a line of four, so a centre dancer is
a long wave — or a couple of the compressed long line down the centre (§8.5.16) or a Celtic knot line (§8.5.18),
which settling never meets: no figure but a star promenade a quarter past is danced from the centre line, none but a
pass by or a knot quarter from the knot's line down the set (any other figure settles its line across first), and a dance that ends
in it is deferred before the end check settles anything — and they return to **the side column their rank has left free**,
which is well defined precisely because a centre wave is role-scoped (§8.5.5).

**A wave's pair sharing a row takes its rows from its facing** *(2026-12-29; agent's call)*. One
role sliding past each other while the other turns alone ("Women slide right (past W) || Men turn
alone") puts each dancer beside someone new, but neither the slide nor the turn moves anyone to
another row, so each new pair stands in one row: `L2-B^ R2-Bv . . .` over `. . . R1-A^ L1-Av` in You
Can Get Your Own (Caller's Box #19639). Settling along the rows would put both in `c0`, which used
to crash. In a wave the dancers facing down are the top row's and those facing up the bottom
row's (§8.5.1), so each dancer of such a pair settles into the row they face from. A pair in the other
half of the band that faces one way is a two-faced line's half and settles as one (§8.5.12). Between
figures such a wave is seated in those rows straight away, everyone keeping their column
(`seatWaveRows`), so a progression flagged on the slide or on a figure after it re-groups the set
under an ordinary short wave. The alternative, moving the row when the dancer turns alone, was
left because a turn alone with no slide beside it would then put two dancers in one row and settle
wrongly.

**The wave figures normalize too.** They are defined over settled side columns, so letting
the rule run before them is what makes them composable: forming short waves twice re-forms
the wave from c0/c4 rather than compounding two offsets, and `form_a_long_wave`'s `out` case
needs no code at all, because returning a centre dancer to the line they left *is* this rule.
The figures that opt out are the ones **danceable while standing in a wave** — `balance`, whose
canonical use is balancing the wave itself, a `forward_and_back` outside long lines and the English
figures in place (`taxonomy.md`), which move nobody and say nothing about which line anyone is in, `rory_o_more`, whose whole subject is the wave it
slides (normalizing first would delete it), `stand_still`, and an `allemande` of a quarter or
three-quarter amount, which turns a pair from the wave it is holding (§8.5.7). A mirror turn of
such an amount keeps the offsets only to refuse a short wave (§8.5.20). A
`pass_through` along the set keeps the offsets only when the set stands in short waves, as it
walks forward out of them (§8.5.11). An `allemande` half by the two centre dancers of a two-faced line keeps the line
(§8.5.12), which also settles differently from a wave; an `allemande` whole or half by pairs already
holding that hand in short waves keeps the waves (§8.5.15); and a `circle` of an odd number of eighths
from centre long waves reads them before it settles them (§8.5.13); a `swing` that refuses from
the settled set walks a dancer in c2 forward to the side line it faces (§8.5.19). The test is
the figure's premise, not its effect: moving nobody is not enough. `balance_the_ring` needs a ring of four with hands
joined all the way round and `long_lines` is danced in the two side lines; neither shape is a
wave, so the dancers must come out of one before either can begin, and both settle like any
other figure.

### 8.5.5 Long waves

Long waves run **along** the set rather than across it, and split into two cases. Neither
uses the §8.5.1 offset: that rule exists to let dancers who face *each other* join hands, and
in a long wave you join hands with the dancers **beside** you along the line, whom you do not
face. The line is already parallel to the wave, so no sideways step is needed.

**Side long waves** (`form_long_waves`, plural) — both lines become waves **in place** at
c0/c4. **No dancer moves at all**; only facing changes. The facing is **across the set,
alternating in and out**, which is what makes balancing a long wave a balance right and left
along the hall. Its `who` names the pair facing **in**, everyone else facing out — so `who`
here is a **facing selector, not a set of movers**, which it can afford to be precisely
because there is no movement to scope. The alternation follows from the role-scoped `who`:
roles alternate down a line, so naming one lands the facings in, out, in, out.

**Centre long wave** (`form_a_long_wave`, singular) — **role-scoped**. One role steps into
**c2** and waves down the middle of the set; the other role **holds its line**. c2 is exact —
no offset. A dancer walks in facing the way they walk, which alternates down the set for free
because consecutive ranks step in from opposite lines. Its `in` and `out` flags name the two
directions of traffic: who is going into the centre column and, if someone is already there,
who is returning to the sides.

The capacity arithmetic is what makes this work, and is worth stating because it is easy to
get wrong: a rank holds **two** dancers, but c2 holds **one**. A centre wave therefore
*cannot* be danced by everyone. Since every rank contains exactly one Lark and one Robin, a
**role-scoped** `who` puts exactly one dancer per rank into c2 — the counts match exactly.
This is why `form_long_waves` and `form_a_long_wave` carry role defaults (`role1s` and
`role2s` respectively) rather than `everyone`: the role scoping is structural, not stylistic.

```
centre long wave, who: role1s (Larks in, Robins hold their lines)

 R1-A  .   L1-A  .    .
  .    .   L2-B  .   R2-B
 R1-C  .   L1-C  .    .
  .    .   L2-D  .   R2-D
```

Some dances deliberately disobey the side/centre convention; those are **exceptions, not the
rule**, and the model should encode the rule.

### 8.5.6 Entering a wave by a quarter turn

`form_short_waves` is not the only way into a wave. A turning figure taken **a quarter past**
a whole or half turn leaves its pair a quarter of a rotation off square, and that quarter is
exactly the §8.5.1 offset — so the pair lands in a wave rather than anywhere the matrix
cannot express. This is ruled for **`do_si_do`, `allemande` and `shoulder_round`** — the three
turns that carry a usable direction token — and for a `mad_robin` whose `direction` is stated
(the end of this section); every other member of the turn family still refuses a quarter, each
for its own reason (see `taxonomy.md`).

Five things define the short-wave landing of a pair facing each other along the set. An
`allemande` pair across the set lands in the centre column instead, as the end of this section
describes. A pair that is **already holding hands in a wave** is different again, and §8.5.7
covers it: there an `allemande` turns the pair rigidly, so the rules below about columns, rows
and facing do not apply.

**Along the set, for the wave.** The offset is a sideways step, so the turning pair must be
column-mates (facing each other along a line). An across-the-set pair already sits on the two
grid edges with nowhere to step, so `do_si_do` and `shoulder_round` refuse it
(`unsupportedParam`). An `allemande` across the set has a landing of its own instead, at the
end of this section, and so does a `shoulder_round` pair with one dancer in the centre.

**The direction token picks the wave.** `allemande`'s `hand` and the `shoulder` of `do_si_do`
and `shoulder_round` play the same part: `right` builds the canonical wave of §8.5.1, `left`
builds its mirror. Nothing new is stored — the landing is just the offset rule applied from
the pair's own facing.

**Rows never change.** A quarter slides each dancer one column toward the centre; it does not
collapse the pair into a single row. Two per row is what makes the shape a wave, and it is
the discriminator §8.5.4 relies on to tell a wave from a line of four.

**Three-quarters is a half and then a quarter — not the mirror.** The handedness is *not*
flipped. The half swaps the two couples between rows first, and the same handed quarter is
then applied from the cells they landed in, so the **other role** ends up in the centre.
`¼R ≠ ¾L`.

```
from the standard duple-improper start:

allemande/do si do RIGHT, 1¼          allemande/do si do RIGHT, 1¾
 .   R1-A  .    .   L1-A               .   L2-B  .    .   R2-B
L2-B  .    .   R2-B   .               R1-A  .    .   L1-A   .
```

**The wave owns the facing.** Whatever the figure would normally do to facing — `do_si_do`
preserves it, `allemande` rotates it, `shoulder_round` sets a determinate across-the-set
facing from the passing shoulder — is **overridden** on the quarter: every dancer takes
the wave's resting facing for the row they land in (§8.5.1 and §8.5.3, top row Down and
bottom row Up here). A wave whose dancers did not alternate would not be a wave, and that
property outranks the figure's own facing rule.

**An allemande across the set turns into the centre column.** *(Proposed 2026-11-25, user-ruled 2026-12-01; the
women's "allemande right 3/4" of Mary Cay's Reel, Caller's Box 10579, is the example.)* A pair
standing across the set that turns a quarter or three quarters ends standing **along** it, one above the other in c2: the centre long wave of §8.5.5. It is the §8.5.7 turn of a short
wave's centre pair, taken from facing: the dancer the rotation carries north takes the band's
top row, a right hand's quarter carrying the eastern dancer south and its three quarters
carrying them north, and both face across holding `hand`, so a right-hand pair has its northern
dancer facing east. Rows can change here, and the facing is the long wave's, not the short
wave's: the four rules above are for the along-the-set wave. As there, the facing the pair
started with is not read; the landing sets it. The pair may stand straight across in one row or on a diagonal, as long as
both are in one hands four's band; a diagonal pair facing along the set turns to the corners
instead (below). Two pairs of one band that would both need its centre cells
(partners straight across in both couples), or a pair whose centre cells are taken, still refuse
as an across-the-set quarter: which way that resolves is not known. So does a pair whose
landing is a cell where a pair of the same figure turning from its hold (§8.5.7) ends, as the
centre pair of a short wave does when its ends are named with it. Measured on the Caller's Box
mirror, it gained 8 dances and lost none, and it settles three that compiled only from §8.5.8's
retry before.

```
the Robins on a diagonal, after long lines:       Robins allemande right 3/4:

L1-A  .    .    .   R1-A                          L1-A  .   R1-A  .    .    (R1-A faces →)
R2-B  .    .    .   L2-B                           .    .   R2-B  .   L2-B  (R2-B faces ←)
```

**A diagonal pair facing along the set turns to the corners.** *(Hudson's positioning-sheet
note on The Chinese Shoe Breakdown, Caller's Box 1012, 2026-12-09: "From the sides, a quarter
turn either travels three columns forward, or wraps around a corner.")* An `allemande` pair
standing on a diagonal of one hands four, one dancer on each side line (c0 and c4, before any
settling) and one in each of the band's rows, with **everyone in the hands four facing into it
along the set** (top row Down, bottom row Up, as neighbours face), turns a quarter or three
quarters to the **corners** rather than into the centre column. Each dancer travels to the next
corner of the hands four the way the turn goes (counter-clockwise for the left hand's quarter
and the right hand's three quarters, clockwise for the others), where a dancer who is not
turning already stands, and stops in the inner column on that side (c1 or c3): a quarter that
carries a dancer along a side line keeps their side, one that carries them across the set takes
them to the other side. The pair ends as the centres of the band's short waves, **holding the
hand they turned by** (§8.5.2: the hand is the geometry), so a left-hand pair takes c1 in the
top row and c3 in the bottom row, §8.5.1's right-hand wave, and a right-hand pair the other
way round. The two who were not turning stay on their side lines as the waves' ends, each in
the row its side's turner left free. Everyone faces as the wave rests (top row Down, bottom row
Up). The rows follow the hand, so a right-hand ¾ goes to the same sides as a left-hand ¼ but in
the other rows *(Hudson ruled 2026-12-09)*.

*Agent's calls, not ratified:*
- Hudson's grid draws the larks of The Chinese Shoe Breakdown where this rule puts them
  (L1-A from (0,4) to (0,1), L2-B to (1,3)), with each robin in her own row beside her partner.
  The rule keeps §8.5.1's layout instead, one dancer on each side of each row, so the robins
  each take the other row of their side line and the set settles (§8.5.4) as any short wave
  does. After settling, both drawings put the same dancers on each side line.
- Only a pair facing along the set: turning every diagonal pair to the corners lost dances
  whose pair faces across, Becket diagonals such as Half Nelson (Caller's Box 8039).
- Only from the side lines: a pair already in a wave's offset columns, as §8.5.8's retry
  leaves the centres of a hey, turns into the centre column as before.
- The hands four's other two dancers must stand in its other two corners and not be turning
  in the same figure; otherwise the pair turns into the centre column (so partners on both
  diagonals of a band still refuse, as below).
- Not for a pair named by distance (`nextNeighbors`, or a role with the next neighbours' role,
  §10.14), and not inside a `meanwhile`, where the corners would move the hands four's other
  two dancers, who belong to the other part: there the pair turns into the centre column.
- A dance that does not compile with its diagonal pairs turning to the corners is compiled
  once more with every such allemande turning into the centre column, as the very last
  resort, and carries the warning `turnIntoCentre` at the first figure holding one (inside a
  container too). It is tried only when some pair did turn to the corners, after every other
  last resort (the nearest whole turn's own recompile does not try it), and it is all or
  nothing: a dance needing one turn each way does not compile. Snake in the Hey (294) and
  Zoroastrian Contra (2690) state their turns end "in center", and compile so.

Measured on the Caller's Box mirror against `rubric` at `e0367f3b`, with the swing in §8.5.19
and the Triple reading in §10.16 (all three together): 5,168 of 6,012 dances compiled in scope
before, 5,176 of 6,011 after (Splashing in The Waves, 5771, now refuses later, on a deferred
do-si-do 1¼ across the set, so it leaves the count). Eight dances were gained and none lost:
1012, 12486, 14036, 14276, 16344, 17909, 4256 and 6950. Five compiling dances moved: 2644, 2690
and 294 now compile through the `turnIntoCentre` last resort, and 12596 and 13568 take the
Triple reading. The core set is unchanged.

**A shoulder round across the set onto a side line.** *(Agent's call, 2026-12-08, from
Hudson's positions for Trip to Joy, Caller's Box 18413, on the Wave Turns sheet.)* A
`shoulder_round` pair standing in one row, one dancer on a side line (c0 or c4) and the other in
c2, that turns a quarter or three quarters ends on **that side line**, one dancer in each of the
band's rows: a long wave along the side (§8.5.5), the two joined at `shoulder`. A right shoulder
carries the eastern dancer south on a quarter and north on three quarters, and the northern
dancer faces east for a right shoulder, west for a left. Every pair of the figure must land so,
in cells nobody else stands in, or the turn falls back to the rules above and refuses as an
across-the-set quarter. The pair is read where it stands, before §8.5.4 would settle the centre
dancer back to a side. An `allemande` pair in the same place still refuses: its landing is not
known.

```
partners after Trip to Joy's long-wave balances:   partners shoulder round right 3/4:

L1-A  .   R1-A  .    .                            R1-A  .    .    .   L2-B   (R1-A faces →)
 .    .   R2-B  .   L2-B                          L1-A  .    .    .   R2-B   (L1-A faces ←)
```

**A shoulder round across a band into the centre column, while the other role shifts.**
*(Agent's call, 2026-12-09, from Hudson's grid for For Brinda, Caller's Box 15221.)* In a
`meanwhile` whose only other part shifts the other role, a one-role `shoulder_round` whose pairs
each stand across the set within one band, a dancer on each side line, and turn a quarter or
three quarters land where an `allemande` pair joined by that hand would (the centre column
above): "Women right shoulder round ¾ || Men shift right" leaves the robins in c2, the eastern
one in the band's top row. Every pair must land so, in cells nobody else stands in. On its own
the turn still refuses: Hudson drew One for Larry {Lynn Ackerson variant} (4860), where the
larks stay on the sides, with the robins beside them in c1 and c3 instead, a drawing this does
not build.

**A mad robin with a stated direction.** *(Agent's call, 2026-12-08, from Hudson's positions for
It's 3 am, and I'm Coming Home (19531, clockwise ¾) and For All, There Exists, Such That (15817,
1¼) on the Wave Turns sheet.)* A `mad_robin` a quarter past a whole or half turn, with its
`direction` stated, lands each pair of column-mates on a side line in **short-wave cells without
changing rows**: the column each dancer takes is the §8.5.1 offset for its row's resting facing,
and every dancer faces across into the set. Clockwise, three quarters takes the left-hand
wave's cells and a quarter or 1¼ the right-hand wave's; counter-clockwise mirrors that. With no
direction the landing is not known, and the quarter is still refused, as it is when any hands
four has a dancer who is not one of a pair of column-mates on a side line.

```
from the standard duple-improper start:

mad robin clockwise 3/4               mad robin clockwise 1/4 (or counter-clockwise 3/4)
R1-A  .    .   L1-A  .                 .   R1-A  .    .   L1-A
 .   L2-B  .    .   R2-B              L2-B  .    .   R2-B  .
```

**A turn a quarter past whole, after a turn of one role, as a whole turn.** *(Agent's call,
2026-12-08, from Hudson's notes on A Circle of Friends (72), The Mad Gypsy (11166), The Joy of
Eighteen (14063), Lost and Hopefully Found (19746) and For All, There Exists, Such That (15817):
"this is just Chris being over-literal about quarter turns".)* When a mixed pair's `allemande`, `shoulder_round` or
`two_hand_turn` a quarter past a whole or half refuses because it cannot land in a wave, and the
figure straight before it is a turn of `role1s` or `role2s`, the compiler tries the dance once
more as a last resort with that turn danced as the **nearest whole turn** (¼ and 1¼ round
down, ¾ and 1¾ up). The role's turn is read as having left its dancers a quarter in, which the
turn's odd quarter takes back out to the side lines. A dance that compiles that way carries the warning `extraQuarterWholeTurn` at the turn.
Measured with the two rules above on the Caller's Box mirror (rubric `4aa59427`), the three
compile 12 dances that were deferred before and lose none: 5,100 of 5,866 to 5,112 of 5,878 in
scope. Four of the twelve compile through this last resort.

### 8.5.7 A quarter turn from a wave

> **Status:** user-ruled (2026-11-22, for `allemande`): a pair already holding hands in a wave
> turns **from where it stands**. A `shoulder_round` whose pair stands in a wave joined on the
> side of its `shoulder` turns the same way, on every compile *(user-ruled 2026-12-02, from
> Hudson's notes on New Suspect Reel and Cha Cha Chatham; see below)*. `do_si_do` is not covered and still leaves
> the wave first.

§8.5.6 counts a turn from a pair **facing each other**, which is how a turn is called from an
ordinary position. A pair already standing in a wave is somewhere else: they are holding hands,
side by side and facing opposite ways, so a quarter of a turn rotates that hold through a right
angle rather than building one. Settling them back to facing each other first (§8.5.4) and then
turning would land every such turn a quarter off — which is exactly what the Caller's Box
dances that go *wave, allemande ¾, long wave, allemande ¾, wave* contradicted, by naming the
other role in the centre of the final wave.

The pair is turned **rigidly about its own midpoint**: positions and facings rotate together,
clockwise for the right hand and counter-clockwise for the left, through a quarter or three
quarters. Three holds are recognized, and a fourth below:

- **a short-wave side pair** — one dancer in a side column, the other in the offset column beside
  it, in the band's two rows, the top row facing Down (§8.5.1). The pair stand in one physical
  line across the set, so a quarter of a turn stands them **along** it: they finish in the side
  long wave of their own side column (§8.5.5), the dancer the rotation carries north in the top
  row, both facing across.
- **a side long-wave pair** — both in the same side column, in adjacent rows, facing across the
  set in opposite directions. A quarter of a turn takes them **across** the set: they finish as
  the side pair of a short wave, the dancer the rotation carries toward the centre in the offset
  column, each in the row the short wave gives their facing (top row Down, bottom row Up).
- **a centre long-wave pair** — the two dancers of one hands four standing in c2 after
  `form_a_long_wave`, in the band's two rows, facing across the set in opposite directions.
  *(Agent's call, 2026-11-24, extending the ruling above; not yet ratified.)* A quarter of a turn
  takes them across the set to the **centre pair of a short wave**: each a step either side of
  the centre line (c1 or c3), in the row the short wave gives their facing. The other role, which
  held its lines at c0/c4 while the wave stood in the centre, **joins that short wave as its
  ends**: each side dancer takes the other row from the centre dancer on their side and faces
  the other way. That is forced rather than chosen: left facing across in their lines, the side
  dancers would share a cell with the centre dancers the moment the wave settled (§8.5.4). The
  pair must be one hands four's; two Larks of neighbouring hands fours also hold hands down the
  centre line, but a turn they start is not covered and still refuses as an across-the-set
  quarter.

```
from the centre long wave, Larks in:               Larks allemande left 3/4:

R1-A  .   L1-A  .    .    (R1-A, L1-A face →, ←)    .   L2-B  .    .   R2-B   (face ↓)
 .    .   L2-B  .   R2-B  (L2-B, R2-B face →, ←)  R1-A  .    .   L1-A   .    (face ↑)
```

```
from a right-hand wave, neighbours on the sides:     allemande right 3/4:

 .   R1-A  .    .   L1-A                             R1-A  .    .    .   L1-A   (face →)
L2-B  .    .   R2-B   .                              L2-B  .    .    .   R2-B   (face ←)
                                                    (the Robins face in)
and a second 3/4 from there:

 .   L2-B  .    .   R2-B                             the Larks are now in the centre
R1-A  .    .   L1-A   .
```

**The centre pair of a short wave** is a fourth hold: one dancer in each offset column (c1 and
c3), in the band's two rows, the top row facing Down. Physically the two stand side by side in
the middle of one line across the set, so a quarter of a turn stands them **along** it: they
finish in the centre column (c2), the dancer the rotation carries north in the band's top row,
both facing across — the centre long wave of §8.5.5. The ends of the short wave stay where they
stand. *(Agent's call, 2026-11-24, which Hudson said was worth keeping; it is what lets a figure
danced from §8.5.8's short-wave reading turn out of it. On its own it gained one Caller's Box
dance.)*

```
the canonical short wave, Larks joined left:         Larks allemande left 3/4:

 .   L2-B  .    .   R2-B                              .    .   L2-B  .   R2-B
R1-A  .    .   L1-A   .                              R1-A  .   L1-A  .    .
                                                    (L2-B faces ←, L1-A faces →)
```

**Holding the hand is part of the hold.** Which hand a pair holds is read from the geometry as
always (§8.5.2). A pair whose hold is the *other* hand — an allemande left from a right-hand
wave — is not turning from a hold it has, so it leaves the wave and turns from facing each
other, exactly as before this ruling. So does every pair that is not one of the four shapes
above. A whole or half turn settles the wave first, except by pairs holding that hand in a
short wave (§8.5.15); a shoulder round of a whole or half turn always settles first.

**A shoulder round turns the same way.** It holds no hands, but a pair standing in one of the
four shapes with the other dancer on the side of its `shoulder` is placed exactly as a pair
holding that hand, and a quarter or three quarters of a shoulder round from there lands where
the allemande would. Hudson's notes on New Suspect Reel (109) and Cha Cha Chatham (11012) both
end on a neighbour shoulder round ¾ from the short waves of §8.5.8 that "places dancers in
progressed places", which only this turn gives. *(Proposed by the agent, since the notes ask
only for the retry and turning from the wave is what makes it land; Hudson ratified it on
2026-12-02, always on rather than only inside a retry.)* Measured alone against `rubric`
at `3a64ef83` (with the allemande's reading of §8.5.8 already in place), it gained 9 dances and
lost none.

### 8.5.8 Short waves after an allemande, shoulder round or hey — a retry

> **Status:** user-ruled (2026-11-24). Hudson: a figure that fails straight after an allemande
> is retried "from short waves instead", and the retry runs on a dance that lands elsewhere too,
> not only on a refusal.

An allemande that is not a quarter or three quarters (§8.5.6) settles back to the side lines,
unless its pairs already hold that hand in short waves (§8.5.15).
Often that is what the hall does, but sometimes the dancers finish it holding on in a short wave,
ready for what comes next, and the source does not say which. Jerry Goes to Camp (Caller's Box
10518) is the example: the Larks' left 1½ in the centre, then the neighbours' right 1¾, lands in
progressed places only when the Larks finish the 1½ as the centre of a short wave.

The **short-wave reading** of an allemande (`allemandeWaveReading`,
`engine/allemande_waves.dart`) is:

- **in the centre** — every turning pair started one on each side of the set: each of those
  dancers moves one column in (c0 to c1, c4 to c3), so the pair is the centre of a short wave,
  and every band's top row faces Down and bottom row Up (§8.5.1). Nobody changes row. The pair
  must finish in one band. Two who finish in one row, such as partners after an allemande 1½,
  are read the same way: the reading is only a retry, kept when the dance compiles from it
  *(user-ruled 2026-11-25)*. A pair that a progression's change-over sent out to an end is
  waiting, and stays where it is *(agent's call, 2026-11-24, from review)*.
- **on the side** — every turning pair started on one side line: the set is placed as
  `form_short_waves` would place it with that **outside** hand, so the centre joins the other
  hand. A neighbour allemande right gives the wave whose `centerHand` is `left`.

Across or along is read from where the pairs **started**, since a flagged allemande's change-over
may already have crossed the end couples. A quarter or three-quarter allemande already lands in
a wave and has no reading; neither does a set whose turning pairs are some across and some along,
or a centre allemande whose turners are not on the side lines, nor a whole, half or 1½ turn that
kept the short waves it was danced in (§8.5.15).

The compiler uses the reading as a **retry**, in four places (`compile`):

- When the figure **straight after** an allemande refuses, the fold is run again from that figure
  with the set in the allemande's short-wave reading.
- When a figure **further on** refuses, the fold is run again from the figure after each earlier
  allemande that has a reading, in order, until one compiles. Missing Duck (2754): the women's
  allemande ½ in the centre must leave them as the centre of a short wave for the partners'
  allemande ¾ and the slides after it *(Hudson's note, 2026-12-05: an allemande ½ gets the same
  retry as 1 and 1½; trying it past the figure straight after is the agent's call)*.
- When every figure runs but the dance **lands elsewhere** than the expected end, as when a figure
  further on refuses (above), the fold is run
  again from the figure after each allemande that has a reading, in order, until one compiles.
- When the figure straight after a whole-turn allemande refuses, the fold is run again from the
  allemande with the set in the reading of the figure before it (below).

**A shoulder round and a hey have readings too** *(Hudson's notes of 2026-11-25, built
2026-12-02; `waveReadingAfter`)*:

- a `shoulder_round` that is not a quarter is read as an allemande is, its `shoulder` in place
  of the hand. New Suspect Reel (109): the Robins' right shoulder round 1 can end with them
  joined in the centre and the neighbours on the sides.
- a `hey` whose **last pass is in the centre**, or a centre-opening full hey, stands the pair who
  made that last centre pass, or are about to make the next one, as the centre
  of a short wave, as the centre case above does. The pair who meet in the centre last is the
  pair who did not meet first. A side-opening half hey and a side-opening full hey end on that
  pass; so does the three-pass hey that stops to face the next neighbours. A centre-opening half
  hey ends on a side pass, but the Caller's Box counts its half hey as three passes, "WR;PL;MR",
  ending in the centre (Hudson, The Two Gypsies, 10846), so its reading is the three-pass set
  with the third pass's pair stepped in. A centre-opening full hey ends on a side pass too, and
  is read from where it ends: the pair in the inner places, who would meet in the centre next,
  are the wave's centres, as "Ricochet hey (M ricochet;NL;…;NL)" then "Balance wave of four
  (NL,MR)" has it in Rick O'Shay's Hay (6185) *(agent's call, 2026-12-03)*. The hey is walked
  pass by pass for this, and a
  ricocheted centre meeting is walked as one: the pair meet and go back, so a pair whose last
  meeting is a ricochet stands as the wave's centre on the side it came from, uncrossed. A hey
  the fold moved on from, such as a flagged hey whose change-over crossed the end couples, has
  no reading *(user-ruled 2026-12-02)*. The ricochet walk is the agent's call: Hudson asked on
  2026-12-02 that ricochet heys be looked at rather than given no reading, and it gained one
  dance, Coppertunity Knocks (18526).

The first retry after a refusal reads the figure **straight before** the one refusing, whatever it
is; the retry after a dance lands elsewhere, and the last one after a refusal, read every earlier
figure of the fold that has a reading.
One more retry after a refusal looks **past a whole-turn allemande** (once, twice, …): such an
allemande leaves the set where it found it, so the figure refusing after it is also retried from
the reading of the figure before the allemande, the allemande danced again from there. Renewal
(10679) needs it: "Hey 1/2 (WR;NL;MR)", "Partner allemande left 2", then "Balance wave of four
(PL,MR)" and the men's slide, which stands in the hey's short waves. Its `allemandeWaveRetry`
warning is at the refusing figure, two after the one read. Like the mismatch retry, it reads
only figures of a fold that is not itself a wave retry, and only figures that fold danced, so
it is not tried in a retried fold that starts at the allemande *(agent's calls, 2026-12-03)*.

Each way, the retried fold is kept **only if the whole dance compiles**, with an
`allemandeWaveRetry` warning at the figure after the one read (two after it, for the retry past a
whole-turn allemande); otherwise the original result is
reported unchanged. So it cannot cost a dance that compiles without it. Each figure is retried
this way at most once along one path, and a fold that is itself a wave retry makes no retry after
a mismatch, so a mismatch is retried from one figure's waves at most *(agent's call)*; a
refusal inside such a fold may still be. Unlike the end-effect retry (§10.7), this one does run on a dance that lands elsewhere:
there is at most one reading per allemande, shoulder round or hey, and only whole or half turns
and heys ending on a centre pass or full centre-opening heys have one, so a mismatch starts at most one re-fold per such
figure, none of which retries a mismatch again, and so does a refusal further on. On the Caller's
Box corpus that last retry took the harness from 37.7 to 40.0 seconds (one run each, 2026-12-05).
Before it, on the corpus the harness took
27 to 31 seconds with the shoulder round and hey readings and 26 to 27 without them (two runs
each, 2026-12-02).

A dance that compiles this way **passes**: the Caller's Box bridge does not treat it as a near
miss, and tries no other progression placement for it *(user-ruled 2026-11-25, replacing the
agent's near-miss call of 2026-11-24)*. Kaiser's Turnstyle (8017) compiles on its positional
placement this way, where the near-miss reading had moved it to the next-neighbours one.

*Measured 2026-11-24 against `rubric` at `4cc6c406`, with the centre-pair turn above:* 4,484 of
5,617 to 4,532 of 5,623 compiled in scope (79.8% to 80.6%), 48 dances gained (44 through the
retry after a mismatch, 3 after a refusal, 1 through the centre-pair turn alone), none lost, and
the Seattle core set from 573 to 577. The retry on refusals alone, without the centre-pair turn,
gained nothing: every such retry refused again at the same figure.

*Measured 2026-12-02 against `rubric` at `261af727`, for the shoulder round and hey readings
(the ricochet's included) with the shoulder round's turn from a wave (§8.5.7):* 4,753 to 4,777
of 5,820 compiled in scope (81.7% to 82.1%), 24 gained, none lost, the core set unchanged. The split below was measured
against `3a64ef83`, where the change gained 26 (2312, 2116 and 18768 too, which later `rubric`
compiles without it). The turn alone gained 9; the
shoulder round reading added 4 (109 New Suspect Reel among them) and the hey reading 13 (10846
The Two Gypsies among them); 11717 compiles from either. Two compiling dances moved their
assumed progression to the last figure, which now compiles through a hey's reading where the
next-neighbour placement had been used before: A Dance for Rose 2 (12615, from the roll away)
and Rory O'Most (17848, from the slide).

### 8.5.9 The Spin Orbit Decoupler — which side a centre swing ends on

> **Status:** user-ruled (2026-12-03). Hudson, on Fool Around for Lori (Caller's Box 10442):
> "Role1s swing and role2s swing both happen in the center of the set and it's acceptable if the
> dancers are on opposite sides of the set when we encounter one of these figures. Additionally,
> dancers can end that swing wherever they are needed for the next figure, which is how the
> following Partner swing (or a dance like String of Swings) works", and a new recovery tool,
> the **Spin Orbit Decoupler**, "retries failing dances by flipping which dancer ends on which
> side of a swing in the center".

A `role1s` or `role2s` swing ("Men swing", "Women swing") is danced in the **centre**: in each
hands four the two dancers of that role meet in the middle of the set, whether they start on one
side, straight across or diagonally (`Swing.centrePairs`, `taxonomy.md` `swing`). The source does
not say which side each ends on. The swing is first read as each dancer returning to the place
they came from, facing whatever the next figure needs (`Facing.flexible`; both the agent's
calls).

The **Spin Orbit Decoupler** (`spinOrbitReadingAfter`, `engine/spin_orbit.dart`) is the other
reading: the same set, with the two of each pair trading the places they returned to. The
compiler tries it as it tries §8.5.8's short-wave readings, and after them: when the figure
straight after the swing refuses, when a figure further on refuses, and when every figure runs
but the dance lands elsewhere. The
retry is kept only if the whole dance compiles, and it shares §8.5.8's budget, so a figure is
retried with one reading or the other at most once along one path. A swing the fold moved on
from, such as a flagged swing whose change-over crossed the end couples, has no reading. Its
warning is `spinOrbitRetry`.

The agent's calls: the Decoupler is tried on a dance that lands elsewhere as well as on a
refusal, and after the short-wave readings; every pair in the set flips together, not one hands
four at a time; the pair may start on the same side too (a pair sharing a side column used to
refuse, because the other column's pair is not of that role, and reading it as a centre swing
changed no Caller's Box dance), where the flip trades their rows along that side (no Caller's
Box dance compiles that way; all five that need the Decoupler flip a diagonal pair); and a set
where every column pair is of that role still swings on the sides. `where: center` itself is
still deferred: the import writes these swings as `where: sides`.

*Measured 2026-12-03 against `rubric` at `e02ca3dc`:* 4,811 to 4,824 of 5,821 compiled in scope
(82.6% to 82.9%), 13 gained, none lost, the core set unchanged. The centre swing alone gained 8
(Fool Around for Lori, Uncle Steve's Contra, Dr. Brown's Prescription, Next Neighbor and four
Ding, Dong, the Witch is Dead versions); the Decoupler added 5 (The Day Before, Comet Contra,
Matriarchal Contra, Galway Swing, Catch them on the Fly). No dance that compiled before changed
its output or warnings.

---

### 8.5.10 The Gravitational Wave Detector — the ends shift a row to the wave named

> **Status:** user-ruled (2026-12-04). Hudson, on Summer of '94 (Caller's Box 10781): "If the
> role2s retain right hands in the center, they can offer left hands on the outside, with the
> larks shifting up or down by one row to accommodate. This is inline with other changes we've
> made to have center allemandes end in short wave positioning, but with the extra nudge to
> dancers on the outside. This re-check allowing slight fuzzy positioning for the short wave if
> the ends need to adjust at most one row from their current positions we'll call the
> 'Gravitational Wave Detector'."

`form_short_waves` checks the stated `sides` and `center` against the hand it is given (§8.5.1).
When the set as it stands disagrees, the figure re-checks the set with the dancers on one side
of the set trading rows in every hands four, then the other side, then both; each trade keeps
every dancer on their own side and moves them one row. The first that makes both the stated
`sides` and `center` fit in every hands four is the wave formed, every dancer then facing as the row they land in faces
(§8.5.3). After Summer of '94's "Women allemande right 1 & 1/2" the robins stand diagonally
across the hands four, which with the stated right-hand centre puts the larks in the middle;
both sides trading puts the robins there holding right hands, and their partners a row over on
the ends holding left.

A trade never changes which pairs face each other along a side line, so a stated `sides` that
does not hold is still refused, and so is a `center` no trade reaches (a pair on one side of the
set). The trades are tried on every `form_short_waves`, not only after an allemande, as Caller's
Box writes the same wave after a chain, a pass by, a shoulder round or a "form wave of four" note
too (of the 36 dances it gains, 11 follow an allemande) *(user-ruled 2026-12-04, Hudson
confirming the agent's proposal)*. The agent's calls: one trade for
the whole set, as one figure is danced everywhere at once; the fewest sides trading wins; two
single trades that both fit (partners named in the centre from a plain duple-improper start,
where either couple could be the centre pair) are refused as ambiguous; the refusal reported
when no trade fits is the set's own; and `pass_the_ocean`, whose wave is the same figure, does
not trade, since its rows never change and Hudson's note is on the formed wave (no Caller's
Box dance changes either way). The wave a one-role `rory_o_more` forms for itself from the side
lines does trade, to seat that role in the centre: Renewal's B2 and Laura's Contra (#4384) compile
only that way *(user-ruled 2026-12-04, Hudson confirming the agent's proposal from review)*. The figure's `facingPrecondition` check reads the settled set
with the dancers where the trade seats them, and skips a dancer whose facing is still open
(`flexible`), as every figure's facing check does *(both from review, 2026-12-04)*.

*Measured 2026-12-04 with §8.5.11 (Caller's Box mirror snapshot), on `7f6e3804` against `rubric` at `ac36ed41`: 4,843 to 4,885 of 5,820 compiled in scope (83.2% to 84.0%; 5,816 in scope after, as 4 dances get further and meet a deferred figure), 42 gained, none lost, 7 of them in the core set. The breakdown that follows was taken first, against `rubric` at `932a7697` (4,826 to 4,867, 41 gained; Footloose is the one more since). This rule alone gained 36 (Summer of '94,
Danish Delights, The Fabulous Couple and The Black Lake Inlet of Dr. Joe Rush in the core set)
and lost none. Renewal (#10679) now reaches its B2 wave this way, so the whole-turn allemande
step of §8.5.8's retry is reached by no Caller's Box dance.*

### 8.5.11 A pass through out of short waves lands in short waves

> **Status:** user-ruled (2026-12-04). Hudson, on Serendipity (Caller's Box 10725): "A pass
> through from short waves should land in short waves with the next, which would allow the
> allemande ¼ to place dancers in the correct positions with their next neighbors."

A `pass_through` along the set from a set standing in short waves (every complete hands four
two to a row in a wave's offset columns, top row facing down and bottom row up,
`standsInShortWaves`) keeps the columns: each dancer walks straight forward out of the wave,
trading rows within the hands four and facing on, so they stand in short waves with the couple
beyond, joined by the outer hand they held (`PassThrough.keepsWaveOffsetsIn`). Serendipity's
"Walk forward to N2" then "N2 neighbor allemande right 1/4; form long wave" turns each pair from
that wave into a long wave (§8.5.7). A pass across the set, or from any other set, settles first
(§8.5.4). Under the Ring of Power (§10.9), where the pass walks the set into the other phase,
dancers it leaves in an end row outside every hands four settle back to the side lines there.

Walking forward out of a wave leaves each dancer on a diagonal with the next couple, which reads
as either a short wave with them or facing them from the side lines. So the compiler keeps the
side-line reading as a retry, the way it keeps §8.5.8's short waves: when the figure after the
pass or one further on refuses, or the dance lands elsewhere, it re-folds from the pass with the offsets settled
(`settledReadingAfter`), sharing §8.5.8's budget, and the warning is `passThroughSettledRetry`.
Singing Fishes (#14333) needs it: from the wave, its "N2 neighbor allemande right 3/4" makes long
waves (§8.5.7), while from the side lines it sends the men into the centre for "Men allemande
left 1/2". The retry, its warning and trying the wave first are the agent's calls.

*Measured 2026-12-04 with §8.5.10, as above; the breakdown is against `932a7697`. The pass through alone gained 5 (Serendipity,
Furthermore and Pebbles in my Boots in the core set, Serendipity 2, Helene's Storm Surge) and
lost Singing Fishes, which the retry recovers. No dance that compiled before stopped
compiling. 180 of them changed warnings: with the facing check reading the settled set and
skipping open facings (§8.5.10), 164 `facingPrecondition` warnings went (144 of them on a
`flexible` dancer) and 30 appeared where the check used to miss a wave's offset columns; 3
dances no longer need §8.5.8's retry before a `rory_o_more`; Singing Fishes compiles through
the retry above; and Another Equal Turn (#12776) now compiles with its progression on the last
figure instead of where its first N2 puts it.*

### 8.5.12 A weave into a two-faced line

> **Status:** user-ruled (2026-12-04) for Boys from Brooklyn (Caller's Box 13694). Hudson:
> "Weave the line ... ; form two-faced line" is `zig_zag` with `ender: allemande`, and his
> positions for every figure of that dance give the landing and the two figures after it.
> Applying it to every weave the bridge reads that way is the agent's call.

A `zig_zag` with `ender: allemande` passes along the set as any weave does, then stops each
couple side by side on the half of the set the slide carries it to, the far dancer stepping into
the centre beside the near one (`twoFacedLines`). Rows are taken in the bands in force when the
weave is danced: for `slide: left`, the couple in a band's bottom row ends on the west half
(`c0`, `c1`) and the top row's couple on the east half (`c3`, `c4`); for `slide: right`, the
reverse. Two adjacent rows, one on each half, make a **two-faced line**. When the weave is the
progression, as in Boys from Brooklyn, the line is made with the new neighbours: the couple that
came down the set and the one that came up to meet it, in the hands fours of the next figure.
Boys from Brooklyn after "Weave the line ... (L;R to N2); form two-faced line":
`[[R1-A,L1-A,0,0,0],[0,0,0,L2-D,R2-D]]`. The core importer writes
"form two-faced line" on a weave as `ender: allemande` *(user-ruled 2026-12-29; the note
of a weave imported before is not read)*.

The two dancers in the centre can then turn a half by the hand there without the line
settling first (`Allemande.keepsWaveOffsetsIn`): they trade places in the centre and the line
keeps its shape. Any other figure settles a two-faced line the way the dancers would (a band whose two rows hold
one half each, with no row's two dancers facing opposite ways along the set; a pair facing
opposite ways is a wave's, as a shift beside a wave leaves it, and settles by its facing, §8.5.4): each half's
centre dancer steps into the other row on that half's side column, so the hands four stands
as a couple on each side of the set (`normalizeWaveOffsets`, `twoFacedHalves`). In Boys from
Brooklyn the N2 swing that follows the men's allemande ½ is danced from there, and lands in
Hudson's columns.

*Measured 2026-12-05 against `rubric` at `ff5fbf47`: 4,932 to 4,942 of 5,816 compiled in scope,
10 gained (Boys from Brooklyn, Birds from Urbana and The Boys From Urbana in the core set, The Girls
from Urbana, Trip to Urbana, Butter Her Up, Knits and Purls, Picking Blueberries, Zag and Snag, The
Trolley Barn Weave), none lost, and no other dance's outcome changed except three more weaves
(Sling Shot, Cows are Watching Variation, The Cow-pokes are Watching), which now dance through and
land elsewhere instead of being refused. No other dance meets a two-faced line along the way. Of
the 22 Caller's Box dances in the mirror that weave the line into a two-faced line (and two
generated records), 14 have structured figures; 10 compile, and those three and Ebb
and Flow fail for other reasons.*

**A quarter gate from the ring into a two-faced line** (2026-12-06; *user-ruled 2026-12-06*:
Hudson chose to land it, lifting his earlier ruling that kept these refused, from his positions
for Aiming for Phoenix, Caller's Box 18873; the form and the refusals below are the agent's
calls). A same-sense fractional `gate` from the ring turns each side pair into one half of a line
of four, and the two halves face opposite ways. Each half is held in the row its facing gives a
line (§8.1: facing down in the band's top row, up in its bottom row), staggered over the band's
two rows like the weave's form above but with each half facing into the band, and the next figure
settles it the same way. In Aiming for Phoenix, "N2 neighbor gate clockwise 1/4" after "Circle
left 1/2 [with N2]" leaves `L2-B R1-C` facing down on the west half and `R2-B L1-C` facing up on
the east half, and the half hey (N2R;ML;PR;WL) that follows lands in Hudson's positions (the 1s
in the upper row, lark on the left; holding each half in the other row lands the couples the
other way round, and a test pins it).

The set cannot change its grouping while such a line stands (`standsInTwoFacedLine`): its halves
would fall in different hands fours, where nothing settles them, and the next figure would put two
dancers in one cell. So a figure that would re-group the set then is refused: a figure danced one
grouping over and handed back (§10.3.0), a shadows figure handed back from the shadows' grouping, a
flagged figure whose change-over is not held, and a figure that follows a reach or a faced-out
ring, and neighbours do not come back home (§10.12) under it; a held progression does not
finish on a figure that leaves the line standing. Read clockwise with the progression on the
twirl, Aiming for Phoenix's gate reaches and is refused there (the harness then compiles it with
the progression on the final swing). A weave's two-faced line, whose
halves face out of the band, is not covered: the set already re-groups around it, and refusing it
moved eight weave dances' progressions. *Measured 2026-12-06 against `rubric` at `7172ae76`: 5,068
to 5,072 compiled in scope (of 5,862, now 5,865: three dances whose gate was deferred are now in
scope and compile), 4 gained (Aiming for Phoenix, Circle of Love and Bingham's Pie in the core set,
and The Vowels of Matrimony), none lost, no placement moved, and no corpus dance meets the
re-grouping refusal.*

### 8.5.13 A circle of eighths from centre long waves

> **Status:** user-ruled (2026-12-05) for A Gift to the Grange (Caller's Box 14529). Hudson: "A
> circle left 2 places from the robins standing in a center wave should put dancers
> `[[R2-B,0,0,0,L1-A],[L2-B,0,0,0,R1-A]]`. As mapped below, you've over-rotated the set one
> place." The general rule below, and reading the amount from the import's note, are the
> agent's calls.

The Grange's "Single file promenade clockwise 3/8" is a turn and a half of places (an eighth of a
turn is half a place), which the import rounds to `circle left 2` and keeps "3/8" as the figure's
note. From the side lines a half place cannot be danced, so the ring turns the rounded places.
From centre long waves (§8.5.5) it can: the dancers in the centre stand half a place round the
ring from a corner, so an odd number of eighths lands every dancer on a corner.

The bridge passes the note's amount as `eighths` when it is an odd number of eighths that rounds
to the figure's `places` (`_circleEighths`). When every complete hands four stands in a centre
long wave (one side dancer and one centre dancer in each row), such a `circle` keeps the waves
until it starts (`Circle.keepsWaveOffsetsIn`), settles them as §8.5.4 does, and then turns the
ring from there by however far the amount leaves to go. Settling has already moved each centre
dancer half a place round the ring: when that is the way the circle travels, the ring turns half
a place less than the amount (one place less than the rounded `places`); when it is the other
way, half a place more (the rounded `places`). Every hands four must agree; otherwise, and for a
whole number of places, the ring turns `places` as before.

In the Grange, "Women allemande right 3/4" leaves `[[L1-A,0,R1-A,0,0],[0,0,R2-B,0,L2-B]]`.
Settling moves R1-A east in the top row, the way a clockwise circle carries it, so the 3/8 turns
one place from the settled ring and lands Hudson's grid. The same wave circling right 3/8, or
Larks in the centre circling left, turn the two places. Like every figure in a `meanwhile`, a
circle there settles first.

*Measured 2026-12-05 against `rubric` at `9c39dbac`: 4,954 to 4,955 of 5,816 compiled in scope,
1 gained (A Gift to the Grange, in the core set), none lost, and no other dance changes outcome
or placement. A per-dance scan finds no other dance in the mirror circling from centre long
waves.*

### 8.5.14 A Becket weave can send the end couples out

> **Status:** from Hudson's positions for Sleepy Sam's Late Night Jam (Caller's Box 18026,
> 2026-12-05), which leave couples B and G waiting out at the ends after "Weave the line with
> neighbor (R;L to partner)", normalized there, while the poussette and partner swing that
> follow are danced by the couples in the set. Reading it as a last resort, and the rule's
> shape, are the agent's calls.

In a Becket set a weave passes each dancer on along their line, so it can leave a whole couple
alone at an end with nobody to dance with, as a slide does (`slide_along_set`). When a dance does
not compile any other way, `compile` runs it once more (`withWeavesSendingOut`) with every
plain `zig_zag` (no `ender`) in a Becket set re-banding the set the way a slide does:
from the plain band phase it marks the end rows waiting out, and a whole couple alone in one turns
back to face into the set and normalizes there, keeping its number (crossed where the formation's
end is, §10.2); from the shifted phase it brings the couples out back in. It is kept only if the
whole dance then compiles. Couples it sends out are
counted as sent out partway through a round, as a slide's are (§10.3.2). It runs after the earlier
end trades (§10.7) and before the faced-out ring retry (§10.11), and only for a dance with a weave among its top-level figures; once it runs,
every plain Becket weave in the dance is read this way, one inside a `sequence` or `meanwhile`
included, though a container's couples are not counted as sent out partway through a round (the
agent's calls).

*Measured 2026-12-05 against `rubric` at `31d6ce0c`: 5,054 to 5,055 of 5,862 compiled in scope,
1 gained (Sleepy Sam's Late Night Jam, in the core set), none lost, no placement moved. Read on
every Becket weave instead, it gained the same dance and lost four that compile without it (60
Times Around the Sun, Sobremesa, Around the Whirled, Love), each of which weaves to a shadow or to
the next neighbours rather than back to a partner; the import does not keep whom the weave ends
with, so the rule cannot tell those apart.*

### 8.5.15 A half or whole allemande in short waves keeps the wave

> **Status:** from Hudson's positions for Passing Through (Caller's Box 10637, 2026-12-08),
> where "Pass the ocean (to wave of four (NR,WL))" is followed by "Neighbor allemande right 1/2"
> and "Men allemande left 1/2", and both turns leave the set in the same short waves with each
> pair traded. A one-and-a-half turn is read the same way *(Hudson, 2026-12-08: "Yes")*, and a
> whole turn from a short wave stays in it *(Hudson asked for it to be tried and measured,
> 2026-12-08; adopting it, as it costs nothing, is the agent's call)*.

A half `allemande` (or one and a half) turns each pair half way round the hands it holds, so when the pair already
holds that hand in a short wave, as a side pair (`WaveHoldShape.short`) or as the centre pair
(`WaveHoldShape.shortCentre`, §8.5.7), the two simply trade places and the wave is still there:
each dancer takes the other's cell, facing the other way, which is the way the wave faces in
that row. A whole turn brings each pair back to where it stood, still in the wave. The figure
therefore keeps the wave offsets (`keepsWaveOffsetsIn`, `turnsInShortWaves`) when every pair it
names holds that hand in a short wave; the dancers it does not name stay where they stand in
the wave. If any named pair is not holding that hand there (the other hand, a long wave, or no
wave at all) the set settles first, as for any other figure (§8.5.4), unless the pairs are the
centres of a two-faced line (§8.5.12). The *agent's calls*, from review: an allemande named by
distance (`nextNeighbors`, `prevNeighbors`, ...) always settles first, since the set is re-banded
before it is danced and the pairs it would read here are not the ones that turn; inside a
`meanwhile` the turn settles first too, as every part of one does unless all of them keep
offsets; and the compile-time short-wave retry (§8.5.8) offers no reading for a turn that kept
its wave, since it already stands in one.

```
after pass the ocean (NR, WL)   neighbours allemande right 1/2   men allemande left 1/2
. R2-B . . L2-B                  . L1-A . . R1-A                  . L2-B . . R1-A
L1-A . . R1-A .                  R2-B . . L2-B .                  R2-B . . L1-A .
```

*Measured 2026-12-08 against `rubric` at `1e83df85`: 5,100 of 5,866 compiled in scope,
unchanged, none gained or lost, no placement moved. 510 dances reach such a turn in some reading
tried, 457 of them compiling, so only their positions between figures can change. Measured
again with whole turns kept in the wave too: unchanged, none gained or lost, no placement moved;
141 dances reach such a whole turn in some reading tried, 111 of them compiling. Passing Through still does not
compile: Hudson's note says the record leaves out the pass through that would take the
dancers on to their next neighbours.*

### 8.5.16 The long line down the centre — a star promenade a quarter past

> **Status:** the drawing is Hudson's (Wave Turns sheet, 2026-12-08: he chose to represent the
> line his compressed way in today's five-column grid). The rules below are the agent's calls,
> read from his grids for "There is no Way to Peace; Peace is the Way" (10821), Whipped Butter
> (10221), Beckler's Lament (5008) and Morning Glory (18705).

A partner `star_promenade` of an odd number of quarters (¼, ¾, 1¼) does not end on the side
lines: every couple ends in one long line down the centre of the set, couples side by side
facing the way they travelled. Two rows per hands four cannot hold that line, so it is drawn
**compressed**: each couple stands in **one row**, in two adjacent centre cells, c1 and c2 when
it faces west and c2 and c3 when it faces east, with the dancer outside the star (not of the
centre role) in c2, since that is usually the one catching hands with the next hands four.

The direction comes from the record. Caller's Box writes the centre pair as "(WR)", "(ML)" and
so on, which the import stores in the figure's `center` and `centerHand` (taxonomy v41,
#2789). The record's parser reads them as `centre` and `centreHand`, and a right-hand star turns
clockwise. An import from before v41 kept them as the note "role2s by the right in the center",
which is not read *(user-ruled 2026-12-29)*. With no centre stated a quarter is still deferred.

**Into the line.** From couples standing as column-mates on the side lines, each couple's place
in its band's star (west or east) turns the stated number of quarters: a couple that reaches
the top of the band takes the band's top row, one that reaches the bottom its bottom row, and
it faces the way a couple there travels (clockwise: east at the top, west at the bottom).

**Out of the line.** From the line, each star is two couples in adjacent rows whose upper couple
faces the way a couple at the top of a star turning the stated way travels (east for a
right-hand star). So which rows pair up is read from the facing: the second star of "Partner
star promenade ¾ (WR); Partner star promenade ¾ (ML) [with N2]" pairs each couple with the
next neighbours, one grouping over, and a couple left alone in an end row of the set waits out
there, facing in with its lark on its left; one already waiting out stays. Stars in line with
row 0 leave nobody out, so a set that would (a couple alone inside the set, or one left at an
end beside couples already waiting out) is refused. Each couple of a star
turns to the side line it reaches, in the star's two rows, facing in, the dancer outside the
star in the row the couple is heading toward. The set is then banded one grouping over when the
first star stands one row down, as after `slide_along_set`.

```
"There is no Way to Peace", after the robins' allemande 1½, with the first star the progression:

L1A>  .    .    .   R2B<      WR ¾:   R1B  .    .    .   L1B   (out)     ML ¾ [with N2]:   R1B  .  .  .  L1B (out)
R1A>  .    .    .   L2B<               .   R1A< L1A<  .    .                                L2D> .  .  .  R1A<
L1C>  .    .    .   R2D<               .    .   L2D> R2D>  .                                R2D> .  .  .  L1A<
R1C>  .    .    .   L2D<              L2C  .    .    .   R2C   (out)                        L2C  .  .  .  R2C (out)
```

Only a **partner** star promenade does this. **Every other figure is refused while the set
stands in the line** (`unsupportedParam`): settling would read the line as wave offsets and
strand the dancers in c2, and what other figures do there is not known. For the same reason a
dance that **ends** in the line is deferred before the end check, which settles first. The set stands in the
line while some couple, in the set, stands alone in a row, side by side in adjacent cells of c1
to c3, facing the same way across the set.

Measured on the Caller's Box mirror against `rubric` at `f751f63d` (with §8.5.6's quarter turns):
5 dances that were deferred compile (There is no Way to Peace in the core set, Whipped Butter,
Peace is Still the Way, Millennium, Old Time Elixir #7), none lost, no placement moved, and
Morning Glory (whose `meanwhile` is danced in the line) moves from a refusal to deferred. Not
built: a figure danced in the line, such as Beckler's Lament's butterfly whirl "in center" or
Morning Glory's `meanwhile`; a star promenade from a set that is neither on the sides as
couples nor in the line (Joined at the Hip); and a line entered by a shoulder round ¾ from the
sides. (A partner allemande ¾ from across every row enters the long wave of §8.5.17.)

### 8.5.17 The long wave down the centre — pairs across every row turning a quarter past

> **Status:** the drawing is Hudson's (Wave Turns sheet, 2026-12-08, Pinehurst Road 14037 and
> Blue Persuasion 6217: "dancers really stand in a long wavy line of all dancers"). Reading the
> order along the line from each pair's rotation is the agent's call (2026-12-09).

When **every row** of the set holds one pair of an `allemande`, alone, one dancer in c0 and the
other in c4, and the pairs turn an odd number of quarters, they do not land in the centre column
one pair per band (§8.5.6 for a single pair): all of them end in one long wave down the centre of
the set. Drawn compressed, each pair stays in **its own row**, the dancer the rotation carries
nearer the top of the set on the left: in c1 and c2 in a band's top row, in c2 and c3 in its
bottom row, so the two dancers in the middle of each band's four both stand in c2. The rotation is
the single pair's (clockwise for a right hand's quarter carries the eastern dancer south), and the
two of a pair face opposite ways across the set, the northern one east when holding right hands.

```
Pinehurst Road, after its star right ¾:      Partner allemande right ¾:    Women allemande left 1½ || Men orbit ½:
R1A  .   .   .   L1A                          .   L1A> R1A<  .    .         .   L2B> R2B<  .    .
L2B  .   .   .   R2B                          .    .   R2B> L2B<  .         .    .   R1A> L1A<  .
```

Reading the order from the rotation puts in the middle of each band the role each dance then
turns there: the women in Pinehurst Road (right hands in), the men in Blue Persuasion (left
hands in), where Hudson's grid repeats Pinehurst Road's.

Four figures are danced in the line; every other one is refused there, a dance that ends in it
is deferred, as in §8.5.16, and so is a flagged entry (its change-over would re-band the set
under the wave) or a held progression finishing while it stands:

- a `meanwhile` of the middle role's allemande ½ or 1½, holding the hand it stands holding, and
  the other role's orbit ½: each band's two rows trade their dancers cell for cell, and everyone
  faces the other way;
- an odd-quarter `allemande` by the pairs of the rows, holding the hand they stand holding, turns
  each pair back across its own row (clockwise, a quarter carries the northern dancer east and
  three quarters west), facing each other. As the progression, the fold changes the end couples
  over as for any figure.
- a `right_left_through` across, when each row's pair holds right hands (its northern dancer
  facing east): everyone pulls by their row-mate out to the side they face, and each side's two
  courtesy-turn to face back in, so the one further north along the line ends in the band's bottom
  row. The band's rows trade: the top row's middle dancer ends in the bottom row's c0 or c4, and
  the bottom row's middle dancer in the top row's *(agent's call, from Hudson's grids for Spin Your
  Top, 2026-12-09; it is danced the same from any right-hand line, such as a partner
  allemande ¾ leaves, which no grid shows)*;
- the `meanwhile` that enters the line from short waves (below), danced again from it, with the
  turning role in the middle holding the allemande's hand: the turners go on three quarters as a
  rigid wheel, each ending one cell from c2 in a band row (where a turner stands east or west of
  the middle is read from their facing: one facing west stands just east of it; in New Be Do Be Do
  they end in the rows across from the ones they began the entry in), and each orbiter goes on a quarter round the outside to the side line,
  into the row of the turner beside them in the line. The orbiters face the way they walk (up on
  the west side line, clockwise), and each turner faces the orbiter beside them, as Hudson drew
  them ready to swing *(agent's call, from Hudson's grids for New Be Do Be Do, 2026-12-09)*. It
  is danced from any wave line with the turning role in its middle and the two turners facing
  opposite ways, whichever figure formed it; only a swing after it has been drawn.

The line is also entered from short waves: a `meanwhile` of one role's `allemande` ¾ and the other
role's `orbit` ¼ the other way round, with each band's turning pair one in each of its rows and
the same distance either side of c2, and its orbiting pair so too. Each dancer is turned about the
middle of the hands four as a rigid wheel would turn them, the turners three quarters and the
orbiters a quarter; the four must land on the line down the centre, the turners in its middle and
the orbiters at its ends, at four different places along it, and the turners holding the
allemande's hand; they are drawn in the line's cells north first. The turners face as the wheel
turned them; the orbiters face the way they were walking (east at the north end of the line,
clockwise), however they started along the set: in New Be Do Be Do the robins start facing away
from their orbit *(agent's call, from Hudson's grids)*. Everyone must start facing along the set. In Spin
Your Top the robins in the centres of the short waves allemande left ¾ while the larks orbit
clockwise ¼:

```
After the partner allemande ½:   Robins left ¾ || larks orbit ¼:   Right and left through:
 .   R1Av  .    .   L2Bv         .   L1A> R1A<  .    .             L2B> .  .  .  R2B<
L1A^  .    .   R2B^  .           .    .   R2B> L2B<  .             R1A> .  .  .  L1A<
```

*(Agent's call, from Hudson's grids for Spin Your Top, 2026-12-09: only a left-hand allemande
with a clockwise orbit is drawn; the other hand is the same move turned the other way.)*

The set stands in the line when every row is in a band, holds exactly two dancers in its row's
cells, and the two face opposite ways across the set.

Measured on the Caller's Box mirror against `rubric` at `02ff09d5`, together with §8.5.6's
shoulder round: Pinehurst Road and Blue Persuasion compile, progressing on the last allemande.
Spin Your Top compiles from the short-wave entry and the right and left through (measured against
`rubric` at `d6b0d1f1`: +1, none lost, no placement moved), and New Be Do Be Do from the entry
and the exit (against `79b28a7d`: +1, none lost, no placement moved).
Not built: spin the top from the line (Matt's Maelstrom), a chain or other figure from it, and a
shadow allemande ¾ whose two pairs share a band's centre (Robert's Progression, Bouncing Back
Again). A one-role shoulder round ¾ while the other role orbits ¼, the Celtic knot, is §8.5.18.

### 8.5.18 The Celtic knot — one role's shoulder round ¾ while the other orbits ¼

> **Status:** the drawing is Hudson's (Wave Turns sheet, 2026-12-08, Knit the Knot 18652 with a
> right shoulder, MacNugget's Reel 20110 and Winter in the Highlands 20241 with a left). The
> moves below are the agent's reading of his grids (2026-12-09). Every right-shoulder move is the
> mirror image of the left-shoulder one, columns and facings both *(user-ruled 2026-12-09: he had
> first drawn Knit the Knot's line across in the left one's cells)*. The quarter from the line
> across back down the set, which no left-shoulder grid shows, carries the line on round the way
> it was turning *(agent's call)*.

A Celtic knot quarter is a `meanwhile` of one role's `shoulder_round` ¾ and the other role's
`orbit` ¼, the orbit going the other way round from the turners (counterclockwise for a right
shoulder, clockwise for a left), usually with a partner or neighbour `pass_by` between quarters.
Each quarter leaves every band's four in one line through the centre of its hands four, the
turners in the middle and the orbiters at its ends, and the line turns a quarter each time: down
the set, then across it, then down again.

Drawn compressed (the left-shoulder drawings shown; a right shoulder's are their mirror image,
columns and facings both):

```
From the sides:        First quarter:         Pass:                  Second quarter:
R2A  .   .   .  L2A    R2A  .   .   .  L2A    R2A  .   .   .  L2A    R2A  .   .   .  L2A
L1C  .   .   .  R1C     .  R2B> L1C<  .        .  L1C< R2B>  .        .  R1C<  .   .  L1C<
R2B  .   .   .  L2B     .   .  L2B> R1C<       .   .  R1C< L2B>      L2B>  .   .  R2B>  .
L1D  .   .   .  R1D    L1D  .   .   .  R1D    L1D  .   .   .  R1D    L1D  .   .   .  R1D
     (Winter in the Highlands: the men turn, the women orbit; the end couples wait out)
```

- **From the sides** (each band's rows holding one turner and one orbiter in c0 and c4, the two
  turners on a diagonal, the top one on the side the orbit carries an orbiter up from: east for a
  right shoulder, west for a left): each turner keeps its row and goes to c2, facing the side it
  came from; each orbiter goes into the other row on its own side, c1 or c3, facing in. Every row
  then holds one pair facing each other: the **line down the set**.
- **Pass by**: each pair facing each other in a line trades cells, each dancer keeping the way
  they face, so the pairs stand back to back. In the line down the set the pairs are the rows';
  in the line across, each half's two (c0 with c1, c3 with c4).
- **From the line down the set, back to back**, with the middle dancers the role now turning: the
  line turns to lie across the set. For a left shoulder the top row's orbiter goes to c4 and its
  turner to c3, the bottom row's turner to c1 and its orbiter to c0, and c1 and c4 are in the band's
  top row; for a right shoulder all mirrored (the top row's two go to c0 and c1, and c0 and c3 are
  in the top row). c0 and c3 face east, c1 and c4 west, each half's pair facing each other: the
  **line across the set**.
- **From the line across the set, back to back**, with c1 and c3 the role now turning: the line
  turns back down the set, for a left shoulder the west half (c0, c1) taking the top row and the
  east half the bottom (mirrored for a right), each turner in c2 facing its orbiter in the row's
  outer cell (c1 of the top row and c3 of the bottom for a left shoulder, mirrored for a right).

Any other figure from the line across the set settles it onto the sides first, each dancer keeping
their row and going to the side of their half of the line, everyone facing across into the set, so
the couples of Knit the Knot swing where they began, as Hudson drew. Every figure but a pass by is
refused from the line down the set, and a pass by there or in the line across passes the line's
facing pairs where they stand, refused when they are not a pair of its `who` (partners one couple, a
role both of that role, a neighbour set two couples). A dance that ends in either line is deferred,
as is a flagged figure whose change-over is not held and leaves the set in one, or a held
progression finishing while one stands.

A set in the long wave down the centre (§8.5.17) is read as that wave, never as the knot: a
left-shoulder line down the set with nobody waiting out is drawn in the same cells and facings
*(agent's call)*.

Measured on the Caller's Box mirror against `rubric` at `edf447b3`: The Evil Twin, Knit the Knot,
MacNugget's Reel and Winter in the Highlands compile, none lost, no placement moved. Not built: a
knot entered from the other diagonal or from a line not reached by these moves, and a left-shoulder
knot with nobody waiting out, which is read as the long wave and refused at its first pass.

### 8.5.19 A swing walks a centre dancer forward to the side it faces

*(Hudson's positioning-sheet note on Sail the Breakers, Caller's Box 14276, 2026-12-09: "A
dancer in column 2 can travel to either column 0 or column 4 for a swing, ideally based on their
facing immediately preceding the swing. In this case, role2s walk forward and swing their
partners.")* A `swing` from a hands four where each row holds two dancers, one in c2 facing
across toward the other on a side line, and the two side dancers on opposite sides, is danced
with each centre dancer walking forward into the side dancer's place and the side dancer
stepping into the other row of that side line. The swing then pairs those two in that side
column, as it pairs any column. Every other band settles as §8.5.4 settles it.

*Agent's calls, not ratified:* the walk is read only when the swing refuses from the set as
§8.5.4 settles it and can be danced from the walked set (read first, it lost three dances that
compile from the settled set), and only where the centre dancer faces the dancer on its own
row's side line. In Sail the Breakers it gives Hudson's grid after the partner swing. Taken
out, the change loses 12486, 16344 and 4256; Sail the Breakers also compiles without it,
through §8.5.8's retry.

### 8.5.20 A mirror turn a quarter past lands in a line with one couple in the middle

*(Agent's call, 2026-12-29. It follows the rule ratified for a `mirror` gate: 1¼ with the ones
going forward from long lines puts the ones in the middle.)* In a mirror allemande, do si do or
shoulder round the pair on one side line turns clockwise and the pair on the other
counter-clockwise, so that one couple goes through the middle of the other. After a quarter that
couple is in the middle, and after three quarters the other one is. Each pair takes the §8.5.1
offset by its own hand, so "neighbor mirror allemande 1¼, ones split twos" from Duple Improper is:

```text
[[0, R1-A(d), 0, L1-A(d), 0],
 [L2-B(u), 0, 0, 0, R2-B(u)]]
```

It is a line across the set, not a wave: the middle two face the same way, down, and the outside
two face up. It is held over the band's two rows as a wave is, and the next figure settles it as
§8.5.4 does, back to the side lines. That includes a quarter allemande or shoulder round, which
would turn a pair of a wave from its hold (§8.5.7): the two pairs here hold opposite hands. A mirror `mad_robin` puts the same couple in the middle, but by its
own rule (§8.5.6): everyone faces across, and nobody changes rows for three quarters.

## 9. Starting Formations

| Formation | Description | Status |
|---|---|---|
| **Duple Improper** (our standard start) | 1s face down & normalize (Lark c4, Robin c0); 2s face up & normalize (Lark c0, Robin c4). Larks and Robins alternate down each line. | **Active** |
| **Duple Proper** | All Larks in c0, all Robins in c4. The 2s face up and stand as in Duple Improper; the 1s face down **crossed** (Lark c0), so a swing that normalizes them leaves them improper *(user-ruled 2026-11-24: "the dance is proper. The ones do end improper after they swing")*. The 1s facing down is the *agent's call*: on the Caller's Box corpus, facing them up instead changes no outcome (end-state equality compares cells, not facing). A couple changing over to #1 at the top turns down standing crossed the same way, since nobody crosses the set at the top of a proper set. Same hands fours, numbering and travel as Duple Improper. | **Active** |
| **Becket CW** / **Becket CCW** (two separate formations) | DI circled **left one place** — **partners share a column**, both lines facing **across (in)**. c4 = 1s line, c0 = 2s line. Direction sets progression sense (§10.6). Tracked as two formations for now (only two directions exist); easy to unify later. | **Active** |
| **Indecent Becket CW** / **Indecent Becket CCW** (two more formations) | The Becket start with each couple's Lark and Robin **in each other's places**: every couple keeps its line, rows and facing and stands **crossed**, Robin on the Lark's left: `[[R2-B,0,0,0,L1-A],[L2-B,0,0,0,R1-A]]` *(Hudson, 2026-12-22, on Caller's Box records whose formation detail reads "Indecent becket": read it strictly)*. A swing leaves its couple normalized, as in any formation, so the dance's own figures are what bring each couple back to this start. A couple changing over at **either** end stands crossed too, and comes back into its new line crossed (§10.2, §10.6; *agent's call*). Same hands fours, numbering, travel and progression sense as the plain Becket of the same direction (§10.6). The core shapes have no name for it: the Caller's Box bridge reads the word "Indecent" from a Becket's free-text formation detail (`rubricFormationKey`; reading it there is the *agent's call*), for an imported and a stored dance alike, and does **not** try the plain Becket start as well, so a record that compiles only from the plain start fails; nor is it stapled into a line of four (§10.10). | **Active** |
| **Indecent** | Duple Improper with every couple on the other side: the **1s proper**, the **2s improper** *(Hudson's note on Circular Logic, 2026-11-25)*: `[[L1-A,0,0,0,R1-A],[R2-B,0,0,0,L2-B]]`. Each couple keeps its DI facing (1s face down, 2s face up) and so stands **crossed**, Lark on the right; a swing that normalizes a couple leaves it as in Duple Improper. The facings are the *agent's call*. A couple changing over at **either** end stands crossed as that number's start does (§10.2). Same hands fours, numbering and travel as Duple Improper. Caller's Box "Duple Minor - Indecent". | **Active** |
| **Progressed Improper** | Duple Improper with the **1s below the 2s** in each hands four *(user-ruled 2026-11-24)*: `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]`. Each couple keeps its DI side and facing (2s face up, 1s face down), which the normalization rule gives for that matrix *(agent's call; on the Caller's Box corpus, facing every couple the other way changes no outcome)*. Same hands fours, numbering and travel as Duple Improper. | **Active** |
| **Reverse Progression Improper** | The Duple Improper matrix with the progression sense reversed: the **1s travel up** and the **2s down**, so couple B and the next hands four's couple C are **next neighbours** *(Hudson's note on Galena, 2026-12-05: "This is marked as reverse progression improper - that means B and C are next neighbors")*. A couple changing over at either end stands **crossed**, Lark on the right, as in Indecent ("Couples wait out on the ends Indecent, with the lark on the right and the robin on the left"), and takes **#2 at the top and #1 at the bottom**, since the couple that runs off the top is a 1 and comes back down. The Duple Improper start matrix, reading "next neighbours" as the 1s travelling up, and the end numbers are the *agent's calls* from that ruling. The oracle's second round is §10.3.2's note. Same hands fours as Duple Improper. Caller's Box "Duple Minor - Reverse progression improper". | **Active** |

---

## 10. Progression

Over the course of an operation sequence, dancers move around within their hands four. At
one or more points the **1s end up below the 2s** within their h4. Progression is when
couples move on to new neighbors.

### 10.1 Progression is explicitly signaled — never assumed

Progression **does not** fire just because the state "looks progressed" (e.g. 1s below 2s).
The operation that performs the progression **carries a parameter that flags it as the
progression** (schema TBD with the taxonomy). There may be additional operations *after*
the 1s drop below the 2s and *before* the flagged progression actually happens. The
compiler must wait for the flag — **do not infer progression from matrix state.**

**A dance that claims a progression but flags none is refused.** The rule above cuts both ways:
if no figure carries the flag, the set never advances, and the dance cannot reach the state its
success criterion names. Left alone that surfaces as a *mismatch* after every figure has run,
which points at the choreography when the fault is the missing flag — so the compiler refuses
it up front instead, with `unperformedProgression`. This is the only **dance-level** error
kind: it is a fact about the figure list as a whole rather than about any one transition, so it
carries no figure index.

The flag is deliberately **not** inferred onto the last eligible figure. Which figure
progresses is choreography, and guessing it would turn a gap in a source record into a
silently different dance. Imported records do have that gap — the Caller's Box export of
*Sleepless at Pinewoods* declares a single-progression dance and flags nothing — and the
curated fixture differs from it by exactly that one flag, recorded as a divergence rather than
patched over.

### 10.2 What the progression operation does

When the flagged progression executes, the **couple** currently collected into the **top row
(row 0)** and the **couple** collected into the **bottom row (row N)** — and only those —
**normalize**:

1. **Turn to face along the set:** the row-0 couple turns to face **DOWN**; the row-N couple
   turns to face **UP**. (They have reached an end and turn back into the set.)
2. **Take the end's number:** both partners are set to the number belonging to the end they
   reached — see §10.2.2. (This *assigns*; it does not flip.)
3. **Normalize positions:** put the **Lark on the left relative to the new facing** (Robin
   right). Facing down ⇒ Lark→c4, Robin→c0. Facing up ⇒ Lark→c0, Robin→c4. **Except** at the
   top of a **Duple Proper** set, where the couple turning down stands **crossed** (Lark→c0,
   Robin→c4), as the 1s start (§9, `FormationType.topEndCrossed`): nobody crosses the set at
   the top of a proper set *(agent's call, following the 2026-11-24 ruling in §9)*. In an
   **Indecent** set the couple stands crossed at **both** ends, as both of its starts do, and so
   it does in a **Reverse Progression Improper** set *(Hudson's note on Galena, 2026-12-05)*
   (`topEndCrossed`, `bottomEndCrossed`; agent's call, from Hudson's 2026-11-25 start). So it
   does in an **Indecent Becket** set (§9): a couple that walks round the end of its line into
   the end row keeps the Robin on the Lark's left, as it stood in the line *(agent's call)*.
   The same two getters place a waiting couple that swings on a distance swing (`taxonomy.md`,
   `swing`) and a couple a Becket weave sends out (§8.5.14), so in an Indecent Becket those
   stand crossed too. Measured on the 22 Caller's Box records that reach the compiler with
   this start: standing the end couple normalized instead changes no outcome, and spares
   Pleasure Before Business (19884) the two end trades (§10.7) it otherwise makes before its
   N1 swing; but a dance of nothing but slides and whole circles that progresses twice then
   brings a couple back into its line normalized, which no figure it danced accounts for.

All **interior** rows are left **unchanged** by the progression step itself.

#### 10.2.1 Who normalizes — the couple with both partners in the end row

In **Duple Improper** the original wording was unambiguous: couples share a row, so row 0
holds exactly one couple. In **Becket**, row 0 can hold one dancer each from **two different
couples** (one per line), so "the row-0 couple" needed a referent.

**Rule: an end normalizes only when exactly one couple has _both_ partners in that row.**
§10.6 describes the mechanic in exactly these terms — *"a **couple** that reaches an end
**collects into that end row**"* — and in all five documented reference states (§10.5 plus
§10.6's four CW/CCW × single/double) an end row holds both partners of one couple.

**Applicability test at each end row, independently:**

- Exactly **one couple has both partners** in the end row ⇒ normalize it per §10.2.
- **Anything else** — an empty row, a lone dancer, a **non-partner pair**, or a **line of
  four** (§8.1: two whole couples in one row is an entire hands four, not an end couple) ⇒
  **no normalization at that end.** This is a *silent skip*, not an error: the figure's own
  transform stands and later figures are expected to resolve the shape.

The two ends are evaluated separately; one may normalize while the other skips.

**When both ends would skip, the progression is held, not spent** *(user-ruled 2026-11-23,
for Becket; extended to every formation the same day)*. A Becket dance progresses on the obvious move — a diagonal `chain` or a
`pass_through` along the set — but those send only some dancers on: after The Judge's
left-diagonal ladies chain the robins have reached the next hands four while their partners
have not, so no couple stands whole at either end. A change-over there would do nothing and
the progression would be lost. Instead the flag is **held** and the change-over runs after the
first later *unflagged* figure that leaves a whole couple at an end (in The Judge, the second
petronella). A couple already standing out counts as being at an end: the change-over still
brings it back in, so finding only those is no reason to hold. The progression still *counts*
at the flagged figure, so the distance sets measure from it. If no later unflagged figure ever
brings a couple to an end, the change-over never runs and the compile says so with a
`heldProgressionUnfinished` warning. The dance may still match the oracle: with nobody whole at
an end the change-over would only have cleared waiting-out marks, which the comparison does not
read. `FigureFold` is the one place this is threaded.

Holding applies in **every formation** *(user-ruled 2026-11-23)*: the test is only whether a
whole couple stands at an end, which does not depend on the formation. In Becket the type case
is a diagonal figure, where the end pair with no partner pair on that diagonal stays put; in
Duple Improper it is a circle, do si do or swing that leaves partners split across rows. The
cost is that a flag placed early can be carried to a later figure that finishes it rather than
fail, sometimes several figures early. Moving each golden's flag to every figure, twelve
goldens accept two or three more placements than before: *The Baby Rose* compiles flagged on any
figure from its circle onward (four figures early), *Once More With Feeling* (Caller's Box
#14948) on either petronella. On the Caller's Box corpus, where the importer places the flag by
rule, it changed no dance's outcome.

A flagged Becket `petronella` with an end pair to send out is not held either (§10.2.3).

Two limits, each the *agent's call (2026-11-23)*: a figure that is its own progression (`slide_along_set`) or that reached along the
set is never held; and a later flagged figure that runs its own change-over **overtakes** a
held progression, which is then given up and reported with the same warning, since finishing it
afterwards would retire the couples that figure had just sent out.

This does not infer progression from state (§10.1): only the flag decides *that* a progression
happens. The state decides only *when* its change-over can run.

**Why both partners are required.** A number is a property of the **couple**, not of a
dancer. Writing it for both partners at once is what makes it *structurally impossible* for
this step to leave a couple holding two different numbers. The rejected alternative — a
**positional** rule that normalizes any opposite-role pair in the end row — does exactly
that in Becket: it would flip one partner's number and not the other's, so couple B could
finish a progression as `L1-B` in row 0 and `R2-B` in row 1. Nothing reads a desynchronized
number *today* (the DI branch of §10.3 is the only consumer, and the desync would only arise
in Becket, whose branch reads orientation), but `couplesDownTheSet` takes one partner's
number as the couple's, so the latent break is real.

> **Resolved — non-partner pairs waiting out.** There are dances in which the dancers standing
> out at an end are legitimately **not partners** (e.g. having chained with an end dancer,
> reuniting with their partner only later). **The Judge exhibits exactly this on its first
> time through:** immediately before its op-6 progression fires, row 0 holds `R2-D` + `L2-B`
> and row 5 holds `L1-E` + `R1-C` — neither pair is a couple. Its `after_6` state has whole
> couples B and E at the ends, so under this rule **petronella's own transform must be what
> collects them**, with normalization only tidying the result (consistent with
> `architecture.md` §3.2's ordering: figure transform first, end-normalization after).
>
> **This is now verified.** With `petronella` implemented, The Judge compiles end-to-end and
> every intermediate state matches its hand-traced fixture — including op 5, which leaves the
> non-partner pairs at the ends, and op 6, whose own transform collects whole couples B and E
> there before end-normalization runs (`test/golden/golden_dances_test.dart`). The prediction
> above held: the transform delivers the whole couples, and this rule only tidies them. Had it
> not, the rule would have skipped and The Judge would have failed loudly at a named fixture,
> rather than silently producing the desynchronized state the rejected positional rule would.
>
> Storing waiting-out state **per dancer** (§10.3) also makes a non-partner pair at an end
> directly representable, so nothing here depends on the pair happening to be a couple. The
> *marking* pass still requires a whole couple to write a number, by design — a number is a
> property of the couple, and writing it for both partners at once is what keeps the two in
> step. The one pair it marks without one, after a flagged Becket `petronella` (§10.2.3), keeps
> its numbers and is renumbered only as whole couples, when it comes back in.

#### 10.2.2 The end number is assigned by destination line, not flipped

A number identifies which **side of the progression** a couple is on: in Duple Improper,
which row of its hands four; in Becket, which **line** (§10.6: *"c4 = the 1s line, c0 = the
2s line"*). A couple sitting in an end row is **in transit between lines**, and its number
must match the line it is about to re-enter.

So the end number is **derived from the end reached**, not obtained by inverting whatever the
arriving dancers happened to hold:

| Formation | Runs off the top | Re-enters | **Top-end number** | Bottom-end number |
|---|---|---|---|---|
| **Duple Improper** | the 2s (they travel up) | as 1s | **#1** | #2 |
| **Becket CW**, **Indecent Becket CW** | c0, the 2s line | c4, the 1s line | **#1** | #2 |
| **Becket CCW**, **Indecent Becket CCW** | c4, the 1s line | c0, the 2s line | **#2** | #1 |
| **Reverse Progression Improper** | the 1s (they travel up) | as 2s | **#2** | #1 |

**Becket CCW is the mirror, and this is easy to get wrong.** It is tempting to state the rule
as "the couple waiting out at the top is a #1 couple" — true for Duple Improper and for
Becket CW, but **false for Becket CCW**, where §10.6's own oracle puts `R2-A . . . L2-A` (a
**#2** couple) in row 0. In CCW the c4 line shifts *up*, so it is a 1s couple that runs off
the top, and it re-enters c0 as a **2**. The invariant is not "top is #1" — it is *"your
number matches the line you are re-entering."*

On every well-formed state this produces the same result as the older *"flip the number"*
wording, because a couple always crosses to the opposite line.

Assigning rather than flipping buys two things:

- **It is self-repairing.** If the arriving dancers somehow hold inconsistent numbers, the
  end normalization writes both to the correct value instead of preserving the inconsistency
  in swapped form.
- **It makes the step idempotent** — a true *normalization* rather than a toggle. Re-applying
  it to an already-normalized state is a no-op. The movement in a progression comes from the
  figure's own transform (§3.2), never from this step, so idempotence here is correct.

**The diagonal-trade exception** *(agent's call 2026-11-24, not yet ratified)*. A diagonal
`right_left_through` trades each couple with the next hands four, and the couple at each end
with no one on its diagonal stands still while everyone else in its hands four trades lines
around it. It is the one couple that has *not* crossed, so the line rule would give it the
number of the couple now across from it. Instead it takes **the other of its own number**,
in the figure's own transform, flagged or not (the trade moves the couples either way), and
faces into the set: its hands four again holds one #1 and one #2 couple. A diagonal
`pass_through` trades the same couples without the wheel, so the end couple takes the other of
its own number there too, but trades ends of its line and faces out, so that the California
twirl Caller's Box calls after it ("modified right and left through") brings it back to the
place the right and left through leaves it *(agent's call from Going Out to Denver, user-ratified
2026-12-09 as "more of a hack than what dancers actually do - in reality they just stay put for
both figures, but this implementation is sufficient for now")*.

A useful consequence, with one caveat: the canonical Duple Improper **starting** formation
(§11) is already end-normalized in the **matrix** — position, number and facing all stand. Its
*waiting-out* state is not, and should not be: in the Duple Improper start every row holds a
whole couple, so the end rows qualify for marking (§10.3.2). Mid-dance that need not hold (a
circle or a swing can leave partners split across rows), which is when a progression is held
(§10.2.1). Normalization only ever runs
behind an explicit progression flag (§10.1), so a start state is never passed through it.

#### 10.2.3 Becket end pairs after a flagged petronella

*(Hudson's positioning-sheet answers on Pigtown Petronella, Caller's Box #10654, 2026-12-03;
the limits below are the agent's calls, ratified by Hudson that day.)* In Becket the two dancers at an end row are seldom
partners. When a flagged `petronella` leaves an end row holding a lark and a robin of two
different couples, neither of which has just served a round, its change-over marks that pair
**waiting out where it stands**, numbers unchanged, at each end independently, and the hands
fours move one band over as usual. Such a pair is reason enough **not to hold** (§10.2.1); so
is one already waiting out, which the change-over brings back in. A pair only one of whose
couples has just served a round is neither, and holds as before. Hudson: *"After this petronella is the first
progression. Dancers turn away from the first ring and face the next."*

The pair comes back in at the next change-over. (A diagonal chain danced before it can have
traded one of the pair's dancers with a dancer from the set, §10.3.2.) When that change-over is a flagged
`petronella`'s too, it first **trades the pair across the set**, if both of its couples were
waiting out, so each dancer stands beside their partner at the end, and each of the two
couples takes the number of the dancer two rows further along the column it now stands in,
which is that line's number (§10.2.2). The trade is made only when it does leave each dancer
directly beside their partner and both numbers can be read; otherwise the pair is cleared
where it stands. A pair stranded at an end by a slide, a slice or a band toggle is never
traded, since no other change-over trades anyone: letting every change-over do so changed the
failure of 8 single-progression Becket dances that progress on a slide.
Hudson, on the second petronella: *"on the ends R1C/L2A trade and R2F/L1H trade, so that
they are next to their partner"*. The trade and the number are written for whole couples
only, so the couple-number invariant of §10.2.1 holds.

Limits:

- **Only a flagged `petronella`** marks an end pair. Letting every flagged Becket figure do so
  dropped 126 compiling Caller's Box dances that hold a diagonal chain's progression until a
  couple reaches an end (§10.2.1).
- The trade happens only when **both** dancers of the pair were waiting out and they are still
  the only two in their end row.
- The Judge (`test/golden/the_judge.json`, a single progression) flagged on its *first*
  petronella used to compile, through holding; now its end pairs step out there, the second
  petronella is danced one ring over, and its partner swing refuses. Its golden flag, on the
  second petronella, is unchanged.

#### 10.2.4 An end dancer joins the centre wave at a change-over

*(Hudson's positioning-sheet answers on One Fish, Two Fish, Right and Left Through Fish, Caller's
Box #14938, 2026-12-05; the limits below are the agent's calls.)* A role `allemande` that ends in a
wave (¼, ¾, 1¼, …) and turns its pairs across the set into the centre column builds a centre wave of that role.
When that allemande is the figure flagged as the progression, or a part of one (a `meanwhile`,
`modifier` or `sequence`), and the progression is not held (§10.2.1), a dancer **of the turning role waiting out at an end** steps into the centre of their own row,
when that cell is free and the dancer beside it in the centre column has just turned into it.
They face the other way from that dancer, as alternate dancers of a wave do, and are still
waiting out; the change-over that follows brings them in there. In One Fish the second
progression is the women's N2 allemande right ¾ with "Men shift left" (the N3 allemande after
it puts it there, `implementation.md` §10.1): the robin of the couple out at each end joins the robins' wave, and her N3
allemande left ¾ is with the robin who stood at that end of the wave before she joined (R-D at
the top). The cell she leaves at the side stays empty:
a `shift`, anywhere, never steps a dancer into a row where anyone waits out (`taxonomy.md`, `shift`), so
the lark beside the wave stays in the set *(user-ruled 2026-12-05: "the waiting out couple is
expected to join the long wave in the center, in order to participate in the second allemande",
the larks left where the shift has always left them there)*. Hudson: *"This and the previous figure are like Mary Cay's Reel or
Maid Marian's Fancy"*, whose robins' wave takes in every robin, ends included.

Limits:

- **Only at a change-over.** Letting every role allemande take in the end dancers lost Cut to
  the Jack (for Annie) (#19839), whose lark out at the top joined the men's 1¼ wave and, with
  no change-over to bring him in, never left the centre.
- **Not when the progression is held.** A held figure has no change-over after it, so whether
  it holds is read from the figure danced without the join.
- A dancer whose centre cell is taken, or whose neighbouring centre cell holds anyone but a
  dancer who has just turned across into it, stays where they are. A pair turning from a hold it
  already had (§8.5.7) does not count, even when it lands in the centre column.
- The join sees only the allemande's own result: another part of the same `meanwhile` that moves
  someone into that centre cell, or moves the joining dancer, makes the `meanwhile` refuse, as
  two parts moving one dancer always do. The corpus has no such dance.

#### 10.2.5 A Becket couple goes round the end in the lines

*(Hudson, 2026-12-22, on the dances that end with every couple in its place and some couples
holding the wrong number (§10.17), chose to fix each route by which a number goes wrong where
it happens. This rule, what it reads, and every limit below are the agent's calls.)*

In Becket a couple's number is the line it stands in (§10.2.2), and a couple changes line by
going round an end. §10.2 gives it the new number when it stands **across the end row**. But
a Becket dance that progresses on diagonal chains can take a couple round the end without
its ever standing there. In Composition 95 (Caller's Box #14639, a Becket CW Double) each
role chains on the left diagonal in turn, and the dancer at the end of a line with nobody on
that diagonal stays. When the couples next stand whole in the lines, every couple but the
one at each end has changed lines, and that one stands in **the line its number does not
name**; the right and left through that follows takes it across, round the corner. No whole
couple stood at an end, so the progression was held (§10.2.1) and never finished, and the
dance ended with every couple in its place and those two holding the wrong number.

**Rule: while a progression is held, a couple that has gone round an end in the lines takes
the number of the line it has joined.** It is read off the set after each figure, the
flagged figure's own included (`becketCouplesRoundTheEnds`):

- Only a hands four standing **as two couples in the lines** is read: each side line holds
  both partners of one couple, and nobody else stands in its two rows.
- A hands four whose two couples hold different numbers says which number each line holds.
  When no hands four does, or two of them disagree, nothing is read.
- From each end inward, a hands four whose two couples hold the **same** number, and that
  number is the one that runs off this end (§10.2.2's table), holds a couple that has gone
  round: the one standing in the line that number does not belong to. It takes the end's
  number. The walk goes on to the next hands four while the same holds there, as it does when
  a Quadruple dance has taken two couples round, and stops at the first hands four of any
  other kind. A couple waiting out across the end is passed over: it belongs to no hands four.

Only numbers are written, and only for whole couples, so the couple-number invariant of
§10.2.1 holds. Nobody moves or turns, nobody is sent out or brought in, and the hands fours
stay where they are: a couple that has gone round the corner in the lines is already dancing
in its new hands four. **The held progression is left as it was.** It still finishes on the
first later unflagged figure that leaves a whole couple at an end, and is still reported with
`heldProgressionUnfinished` when none does.

**Last resort: the numbers as danced.** A couple's number is read by the figures that follow:
it says who is whose neighbour in a hands four, and whether the check that a distance-named
figure's couples started that distance apart (`crossHandsFourRefusal`) is made there (§10.17).
So a right number can make a figure refuse that the wrong one let through. Whenever this rule
renumbered a couple and the dance did not compile, `compile` runs the whole dance once more
with such couples keeping the numbers they had (`withEndNumbersAsDanced`), and keeps that run
only if the dance then compiles. That run is the compile as it was before this rule, so the
rule costs no dance that compiled. It comes after every other retry and last resort, raises no
warning, and is made even where the whole-dance retries are switched off, so that it holds at
every step of an importer's ladder of readings. When the dance fails both ways it has been
compiled twice, and the failure reported is the one with the couples renumbered, which is what
a step-by-step trace shows. Only a result is tried again: an engine error thrown in the first
run is not caught.

Bubba's Dance #2 (Caller's Box #1565), with its two progressions marked on the second circle
and the partner swing, compiles only this way. With the couple round each end renumbered, its
pass through across with the third neighbours is refused. The distance check skips a hands
four that is not two 1s and two 2s (§10.17), so it was made there only once the numbers were
right, and it does not count a couple that has gone round the corner of the set as the
distance on that it is. Chain Bridge (#14932), with two progressions marked on its opening
chains and the third on either of its last two figures, is refused the same way at its
fourth-neighbour roll away. Both point at one gap, still open: a distance-named figure in a
Becket set cannot yet count its neighbours round the corner.

Limits, each the *agent's call*:

- **Becket only** (`FormationType.couplesShareColumn`). Elsewhere a number names a row of the
  hands four, not a line, and a hands four of two same-numbered couples in the lines says
  nothing about an end.
- **Only while a progression is held.** A hold is the engine's own record that a progression
  was danced with no couple changed over at an end. Where no progression is held, the numbers
  are the ones the dance started with and the change-overs that ran have written, and this
  rule does not second guess them. A couple can still end with the wrong number that way;
  those dances are left as they are (below).
- **It reads where a couple stands, not where it has been.** Only the number that runs off an
  end is read there, so a couple taken round an end and brought back again within one hold
  keeps the number it was given on the way out, where before this rule it kept its own. No
  corpus dance does this; a hand-built one (long lines flagged, then each role chaining on
  the left diagonal twice) does.
- **A hold given up is not a hold.** A progression that a later flagged figure overtook
  (§10.2.1) no longer arms the rule: that figure ran its own change-over.
- **No hold is finished by it.** A first version finished every held progression when it
  renumbered a couple, on the thought that the trip round the end *is* the change-over. It is
  not always: where an unflagged figure takes a couple round an end before the flagged one is
  danced, the change-over that the hold is waiting for is still to come, and finishing the
  hold early loses it. Plaid Shirts in Tennessee (#14503) with its progression marked on the
  third figure stopped progressing that way.

Measured on the Caller's Box corpus (`status.md` has the figures): no dance is gained and
none is lost. Of the 27 dances that compiled only because 1/2 numbers are not judged (§10.17),
nine now end with every number right: Evil Diane (#236) and its flowier B1 (#14006), Dance
of the Honeybee (#6054), 3-34 (#6984), Sister Swing (#9734), Three of a Kind (#13706),
Composition 95 (#14639), Playing Both Angles (#15801) and Happy Jew Queer (#18425). One dance
that fails fails differently: Erin's Encore (#15071) lands elsewhere where its next-neighbour
swing was refused.

The corpus run sees each dance only with the progressions the import guessed, and the app
checks a dance with the progressions its user marked. So the app's own check (`verifyDance`)
was run as well, with the rule and with the numbers as danced, over every placement of as
many marks as the dance has progressions, on each Becket CW or CCW record whose figures all
import as structured figures: 27,133 placements of 2,245 records. The rule renumbered a
couple in 1,476 of them. No placement that verified stopped verifying and none started to
(the numbers are not judged, §10.17). Six failing placements, in four records, are reported
differently: each lands elsewhere where a figure was refused. Marks in any other number were
not part of this run.

Alternatives measured the same way and not built:

- **Finishing the held progressions with the renumbering** (the first version above) lost 19
  marked placements in six dances and gained 16 in three.
- **The rule with no last resort** lost 14 marked placements in three dances: Chain Bridge,
  Bubba's Dance (#1564) and Bubba's Dance #2.
- **Reading the set after every figure**, held progression or not, with no last resort: lost
  35 marked placements in four dances, gained two, and changed how 63 failing placements
  fail. An earlier trial of a wider reading, the set read at every change-over as well, gave
  three more dances their numbers on the corpus as imported (Weaving Together, #10865; Family
  Becket, #16184; 42 minutes of Puffin Pablo, #18906) and lost Chain Bridge there. With the
  last resort neither would lose a dance. They are left out because they rewrite numbers that
  a change-over wrote, on the evidence of the hands fours alone.

### 10.3 Governing rule — where the hands four begin

**A dancer standing out at an end of the set carries that fact as state** — `waitingOut`, held
on the dancer beside their facing (§6) rather than encoded in the matrix cell (§5). Hands-four
boundaries are read from it:

- A **waiting row** is a non-empty row in which *every* dancer present is standing out.
- The remaining rows, top to bottom, pair off into **bands** — `(0,1),(2,3),…` when nobody is
  out, `(1,2),(3,4),…` when a couple is out at each end.

This is **formation-independent**: Duple Improper and Becket differ only in how a couple is
oriented *within* a band (§10.3.1), never in where the bands fall. It is also **total** — it can
be evaluated against any state, which the rule it replaced could not.

> **Superseded — why numbers and orientation could not be the signal.** This section previously
> read couple **numbers** in Duple Improper (top two alternate ⇒ bands begin at row 0; top two
> match ⇒ they begin at row 1) and couple **orientation** in Becket (a couple collected into the
> end row is waiting out). Both are only evaluable on a *settled* shape — and every state a
> figure actually sees is mid-dance. Measured against the golden fixtures, both returned
> "unresolvable" on **every** intermediate state. After The Baby Rose's circle, row 0 holds
> `R2-B` and `L1-A` — two different couples carrying two different numbers, so "the row's
> number" has no referent. In The Judge's `after_5_petronella`, couple D spans rows 0 and 2,
> which is not a column. Waiting-out state is carried on the dancer, so it survives whatever
> shape a figure leaves the set in.

> **A line of four is no longer a special case.** §8.1 puts a whole hands four in one row,
> leaving its partner row **empty**. An empty row is *not* a waiting row — nobody is standing
> out — so the band survives intact, and the "not defined over transient forms" caveat this
> section used to carry is gone.

#### 10.3.0 The two phases, and what moves between them

The two band arrangements above are the grid's only two **phases** — *aligned* (`(0,1),(2,3),…`,
nobody out) and *shifted* (`(1,2),(3,4),…`, the end rows stranded). Six things move the set
between them, and they are worth keeping distinct:

| What | Advances by | Why |
|---|---|---|
| The **progression** (§10.2's end-normalization) | one phase | the change-over: the couples who have served re-enter, and a fresh whole couple at each end takes its end number and stands out |
| `slide_along_set` | one phase | the slide carries everyone one row along, so the boundaries fall between different rows. It **is** the progression, so a progression flag on it adds nothing. A `slice` dances one slide (two for a diagonal return) and is the same; a flagged diagonal slice is two flagged slides, so two progressions (user-ruled 2026-11-23) |
| A figure naming a **distance** set (`nextNeighbors` and friends) | *nothing*, unless it also carries the progression flag — in which case, one phase | reaching is **transient**: the figure is danced *d* phases from the one it was handed and hands that phase back. A progression flag on top names movement the reach did not make, so a flagged reaching figure advances once. Under the Ring of Power retry (§10.9) it is not transient: an odd reach leaves the set one phase over, and every `pass_through` along the set advances it one phase |
| A `roll_away` with the **shadows**, danced one phase over because that is where they stand | one phase | the shadows trade places and stand as the couples the next figures are danced with, so the hands fours follow them (Hudson's note on Roadkill; limited to the roll away, the agent's call). Every other shadows figure hands the phase back. See `docs/taxonomy.md`, `roll_away` |
| A figure naming **only `partners`** that is refused with `whoMismatch` in the current phase | one phase, if it succeeds in the other | the hands fours follow the dancers (user-ruled 2026-11-24): the partners are found where they stand, nobody moves, and the set stays grouped with them. See `docs/taxonomy.md`, "The hands fours follow the dancers" |
| An unflagged **`across` chain** or **hey** straight after a figure reaching an odd distance (N2, N4), or after a chain or hey that followed one | *nothing* | it is danced in that figure's phase and hands it back, so the robins chain, and the hey weaves, with the couple they have just turned with (user-ruled 2026-11-24, Heather's Hop Redux; the hey is the agent's call). See `docs/taxonomy.md`, "A chain after an N2 figure chains with N2" and "A hey after an N2 figure follows it too" |

**Reaching is decided by parity, not by history** (except under the Ring of Power retry, §10.9,
where a reach whose couples do not stand together in the phase its parity names, but do in the
other phase, is danced there). A
distance-*d* set is danced *d* places from
the current phase, and since there are only two phases, only `d.isOdd` survives: odd distances
dance in the other phase, even ones in the phase they were given. What matters is that the
phase is always **handed back** — that is what lets a figure list reach out along the set and
then *retrace*. An earlier rule kept the toggle whenever the figure had moved somebody, which
works once and cannot walk back: *Sleepless at Pinewoods* reaches the fourth neighbors with a
whole-turn allemande that moves nobody, and a history-based rule undoes that step out and sends
the return leg onward instead of back. See `docs/taxonomy.md`, "The neighbor-distance sets",
for the worked trace, the resolution rule and the refusals.

#### 10.3.1 Couple orientation within a band

Still formation-dispatched, and still worth stating, because figures need it even though
grouping no longer does:

| Formation | Couples in an h4 |
|---|---|
| **Duple Improper** | share a **row** |
| **Becket** | share a **column** |

What is true in **both** is that **a couple waiting out always shares a row.** A waiting-out
couple has to fit into the empty space at the top or bottom of the set, and lying along the end
row is simply the best way to do it.

#### 10.3.2 The change-over — how a couple stops waiting out

A couple standing out is outside every active hands four, so **no figure's transform takes it
out of its end row** (a swing naming a distance set turns it in place, `taxonomy.md` `swing`, and a
couple sent out mid-dance trades sides in a circle ½, §10.7.1): it is still sitting
in the end row when the next progression fires. A diagonal chain does change who is in that row
while it goes on waiting: it trades one dancer of the couple with a dancer from the set, and the
dancer who chains to the couple is waiting out afterwards *(user-ruled 2026-12-22; `taxonomy.md`
`chain` quotes the ruling)*. It is built as the waiting-out mark staying with the place, so the row
is still a waiting row *(the agent's reading of that ruling)*. The row then holds dancers of two
couples. The couples that have served are read off the marks when the figure that runs the
change-over begins. So a change-over that a later figure runs, or finishes for a chain that was
held (§10.2.1), counts both couples as having waited the round, apart from a couple a slide sent
out (below); one the chain runs itself, flagged and not held, counts the couples waiting when it
began *(not ruled: it is what the change-over below does with the marks as they stand; the
maintainer was asked on 2026-12-23 and gave leave to keep it for now, `taxonomy.md` `chain`)*.
Something has to bring it back in, and that something is the progression itself. §10.6 fixes the
term: **wait-out lasts one round.** So each progression, in order:

1. **Clear** — every dancer currently marked as waiting out has served their round and re-enters
   the set.
2. **Mark** — the sole whole couple at each end (§10.2.1) is normalized and marked as waiting
   out, **unless it is one of the couples just cleared.**

**A couple a slide sent out since the last progression has not served a round.** An unflagged
figure that re-bands the set itself (a slide, a `slice`, a single-file promenade along the set:
the figures that are their own progression) can send a couple out at an end partway through a
round. At the next progression that couple has waited out only part of a round, so it is not
cleared and exempted: it is re-marked where it stands and takes the number of the end it reached,
as a couple the progression itself brought there would. *(User-ruled 2026-12-05,
Hudson on Indifferential Equations, where the slice sends the end couples out before the
progressing chain: "you're just failing on the fact that the couples waiting out on the ends
haven't been flipped from 1s to 2s or vice versa. Whether you mark the progression at 6 or 7
shouldn't matter here." Limiting it to the figures that re-band the set is the agent's call:
applied to every couple a figure sent out, a reach's hand-back included (§10.7.1), it also let a
progression danced in the wrong ring under the Ring of Power (§10.9) through, and Paper Lantern
compiled that way.)*

Two cases keep the old exemption, both the agent's call. A flagged figure that itself reaches
along the set (a swing with N2, §10.7) re-bands the set once more after its change-over, so it
exempts these couples as before and the re-banding keeps the end rows out; re-marking them first
would have the re-banding clear them again and bring them in. And a container (`sequence`,
`modifier`, `meanwhile`) never counts as the figure that sent a couple out, even one holding a
slide, because another of its figures may have. Known limits, not met in the corpus: a figure
danced in several progression steps (a flagged diagonal slice) does not read these couples, and
neither does the swing that changes couples over through end crossing (§10.8).

The exemption in step 2 is load-bearing: without it the same couple would be re-marked at every
progression and wait out forever. Worked through on a four-row Duple Improper set:

| | Marked before | After the figure's own transform | Result |
|---|---|---|---|
| **Progression 1** | nobody | B / A / D / C | mark B and C ⇒ one active band `(1,2)` = A, D |
| **Progression 2** | B, C | B / D / A / C | clear both, both exempt ⇒ nobody marked; bands `(0,1)` = **B, D** and `(2,3)` = A, C |

Note what the second row shows. The progression figure can only reach the active band, so it
swaps A and D and leaves B and C exactly where they stand; the change-over is what puts B back
into a hands four — with D.

> **The oracle in a Progressed Improper set** *(user-ruled 2026-11-24: "Double progressed
> improper takes the normal end state from a double progression and swaps the 1s and 2s within
> their hands four")*. This is the net-displacement oracle's bookkeeping (`ProgressionCriterion`),
> not a move the figures make. A Progressed Improper set is a Duple Improper one with the 1s and
> 2s swapped within each hands four, so the oracle swaps them back, takes the Duple Improper end
> for the same number of progressions, and swaps the couples of each complete hands four again;
> a couple waiting out at an end is in no hands four and stays put. Applying the rule at every
> count, not only a double, is the agent's reading. At an odd count it gives the same cells as one
> more Duple Improper round (so a triple still ends with D at the top and B beside F, as Hudson's
> note on Men at Work describes); at an even count it differs at the ends, where nobody is left
> waiting out. It replaces an agent's-call rule that walked the Progressed Improper set directly
> and, on the second round, had the couple waiting out at each end pass the arriving one (so
> Progressed Improper after `n` rounds landed where Duple Improper does after `n + 1`); that rule
> agreed with this one at odd counts only.

> **The oracle in a Reverse Progression Improper set** *(agent's call)*. Its couples travel
> away from their own hands four, so the progression trades them across the boundary between
> hands fours, and a couple that waited out at an end comes back in by trading with the couple
> arriving there rather than standing while the bands shift round it. The oracle therefore
> moves the waiting couples too, and a round that brings them back clears them and marks nobody
> new: the couple it leaves in the end row has the returning couple beside it as its
> neighbour. On three hands four, A to F from the top, round 1 gives A C B E D F with A and F
> waiting out, and round 2 gives C A E B F D with nobody waiting, where the Double dance
> Retrograde Rotunda (Caller's Box #18706) finishes. The figures' own change-overs are
> unchanged: a progression flagged while a couple still stands at its end finds it exempt.
> **Known limit:** a Double whose second flagged figure falls *after* the figures have traded
> the waiting couple back in would find the newly arrived couple alone in the end row and mark
> it, where the oracle marks nobody, so it would mismatch. No Caller's Box dance does this today
> (Retrograde Rotunda flags its arch and dive before the trade).

> **The marking rule is deliberately positional**, not "is this couple already in a complete
> band?" In a settled Duple Improper set *every* row holds a whole couple, so an end row
> qualifies. The
> tempting refinement — skip an end couple that already sits in a complete band — would break
> §10.5, where B is banded with A and nonetheless waits out. Normalization only ever runs behind
> an explicit progression flag (§10.1), so a start state is never passed through it.
### 10.4 End vs. middle — the mechanical difference

- **Ends (row 0 & row N):** take that end's number (§10.2.2 — assigned, not flipped), turn to
  face into the set, re-normalize (crossed at the top of a Duple Proper set and at either end of an Indecent, Reverse Progression Improper or Indecent Becket one, §10.2), and (per §10.3) drop out of the active h4 for a round —
  waiting at the very top / bottom.
- **Middle:** interior couples keep their number and facing, but because the end couples
  drop out, the interior couples **re-pair with the couple from the adjacent original h4** —
  i.e. they meet new neighbors. This is the essence of progression.

### 10.5 Canonical example (2 h4)

Pre-progression
`[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A],[L2-D,0,0,0,R2-D],[R1-C,0,0,0,L1-C]]`
(down the set: B#2, A#1, D#2, C#1 — top two alternate ⇒ h4s (B,A) and (D,C).)

Apply progression → row 0 (B) and row 3 (C) normalize; A, D unchanged:
`[[R1-B,0,0,0,L1-B],[R1-A,0,0,0,L1-A],[L2-D,0,0,0,R2-D],[L2-C,0,0,0,R2-C]]`
(down the set: B#1, A#1, D#2, C#2 — top two match ⇒ first h4 begins at row 1: active h4
**(A,D)**; **B** waits at the top, **C** waits at the bottom.)

### 10.6 Becket progression — oracle (net displacement)

> **What this section computes.** This is the **success-oracle / net displacement** for one
> Becket progression (used to compute `expected` for `Becket CW/CCW × count`, architecture
> §3.4). It is **not** the per-figure progression mechanic. **A progression-flagged figure is
> DI-style by default** (the general §10.2 operation, state-driven) even in a Becket dance;
> the figures then reposition dancers onto their destined Becket side (partners together). The
> **only** figure that progresses by an explicit column slide is **`slide_along_set`**, together
> with `slice`, which is user-ruled (2026-11-22) to land exactly like it, and a single-file
> `promenade` along the set, user-ruled (2026-11-24) to land like it too. Either way, the **final** state after all figures must equal
> this net-displacement oracle.

Becket differs from DI in orientation: a **DI couple is horizontal** (partners in one row,
different columns), whereas a **Becket couple is vertical** (partners in one **column**,
different rows). The Becket start (§9) is DI circled left one place, both lines facing
**across (in)**: **c4 = the 1s line, c0 = the 2s line**.

**Net displacement of one Becket progression (derived + verified against all four CW/CCW ×
single/double reference states):**

- Each couple shifts **one row along its column**. Direction is set by the Becket sense:
  - **CW** (couples progress to their **left**): **c4 line shifts DOWN, c0 line shifts UP**.
  - **CCW** (progress to their **right**): the mirror — **c4 line shifts UP, c0 line shifts DOWN**.
- A couple whose partners both remain on the grid stays a normal **vertical side-couple**.
- A couple that reaches an **end** collects into that end row, **takes that end's number**
  (§10.2.2 — for **CW**, top ⇒ #1 and bottom ⇒ #2; for **CCW** the mirror, top ⇒ #2 and
  bottom ⇒ #1), and **normalizes across the row facing into the set** — exactly like the DI
  end-normalization (top → face down, Lark c4 / Robin c0; bottom → face up, Lark c0 /
  Robin c4). It then re-enters on the **opposite line**, where that number is the line's
  number (a 1 travels down c4; a 2 travels up c0 — reversed for CCW).
- In an **Indecent Becket** (§9) the couple stands **crossed** throughout: across the end row
  (top → face down, Lark c0 / Robin c4; bottom → face up, Lark c4 / Robin c0, §10.2), and
  crossed again on the line it re-enters, as every couple of that formation stands in its
  line *(agent's call)*.

This makes the two lines **counter-shift** past each other; the couple leaving one line's end
crosses to the other line. h4 grouping after a Becket progression follows the same
number-derived rule as §10.3.

**Worked reference — Becket start**
`[[L2-B,0,0,0,R1-A],[R2-B,0,0,0,L1-A],[L2-D,0,0,0,R1-C],[R2-D,0,0,0,L1-C]]`
(c4/1s line: A r0-1, C r2-3 · c0/2s line: B r0-1, D r2-3)

- **CW + Single:** `[[R1-B,0,0,0,L1-B],[L2-D,0,0,0,R1-A],[R2-D,0,0,0,L1-A],[L2-C,0,0,0,R2-C]]`
  — A↓(r1-2), D↑(r1-2) form the active h4; B→top (2s→1s), C→bottom (1s→2s).
- **CW + Double:** `[[L2-D,0,0,0,R1-B],[R2-D,0,0,0,L1-B],[L2-C,0,0,0,R1-A],[R2-C,0,0,0,L1-A]]`
  — full formation restored (D+B r0-1, C+A r2-3); B re-entered c4, C re-entered c0.
- **CCW + Single:** `[[R2-A,0,0,0,L2-A],[L2-B,0,0,0,R1-C],[R2-B,0,0,0,L1-C],[L1-D,0,0,0,R1-D]]`
  — mirror: A→top (1s→2s), D→bottom (2s→1s); B↓, C↑ form the active h4.
- **CCW + Double:** `[[L2-A,0,0,0,R1-C],[R2-A,0,0,0,L1-C],[L2-B,0,0,0,R1-D],[R2-B,0,0,0,L1-D]]`.

**Worked reference — Indecent Becket start**
`[[R2-B,0,0,0,L1-A],[L2-B,0,0,0,R1-A],[R2-D,0,0,0,L1-C],[L2-D,0,0,0,R1-C]]`
(the same couples in the same cells as above, each couple's Lark and Robin exchanged, and so
are they in every state below)

- **CW + Single:** `[[L1-B,0,0,0,R1-B],[R2-D,0,0,0,L1-A],[L2-D,0,0,0,R1-A],[R2-C,0,0,0,L2-C]]`.
- **CW + Double:** `[[R2-D,0,0,0,L1-B],[L2-D,0,0,0,R1-B],[R2-C,0,0,0,L1-A],[L2-C,0,0,0,R1-A]]`.
- **CCW + Single:** `[[L2-A,0,0,0,R2-A],[R2-B,0,0,0,L1-C],[L2-B,0,0,0,R1-C],[R1-D,0,0,0,L1-D]]`.
- **CCW + Double:** `[[R2-A,0,0,0,L1-C],[L2-A,0,0,0,R1-C],[R2-B,0,0,0,L1-D],[L2-B,0,0,0,R1-D]]`.

> **Success-criterion note (architecture §3.4):** for Becket, the reference oracle applies
> `count` Becket-progressions in the formation's **direction** (CW/CCW). The direction is
> carried by the **formation** (`Becket CW` and `Becket CCW` are **two separate formations**,
> and so are the two Indecent Beckets);
> the criterion supplies only the **count** (single/double/…).

> **Confirmed:** Becket-start **facing** is **across/in**; **direction** = two separate
> formations (`Becket CW`/`Becket CCW`); **wait-out** = one round, DI end-mechanics (duple).

> **REFINEMENT — progression defaults to DI-style; column-slide is a specific figure
> (confirmed).** A progression-flagged figure runs the **general DI-style** end-normalization
> (§10.2, state-driven) **by default — for Becket too**; the remaining figures then reposition
> dancers onto their destined Becket side (partners together). The **column slide** happens
> **only** via the dedicated figure **`slide_along_set`** (`slide:[left/right]`, `beats`,
> progression-capable) — the sole known case, plus `slice`, which is user-ruled (2026-11-22) to
> dance one slide (two for a diagonal return), and a single-file `promenade` along the set, which
> is user-ruled (2026-11-24) to dance one slide and end facing across; other
> single-file-promenade-like figures will be called out as encountered.
>
> Consequences: (1) normalization derives from **actual positions/facing**, not a fixed row
> rule; (2) the state immediately after a progression-flagged figure need not look "done" —
> only the **final** matrix (after all figures) is compared to the oracle (§10.6); (3) §10.6 is
> the **oracle/net-displacement**, not the per-figure mechanic.

> **Cross-check (verified).** A `Becket CW` dance whose only figures are progression-flagged
> `slide_along_set`s compiles clean against this oracle at both `count: 1` and `count: 2` — the
> CW+Single and CW+Double reference states above are reproduced exactly by the figure's own
> mechanic. So **`slide:left` ↔ the CW sense**, and `slide:right` ↔ CCW. The figure and this
> oracle were derived independently, which is what makes the agreement worth something.
> The same holds from an Indecent Becket start, in both senses, at `count: 1`, `2` and `3`,
> with a `circle` left all the way after each slide: the slide carries a crossed couple round
> the end and back into its line crossed, as the oracle has it.
>
> The `count: 2` case additionally exercises the figure's **re-banding**: the second slide has
> to bring the couples the first one stranded back into the set rather than trading them for a
> fresh pair. See `taxonomy.md` → `slide_along_set` → *re-banding*, and note the ⚠️ there — the
> phase rule is load-bearing and held at moderate confidence.

### 10.7 End effects — a waiting pair trades places

Dancers waiting out at an end stand outside every hands four, so no figure moves them, apart from
a swing naming a distance set, which turns them in place (`taxonomy.md` `swing`), a circle ½
after a figure sent them out mid-dance (§10.7.1), and a diagonal chain, which trades one of them
with a dancer from the set (`taxonomy.md` `chain`). In the
hall they do not stand perfectly still: when the active couples all cross the set, or swap with
a neighbour, the pair waiting at the end often crosses too, so as to be in the right place when
they come back in. The source never writes this down. *(User-ruled, 2026-11-24: "This is
different from the progression and not a normalization operation.")*

The compiler reads it as a **retry**, not a rule applied to every figure (`compile`,
`engine/end_effects.dart`):

- When a figure **refuses**, and the error names a dancer who is one of exactly **two dancers
  alone in the top or bottom row**, and those two **did not move** in the figure before while
  someone else did, the fold is run again from the refusing figure with those two dancers
  **traded in place**. Only their positions trade; facing, number and waiting-out stand.
- The two must have been **out of the figure before**: their row stood outside every hands four
  as it was danced, or every dancer outside the end rows moved in it while they stood still (a
  pair at an end with nobody to dance with there, such as no shadow above the top). After a
  figure for part of the set, which leaves some of the middle standing too, a pair in a live
  hands four is never traded. *(Agent's call, 2026-11-24, from review; it costs no corpus dance.)*
- The pair need not be partners: a figure that mixes the couples can leave a neighbour or shadow
  pair at the end, and they trade the same way. *(User-ruled, 2026-11-24.)*
- When a figure **further on** refuses, whoever its error names, the fold is also run again
  from **each earlier figure** of the fold, in order, with a pair that qualified there (alone at
  an end, stood still in the figure before it while someone else moved, and out of that figure)
  traded in place before it. A pair that stood out of a figure in the middle of the dance may
  need to have crossed before a later figure moves them again, and by the time a figure
  refuses, the error names whoever that figure could not place, not the pair. *(Agent's call,
  2026-12-05, from Hudson's note on The Baby Jo (18736), whose ends he says should swap. It is
  the last resort: `compile` makes it only once the plain fold and the whole-dance retries
  (§10.8, §10.9) have all failed, and it is left out with them (`withoutWholeDanceRetries`), so
  the Caller's Box import tries every placement of the progression without it first. Made with
  the other retries, it moved two dances' progression from the walk to the next neighbours onto
  the last figure, and gave Do Re Mi Re Do (18913), which compiles through end crossing and the
  ring, two trades it does not need. A pair that could still trade straight before the refusing
  figure is left to the retry there, which asks the refusal to name them. Measured on top of the
  courtesy turn, it gained 7 dances, The Baby Jo among them, lost none, and moved no
  placement.)*
- The retried fold is kept **only if the whole dance compiles**. Otherwise the original refusal
  is reported, unchanged. So a retry can never cost a dance that compiles without it, and never
  turns one failure into a different one.
- Each end trades at most once along one fold, so at most two trades. *(Agent's call: four
  gained nothing.)* A dance that compiles this way carries an `endEffectSwap` warning at the figure the
  trade was made before.
- A dance that **runs but lands elsewhere** is not retried. *(User-ruled, 2026-11-24: it would
  have to try a trade before every figure, and is the likeliest to pass a dance that is wrong.)*
  End crossing (§10.8), a different retry, does answer one.

Nobody warps: the two dancers are the only ones who move, and they move to where each other
stood. Trading just before a figure stands for a trade made at any point since the
last figure that moved them, since nothing moves them in between, so it is enough to try each figure the pair could next be
moved by. A swing naming a distance set
does turn them in place: when it swaps their sides, they have moved, and no trade is read back
across it. When they already stood on the spots it gives them, only their facing changes, and the
retry may still trade them after it (the agent's call: `endEffectCandidates` treats a dancer as
having stood still when their position is unchanged, whatever their facing,
`engine/end_effects.dart`).

*Rejected (agent's call, measured 2026-11-24 on rubric `253f56db`):* trading the waiting pair
**ahead of time** whenever every active couple crosses the set gained 10 dances and lost 687.
The change-over already decides which side a returning couple comes back on (§10.3.2), so
mirroring every crossing counts it twice.

#### 10.7.1 A couple sent out mid-dance mirrors a circle ½

A couple can also stand out at an end in the middle of a dance, not because of a change-over but
because a figure sent it there: under the Ring of Power (§10.9) a pass through along the set
walks the set into the other ring, and the couples left at the ends are out. Such a couple stands
in for a hands four with couples beyond the end of the set. When a **circle** takes **every**
dancer in the set across to the other side (a circle left ½), the dancers beyond the end would
have crossed too, so the couple waiting **trades sides** to match, and comes back in on those
sides. *(User-ruled, 2026-12-02, from Hudson's positions for Elevenses: "the dancers on the ends
trading places simulates that.")*

This one is applied as the figure is danced, not as a retry (`FigureFold`,
`mirrorWaitingOut` in `engine/end_effects.dart`). Only positions trade, as in §10.7. It is
limited *(agent's call, measured 2026-12-02 on rubric `83600a24`)*:

- to **circles**, and a `petronella` of two places, which is one *(agent's call, 2026-12-29)*: mirroring the same couples after any figure that takes everyone across lost
  10 dances and gained none;
- to couples **a figure other than a progression sent out**: a couple out after a change-over
  comes back in on the side §10.3.2 gives it. Mirroring every couple out lost 29 dances in
  circles alone, and 368 after any figure taking everyone across (measured on the first
  version, before swaps were excluded too). A swap made without a
  progression (end crossing's swing with the couples a distance on, §10.8) counts as a
  change-over here. A couple a band-phase hand-back sends out (after a reach, or a chain or hey
  that followed one) counts as sent out. So does a dancer who takes a waiting place by a
  diagonal chain that is not flagged (`taxonomy.md` `chain`), since a figure that is not a
  progression newly marks her; the dancer of the waiting couple who stays counts as she did
  before the chain. Where a change-over sent that couple out, their row therefore does not
  trade, by the next limit *(not ruled: the bookkeeping as it stood, left alone; the
  maintainer was asked on 2026-12-23 and gave leave to keep it for now, `taxonomy.md`
  `chain`)*;
- to **every** waiting row at once: when any dancer waiting out is one a change-over sent out,
  or any waiting row holds other than two dancers, no row trades. The two dancers alone in a
  row trade whoever they are, as in §10.7;
- to a figure where **every** dancer in the set changes side and the couples out stood still. A
  dancer starting or finishing in the middle column has no side, so it qualifies nothing.

It is not limited to the Ring of Power, since the reason holds wherever a couple is sent out.
Measured this way, no dance is gained or lost and no compiling dance changes its assumed
progression.

#### 10.7.2 Stranded partners rejoin at the ends

A figure that mixes the couples (a shift, say) can leave each end row holding two dancers of
**different** couples, both waiting out, each with their partner straight along the column from
the **other** one. When the dance later refuses, the set is run again from a figure where that is
so with each such pair **trading places**, so that each stands beside their partner, and with
**nobody left waiting out**: the set then dances on in full hands fours *(Hudson's positions for
The Law Firm of Rob and Sue (7214) and Song in the Night (2030), 2026-12-05: "End couples trade
places so that they can be next to their partners")*. It is tried before each figure of the
fold in order, first to last, only when every end row that holds a waiting dancer is such a
pair and nobody waits out elsewhere, and not in a Becket set, where a flagged petronella's
change-over marks the same shape and a later change-over brings it back (§10.2.3) *(the agent's
calls, as is clearing every waiting mark)*. It answers a dance that refuses, not one that runs
and lands elsewhere.

It is a last resort, like the earlier-figure trade above: made only under
`withEarlierEndTrades`, once nothing else compiles the dance, kept only if the whole dance then
compiles, and only along a path that has made no other end trade. A dance that compiles this way
carries an `endEffectSwap` warning at the figure the ends rejoined before
(`partnersRejoinAtEnds` in `engine/end_effects.dart`). Measured against rubric `19f9f9f2`, it
gained The Law Firm of Rob and Sue and its two alternates and lost nothing. Song in the Night
also needs its neighbour swing after the second shift danced back in the starting grouping, the
couple at the top coming back in crossed, which §10.12 adds.

### 10.8 End crossing — the ends in a figure with the couples a distance on

A figure naming the next, third or fourth neighbours (N2, N3, N4) is danced one or more
groupings along the set (§10.3, `Operation.apply`). At the ends there is nobody at that
distance: the end couple's next neighbours would stand off the end of the set. Rubric used to
leave those dancers standing. In the hall they usually dance the figure with whoever is there
instead, and that is what **end crossing** does *(user-ruled 2026-12-01: "next neighbors are your
partner while you're waiting out"; worked through figure by figure on Vote With Your Feet)*:

- An end row outside every hands four, whether the figure's re-banding left it there or the
  couple in it is waiting out, holds a **couple**: they dance the figure with each other, across
  the set. In a grand right and left that is the couple
  at the end pulling by each other and turning back down the other line ("Couple B pulls by at the
  top").
- Inside a hands four, a dancer the figure leaves unpaired dances with the unpaired dancer of the
  other role **on the same side**, along it. On the third pass of the same grand right and left
  the two couples at the top meet each other along the lines ("Couples B and D then pull by at
  the top").
- A `pull_by` trades the pair's places; an `allemande` of a half turn does the same; a
  `box_the_gnat` trades them and leaves them facing each other; a `pass_through` sends an end
  couple across the set, facing back into it (pairs inside a hands four have already passed with
  everyone else). Every other figure leaves them where they stand *(agent's call for the first
  two: only they showed up in the dances measured; the last two user-ruled 2026-12-02, from
  Hudson's positions for Pass Thru Two)*.
- After a `swing` with the couples a distance on, when a couple at an end row swung each other,
  the end couples **go out** and change over there, as at a progression (§10.2): "B and I are
  waiting out at this point".
- A `shift` that would carry a dancer off an end of the set crosses them to the other side
  instead of leaving them where they stand (`taxonomy.md`, `shift`): in Mary Cay's Reel the larks
  at the ends cross sides in "Men shift left" *(user-ruled 2026-12-01, from Hudson's
  figure-by-figure positions)*. Only a dancer facing across from a side line crosses, landing in
  their own row facing back into the set *(agent's call)*; in a `meanwhile`, that is the facing
  they began it with when it was across (`taxonomy.md`, `shift`; agent's call, 2026-12-03). A taken cell there still keeps them in
  place, as fuzzy travel's staying put is ruled.
- Otherwise only figures reaching **forward** cross. An N0 figure's end dancers stand, as before
  *(agent's call, measured 2026-12-01: crossing them too lost 4 dances and gained none)*; a shift,
  which names no distance, is the exception above. End crossing runs only in a dance that names
  N2, N3 or N4 somewhere, so a shift in any other dance never crosses.

Like the end-effect trade (§10.7), this is a **retry**, not a rule for every dance
(`compile`, `withEndCrossing`): a dance that names a forward distance and does not compile is
danced once more from the start with end crossing on, and that attempt is kept only if the whole
dance then compiles. It raises no warning, and the Caller's Box import counts it as a plain pass:
the couples at the ends dancing with each other is expected, since they are still partners
*(user-ruled 2026-12-02; until then an `endCrossing` warning marked it)*. The import still tries
every reading of the progression without it before any with it (§10.9). Unlike the trade, it also answers a dance
that runs but **lands elsewhere** *(user-ruled 2026-12-01)*. Applied to every dance it cost
2 dances that compile without it (an N2 figure followed by an N1 swing, where the end couple
should stand); as a retry it gained 10 and lost none (rubric `b03408ee`). The shift crossing,
with the role-allemande reading of the progression (`implementation.md` §10.1), gained Mary Cay's
Reel and lost none (rubric `1950e21c`). Since its N2 allemande is danced one grouping over
(§10.14), Mary Cay's Reel compiles without end crossing.

A dancer waiting out never fails a figure's check that they stand with the neighbours it names
*(user-ruled 2026-12-02: at best they dance it with their partner, at worst the check neither warns
nor fails)*. Re-banding to reach can stand a couple that was waiting out in the set the figure was
handed beside someone, so the distance check (`crossHandsFourRefusal`) skips any pair with a
dancer who was waiting out there; whoever they stand with, they dance it with. It compiles no
more or fewer dances (rubric `26375341` with the pass-through change below), and moves 10
refusals to a later pair or figure. Three wider readings were measured on rubric `26375341` and
rejected *(agent's call)*: skipping the check for any pair with **one** dancer who has nobody at
the distance gained 36 dances, but by pairing N3 figures with the original neighbours throughout
small sets; skipping it for every pair in the hands four at the end of a dancer's travel gained
10, two of them Reverse progression dances Rubric reads as plain improper; skipping it only when
both dancers have nobody there gained none.

### 10.9 The Ring of Power — staying in the ring a reach found

A figure naming a distance along the set is danced in the band phase where those couples stand
together (§10.3, `Operation.apply`), and Rubric used to hand the set straight back to the phase it
was given. In the hall the dancers stay in the ring they reached: after The Hobbit's "N0 neighbor
allemande left 1 & 1/4", the women's allemande, the partner swing and the circle are all danced
with N0, and "dancers only return to their true original neighbors after figure 7, when they
pass through" *(user-ruled 2026-12-02, from Hudson's figure-by-figure positions; he named it
the Ring of Power)*. A plain set (`neighbors`, `role2s`) can mean either the original pair or the
pair in the active ring, and here it means the ring.

Under the **Ring of Power** (`withRingOfPower`):

- A figure that reaches leaves the set in the phase it was danced in. Every figure after it that
  names no distance is danced there.
- A `pass_through` along the set walks everyone into the other ring, so after one the set changes
  phase, whether or not it named a distance. That is what hands it back after a reach, and what
  sends Elevenses' end couples out after its "Pass through along" with the neighbours, so the
  circle after it is with N2 *(user-ruled 2026-12-02, from Hudson's positions for Elevenses)*.
- A reach takes its phase from the parity of its distance, as always. When the couples it names
  do not stand together there but do in the other phase, because the set is still in the ring an
  earlier reach found, it is danced in the other phase *(agent's call: the hands fours follow
  the dancers)*. There the couples must have started the set's full distance apart, counted from
  their original places, as in every reach (`taxonomy.md`, "The neighbor-distance sets"), so after
  a progression a nearer set can never stand in for the one named (user-ruled 2026-12-02: N2, N3
  and N4 are always indexed from original places). Checked against
  the distance left after the progressions instead, it gained 10 more dances, but also danced
  Airpants with its closing N2 do-si-do renamed N3.
- A figure naming only partners that is refused in the ring the set stands in is danced one phase
  over, as without the ring (§10.3), and the set stays there. That is a second way out of a ring,
  besides a pass through: the hands fours follow the dancers *(user-ruled 2026-11-24)*.
- An across chain or hey straight after a reach is not moved one phase over (§10.3.0), since the
  set already stands in the ring the reach was danced in *(agent's call)*.
- Straight after a progression's change-over, every hands four must hold a 1s couple and a 2s
  couple. A progression danced while the set stands in the other ring can leave it marked in the
  wrong one, pairing two 1s couples, and the fold refuses there *(agent's call: without it Paper
  Lantern and three more dances compiled with two 1s couples dancing together)*. Mid-dance the
  check is not made, since a run of reaches can pile two couples of one number up at an end, as
  in a plain compile of Sleepless at Pinewoods. Checked after every figure, it also refused Port
  and Stilton, whose ring reading piles two 2s couples at the top mid-dance just as its plain
  reading does after its first figure, and whose hands fours are whole after its progression.

Like end crossing (§10.8) it is a **retry** over the whole dance (`compile`): a dance naming any
distance that does not compile is danced once more with the Ring of Power on, and, when it names
N2, N3 or N4, once more with both; an attempt is kept only if the whole dance then compiles. It
raises no warning *(agent's call, as for end crossing)*. Measured on rubric `986c7571` with the
reaching pass throughs, the two retries together gained 43 dances and lost none against the same
code with both switched off, The Hobbit and Elevenses among them.

The Caller's Box import (`runCoreDance`) tries every reading of an unflagged progression without
either whole-dance retry first (nor the last resort, an end trade before an earlier figure,
§10.7), and only when none compiles tries them again with them (`withoutWholeDanceRetries`). A reading that compiles plainly, such as the N2 reading, is never
displaced by an earlier one that compiles only through end crossing or the ring *(agent's call,
2026-12-02: letting each reading use them moved the progression of 190 compiling dances, nearly
all from the N2 reading to the last figure, and 62 more through the ring)*.

### 10.10 The Swingline Stapler — starting in the line the last swing leaves

Caller's Box records some dances as starting in a **line of four** ("Line of four facing down
(M1-W2-M2-W1)") on an improper or Becket base. Such a dance often ends with a swing that finishes facing up
or down the hall, and the line it begins in each time through is the line that swing leaves.
Hudson named the tool that connects the two the **Swingline Stapler**: a dance that starts in
lines of four and ends with a swing works out its starting line from that swing *(user-ruled
2026-12-04, on Ups and Downs)*. When the swing states no facing, the Stapler still sees that the
dance ends with a swing and starts in lines of four, and reads the facing from the line.

Under the Stapler (`withSwinglineStapler`, set to the line's facing):

- `compile` starts the dance from where its last swing, finishing facing the line's way, leaves
  the improper or Becket start (`Swing.staplerStart`). A Becket record is stapled too *(agent's
  call, 2026-12-22, from Hudson's note on The Dance Gypsy, #10371: "a dance that starts in a line
  of four can validly end in a line of four with next neighbours"; §10.17)*.
- The expected end is the **progressed lines of four** *(user-ruled 2026-12-04, Hudson: "for
  dances which start in a line of 4, the expected end positions are those progressed lines of
  four")*: the improper start progressed as usual, then taken into its lines the same way, in
  every hands four, the ones at the ends of the set included. A couple waiting out is in no
  hands four and stays where the progression leaves it *(agent's call)*. Should the progressed set
  not take its lines, the expected end is the progressed set as it stands *(agent's call)*.
  The stapled line itself is never handed to the criterion: the criterion is written for the plain
  start, and a second round of progression from some stapled lines (the ones swinging in a line
  facing down, or the twos in one facing up) puts two dancers in one cell. (It used to be
  progressed first and the result thrown away, which crashed a Double dance whose ones swing
  facing down, Penguin Quits!, Caller's Box #2109.)
- **Who swings decides who stands in the centre** *(user-ruled 2026-12-04)*. The ones or the twos
  swinging end in the centre of the line whichever way it faces, the lark on the dancers' left;
  the other two stand on the ends, each on the side they started on *(agent's call)*. Any other
  pair swings from the side lines into the halves of the line, so there the facing decides who is
  in the centre (§8.1, lark-left relative to facing). That pair must stand on the side lines of
  the start as for any swing (neighbours do on the improper start; partners do not, and the
  Stapler leaves the start alone). A same-role swing (`role1s`, `role2s`) is not modelled and is
  not stapled.
- The Caller's Box import gives the last swing the line's facing as its `endFacing` when it states
  none. A dance that is neither improper nor Becket, or whose last swing states another finish, as a parameter or
  a note clause ("face up" on a line facing down, "face in", "finish proper"), is not stapled.
  Nor is a Becket whose formation detail says Indecent (§9): the Stapler's line is where a swing
  leaves the set, every couple normalized, which is the plain Becket's line, and that start is
  not tried for an Indecent Becket *(agent's call)*.
- The record's own line order ("M1-W2-M2-W1") is not read or checked against the start the
  Stapler builds *(agent's call; deferred)*.

The Caller's Box import (`runCoreDance`) tries it as a **retry**: when every reading of a dance
whose formation detail states a line of four facing up or down, and whose last figure is a swing,
has failed (with and without the whole-dance retries), it runs every reading once more under the
Stapler and keeps the result only if it compiles, or if it crashes, so that a crash is reported. Reading the facing from the formation detail
is the agent's call. Measured on rubric `f51c68cf` with the swing out of a line (§8.1) in
place: applied to every such dance instead of as a retry, it gained 4 dances and lost 29 that
compile from the improper start (Kindred Spirits among them); as a retry it gained the same 4 and
lost none. Each of the 4 (The Uphill Train, Footloose Contra, Pizza Shop, Lazy Sunday) ends with
a next-neighbour swing "face down" and opens with down the hall. From the improper start that
figure's gather walks the ones into the centre of the line, while the record's M1-W2-M2-W1 line,
which the Stapler starts from, has the ones on the ends.

---

### 10.11 Facing out of the ring — a ring figure with the couple faced

> **Status:** from Hudson's positions for Sure Shot (Caller's Box 14291 and 18967, 2026-12-05).
> After a partner California twirl the couples face out of their ring, and "Circle left 1/2 [with
> N0]" and "Balance ring [with N0]" are danced with the couple each now faces: couples B and C
> circle, couple A waits out at the top, and the pass through along (N0R) that follows brings
> everyone back to their original neighbours. The import keeps no `who` for a circle, so the rule
> reads the facing instead. Reading it from the facing, the figures it covers and making it a last
> resort are the agent's calls.

When a dance with a ring figure (`circle`, `balance_the_ring`, `star`) does not compile any other
way, `compile` runs it once more (`withFacedOutRings`) with such a figure danced one grouping over,
as a figure reaching for the couples one grouping away is (§10.3.0), when every dancer in each hands
four faces out of it (the top row of each band facing up and the bottom row facing down) and every
dancer in each hands four one grouping over, end couples coming back in included, faces in. The set
is handed back after it. Unlike a reach, it carries nothing after it into that grouping: each later
figure is read on its own, so a ring figure whose dancers still face out (a balance, or a full
circle, keeps their facing) is moved again, and one whose facing a circle left unknown stays in its
ring. Not read this way: a flagged figure, a figure in a Becket set (a twirl there leaves partners
facing across, not along the set), or a figure under the Ring of Power (§10.9); the retry runs on its
own, never with end crossing or the Ring of Power. It raises no warning. It is kept only if the
whole dance then compiles, and runs after the earlier end trades (§10.7) and the weave (§8.5.14),
before the neighbours-home reading (§10.12). All of this is the agent's call.

Facing is the evidence because many figures leave it unknown (§8.5.4). A California twirl danced
where facing is unknown, as after a ring figure, ends facing away from the ring (`taxonomy.md`
`california_twirl`), so Pass the Pie (16639), whose twirl follows a petronella, qualifies too.

**End couples crossing over** (built 2026-12-06 from Hudson's positions for Pass the Pie, filled
2026-12-05; reading it this way is the agent's call). Once a ring figure has been danced faced out
in the run (so never in a Becket set, never without this retry), an end couple that still faces
out of the set (the top row's couple facing up, the bottom row's down) when an unflagged top-level
`pass_through` is danced, and that the pass through left where it stood, has nobody to pass: the
two cross over, trading places, and face back in. In Pass the Pie, couple A at the top and couple F at the bottom, left
out by the faced-out circle and balances, cross over at "Pass through along (N0R)" and come back in
for the progression's "Pass through along (N1L)". *Measured 2026-12-06 against `rubric` at
`9485342e`, together with the twirl's facing from a ring: 5,072 to 5,073 of 5,865 compiled in scope, 1 gained (Pass
the Pie), none lost, no placement moved.* In a prototype that also carried
the next ring figures along, reading every faced-out ring figure this way instead of as a last
resort gained the same two dances and lost eleven that compile without it; reading every ring
figure after an unflagged California twirl this way as well lost nineteen.

*Measured 2026-12-06 against `rubric` at `0efe0360`: 5,055 to 5,057 of 5,862 compiled in scope, 2
gained (both versions of Sure Shot), none lost, no placement moved.*

### 10.12 Neighbours back home — a neighbour figure in the starting grouping

> **Status:** from Hudson's positions for Song in the Night (Caller's Box 2030, 2026-12-05). After
> "Shift right" and "Star left 3/4 [with N2]", the "N1 neighbor swing" is with the original
> neighbours: couple B, waiting out at the top, crosses over and swings couple A, and couple D, whom
> the star reached, swings its own neighbours. The import reads "N1 neighbor" as plain `neighbors`
> and keeps "[with N2]" on a star only as a note, so the fold dances the swing in the grouping the
> shift left it in. Making it a last resort, its limits and the end crossing are the agent's calls.

When a dance with a top-level figure naming `neighbors` does not compile any other way, `compile`
runs it once more (`withNeighboursHome`, together with the earlier end trades of §10.7, since a set
that comes home may have stranded a pair at an end before it) with such a figure danced back in the
grouping the dance started in when it is handed the set one grouping over (its end rows waiting
out, as a shift leaves it) before any progression has happened. Every couple comes back in. If the
figure refuses there, a couple that was waiting out at an end, partners side by side, crosses over
first, as a couple out at an end does to come back in: the top couple, then the bottom one, then
both. The set is not handed back: the figure carries nothing after it, and the next figure is read
from where it leaves the set. Not read this way: a flagged figure, a container (`figures_in_order`,
`meanwhile`, whose figures choose their own grouping), a figure that also names a distance set (it
reaches, §10.3.0), a figure after a progression, or a figure under the Ring of
Power (§10.9). Lints, the readings after the figure (§8.5.8) and the next figure's end trades read
the set the figure was danced from, crossed couple included. It raises no warning, is kept only if the whole dance
then compiles, and runs after every other last resort but the extra quarter turn (§8.5.6), the
shadows' grouping (§10.15) and those of §10.17.

Song in the Night now ends where Hudson's positions do, except that Rubric's change-over crosses
the couple waiting at the bottom over too (§10.3.2), where his grid leaves it on its side.

*Measured 2026-12-06 against `rubric` at `c1529562`: 5,057 to 5,066 of 5,862 compiled in scope, 9
gained (Song in the Night in the core set), none lost, no placement moved.*

### 10.13 Ending in the opening waves — judged against the waves the dance began in

> **Status:** from Hudson's note on Ad Vielle (Caller's Box 521, 2026-12-05): the dance starts in
> Becket and forms waves of four (PL, MR) at once, and it ends "Partner allemande left 1 & 1/2; form
> wave of four". At its end the dancers "are not in the row you expect for a standard becket, *but*
> you can look at the initial short waves that are formed in figure 1 and see that dancers have
> progressed one couple into a new short wave with the expected neighbors." Limiting it to a dance
> whose first and last figures both form short waves is the agent's call.

Forming a short wave from lines can move dancers between rows (§8.5.1), so a dance that opens by
forming waves and ends by forming them again comes back to its opening waves, progressed, not to
the start's lines. When such a dance does not match its expected end (`architecture.md` §3.4), and
no reading retry after a figure (§8.5.8) compiles it either, `compile` also takes the expected end
into waves with the dance's first figure and judges the dance against that, wave offsets settled as
for any end (`normalizeWaveOffsets`). The first figure is applied on its own, unflagged and outside
any fold, so no retry the compile is making (such as §10.12's, which re-bands a fold's shifted set)
and no second change-over reaches the oracle. The oracle is still computed from the start, never
from where the dance ended. It raises no warning. Reading every dance that opens by forming
waves this way, whatever it ends with, gained the same two dances and lost none; the limit to
dances that also end in a wave keeps to what the note describes.

*Measured 2026-12-06 against `rubric` at `57516b50`: 5,066 to 5,068 of 5,862
compiled in scope, 2 gained (Ad Vielle, in the core set, and Soul Reversal), none lost, no placement
moved.*

### 10.14 Next-role allemandes — a role turning with the next neighbours' dancer

> **Status:** user-ruled 2026-12-06. Hudson: "Those allemandes should be specifying next role1s and
> next role2s", with his figure-by-figure positions for Mary Cay's Reel (Caller's Box 10579), The
> Country of Marriage (5481) and Half Nelson (8039). On Half Nelson: "Half Nelson doesn't include a
> shift left or right for the non-allemanding dancers - they stay put - that's the key indicator
> that a couple isn't shifting out of the set", and its end couples do switch between 1s and 2s
> (decision card, 2026-12-06). The limits marked below are the agent's calls.

Caller's Box writes "N2 women allemande left 3/4" as `allemande` with `who: nextRole2s`: the robins
turn with the robin of the next neighbours, one grouping along the set. Until this section the
token was read as the plain role, pairing the robins within their own hands four.

- **Who is paired.** Whatever the turn, the allemande pairs the dancers the token names, told
  from their original places as the neighbour sets are (§10.3, `crossHandsFourRefusal`).
  `Allemande.amongNeighbours` holds how many groupings along the set they started apart: 1 for
  `next…`, -1 for `prev…`. The pairs of the turning role are looked for within the hands four,
  then one grouping over; a grouping holds them when every pair of the role there of different
  numbers started that many groupings apart in the direction of travel. Where neither does, the
  allemande is refused (`whoMismatch`) and a reading with the progression elsewhere is tried.
  Where no pair within the hands four can be told apart by number (two 2s together; Star Light
  stood so after its diagonal ladies chain until that chain began leaving the waiting-out mark
  with the place, `taxonomy.md` `chain`, and its allemande is now refused instead), it is danced
  there when the progressions have covered the distance *(Hudson, 2026-12-08: "you check based on who you know nextNeighbors should be, based
  on starting positions", replacing the agent's earlier limit to odd quarter turns; the
  number-less case is the agent's call)*.
- **Danced one grouping over.** The turning role turns as the set stands in the other band phase
  (`toggleBandPhase`), and only its dancers move. On an odd number of quarters each keeps her
  own row and takes only the column the turn gives her, unless the side column she would settle
  into from it is held by a dancer who is not turning, when she takes the row the turn crossed
  her into *(Hudson's Mary Cay positions keep each robin in her own row; the free-side test is
  the agent's call, as keeping the row always cost Waffle Two)*. As a part of a `meanwhile`
  beside a `shift` ("N2 men allemande left 3/4 || Women shift left"), each turner takes the
  row the turn crossed her into whatever stands beside it, since the shifting dancers step into
  the rows the turners leave *(agent's call from Hudson's note on The Country of Marriage, which
  reads it like Maid Marian's Fancy with the roles swapped; user-ratified 2026-12-09)*. A turner
  at an end with no one to turn with stays where she stood, so the shifters can step around her
  *(agent's call, 2026-12-09, the same dance)*. A half or whole turn lands
  where it turned *(agent's call: keeping the row crashed the "Boys from Urbana" dances)*. If
  the turn there refuses or two dancers would share a cell, it is refused rather than danced
  within the hands four, which would pair dancers the token does not name *(agent's call,
  2026-12-08)*. Unlike a figure reaching along the set (§10.3), it always hands the set back to
  its own phase, also under the Ring of Power (§10.9) *(agent's call; not measured separately)*.
- **Where it was danced decides what follows.** The fold reads whether the allemande was danced
  one grouping over off the set it is handed (`Allemande.dancesOver`), not from the count of
  progressions, also when it is a part of a `meanwhile` ("N2 allemande || men shift left"). A chain across or a hey straight after one danced over is danced there too
  (§10.3.0), on any turn. Its change-over re-bands the set once more, as a figure reaching along
  the set does (§10.3), only on a turn ending in a wave (an odd number of quarters), and the same
  limit holds for the stays-in change-over below *(agent's calls from review, 2026-12-08: applied
  to half and whole turns too, they lost Larry's Listening and crashed Zag and Snag)*. It has a
  short-wave reading (§8.5.8) only where the dancers it names are seen together within the hands
  four: danced over, the pairs that reading would take are not where the dancers turned, and
  where no pair can be told apart by number it may have been danced either way *(agent's
  calls)*. Only the size of the set still
  counts by arithmetic (`Allemande.reachesOver`: an odd distance left on an odd number of
  quarters), where a larger set than needed does no harm.
- **Counted from the start.** "Next" and "previous", like N2 and N3, count from the dancers'
  starting places, however many progressions came before *(Hudson, 2026-12-06: "N2/3/etc measure
  from starting positions, along with next/prev role1s and role2s")*.
- **The progression.** Such an allemande of an odd number of quarters is tried as the progression
  before the positional reading, and kept if the dance compiles; a dance with several progressions
  and one such allemande for each progresses on every one (`implementation.md` §10.1). *(Agent's
  call: an earlier build that tried it first for every role allemande with the next neighbours'
  lost ten dances.)* Dances that dance the allemande beside a shift ("N2 allemande || men shift
  left") now progress on that figure rather than on the first N2 mention before it.
- **Nobody waits out when the other role stays put.** A flagged next-role allemande of an odd
  number of quarters danced one grouping over, on its own, with no shift in the figure before it, changes over without sending
  anyone out: the couples it would newly mark waiting stay in, and a couple already out comes in
  as at any change-over
  (`OperationInvocation.applyHolding(staysIn:)`). The couple standing alone at each end, both its
  dancers in that end's two rows, turns around there instead: by the end of the dance it takes
  that end's number (`FigureFold.finished`). That is a Becket shape; in an improper set each row
  holds a whole couple, so no couple is found and numbers stand *(agent's call)*. In Hudson's Half Nelson positions B goes from 2s to 1s at the top and G
  from 1s to 2s at the bottom. Taking the number at the end of the dance rather than at the
  change-over is the agent's call: taken there, B's next-neighbour swing straight after found
  B "not next neighbours" and refused. A shift beside the allemande, as in Mary Cay's "Men shift
  left", is what sends a couple out, and there the change-over is unchanged.

The Country of Marriage did not compile then: after the men's centre-wave "N2 men allemande left
3/4 || Women shift left" the set landed elsewhere. It compiles since the turners beside a shift
cross rows (above, 2026-12-09).

*Measured 2026-12-06 against `rubric` at `a6852d26`: 5,073 to 5,078 of 5,865 compiled in scope,
5 gained (Half Nelson, in the core set; Chain of Fools; Joseph {Dream Dances version}; Kiss the
Groom; Infinity Continued), none lost. Eleven placements moved: ten dances with an "N2 role
allemande" beside or after a role allemande now progress on the N2 allemande (Maid Marian's
Fancy and David K's Reel among them, both in the core set), and Waffle Three moves from its N2
allemande to its final swing.*

*Measured 2026-12-06 against `rubric` at `7821c141`, once "next" was counted from the start: 5,078
to 5,075, 3 lost (Half Nelson, Joseph {Dream Dances version}, Kiss the Groom). Each is a Double
whose B1 "N2 women allemande" now pairs within the hands four, so its B2 partner swing finds
dancers who are not partners. No dance in the corpus now uses the "one allemande for each
progression" placement (**The progression**, above). Whether those records should name N3 there is Hudson's call.*

*Measured 2026-12-08 against `rubric` at `a06dd727`, once the allemande paired the dancers named
from their original places on every turn: 5,075 of 5,865 to 5,080 of 5,866 compiled in scope. 7
gained: Half Nelson (core) and Joseph {Dream Dances version} and Kiss the Groom, whose B1 robins
named stand one grouping over; Mary Loo's Reel, Larry's Listening, Embrace {contradb.com
version} and Wicked Brew. 2 lost: Riding the Waves {contradb.com version} (Hudson excludes
it), whose robins named stand in neither grouping, and Star Light, after its diagonal ladies
chain. 16 placements moved, most from the first N2 mention to the final swing, as the positional
reading now compiles: In the Firefly Light now progresses on its final swing, not the star its
positions show.*

### 10.15 The shadows' grouping kept — a figure naming shadows read one hands four along

> **Status:** from Hudson's notes on Another Slice of Pinewoods (Caller's Box 10263), Hidebehind
> Reel (10497) and Petro Swing (14062), 2026-12-09. "Like `neighbors`, `shadows` can mean either
> 'the shadow currently in this hands-four' or 'the shadow one offset away from my partner'."
> In Hidebehind Reel the ladies chain after the shadow allemande "should be with hands-four
> starting at row 1"; in Petro Swing, from the shadow swing to the end of figure 5, "there is a
> couple standing out at the top and bottom", and the second and third petronellas leave out row
> 0 and the last row; in Another Slice of Pinewoods, after the double slice, the pass through
> with the first shadows passes "someone other than the dancer they starred with". The two
> readings below, the figures they cover and making them a last resort are the agent's calls.

When a dance with a top-level figure naming shadows does not compile any other way, `compile`
runs it once more (`withShadowPhaseKept`, together with the earlier end trades of §10.7) with one
more reading after each such figure among the readings §8.5.8 retries from
(`shadowPhaseReadingAfter`):

- **A figure that dances its shadows one band phase over** (a `shadows` set among its dancer
  sets and no distance set, the shadows standing together only one phase over, or in both with
  the remembered shadows picking that one; see `taxonomy.md`, "Shadows") hands the set back
  afterwards, unless it keeps the shadows' phase (a roll away). Read instead, the set stays one
  band phase over after it (`Operation.handsBackShadowPhase`), so the figures after it are
  danced in the shadows' hands fours, with a couple standing out at each end, until a figure's
  own grouping moves the set on (a partner swing finds partners where they stand, §10.3). A
  figure that danced its shadows where it was handed the set has nothing to keep and no
  reading. The test is on the top-level figure: a container holding such a figure is read as a
  whole, and a pass through naming shadows inside one is not read.
- **An unflagged `pass_through` along or across the set naming shadows**, whose `who` is
  descriptive and which passes in the grouping it is handed, is read instead as danced one band phase over, and
  the set stays there. Caller's Box writes the first and second shadows as `S1` and `S2`, and
  the import keeps "[with shadow S2]" on a star only as a note, so after a star with the second
  shadows the pass through with the first ones is in the other phase.

The retry follows §8.5.8's: a refusal straight after the figure is re-run from the next figure
with the set in that reading, a refusal further on or a dance landing elsewhere from the figure
after each earlier figure with a reading, each kept only if the whole dance then compiles, with a
`shadowPhaseRetry` warning. It runs after every other last resort but those of §10.17. Tried among the ordinary
readings instead, it compiled three more dances but changed how eight that already compile get
there, three of them moving their assumed
progression.

*Measured 2026-12-09 against `rubric` at `d76b9dd4`: 5,156 to 5,167 of 6,012 compiled in scope, 11
gained (the three dances of the notes, Mad Slice, NEFFA Mind, Retrograde Motion, both versions of
Will Ye No Come Back, The Ultimate Reunion and both versions of The Birds are the Words), none
lost, no placement moved, and no compiling dance's warnings changed.*

### 10.16 A Triple dance's diagonal couples trade carries two progressions

A couples trade on the diagonal carries two progressions (user-ruled 2026-12-05 for a Double
dance; `implementation.md` §10.1). *(Agent's call, 2026-12-09, from Hudson's positioning-sheet
grids for Sail the Breakers, Caller's Box 14276: the diagonal right and left through and the
N3 swing.)* A `Triple` dance that flags nothing and has exactly one such figure takes it as
two of its progressions, and places the third as a multiple progression's last one is placed:
by the first mention of the fourth neighbours after it, or else the last hey marked "~" or the
last figure (`lastProgressionIndex`). It is the same reading as the Double one, tried at the
same point and kept only if the dance compiles.

### 10.17 Hudson's failing-core-sheet answers (2026-12-21)

From Hudson's answers on the Failing Core Dances positioning sheet and the Failures-sheet notes
of 2026-12-21, and his 1/2-numbers ruling of 2026-12-22. Measured on the Caller's Box corpus, none of the
readings below cost a dance that compiled without them.

- **Only 1/2 numbers off is a pass** *(user-ruled 2026-12-22, Hudson: "If all the lettered
  couples are in the right place I don't care what their numbers are. Their 1/2-ness is meant
  to be assistive to you in forming hands-four, not a validation rule"; from Happy Jew Queer,
  #18425. It replaces his earlier answers of the same day: a near miss, then only the two end
  rows)*. When every dancer stands where the oracle puts them and only 1/2 numbers differ,
  anywhere in the set, the dance compiles with no warning. Facing and waiting out are not
  compared, as the exact match does not compare them. Hudson adds that getting the numbers
  right is still better, "since the inaccuracies point to a gap in our compiler", so such a
  pass is a lead for compiler work, not a settled reading. Weaving Together (#10865) compiles
  this way. Happy Jew Queer and Three of a Kind (#13706) did until §10.2.5 gave their end
  couples the right numbers. The Caller's Box bridge tries every reading first
  with only an exact end accepted (`withExactEnds`), and again with this pass only when nothing
  passed and some end was refused for its numbers alone, so a reading
  that matches exactly keeps its progression placement *(agent's call: taking the first reading
  that passes this way moved the progression of about 30 dances that already compiled)*.
- **A two-place weave carries both progressions** *(Hudson's note on Weaving Together: "the
  double progression is carried on the fig 6 zig zag of 2 places")*. A flagged `zig_zag` of
  `places: 2` is two progressions, danced as two passes: the first sends the end rows out and
  the two dancers in each end row trade sides as they turn to weave back in; the second is
  danced on the shifted bands and brings them back in. A `Double` dance that flags nothing and
  has no diagonal couples trade (§10.16) reads its one such weave as both progressions. The
  Caller's Box import writes a two-leg pass list ("L;R to S1; R;L to partner") as `places: 2`
  (one ending at a partner since 2026-12-29; the note of a weave imported before is not read,
  user-ruled 2026-12-29). Outside a Becket set each pass is the one-place weave; in a Becket set a first pass
  handed the shifted bands (a couple already out at an end) is refused, since no worked example
  pins it. An unflagged two-place weave, one in a dance that progresses once, three places, two
  with an ender, and fewer than one stay deferred. The pass model, the end trade and
  the deferrals are the agent's calls.
- **Neighbours without their numbers** *(Hudson's note on Weaving Together: after two diagonal
  chains "dancers are directly across from their third neighbors, and this give and take should
  be accepted")*. In a hands four that is not two 1s and two 2s the numbers cannot say who is
  whose neighbour. As a last resort (`withNumberlessNeighbours`, with the earlier end trades too)
  a neighbour set there matches any opposite-role pair from different couples. The check that a
  distance-named figure's couples started that distance apart (`crossHandsFourRefusal`) always
  skips such a hands four. Making the first a last resort (always on, it lost three dances) and
  the second always on (as a last resort, it lost two) are the agent's calls.
- **Shadows are the first shadows, S1** *(Hudson's note on Happy Jew Queer: "The roll away is
  with shadow S1, not S2")*. As a last resort (`withFirstShadows`: alone, with the earlier end
  trades, and with neighbours told apart without numbers), a figure naming shadows where shadow
  pairs stand in both band phases is danced in the phase holding more first shadows (couples
  that started one grouping apart). A roll away with the shadows there rolls the lark and robin
  sharing each side column of a hands four, and the pair alone in an end row, when every such
  pair started one grouping apart (or, in an end hands four, where the shadow wraps round, are
  neighbours); it remembers those pairs as its shadows. Everywhere else both phases is still a
  guess and the remembered shadows still decide (the shadows rulings of 2026-11-22 and
  2026-11-23). The last-resort placement and the roll away pairing are the agent's calls, from
  his grids. Happy Jew Queer and Three of a Kind need it.
- **The Swingline Stapler in a Becket set** *(agent's call, from Hudson's note on The Dance
  Gypsy, #10371: "a dance that starts in a line of four can validly end in a line of four with
  next neighbours")*: §10.10.
- **Right hand high, left hand low** *(Hudson's grids for Quern of the Century, #9721, and his
  go-ahead of 2026-12-22 to build the ender)*. A hall figure ending `rightHandHigh` ("Man one
  right hand high and left hand low || Man two turn alone") lets the lark, and one ending
  `rightHandHighRole2` (CallersCompendium taxonomy v42, #3191: "Woman one …") the robin, in
  the middle of each line raise the hand: the two dancers either side of them trade places, the
  raiser stays in their slot, and the other dancer of that role, at an end, turns alone. The
  whole line ends facing the other way, as after `turnAlone`. The role is the
  ender's value alone, which the import picks from the record's line: the figure's note is not
  read, since notes must not affect compilation *(user-ruled 2026-12-22, as is the plain ender
  being the lark's)*. A line with both dancers of that role in the middle, or both at the ends, is refused. The number
  in the line ("Man **one**") is not read: the role alone picks the dancer in the middle, and
  Hudson's ruling above says the 1/2 numbers are an aid, not a check. Setting
  the number aside is the agent's call; the trade itself is Hudson's grid. Quern of
  the Century's figures 10 and 11 land on his grids.

Ups and Downs (#19710) compiles once its 2B1 "face down" reads "face up", which Hudson calls a
transcription error. As recorded it still refuses, since only Hudson marks a record inaccurate.

### 10.18 Neighbours counted after the opening progression

Rubric counts a numbered neighbour set from where the dancers start: N1 the neighbours they
start beside, N2 the next ones on, N0 the ones behind (*user-ruled 2026-12-02 and 2026-12-06*;
`taxonomy.md`, "The neighbor-distance sets"). Some records that open with their progression
count from there instead: N1 is the neighbours that progression brings, N0 the ones the dancers
started beside, N2 the ones after N1. Oil Cake (Caller's Box #6905) opens "Shift left" and
later has "N0 neighbor do-si-do" with the neighbours it started beside; Warren's Roadhouse Reel
(#14561) opens with a double slice that carries both its progressions and calls the neighbours
it brings N2, where Rubric counts them third. Bicycle's record (#16006) says so in its own
calling note: "Because of database conventions where if you start the A1 by circling with new
neighbors, they're marked N1, this dance looks weird. It still progresses normally." Hudson's
note on Time For a Change (#18672, 2026-12-05) names the habit: "This is the same issue as
Warrens Roadhouse, where Chris will annotate neighbors one lower than he ought to when the
progression is right at the start of the dance."

*(User-ruled 2026-12-22: add the reading "only for dances that open with their progression".)*
A dance read this way has every numbered neighbour one grouping further on than its name
counts from the start (`withNeighboursCountedAfterOpening`): `prevNeighbors` are the
neighbours the dance started beside (distance 0), `nextNeighbors` are two groupings from the
start, `thirdNeighbors` three and `fourthNeighbors` four, and an allemande of one role with the
next or previous neighbours' (§10.14) moves with them. Everything else about a reach is as it
was: the progressions already danced come off the distance, the parity of what is left picks
the band phase, the couples met must have started the shifted distance apart, and a dance that
names a distance set still gets the Ring of Power (§10.9), N0 included (it stands no grouping
from the start, and still a grouping back from where the opening progression left the
dancers). End crossing (§10.8) is, as before, only for a set a distance on. Plain `neighbors`
names no distance and is unchanged, which is also what the record means by its N1.

The rest is the agent's call:

- **Where it is tried.** `runCoreDance`, the bridge's run of a Caller's Box record, compiles
  the dance once more this way only when nothing compiled as written: after every reading, the
  Swingline Stapler (§10.10) and the run that accepts an end differing only in 1/2 numbers
  (§10.17). It then goes through all of those again with the neighbours counted so, and the
  result is kept only if it compiles (or crashes: a crash is reported, never hidden). The
  reading therefore displaces nothing that compiles as written and moves no placement.
- **Not for a stored dance.** `runStoredDance`, which the app's check (`verifyDance`) uses,
  never reads a dance this way, whatever its provenance: a stored dance is checked with the
  neighbour numbers it carries, so Oil Cake with its opening shift marked is still reported as
  a figure that does not fit. The rejected alternative was reading a stored dance so too: the
  check would then call a dance verified on numbers the record does not carry, and it has no
  way yet to say that it did. Whether the app should read a dance this way, and how it would
  say so, is open.
- **What "opens with its progression" means.** A reading is compiled this way only when its
  first danced figure carries that reading's progression (`opensWithItsProgression`): marked
  so by the record, or placed there by whichever reading is being tried. In the corpus that is
  the positional rule on an opening slide or slice and the diagonal trade reading on an opening
  double slice; any other reading that puts the progression on the first figure passes the
  same test. A reading that places the progression on any later figure is left as it failed.
- **It says so.** A run that compiles this way carries the warning
  `neighboursCountedAfterOpening` on its first figure (and so would one that crashed this way).
- **Built in the engine, not as an edit to the record.** No value in the taxonomy names "the
  neighbours the dance started beside, reached from after a progression", so rewriting each
  `who` could not say it. The rejected alternative read N0 as the neighbours in the hands four,
  which compiled the same dances only where the N0 figure moved nobody.

Measured against `main` at `b70e626c`: 5,367 to 5,379 compiled of 6,418 in scope, 12 gained and
none lost. The twelve: Oil Cake; Uncle Fred's Contra (#7301); Gateway to Julian #1 (#11408),
its alternate (#11409) and #4 (#11418); Nothing Burger (#19440); Doubling Back (#13799) and
Bicycle, both of which compile with a couple changed over at an end (`endCoupleChangedOver`, a
near miss); Warren's Roadhouse Reel; A Quarter More or Less (#14662); Terpsichore Celebrations
(#19555); and Time For a Change, which Hudson had marked an inaccurate record (2026-12-05).
Two dances that open with their progression still fail, and the reading is not what they lack:
Heart and Home (#19274) names no numbered neighbour, so the reading changes nothing in it, and
Reel Macho (#6115) counts N2 from the start, as Rubric does. With the test for an opening
progression taken off, the reading would also compile Lisa's Contra {variant} (#532), Star
Light (#2685) and 0.0238095238 or 1/42 (#12155), none of which opens with the progression it
compiled on.

## 11. Worked Example — 8 dancers at the standard start (2 h4, 4 couples ⇒ 4×5)

Matrix (decimal), empty rows not represented:
`[[10,0,0,0,9],[21,0,0,0,22],[34,0,0,0,33],[69,0,0,0,70]]`

**① Decimal**

```
       c0    c1    c2    c3    c4
 r0    10     0     0     0     9
 r1    21     0     0     0    22
 r2    34     0     0     0    33
 r3    69     0     0     0    70
```

**② Bitmask** (7-bit = 4 couple-id + 1 number + 2 role; `0000000` = empty)

```
        c0        c1        c2        c3        c4
 r0  0001010   0000000   0000000   0000000   0001001
 r1  0010101   0000000   0000000   0000000   0010110
 r2  0100010   0000000   0000000   0000000   0100001
 r3  1000101   0000000   0000000   0000000   1000110
```

**③ Role / Number / Identity** (`·` = empty; facing overlay from initial state: 1s ↓, 2s ↑)

```
        c0        c1    c2    c3      c4
 r0   R1-A ↓      ·     ·     ·     L1-A ↓
 r1   L2-B ↑      ·     ·     ·     R2-B ↑
 r2   R1-C ↓      ·     ·     ·     L1-C ↓
 r3   L2-D ↑      ·     ·     ·     R2-D ↑
```

Decode check (r3c0 = 69): `69 = 1000101` → couple-id `1000` = **D**, number bit `1` = **#2**,
role `01` = **Lark** ⇒ **L2-D**. ✓

Couple-id / decimal reference (9-bit, 6-couple set for §10 demonstrations):
A→8, B→16, C→32, D→64, E→128, F→256; add +4 for #2, +1 Lark, +2 Robin.

---

## 12. Open / Deferred Decisions

Resolved since this list was written, kept here as a pointer to where each landed:

- **Facing storage** — **decided:** carried on `DancerState` beside the position, outside the
  encoded cell value, so it is excluded from success comparison for free. `waitingOut` is held
  the same way and for the same reason. *(§6; `lib/src/domain/dancer.dart`)*
- **Across-facing normalization** — **decided:** implemented by the starting formations and the
  shared transforms as the figures that use it were defined. *(§8;
  `lib/src/domain/starting_formations.dart`, `lib/src/ops/transforms.dart`)*
- **Guiding design principle** — **decided:** stateless functional core; see `architecture.md`.
- **Operation taxonomy** — **defined**, and now the largest document in the set: see
  `taxonomy.md` for the figures, their params and their effects, and §10.1 here for the
  `progression` flag that marks the progressing figure. Individual figures remain deferred
  within it; the taxonomy marks each one.
- **Success-criteria taxonomy** — **defined:** a sealed `SuccessCriterion` hierarchy, with
  `ProgressionCriterion(count:)` covering single and double. *(`lib/src/engine/success_criterion.dart`)*

Still open:

- **The wave formation** — **geometry settled (§8.5) and three of its five figures built.**
  `form_short_waves`, `form_long_waves` and `form_a_long_wave` now implement it. §8.5 fixes the
  representation — the facing-relative offset for short waves, c0/c4 in place for side long
  waves, c2 role-scoped for a centre long wave, concrete alternating facing, automatic
  normalization on exit, and no stored wave flag. What remains is **worked examples** for the
  two figures still held (`pass_the_ocean` — held on its across-facing entry state, not on the
  wave model — and `rory_o_more`). Quarter turns are ruled: §8.5.6 lands one from facing, and
  §8.5.7 turns an `allemande` pair already holding hands in a wave from where it stands. Still
  unruled: a half or whole turn from a wave by a pair not holding that hand in a short wave
  (still settled first; a pair holding it stays in the wave, §8.5.15), and `do_si_do` /
  `shoulder_round` from one. *(§8.5)*
- **Non-duple formations** — triple, 3×3, 4×4, others: deferred. Their operations generally do
  **not** match duple results, so each needs its own set of definitions rather than a reuse of
  these. *(§2)*
- **Becket + reaching** — *the reach half is closed; a non-zero Becket reach is still untested.*
  Distance sets are absolute (taxonomy, "The distance sets are absolute"), so a figure naming one
  after a progression has less ground to cover. *March for Andrea* — the first worked example of a
  distance set from a Becket start — names `nextNeighbors` *after* its progression, so the gap
  closes to nothing, the figure is danced in place, and the dance sizes to the base two. It
  compiles.
  That example was also, for a while, read as a **placement** bug: the dance ran to completion but
  landed one line off, couple A finishing on the c0 line having started on c4. It was not an engine
  fault. The record's `roll_away` named `nextNeighbors` as **`who`** — actor context, which
  `RollAway` does not act on — leaving **`whom`** on its `partners` default, so the wrong pair
  traded and the two active couples came out mirrored. Corrected to `who: role1s, whom:
  nextNeighbors`, it lands on the oracle exactly. Worth recording because the failure was silent:
  a well-formed figure, a legal `who`, a dance that ran to the end.
  What is still genuinely untested is a Becket dance that names a distance set **before** its
  progression, where the effective distance is non-zero and the cross-hands-four reach actually
  runs. The suspicion that `travelDirection` read Becket travel from `position.col` — a *here*
  quantity — while the grouping arithmetic it is compared against is a *home* quantity was
  shown right on 2026-11-22: after a `circle` 3/4 a couple stands across the set, and the column
  sent one partner the wrong way (a unit test, not a corpus verdict). It now reads the line from the dancer's **number** (c4 = 1s
  line, c0 = 2s line, §10.2.2). *(§10.3.1)*
