# ContraCompiler — Operation Taxonomy (Figures)

> Companion to [`fundamentals.md`](fundamentals.md) (domain state-model) and
> [`architecture.md`](architecture.md) (execution model). Captures each operation
> ("figure") in the shared taxonomy. **The user defines each figure**; this doc records
> exactly what's decided, one figure at a time.

---

## Status

Building incrementally (**D11**), figure by figure. Preconditions per figure feed the error
taxonomy (**D12**). Scope: **duple** formations only (fundamentals §2).

---

## JSON invocation shape (recap — architecture §9)

```json
{"schemaVersion":1,"move":"<id>","params":{ },"progression":false}
```

`move` = the figure id / registry key · `params` = figure-specific · `progression` = shared
flag (when `true`, end-normalization per fundamentals §10.2 runs after the move).

---

## Per-figure definition template

Each figure below is captured with these fields:

- **`move`** — snake_case id / registry key (+ aliases)
- **summary** — one-line description
- **params** — each: name · type/enum · allowed values · default · meaning
- **preconditions** (D12) — input conditions that must hold, else `CompileError(kind)`
- **effect** — transform semantics: how positions / roles / numbers / facing change
- **normalization** — any post-effect facing-relative position normalization
- **facing** — facing each dancer is left with (concrete up/down/across, **flexible**, or unchanged)
- **h4 contribution** (D7) — default 0; param-dependent grid expansion if any
- **progression-eligible?** — may it carry `progression:true`, and any constraint

---

## Shared parameter vocabulary

Reusable params/enums accumulated across figures (filled in as figures are defined):

| Param | Type / values | Meaning |
|---|---|---|
| `beats` | int [0–16] | timing/duration; **carried by all figures**; no effect on end-state |
| `travel` | number [0.25–2.5], step 0.25 | v35 canonical rotation amount; 1 = once around = back to place |
| `direction` | move-specific enum | v35 canonical direction; its vocabulary depends on the move |
| `places` | int [1–10] | number of position-steps around a ring (effective = `places mod 4` for a 4-ring) |
| `who` | figure-specific value set | which dancer(s) the figure acts on — a role (`chain`: `role1s`/`role2s`) or a rich relationship set (`swing`: `partners`, `neighbors`, `ones`/`twos`, the distance sets, …) |
| `hand` | enum {`left`, `right`} | which hand is used (e.g. `chain` pull-by hand; `star` center hand); also sets rotation direction for `box_circulate` |
| `where` | enum {`across`, `along`, `rightDiagonal`, `leftDiagonal`, …} | v35 canonical travel axis/direction on pass, chain, pull-by, and related figures |
| `axis` | enum {`across`, `along`} | v35 canonical axis for `form_short_waves` |
| `endFacing` | move-specific enum | v35 canonical finishing facing; cardinal on `swing`/`gate`, dancer-relative on `courtesy_turn` |
| `fraction` | enum {`half`, `full`} | v35 canonical fraction for `poussette` and `figure_8` |
| `grip` | enum {`wrist_grip`, `hands_across`} | handhold style (e.g. `star`); no effect on end-state |
| `prefix` | enum {`none`, `balance`, `meltdown`} | optional lead-in to a figure (e.g. `swing`) |
| `face` | enum {`up`, `down`, `in`, `out`} | rubric's internal synonym for `swing.endFacing`; v34 `gate.face` is accepted as a legacy alias for `endFacing` |
| `where` on `swing` | enum {`center`, `sides`} | rubric-only finishing location; this move-specific use is distinct from the canonical direction key above |
| `shoulder` | enum {`left`, `right`} | which shoulder dancers pass (e.g. `do_si_do`); **right = clockwise, left = counter-clockwise** orbit |
| `circling` | number [0.25–2.5], step 0.25 | rubric's internal name for `do_si_do.travel` |
| `turn` | legacy v34 key | accepted as a compatibility alias for either v35 `travel` or `direction`, depending on the move |
| `dir` | legacy v34 key | accepted as a compatibility alias for v35 `where` or `axis`, depending on the move |
| `half` | legacy v34 key | accepted as a compatibility alias for v35 `fraction` |
| `amount` | legacy v34 key | accepted as a compatibility alias for `orbit.travel` |
| _(more added as figures are defined)_ | | |

### Spelling: this document's names vs what arrives on the wire

The upstream compendium's JSON is the **source of truth for the input schema**, and its canonical
spelling is **camelCase** — `rightDiagonal`, `nextNeighbors`, `endFacing`, `role1s`. Where this
document reads more naturally with a different name, the parser resolves both and normalizes to
the canonical one. There are three kinds of divergence, and it is worth keeping them apart:

| Kind | Examples | How the parser treats it |
|---|---|---|
| **Legacy value spelling** — the same value, spelled another way | `right_diagonal` → `rightDiagonal`, `larks` → `role1s`, `1s` → `ones`, `partner` → `partners`, `neighbor` → `neighbors` | both accepted on input |
| **Legacy v34 parameter key** | `turn` → `travel`/`direction`, `dir` → `where`/`axis`, `half` → `fraction`, `amount` → `travel`, `face` → `endFacing`, `form_long_waves.hand` → `whomHand` | v35 canonical key read first; legacy key accepted only when the canonical key is absent |
| **Rubric's internal name for an upstream param** | `circling` (`do_si_do.travel`), `face` (`swing.endFacing`) | canonical spelling read first; internal name accepted as a final synonym |
| **Rubric-only param** | `swing.where` (`center`/`sides`) | no upstream record carries it; hand-written fixtures may |

Two consequences worth stating plainly. The parser takes the **first key
present, canonical first**, so a record carrying both a v35 key and its v34
alias is resolved by precedence rather than insertion order. A canonical
`unspecified` still suppresses the legacy key: it says the current schema makes
no claim, not that an older spelling may override it. And a rubric-only param
cannot be relied on for import fidelity — `swing.where` is readable so a
hand-written fixture can set it, but an upstream record never exercises it.

The `unspecified` sentinel is handled once, centrally, rather than per figure:
its value is read as **no stated value**, while the authored canonical key
still wins precedence over legacy aliases. The exception is a param that admits
the sentinel but keeps a concrete default (since taxonomy v39, `circle.places`
and `star.places`; and `promenade.direction`, which the editor sets to the
sentinel when `where` moves off `across`): there a stated `unspecified` is
deferred, because omitting the value and stating that none was given mean
different things upstream.
`core_taxonomy_alignment_test.dart` fails if upstream adds another such param.

> Defaults are recorded per figure rather than here, because upstream's default and ours
> occasionally differ and the difference is only meaningful next to the figure it belongs to. The
> notable case is `chain.hand`, below.

### ⚠️ Move-specific keys — resolve them per move

The v35 names are more precise than v34, but `direction`, `endFacing`, and
`where` still have move-specific domains. Resolve them from the move's own
parameter kind rather than applying one global vocabulary.

| Key | On | Means | Domain |
|---|---|---|---|
| `direction` | `circle`, `zig_zag` | rotation/slide direction | move-specific left/right choice |
| `direction` | `orbit`, `poussette`, `facing_star`, `promenade` | spin direction | clockwise/counterclockwise |
| `endFacing` | `swing` | the finishing **facing** | cardinal — {`up`, `down`, `in`, `out`} |
| `endFacing` | `courtesy_turn` | the dancer you finish **facing** | a **dancer set**, not a cardinal |
| `endFacing` | `gate` | the finishing facing | cardinal, including `along` |
| `where` | pass/chain/pull-by figures | travel axis | across/along/diagonal as allowed by the move |
| `where` | `swing` | rubric-only finishing location | center/sides |

`endFacing` is the more dangerous of the two, because the two domains do not merely differ in
size, they are unrelated: a swing's is a compass direction and a courtesy turn's is a person.
There is no value that is valid for both, so a global rule would not silently mis-resolve — it
would fail outright — but it also means the key tells you nothing until you know the move.

The legacy/internal `face` synonym is subtler because its domains overlap.
`up`, `down`, `in`, and `out` are valid for both `swing` and `gate`, while
`along` distinguishes the gate domain. `swing` therefore reads canonical
`endFacing` before its internal `face` synonym; `gate` reads canonical
`endFacing` before legacy v34 `face`.

#### Legacy `turn` — three v35 destinations

Persisted v34 `turn` carried three meanings. The parser accepts it for
compatibility, but v35 records use the destination key below.

| v34 `turn` means | v35 key | Moves |
|---|---|---|
| **Rotation amount** (how far) | `travel` | `allemande`, `do_si_do`, `gate`, `mad_robin`, `shoulder_round`, `star_promenade`, `two_hand_turn` |
| **Spin direction** | `direction` | `facing_star`, `orbit`, `poussette`, `promenade` |
| **Direction/slide choice** | `direction` (`circle`) or `slide` (`zig_zag`) | `circle`, `zig_zag` |

Notes:

- Rubric's `circling` synonym is **`do_si_do`'s alone**; canonical input calls
  the amount `travel`.
- `mad_robin` and `gate` pair a `travel` amount with a separate `direction`.
  `orbit` likewise uses `direction` plus `travel`; v34 called those `turn` and
  `amount`.
- Where legacy `turn` represented a direction, it generally has **no net-position effect** for whole/half
  rotations (180° lands the same either way); it matters for quarters, which land in a wave for
  `do_si_do` and `allemande` and are deferred elsewhere.

---

## Error kinds (D12)

Precondition/error kinds accumulated as figures are defined:

| Kind | Raised when | Scope |
|---|---|---|
| `whoMismatch` | the stated `who` relation is not in position. Two cases: a `swing`'s relation isn't in swing position (e.g. a `sides` swing where the column-mate isn't the stated relation), **or** a distance dancer set names a grouping that isn't the one standing there — checked by home grouping, see "The neighbor-distance sets" | figure |
| `notAdjacent` | a trade figure requires the two interacting dancers to be **adjacent** — same row or same column — but they are diagonal, so neither can give the other a hand (e.g. `box_the_gnat`). This is about *where dancers stand*, not which way they face, which is why it survives the ruling below. **Renamed from `notFacing`**, which named the symptom rather than the cause and read as an exception to that ruling; the kind has never been serialized outside this repository | figure |
| `unresolvableDancerSet` | a `who` / pair selection cannot be resolved in the current arrangement (e.g. `turn_as_couples` where the pair isn't standing together; `down_the_hall` where the column pairs aren't complete) | figure |
| `unsupportedParam` | a parameter value is valid in the baseline but **deliberately not implemented** — the Held-table cases (e.g. quarter-turn `two_hand_turn`, a same-sense fractional `gate`, a whole-hands-four `down_the_hall` `moving: center`, the four held hall `ender`s) | figure |
| `unperformedProgression` | a dance claims a progression in its success criterion but flags **no figure** as performing it, so the progression could never happen. The **only dance-level** kind: it is owned by no single figure, so `CompileError.opIndex` and `.opName` are `null` (§10.1). Deliberately not inferred onto the last eligible figure — guessing which figure progresses is exactly the judgement the flag exists to record | dance |

> **⚠️ Ruled: facing is never fatal.** There was an `invalidFacing` kind here. There is no
> longer, and the removal is the point rather than a tidy-up: **no figure may refuse a dance
> over which way a dancer is facing.** Facing is the softest thing the matrix holds — many
> figures resolve it, several leave it deliberately undetermined (`Flexible`), and an imported
> record that omits an intermediate turn is still describing a dance that works on a real
> floor. A figure handed the wrong facing therefore **runs**, as though the dancers had turned
> to face the way it needs, and reports the **`facingPrecondition` warning** instead.
>
> The kind was deleted rather than left unreachable so that nothing in this table describes an
> outcome the compiler can no longer produce, and so that a later figure cannot quietly
> reintroduce a fatal facing check by reaching for a value that was still lying around.
> `test/ops/operation_framework_test.dart` asserts its absence.

**Warnings** (non-fatal; the compile continues):

| Kind | Raised when |
|---|---|
| `oneSidedHall` | a dance contains a `down_the_hall` without a corresponding `up_the_hall`, or vice versa. Non-fatal because the two need not be adjacent. Not raised when `facing: forwardThenBackward` completes the round trip within one figure. This is a **dance-level lint**, not a per-figure precondition — the first diagnostic in the taxonomy evaluated over the whole figure list rather than a single state transition. |
| `hallFacingConflict` | a hall figure is danced from a line of four that is already facing *against* the figure's travel facing, so the line turns around on the spot before travelling. The figure still runs and `facing` still wins; the warning reports the uncalled turn. **State-dependent**, so unlike `oneSidedHall` it is raised by the operation against the formation it is handed, and stamped with its index by the engine. |
| `facingPrecondition` | a figure is danced by dancers facing the wrong way for it (e.g. `pass_through dir:along` from dancers left facing across the set). The figure runs as though they had turned to it first; the warning reports the turn nobody called. Dancers whose facing is `Flexible` are skipped entirely — this figure is what resolves them, so there is nothing to report. **State-dependent**, raised by the operation and stamped by the engine. |
| `unstatedPairing` | a `form_short_waves` or `pass_the_ocean` whose record states no `sides` or `center` forms its wave with whoever is in position, and they are not the default pairing (`neighbors` sides, `role2s` centre). A stated pairing that does not hold is still `whoMismatch`. *(User-ruled 2026-11-23.)* **State-dependent**, raised by the operation and stamped by the engine. |
| `archFromLine` | `arch_and_dive` is called on a hands four standing as a **line of four** that cannot bend into a ring, because its dancers do not all face one way along the hall. Its unconditional row swap then moves the whole line to the band's other row, usually back along the set, instead of trading two facing couples. The figure still runs as ruled; the warning says the order of figures probably needs a look. A line that does face one way bends first and raises nothing (see `arch_and_dive`). **State-dependent**, raised by the operation and stamped by the engine. *(User-ruled, 2026-11-23; narrowed to lines that cannot bend by the 2026-11-24 ruling, agent's call.)* |
| `anchorMismatch` | a **descriptive anchor** contradicts the arrangement the figure produced — `form_long_waves` naming a `whom`/`hand` hold the wave it forms cannot offer. An anchor states a fact the figure does not need in order to run, so the figure runs unchanged and only the description is at fault. Anchors are still worth carrying: they **disambiguate** (a record naming the hold but not the pair has said everything needed) and they **corroborate** (a claim about the arrangement can be checked rather than trusted). **State-dependent**, raised by the operation and stamped by the engine. *(User-ruled.)* |
| `unrecognizedFormation` | a record declares a starting formation shape this compiler does not model (`"other"` is already in the corpus). Read as **Duple Improper** rather than refused: the shape vocabulary is owned upstream and grows, and the declared type does less work than its name suggests — it fixes the starting matrix and never tracks where the dancers stand (`architecture.md` §3.2), so a dance whose own opening figures establish its arrangement is fully determined regardless. **Raised at parse time**, not by any figure, and carried on the `Dance` so the compile it belongs to reports it — the first diagnostic that is not an observation about a formation at all. *(User-ruled.)* |
| `assumedProgression` | an **import bridge** (the Caller's Box) assumed which figure progresses, because the source has nowhere to say. Raised whenever the assumption is made, including when the dance compiles. *(User-ruled.)* |
| `neighboursCountedAfterOpening` | an **import bridge** (the Caller's Box) read a record that opens with its progression, and did not compile with its numbered neighbours counted from the starting places, with each numbered neighbour one grouping further on (`fundamentals.md` §10.18). Raised on the first figure of a run made this way *(the reading is user-ruled 2026-12-22; trying it last, only for an import, what counts as opening with the progression, and the warning itself are the agent's calls)*. |
| `heldProgressionUnfinished` | a progression was held because no couple stood whole at an end when its figure finished, and its change-over never ran: no later unflagged figure brought a couple to an end, or a later flagged figure overtook it (`fundamentals.md` §10.2.1). Raised by the engine after the last figure. *(User-ruled hold, 2026-11-23, in every formation; the warning is the agent's call.)* |
| `endEffectSwap` | two dancers standing alone at an end, who did not move in the figure before, traded places so that a figure which refused could be danced (the refusing figure, when it named one of them, or a later one), and the whole dance then compiled (`fundamentals.md` §10.7). The source never states the trade; the warning says the engine read one in. Raised by the engine at the figure the trade was made before. *(User-ruled retry, 2026-11-24; the warning is the agent's call.)* |
| `allemandeWaveRetry` | the dance was danced on from the short waves an allemande, a shoulder round or a hey can leave, rather than from the side lines it settles to, and then compiled: either the figure straight after it (or after a whole-turn allemande after it) refused, a figure further on refused, or the whole dance landed elsewhere than its expected end (`fundamentals.md` §8.5.8). The source never states the wave; the warning says the engine read one in. Raised by the engine at the figure after the one read (two after it, past a whole-turn allemande), whichever figure refused. The name is kept from when only an allemande was read. *(User-ruled retry, 2026-11-24, on refusals and on a dance that lands elsewhere; the warning is the agent's call.)* |
| `passThroughSettledRetry` | the dance was danced on from a `pass_through` along the set out of short waves read with every dancer settled on the side lines, rather than in short waves with the couple beyond, and then compiled: either the figure straight after it or one further on refused, or the whole dance landed elsewhere than its expected end (`fundamentals.md` §8.5.11). Raised by the engine at the figure after the pass through. *(The pass through landing in short waves is user-ruled, 2026-12-04; this retry and its warning are the agent's calls.)* |
| `spinOrbitRetry` | the dance was danced on with a centre `role1s` or `role2s` swing ended with the two of each pair in each other's place, rather than each dancer back in their own, and then compiled: either the figure straight after the swing or one further on refused, or the whole dance landed elsewhere than its expected end (the Spin Orbit Decoupler, `fundamentals.md` §8.5.9). Raised by the engine at the figure after the swing. *(User-ruled retry, 2026-12-03; the warning, and trying it on a dance that lands elsewhere as the short-wave retry does, are the agent's calls.)* |
| `shadowPhaseRetry` | the dance was danced on from the shadows' grouping a figure naming shadows can leave: the set kept one band phase over after a figure that danced its shadows there and handed the set back, or an unflagged `pass_through` along or across naming shadows danced one band phase over and left there, and then compiled: either the figure straight after it or one further on refused, or the whole dance landed elsewhere than its expected end (`fundamentals.md` §10.15). Raised by the engine at the figure after the one read, only in a last resort after every other retry but those of `fundamentals.md` §10.17. *(Agent's call, 2026-12-09, from Hudson's notes on Another Slice of Pinewoods, Hidebehind Reel and Petro Swing: "`shadows` can mean either 'the shadow currently in this hands-four' or 'the shadow one offset away from my partner'".)* |
| `extraQuarterWholeTurn` | a mixed pair's `allemande`, `shoulder_round` or `two_hand_turn` a quarter past a whole or half refused because it cannot land in a wave, straight after a turn of `role1s` or `role2s`, and the dance compiled when that turn was danced as the nearest whole turn (¼ and 1¼ round down, ¾ and 1¾ up): the role's turn is read as having left its dancers a quarter in (`fundamentals.md` §8.5.6). Raised by the engine at the rounded turn, as a last resort after every other retry but the shadows' grouping and the failing-core-sheet resorts (`fundamentals.md` §10.15, §10.17). *(Agent's call, 2026-12-08, from Hudson's Wave Turns sheet notes: "this is just Chris being over-literal about quarter turns".)* |
| `turnIntoCentre` | a dance that did not compile with its diagonal pairs' quarter or three-quarter `allemande` turning to the corners (`fundamentals.md` §8.5.6) compiled when every such allemande turned into the centre column instead, as it did before. Raised by the engine at the first such allemande, as the very last resort, after every other one. *(Agent's call, 2026-12-09: Snake in the Hey and Zoroastrian Contra state that theirs end "in center".)* |
| `endedColumnOffset` | the dance ended with every dancer in the row the oracle expects, with the expected number and in the row's expected order, but some up to one column to the side, for instance in a wave rather than on the side lines; it compiles, and this says it was a near miss rather than an exact match. Raised by the engine on the final comparison (`architecture.md` §3.5). *(User-ruled 2026-11-24, from Hudson's note on Chuck the Budgie; the warning is the agent's call.)* |
| `endCoupleChangedOver` | the dance ended as the oracle expects except that a couple waiting out alone at an end stands with its partners in each other's places, each with the number expected; that couple changes over while it waits, so it compiles, and this says it was a near miss: the Caller's Box import tries the next reading for an exact match. Raised by the engine on the final comparison (`architecture.md` §3.5). *(Hudson's failure-sheet note on Moments of Transition, 2026-12-08: "they're *out*, that's *fine*"; limiting it to a couple waiting out with the expected numbers, the near miss and the warning are the agent's calls.)* |

---

## The `who` vocabulary

`who` names the dancers a figure acts on. **Canonical spelling is plural, and roles are
numbered** — matching the form real dance records arrive in:

| Canonical | Means | Accepted aliases (parse boundary only) |
|---|---|---|
| `role1s` | the **Larks** | `larks`, `lark` |
| `role2s` | the **Robins** | `robins`, `robin` |
| `ones` | the **#1 couples** | `1s`, `one` |
| `twos` | the **#2 couples** | `2s`, `two` |
| `partners` | each dancer with their partner | `partner` |
| `neighbors` | each dancer with their current neighbor | `neighbor` |
| `shadows` | each dancer with their **shadow**: the opposite-role, same-number dancer in a neighbouring hands four — paired by who is standing together (see "Shadows") | `shadow` |
| `prevNeighbors` | the couple **one grouping back** against the direction of travel — a **cross-h4** reference (see "Interaction scope") | `prevNeighbor` |
| `nextNeighbors` | the couple **one grouping on** in the direction of travel — a **cross-h4** reference (see "Interaction scope") | `nextNeighbor` |
| `thirdNeighbors` | the couple **two groupings on** — a **cross-h4** reference (see "Interaction scope") | `thirdNeighbor` |
| `fourthNeighbors` | the couple **three groupings on** — a **cross-h4** reference (see "Interaction scope") | `fourthNeighbor` |
| `everyone` | all four dancers of the grouping | `all` |

> **`ones`/`twos` are couple numbers; `role1s`/`role2s` are roles.** Two different concepts with
> uncomfortably similar spellings — `ones` is the couple that started the hands four as the #1
> couple, while `role1s` is every Lark regardless of number. The taxonomy already uses `ones`
> and `twos`, and they stay.

Taxonomy v40's roles among the previous and next neighbours (`prevRole1s`, `nextRole1s`,
`prevRole2s`, `nextRole2s`) are read at the same boundary as the plain role, `role1s` or
`role2s`, in a figure's own `who` only; in any other slot they are deferred, since the
import writes them only in `who` and reading them as a plain role elsewhere would drop the
neighbour they name. An open chain whose first allemande names one is still an open chain. The Caller's Box import writes `N2 Men allemande left` as `nextRole1s` where it used
to write `role1s` with the note "with N2" (when the two of that role do the figure together;
a turn alone keeps the note); a `nextRole…` token still marks the progression the
way that note did (`nextNeighborsProgressionIndex`). An `allemande` alone reads the neighbours
the token names, told from their original places (fundamentals §10.14): within the hands four
or one grouping over, wherever they stand, and refused where neither holds them; for every other figure, checking that the pair
really are each other's next neighbours' larks or robins is not built. *(Agent's call, 2026-12-01, keeping
what those dances compiled to before the token.)*

Aliases are resolved **at the JSON parse boundary**, so the pure core only ever sees canonical
tokens. `secondShadows` and the corner sets (`firstCorners`, `secondCorners`) are not yet
specified — see the deferred items.

## Interaction scope (within-h4 vs. cross-h4)

By default, a figure is processed **entirely within each complete hands four**: it never
reaches another group, and any couple **waiting out** at the top/bottom of the set is simply
not involved (e.g. `circle`). The exceptions are a swing naming a distance set (`swing`) and a
circle ½ after a figure other than a progression sent the couple out, which it mirrors by
trading sides (`fundamentals.md` §10.7.1).

A figure reaches **outside its hands four** only when it:

1. **progresses** — carries the progression flag / moves couples on to new neighbors (§10 of
   `fundamentals.md`),
2. **interacts with future/past neighbors or shadows** — couples in adjacent groups met as the
   dance progresses (a *shadow* is your partner's counterpart in an adjacent hands four; see
   "Shadows"), or
3. **acts along a diagonal** — reaches into an adjacent grouping (e.g. `chain`
   `leftDiagonal` / `rightDiagonal`).

Only these **cross-h4** figures involve **waiting-out couples** (treated as single-couple
groupings — see `chain`), and only they can carry a non-zero **h4 contribution** (D7).
Within-h4 figures always contribute 0.

### The neighbor-distance sets (`nextNeighbors` and friends) — **ruled**

The distance sets are the one `who` family that names dancers the current hands four does not
contain. They resolve like this:

**Resolution.** A dancer's next neighbors are the **opposite-number couple in the grouping one
place on in their direction of travel** — in Duple Improper the 1s look one grouping down the
hall and the 2s one grouping up; in Becket it is the line their number names that sets the way. `thirdNeighbors` is two groupings on, `fourthNeighbors` three, and `prevNeighbors`
one grouping *back*. Direction of travel is §10.3.1's: Duple Improper couples share a row and
travel by **number**, Becket couples share a column and travel by **line** (the line their number
names, not the column they happen to stand in). The same grouping-based shape
`chain` uses, though a diagonal `chain` pairs by line rather than by number
(user-ruled 2026-11-23).

### ⭐ The distance sets are **absolute**, and only `neighbors` is relative — **ruled**

A distance label names **the same couple for the whole dance**. `nextNeighbors` is fixed at the
start of the figure list and does not re-anchor as the set advances: the couple you called your
next neighbors before the progression is *still that couple* after it. What a progression
changes is not who they are but **how far away they are** — each one closes the gap by one
grouping.

So the distance a figure actually has to travel is

> **effective distance = *d* − (progressions already performed)**

and a set whose effective distance has fallen to **0** is not a reach at all: the progression
already delivered the dancer to them, so the figure is danced **in place**, with no phase shift
and no cross-hands-four check.

**`neighbors` is the single exception.** It always means whoever is in the current hands four,
which is why it needs no arithmetic — it carries no distance to subtract from.

*The worked example.* **Airpants** (`test/golden/airpants.json`) closes with

```
circle left 3  →  pass through along  (progression)  →  do si do nextNeighbors
```

and the record means "do si do with the couple you just progressed to". Under the absolute
reading its effective distance is `1 − 1 = 0`, the figure is danced with the couple already
standing there, and the dance lands. Under a *relative* reading — reach measured from wherever
the set happens to be standing — the same figure goes looking one grouping **past** the couple
it means, demands a third hands four to reach into, and is refused. Both readings agree on
every dance that never progresses before it reaches, which is why the corpus tolerated the
wrong one for as long as it did: *Sleepless*, *Becky's* and *Jet Lag* all do their reaching in
A1, before anything has progressed.

*Consequences worth stating.* Sizing is affected: `requiredHandsFour` measures each figure's
reach against the progressions that run **before it**, so a dance that progresses and only then
names its next neighbors needs no extra room at all (Airpants: 2 hands four, not 3). The
effective distance also picks the phase. But the `whoMismatch` check asks whether the couples
met **started the named distance apart**, counted from their original places *(user-ruled
2026-12-02: N2, N3 and N4 are always indexed from dancers' original places)*: an N3 figure
after one progression travels one grouping, to the couple that started two away, and a couple
that started one away is refused there. *The Round Trip* (The Caller's Box 39) is the worked
example: its N3 shoulder round after the progressing slide is danced one grouping on. Checking
against the effective distance instead refused it and 17 other dances, and lost none when
changed (measured against `rubric` at `3a64ef83`). A figure whose effective distance is 0 is
still not checked: checking it too lost 83 dances, nearly all where the import had assumed the
progression's place *(agent's call)*.

*One reading counts differently.* A Caller's Box record that opens with its progression and
did not compile as written is read once more with every numbered neighbour one grouping further
on, as a record that numbers its neighbours from the ones that progression brings means them
(`withNeighboursCountedAfterOpening`, `fundamentals.md` §10.18; *user-ruled 2026-12-22*). There
`prevNeighbors` are the neighbours the dance started beside and `nextNeighbors` are two
groupings from the start. Nothing else in this section changes under it, and a stored dance is
never read so.

**Reaching one grouping on is danced in the other band phase.** Rather than resolving pairs
across bands, the engine moves the band grid to its other phase and runs the figure there. The
grid has two phases — aligned to row 0 (`(0,1)`, `(2,3)`, …, nobody out) or shifted one row
(`(1,2)`, …, with the end rows stranded) — and standing with your next neighbors *is* the
shifted phase. Every band-scoped resolver inside the figure then pairs the right dancers
knowing nothing about any of this.

**The hands fours follow the dancers** *(user-ruled 2026-11-24)*. A figure whose only named
set is `partners` (stated, or the parser's default when the record names no one) is tried in the
phase the set is in; if it is refused because the partners are not the ones standing together
there (`whoMismatch`), it is danced in the other phase, and the set **keeps** that phase for the
figures after it. The grouping is found from where the dancers stand: nobody is moved to make a
pair *(Hudson: "I don't want people 'warping' around")*. A figure naming no one (a right and
left through, a petronella) is danced in whatever phase the set is in.

The rest are the agent's calls. When neither phase works, or the other phase has no hands four,
the refusal from the phase the set was in is reported, and only a `whoMismatch` is retried. A
figure that names partners and another set is not retried, since the other set would be read
in a grouping nobody chose for it. `neighbors` is not retried: it is read from couple numbers,
so one phase over it would accept the next neighbours in their place, and allowing it gained no
dance on the Caller's Box corpus. Shadows and the distance sets keep their own rules below and
hand their phase back, except a `roll_away` with the shadows (see `roll_away`); this narrows the
ruling, and keeping a shadow figure's phase whenever the shadows finish side by side was
measured and lost five dances (re-measured 2026-12-04 in two other forms, both with losses;
see `roll_away`). When shadows stand together
in both phases the figure is still refused (the 2026-11-22 ruling), although preferring the
current phase would compile two more dances. Inside a `meanwhile`, each part is retried on its
own, so parts can finish in different phases; how often that happens has not been measured.

**A chain after an N2 figure chains with N2** *(user-ruled 2026-11-24, note on Heather's Hop
Redux, Caller's Box #10172: after "N2 neighbor allemande left 1½" and "Ladies chain to
partner", "R1-A and R2-D should be the ones who swap in the chain")*. The robins chain with the
couple they have just turned with, not across the grouping the set was handed back in, so an
`across` chain straight after a figure that reaches an odd distance along the set (N2, N4) is
danced in that grouping too,
and the set is handed back after it, as reaching always does. Each `across` chain straight
after that one follows as well (Heather's Hop chains to partner and back to N2). The rest are
the agent's calls. Only an unflagged `across` chain follows (or a hey, below), only straight
after the reach or after a chain or hey that followed, and only in the fold, so a chain inside a container does not.
The reach is read from the figure's distance sets, so a chain does not follow a shadows figure,
nor a container whose widest reach is even; and it does not follow when a held progression
finished on the reaching figure and changed the set's phase.
Alternatives measured on the Caller's Box corpus against `bf4b4c06` and rejected: keeping
every figure after a reach in the reached grouping lost 163 compiled dances; letting every
figure that names only a role set follow lost 6; picking the phase where every robin stands
on her lark's right lost 53, because a roll away leaves couples the other way round before a
chain. The import does not carry a chain's "to partner" or "to neighbor N2", and both phases
satisfy "to partner" here, so it would not have decided it.

**A hey after an N2 figure follows it too** *(agent's call, 2026-11-24)*. An unflagged `hey`
across (a diagonal one dances as a trade and does not follow, agent's call, 2026-12-05)
straight after a figure reaching an odd distance is danced in the grouping that figure reached,
under the same limits as the chain, and a hey or `across` chain straight after that one follows
as well. It follows only when its first pass names a role set or `partners` and its second
pass one of those or a distance set lying an odd distance away after the progressions so far
(N0, N2), which names the grouping the hey is danced in and is matched there as plain neighbours.
`neighbors`, or a distance set an even distance away (N3), would accept the N2 couple in place of
the couple it names, and a first pass naming a distance set or `shadows` picks its own phase. A followed hey is linted (the `anchorMismatch` check of its second pass) in the grouping
it is danced in.
Hudson's notes on Haven't We Met Before? (Caller's Box #10129, "After a balance and swing with
N0 … the first half hey") and Hey-ja Vu (#10136, "N2 neighbor swing" then "Hey 1/2") put the
hey with the couple just swung; danced in the handed-back grouping, both were refused because
two larks stood on one line. Against `db0f6537` it took 4,090 of 5,257 to 4,092 of 5,254
compiled in scope and the core set from 532 to 533, losing none. Both dances now run past the
hey and stop later: they need the progression placed at a half hey, which this does not do.

**Which phase: parity of the distance.** A figure naming a distance-*d* set is danced *d*
places from the phase it was handed, and **hands that phase back** (except under the Ring of
Power retry, `fundamentals.md` §10.9, where the set stays in the ring it reached until a pass
through along the set, and a reach whose couples do not stand together in the phase its parity
names, but do in the other phase, is danced there). The grid has exactly
two phases, so only `d.isOdd` survives: odd distances dance in the other phase, even distances
dance in the one they were given. Reaching is **transient** — you step out along the set to
meet them and you step back. The *d* here is the **effective** distance above, so a figure
whose reach has been spent by an earlier progression shifts no phase.

*Why parity, and not history.* An earlier rule toggled the phase and kept the toggle whenever
the transform had moved somebody. It works for a single reaching figure and cannot **retrace**.
*Sleepless at Pinewoods* (`test/golden/sleepless_at_pinewoods.json`) is the worked example that
settled it: its A1 is a grand right and left out to the fourth neighbors and back in, and the
figure at the far end is a *whole-turn* allemande, which moves nobody. Under the history rule
that figure's step out was undone, so the return leg walked onward instead of back. Under
parity the whole trace lands, and after the second `nextNeighbors` pull-by the formation is
byte-identical to the state after the first figure — everyone back beside their original
neighbor, ready for the A2 balance and swing.

| op | who | *d* | phase | A's row |
| --- | --- | --- | --- | --- |
| 0 | `neighbors` | 0 | 0 | r0 → r1 (pulls by B) |
| 1 | `nextNeighbors` | 1 | 1 | r1 → r2 (D) |
| 2 | `thirdNeighbors` | 2 | 0 | r2 → r3 (F) |
| 3 | `fourthNeighbors` | 3 | 1 | r3 (allemande H, whole turn, nobody moves) |
| 4 | `thirdNeighbors` | 2 | 0 | r3 → r2 (F) |
| 5 | `nextNeighbors` | 1 | 1 | r2 → r1 (D) |
| 6 | `swing neighbors` | 0 | 0 | r1, beside B |

**Reach does not stack.** Because reaching is transient, a figure list's required hands four
takes the **maximum** reach across its figures, not the sum. Sleepless needs five — the base
two plus the three the fourth neighbors reach — not the eleven a summing rule asked for.

**Precondition: they must be the couples they are named as.** A figure is only danced when the
couples the reaching phase stands together are genuinely that distance apart. This is checked
against each couple's **home grouping**, which is fixed by its letter: every starting formation
lays couple `2k` and couple `2k+1` out as hands four `k`, so home grouping is `coupleIndex ~/ 2`
and needs no stored state. If the arithmetic does not hold — asking for the next neighbors
straight off a Duple Improper start, say, where reaching stands B beside C — the figure is **refused**
(`whoMismatch`) rather than danced with whoever is to hand.

*Home, not here.* The check deliberately measures from where a couple **started**, not from
where it is standing. An earlier version read the grouping off the formation and had to be
abandoned: travel invalidates it, because half way through a grand right and left the third
neighbors stand *one* grouping apart, not two — the set has strung out along the hall and the
couples run off the ends have become their own single-couple groupings. A home grouping does
not move, so the same arithmetic holds at every point in a figure list, including on the way
back. There is no positional substitute: at Sleepless op 5 the set is, in the reaching phase,
indistinguishable from a set standing at home, and only identity separates them.

A set with fewer groupings than the distance reaches is refused too
(`unresolvableDancerSet`): there is nowhere to reach, and reaching would leave no active hands
four at all, turning the figure into a silent no-op. And a figure naming **two different**
distances is refused (`unresolvableDancerSet`): reaching puts the set into one phase, which can
satisfy one distance, so honouring both would mean dancing the figure in two places at once.

**The ends look after themselves.** The couples who travel off the end of the set are left
beside another couple of their **own** number — two 2s at the top, two 1s at the bottom, which
never happens in a set standing at home. Every neighbor-ish `who` requires a #1 with a #2, so
those bands simply produce no pairs and nobody moves. No special-casing is needed, and because
the reach is handed back they are not left marked out either.

**A progression flag advances the set a second time.** Stepping out along the set to dance with
a couple further along *is* movement along the set, and a progression flag on top of that names
more — so a flagged reaching figure finishes one phase past where an ordinary one would. The
couples at the ends collect their end numbers from the normalization and then step straight
back in beside whoever has arrived next to them. `slide_along_set` (and `slice`, which dances it,
and a diagonal `right_left_through`) is the **exception** — the
slide *is* the progression, so flagging it names displacement the figure has already made
rather than asking for more, and it advances once. That difference is
carried by `Operation.isItsOwnProgression` rather than by naming the slide, so a future figure
that is likewise its own progression inherits it.

**h4 contribution** is the distance reached: `+1` for `nextNeighbors` and `prevNeighbors`,
`+2` for `thirdNeighbors`, `+3` for `fourthNeighbors` — exactly as a diagonal `chain`.
Contributions across a figure list are taken as a **maximum**, not a sum, because reaching is
transient.

**Every distance is now enabled**, each with a worked example on record. The forward sets come
from *Sleepless at Pinewoods*; `prevNeighbors` comes from *Becky's Brouhaha* and *Jet Lag*.

*Reaching backward needs no travel first — reaching forward does.* This asymmetry falls out of
the geometry rather than being arranged. The reaching phase bands `(1,2)`, `(3,4)`, …, which
pairs a 2s couple with the couple one row **below** it — and a 2s couple travels *up*, so the
couple below is always the one it has just left. Your previous neighbors are therefore in
position from a standing start, while your next neighbors are not: the set has to open up
first, which is why *Sleepless* leads with a pull by and the fixture in
`test/ops/next_neighbors_test.dart` is reached by a `pass_through`.

Both `prevNeighbors` dances reach it the same way and it is worth recording, because it is not
obvious that anything has happened: **balance & box the gnat with the neighbors, then pull by**.
The box the gnat swaps the pair and turns them to face each other; the pull by swaps them back
and lets them keep walking. Everyone finishes in their own row facing *the way they came*, so
the couple behind is standing in front of them — and the couples at the two ends of the set have
nobody behind them at all and fall outside every band in the reaching phase. Most figures leave
them standing out; a `swing` naming a distance set has them swing each other in place (see
`swing`, "a couple waiting out on a distance swing", user-ruled 2026-11-24).

The sign is load-bearing, not decorative. Reaching stands the same two couples together
whichever direction is named, so only the sign distinguishes the meeting the choreographer wrote
from a mistake — naming `nextNeighbors` in either of those dances is refused, and naming
`prevNeighbors` against the *Sleepless* fixture is refused too.

### Shadows (`shadows`) — **ruled**

*(User-ruled 2026-11-22.)* Your shadow is the dancer of the **opposite role and the same couple
number in a neighbouring hands four**: your partner's counterpart one grouping up or down the
set. Shadows are like the previous and next neighbors, except that you offset from your partner
rather than from your neighbor. Two further rules come with it:

- **Numbers are read as they stand**, so they toggle at the top and bottom of the set (§10.3 of
  `fundamentals.md`).
- **At an end, the shadow is the couple out there, or wraps to the neighbor.** In the user's
  words: "If there's a couple out at the top, then that's your shadow. If there's no one out at
  the top, then it wraps around to your neighbor." A couple waiting out has taken its end number,
  so it shares a number with the couple beside it and the same-number test already finds it.
  With nobody out at an end, the dancers of that end hands four count their neighbors as their
  shadows too.

**Pairing.** *(User-ruled.)* A figure naming `shadows` pairs whoever is standing next to you, and
is refused if there is no choice or more than one. It does not reach a fixed distance. (This is
how `swing` already treats every set.)

**After the figure.** The phase the figure was handed is handed back, as a reach hands it back,
except after a `roll_away` with the shadows, which leaves the set grouped with the couples it
made (see `roll_away`; Hudson's note on Roadkill, the scope the agent's call). A dance that
compiles no other way is also tried with the set kept in the shadows' grouping after such a
figure, as a last resort (`fundamentals.md` §10.15).

**Your shadow is the same dancer all dance.** *(User-ruled 2026-11-23: once a dance names a
shadow, it is the same dancer for the whole dance, every time through and across progressions;
pair by that identity, and don't refuse when both band phases fit.)* The first figure naming
`shadows` that each dancer dances, or a diagonal `chain` from beside a neighbour (user-ruled
2026-11-24; see `chain`), remembers who they danced with (`DancerState.shadow`, kept
through every later figure, container and progression, and never replaced; exceptions below). When a later figure finds
shadow pairs in both band phases, it is danced in the phase whose hands fours keep every
remembered pair together, as long as at least one such pair stands in them. If that does not
pick exactly one phase (nobody has a shadow yet, or both phases or neither keep them), the figure
is refused as before. *(Agent's calls, not ratified:*
- *When one phase alone has shadow pairs, it is danced in that phase whatever the remembered
  shadows say; they only steer who pairs with whom inside it (next bullet). A dancer paired with
  someone other than their remembered shadow keeps the remembered one, so the memory can be
  one-sided. Refusing on a disagreement instead is untried.*
- *Whatever picked the phase (including a distance set named in the same figure), a figure that
  picks its own pairs (every shadow figure but `swing` and `promenade`, which pair whoever stands
  beside them in a side column) pairs two dancers of a hands four who remember **each other**,
  and still match, first; then the rest first match first, by couple number or, at an end with
  nobody out, by the wrap to the neighbour (2026-11-24). Since 2026-12-03 the rest pair as many
  dancers as can be paired, and among those pairings the one with the most pairs by couple number
  rather than by the wrap, ties first match first: the couple that has just come back in at an end
  shares a band with the set's last hands four there, and first match alone let the two dancers
  of that hands four take each other by the wrap at the bottom, where they are listed first, and
  leave the couple unpaired, while at the top the couple is listed first and paired (In Cahoots).
  Preferring by-number pairs outright was rejected: in an end band holding two 2s of different
  couples beside a couple of 1s it pairs the 2s and leaves the couple idle. The principle is the user's ruling
  above; how it is applied is the agent's. Before this, the first match could take one of a
  remembered pair: in Lauren's Lagniappe, at the top after the diagonal chain, the shadow
  allemande paired the lark beside the robin who went nowhere with the robin who had just
  chained to someone else. Only a mutual memory counts; trusting either dancer's memory alone was
  rejected, since a one-sided memory is not a pair that danced together. Further calls on
  remembered pairs follow the next paragraph.)*

**Keeping a remembered pair must not strand anyone.** *(User-ruled 2026-11-24.)* Where a remembered
pair stand beside each other at an end with nobody out and the couple across the set from them are
partners, and so not shadows, keeping the pair would leave that couple standing idle while the
figure succeeds, and pairing everyone would break the pair up. Neither: the figure is refused
(`unresolvableDancerSet`). *(Agent's calls, not ratified:*
- *The test is whether the remembered pairs, paired first, leave dancers unpaired who could all
  have been paired by some pairing (`shadowMemoryStrandsDancers`, which compares against the
  largest pairing, so the answer does not depend on which way round the dancers stand). It is
  only asked where a remembered pair stand beside each other, as in the case ruled on. A
  remembered pair across the set from each other with a couple beside them pairs as before (it
  gives way to the pairing made without memory where that pairs more dancers, and is kept
  otherwise; that pairing was first match until 2026-12-03 and is now the largest, by number
  first, so the pair gives way in more bands): at
  the bottom of the set that couple is often the one waiting out, brought into the band only by
  the phase the figure is danced in, and refusing there cost Chaos Pie, Train Delay and Salute to
  Denice Reese, which compile.*
- *Only a figure that asks for shadow pairs is refused (`watchShadowStrands`, around its
  preconditions and its transform, whichever of its slots names shadows, and whether its phase
  came from the shadows rule or from a distance set). A figure that only reads positions, like
  `turn_alone`, `balance` or `square_through` (which looks at its `who` pairs only to choose its
  first axis), pairs nobody and is not. `swing` and `promenade` pair by side column instead, and in the case ruled on the partners' column is not a shadow pair,
  so they refuse it themselves.)*

*(Further agent's calls on remembered pairs, not ratified:*
- *"Remembered" is the pairs danced by a figure routed through the shadows rule. A figure that
  also names a distance set takes its phase from the distance and remembers nothing. At an end
  where the shadow wraps to the neighbour, a dancer can match both the dancer beside them and
  one across the set; each figure remembers the pair it danced: `swing` and `promenade`, which
  pair by side column, the pair side by side; the others, which pair mutual memories first and
  then the rest as above (the largest pairing, by number first, ties first match first), that
  pair (2026-11-24; the rest's rule 2026-12-03).*
- *At an end with nobody out, the neighbours who count as shadows there are remembered as each
  other's shadows for the rest of the dance. A wrong memory can only make a later figure refuse,
  never pick a wrong phase, because a phase must keep every remembered pair together.*
- *Pairs only count where both dancers are in a hands four, not waiting out.)*

**A distance set in the same figure.** A figure can name both, like a square through with the
shadows and then the next neighbors. *(User-ruled.)* Where you meet your shadows depends on the
progression, so there is no rule tying the two sets together to refuse on. *(Agent's call,
following from that.)* The distance set picks the band phase as it always does, the shadows
pairing rule above is not applied, and the figure's own `who` checks still are. Inside the phase
the distance picks, remembered shadows still pair first, and a pairing they would leave stranded
is still refused (see "Shadows").

Worked example (`test/ops/shadows_test.dart`). B and D (both 2s) stand beside each other across
the settled boundary, and so do C and E (both 1s). The middle settled band holds no shadow pair,
so only the shifted phase has one in every hands four: an allemande with the shadows is danced
there, and the end couples A and F sit it out.

```
L1-A . . . R1-A      bands as handed: (0,1) A+B, (2,3) D+C, (4,5) E+F — none in the middle
L2-B . . . R2-B      shifted phase:   (1,2) B+D and (3,4) C+E — every band a shadow pair
R2-D . . . L2-D
R1-C . . . L1-C
L1-E . . . R1-E
L2-F . . . R2-F
```

*Agent's calls, not ratified:*

- **What "a choice" is.** The choices are the two band phases: the one the figure was handed and
  the other one. The figure is danced in the phase where **every** hands four holds a shadow pair,
  and the phase it was handed is given back afterwards, as a distance set's reach is, except
  after a `roll_away` with the shadows, which keeps it (see `roll_away`). Neither
  phase is `whoMismatch`; both is `unresolvableDancerSet`, unless the remembered shadows pick
  one (above).
- **Waiting-out couples.** When the set is handed in the shifted phase and the shadows stand
  together in the other one, the couples waiting out at the ends are brought in and dance, and
  the hand-back marks whoever then stands at the ends as out. This is the same mechanics as a
  distance set's reach. A `roll_away` with the shadows keeps the phase instead: danced from the
  shifted phase into the aligned one, the couples who were out come in and stay in, and nobody
  is marked; danced the other way, the end rows are marked out and stay out.
- **Limitation: a half hands four at an end does not wrap.** The wrap is read in the band phase
  the figure is danced in. When that is the shifted phase, the end rows are outside every band
  and sit the figure out, even where nobody is really out and the ruling would wrap them to
  their neighbors (a Becket set started with shadows standing together is the case found). A
  single-row band is not something the band model has, so this is left unmodelled.
- **Refusal order.** The phase choice is refused before the figure's own preconditions run, so
  a figure with an unsupported parameter can report a `who` error instead. Running the
  preconditions first was tried and rejected: some `unsupportedParam` refusals depend on the
  phase, and checking them in the wrong one lost 7 dances that compile today.
- **Set size.** A dance naming shadows is sized with at least three hands four, as one reaching
  the next neighbors is. In two, every hands four is at an end, where shadows wrap to the
  neighbors, so the two sets could never be told apart.
- **The progression flag.** A flagged figure that reached along the set advances it a second
  time; a flagged shadows figure does not, even when it was danced one phase over. That holds
  for a flagged `roll_away` with the shadows too: the change-over reads who has served from the
  set before the figure and re-marks the ends itself, so keeping the phase changes nothing there.
- **Limitation: a shadow roll away inside a `meanwhile`.** A `meanwhile` merges its parts dancer
  by dancer, so the phase a shadow roll away keeps (the ends' waiting-out marks) can be
  overwritten or half applied by a later part. No Caller's Box dance puts a shadow roll away in a
  `meanwhile`; it is left unmodelled, as the partners retry's phase inside one is (above).
- **How far apart.** `shadows` checks only the relationship (opposite role, different couple, same
  number), not how many hands fours apart the pair started. The user noted that shadows can lie
  beyond the neighbouring hands four; those are named by their own sets (`secondShadows` and
  further), which are not modelled yet and are refused at parse time as an unmodelled vocabulary
  value. The alternative, checking home grouping the way `crossHandsFourRefusal` does for the
  distance sets, was not taken because no worked example yet says which grouping a shadow is
  measured from.
- **Slots that cannot choose the phase.** The phase is chosen from `Operation.dancerSets`, which
  is right for a slot naming whom you dance with. `hey.pass2`/`meetTarget` and
  `form_long_waves.who`/`whom` are outside that list, and `courtesy_turn.endFacing` names whom
  you face *after* the figure, so `shadows` in those slots is deferred at parse time rather than
  read in the wrong place.

---

## Containers: `modifier`, `meanwhile` and a nested `sequence` — **ruled**

`compendium_core` holds some lines as **containers**: figures whose `params.figures` is a list of
whole figures rather than ordinary parameters. None of them moves anyone itself. Each child is
run through its own `apply`, so a child that reaches along the set or names shadows is resolved
exactly as it would be on a line of its own. Implemented in `lib/src/ops/figures/containers.dart`.

- **`modifier`** — "in long lines, go forward and back **while** partner roll away", "slice left
  **while** partner roll away". The first child is the main figure, the later ones modify it.
  **The set ends exactly as if the main figure were danced and then each modifier after it**
  *(user-ruled 2026-11-23)*. A modifier carrying the progression carries it for its main figure,
  so it is its own progression exactly when the main figure is *(user-ruled 2026-11-23)*. The
  Caller's Box bridge reads a modifier by its main figure for the Becket opener and diagonal-chain
  rules, so "slice left while partner roll away" at the top of a Becket dance is where it
  progresses.
- **`meanwhile`** — "women allemande left 1½ **||** men orbit clockwise ½". **The parts are
  danced by different dancers, and the set ends as if each part were danced on its own**
  *(user-ruled 2026-11-23)*. That is done literally: every part is danced from the same
  starting state (wave offsets settled once, first), and each dancer ends where the part that
  moved them put them, so the order the parts are written in cannot matter. Two parts that move
  the same dancer to another cell, or that would put two dancers in one cell, are refused with
  `unresolvableDancerSet` rather than guessed at. "Moved" means a new cell; facing is left out
  because several figures re-face their whole hands four and facing is not part of the oracle,
  and a dancer no part moves keeps the facing the last part to change it gave them *(agent's
  call)*. **Known limit:** a part that leaves its dancers in the cells they started in (an
  allemande once around) is not seen to move anyone, so a dancer named in it and in another part
  is not caught; catching it would need each figure to report who dances it. A `meanwhile` is
  its own progression if any part is *(agent's call)*. A `shift` part is the exception to "from
  the same starting state": every shift part is danced after the others are merged, all of them
  in one step, from where the others leave the set (see `shift`; user-ruled 2026-12-01), reading
  each shifter's left and right from the way they faced when the meanwhile began, when that was
  across the set *(agent's call, 2026-12-03)*.
- **`sequence`** — a top-level sequence is spliced into its children by the bridge
  (`implementation.md` §10.1). A sequence **inside** a container is one side of it, so it stays
  together and is danced in order, like a modifier. Having no main figure, it is its own
  progression if any child is *(agent's call)*.
- **An open chain closes with a full allemande**: a top-level sequence whose title contains
  "chain" and whose exactly two children are a `role1s` or `role2s` allemande `0.5` and then an
  allemande `0.75` has its closing allemande danced as a full `1.0` (Hudson's report note on
  Every Second Counts, 2026-11-24: the courtesy allemande Caller's Box writes "3/4" should be a
  full allemande; generalising it, with those limits, was the agent's proposal, ratified by the
  user 2026-11-24). The same chain as
  one side of a container is not spliced and is danced as written.
- **A flagged modifier is progressed as one figure** (known limit): the change-over runs after
  its last modifier, and whether to hold is judged on the state the modifiers leave. Splitting the
  flag's effects at the main figure would need the engine to see inside the container. The two
  readings differ most when a modifier reaches another hands four, which no importer writes.
- **Import checks look inside containers.** A Caller's Box promenade with no `where` inside a
  container is `unstructured`, as one on its own line is, and the moves a run records include a
  container's children.
- **The progression flag goes on the container**, never on a child. A stored dance that marks a
  figure inside a `meanwhile` or `modifier` has the mark moved onto the container before the
  record is built (`dancedFigures`), at any depth, and several marks inside one container become
  its one mark. *(User-ruled 2026-12-14: "We absolutely need to accept a progression on a meanwhile
  or modifier". Reading it as the container's mark, and merging several, are the agent's calls; the
  alternative, progressing at the child's own place, needs the engine to see inside a container.)*
  So a mark on a modifier's later figure progresses with its main figure, and a meanwhile spends
  what its widest part spends, as a mark on the container itself would. A record that still carries a flagged child
  is refused at parse time. A container needs at least two children, as core's own constructors
  require.
- **What the engine reads off a container** is gathered from its children: `hands4Contribution`
  is their sum, `reachAfter` their widest reach, and `dancerSets` all of theirs (so a child
  naming shadows sizes the set). Lint warnings are the main figure's for a modifier and every
  part's for a meanwhile; a modifier's later children start from states that exist only part-way
  through and are not linted *(agent's call)*. The dance-level `oneSidedHall` lint pairs a hall
  figure inside a container like one on its own line, and places its warning at the container.
- **Couple-`who` `orbit` is unchanged.** A meanwhile runs each part as that part already runs,
  so an orbit by `ones` or `twos` keeps the swap rule recorded under `orbit` and its caveat.

---

## Held figures (reviewed, deferred to a directed conversation)

Figures present in the CallersCompendium taxonomy that we reviewed against the prior verifier and
**deliberately deferred** (the prior implementation was unreliable and would risk polluting ours).
To be defined later with worked examples.

> **Wave geometry is settled, and every wave figure is now built.**
> `form_short_waves`, `form_long_waves`, `form_a_long_wave`, `rory_o_more` and
> `pass_the_ocean` have all moved out of this table into full entries below — **no row here is
> wave-blocked any more**. The formation's ruled representation is `fundamentals.md` §8.5 (the
> facing-relative offset rule, side vs. centre long waves, concrete alternating facing,
> automatic normalization on exit, and no stored wave flag). The **quarter-turn landing is
> ruled too** — see `do_si_do` and `allemande` below, which dance a quarter into a wave. The
> remaining quarter-turn refusals in the figure entries are held for their **own** reasons (no
> direction token, no clean model, or a landing that is a line of four rather than a wave), not
> because the wave has no representation.

| Figure | Why held |
|---|---|
| `orbit` — couple `who` (**meanwhile**) | The move itself is **implemented** (see `orbit`); this row holds only the **couple-`who` (`ones`/`twos`) semantics**. A true 180° orbit carries a couple onto the *other* couple's cells, so it resolves only in combination with the centre figure — the **meanwhile** mechanism. *(Replaces the former `allemande_orbit` row: that fused move was **retired at Compendium v19** and its figures migrated to `meanwhile[allemande, orbit]`, so the name no longer exists in the taxonomy.)* The prior verifier also lists `^ones orbit` in its unsupported-patterns table. Revisit with the meanwhile conversation. (`meanwhile` itself is now built — see "Containers" above — but runs each part as it already runs, so this row still stands.) |
| hall `ender` values — `cozy`, `cloverleaf`, `threadNeedle`, `face` | `down_the_hall` / `up_the_hall` are **implemented** (see their entries); this row holds only these four `ender` values (`rightHandHigh` is built since 2026-12-22, fundamentals §10.17, and `rightHandHighRole2` with taxonomy v42), which raise `UnsupportedParam`. `face` (CallersCompendium taxonomy v41, #2911: the line turns to face someone, named by the figure's `faceWhom`, which this package does not read) is held because each dancer's turn depends on where the dancer they face stands, and an unstated `faceWhom` names no one *(agent's call)*. No verifier basis for any: there is **no handler at all** for `cozy`, `threadNeedle`, or `slidingDoors`; `TryCloverleaf` (FigureSimulator.cs:1224) is a **different, standalone** figure (an h4 ring rotation) and "cloverleaf turn single" sits in the unsupported-patterns list (:800). Each needs a worked example. |
| hall `moving` values — `center`, `outsides`, for the **whole hands four** | Held with the above. They move only part of the line, leaving a shape that is **not a line of four**, so §8.1 does not cover the result. Revisit with a worked example. A hall figure **led by part of the set** (`who: ones` and the like) takes these values and is built; see `down_the_hall`, "Led by part of the set". |

---

## Figures

### `circle`

- **summary:** A clockwise or counter-clockwise rotation of the four dancers in each hands
  four.
- **params** (meets CallersCompendium baseline `{direction, places, singleFile, beats}`):
  - `direction` — enum {`left`, `right`}. `left` = clockwise, `right` = counter-clockwise.
  - `places` — int [1–10], baseline default 3 (4 until taxonomy v38). Position-steps around the
    ring; effective rotation is `places mod 4` (4 = full turn = identity). Stated `unspecified`
    (taxonomy v39) is **deferred**, not read as the default: the source gave no count.
  - `singleFile` — flag, default `false`. Dancers circulate the ring **single-file** rather than
    hand-in-hand (Compendium v27/v30: a "single file promenade … (circle, clockwise)"). **Styling
    only** — the ring positions and the rotation rule are unchanged.
  - `beats` — int [0–16]. Timing (universal); no effect on end-state.
- **preconditions:** none.
- **effect:** For each **complete** hands four (boundaries per fundamentals §10.3), treat its
  four occupied corner cells as a ring in clockwise order
  `O = [ (topRow,c0), (topRow,c4), (botRow,c4), (botRow,c0) ]` (TL→TR→BR→BL). Each dancer
  token — role, number, and couple-identity preserved — advances `places` steps along `O`:
  **clockwise for `turn=left`**, counter-clockwise for `turn=right`. With `p = places mod 4`:
  `turn=left ⇒ new[O[k]] = old[O[(k−p) mod 4]]`; `turn=right ⇒ new[O[k]] = old[O[(k+p) mod 4]]`.
  Middle columns (c1–c3) stay empty.
  - **An odd number of eighths from centre long waves** (fundamentals §8.5.13): the Caller's Box
    bridge passes a note amount such as "3/8" as the Rubric-only param `eighths`. From centre
    long waves the waves settle first and the ring turns from there by what the amount leaves:
    one place less than `places` when settling moved the centre dancers the way the circle
    travels, `places` when it moved them the other way. User-ruled for A Gift to the Grange
    (2026-12-05); the general rule is the agent's call. Anywhere else `eighths` is ignored.
- **normalization:** none.
- **h4 contribution:** 0.
- **progression-eligible:** yes — when `progression:true`, the §10.2 end-normalization runs on
  the top/bottom rows after the rotation.
- **verified against:** Op1 (left/3), Op2 (right/2), Op3 (right/1 ≡ Op1), Op4 (left/4 = identity
  + progression) — both hands four, all four examples.
- **facing:** `circle` leaves each participating dancer in **Flexible** facing
  (fundamentals §6) — the following figure resolves it to up/down/across as it requires. (A
  same-operation `progression` still normalizes the end couples to concrete up/down per §10.2.)
  **A full turn is exempt:** `places mod 4 == 0` is the identity, so nobody is anywhere new and
  there is no new facing to resolve — the dancers keep what they had.

  > **This was drift until *Airpants*.** The contract was written here from the start but never
  > implemented: `circle` moved dancers and carried their *previous* facing forward. It went
  > unnoticed because most dances follow a circle with something positional that never asks
  > about facing, so the stale value was never read. `test/golden/airpants.json` circles three
  > places and then passes through *along* the set — the first record in the corpus to ask —
  > and was refused for a facing its dancers should never still have been holding. The
  > consumers had been written to the contract all along: `pass_through` and its family skip
  > any dancer whose facing is not concrete. Only the producers were wrong. Pinned by
  > `test/ops/ring_figures_test.dart`.
- **interaction scope:** entirely **within the hands four** — no cross-h4 interaction, so
  waiting-out end couples are not involved (see "Interaction scope"), except that a couple a
  figure other than a progression sent out trades sides when a circle takes everyone in the set
  across (`fundamentals.md` §10.7.1, user-ruled 2026-12-02).

### `chain`

- **summary:** A pull-by to a courtesy turn, trading places with another dancer.
- **params:**
  - `who` — enum {`role1s`, `role2s`} (legacy `larks` / `robins`). The role that chains across
    (the crossing dancers). Default `role2s`.
  - `hand` — enum {`left`, `right`}. The pull-by hand, which sets the side the courtesy turn
    ends on (see **normalization**). Default: the role-implied side, `left` for `role1s` and
    `right` for `role2s`.

    ⚠️ **Upstream has no default here.** Its schema carries an `unspecified` sentinel and most
    records leave the hand unstated, so the value very often arrives absent. An absent or
    `unspecified` hand is read as the role implies, as the core import resolves it
    (`chainHandForWho`) *(agent's call, 2026-12-02: the hand now moves dancers, so the old flat
    `right` would have left an unstated gents chain's larks on the wrong side)*.
  - `where` — enum {`across`, `along`, `rightDiagonal`, `leftDiagonal`}. Direction of the chain.
  - `beats` — int [0–16]. Timing (universal).
- **preconditions (D12):** none that can refuse. `where` describes the direction the chain
  travels, and the input facing is expected to match it — `along` → facing **up** or **down**;
  `across`, `rightDiagonal`, `leftDiagonal` → facing **into the set** (toward the opposite line:
  `across→` from c0/west, `across←` from c4/east). *(interpretation — to confirm)* A mismatch is
  reported as the **`facingPrecondition` warning** and the chain runs, per the ruling that
  facing is never fatal. A **Flexible** input facing (fundamentals §6) is not reported at all —
  it resolves to whatever the figure needs.
- **effect:** Chain trades `who`-role dancers across **groupings**.
  - A **grouping** is a complete hands-four (fundamentals §10.3) **or** a **waiting-out couple**
    at the top/bottom of the set — each waiting couple participates as its own single-couple
    grouping. An h4 grouping has two `who`-dancers; a waiting-couple grouping has just one.
  - `across` → the **#2 `who`-dancer** swaps cells with the **#1 `who`-dancer** of the **same**
    grouping (by couple number). When the numbers name no pair (both `who`-dancers carry one
    number, as an earlier diagonal chain can leave them) and the two stand on opposite lines,
    they are paired by line instead *(agent's call)*; a pair the numbers name is never
    overridden.
  - `leftDiagonal` / `rightDiagonal` → paired by **where they stand** *(user-ruled
    2026-11-23)*: the `who`-dancer on the **west line** (`c0`) swaps cells with the `who`-dancer on
    the **east line** (`c4`) of the grouping **above** (`leftDiagonal`) or **below**
    (`rightDiagonal`). Those are the two who stand on that diagonal: facing across from the west
    line, your left is up the set and your right down it. Pairing a diagonal by couple number read
    the right pair only while the #2s stood on the west line; after an across chain had traded
    sides (*The Glass Goddess*, Caller's Box #15677) it chained on the other diagonal. A grouping
    with two `who`-dancers on one line, or one off the side lines, has no diagonal to read and is
    refused (`unresolvableDancerSet`).
  - A **waiting couple** takes part from whichever line its `who`-dancer stands on *(user-ruled
    2026-11-23, on Ragtime Annie, Caller's Box #10098)*: it is the only couple on that diagonal,
    so its one `who`-dancer is read as both the west and the east dancer of its grouping. With
    one neighbouring grouping, it starts or receives at most one trade.
    A waiting row with two `who`-dancers, or with one off the side lines, is read by line like
    any other grouping *(agent's call)*.
  - Role, number, and couple-identity travel with each dancer. On a diagonal, the dancer who
    chains to a couple waiting out is waiting out afterwards *(user-ruled 2026-12-22, asked
    "After the trade, who is waiting out: the dancer who was, or whoever now stands in the end
    place?": "the dancer who chained to the couple waiting out is now waiting out BUT this might
    not mean that their number changes - typically for dances with a diagonal chain it works out
    that the chaining dancer progresses a double (because it's a diagonal), then backwards once,
    while their partner progresses forward once to meet them. You can observe this clearly in a
    dance like The Judge.")*. It is built as the **waiting-out mark staying with the place** on
    a diagonal: the dancer she trades with is back in the set, so the end row still waits out
    and the hands fours stand where they stood, and nobody's number changes in the chain *(the
    agent's reading: the ruling speaks only of the dancer who chains to the couple, and says
    only that her number might not change; numbers are left to the change-over as before,
    `fundamentals.md` §10.3.2)*. The maintainer was asked on 2026-12-23, by an agent session
    and not on GitHub, whether four things built with the ruling stand: the dancer who chained
    into the set is dancing and no longer waits; nobody's number changes in the chain; at the
    next change-over the waiting couple and the couple of the dancer who chained to it both
    count as having waited the round; and a circle halfway treats
    the two standing out by the rules it already had (`fundamentals.md` §10.3.2 and §10.7.1).
    Of the answers put to him he chose "They match what happens on the floor, or are close
    enough. Leave them until a dance shows otherwise", in these words: "a is mostly correct, and
    if it creates other broken records we can revisit." That is leave to keep the four, not a
    ruling on each: he did not say which part "mostly" leaves out *(the agent's reading of his
    answer)*. The pull request that added these sentences quotes the question in full. Until
    2026-12-22 the mark went with the dancer on every chain.
    Across, nobody trades with a waiting couple, and a mark on a dancer standing in a hands four
    still goes with her *(agent's call, the smallest change the ruling asks for)*.
    `test/ops/chain_test.dart` pins who is marked and that no number moves. *The Second Ring*
    (Caller's Box #10722) is the corpus guard: it stops compiling if the mark goes into the set
    with the dancer. A dancer chains with nobody, and
    **stays put**, when no couple stands on the diagonal — the top grouping has nothing above
    (`leftDiagonal`), the bottom nothing below (`rightDiagonal`) — or the couple there has no
    `who`-dancer. Non-`who` dancers and un-paired `who`-dancers stay in place, except that on a
    diagonal an un-paired `who`-dancer whose cell a chained dancer lands in crosses over (see
    **normalization**).
  - **Each dancer is swapped at most once — vital.** Iterate the starting dancers only — the #2s
    across, the west-line dancers on a diagonal; a dancer already involved in a swap is never
    swapped again.
  - `hand` (left/right) does not change which dancers trade; it sets the side each chained
    dancer ends on beside their turner (**normalization**, below).
  - **A diagonal chain from beside a neighbour is to a shadow** *(user-ruled 2026-11-24, for
    robins)*: a robin who stood beside a neighbour (her side-line column-mate, not her partner)
    before a diagonal chain remembers the lark she ends beside as her shadow, and he her
    (`DancerState.shadow`, see "Shadows"). Caller's Box writes this "chain to shadow", but the
    pairing comes from where the dancers stand, not from the text. One who stood beside her
    partner chains to a neighbour and remembers nothing; a dancer who already has a shadow
    keeps the first one; a dancer with nobody on her diagonal stays put and remembers nothing
    (user-ruled 2026-11-24: with no couple out at that end, she goes nowhere), unless a chained
    dancer lands in her cell, when she crosses over (see **normalization**). *(Agent's
    calls: the same rule for larks chaining; "beside" is read in the hands fours the chain was
    danced in, except that a dancer courtesy turned in place on a diagonal (see
    **normalization**) is beside the turner she ends next to, so a dancer landing in a waiting couple's row, or beside her own partner or
    someone of her own role, remembers nobody. Inside a `meanwhile`, "beside" is read in the
    chain part's own result.)*
  - **Straight after an N2 figure**, an `across` chain is danced in the grouping that figure
    reached, and so is each `across` chain straight after that one; see "A chain after an N2
    figure chains with N2" *(user-ruled 2026-11-24, Heather's Hop Redux, #10172)*. A hey can
    stand between them too *(agent's call)*.
  - **Verified against:** base Op1 (across/robins), Op2 (across/larks), Op3 (leftDiagonal),
    Op4 (rightDiagonal), and the waiting-out `leftDiagonal` example (couples B & E out at the
    ends); all still hold under the where-they-stand pairing, as does The Judge's golden trace
    (Op2 except where the courtesy-turn normalization below now moves the robins who turn the
    larks),
    except that the waiting robins in the `leftDiagonal` example now trade with the west-line
    robin below (top) and the east-line robin above (bottom) under the waiting-couple ruling.
    *The Glass Goddess* (#15677) pins the across-then-diagonal case.
- **normalization:** contextual, by the pull-by `hand` *(Hudson's note on Summer Time Reel,
  2026-11-25)*: in a right-hand chain the pair who pull by right end on the **right** of whoever
  courtesy turns them, and in a left-hand chain the pair who pull by left end on the **left**,
  both facing into the set, whichever role pulls by. Lark-left/robin-right is the common case
  (robins chaining by the right), not the rule — a `who:larks` right-hand chain leaves the
  **larks on the right**. The turner is the one dancer of the other role standing in the crossing
  dancer's new column within its hands four; where there is not exactly one (a couple waiting out
  in an end row), the trade stands as the cell swap left it *(agent's call)*.
  **On a diagonal the turner stays where they stand** *(Hudson's positioning-sheet grids for
  Temporal Insanity, Caller's Box #1101, 2026-12-09)*: the chained dancer ends in the cell beside
  the turner on the pull-by side, which in a Becket set whose chaining dancers stand on a diagonal
  of their own hands four is a row outside it. The chain sends no couple out: when it is the
  progression, the change-over after it finds the whole couples it left at the ends and sends
  them out, and the hands fours are then one row on. A chaining dancer at an end with nobody on
  her diagonal, whose cell a chained dancer lands in, crosses to the one cell left free on the
  other line, leaving a whole couple in the end row (his grid: the end robins cross over and
  their couples wait out). Where the set does not read that way (no single turner, a shared
  turner, a landing off the set, two dancers in one cell, anyone else pushed out, no single free
  cell), the hands-four placement above stands. *(Agent's calls: applied to every diagonal chain,
  not only one flagged as the progression; measured in `status.md`.)* The hands-four placement
  was measured against
  `rubric` at `01ed9dca`: 20 dances gained, 14 lost, 13 of them dances whose `(along the set)`
  chains the import reads as across chains (the Caller's Box Sicilian circles among them).
  - **Do not pair with a separate `courtesy_turn` op** — the turn is internal to this figure, and
    emitting both would double-count the figure and its beats.
- **facing (output):** dancers end facing **across** (into the set); can be nuanced later.
- **h4 contribution** (D7): `across` = 0, `along` = 0, `rightDiagonal` = 1, `leftDiagonal` = 1
  (per instance) — the +1 gives a diagonal room to reach the adjacent grouping at the ends.
- **progression-eligible:** yes.
- **`along`:** deferred. These docs record no ruling on how a chain along the set is danced. It
  was believed to occur only in four-facing-four dances (out of scope, §2). It does not. On the
  24,107-record Caller's Box mirror, counted on 2026-12-22 as the records with a line that names
  a chain and then marks it "(along the set)", there are 199: 98 Sicilian circles, 53 duple minor
  (49 improper, 4 Becket), 33 four facing four and 15 in other formations. The import keeps the
  mark only as a note: where such a line arrives as a `chain` it carries no `where`, and this
  package dances a chain with no `where` across. On `main` at `dc972160b` (2026-12-23) 49 of
  the 199 reach the compiler: 16 compile, 13 mismatch and 20 are refused (`status.md`, "Coverage
  blind spots", lists the 16).

### `star`

- **summary:** With the stated hand in the center, the four dancers rotate around the hands
  four in the direction they're facing.
- **params:**
  - `hand` — enum {`left`, `right`}, default `left` (taxonomy v38; `right` before). Which hand is in
    the center (sets the rotation direction).
  - `places` — int [1–10], default 4. Position-steps around the ring; effective = `places mod 4`.
    Stated `unspecified` (taxonomy v39) is deferred, as for `circle`.
  - `grip` — enum {`wrist_grip`, `hands_across`}. Handhold style; **no effect on end-state**.
  - `beats` — int [0–16]. Timing (universal); no effect on end-state.
- **preconditions:** none — no required input facing (a **Flexible** input is accepted).
- **effect:** Identical to `circle`'s rotation, with `hand` selecting direction:
  - `hand=right` ⇒ **circle left** (clockwise): `new[O[k]] = old[O[(k−p) mod 4]]`,
  - `hand=left` ⇒ **circle right** (counter-clockwise): `new[O[k]] = old[O[(k+p) mod 4]]`,

  over the same clockwise corner ring `O = [ (topRow,c0), (topRow,c4), (botRow,c4), (botRow,c0) ]`
  with `p = places mod 4`. Role/number/couple-identity travel with each dancer; `grip` and
  `beats` do not affect the end state.
- **normalization:** none (same as `circle`).
- **facing (output):** **Flexible** (like `circle`) — resolved by the following figure, and for
  the same reason: a dancer part way round a star is still holding it. A full turn
  (`places mod 4 == 0`) is the identity and is exempt, exactly as `circle` is. Implemented
  alongside `circle`'s — see the drift note there.
- **interaction scope:** within the hands four — no cross-h4 interaction; waiting-out couples
  are never involved.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes — `progression:true` runs the §10.2 end-normalization after the
  rotation.

### `swing`

- **summary:** A couples' figure — in modified closed ballroom position the two dancers go
  **clockwise around each other** (walking or buzz step), finishing as a **normalized couple**.
- **params** (meets CallersCompendium baseline `{who, prefix, endFacing, beats}`; we add `where`):
  - `who` — which two dancers swing. **Default `partners`**, matching upstream. Rich value set:
    `partners`, `neighbors`, `role1s`, `role2s`, `ones`, `twos` (the last two typically swung
    **in the center**), and the distance sets `prevNeighbors` / `nextNeighbors` /
    `thirdNeighbors` / `fourthNeighbors`. Singular and role-name legacy spellings (`partner`,
    `neighbor`, `larks`, `robins`, `1s`, `2s`) are accepted and normalized. `shadows` is accepted
    too (see "Shadows"). _(`secondShadows` and first / second `corners` **deferred**.)_
  - `prefix` — enum {`none`, `balance`, `meltdown`}. Optional lead-in. **`prefix:meltdown` is the
    `meltdown_swing` alias.** (Baseline beats key off it: `none`→8, `balance`/`meltdown`→16.)
  - `where` — enum {`center`, `sides`}. Where the swing resolves; with `face`, fixes the
    finishing position. **Ours only** — no baseline counterpart.
  - `face` — enum {`up`, `down`, `in`, `out`}. **Finishing facing** ("the needed direction for
    the next figure"). `in`/`out` = into/out of the set (per the dancer's side); `up`/`down` =
    along the hall. **≡ the CallersCompendium baseline param `endFacing`** (same four tokens,
    baseline default `in`); the Compendium notes it is the same kind of value as the `gate`
    move's `face` and was named apart only to keep the two separately addressable. We accept
    `endFacing` as an input synonym for `face`.
    Caller's Box writes a swing's ending as a clause after it ("Ones swing; face up", "Ones
    swing; finish proper"), which the import writes as `endFacing: up` (`face up` since
    2026-12-12; `finish proper`, whose words stay as a note too, since 2026-12-29). A swing
    imported before that keeps the clause as a note, which is not read *(user-ruled 2026-12-29:
    importing the dance again fills it)*. Facing up, the lark on the left stands in
    c0, which is proper.
  - `beats` — int. Timing (universal).
- **`who` semantics** (within a hands four `L1-x / R1-x / L2-y / R2-y`), canonical spellings:
  - `ones` = the #1 couple (L1, R1); `twos` = the #2 couple (L2, R2).
  - `role1s` = L1, L2; `role2s` = R1, R2. These *are* the same-role pairings — there is no
    separate `same_roles` value, and naming one would be an unrecognized value, not a synonym.
  - `partners` = same couple/letter (L1-A & R1-A; L2-B & R2-B).
  - `neighbors` = opposite role **and** couple **and** number within the h4 (L1-A & R2-B;
    L2-B & R1-A).
  - `prevNeighbors` = the neighbors one grouping **back** against the direction of travel;
    `nextNeighbors` / `thirdNeighbors` / `fourthNeighbors` reach one, two and three groupings
    **on**. See "The neighbor-distance sets" for how they resolve and why the sign matters.
  - `shadows` = opposite role, different couple, and the **same** number, read as the numbers
    stand (e.g. `L1-A`'s shadow is `R1-C`), or the neighbor in a hands four at an end with nobody
    out beyond it. See "Shadows" for the end rules and how a figure finds them.
- **preconditions — `who` is a precondition (not the pairing):** the swing pairs whoever is
  physically in swing position; `who` validates their relationship, else
  `CompileError(whoMismatch)`.
  - **from the centre column** (fundamentals §8.5.19; Hudson's note on Sail the Breakers,
    2026-12-09: "A dancer in column 2 can travel to either column 0 or column 4 for a swing,
    ideally based on their facing") ⇒ when each row of a hands four holds one dancer in c2
    facing across toward the other dancer of the row on a side line, those two on opposite
    sides, each c2 dancer walks forward into that side line and the side dancer steps into the
    other row, and they swing in that column. Read only when the swing refuses from the
    settled set and passes from the walked one *(agent's call)*.
  - **`where:sides`:** each dancer must already be **on the same side (column) as their `who`
    dancer** (its column-mate is the `who`-relation). Ex: with column-mates = neighbors,
    `who:partner` **fails**, `who:neighbor` passes — unless the partners are column-mates one
    band phase over, in which case the swing is danced there (see "The hands fours follow the
    dancers").
  - **From a line of four:** a swing finishing across (`face: in` / `out`) takes each half of
    the line as a pair, which `who` validates as it does a column pair, and each pair finishes
    on the side its half stood on; a swing finishing `up` / `down` leaves the line as it stands
    (`fundamentals.md` §8.1; agent's call from Hudson's 2026-12-04 Kindred Spirits grid). A
    swing naming the ones or twos is refused there, as no half is that couple; it used to leave
    the line untouched, which compiled no more Caller's Box dances. As a
    dance's last figure under the Swingline Stapler, its finish also sets where the dance
    starts (§10.10).
  - **`role1s` / `role2s` in the centre:** "Men swing" and "Women swing" happen in the centre of
    the set, and the two may start on opposite sides; they can end wherever the next figure
    needs them *(user-ruled 2026-12-03, Hudson on Fool Around for Lori)*. Here `who` picks the
    pair rather than validating whoever is in a column. The swing is first read as each dancer
    returning to the place they came from, facing Flexible; the two of each pair ending in each
    other's place is the **Spin Orbit Decoupler**'s retry (`fundamentals.md` §8.5.9). The
    agent's calls: that order and the Flexible facing; a stated `face` is not applied to them;
    the two may start on the same side too, where the Decoupler trades their rows; each active
    hands four must hold exactly two of them; and a set whose every column pair is of that role
    still swings on the sides.
  - **an end couple with no one at the distance:** when the swing names a distance set and the
    column pair in the hands four at an end of the set is a couple travelling off that end, they
    swing each other *(user-ruled 2026-11-24: "they swing each other, basically")*. The agent's
    calls: a couple at an end travelling into the set still has neighbours ahead and is refused
    as before; the rule covers every distance set, in `swing` only; and every pair further in
    still has to match. The rule takes effect once the dance's progressions have spent the
    distance; before that, the cross-hands-four check refuses the end couple first, because they
    did not start a grouping apart. Hudson also said the couple faces up or down the hall while
    waiting. Every corpus dance this rule reaches is a Becket, where the couple stands on a side
    line, and facing up or down there would leave the two dancers one behind the other. So they
    finish facing across like any swing on the side (the agent's call).
  - **a couple waiting out on a distance swing:** when the swing names a distance set
    (`prevNeighbors`, `nextNeighbors`, `thirdNeighbors`, `fourthNeighbors`) and a whole couple
    stands alone across an end row, waiting out in the grouping the swing is danced in, the
    partners swing each other and normalize facing into the set, which swaps their sides
    *(user-ruled 2026-11-24, Haven't We Met Before?: "couple waiting out at the top after N0
    balance+swing should still swing and normalize (swap places)"; and an end couple with no N2
    swings each other and faces up or down while waiting)*. It was first built for N0 only ("go
    with option A for now"), then widened to every distance set on Hudson's go-ahead the same day.
    The four dances that measurement had lost compile again: two never reproduced, and two (10404,
    14633) cross back before their N1 swing through the end-effect retry (`fundamentals.md`
    §10.7). A plain `neighbors` swing is not read this way (the agent's call, to stay with what was
    ruled; reading it too changed no Caller's Box dance). A stated `face` is not applied to them, and at the top of a Duple
    Proper set, or at either end of an Indecent, Reverse Progression Improper or Indecent Becket one,
    they stand crossed, as end normalization leaves them (the agent's calls; `fundamentals.md` §10.2).
  - **distance sets** (`nextNeighbors`, `thirdNeighbors`, `fourthNeighbors`, `prevNeighbors`):
    **distinguished, and enforced.** The engine checks the named distance against the couples
    actually standing together, using **home grouping** — `coupleIndex ~/ 2`, which the starting
    formations guarantee and which travel cannot invalidate — so naming the third neighbors when
    the second are in front of you is `whoMismatch`, not a silent wrong answer. See "The
    neighbor-distance sets".

    Within the *current* h4 the invariant still holds: **no one swings with someone outside the
    hands four they are standing in.** Reaching a distance set moves the band grid first, so the
    figure still runs inside a band — it is just a different band.
  - **shadows:** validated like any other set, in the band phase where shadows stand together;
    see "Shadows".
  - **`where:center`:** precondition depends on alignment (aligned / not-aligned) — _PENDING_.
- **core rule:** a swing is a **normalizing figure** — the swinging pair(s) finish
  **lark-left / robin-right relative to `face`** (§7 geometry). Placement is set by
  `where` × `face`; `who` selects the pair(s). The exception is a `role1s` or `role2s` swing
  danced in the centre (below): it neither normalizes nor takes `face`.
- **effect — `where: sides`** (verified). Pairs = the two **column pairs** (the c0 pair and the
  c4 pair) — whoever is physically on each side swings; `who` only validates their relationship
  (a precondition, above) and does not change placement, except for a `role1s` or `role2s`
  swing, which `who` picks and which is danced in the centre (see its precondition bullet
  above). Each pair normalizes
  lark-left/robin-right per `face`. Base input `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]`,
  `who:neighbor`:
  - `face:in` → `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]` — each pair stays in its column,
    stacked; normalized to across-**in** (c0 faces east, c4 faces west).
  - `face:out` → `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]` (= input) — across-**out**.
  - `face:down` → `[[R1-A,L2-B,0,R2-B,L1-A],[0,0,0,0,0]]` — a **line of four** in the **top**
    row; c0-pair at c0/c1, c4-pair at c3/c4 (c2 empty); lark-left/robin-right rel. down.
  - `face:up` → `[[0,0,0,0,0],[L2-B,R1-A,0,L1-A,R2-B]]` — line of four in the **bottom** row;
    lark-left/robin-right rel. up.
- **effect — `where: center`** (partly deferred; depends on input alignment). Base input
  `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]`:
  - **dancers aligned (both swingers already in one row)** — e.g. `who:1s` (the 1s in r1):
    swing in place → **same row + normalization** rel. `face`; the other couple is unchanged.
    - `face:up` → `[[L2-B,0,0,0,R2-B],[L1-A,0,0,0,R1-A]]`
    - `face:down` → `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]`
    - `face:in` → N/A (not meaningful) · `face:out` → **deferred** (context-dependent).
    - _Note (flagged, not implemented):_ if the following figure is a **line of four** (with
      these dancers, or the next h4's when `progression:true`), the up/down result is finessed
      into the `sides` line-of-four form. **The line-of-four side of this is now settled** —
      see §8.1 of `fundamentals.md` and `down_the_hall`: the hall figures **gather** a non-line
      input using this same column-pair rule (or, for a couple alone in its row facing the way
      the line will face, the couple-in-the-middle rules there), so a `where:center` result
      that is not already a line is simply gathered by the following figure. What remains open here is only the
      `where:center` placement itself.
  - **"Ones swing" — built for `who: ones`** *(user-ruled 2026-11-23)*. Caller's Box writes it
    with no `where`, so it arrives as `where: sides`. When every active hands four has its ones
    alone in one row, on opposite side lines, they swing there and finish in that row facing
    **down** the hall, toward the twos (which after a progression may be new twos), lark-left.
    A stated `face: up` / `down` is honoured; the default `in` means nothing for a couple along
    the hall and takes the ruled `down`; `face: out` there is deferred (`unsupportedParam`).
    Otherwise the side-column swing runs as above. A couple standing out does not swing
    (`fundamentals.md` §10.3.2).
  - **"Twos swing" — built for `who: twos`** *(user-ruled 2026-11-23)*: the same, mirrored. The
    twos swing in their own row and finish facing **up**, toward the ones (which may be new
    ones), lark-left — so the lark on the west line.
    - _Known gap:_ the import keeps a written facing ("Ones swing; face up") as the figure's
      note, not a param, so from Caller's Box every ones or twos swing takes its default
      facing.
  - **dancers not aligned (swingers diagonally opposite)** — e.g. `who:larks`: highly
    context-dependent on the following figure — **largely deferred**. For now: `face:out` →
    dancers stay put `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]` (placeholder, known-incomplete);
    `face:in` → N/A; `face:up` / `face:down` → deferred.
- **normalization:** yes — lark-left / robin-right relative to `face` (the core rule above),
  except a `role1s` / `role2s` swing danced in the centre.
- **facing (output):** the concrete **`face`** value (up/down/in/out) — **not Flexible**, except
  a `role1s` / `role2s` swing danced in the centre, whose pair face Flexible.
- **interaction scope:** within the **current hands four** — a swing always resolves inside it
  (invariant: no one swings with someone outside the hands four they are standing in). A
  distance-set `who` does not break that invariant: the band grid moves first, so the figure
  still runs inside a band. `shadows` does not break it either: the swing is danced in the band
  phase where the shadows stand together, which prior positioning has set up.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (a swing may be marked `progression:true`).
- **forward ref:** a **line of four** is a formation/figure to be defined later; the `sides`
  up/down outputs above are its swing-produced form.

### `do_si_do`

- **summary:** Facing someone, walk forward passing the given shoulder, step to the side, and
  fall back to place — the two dancers orbit each other; a full circle returns to place.
- **params** (meets CallersCompendium baseline `{who, shoulder, travel, beats}`;
  `circling` is our internal name for `travel` — see "Spelling", above):
  - `who` — **same value set as `swing`** (`partners`, `neighbors`, `ones`/`twos`,
    `role1s`/`role2s`, the distance sets, and `shadows`; `secondShadows` and corners deferred). Acts as a
    precondition.
  - `shoulder` — enum {`left`, `right`}. Which shoulder dancers pass (sets the orbit direction).
    **`shoulder:left` is the `see_saw` alias** (CallersCompendium `MoveAlias` `see_saw` →
    `do_si_do` with `pinnedParams: {shoulder: 'left'}`); a left-shoulder do si do, same effect.
    `mirror` (v41) is a [mirror turn](#mirror-turns).
  - `circling` — number in **[0.25 .. 2.5], step 0.25**. How far around the orbit goes
    (**1 = once around = back to place**).
  - `beats` — int. Timing (universal).
- **preconditions:** `who` is validated (must be a valid relation), but **more relaxed than
  `swing`** — the `who` dancer **may be in a different column** (no same-column requirement).
  You conceptually face your `who`, but that is **not rigidly enforced** (no hard facing
  prerequisite). Precise checks _PENDING_ (with examples).
- **effect (by `circling`):** the two `who` dancers orbit their shared midpoint:
  - **whole `circling` (1, 2)** ⇒ **no-op / identity** (full orbit(s) back to place).
  - **half `circling` (0.5, 1.5, 2.5)** ⇒ the two `who` dancers **swap cells** (role / number /
    couple-identity / facing travel with them). `shoulder` irrelevant (180° lands opposite
    either way).
    - Examples — input `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]`, `circling:1.5`:
      `who:neighbor` → `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]` (column-mates → vertical swap);
      `who:partner` → `[[L1-A,0,0,0,R1-A],[R2-B,0,0,0,L2-B]]` (different columns → cross-column
      swap, which do si do permits).
  - **quarter `circling` (0.25, 0.75, …)** — **along the set only** (across-the-set quarters are
    **deferred**). The along-the-set (same-column) pair rotates **90°** about its midpoint and
    lands as a **wave of four** — see `docs/fundamentals.md` §8.5.1 for the canonical grids:
    - **rows never change.** A quarter turn slides each dancer one column toward the centre of
      the set; it does not collapse the pair into a single row. Two dancers per row with a
      one-column offset between the rows is what makes the shape a **wave**; emptying one row
      would make it a **line of four**, which is a different figure.
    - `shoulder: right` builds the **canonical wave** — the role2s take the centre cells
      (c1/c3) and the outer pair keeps the long lines. `shoulder: left` builds its **mirror**.
    - **¾ is a half turn and then the same quarter** — the handedness is *not* mirrored. The
      half-turn swaps the couples between rows first, so the **other role** ends up in the
      centre. `¼R ≠ ¾L`.
    - **the wave owns the facing** (§8.5.1): every dancer takes the wave's resting facing for
      the row they land in — top row **down**, bottom row **up** — which overrides do si do's
      usual facing preservation.
    - Examples — input `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]` (facing shown `(u)`/`(d)`):
      **¼ right** → `[[0,R1-A(d),0,0,L1-A(d)],[L2-B(u),0,0,R2-B(u),0]]`;
      **¾ right** → `[[0,L2-B(d),0,0,R2-B(d)],[R1-A(u),0,0,L1-A(u),0]]`;
      **¼ left** → `[[R1-A(d),0,0,L1-A(d),0],[0,L2-B(u),0,0,R2-B(u)]]`.
- **placement rule (lines/waves across):** a **wave** is a line of four with alternating facing,
  carried in the matrix as **two dancers per row** with the rows offset by one column (§8.5.1).
  This is distinct from the single-row collapse the `swing` line-of-four rule describes.
- **normalization:** none — do si do is **not** a normalizing figure (unlike `swing`).
- **facing (output):** **preserved** (unchanged) — dancers keep their original direction. Input
  facing need not rigidly match `who`. **Exception:** the quarter/three-quarter case lands in a
  wave, and the wave imposes its own resting facing (§8.5.1).
- **interaction scope:** within the current h4 (like `swing`), pending cross-h4 `who` handling.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes.

### `allemande`

- **summary:** With the stated hand/forearm, the two dancers take hold and turn around each
  other by `turn` full-turns; the hand sets the direction. Like `do_si_do`, but the pair
  **turns** (rather than sliding), so facing rotates with the turn.
- **params** (meets CallersCompendium baseline `{who, hand, travel, beats}`, progression-capable):
  - `who` — dancer set (our `who` vocabulary; baseline default `neighbors`). A **precondition**,
    like `do_si_do`.
  - `hand` — enum {`left`, `right`}. Which hand/arm is given; **right = clockwise, left =
    counter-clockwise**. (Doesn't change whole/half end positions; sets direction for the
    quarter/wave case.) `mirror` (v41) is a [mirror turn](#mirror-turns).
  - `travel` — rotation number **[0.25 .. 2.5], step 0.25**, default `1.5` (`1.0` until taxonomy v38). (Same concept as
    `do_si_do`'s `circling`.)
  - `beats` — int, default 8.
- **preconditions:** `who` validated (relaxed like `do_si_do` — the `who` dancer may be in a
  different column); no rigid input-facing requirement.
- **effect (by `turn`):**
  - **whole (1, 2)** ⇒ **identity** (position) and **facing unchanged**.
  - **half (0.5, 1.5, 2.5)** ⇒ the two `who` dancers **swap cells**, and each dancer's facing
    becomes the **opposite** (in↔out, up↔down), except along a side line, where it is set by the
    turn's direction (see **facing (output)**). Role/number/couple-identity travel with them.
  - **quarter (0.25, 0.75, …)** ⇒ **along the set** (across the set: see below); forms a
    **wave of four** exactly as `do_si_do`'s quarter does, with `hand` playing the role of `shoulder` — `hand: right`
    builds the canonical wave, `left` its mirror, and ¾ is a half turn followed by the same
    handed quarter (so the other role ends in the centre).
  - **quarter across the set** (fundamentals §8.5.6; user-ruled 2026-12-01) ⇒ a pair standing
    across the set (their facing is not read), both in one band, turns into the **centre column**, one above
    the other in the band's two rows, both facing across and holding `hand`: the dancer the
    rotation carries north takes the top row (a right ¼ carries the eastern dancer south, a
    right ¾ north). Two pairs of one band needing the same centre cells, a pair whose centre
    cells are taken, or one landing where a pair of the same figure turning from its hold ends,
    are still **deferred** (`unsupportedParam`), as is every across-the-set
    quarter of `do_si_do`. A one-role `shoulder_round` pair across a band, in a `meanwhile`
    whose other part shifts the other role, lands in the centre column as an allemande
    across the set joined by that hand would (agent's call, 2026-12-09); on its own it still
    refuses.
  - **quarter on a diagonal, facing along** (fundamentals §8.5.6; Hudson's note on The Chinese
    Shoe Breakdown, 2026-12-09) ⇒ a pair on a diagonal of one hands four, both on the side
    lines, with everyone in the hands four facing into it along the set, turns to the
    **corners**: each dancer goes to the next corner the turn reaches and stops in the inner
    column (c1, c3) on that side, as the centres of the band's short waves holding `hand`; the
    other two stay on their side lines as the ends, in the rows the turners left free. The layout,
    the facing condition and the rest are the agent's calls; a dance that does not compile so
    is compiled again with these pairs turning into the centre column (`turnIntoCentre`).
  - **quarter across every row** (fundamentals §8.5.17; Hudson's drawing, agent's call
    2026-12-09) ⇒ when every row of the set holds one pair alone, one dancer in c0 and the other
    in c4, the pairs turn into the **long wave down the centre**, each pair in its own row (c1-c2
    in a band's top row, c2-c3 in its bottom row), the dancer the rotation carries north on the
    left. From that line the pairs of the rows turn an odd number of quarters back across their
    own rows, holding the hand they stand holding.
  - **quarter from a wave** (fundamentals §8.5.7, user-ruled) ⇒ a pair already holding `hand`
    in a wave — a short-wave side pair, or a pair in a side long wave — turns **rigidly from
    where it stands**: a short wave and ¾ lands in a long wave, a long wave and ¾ in a short
    wave. Any other pair, apart from the two centre holds below, leaves the wave and turns from
    facing, as above.
  - **quarter from a centre long wave** (fundamentals §8.5.7; agent's call 2026-11-24, not yet
    ratified) ⇒ one hands four's pair in c2 holding `hand` turns rigidly the same way and lands as
    the centre pair of a short wave; the band's two side dancers join it as the ends. This is the
    "Trip to Lambertville" family: "men walk forward, form long wave in center || women fall back;
    men allemande left ¾". A band whose other two dancers are not one on each side is refused
    (`unresolvableDancerSet`). `do_si_do` holds no hands and still refuses; `shoulder_round`
    turns from a wave standing on its `shoulder` side, as below.
  - **quarter from the centre of a short wave** (fundamentals §8.5.7; agent's call 2026-11-24,
    which Hudson said was worth keeping) ⇒ the centre pair of a short wave (c1 and c3, the top
    row facing Down) holding `hand` turns rigidly the same way into the centre column, the
    dancer the rotation carries north in the band's top row, both facing across; the ends of the
    short wave stay where they stand.
- **normalization:** none — not a normalizing figure. A whole or half turn settles wave offsets
  first (§8.5.4); a quarter or three-quarter keeps them, because it may start from the wave, and
  so does a whole, half or one-and-a-half turn whose every pair holds that hand in a short
  wave, which leaves them in the wave, traded on a half turn (§8.5.15).
- **facing (output):** per the rotation-facing principle (CallersCompendium `gate_facing`): a
  turn-in-place figure ends **unchanged on a full turn, opposite on a half turn**. On a quarter
  the **wave owns the facing** — every dancer takes the wave's resting facing for the row they
  land in (§8.5.1), overriding the rotation; a quarter from a wave (§8.5.7) rotates the facing
  with the pair instead, since the pair is already holding hands. A **Flexible** input stays Flexible on whole and
  half turns (opposite of undetermined is undetermined).
  **Except a half turn along a side line**: a pair one above the other on the west or east line
  finishes still travelling the way the turn carried them, across the set. A left turn wheels
  counter-clockwise seen from above, so whoever finishes up the set faces west and whoever
  finishes below faces east; a right turn is the mirror. In Heather's Hop Redux (Caller's Box
  #10172) that leaves every robin facing in and every lark facing out after the N2 allemande
  left 1½ *(user-ruled 2026-11-24: "R2-D should be facing in (along with all the other robins)
  because of the allemande left", and L1-A facing out)*. Reading it from the turn's direction
  rather than from role, and giving the allemande right the mirror, are the agent's calls; the
  alternative rejected was "robins face in" by role, which a pair with the robin below the
  lark on the west line would get backwards. A **Flexible** input stays Flexible here too
  *(agent's call)*. No Caller's Box dance changed outcome.
- **interaction scope:** within the current hands four (like `do_si_do`), except a role
  allemande with the next or previous neighbours' (`who: nextRole1s`, `nextRole2s`, `prevRole1s`,
  `prevRole2s`), of any turn, which pairs the dancers it names, told from their original places:
  within the hands four when they stand there, one grouping over when they stand there, and
  refused (`whoMismatch`) otherwise (fundamentals §10.14; user-ruled 2026-12-06 and 2026-12-08).
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes.
- **vs. `do_si_do`:** do_si_do preserves facing (dancers slide without turning); allemande turns
  the connected pair, so facing follows the rotation (full unchanged / half opposite, or along a
  side line the way the turn carried them).
- **sources:** ContraDanceVerifier `DoAllemande` (halfTurns→swap); CallersCompendium taxonomy
  `allemande` MoveDef + `gate_facing` (rotation-facing principle).

### `petronella`

- **summary:** All four dancers move around the hands four (a petronella turn / spin), **one
  place to the right** unless the figure says further or the other way. Mechanically identical to
  **`circle`** the same way and as far.
- **params** (meets CallersCompendium baseline `{balance, beats}`):
  - `balance` — flag, default `true`. A balance lead-in; **no end-state effect** (like `swing`'s
    `prefix:balance`).
  - `beats` — int, default 8 (baseline: 8 when `balance`, else 4).
  - `places`, `direction` (taxonomy v41) — how many places (default `1`) and which way (`right`,
    the default, or `left`, the "reverse petronella"). Built 2026-12-29 at the maintainer's
    request.
  - `twoPerson`, `who` (taxonomy v41) — a pair turning about each other, and who turns; stored
    only while they differ from a plain petronella (`false`, `everyone`). Any other value is
    refused as **deferred** (`dance_json.dart`) rather than danced by the whole ring.
- **preconditions:** none.
- **effect:** identical to `circle` with the same direction and places. A plain petronella is
  `turn:right, places:1` — over the corner ring
  `O = [ (topRow,c0), (topRow,c4), (botRow,c4), (botRow,c0) ]`, `new[O[k]] = old[O[(k+1) mod 4]]`
  (each dancer advances one place, counter-clockwise-from-above). Role/number/couple-identity
  travel with each dancer. **Does not** form a wave.
  - Example — input `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]` → `[[L1-A,0,0,0,R2-B],[R1-A,0,0,0,L2-B]]`.
- **normalization:** none.
- **facing (output):** **Flexible** (resolved by the following figure) — inherited, not
  restated: this figure is expressed as a `circle`, so it gets the ring-rotation facing
  contract from `circle` rather than duplicating it.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** **yes** (a per-invocation flag; D5). *Note: CallersCompendium marks
  `petronella` `progressionCapable:false`, but our model lets any figure carry the progression
  flag, and a user-supplied Becket dance demonstrates petronella carrying the progression.*
- **sources:** ContraDanceVerifier `TryPetronella` (rotate one place); CallersCompendium
  taxonomy `petronella` MoveDef.

### `promenade`

- **summary:** Each `who` pair, side by side on one side of the hands four, walks **across** the
  set together, passes the other pair by the left shoulder, and wheels as a couple to face back in.
  **User-ruled 2026-11-22: it lands like a `right_left_through`** — every dancer ends diagonally
  across the hands four, facing in.
- **params** (meets CallersCompendium baseline `{who, where, singleFile, destination, direction,
  beats}`):
  - `who` — dancer set, default `partners`. The pairs that travel together.
  - `where` — direction, default `across`. **`across` is modelled, and `along` with
    `singleFile`** (below); any other value is deferred (`unsupportedParam`).
  - `direction` — **spin direction**, default `counterclockwise`: the wheel's sense. **No
    net-position effect** — a 180° wheel lands the same either way. (A standalone
    `courtesy_turn` reads its `direction`: see that entry.)
  - `singleFile` — flag, default `false`. A single-file promenade **along** the set is modelled
    (below); one in any other `where` is **deferred**.
  - `destination` — dancer set, default `unspecified`. A stated destination names travel past the
    hands four and is **deferred**, except on a single-file promenade along the set, where it says
    how far the dancers travel (below).
  - `beats` — int, default 8.
- **parse-time deferral** (`io/dance_json.dart` `_buildPromenade`): a `direction` stated
  `unspecified` is deferred rather than read as its `counterclockwise` default. The editor writes
  that sentinel when `where` moves to `in`/`out`/`up`/`down` and does not restore it when `where`
  comes back to `across`. *(Agent's call, unratified; the alternative was an exemption like
  `mad_robin.who`'s, since the wheel's sense has no positional effect.)* An omitted `where` reads
  as the `across` default, which ContraDB's `partners promenade on the left` relies on.
- **Caller's Box import problem** (`io/callersbox_source.dart` `runCoreDance`): a Caller's Box
  promenade that states **no `where`** stops the dance before it is bridged, reported as
  `unstructured` (an import-pipeline problem, not a compiler one). That source writes
  every promenade across as `… promenade across`, which imports with `where: across`; its lines
  that import with none are the ones its vocabulary cannot name (`Partner promenade
  counterclockwise around the major set`, counter-rotating rings, `… 3/4 around neighbor`, the
  mixers' `P2 partner promenade counterclockwise`). *(User-ruled 2026-11-22: a line that does not
  import cleanly is the import pipeline's problem. The alternative was the parser's default, which
  would compile those lines as a promenade across.)* Like a free-text figure, it is reported before
  any compiler blocker.
- **preconditions** (across)**:** in **every** hands four, the two `who` pairs stand **side by side in the two
  side columns**, one pair per side (column-mates spanning the band's two rows). Otherwise
  `whoMismatch`. Each side column is read for its own pair: a dancer who also matches someone
  across the set (as a shadow does at an end with nobody out, where it wraps to the neighbour)
  does not hide the pair beside them *(agent's call, 2026-11-24)*. A `who` that matches anyone
  (`everyone`) therefore passes whenever both side columns are full. Facing is **not**
  checked, as `right_left_through` does not check it *(agent's call)*: the landing is
  positional, and the dancers' facing before the figure is often undetermined after a ring or a
  hey.
- **effect** (across)**:** the `right_left_through` **diagonal swap** — `(r0,c0) ↔ (r1,c4)` and
  `(r0,c4) ↔ (r1,c0)` in each band. Derivation: the pair crosses keeping its sides, then the wheel
  is a half turn about the couple's own centre, which turns the pair end for end, so the dancer
  who crossed on the top row lands on the bottom one.
  - Worked example (the ruling's) — after a partner swing in Becket,
    `[[L1-A,0,0,0,R2-B],[R1-A,0,0,0,L2-B]]` → `[[L2-B,0,0,0,R1-A],[R2-B,0,0,0,L1-A]]`.
- **normalization:** none beyond the wheel — like `right_left_through`, handedness is preserved,
  not imposed.
- **facing (output):** **into the set**, across; single file along the set, every dancer also ends
  facing across (below).
- **interaction scope** (across)**:** within the hands four; `nextNeighbors` and other distance
  sets reach as for every figure (`dancerSets`). Single file along the set it is the whole set.
- **h4 contribution** (D7): 0 (+1 single file along the set).
- **progression-eligible:** no (yes single file along the set).
- **single file along the set** *(user-ruled 2026-11-24, Hudson's note on Honeymoon)*: with
  `singleFile` and `where: along`, every dancer walks **one place around the outside of the whole
  set**, single file. Clockwise from above (row 0 at the top, the west column on the left) carries
  the west line up and the east line down, which is exactly a `slide_along_set` left, ends and
  re-banding included; counterclockwise is a slide right. Like the slide it **is its own
  progression**, is progression-eligible, needs both lines on the side columns, and contributes
  +1 to the hands-four count. Unlike the slide, which keeps each dancer's facing, it ends with
  every dancer **facing across**, toward the next neighbours, as the ruling says. `who` is not
  read (nobody dances in pairs). Its **`destination` says how far the dancers travel**
  *(user-ruled 2026-11-25)*: `nextNeighbors` is the one place above, flagged or not. Any other
  destination (the partner, N3, "two places to N2") is **deferred**, and so is a promenade that
  names none, whose distance is unknown: it may go all the way round, or out and back *(agent's
  call)*. Treating
  counterclockwise as the mirror, and reusing the slide's ends and re-banding, are the agent's
  calls.
  - **Caller's Box bridge** (`io/callersbox_source.dart`): before the taxonomy-v40 sync, that
    source's "Single file promenade clockwise around the major set to N2" imported as a
    single-file `circle` noted "around the major set to N2"; since it, the import writes this
    promenade itself, with `destination: nextNeighbors` and the note "around the major set",
    which the bridge takes as it stands. A line without "to N2" imports with no destination;
    the bridge leaves it alone, and the compiler defers it. For a record still read the old way,
    the bridge rewrites it to this promenade (circle `left` → `clockwise`, `right` →
    `counterclockwise`, `destination: nextNeighbors`). Either way the bridge assumes it is the
    dance's progression in any formation *(the ruling's reading; the import rewrite and the
    placement are the agent's calls)*. The
    placement holds on the N2 and "~" retries too, so no retry moves the progression off the
    promenade. The phrase is read in any letter case, alone or with one bracketed annotation;
    an annotation naming a place in the set, a rotation or a count ("women ccw in center, men cw
    on outside", "twice"), a note that goes on past the phrase, or a circle counting its places
    is left as the import read it, so the circle keeps the rest; the import's own promenade is
    taken only with at most one annotation before "around the major set" that names none of
    those. Only the first such top-level figure is taken, and only in a dance with no figure
    flagged. Any other import promenade is not placed as the progression but is still danced to
    its own destination, so a counted one ("to N2 (twice)") travels one place and its count is
    dropped *(agent's calls)*.
- **still deferred:** single-file promenades other than along the set, one along it to anyone but
  the next neighbours or to no one stated, whole-set and around-a-dancer promenades (above),
  other stated destinations, and every other `where`. The prior verifier's conflation of
  `promenade across` with `right_left_through across` for *row* couples does not arise here: a
  pair that is not side by side in a side column is refused.
- **sources:** user ruling, 2026-11-22; CallersCompendium taxonomy `promenade` MoveDef;
  ContraDanceVerifier (conflated, see above).

### `right_left_through`

- **summary:** Two facing couples pass through and courtesy-turn, trading with the couple across
  — each dancer ends swapped with their **diagonally-opposite** dancer.
- **params** (meets CallersCompendium baseline `{where, beats}`):
  - `where` — direction, default `across`; `leftDiagonal` / `rightDiagonal` below. (`along`
    deferred — see note.)
  - `beats` — int, default 8.
- **preconditions:** the two couples must be set up facing across (the standard R&L-through
  formation). Precise checks _PENDING_ (a same-side variant like the `with partner` column
  requirement may be added later).
- **effect (`dir:across`):** **diagonal swap** across the two rows of the hands four —
  `(r0,c0) ↔ (r1,c4)` and `(r0,c4) ↔ (r1,c0)`. Equivalent to "the two larks swap + the two
  robins swap, then courtesy-turn normalize." Role/number/couple-identity travel with each
  dancer.
  - Example — input `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]` → `[[L1-A,0,0,0,R1-A],[R2-B,0,0,0,L2-B]]`.
- **normalization:** the courtesy turn yields lark-left/robin-right relative to the ending
  facing (consistent with the diagonal-swap result above) — but as the **common case, not an
  imposed rule**. The turn is a **rigid wheel** contributing an unconditional row swap within
  each column; it *preserves* handedness, so **the turned dancer ends on the RIGHT and the turner
  on the LEFT** (§7). A couple arriving cleanly inverted ends inverted (fundamentals §7; a
  standalone `courtesy_turn` imposes its ending instead).
  - **Do not pair with a separate `courtesy_turn` op** — the turn is internal to this figure.
- **facing (output):** **into the set** (across) — dancers face back across after the courtesy
  turn.
- **effect (diagonals)** *(agent's call 2026-11-24, not yet ratified)*: the couple on the west
  line (c0) of each hands four trades with the couple on the east line (c4) of the hands four
  **above** (`leftDiagonal`) or **below** (`rightDiagonal`) — pairing by line, as the user-ruled
  diagonal `chain` does. Each couple crosses as a unit and wheels, so it lands end for end (top
  row to bottom) and faces into the set, as `across` does. The couple at each end with no one on
  its diagonal stays where it stands and comes back in as **the other number** (§10.2) — it
  has, for that moment, stood out at the end — so every hands four still holds one #1 and one #2
  couple. A line that is not one couple keeps its numbers.
  - Example (Becket CW, three hands fours, `leftDiagonal`) — rows
    `L2-B…R1-A / R2-B…L1-A / L2-D…R1-C / R2-D…L1-C / L2-F…R1-E / R2-F…L1-E` →
    `L1-B…R2-D / R1-B…L2-D / L1-A…R2-F / R1-A…L2-F / L1-C…R2-E / R1-C…L2-E`: D trades with A
    and F with C; B at the top stays and becomes #1, E at the bottom stays and becomes #2.
  - A side line without a couple to trade (a line of four) is `unresolvableDancerSet`. A set
    with couples already waiting out is deferred (`unsupportedParam`): which line a waiting couple
    would trade from is unruled.
- **interaction scope:** within the hands four (for `across`); two neighbouring hands fours
  (diagonals).
- **h4 contribution** (D7): 0 for `across`, 1 for the diagonals.
- **progression-eligible:** yes. A diagonal trade **is its own progression**, as
  `slide_along_set` is: a flag on it names movement it has already made. A flagged diagonal
  spends **two** progressions of the distance count (`progressionsSpent`): each couple ends
  facing the couple two hands fours from where it started, as after two slides — the same
  "diagonal is double" the user ruled for `slice` *(agent's call 2026-11-24)*. A flagged
  `across` is changed over like any other figure.
- **spellings:** `where` accepts the spellings `chain` does (`left_diagonal` and
  `right_diagonal` too).
- **`along`:** deferred — the baseline `where` vocabulary allows it, but its effect is not yet
  defined here.
- **sources:** ContraDanceVerifier `TryRightAndLeftThrough` (same-role swaps + courtesy-turn
  normalize); CallersCompendium taxonomy `right_left_through` MoveDef.

### `slide_along_set`

- **summary:** Couples slide **sideways along the set** to the next position — the explicit
  Becket **column-slide** progression (as opposed to the default DI-style progression).
- **params** (meets CallersCompendium baseline `{slide, beats}`):
  - `slide` — enum {`left`, `right`}, default `left`. Direction couples travel along the set.
  - `beats` — int, default 2.
- **preconditions:** both lines standing along the sides of the set. A dancer in a centre
  column is in a line of four (fundamentals §8.1), which has no side lines to slide, and the
  figure is refused (`UnresolvableDancerSet`). Note the figure is otherwise **total**: waiting
  couples slide with everyone else, and the figure is legal whichever phase the band grid is
  in.
- **effect:** each side line shifts **one row** in the direction that line's dancers' own named
  hand points. Facing across the set, the west line's left is up the hall and the east line's
  left is down, so `slide:left` moves the **west line up and the east line down** — the two
  lines counter-rotate, which is what carries each dancer to the next couple along.
  `slide:right` is the exact mirror, and a left followed by a right restores the set exactly.
  A dancer pushed past an end **rounds it**, reappearing in the *other* line in that same end
  row. This happens on every slide, flagged or not; only *number* and *facing* wait on the
  progression flag.
- **re-banding:** moving everyone one row also moves where the hands-four boundaries fall. The
  band grid has two phases — **aligned** to row 0 (`(0,1)`, `(2,3)`, …, nobody out) or
  **shifted** one row (`(1,2)`, …, top and bottom rows stranded) — and **a slide toggles
  between them**. So a slide from a settled set sends both end rows out, and a slide from a set
  that already has couples out at the ends brings them **back in**: they do not trade places
  with a fresh pair going out, they become a hands four with whoever has just arrived beside
  them. The same toggle is what a figure danced with the `nextNeighbors` uses; both are
  `toggleBandPhase`.
  > ⚠️ **The phase rule is load-bearing and held at moderate confidence.** It reproduces all
  > three worked examples on record, but it is an inference from them rather than something the
  > source states. If a dance involving slides ever lands wrong, **investigate here first**.
- **normalization:** out-ness is decided by the phase, **not** by who happens to arrive at an
  end — and the pair stranded at an end is frequently not a couple. Per §10.2.1 a non-couple
  end row is not renumbered, so a slide can leave dancers standing out without giving them an
  end number. Number and facing change only when a whole couple collects at an end **and** the
  slide carries the progression flag. Interior couples keep their vertical arrangement.
- **facing (output):** unchanged by the slide itself (Becket side arrangement preserved);
  rewritten only by the progression's end-normalization, for a whole couple at an end.
- **interaction scope:** cross-h4 (moves dancers between groupings — this is a progression
  figure).
- **h4 contribution** (D7): **+1** (needs room to slide to the adjacent grouping).
- **progression-eligible:** yes — this is the figure that carries the Becket column-slide
  progression. **This is the one known figure where a Becket progression column-slides instead
  of progressing DI-style** (fundamentals §10.6), apart from the single-file `promenade` along the
  set, which lands exactly as a slide does (see `promenade`).
- **its own progression:** the slide **is** the progression, so a progression flag on it names
  displacement the figure has already made rather than asking for more, and the set advances
  **once**. This is what separates it from a figure danced with the `nextNeighbors`, which
  re-bands *and then* progresses ("The neighbor-distance sets", above). Carried by
  `Operation.isItsOwnProgression` rather than by naming the slide.
- **sources:** user (params + role as the explicit slide progression); CallersCompendium
  taxonomy `slide_along_set` MoveDef (`slide` left/right default left, `beats` 2).
- **verified:** a `Becket CW` dance whose only figures are progression-flagged slides compiles
  clean against the independently derived §10.6 net-displacement oracle at both `count: 1` and
  `count: 2`, so **`slide:left` ↔ the CW sense** and `slide:right` ↔ CCW.

### `shift`

- **summary:** One named group sidesteps one place while the others stand or dance something
  else, nearly always inside a `meanwhile`: "Women allemande right 3/4 **||** Men shift left"
  (Mary Cay's Reel, Caller's Box 10579). Added to `compendium_core` in taxonomy v40; built here
  2026-11-25.
- **params** (core's `{who, direction, beats}`):
  - `who` — dancer set, default `role1s`.
  - `direction` — `left`, `right`, `up` or `down`, default `left`. `left` and `right` are the
    dancer's own: a dancer facing across the set steps one row along it, the way a
    `slide_along_set` moves them (facing east, left is up the hall). `up` and `down` are one row
    toward the top or bottom of the hall.
  - `beats` — int, default 4.
- **effect:** every `who` dancer steps one row. **Travel is fuzzy** *(Hudson, 2026-11-24:
  shifting dancers must not run into each other)*: a dancer whose place is taken, or who would
  step off an end of the set, stays where they are, and two shifting into one cell both stay, so
  the result does not depend on who is read first, and two who would step into each other's
  cells (walking through each other) both stay too *(staying put is user-ruled 2026-12-01,
  proposed 2026-11-25; the inside-column alternative tried first gained nothing and collided in the next
  figure)*. Under end crossing (`fundamentals.md` §10.8), a retry that runs only in a dance
  naming N2, N3 or N4, a dancer who would step off an end crosses to the other side instead, as
  the end larks of Mary Cay's Reel do *(user-ruled 2026-12-01, from Hudson's positions)*. Only a
  dancer facing across from a side line crosses, landing in their own row and turning to face back
  into the set *(agent's call)*; a taken cell there keeps them in place, as staying put is ruled. A dancer waiting out at an end does not shift *(agent's call)*. Nor does a shifter step into a row where any dancer waits out, even when that dancer has left their side cell to join a centre wave at a change-over (`fundamentals.md` §10.2.4), and that holds for a crossing at an end too *(user-ruled 2026-12-05, One Fish, Two Fish, Right and Left Through Fish; applying it to every shift and to the crossing is the agent's call: on the corpus it changes nothing else)*. A shifter must also
  leave any wave beside them able to settle into the side lines before the next figure
  (§8.5.4): if settling would put two dancers in one cell, every shifter who landed in a row
  where a dancer stands off the side columns stays put instead (all of them, not only the one
  whose cell collides), and if that is still not enough the shift is refused
  (`unresolvableDancerSet`) *(agent's call)*.
- **deferred:** `left` or `right` by a dancer facing up, down or Flexible (`unsupportedParam`):
  which way their left points along the set is not known. In a `meanwhile`, a dancer who faced
  across when it began is read from that facing instead (below).
- **in a `meanwhile`:** a shift travels **around** the parts danced beside it: the other parts are
  danced and merged first, and the shift steps from where they left the set *(user-ruled 2026-12-01)*. Several shift parts step **together**, in one pass of fuzzy travel, so their
  order cannot matter, and a dancer that a shift and another part both move, or that two shifts
  name, is refused as any dancer two parts move is. Only a top-level part is a shift in this
  sense: a shift inside a nested `sequence` is danced in order from the meanwhile's start. So the men of Mary Cay's Reel step past the women's allemande into the room it
  leaves, rather than being refused for meeting them in a cell. A shifter's own `left` and
  `right` are read from the way they faced when the meanwhile **began**, not from a facing
  another part gave them, because they shift while that part is danced: a ¾ allemande turning
  from its hold into a short wave re-faces the dancers beside it along the set, where `left`
  has no reading. Only a starting facing across the set is read this way; a shifter facing up,
  down or Flexible at the start is read from the facing the other parts left them, as before.
  The facing read also decides who crosses at an end under end crossing (above), and a crosser
  turns back into the set from it; every other shifter keeps the facing the other part gave
  them *(agent's call, 2026-12-03, from
  Hudson's note on Maid Marian's Fancy, Caller's Box 10574: "N2 women allemande left 3/4 || Men
  shift left")*.
- **normalization:** `preservesWaveOffsets` — only the shifting dancers move, so a wave the
  others stand in (usually one the meanwhile's other part has just formed) is kept.
- **h4 contribution** (D7): 1, as for `slide_along_set`: a shift reaches into the next hands four.
- **progression-eligible:** no (the default).
- **Known limit:** a distance the source gives in words ("two places", "to N2") is kept by
  `compendium_core` in the figure's note, which is not read: every shift is one place.
- Mary Cay's Reel compiles (2026-12-01): its "N2 women allemande left 3/4", imported as
  `who: nextRole2s`, is the progression by the import's role-allemande reading
  (`implementation.md` §10.1), and its end larks cross in the shift under end crossing
  (`fundamentals.md` §10.8). Since 2026-12-06 its N2 allemande is danced one grouping over
  (`fundamentals.md` §10.14), and it compiles without end crossing.
- Maid Marian's Fancy compiles (2026-12-03), with six more dances whose N2 allemande shares a
  `meanwhile` with a shift, once a shifter reads its facing from the meanwhile's start (above).
  Its progression then landed on the women's allemande right before, by the import's N2
  reading, so the N2 women's allemande was danced one hands four on, R1-A with R2-D. Since
  2026-12-06 it progresses on the N2 women's allemande itself, tried first as an odd-quarter
  role allemande (`fundamentals.md` §10.14).

### `slice`

- **summary:** The Becket shift. Couples on the side step in on the named diagonal toward the
  next couple and fall back to the side, which moves everyone along the set. **User-ruled
  (2026-11-22): it lands exactly like `slide_along_set` in the same direction.**
- **params** (meets CallersCompendium baseline `{slice, by, return, beats}`):
  - `slice` — enum {`left`, `right`}, default `left`. The diagonal stepped in on, and so the
    direction of the shift, read like `slide_along_set.slide`.
  - `by` — enum {`couple`, `dancer`}, default `couple`. `dancer` (a shift of a single dancer)
    is **deferred** (`UnsupportedParam`): it is half the step the slide models, and no worked
    example pins where that leaves the set.
  - `return` — enum {`straight`, `diagonal`, `none`}, default `straight`. **User-ruled:**
    falling back **straight** across shifts **one couple** (one slide); falling back on the
    **diagonal** shifts **two** (two slides). `none` (the couples stop in the middle facing
    the couple on the diagonal) is **deferred** (`UnsupportedParam`). Carried as `back` in
    Dart, where `return` is reserved.
  - `beats` — int, default 8 (4 with no return).
- **preconditions:** as `slide_along_set`: both lines standing along the sides of the set,
  refused (`UnresolvableDancerSet`) with a dancer in a centre column.
- **effect:** one `slide_along_set` in the `slice` direction, or two for a diagonal return. The
  slide's whole mechanic (counter-rotating lines, rounding the ends, re-banding) is reused, not
  restated; see that entry.
- **normalization / facing:** as `slide_along_set`.
- **interaction scope:** cross-h4, like the slide.
- **h4 contribution** (D7): **+1** per slide, so +1 straight and +2 diagonal.
- **progression-eligible:** yes, and it is **its own progression**, like the slide: a flag on a
  straight slice names the shift it has already made. **A flagged diagonal slice is two
  progressions** *(user-ruled 2026-11-23: "diagonal is double, straight back is single")*: it
  runs as two flagged slides, each with its own change-over, and the progression count
  advances by two (`Operation.progressionSteps`). So a double-progression dance can progress
  on one double slice, and a single-progression dance flagged on one is a mismatch. On the
  Caller's Box mirror (measured 2026-11-23), 21 dances
  hold a "Double slice". `compendium_core`'s importer first structured only the 3 written "go
  forward to S1, fall back to S2": all three are mid-dance shifts in single-progression
  improper dances, and none is flagged. Since 2026-11-24 it also structures the 17 that go
  forward to a neighbour and fall back to the next (N1 to N2, or N2 to N3). That a double
  slice is a slice that backs up on a diagonal is user-ruled (2026-11-24); reading these
  neighbour spellings as one is the agent's call. The one that goes forward to a shadow
  and falls back to partner is still free text. 13 of those 17 are in dances Caller's Box marks
  as a double or quadruple progression, and 5 of those open with the double slice (Warren's
  Roadhouse Reel, in the Seattle core set, is one). A double slice
  inside a container (`modifier`, `meanwhile` or a nested `sequence`) is a known limit: a flag
  on the container counts two progressions (it reads its children's `progressionsSpent`), but
  the container is one progression step, so only one change-over runs.
- **assumed progression (Caller's Box):** a Becket dance that **opens with a slice left** and a
  straight return is assumed to progress on it, exactly as one opening with a slide left is
  (user-ruled 2026-11-22, extending the slide rule in `callersbox_source.dart`). A diagonal
  return is not *(agent's call, 2026-11-23)*: flagged, it spends two progressions, and
  single-progression Becket dances open with one too (Plaid Shirts in Tennessee {Will Mentor
  variant}, A Second Slice of Cake), so assuming it would turn those into mismatches. A dance
  ending in one can still get the ordinary last-figure flag. Reading the dance's progression
  tier before assuming would settle it. Until 2026-11-24 no double slice that opened a dance
  imported; the positional rule still does not assume one. Since 2026-12-05 a `Double` dance
  whose only diagonal couples trade is a double slice tries it as both progressions first
  (user-ruled, Hudson on Warren's Roadhouse Reel; `diagonalTradeProgressionIndex`).
  In a **single-progression** dance (including one whose source states no tier) whose
  **only** slide or slice, counting those inside containers but not a Rory O'More's slide, is
  one couple sliding once (a `slide_along_set`, or a straight slice by couple), that slide is a
  progression move in either direction and wherever it falls; the first of it and the diagonal
  chain, right and left through or pass through along the set progresses (Hudson's report note
  on Apogee, 2026-11-24: "the slide_along_set right is the progression"; applying it to every
  such dance, and not to a dance with two slides, a double progression or a Rory O'More's slide,
  was the agent's proposal, ratified by the user 2026-11-24).
- **sources:** user rulings 2026-11-22 (slice = slide; straight one couple, diagonal two) and
  2026-11-23 (a flagged diagonal slice is two progressions;
  measured on the Caller's Box mirror before the ruling was asked); CallersCompendium taxonomy
  `slice` MoveDef. The prior verifier's "swap rows" fallback is not followed.

### `balance`

- **summary:** A step forward-and-back (balance) with the `who` dancers — a **positional
  no-op**. Distinct from the `balance` *prefix* on `swing` and the `balance` *flag* on
  `petronella`; this is the standalone figure.
- **params** (meets CallersCompendium baseline `{who, hand, formation, beats}`):
  - `who` — dancer set, default `neighbors`. Descriptive (whom you balance with); **no
    end-state effect**.
  - `formation` — the shape balanced in (taxonomy v41: `ring`, `star`, `diamond`, `facingStar`,
    `cloverleaf`, `longLines` or `custom`, whose words are not read), default `unspecified`.
    **Descriptive** since 2026-12-29: a balance goes forward and back whatever the shape, so it is
    kept and not checked against where the dancers stand *(agent's call; the matrix holds no
    diamond, so checking would refuse every one)*. A figure danced from the shape afterwards is
    danced from where the matrix has the dancers. A ring by everyone with no hand stated is
    `balance_the_ring` below.
  - `hand` — handedness, default **`unspecified`** (Compendium v25/#870: most balances state no
    hand, and defaulting to a side would assert something the source never said). **Styling
    only** — no end-state effect.
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** none.
- **effect:** **identity** — no change to position / role / number / facing. Consumes beats only.
- **normalization:** none.
- **facing (output):** unchanged.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline `balance` is not progression-capable; a balance carries
  no net displacement). *Per D5 the per-invocation flag is still mechanically accepted, but it
  would be unusual.*
- **sources:** ContraDanceVerifier `TryBalance` (recognized, no positional change — wave/no-op
  family, FigureSimulator.cs:779); CallersCompendium taxonomy `balance` MoveDef (`who` default
  neighbors, `beats` 4).

### `balance_the_ring`

- **summary:** All four dancers join hands in the ring and balance toward the center and back — a
  **positional no-op**. The ring counterpart of `balance`.
- **params** (meets CallersCompendium baseline `{beats}`):
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** none. (Real-life requires a ring of four with hands joined; positionally it
  doesn't matter since nothing moves.)
- **effect:** **identity** — no change to position / role / number / facing. Consumes beats only.
- **normalization:** none.
- **facing (output):** unchanged.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline is not progression-capable; no net displacement).
- **sources:** ContraDanceVerifier `TryBalance` (`balance ring` branch — no positional change,
  FigureSimulator.cs:783); CallersCompendium taxonomy `balance_the_ring`, a MoveDef until v40 and since
  v41 an alias of `balance` pinned to `who: everyone, formation: ring, hand: unspecified` (#2809), which keeps this
  operation while its pins hold (`beats` 4).

### `box_the_gnat`

- **summary:** Two facing dancers (each `who`-pair) join hands and **trade places** — one turns
  under (the "gnat") — ending facing each other with places exchanged.
- **params** (meets CallersCompendium baseline `{who, hand, balance, beats}`):
  - `who` — dancer set, default `neighbors` (`partners` until taxonomy v38). Which pair trades (both
    pairs in the h4 participate).
  - `hand` — enum {`left`, `right`}, default `right`. Turning hand; **no end-position effect**
    (`hand:left` is the `swat_the_flea` alias).
  - `balance` — flag, default `false`. Optional balance lead-in; **no end-state effect**.
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** each participating `who`-pair must be **adjacent** — same row (partners across
  the set, c0↔c4) or same column (neighbors up/down, r0↔r1). If the pair is diagonal →
  `CompileError(notAdjacent)`.
- **effect:** **positional swap of each `who`-pair.** Partners → swap across columns within each
  row (`(r,c0) ↔ (r,c4)`); neighbors → swap across rows within each side column
  (`(r0,c) ↔ (r1,c)`). Role/number/couple-identity travel with each dancer.
  - Example — partners in DI top row `[[L1-A,0,0,0,R1-A], …]` → `[[R1-A,0,0,0,L1-A], …]`.
- **normalization:** **none** — box-the-gnat deliberately leaves dancers on the swapped
  (often "wrong") side (it frequently sets up a following pull-by / twirl). Positions are left
  exactly as swapped.
- **facing (output):** **toward each other** across the swap axis (excluded from equality).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline is not progression-capable).
- **sources:** ContraDanceVerifier `TryBoxTheGnat` (facing precondition + `SwapPos` each pair,
  FigureSimulator.cs:2628); CallersCompendium taxonomy `box_the_gnat` MoveDef.

### `box_circulate`

- **summary:** All four dancers in the box **circulate one place** around the hands-four ring;
  the `hand` sets the direction. A parameterized ring rotation (cf. `circle` / `petronella`).
- **params** (meets CallersCompendium baseline `{who, hand, balance, beats}`):
  - `who` — dancer set, default `partners`. Descriptive (the box members — all four circulate).
  - `hand` — enum {`left`, `right`}, default `right`. **Sets rotation direction:** `right` →
    **clockwise** one place; `left` → **counter-clockwise** one place.
  - `balance` — flag, default `false`. Optional balance lead-in; **no end-state effect**.
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** none (a box/wave arrangement is assumed; positionally it's a ring rotation).
- **effect:** rotate the corner ring `O = [ (topRow,c0), (topRow,c4), (botRow,c4), (botRow,c0) ]`
  by one place:
  - `hand:right` (**clockwise-from-above**): `new[O[k]] = old[O[(k−1) mod 4]]` — equivalent to
    `circle turn:left, places:1`.
  - `hand:left` (**counter-clockwise-from-above**): `new[O[k]] = old[O[(k+1) mod 4]]` —
    equivalent to `circle turn:right, places:1` (the `petronella` rotation).
  - Role/number/couple-identity travel with each dancer.
- **normalization:** none.
- **facing (output):** **determinate — carries facing** (per the focus `hand`): with
  `hand:right`, the dancers ending at **(topRow,c0)** and **(botRow,c4)** face **in** and the
  other two (**(topRow,c4)**, **(botRow,c0)**) face **out**; with `hand:left` it is reversed.
  (`in` resolves to Across→ for a c0 dancer / Across← for a c4 dancer; `out` is the reverse. Same
  rule as `shoulder_round`.)
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable); per D5 the per-invocation flag
  is still mechanically accepted.
- **sources:** user (rotation one place — `hand:right` CW / `hand:left` CCW); ContraDanceVerifier
  `TryCirculate` (generic one-place ring rotation, but facing-independent and hand-agnostic —
  superseded by the user's `hand`-directed rule, FigureSimulator.cs:3912); CallersCompendium
  taxonomy `box_circulate` MoveDef.

### `shoulder_round`

- **summary:** Two dancers walk around each other **facing** (eye contact, no hands) — a
  "gypsy"/"gyre". Positionally the **face-to-face twin of `do_si_do`** (whole turn returns to
  place, half turn swaps), but it **carries a determinate output facing** (unlike `do_si_do`).
- **params** (meets CallersCompendium baseline `{who, shoulder, travel, beats}`; keywords
  gypsy/gyre):
  - `who` — same value set as `do_si_do`/`swing`; default `neighbors`. Precondition (relaxed, as
    `do_si_do`).
  - `shoulder` — enum {`left`, `right`}, default `right`. Which shoulder passes = orbit direction
    **and the focus** that sets the output facing (below). Irrelevant to end *position* for
    whole/half turns. `mirror` (v41) is a [mirror turn](#mirror-turns).
  - `travel` — rotation number (CallersCompendium's name for `do_si_do`'s `circling`), default
    `1.0`. How far around (**1 = once around = back to place**).
  - `beats` — int, default 8 (baseline good=[8]).
- **preconditions:** as `do_si_do` (relaxed; `who` may be a different column). Precise checks
  _PENDING_.
- **effect (by `turn`):** **positions** identical to `do_si_do` with `circling := turn`:
  - **whole `turn` (1, 2)** ⇒ no positional change.
  - **half `turn` (0.5, 1.5, 2.5)** ⇒ the two `who` dancers **swap cells** (role / number /
    couple-identity travel with them).
  - **quarter `turn`** — **along the set only**; forms a **wave of four** exactly as
    `do_si_do`'s quarter does, with `shoulder` fixing the handedness — `right` builds the
    canonical wave, `left` its mirror, and ¾ is a half turn followed by the same handed
    quarter. Across-the-set quarters are **deferred**, except a pair in one row with one dancer
    on a side line and the other in c2: it lands on that side line as a long wave along the side,
    joined at `shoulder` (fundamentals §8.5.6; agent's call, 2026-12-08, from Hudson's positions
    for Trip to Joy).
  - **quarter from a wave** (fundamentals §8.5.7; user-ruled 2026-12-02, from Hudson's notes
    on New Suspect Reel and Cha Cha Chatham) ⇒ a pair standing in a wave with the other dancer
    on its `shoulder` side turns **rigidly from where it stands**, exactly as an `allemande`
    holding that hand; every other pair leaves the wave and turns from facing, as above.
- **normalization:** none (like `do_si_do`). A whole or half turn settles wave offsets first
  (§8.5.4); a quarter or three-quarter keeps them, because it may start from the wave. A whole
  or half turn has a short-wave reading for the compiler's retry (§8.5.8).
- **facing (output):** **determinate — carries facing** (this is the key difference from
  `do_si_do`, which preserves facing), per the focus `shoulder`: with `shoulder:right`, the
  dancers ending at **(topRow,c0)** and **(botRow,c4)** face **in** and the other two
  (**(topRow,c4)**, **(botRow,c0)**) face **out**; with `shoulder:left` it is reversed. (Same rule
  as `box_circulate`; `in` resolves to Across→ for a c0 dancer / Across← for a c4 dancer.)
  **Exception — the quarter:** this is the one figure of the three quarter-capable turns that
  normally sets a facing of its own, and on a quarter it loses. The wave owns the facing
  (§8.5.6), so the focus rule is overridden and the dancers take the wave's resting facing,
  which runs **along** the set rather than across it.
- **interaction scope:** within the current h4 (pending cross-h4 `who`).
- **h4 contribution** (D7): 0 (whole/half); a quarter lands in a wave and contributes 0 as well.
- **progression-eligible:** yes (as `do_si_do`; baseline marks `shoulder_round`
  `progressionCapable:false`, but per D5 any figure may carry the flag).
- **sources:** ContraDanceVerifier `TryShoulderRound` ("Like do-si-do; full turn no-op, odd
  half-turns swap", FigureSimulator.cs:2892) for positions; user for the focus-based output
  facing; CallersCompendium taxonomy `shoulder_round` MoveDef (aka gypsy/gyre).

### `long_lines`

> Since taxonomy v39 `long_lines` is `compendium_core`'s alias of `forward_and_back` pinning
> `formation: longLines`; the parser builds this figure for either name. A `forward_and_back` in
> any other formation (`inARing`, `linesOfThree`, …) is the figure below.

- **summary:** The long lines (the two side lines of the set — the `c0` and `c4` columns) go
  **forward and back** — a **positional no-op** for the standard (go-and-return) case.
- **params** (meets CallersCompendium baseline `{goBack, beats}`):
  - `goBack` — flag, default `true`. `true` = forward **and back** (return to place). `beats`
    default 8 when `true`, 4 when `false`.
  - `beats` — int, default 8 (baseline good=[4, 8]).
- **preconditions:** none.
- **effect:**
  - `goBack:true` (default) → **identity** — no change to position / role / number / facing.
  - `goBack:false` (forward only) → **deferred** — dancers would end displaced toward center,
    which our side-column matrix doesn't cleanly represent; not defined here yet.
- **normalization:** none.
- **facing (output):** unchanged.
- **interaction scope:** within the hands four (each line pair steps in place).
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable; no net displacement).
- **sources:** ContraDanceVerifier `TryLongLines` ("No net positional change",
  FigureSimulator.cs:1789 — its roll-away branch belongs to our separate `roll_away` figure);
  CallersCompendium taxonomy `long_lines` MoveDef (`goBack` default true; beats 8/4).

### `forward_and_back`

- **summary:** The dancers go forward and back in a shape other than long lines (couples facing,
  lines of three or four, a ring, or the caller's own words) — a **positional no-op**. In long
  lines it is `long_lines` above. Built 2026-12-29 at the maintainer's request.
- **params** (core's `{formation, goBack, beats}`):
  - `formation` — the shape; any value but `longLines`. **Descriptive**, as `balance.formation` is
    *(agent's call)*. The words of a `custom` one, which often name who goes ("ones"), are not
    read: whoever goes comes back.
  - `goBack` — flag, default `true`. `false` is **deferred** at parse time: where the dancers would
    stand depends on the shape.
  - `beats` — int, default 8.
- **preconditions:** none.
- **effect:** **identity** — no change to position / role / number / facing.
- **normalization:** `preservesWaveOffsets`. The shape is not one the matrix holds, so nothing says
  which line an offset dancer belongs in; the next figure settles them if it needs to
  *(agent's call; `long_lines`, whose lines are the side lines, settles first)*.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** CallersCompendium taxonomy `forward_and_back` MoveDef; `long_lines` above.

### `pass_through`

- **summary:** Facing dancers walk forward and **pass by** (given shoulder) to exchange places,
  continuing to face their walking direction (end back-to-back / passed through).
- **params** (meets CallersCompendium baseline `{who, where, shoulder, beats, passType}`; taxonomy
  v40 merged `pass_by` into this move, see `pass_by` below):
  - `passType` — `through` (default) or `by`. A `by` figure is the pass by below, built as that
    figure.
  - `who` — dancer set, default `unspecified` (v40). A **distance set** (`prevNeighbors`,
    `nextNeighbors`, `thirdNeighbors`, `fourthNeighbors`) **reaches** along the set like any
    figure naming one (`fundamentals.md` §10.3), so the pass is danced with the couples that far
    on *(user-ruled 2026-12-02: "always reach"; Caller's Box numbers the neighbour each pass
    meets, as in Pass Thru Two)*. Under end crossing (§10.8) a couple in an end row outside every
    hands four passes through across the set and faces back into it *(user-ruled, from Hudson's
    positions for Pass Thru Two)*. Any other pairing (neighbours, partners, shadows) is
    **descriptive**: kept on the figure and not checked *(agent's call, 2026-11-24, at the
    taxonomy-v40 sync)*. **`ones` or `twos`** with
    `where:across` is danced by that couple alone, below (built 2026-12-29 at the maintainer's
    request); with any other `where`, and for a role (`role1s`, `role2s`) in any direction, it is
    **deferred** at parse time.
  - `where` — direction, default `along`. `across` = across the set; `along` = up/down the set.
    Stated `unspecified` (v40 admits it), it is **deferred** at parse time rather than read as
    `along`.
  - `shoulder` — enum {`left`, `right`, `mirror`}, default `right`. Which shoulder passes; **no
    end-position effect** (styling). `mirror` (v41) says the two pairs pass by opposite shoulders;
    its `center` is not read, since nothing here depends on it (built 2026-12-29).
  - `beats` — int, default 2 (baseline good=[2]).
- **preconditions:** `where` on a diagonal is refused only where the diagonal
  `right_left_through` is (couples already waiting out at the ends, or a side line with no couple
  on it). Facing does **not**
  refuse: dancers are expected to face the `where` axis (`across` needs across-facing, `along`
  needs along-facing), and if they do not, the figure runs as though they turned to it first and
  reports the **`facingPrecondition` warning**. A **Flexible** facing is skipped silently — this
  figure is what resolves it, which is exactly the contract `circle` and `star` rely on when
  they hand their dancers over mid-ring.
- **effect:**
  - `where:across` → **column swap** within each row: `(r,c0) ↔ (r,c4)` for all dancers.
  - `where:across` by the `ones` or the `twos` → that couple trades places and the other couple
    stays: `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]` → `[[L1-A,0,0,0,R1-A],[L2-B,0,0,0,R2-B]]`
    ("Ones pass through across"). A couple not in one row, as in Becket, is refused
    (`notAdjacent`); in a line of four the two trade ends or centres whoever stands between. And only the couple who pass can raise the facing warning *(agent's calls)*.
  - `dir:along` → **row swap** within each side column: `(r0,c) ↔ (r1,c)` for all dancers.
  - `leftDiagonal` / `rightDiagonal` → the couple on each grouping's west line trades lines with
    the couple on the east line of the grouping above / below, the couples the diagonal
    `right_left_through` trades, each dancer keeping their row order and ending faced out of the
    set. The end couple with no one on its diagonal trades ends of its line, faced out, and
    takes the other of its number (`fundamentals.md` §10.2.2). A California twirl after it lands
    where the diagonal right and left through does, which is how Caller's Box writes a "modified
    right and left through" *(agent's call, user-ratified 2026-12-09, from Going Out to Denver.
    The end couple's trade is, in Hudson's words, "more of a hack than what dancers actually do -
    in reality they just stay put for both figures, but this implementation is sufficient for
    now". Hudson's note there: "Couples B and C are next neighbors in this case (since it's a CCW becket) and are on
    each others left diagonal, so this diagonal pass through is valid")*. The diagonal reaches the
    next grouping itself, so a distance `who` on it (the N2 Caller's Box annotates) is
    descriptive, as a diagonal hey's pass list is.
  - Role/number/couple-identity travel with each dancer.
- **normalization:** **none** — dancers pass through to a back-to-back / passed arrangement; they
  are not re-normalized. From **short waves**, a pass along the set keeps the wave's columns, so
  the set lands in short waves with the couple beyond (`fundamentals.md` §8.5.11, user-ruled
  2026-12-04, Hudson on Serendipity); the compiler retries the side-line reading when that
  fails (`passThroughSettledRetry`). From any other set the offsets settle first (§8.5.4).
- **facing (output):** **preserved** (cardinal direction unchanged — each dancer keeps walking the
  way they went, so lands facing "out" from the new position).
- **interaction scope:** within the hands four. **Progression is not baked in** — unlike the prior
  verifier, `pass_through dir:along` only moves to new neighbors when it carries `progression:true`
  (our explicit flag runs the §10.2 end-normalization); without the flag it is a plain in-h4 swap.
- **h4 contribution** (D7): 0; `+1` on a diagonal, as the diagonal `right_left_through`.
- **progression-eligible:** yes (per D5; `dir:along` + `progression:true` is the classic "pass
  through to new neighbors"). On a diagonal it is its own progression and a flag on it spends
  two, as the diagonal `right_left_through` does. Baseline marks `pass_through` `progressionCapable:false`, but our
  model carries progression via the per-invocation flag.
- **sources:** ContraDanceVerifier `TryPassThrough` (across = column swap; along = row swap, with
  their baked-in progression regrouping we deliberately omit, FigureSimulator.cs:2112);
  CallersCompendium taxonomy `pass_through` MoveDef.

### `roll_away`

- **summary:** Two dancers of the `whom` pair **trade places**: one rolls across in front of
  the other, who sidesteps the other way (the half sashay). With the half sashay off the
  guiding dancer stays put, and the figure is deferred (`halfSashay` below).
- **params** (meets CallersCompendium baseline `{who, whom, where, halfSashay, beats}`, taxonomy
  v41):
  - `who` — dancer set, default `role1s` (`neighbors` until taxonomy v38). Descriptive/actor context; **no end-position
    effect**.
  - `whom` — dancer set, default `partners`. **The relationship that trades** — names the
    swapping pair.
  - `where` — `across`, `along` or `diagonally`, default unstated (taxonomy v41, #2736). The
    direction of the trade; **no end-position effect**: the `whom` pair trades wherever it
    stands.
  - `halfSashay` — flag, default `true` since taxonomy v41 (`false` before it, when it was
    styling). On, the guiding dancer sidesteps across and the pair trades places. Off, the
    guiding dancer **stays put** and only the rolled dancer moves, to a place this compiler does
    not model yet, so that figure is **deferred** when read, not answered as a trade (agent's
    call on #2736, 2026-12-12). A bare `false` is read as on: a build before v41 stored it as the
    plain default, and a stay put is told from it by the `guideStaysPut: true` that core's figure
    codec stores beside one. A figure in memory never holds that marker, so the bridge writes it
    for a `roll_away` whose `halfSashay` is false; until 2026-12-23 it did not, and a stay-put
    roll away in a Caller's Box record or a stored dance was danced as a trade *(user-ruled
    2026-12-22: "Carry the marker, accepting the one lost compile")*. The one is Pumpkin Spice
    Madness (Caller's Box #15045); `status.md`'s entry on this says what else moved, and what
    was not known when the choice was put. A dance still stored as a build before v41 stored
    it is read as an ordinary roll away, as before.
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** the `whom` pair must be resolvable within the h4. Positionally
  **orientation-agnostic** — the pair swaps wherever they stand.
- **effect:** **full position swap** of each `whom` pair (row & col). Role/number/couple-identity
  travel with each dancer.
- **normalization:** none.
- **facing (output):** **preserved** (a roll is a full 360° turn — dancers keep their direction).
- **interaction scope:** within the hands four.
- **with the shadows:** the shadows trade places and stand side by side as the couples the next
  figures dance with, so when the roll away is danced one band phase over (see "Shadows") the set
  **stays** in that phase instead of being handed back. *(Hudson's note on Roadkill, 2026-11-23:
  "after the roll-away, dancers are already standing with their shadows", rows 1 and 2 are a
  hands four with row 0 waiting out, and the right and left through after it is danced there; the
  hands fours follow the dancers, user-ruled 2026-11-24. Agent's call, 2026-12-04: only a roll
  away whose `whom` is `shadows`. Keeping the phase after every shadows figure gained the same 13
  dances and 5 more but lost 39; after any shadows figure that leaves each side line one lark and
  one robin only in its own phase, +17/-6.)*
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable).
- **note — the `who`/`whom` trap:** because `who` is inert here, naming the trading relationship in
  the **`who`** slot is not an error and does not refuse. `whom` silently keeps its `partners`
  default, the wrong pair trades, and the dance runs to completion landing somewhere plausible but
  wrong. *March for Andrea* arrived this way, read as `who: nextNeighbors` with no `whom`, and cost
  a Becket placement investigation before the record — not the engine — turned out to be at fault.
  When a record's `roll_away` names a relationship that is not `partners`, check which slot it is
  in.
- **sources:** ContraDanceVerifier `TryRollAway` / `DoRollAway` (full position swap of the pair,
  orientation-agnostic, FigureSimulator.cs:2506/2542); user (swap the `whom` pair; `who` /
  `halfSashay` are styling, which held until `halfSashay` gained the stay-put reading in
  taxonomy v41); CallersCompendium taxonomy `roll_away` MoveDef.

### `california_twirl`

- **summary:** Each `who` pair (default partners) **turns as a couple to face the opposite
  direction**, swapping sides in the process.
- **params** (meets CallersCompendium baseline `{who, beats}`):
  - `who` — dancer set, default `partners`. **The pair that twirls** — names the swapping pair
    (partners are row-mates in DI, column-mates in Becket).
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** the `who` pair must be resolvable within the h4 (a couple standing together).
- **effect:** two things happen together —
  1. **position swap** of each `who` pair (like `roll_away`/`box_the_gnat`: in DI a
     `(r,c0)↔(r,c4)` swap, in Becket a `(r0,c)↔(r1,c)` swap — defined as "swap the pair" so it
     generalizes across formations); and
  2. **facing reversal** — every twirling dancer flips to the opposite direction
     (Up↔Down, Across→↔Across←). This is the defining feature of the twirl.
  Role/number/couple-identity travel with each dancer.
- **normalization:** none — the swap + facing-reversal already lands the couple consistent with
  their new direction.
- **facing (output):** **reversed** (determinate: each dancer's prior facing flipped 180°). Where
  both dancers' facing is unknown (as after a circle or a petronella), a couple **across the set**
  ends facing **away from the ring it started in** (the band's top row up, its bottom row down),
  and a couple **on the sides** ends facing back **in** across the set (one in the centre column
  faces west). A couple with only one facing known is simply reversed. Applying the rule wherever
  facing is unknown, not only after a ring figure, is the agent's call. *(User-ruled 2026-12-06:
  "California twirls reverse facing, unless otherwise specified, so a twirl on the sides is often
  to face back in and a twirl across ends facing away from the ring you started in.")*
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable).
- **sources:** ContraDanceVerifier `TryCaliforniaTwirl` (swap each who-pair; partner/neighbor/
  default column-swap branches, FigureSimulator.cs:2595 — positions only, no facing); user
  (Option 1: swap the who-pair **and** reverse facing; the twirl turns the couple around).
  CallersCompendium taxonomy `california_twirl` MoveDef (also the model `star_through` mirrors).

### `star_through`

- **summary:** The same couple wheel as `california_twirl`, but the pair finishes facing **into
  the centre of their hands four** rather than reversed.
- **params** (meets CallersCompendium baseline `{who, beats}`):
  - `who` — dancer set, default `partners`. The pair that wheels.
  - `beats` — int, default 4.
- **preconditions:** the `who` pair must be standing together as a couple within the h4 —
  otherwise `unresolvableDancerSet`, exactly as `california_twirl` refuses.
- **effect:** positions are **identical to `california_twirl`** (swap the pair). Facing is where
  the two figures part company: both members finish facing the **same** direction, set toward the
  band centre on the axis **perpendicular to the couple's own axis**.
  - Row-mates (the DI case, a couple standing across the set) finish facing **along** the hall:
    `topRow → down`, otherwise `up`.
  - Column-mates (the Becket case, a couple standing along the set) finish facing **across**:
    `c0/c1 → acrossEast`, `c3/c4 → acrossWest`.
  This is the whole of *"ends facing into the centre of the hands four"* — a star through on the
  side ends facing across, and one across the set ends facing up/down as the dancers would when
  taking hands four. *(User-ruled, with both cases stated.)*
- **why it is stated as "perpendicular to the couple's axis" rather than per formation:** the
  facing outcome is a fact about **where the dancers are standing**, not about what the dance
  declared. `formation.type` never tracks the live arrangement (§3.2), so reading the couple's own
  axis is both simpler and correct in the mixed cases the declared type cannot describe.
- **undefined for a couple in the centre column:** `c2` has no near side, so there is no centre to
  face. No worked example puts a star through there, and the figure does not invent one.
- **normalization:** none beyond §8.5.4.
- **facing (output):** determinate, and **the same for both members** — unlike the twirl, where the
  two keep facing opposite ways.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** user worked example (*"behaves the same as a california twirl except facing ends
  into the center of the hands four"*, with the side and across cases spelled out).
  CallersCompendium taxonomy `star_through` MoveDef. ContraDanceVerifier models positions only
  and so contributes nothing to the defining half.

### `stand_still`

- **summary:** Dancers hold their position for the given beats. A **pure no-op / identity**.
- **params** (meets CallersCompendium baseline `{beats}`):
  - `beats` — int, default 8. Timing only; the Compendium accepts any in-domain beat count
    (no `goodBeats` constraint).
- **preconditions:** none.
- **effect:** none — positions, roles, numbers, couple-identity, and facing are all unchanged.
- **normalization:** none.
- **facing (output):** **preserved** (unchanged).
- **interaction scope:** within the hands four (vacuously).
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable).
- **sources:** CallersCompendium taxonomy `stand_still` MoveDef (`{beats}`, no goodBeats,
  render `stand still`); no ContraDanceVerifier handler (it falls through as a no-op); user
  (implement as a pure no-op).

### English country dance figures in place

- **summary:** `ecd_set`, `ecd_turn_single`, `ecd_honor`, `ecd_clap` and `ecd_siding`, which leave
  every dancer where they were. Contra records hold them because `compendium_core` reads such a
  line with its English country dance vocabulary (`ecdTaxonomy`). Built 2026-12-29 at the
  maintainer's request, as one operation (`EnglishInPlace`).
- **params:** who dances it, with or to whom, the side, the style, and whether a set goes to both
  sides are **not read**: nobody moves, so none of them can change the landing. Read, because they
  would move or turn a dancer, and **deferred** at parse time:
  - `ecd_set.where: forward` (a set moving toward the other dancer);
  - `destination` other than `place`, and any `endFacing`, on `ecd_turn_single` and `ecd_siding`.
    `originalPlaces` is deferred too, since it can mean where the dance started.

  *(The deferrals are the agent's calls. The alternative, taking the ending facing, was left
  because one Caller's Box dance states it.)*
- **preconditions:** none.
- **effect:** **identity** — no change to position / role / number / facing. A turn single is a
  walked loop back to place and facing, not a `turn_alone`.
- **normalization:** `preservesWaveOffsets`, as `stand_still`.
- **interaction scope:** within the hands four (vacuously).
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** CallersCompendium `ecdTaxonomy` MoveDefs and their glossary entries
  (`ecd_figure_definitions.dart`).

### `mad_robin`

- **summary:** An orbit **along the set** — each dancer circles the person in their column (up/down)
  while facing across, of the `do_si_do`/`shoulder_round` family. Ends **facing across the set**.
- **params** (meets CallersCompendium baseline `{who, travel, direction, whom, beats}`):
  - `who` — dancer set, default `ones`. The pair that steps **in front first**. On a whole/half
    `turn` it has no distinct positional effect (see effect); descriptive context. *(Compendium
    warns: a different concept from `whom` — do not conflate them.)*
  - `travel` — rotation, default `1.0`. Orbit amount (plays the role `circling` does for do_si_do).
  - `direction` — spin direction {`clockwise`, `counterclockwise`}, default **`unspecified`**
    (Compendium v20/#295). A *clockwise* mad robin begins with the left-hand person going in front.
    **Styling** for whole/half turns (180° lands opposite either way). `mirror` (v41) is a
    [mirror turn](#mirror-turns).
  - `whom` — dancer set, default **`unspecified`** (Compendium v20/#295). The pair you travel
    **around**. Descriptive; the along-set axis is already fixed by the effect below.
  - `beats` — int, default 6 (baseline good=[6, 8]).
- **preconditions:** column-mates resolvable within the h4.
- **effect:** by `turn` amount (same rule family as `do_si_do`/`shoulder_round`, axis = **along the
  set** / column-mates):
  - **whole** (integer, incl. default 1.0) → **no net position change** (orbit back to place).
  - **half** (half-integer) → swap each column-mate pair `(r0,c)↔(r1,c)` (verifier `SwapRowsSameCol`).
  - **quarter** (¼, ¾, 1¼…) with a stated `direction` → each dancer stays in its row and steps to
    the short-wave cell the §8.5.1 offset gives its row, facing across into the set: clockwise ¾
    takes the left-hand wave's cells, clockwise ¼ or 1¼ the right-hand wave's, and
    counter-clockwise mirrors that (fundamentals §8.5.6; agent's call, 2026-12-08, from Hudson's
    positions for 19531 and 15817). With no `direction` a quarter is **deferred**
    (`unsupportedParam`).
  Role/number/couple-identity travel with each dancer.
- **normalization:** none (facing is set directly — see below).
- **facing (output):** **across the set** (determinate, per user) — each dancer faces the opposite
  column: a `c0` dancer faces Across→, a `c4` dancer faces Across←.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable).
- **sources:** ContraDanceVerifier `TryMadRobin` (orbit along the set; full = no net change, half =
  `SwapRowsSameCol`, FigureSimulator.cs:2868); user (do_si_do-family along-set orbit; whole=no-op,
  half=column-mate swap, quarter deferred; **end facing is across the set**); CallersCompendium
  taxonomy `mad_robin` MoveDef.

### Mirror turns

- **summary:** Not a move: `mirror` in place of the `hand`, `shoulder` or `direction` of an
  `allemande`, `do_si_do`, `shoulder_round` or `mad_robin` (taxonomy v41, #2829). The two pairs of
  a hands four turn **opposite ways**, one couple going through the middle of the other: "neighbor
  mirror allemande 1½, ones split twos". Built as `MirrorTurn` around the plain figure
  (2026-12-29; the maintainer asked for mirror figures, and every rule below is the *agent's call*).
- **params:** the plain figure's own, and `center`, the couple going through the middle, default
  `unspecified`. A `center` of `firstCorners` or `secondCorners` is **deferred**, as is an
  `allemande` with the next or previous neighbours' role (`nextRole1s` and the like). A `gate`'s
  `mirror` is its own rule (`gate`, below).
- **sense:** each pair on a side line turns so that its `center` dancer moves into the set first:
  clockwise (a right hand or right shoulder) where that dancer is the upper of a pair on the c0
  line or the lower of one on the c4 line, counter-clockwise otherwise.
- **effect:** each pair ends where the plain figure by its own hand puts it.
  - **Whole and half turns** end in the same places as the plain figure, whatever `center` says or
    if it says nothing. They never stay in a short wave (`fundamentals.md` §8.5.15) and are not
    retried as one (§8.5.8), since both pairs of a wave hold the same hand.
  - **A quarter** brings the `center` couple into the middle of a line across the set, and **three
    quarters** the other couple (`fundamentals.md` §8.5.20). It is **refused** as deferred
    (`unsupportedParam`) unless both pairs of every hands four stand on the side lines, each with
    one `center` dancer, and turn opposite ways.
- **facing (output):** the plain figure's, by each pair's own hand. Where the sense is unknown on a
  whole or half turn (no `center`, or a pair that is not on a side line with one `center` dancer),
  a facing that depends on it is left open (`flexible`).

### `star_promenade`

- **summary:** A **ring rotation** of all four dancers around a central star (couples travel as a
  unit). Same swap-family shape as the orbit figures, but a full-ring rotation.
- **params** (meets CallersCompendium baseline `{who, travel, beats}`; the Compendium's
  `center` and `centerHand`, v41/#2789, are read into `centre` and `centreHand` below):
  - `who` — dancer set, default `role1s`. **The dancer you pick up on the side** (Compendium
    v26/#843 owner ruling — *not* the pair with a hand in the center). **Styling** for the
    whole/half cases (no distinct positional effect). Stated as `unspecified` (since v41: a Compendium
    ContraDB import, which knows the centre but not the pick-up, or any star promenade read
    without a subject) it is read as the default at a half or whole turn, where it places no
    one, and the figure is **deferred** at an odd quarter, where it decides the centre line.
    *(Agent's call, 2026-12-12; the quarter deferral follows a ring's unstated `places`.)*
  - `travel` — rotation, default `0.5`. Rotation amount.
  - *(no `hand`: the Compendium **removed** `star_promenade.hand` at v26/#843 — it described the
    center pair while rendering as though it qualified `who`. We accept `hand` only as an ignored
    legacy key, never as a determinant of the effect.)*
  - `beats` — int, default 4 (baseline good=[4]).
  - `centre`, `centreHand` — the role whose dancers join hands in the centre and the hand they
    join. A dance record may spell them `center` and `centerHand`, as the Compendium stores them;
    that spelling is read only for a role centre, and another is ignored, as before v41.
    The Caller's Box import fills them for "(WR)", "(ML)" and the like (taxonomy v41, #2789);
    before v41 it kept those as the note "role2s by the right in the center", which is not read
    *(user-ruled 2026-12-29)*. Absent unless the record states them. *(Agent's call, 2026-12-09; the params since #2789.)*
- **preconditions:** four dancers present in the h4; a quarter needs `centre` and `centreHand`, a
  partner `who`, and the couples on the side lines as column-mates or in the centre line.
- **effect:** by `turn` amount (ring O = `[(topRow,c0),(topRow,c4),(botRow,c4),(botRow,c0)]`):
  - **whole** (integer) → **no net position change**.
  - **half** (half-integer, incl. default 0.5) → **diagonal swap** `(r0,c0)↔(r1,c4)` and
    `(r0,c4)↔(r1,c0)` (180° rotation; direction-irrelevant). Verifier-confirmed.
  - **quarter** (¼, ¾, 1¼…) → with `centre` and `centreHand` stated, into or out of the long line
    down the centre, drawn compressed with each couple in one row (fundamentals §8.5.16, agent's
    calls from Hudson's Wave Turns sheet). Without them **deferred** (a 1-place rotation whose
    *direction* is undetermined: the Compendium removed the `hand` param at v26, and its
    `centerHand`, v41, is often unstated).
  Role/number/couple-identity travel with each dancer.
- **normalization:** none, except that a quarter out of the centre line bands the set one
  grouping over when its stars stand one row down, marking the couples left at the ends
  waiting out (§8.5.16).
- **facing (output):** **flexible** for a whole or half (a promenade faces its direction of travel;
  left undetermined). A quarter sets it: into the line, the way the couple travels; out of it,
  facing in.
- **interaction scope:** within the hands four; out of the centre line, with the couple in the
  adjacent row the facing pairs it with, which may be one grouping over.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable).
- **sources:** ContraDanceVerifier `TryStarPromenade` (4 dancers rotate around a star; half =
  diagonal/opposite-corner swap, whole = no-op, FigureSimulator.cs:3793); user (implement
  whole=no-op, half=diagonal swap, facing flexible); Hudson's Wave Turns sheet grids for the
  quarter (2026-12-08); CallersCompendium taxonomy
  `star_promenade` MoveDef.

### `arch_and_dive`

- **summary:** One couple raises an arch, the couple facing them ducks under it, and the two
  couples trade places along the set.
- **params** (meets CallersCompendium baseline `{who, beats}`):
  - `who` — dancer set, default `twos`. The couple that makes the arch. Descriptive; no
    positional effect.
  - `beats` — int, default 4.
- **preconditions:** none beyond a hands four.
- **effect:** the **row swap** of every hands four, `(r0,c) ↔ (r1,c)`. **User-ruled:** the
  prior verifier's unconditional row swap is correct, the one place its reading governs over
  ours (§1.1 waived by explicit confirmation).
- **from a line of four (user-ruled 2026-11-24):** the line **bends into a ring first**, then
  the couples trade. Callers often leave the bend unwritten ("in a line of four, go up the
  hall; ones arch, twos dive"). The two ends step forward into the row the line faces and turn
  to face the centres; the centres stay in the other row, facing the way the line did; the
  western half of the line takes the western column and the eastern half the eastern one
  *(that geometry is the agent's call)*. A line backing along the hall ("go up the hall
  (backwards)") faces the other way, so its ends step the other way; either way the swap
  then sends each couple on in the direction it faces. A line whose dancers do not all face
  one way along the hall cannot bend: it is swapped as it stands and raises `archFromLine`.
- **progression:** **user-ruled (2026-11-22): nothing is baked in.** Unlike the prior verifier,
  the figure carries the dance's progression only when the record flags it, or when the
  Caller's Box bridge assumes it there. The bridge assumes it by its ordinary last-figure rule,
  and, outside Becket, on an arch and dive **straight after a hall figure** (user-ruled
  2026-11-24: the bent line's arch and dive progresses; testing for any hall figure, whatever
  its ender or leaders, rather than for a line of four, is the agent's call). Assuming the progression on every arch was
  measured on the corpus before the 2026-11-22 ruling, and it did worse (2 dances gained,
  4 lost).
- **normalization:** none of its own.
- **facing (output):** preserved through the swap; both couples walk forward through. A bent
  line's ends turn to face the centres first (above).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (not its own progression: a flag adds the usual
  end-normalization).
- **known limit and lint (user-ruled 2026-11-23: keep the plain swap, warn):** the swap is
  unconditional, so after a figure that has already moved the couples along the set it can
  move them back. A line of four left by a hall figure now bends first (above), so the lint
  is raised only for a line that cannot bend. A ring left out of step with the bands (seen
  after a `circle` in the corpus) is not covered by the lint. On the corpus at `rubric`
  `11b1860a`, 115 dances stopped at this figure before it was built: 34 then compiled, 20
  compiled to the wrong progression (16 of those with the bridge assuming the arch is the
  progression), 59 refused at a later figure and 2 still named another unbuilt figure.
- **sources:** user rulings (row swap; 2026-11-22 on `who` and progression; 2026-11-23 on
  the lint; 2026-11-24 on the bend and its progression); ContraDanceVerifier row swap; CallersCompendium taxonomy `arch_and_dive` MoveDef (`who` default `twos`).

### `contra_corners`

- **summary:** The actives turn each other by the right, a corner by the left, each other
  again, and the other corner by the left. **User-ruled (2026-11-22): a full-phrase contra
  corners returns the actives to their partner's place, in the centre facing each other.**
- **params** (meets CallersCompendium baseline `{who, fraction, custom, beats}`):
  - `who` — dancer set, default `ones`. The actives.
  - `fraction` — `half` or `full`, default `full` (taxonomy v41, #2847; stored only while
    half). `full` dances as below. A `half` is **deferred**: the ruling fixes a full one's
    landing only, and dancing a half as a full would compare the wrong landing.
  - `custom` — free text, default `''`. The record's note on the variation ("same-role",
    "opposite-role", …). Carried for fidelity; it does not change the landing, since whichever
    corners are turned, they turn once around and end home.
  - `beats` — int, default 16 (8 for a half).
- **preconditions:** exactly one `who` pair in each hands four. Anything else is refused
  (`UnresolvableDancerSet`) rather than guessed. Where the pair stands is not checked: the
  ruling fixes the landing (each in the other's place), not the start.
- **effect:** the two actives in each hands four **swap places**; the corners do not move.
  *Worked check:* from the base ring `R1-A . . . L1-A / L2-B . . . R2-B`, ones active land
  `L1-A . . . R1-A / L2-B . . . R2-B`.
- **normalization:** none.
- **facing (output):** the two actives **face each other** (across the set when they stand in
  one row, along it when they share a column); the corners keep their facing. The grid does
  not hold "in the centre" as a separate place, so the actives sit in each other's side
  places.
- **interaction scope:** within the hands four for positions (the corners on the far
  diagonal turn once around and end home).
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **corpus note (2026-11-23, `rubric` at `11b1860a`):** 43 Caller's Box dances stopped at
  this figure before it was built; one still names another unbuilt figure. Of the other 42, 2
  compile. 33 refuse at a `swing` with `whoMismatch` (typically "ones swing" or "twos swing",
  which a side swing pairs by column while the actives stand across the set), 4 at this
  figure's own `who` check, and 3 at other figures.
- **sources:** user ruling 2026-11-22; CallersCompendium taxonomy `contra_corners` MoveDef. The
  prior verifier's `TryContraCorners` is a no-op and was not followed.

### `butterfly_whirl`

- **summary:** Two dancers side by side, arms around each other's backs, turn together about a
  point between them. It almost always follows a half `star_promenade`. **User-ruled
  (2026-11-22): nobody changes place.**
- **params** (meets CallersCompendium baseline `{who, direction, beats}`):
  - `who` — dancer pair, default `unspecified` (read as absent). The whirling pair. Validated
    (see preconditions), never used to move anyone.
  - `direction` — `clockwise` / `counterclockwise`, default `unspecified`. Styling; no
    positional effect.
  - `beats` — int, default 4.
- **preconditions:** **user-ruled:** each named pair must be standing side by side (adjacent),
  refused (`UnresolvableDancerSet`) otherwise. A pair that has just star-promenaded nearly
  always is. Note that this compiler's `star_promenade` does **not** itself check that its
  couples stand together (its only precondition is a whole or half turn), so this is the one
  adjacency guard on the pair. An unstated `who` names nobody and is not checked.
- **effect:** the identity. The half star promenade before it has already carried each couple
  to its new side, so the whirl only turns the pair to face in. Asked with evidence: on the
  Caller's Box mirror the no-move reading compiled 122 of the dances it unblocked, against 105
  for a reading that swaps the pair.
- **normalization:** none.
- **facing (output):** **flexible** (left as it was); facing is only ever a warning.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** user ruling 2026-11-22; CallersCompendium taxonomy `butterfly_whirl` MoveDef. The
  prior verifier's "no-op + reorient" agrees on position.

### `revolving_door`

- **summary:** The leaders star-promenade the dancers they carry across the set, drop them off,
  and turn on to meet someone new. **User-ruled (2026-11-22): the leaders effectively
  allemande once around, ending where they began, while the other pair trades places.**
- **params** (meets CallersCompendium baseline `{who, hand, whom, beats}`):
  - `who` — dancer set, default `role2s`. The leaders, who join hands in the centre.
  - `hand` — handedness, default `right`. Styling; no positional effect.
  - `whom` — dancer set, default `partners`. Whom the leaders carry. It does not change who
    trades places, but like any named set it picks the hands four: a `whom` reaching the next
    neighbours or the shadows re-bands the set first. (The Caller's Box import reads `who`,
    `hand` and `whom` from the steps written under a `Revolving door:`, 2026-12-05.)
  - `beats` — int, default 8.
- **preconditions:** exactly one `who` pair in each hands four, with two other dancers to carry;
  anything else (no leaders, or a `who` such as `partners` that names two pairs) is refused
  (`UnresolvableDancerSet`) rather than guessed. The leaders must stand on the **diagonal** of
  the hands four, since they join hands across its centre; leaders sharing a row or column are
  refused. *(Agent's call, not yet ruled; it changed no corpus outcome. Only on the diagonal
  does the net below equal the written-out promenade and allemande.)*
- **effect:** in each hands four, the two dancers who are not the `who` pair **swap places**;
  the `who` pair stays put. *Worked check:* from the base ring
  `R1-A . . . L1-A / L2-B . . . R2-B`, role2s leading land `R1-A . . . L2-B / L1-A . . . R2-B`,
  which is exactly a half `star_promenade` followed by a half role2s `allemande`, the way The
  Caller's Box writes the figure out.
- **normalization:** none.
- **facing (output):** unchanged (flexible).
- **interaction scope:** within the hands four (the one `who`/`whom` names).
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** user ruling 2026-11-22; Caller's Box decomposition ("star promenade 1/2; women
  allemande right 1/2"); CallersCompendium taxonomy `revolving_door` MoveDef.

### `give_and_take`

- **summary:** The `who` (taker/giver) draws the `whom` (taken) across to the taker's side; the two
  end as a **column couple** on the taker's side. Across couples → column couples.
- **params** (meets CallersCompendium baseline `{who, whom, give, beats}`):
  - `who` — dancer set, default `role1s` (choices role1s/role2s). **The taker/giver** — stays on
    their side.
  - `whom` — dancer set, default `partners`. **The taken** — crosses to the taker's column.
  - `give` — flag, default `true`. `false` = ContraDB "take-only". **Styling / beat-shaping only**
    (not a render token; no end-position effect).
  - `beats` — int, default 8 (baseline good=[4, 8]: 8 = give & take, 4 = take-only).
- **preconditions:** taker and taken must be **across the set** — same row, different column
  (matches verifier `CheckGiveAndTakeAcross`, fails otherwise). The moves must also leave every
  dancer in a cell of their own: two takers of one hands four on the **same side** would slide into
  each other's taken partner, and that is refused as `unresolvableDancerSet` rather than danced.
  *(User-ruled 2026-11-23: refused rather than crashing.)*
- **effect:** for each (taker `T` at `(r, cT)`, taken `K` at `(r, cK)`) pair:
  - **K (taken)** → `(r, cT)` — crosses into the taker's column, staying in the shared row.
  - **T (taker)** → `(r̄, cT)` — keeps their column, slides to the **free row** (`r̄ = 1-r`).
  Net: the taker's column holds the taken in the taker's original row and the taker in the free
  row → the couple is now **vertical** on the taker's side. Role/number/couple-identity travel with
  each dancer.
  - *Worked example* — "Larks give & take partner" from improper: start
    `(r0,c0)=Robin1,(r0,c4)=Lark1 / (r1,c0)=Lark2,(r1,c4)=Robin2` →
    `(r0,c0)=Lark2,(r0,c4)=Robin1 / (r1,c0)=Robin2,(r1,c4)=Lark1` (c4 = couple 1, c0 = couple 2).
- **normalization:** none (positions set directly by the rule).
- **facing (output):** **flexible for now** (the couple is set to swing; determinate facing to be
  refined if needed).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable).
- **sources:** user (explicit permutation: taker keeps column + slides to free row, taken crosses
  into taker's column in the shared row; across couples → column couples); ContraDanceVerifier
  `TryGiveAndTake`/`DoGiveAndTake`/`CheckGiveAndTakeAcross` (across precondition; giver stays, taken
  to giver's side — modeled as an overlap we resolve to the free-row rule, FigureSimulator.cs:2377);
  CallersCompendium taxonomy `give_and_take` MoveDef.

### `pull_by`

- **summary:** A hand pass selected either by dancer relationship (`who`) or by
  axis (`where`). The selected dancers pull past each other and **swap
  positions**. Taxonomy v35 consolidated the former `pull_by_dancers` and
  `pull_by_direction` moves into this canonical move; both old ids remain
  accepted as migration aliases.
- **params** (meets CallersCompendium baseline
  `{who, where, balance, hand, beats}`):
  - `who` — dancer set, default `unspecified`. When stated, the pair that pulls
    by and swaps.
  - `where` — direction, default `unspecified`. Used when `who` is absent:
    `along` swaps rows and `across` swaps columns.
  - `balance` — flag, default `false`. Styling; **no end-state effect**.
  - `hand` — handedness, default `right`. Styling; no position effect. `mirror`
    (v41), the two pairs pulling by opposite hands, is read as `pass_through`'s
    is.
  - `beats` — int, default 2 (baseline good=[2, 4]).
- **preconditions:** a stated `who` must resolve to adjacent dancers able to
  pass; a direction-selected pull-by requires an along/across axis.
- **effect:** with `who`, swap each selected pair. Otherwise swap along
  `where`: `along` = `(r0,c)↔(r1,c)` and `across` =
  `(r,c0)↔(r,c4)`. A bare canonical move is deferred because v35 deliberately
  leaves both selectors `unspecified`; only the legacy aliases imply defaults.
- **normalization:** none.
- **facing (output):** **preserved**.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no by itself — progression only via the explicit
  `progression` flag.
- **sources:** ContraDanceVerifier `TryPullBy` (pair or axis swap,
  FigureSimulator.cs:3575); user (swap the selected pair or axis; hand/balance
  styling; facing preserved); CallersCompendium taxonomy v35 `pull_by` MoveDef
  and migration aliases.

### `cross_trails`

- **summary:** A compound pass — pass `who` in `where` (across), then pass `who2` along — netting a
  **diagonal swap**. Ends facing along the set (out), per the final pass-along.
- **params** (meets CallersCompendium baseline `{who, where, shoulder, who2, beats}`):
  - `who` — dancer set, default `partners`. Who you pass on the first (across) pass. **Descriptive**
    (doesn't change the permutation).
  - `where` — direction, default `across`. Axis of the first pass. **Canonical/default `across`**;
    other values (`along`) degenerate to a no-op and are **deferred / out-of-scope**.
  - `shoulder` — shoulder, default `right`. Dialect/styling; **not a render token, no effect**.
  - `who2` — dancer set, default `neighbors`. Who you pass on the second (along) pass. **Descriptive**.
  - `beats` — int, default 4 (baseline good=[4]).
- **preconditions:** four dancers present (both passes need partners along each axis).
- **effect:** pass across (column swap) ∘ pass along (row swap) = **diagonal swap**:
  `(r0,c0)↔(r1,c4)` and `(r0,c4)↔(r1,c0)` (each dancer to the diagonal-opposite corner;
  positionally = `right_left_through` across / `star_promenade` half). Role/number/couple-identity
  travel with each dancer.
- **normalization:** none (facing is set directly by the pass-along — see below).
- **facing (output):** **determinate, from the final pass-along** (per user): each dancer faces the
  direction they traveled in the along-pass — a dancer **ending in row 0 faces Up**, **ending in row
  1 faces Down** (facing out along the set).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no by itself — progression only via our explicit `progression` flag.
- **sources:** ContraDanceVerifier `TryCross` "cross trail through" (pass partner across + pass
  neighbor along = diagonal swap, `SwapPos(M1,M2)`+`SwapPos(W1,W2)`, "same as R&L through across",
  FigureSimulator.cs:3468); user (Option 1 diagonal swap; **facing = the output facing from the
  pass-along**); CallersCompendium taxonomy `cross_trails` MoveDef.

### `zig_zag`

- **summary:** In a Becket-style line, dancers **weave along the set**, passing an oncoming couple
  by the given shoulder ("zig") — a single along-the-set pass. (Also called *weave the line*.)
- **params** (meets CallersCompendium baseline `{who, slide, ender, beats}`; taxonomy v41 adds
  `places` and `destination`, below):
  - `who` — dancer set, default `partners`. Descriptive/actor context (who weaves together);
    **no end-position effect**.
  - `slide` — enum {`left`, `right`}, default `left`. Which shoulder starts the weave; **no
    end-position effect** (styling), except with `ender: allemande`, where it decides which half
    of the set each couple of the two-faced line ends on.
  - `ender` — enum {`none`, `ring`, `allemande`}, default `none`. What the weave leads into. The
    ring or allemande itself is expressed as a **separate figure** (consistent with our "don't
    bake in follow-ons" stance). `ring` has **no end-position effect**. `allemande` ends the weave
    in a **two-faced line** in each hands four (user-ruled 2026-12-04, Hudson's positions for
    Boys from Brooklyn; see `docs/fundamentals.md` §8.5.12). The Caller's Box import
    writes the ender for "form two-faced line" (2026-12-29); a weave imported before keeps the
    clause as a note, which is not read *(user-ruled 2026-12-29)*.
  - `beats` — int, default 6 (baseline good=[6]).
  - `places` (taxonomy v41, #2705) — int 1–5, default 1, or half a place, `0.5` (#2919, a
    "veer": one slide and no zag). `1` compiles, and so does `2` on a top-level weave flagged as
    the progression of a dance that progresses more than once: two progressions, danced as two
    passes (`docs/fundamentals.md` §10.17, from Hudson's note on Weaving Together, 2026-12-21).
    Any other longer weave, a two-place one with an ender, or a veer is refused as **deferred**
    (`dance_json.dart`) rather than compiled as one pass.
  - `destination` (taxonomy v41) — dancer set, default `unspecified`. Who the weave ends up
    facing. **No end-position effect** here; the Caller's Box bridge reads a one-place weave to
    `nextNeighbors` as the progression, as it reads a note clause "to N2"
    (`callersbox_source.dart`).
- **preconditions:** dancers stand along the set (a completed h4). Orientation-agnostic for the
  baseline swap.
- **effect:** **single row swap** within each side column — `(r0,c) ↔ (r1,c)` for all dancers
  (one along-the-set pass; **identical net permutation to `pass_through` `dir:along`**).
  Role/number/couple-identity travel with each dancer.
  - **Note:** the effect above is one pass. A flagged weave of `places: 2` is two progressions,
    each pass danced as its own (`ZigZag.progressionSteps`): outside a Becket set each is the
    one-place weave; in a Becket set the first sends the end rows out with their two dancers
    trading sides and the second brings them back in (`docs/fundamentals.md` §10.17). Upstream's
    `places` param (taxonomy v41; the number of couples woven past — odd = net row swap, even =
    net zero, per the verifier's couple-pass model) allows more, which stays deferred.
  - With `ender: allemande`, each hands four's two couples then stand side by side in a
    two-faced line: the couple in the band's bottom row on the west half (`c0`, `c1`) and the top
    row's on the east half (`c3`, `c4`) for `slide: left`, the reverse for `slide: right`.
  - In a Becket set, as a last resort, the weave can instead re-band the set as a slide does,
    sending a couple alone at an end out (`docs/fundamentals.md` §8.5.14).
- **normalization:** none — a weave/pass lands dancers back-to-back, not re-normalized.
- **facing (output):** **flexible** (baseline; excluded from equality per D4). The single pass
  preserves travel direction along the set.
- **interaction scope:** within the hands four. **Progression is not baked in** — like
  `pass_through dir:along`, it only moves to new neighbors when it carries `progression:true`.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5; the along pass + `progression:true` weaves to new
  neighbors). Carried via our per-invocation flag.
- **sources:** ContraDanceVerifier `TryWeaveTheLine` (synonym; couple-passes from N/S text
  annotations → odd swaps = row swap `d.Row = 1-d.Row`, even = no change; default fallback
  `swaps=1` = single row swap, FigureSimulator.cs:2257); user (Option 1: net = single along-the-set
  row swap **for now**, with a couple-count param possible later); CallersCompendium taxonomy
  `zig_zag` MoveDef.

### `turn_alone`

- **summary:** Each `who` dancer **turns around individually** (180° in place) to reverse the
  direction they face — no position change.
- **params** (meets CallersCompendium baseline `{who, custom, beats}`):
  - `who` — dancer set, default `everyone`. Which dancers turn; **no position effect**.
  - `custom` — free-text, default `''`. Descriptive embellishment (like `contra_corners`' text);
    **no structured effect** — the canonical turn-alone is a 180° reverse.
  - `beats` — int, default 4 (baseline range 0–4).
- **preconditions:** none (orientation-agnostic; any completed h4).
- **effect:** **position unchanged.** Each `who` dancer's **facing reverses 180°**
  (Up↔Down, Across→↔Across←) — the same facing reversal as `california_twirl`.
  Role/number/couple-identity unchanged.
  - **⚠️ inside a line of four**, "position unchanged" means **column slots** are preserved; the
    line still **migrates rows**, because a line's row is facing-derived (§8.1 of
    `fundamentals.md`). Reversing facing therefore moves the line between its h4's upper and
    lower row while leaving every dancer in the same slot — which is exactly what makes the
    line come back **inverted** relative to the new direction. See the `turnAlone` ender of
    `down_the_hall`.
- **normalization:** none (no slot change to normalize) — and in a line, deliberately **none**:
  the inverted result is physically correct and must not be re-normalized (§8.1).
- **facing (output):** **reversed** (determinate: each `who` dancer flipped 180°).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable; a pure turn).
- **sources:** ContraDanceVerifier `TryTurnAlone` ("Individual 180° turn. No position change." — in
  a line flips travel direction, positionally inert otherwise, FigureSimulator.cs:3070); user
  (implement as facing-only 180° reverse, no position change, `custom` descriptive); CallersCompendium
  taxonomy `turn_alone` MoveDef.
- **note:** facing is excluded from equality (D4), so this is a **no-op for the equality check** but
  it **updates tracked facing**, which downstream figures read (e.g. `pass_through`'s
  `facingPrecondition` warning). Since facing is never fatal, a missing `turn_alone` costs a
  warning rather than a refusal — but it is still the difference between a dance that reads
  correctly and one that quietly implies an uncalled turn.

### `figure_8`

- **summary:** The `who` couple weaves a figure‑eight path around the stationary other couple. A
  **full** 8 returns everyone home; a **half** ends the two actives swapped within their own row.
- **params** (meets CallersCompendium baseline `{who, where, lead, fraction, beats}`):
  - `who` — dancer set, default `ones`. The active couple that weaves.
  - `where` — enum {`none`, `above`, `below`, `across`}, default `above` (`none` until taxonomy v38). Which way the loop is
    traced first; **path/styling only — no net effect** on the half's landing. `across` is
    **deferred** (degenerate/out of scope).
  - `lead` — dancer set, default `onesRole2` (choices onesRole1/onesRole2/twosRole1/twosRole2).
    Which single dancer leads the weave; **descriptive — no net effect**.
  - `fraction` — default `half`. `half` (0.5) = one loop; `full` (1.0) = complete 8.
  - `double` — flag (taxonomy v39), stored only while true: both couples weave. **Deferred**; it is
    refused rather than ignored, since ignoring it would dance a single figure 8.
  - `beats` — int, default 8 (baseline: `half`→8, `full`→16).
- **preconditions:** a completed h4 (the `who` couple weaves around the other, stationary couple).
- **effect:**
  - `half:full` (1.0) → **no‑op** (actives trace the whole 8 and return home; inactives never move).
  - `half:half` (0.5) → **swap the two dancers of the `who` couple** with each other, **within their
    own row**: DI `ones` → `(r0,c0)↔(r0,c4)`; `twos` → `(r1,c0)↔(r1,c4)`. Generalizes to "swap the
    who‑couple's two members" (Becket column‑mates → a row swap within their column).
  - The other (inactive) couple **does not move**. Role/number/couple-identity travel with each dancer.
- **normalization:** none — the actives land swapped in place; inactives untouched.
- **facing (output):** **flexible** (excluded from equality per D4).
- **interaction scope:** within the hands four. **Progression is not baked in** — a figure 8 returns
  the actives to their own row (no new-neighbor move); progression only via our explicit flag.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline `progressionCapable:false`; the figure returns actives to
  their row).
- **sources:** ContraDanceVerifier `TryFigureEight` (full = "return to place — no‑op"; half = named
  pair swaps positions, `ones`→`SwapPos(M1,W1)`; `dir`/`lead` ignored, FigureSimulator.cs:3540); user
  (worked-through geometry confirmed: half lands actives swapped within their own row, no
  progression; `dir`/`lead` descriptive, `across` deferred); CallersCompendium taxonomy `figure_8`
  MoveDef.

### `poussette`

- **summary:** Two couples join hands and push/pull each other as units around a shared center. A
  **full** poussette returns home; a **half** trades the two couples' places.
- **params** (meets CallersCompendium baseline `{who, whom, fraction, direction, beats}`):
  - `who` — dancer set, default `role1s` (`ones` until taxonomy v38). One of the two couples that
    poussette.
  - `whom` — dancer set, default `neighbors`. The other couple (the one `who` poussettes with).
  - `fraction` — default `half`. `half` (0.5) = trade places; `full` (1.0) = full box home.
  - `direction` — spin direction, default `clockwise`. **Irrelevant for a half** (180° lands the same
    either way); would only matter for quarter turns (deferred).
  - `beats` — int, default 6 (baseline is a range: half→6–8, full→12–16; not list-encodable).
- **preconditions:** the two couples (`who` + `whom`) resolvable within the h4 (DI: couple 1 = row 0,
  couple 2 = row 1).
- **effect:**
  - `half:full` (1.0) → **no‑op** (couples orbit fully and return home).
  - `half:half` (0.5) → **swap the two couples** = **row swap** `(r0,c) ↔ (r1,c)` for all four
    dancers (columns preserved; same net permutation as `pass_through` `dir:along`).
  - **Quarter / ¾ turns are deferred** (like `star_promenade` without a stated centre).
  - Role/number/couple-identity travel with each dancer.
- **normalization:** none — a half lands the couples swapped end‑for‑end.
- **facing (output):** **flexible** (excluded from equality per D4).
- **interaction scope:** within the hands four. **Progression is not baked in** — only via our
  explicit `progression` flag.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5; the half's along-set couple trade + `progression:true`).
- **sources:** ContraDanceVerifier `TryPoussette` (standard: full = no‑op; half = `SwapRows(M1,M2)`
  + `SwapRows(W1,W2)` = global row swap; quarter/¾ approximated via circle rotation; draw poussette =
  circle, FigureSimulator.cs:3935); user (implement half = swap the two couples / row swap, full =
  no‑op, `turn` irrelevant for half, quarters deferred, facing flexible); CallersCompendium taxonomy
  `poussette` MoveDef.

### `facing_star`

- **summary:** Two facing couples put a hand in and rotate as a four‑person star. Identical
  mechanics to `star`/`circle`, parameterized by `turn` + `places`.
- **params** (meets CallersCompendium baseline `{who, direction, places, beats}`):
  - `who` — dancer set, default `ones`. **Descriptive** — a star is always four hands; all four
    dancers rotate (matches the verifier ignoring `who`).
  - `direction` — spin direction, default `clockwise`. Sets rotation direction:
    `clockwise` = star `hand:right` / circle‑left; `counterclockwise` = star `hand:left` /
    circle‑right.
  - `places` — int [1–10], default 3. Position‑steps around the ring; effective = `places mod 4`.
  - `beats` — int, default 8 (baseline good=[8]).
- **preconditions:** none — no required input facing (a **Flexible** input is accepted).
- **effect:** identical ring rotation to `star`/`circle` over the clockwise corner ring
  `O = [ (topRow,c0), (topRow,c4), (botRow,c4), (botRow,c0) ]`, with `p = places mod 4`:
  - `turn=clockwise` ⇒ `new[O[k]] = old[O[(k−p) mod 4]]`,
  - `turn=counterclockwise` ⇒ `new[O[k]] = old[O[(k+p) mod 4]]`.
  - All `places` are representable (the ring uses only corner cells c0/c4; middle columns stay
    empty). Role/number/couple-identity travel with each dancer.
- **normalization:** none (same as `star`/`circle`).
- **facing (output):** **Flexible** (like `star`/`circle`) — resolved by the following figure.
  Implemented on the same footing, full turns exempt.
- **interaction scope:** within the hands four — no cross-h4 interaction; waiting-out couples are
  never involved.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes — `progression:true` runs the §10.2 end-normalization after the
  rotation.
- **sources:** ContraDanceVerifier `TryStar` (handles "star left/right" **and** "facing star
  cw/ccw" with identical ring rotation over `cwOrder`, rotates all four, `who` ignored; facing star
  CW = star right = clockwise, CCW = star left, FigureSimulator.cs:1299); user (implement mirroring
  `star`, `turn` sets direction, `places` mod 4, all four rotate, Flexible facing); CallersCompendium
  taxonomy `facing_star` MoveDef.

### `square_through`

- **summary:** A chain of pull‑bys, alternating between the `who` pair and the `who2` pair, turning
  to face a new dancer after each pull. `places` = number of pull‑bys.
- **params** (meets CallersCompendium baseline `{who, who2, balance, hand, places, beats}`):
  - `who` — dancer set, default `partners`. The **first / odd** pull‑by relationship, and it
    chooses the first axis: the axis its pairs stand on (DI: partners are **across** → column swap;
    neighbors are **along** → row swap).
  - `who2` — dancer set, default `neighbors`. The **even** pull‑by relationship. Descriptive.
  - `balance` — flag, default true. Optional balance lead‑in; **styling / beats only**.
  - `hand` — handedness, default right. Which hand pulls; **no position effect** (styling).
  - `places` — int [1–10] (typically 2–4), default 2 (4 until taxonomy v38). Number of pull‑bys; effective net =
    `places mod 4`.
  - `beats` — int, default 8 (taxonomy v38; 16 before; good=[8, 16]).
- **preconditions:** a completed h4 with dancers facing to begin the first pull‑by (DI, partners
  first: facing across).
- **effect:** alternate pull‑bys starting on the axis the `who` pairs stand on, then the other
  axis, repeating. *(User-ruled 2026-12-04, on The Zen of Dance 10820, "Square through 3
  (NL;PR;NL)": the first pull-by is with neighbours, so it goes along, across, along.)* *(Agent's
  calls: the axis is read from where the `who` pairs stand, as `circular_hey` does, not from
  `who`'s name; it is read once for the whole set, and is along only when every `who` pair in a
  hands four stands in one column, otherwise across, as before: when `who` pairs nobody, when a
  pair stands diagonally (a role set in DI), or when the bands disagree. An unstated `who` is
  partners and is read the same way, since omitting a default must dance as stating it. The pairs are only
  looked at, so a shadows pairing that would strand dancers does not refuse the figure. Corpus at `rubric` `932a7697`: +17/−0
  compiling, 3 of them core; 14256 moves from a refusal to a mismatch and 17750 to a deferred hey
  length.)* Net by `p = places mod 4` (verified by hand‑trace), with the `who` pairs across:
  - `p==1` → **column swap** `(r,c0) ↔ (r,c4)`.
  - `p==2` → **diagonal swap** (column swap + row swap): each dancer to the opposite corner.
  - `p==3` → **row swap** `(r0,c) ↔ (r1,c)`.
  - With the `who` pairs along, `p==1` and `p==3` trade: one pull‑by is the row swap, three the
    column swap. `p==2` and `p==0` land the same either way.
  - `p==0` (e.g. `places=4`) → **no‑op** (dancers return home).
  - Role/number/couple-identity travel with each dancer. All outcomes are corner‑preserving.
- **normalization:** none.
- **facing (output):** **flexible** (excluded from equality per D4; dancers end facing out/along
  depending on parity).
- **interaction scope:** within the hands four. **Progression is not baked in** — only via our
  explicit `progression` flag.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5).
- **sources:** ContraDanceVerifier `TrySquareThrough` (default: `swapCols = count%4 ∈ {1,2}`,
  `swapRows = count%4 ∈ {2,3}`, alternating across/along, FigureSimulator.cs:3127); user (implement
  alternating col/row pull-bys, net by `places` mod 4, hand/balance styling, facing flexible) +
  hand-trace confirmation (square through 4 returns home; 2 = diagonal); CallersCompendium taxonomy
  `square_through` MoveDef.

### `cast`

- **summary:** Dancers turn out, away from the middle of the set, and travel around the outside
  to a new place. "Cast off" is a cast down one place (the importer's reading, `compendium_core`).
- **params** (meets CallersCompendium baseline `{who, direction, places, whom, destination,
  beats}`; every default is `unspecified`):
  - `who` — dancer set. The casters, named by membership: `ones`, `twos`, `role1s` or `role2s`.
  - `direction` — `up`, `down`, `left` or `right`. Only `up` and `down` are built.
  - `places` — int. How many places the casters move. Only 1 is built.
  - `whom` — dancer set. Whom the casters go around. **Descriptive**: the dancers in the
    caster's path are the ones passed.
  - `destination` — a stated endpoint (`place`, `top`, `bottom`, …). Deferred.
  - `beats` — int, default 4.
- **preconditions:** casters named, `direction` up or down, `places` stated and equal to 1, no
  `destination`; anything else is deferred (`UnsupportedParam`). A `who` naming pairs rather
  than members (`partners`, `neighbors`, `everyone`, or a distance set such as
  `nextNeighbors`) is refused (`UnresolvableDancerSet`), unless the engine's reach check
  refuses a distance set first; `shadows` is deferred at parse time. In every active hands four, each caster must have a dancer beside it
  in its column, in the cast's direction, who is not casting too (`UnresolvableDancerSet`
  otherwise).
- **effect (user-ruled 2026-11-23):** the casters move `places` places up or down the set, and
  each dancer they pass steps one place the other way. For the one place that is built, the
  caster and the dancer beside it in its column, inside its own hands four, trade rows.
  - *Worked check:* from the base ring `R1-A . . . L1-A / L2-B . . . R2-B`, ones cast down one
    land `L2-B . . . R2-B / R1-A . . . L1-A`.
  - **Agent's calls, not ruled:** the cast is danced in the active hands fours only, like
    every other figure, so a couple standing out at an end neither casts nor is passed. A cast
    of two or more places is deferred: it would cross into the next hands four, and in an
    ordinary duple set every ones couple casting at once would pass the same dancers. In
    Becket the ones share a column, so a `ones` or `twos` cast is refused (each would pass a
    caster).
- **normalization:** none.
- **facing (output):** **flexible** for everyone who moved; casting turns the casters out and
  around, and the dancers stepping along turn to follow.
- **interaction scope:** within the hands four (the caster's column).
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (not its own progression).
- **corpus note (2026-11-23, `rubric` at `2bf7a0e1`):** 202 Caller's Box dances stopped at
  this figure before it was built. None compiles yet. 192 refuse before the cast: 147 at a
  `down_the_hall` led by part of the set (144 `who: ones`, 2 `role1s`, 1 `partners`; deferred),
  34 at a `swing`, 10 at `form_short_waves` and 1 at a `two_hand_turn`. 6 refuse at the cast
  itself (5 casts of two places, 1 cast right). 4 refuse at a later hall figure led by part of
  the set (`who: ones` twice, `who: twos`, `moving: center`). The in-scope denominator grows
  (4,506 to 4,539) because these dances are no longer stopped by a deferred move.
  Hall figures led by part of the set were built next; what that unblocked is in `status.md`.
- **sources:** user ruling 2026-11-23 ("casters move N, passed couples step 1"; left/right,
  "back" and unnamed casts refuse for now); CallersCompendium taxonomy `cast` MoveDef and figure
  definition.

### `dolphin_hey`

- **Rubric:** a **no-op**: everyone ends where they started *(user-ruled 2026-12-05, Hudson: "a
  full dolphin hey is a no-op")*. The taxonomy gives `dolphin_hey` no length, so every one is
  read as full; `who`, `whom` and `shoulder` decide who weaves where, not where anyone ends, and
  are not read (agent's call).
- **A half dolphin hey**, should one ever be offered as a structured figure, "swaps the two
  dancers not specified as the who pair" *(user-ruled 2026-12-05)*. Nothing is built for it,
  at Hudson's request; the ruling is kept here and on `DolphinHey`.
- **params:** `who`, `whom`, `shoulder` and `beats` are accepted and not read (above).
- **preconditions:** none; it never refuses.
- **effect / facing (output):** none; every dancer keeps cell and facing.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no: a figure that moves nobody cannot carry a progression (agent's
  call).

### `circular_hey`

- **summary:** A square through without hands (also "square hey"): the four dancers of a ring
  weave around it, passing alternate shoulders. `changes` counts the passes.
- **params** (meets CallersCompendium baseline `{who, changes, shoulder, who2, where, beats}`):
  - `who` — dancer set, default `neighbors`. The pairs that pass first.
  - `changes` — int [1–10], default 4. Number of passes; effective net = `changes mod 4`.
  - `shoulder` — side, default right. The first pass's shoulder; **no position effect**.
  - `who2` — dancer set, default unspecified. The pairs that pass second. **Checked, not
    moved by**: when stated (and `changes` ≥ 2) it must name the two pairs standing on the
    other axis after the first pass, or the figure refuses (`WhoMismatch`). A `who2` reaching
    another hands four (`nextNeighbors` and the other distance sets, `everyone`) is deferred
    (`UnsupportedParam`), and `shadows` is deferred at parse time: only `who` chooses the band
    phase.
  - `where` — direction, default `across`. **Descriptive**, and not linted: the first axis is
    read from where the `who` pairs stand, because the Caller's Box records almost never state
    `where` and the import fills `across` even where neighbours stand along the set, so a
    contradiction warning would fire on ordinary records.
  - `beats` — int, default 12 (taxonomy v36 maps changes to beats: 1→2, 2→4, 3→8, 4→12, 5+→16).
- **preconditions:** `changes` ≥ 1 (`UnsupportedParam` otherwise). In every hands four,
  exactly two `who` pairs, each standing along the set (one column) or each across it (one
  row), the same way in every band. Anything else (`everyone`, one pair, a diagonal pair, a
  mix) is refused (`UnresolvableDancerSet`). So `who: ones`, `twos` or a role set, which name
  one pair, are refused rather than read as implying the other pair *(agent's call)*.
- **effect:** each change swaps the two dancers passing, as a pull-by does. The `who` pairs pass
  first, on the axis they stand on, then the other pairs of the ring on the other axis,
  alternating. Net by `p = changes mod 4`:
  - `p==1` → the swap on the first axis (neighbours in duple improper: **row swap**).
  - `p==2` → **diagonal swap**: each dancer to the opposite corner.
  - `p==3` → the swap on the second axis (neighbours first: **column swap**).
  - `p==0` (the full circuit) → **no-op**.
  - *Worked check:* from the base ring `R1-A . . . L1-A / L2-B . . . R2-B`, neighbours first,
    3 changes land `L1-A . . . R1-A / R2-B . . . L2-B`. In Becket, where neighbours stand
    across, the first pass is the column swap.
- **normalization:** none.
- **facing (output):** one change keeps facing, since everyone walked straight through. More
  changes leave it **flexible**: each pass turned the dancers to face the next, which is
  `square_through`'s contract too.
- **interaction scope:** within the hands four (a named reach such as `nextNeighbors` re-bands
  first, as for any named set).
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (not its own progression).
- **corpus note (2026-11-23, `rubric` at `5f683503`):** 10 Caller's Box dances stopped at this
  figure before it was built. 6 now compile. One refuses before the hey is reached. The other 3
  (4099, 4101, 18890) dance a full-circuit hey and then refuse at the very next figure, an
  `N2` swing or mad robin, with a `nextNeighbors` `whoMismatch`. Why is not yet diagnosed.
- **sources:** CallersCompendium taxonomy `circular_hey` MoveDef and its figure definition ("a
  square through without hands … four brings everyone home"); **the agent's reading
  (2026-11-23), not yet ruled**: each change is a swap with the dancer passed, the axis is read
  from the formation, `shoulder` and `where` move nobody, and `who2` is checked.

### `pass_by`

- **taxonomy v40:** no longer a move of its own but an alias of `pass_through` pinning `passType:
  by`, which means `who: neighbors` and `where: unspecified` by an omitted param
  (`MoveAlias.defaultParams`, applied at parse time as core's `effectiveParams` applies it, also
  when a stated value routes the figure to `pass_through`). It is built as below. A pass by
  stating a direction, or with `who` unstated (as core writes when it re-routes a pass through
  that left `who` out), is **deferred** *(agent's calls, 2026-11-24, at the sync)*.
- **summary:** A shoulder pass — the `who` pair walk forward and **pass by (given shoulder),
  swapping positions**. The shoulder-named twin of `pull_by` (hand-named).
- **params** (meets CallersCompendium baseline `{who, shoulder, beats}`):
  - `who` — dancer set, default `neighbors`. **The pair that passes by** (swaps).
  - `shoulder` — enum {`left`, `right`, `mirror`}, default `right`. Which shoulder passes;
    **styling**, no position effect. `mirror` as `pass_through`'s.
  - `beats` — int, default 2 (baseline good=[2]).
- **preconditions:** the `who` pair must be resolvable and facing to pass (along their axis).
- **effect:** **swap each `who` pair** (default neighbors → column-mates → row swap in DI; partners
  → column swap). Generalizes to "swap the who pair." Role/number/couple-identity travel with each
  dancer.
- **normalization:** none — dancers pass through to a back-to-back / passed arrangement.
- **facing (output):** **preserved** (you walk forward past the other dancer).
- **interaction scope:** within the hands four. **Progression is not baked in** — only via our
  explicit `progression` flag (same stance as `pass_through` / `pull_by`).
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5; the along pass + `progression:true`).
- **sources:** ContraDanceVerifier `TryPass` (named pair → `SwapPos`: `ones`→M1/W1, `women`→W1/W2,
  `partner`→partner swap, FigureSimulator.cs:3634 — no dedicated `pass_by` handler); user (implement
  as the shoulder-pass twin of `pull_by`: swap the `who` pair, `shoulder` styling, facing
  preserved); CallersCompendium taxonomy `pass_by` MoveDef.

### `gate`

- **summary:** Two dancers join hands; one **backs up** while the other **walks forward**, so the
  pair **orbits about their joined hands**. A half turn lands each gating pair swapped. (Unified
  figure as of CallersCompendium v22 — the former `rotation_gate` was folded into this move and is
  **not** modeled separately.)
- **params** (meets CallersCompendium baseline
  `{who, whom, pair, direction, travel, endFacing, beats}`):
  - `who` — dancer set. **The side that extends a hand and backs up** (the pivot / inside of the
    arc). **Descriptive** for net position on a whole or half turn (see effect).
  - `whom` — dancer set. **The side that walks forward** (the outside of the arc). **Descriptive**
    for net position on a whole or half turn. On a fractional `mirror` gate the forward dancer
    (`whom`, or the one not in `who`) **decides the sense** (see effect).
  - `pair` — dancer relationship, a `who`-style value (e.g. `neighbors`, `partners`,
    `role1s`/`role2s`). A **third axis**: the *pairing the gate is danced with*, not which side
    moves. **Selects the gating pairs** on a whole or half turn — see effect. Optional; when
    absent the default pairing applies. On a fractional gate the shape fixes the pairs and `pair`
    is only checked against them.
  - `direction` — enum {`clockwise`, `counterclockwise`, `mirror`}. `mirror` = a two-couple gate in
    which the roles rotate in **opposite** senses (this is why it is not a plain spin direction).
    **No net-position effect** for whole or half turns (a 180° rotation lands the same either way).
  - `travel` — amount of rotation. Drives the whole effect.
  - `endFacing` — enum {`up`, `down`, `in`, `out`, `along`}. **Stored data** (see facing).
  - `beats` — int, default 8.
- **preconditions:** the gating pairs must be resolvable — every `who`-side dancer must have exactly
  one `whom`-side dancer under the operative pairing, and the two must be adjacent (share a row or a
  column). Otherwise `UnresolvableDancerSet`.
- **effect:** first resolve the **gating pairs**, then apply `turn`.
  - **Pairing.** If `pair` is **specified**, each gating pair is a `who`-side dancer and the
    `whom`-side dancer holding that relationship with them — this **may override** the default. If
    `pair` is **unspecified**, pair dancers by **shared column** (the default hands-four adjacency). This pairing
    governs whole and half turns; a fractional turn gates the halves of its shape (below).
  - **`turn` = whole number** (1, 2, …) → **no-op**. Each pair returns to where it started.
  - **`turn` = half** (½, 1½, …) → **swap the two members of each gating pair**. The swap *axis*
    falls out of where the paired dancers currently stand:
    - paired dancers are **column-mates** → **row swap** `(r0,c) ↔ (r1,c)`;
    - paired dancers are **row-mates** → **column swap** `(r,c0) ↔ (r,c4)`.
  - **`turn` = quarter or three-quarter** (¼, ¾, 1¼, …) → **each gating pair turns as a rigid
    unit, a net quarter.** *(User-ruled 2026-11-23: "a gate of 1¼ or ¾ turns each gating pair as
    a rigid unit a net quarter, holding hands".)* Positions and facings rotate together about the
    pair's middle; a three-quarter gate is a quarter the other way round. Two shapes are built:
    - a **complete hands four**: the gating pairs are its two **side columns**, taken to be facing
      **in** (the posture a gate is danced from there). A quarter makes each side one half of a
      **line of four** (§8.1) on its own side of the set, in the row the line's facing gives it.
    - a **line of four**: the gating pairs are its two halves (`{c0, c1}`, `{c3, c4}`). A quarter
      makes each half a side of the ring again.
    - **Sense.** `clockwise` / `counterclockwise` name it outright. A `mirror` gate takes it from
      the dancer who **walks forward** — `whom`, or the one of the pair not in `who` — each pair
      turning so that dancer moves the way the pair faces. So "neighbor mirror gate 1¼, ones
      forward" from long lines puts the ones in the centre of a line facing the way they walked,
      and from a line facing down it carries the ones (the ends) down below the twos.
    - **Refused** rather than guessed: a band that is neither a complete ring nor a line of four;
      a stated `pair` that does not name the two sides or halves (`whoMismatch`); no `direction`;
      a `mirror` gate that does not name exactly one forward dancer per pair (the Caller's Box
      import drops "woman one and man two forward"); a line not facing up or down the hall; a stated `face` that
      disagrees with where the turn leaves a dancer facing (the rotation sets the facing; `face` is
      only checked against it).
    - **Two-faced line.** A same-sense gate from the ring ("neighbor gate clockwise 1¼" in Circle
      of Love and Bingham's Pie, "N2 neighbor gate clockwise 1/4" in Aiming for Phoenix) leaves the
      two halves facing **opposite ways**: a two-faced line. Each half is held in the row its own
      facing gives it, so the line stands staggered over the band's two rows, one half on each
      side and each facing into the band (`fundamentals.md` §8.5.12), and the next figure settles
      it. A figure that would re-group the set while the line stands (a reach handed back, a
      shadows figure handed back, a progression's change-over, a figure following a reach or a
      faced-out ring) is refused; neighbours do not come back home under it, and a held
      progression waits. *(User-ruled
      2026-12-06: land it, lifting the earlier ruling to keep these refused, from Hudson's
      positions for Aiming for Phoenix. The form and the re-grouping refusals are the agent's
      calls.)*
  - **`turn` unstated** → refused (`UnsupportedParam`), with one exception: a **bare** gate, with
    nothing at all stated, standing in a **line of four**. That is how the Caller's Box's
    "Hand cast" arrives (`hand_cast` → `gate`), and in the corpus it follows "in a line of four, go
    up/down the hall". It **closes the line into the ring with the same landing as
    `bendTheLine`**: the ends walk forward, so each half wheels into its side of the ring facing
    in. *(User-ruled 2026-11-23.)* Read as a gate, that is the centres walking forward ¾, which
    lands exactly where the ends walking forward ¼ does. A bare gate anywhere else is still
    refused. The gate closes the line by the way it **faces**, while the `bendTheLine` ender
    closes it by the way it **travelled**; the two agree for every line that faces its travel,
    which is every hand cast in the corpus. After a `facing: backward` hall figure they would
    differ, and the gate follows the ends walking forward *(agent's call, not ruled)*.
  - **Shapes, either case.** A band short a couple (an end of the set) is left where it stands,
    as a half gate leaves it. A line whose pairs do not face the same way side by side (after
    `turn_alone` on the ends, say), or that stands off columns 0, 1, 3 and 4, is refused.
  - Role, number, and couple identity travel with each dancer.
- **normalization:** none — the gate ends where the rotation puts each dancer.
- **facing (output):**
  - If `face` is **stated**, that is the ending facing (it is stored data, not derived). On a
    fractional gate the rotation sets the facing and a stated `face` is only checked against it.
  - If `face` is **absent**, **infer from the starting facing and `turn`**: a **half** gate
    **inverts** each participant's facing 180° (Up↔Down, In↔Out i.e. Across→↔Across←); a **whole**
    gate leaves facing unchanged.
  - This inference is deliberately *relative*. CallersCompendium `gate_facing.dart` records that the
    old absolute `gateEndFacing` derivation was **withdrawn as unsound** — an absolute cardinal
    cannot be recovered without simulating all preceding choreography. Because we **track facing
    through the compile**, the relative rule is sufficient for us.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5).
- **worked example** (user-supplied): `ones gate twos clockwise 1/2` from the DI hands-four
  `[[R1,0,0,0,L1],[L2,0,0,0,R2]]`. `pair` unspecified → pair by shared column: c0 = {R1, L2},
  c4 = {L1, R2}. Half turn swaps each pair →
  **`[[L2,0,0,0,R2],[R1,0,0,0,L1]]`** (a row swap).
- **sources:** CallersCompendium taxonomy `gate` MoveDef (v22 unification; `rotation_gate` removed)
  and `gate_facing.dart` (`gateFacings`, `gateDirections`; absolute end-facing derivation withdrawn
  as unsound). User: "Two couples orbit as units, with the `pair` specifying which dancers are
  coupled when it requires additional clarification"; unspecified `pair` defaults to shared column
  (half = row swap, whole = no-op); a specified `pair` may override it (neighbors standing as
  row-mates → column swap); "without a facing note, it's assumed that half gates invert facing";
  fractional gates "are sometimes used to get in and out of a line of four, which we haven't
  modeled yet" (since ruled, 2026-11-23: rigid net quarter; bare hand cast = bend the line); `face` is "yes but it may not always be present and may have to be inferred from
  starting-facing"; plus the worked example above.

### `two_hand_turn`

- **summary:** The two dancers take **both hands** and turn around each other by `turn`
  full-turns. The two-handed hold keeps them **face-to-face throughout**, which is what
  distinguishes it from `allemande` (one hand/forearm) on the facing axis.
- **params** (meets CallersCompendium baseline `{who, travel, beats}`):
  - `who` — dancer set (our `who` vocabulary; baseline default **`partners`**). A **precondition**,
    relaxed like `allemande` / `do_si_do`.
  - `travel` — rotation number **[0.25 .. 2.5], step 0.25**, default `1.0`. (Same concept as
    `do_si_do`'s `circling`.)
  - `beats` — int, default 8 (baseline good=[8]).
  - *(no `hand`: a two-hand turn gives **both** hands, so the move carries **no direction token**
    at all — see the quarter deferral below.)*
- **preconditions:** `who` validated; the pair must be adjacent (share a row or a column) so the
  two-handed hold is physically available. No rigid input-facing requirement.
- **effect (by `turn`)** — the `allemande` rotation family:
  - **whole** (integer, incl. default 1.0) → **identity** (position unchanged).
  - **half** (half-integer) → the two `who` dancers **swap cells**. Column-mates → row swap
    `(r0,c)↔(r1,c)`; row-mates → column swap `(r,c0)↔(r,c4)`. Role, number, and couple-identity
    travel with each dancer.
  - **quarter** → **deferred** (`UnsupportedParam`). `allemande` lands a quarter in a wave
    using `hand` to fix the direction; with **no `hand`** a two-hand turn has no direction
    token, so a quarter is *doubly* undetermined here.
- **normalization:** none — facing is set directly (see below), positions are not re-normalized.
- **facing (output):** **each dancer ends facing the other dancer of their pair**, derived from
  the **final** positions — column-mates → the `r0` dancer faces Down and the `r1` dancer faces Up;
  row-mates → the `c0` dancer faces Across→ and the `c4` dancer faces Across← (both "in", across
  the set). Marked **Flexible**: this is the natural resolution of the two-handed hold, but a
  dancer may finish facing another direction, so it satisfies any downstream facing precondition.
  - **vs. `allemande`:** allemande **inverts** facing on a half turn (rotation-facing principle,
    `gate_facing`), or along a side line sets it from the turn's direction. A two-hand turn does **not** — the pair never breaks eye contact, so the
    ending facing is *relational* (toward the other dancer) rather than a rotation of the input.
- **interaction scope:** within the current hands four (like `allemande` / `do_si_do`).
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5; the half-turn swap carries the displacement).
- **sources:** CallersCompendium taxonomy `two_hand_turn` MoveDef (new since our previous
  snapshot). ContraDanceVerifier has **no dedicated handler** — `"two-hand turn"` is matched by
  **`TryAllemande`** itself (FigureSimulator.cs:1443, alongside `mirror allemande` and
  `arm left/right`), sharing its `who`/amount parsing and its `halfTurns % 2` swap. User:
  implement as allemande-minus-`hand` (whole = no-op, half = swap, quarters deferred), **except**
  that "endFacing is toward the other dancer in the figure, with flexibility to face a different
  direction too."

### `courtesy_turn`

- **summary:** A couple **wheels as a unit** — one dancer backs up as the pivot while the other
  walks forward around them — ending **facing in**, the turner on the left. The sub-component
  that `chain` and `right_left_through` each end with, here as TCB's standalone figure
  (CallersCompendium v23). `chain` places its turned dancers by the pull-by hand instead of
  this rule (see `chain`, **normalization**).
- **params** (meets CallersCompendium baseline `{who, whom, direction, endFacing, beats}`):
  - `who` — dancer set, default `partners`. **The pairing the turn is danced with** (TCB states it
    on every line: partner ×53, neighbor ×39, N2 neighbor ×13). Selects the couples that turn.
  - `whom` — dancer set, default **`unspecified`**. The dancer **being turned**, when a source
    names a turner *and* a turnee. **No source does** — it exists for manual authoring only. With
    `role1s` the robin is the turner, and with `role2s` the lark *(agent's call)*.
  - `direction` — spin direction, default `counterclockwise` (taxonomy v37). The ordinary courtesy
    turn wheels counterclockwise; a source states `clockwise` only for the mirrored turn, chiefly
    after a role1s' chain (v37 withdrew v23's "clockwise by construction" reading). A clockwise
    turn is the mirror: its turner is the robin unless `whom` says otherwise, and the turner ends
    on the **right**, as the larks' chain places its turned dancer on the left (see `chain`). By
    default the lark ends on the left either way *(agent's call, 2026-12-05)*.
  - `endFacing` — ⚠️ **a DANCER, not a cardinal.** Default `unspecified`. Do **not** read it as
    `swing.endFacing` or `gate.face` — the names match, the domains do not. It holds a dancer
    relationship (`nextNeighbors` / `thirdNeighbors` / `prevNeighbors`) answering *whom* you end up
    facing. Cardinal facings do appear in the corpus (`; face down`, `; face out`) but only on
    semicolon-compound lines, whose cardinal facing the importer keeps as a note and never puts in
    this slot. **Advisory /
    descriptive for us** — we do not resolve it (it would need cross-h4 dancer resolution).
  - `beats` — int, default 4.
- **preconditions:** each `who` couple must be **adjacent** (sharing a column or a row) so the
  two-handed couple hold is available; otherwise `UnresolvableDancerSet`.
- **effect** *(user-ruled 2026-12-05, Hudson's note on The Quilting Frolic: "Courtesy turns
  should end facing in, not out, and are not always a swap — the lark is courtesy turning the
  robin, which means the lark should end on the left, facing in")*: each couple keeps the two
  cells it stands in and ends **facing in**, read as `star_through` reads it: column-mates (a
  couple on one side of the set) face across toward the centre, and row-mates in a hands four's
  row face the band's other row. The **turner ends on the left and the dancer turned on their
  right**, relative to that facing (§7 geometry), mirrored for a clockwise turn (see
  `direction`), so the couple trades cells only when it started the other way round. The turner
  is the Lark of a counterclockwise turn unless `whom` says otherwise. Role, number, and
  couple-identity travel with each dancer.
  - **Same-role couple** *(agent's call, 2026-12-05)*: it ends facing in as well, its two dancers
    trading cells only when both began facing out (a 180° wheel), and otherwise keeping them.
  - **Fallback: the rigid wheel.** A couple with no "in" to face (in the centre column) keeps the
    old rule: swap the two dancers and reverse their facing *(agent's call)*.
- **facing (output):** **in**, as above (the rigid-wheel fallback reverses it).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5; a turn that trades the couple carries the displacement).
- **not emitted by `chain`.** The Compendium is explicit: `courtesy_turn` is **never emitted by a
  chain**, and the 30 corpus lines writing both together (`Ladies chain … with half courtesy turn
  in center`, `… with double courtesy turn`) stay whole-`custom` — emitting both would double-count
  the figure *and* its beats, and neither model has a slot for the qualifier. We follow suit: a
  `chain` / `right_left_through` carries its courtesy turn internally and must **not** be paired
  with a separate `courtesy_turn` op.
- **sources:** CallersCompendium taxonomy `courtesy_turn` MoveDef (v23; new since our previous
  snapshot — TCB writes it standalone 115× across 24,107 dances, ContraDB models it nowhere).
  ContraDanceVerifier `TryCourtesyTurn` (FigureSimulator.cs:3759) reduces it to
  `NormalizeCoupleFacing()` (:4483) with no permutation — a facing-proxy shortcut forced by that
  model not tracking facing; its c0 = Lark-lower-row / c4 = Lark-higher-row ordering nonetheless
  **exactly reproduces** our §7 across-facing geometry. User (earlier ruling, superseded for this
  figure by the 2026-12-05 effect above): the turned dancer ends right and the turner ends left,
  so lark-left/robin-right is the common case rather than the rule; a cleanly inverted couple
  stays inverted; two Larks doing a right-hand chain end on the right.

### `turn_as_couples`

- **summary:** Each `who` couple **turns 180° as a unit** to face the opposite direction, the two
  dancers swapping sides in the process. A member of the **rigid couple-wheel** family
  (`california_twirl`, `turn_as_couples`; `star_through` shares its swap but ends facing in, and a
  standalone `courtesy_turn` ends facing in with the turner on the left, trading only when it
  started the other way round) — mechanically identical to `california_twirl`; the difference is **styling only** (a plain couple wheel rather than a twirl
  under joined hands, and no courtesy hold or `direction` param as in `courtesy_turn`).
- **params** (meets CallersCompendium baseline `{who, beats}`):
  - `who` — dancer set, default `partners`. **The couple(s) that turn.**
  - `beats` — int, default 4 (baseline good=[4]).
  - *(The Compendium models this move on `california_twirl` exactly — same params, same default,
    same `goodBeats`. `star_through` is the third move in that cluster.)*
- **preconditions:** each `who` pair must be resolvable within the h4 and standing together as a
  couple (sharing a row or a column); otherwise `UnresolvableDancerSet`.
- **effect:** two things happen together, exactly as for `california_twirl` —
  1. **position swap** of each `who` pair — "swap the pair" so it generalizes across formations
     (partners are row-mates in DI → `(r,c0)↔(r,c4)`; column-mates in Becket → `(r0,c)↔(r1,c)`);
     and
  2. **facing reversal** — every turning dancer flips 180° (Up↔Down, Across→↔Across←).
  Role, number, and couple-identity travel with each dancer.
- **normalization:** none — as with the rest of the wheel family (the standalone `courtesy_turn`
  aside), the couple's mutual left/right relationship is **preserved** by the rigid turn, so the swap plus the
  facing reversal already lands the couple consistent with its new direction.
- **facing (output):** **reversed** (determinate: each dancer's prior facing flipped 180°).
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no (baseline not progression-capable, matching `california_twirl`).
- **deferred `who` values:** the **line-of-four** scopings — `centers`, `left-hand`, `right-hand`
  (verifier variants that turn only one adjacent pair of the line) — remain **deferred**
  (`UnsupportedParam`). There is no baseline param for them; they would ride in `who`, and they
  are meaningless outside a line.
  - *Status update:* the line-of-four formation **is now modeled** (§8.1 of `fundamentals.md`),
    so the original blocker is gone and the mechanics are available — `TryTurnAsCouples`
    (FigureSimulator.cs:3030) swaps only slots `{s1,s2}` for `centers`, `{s0,s1}` for
    `left-hand`, `{s2,s3}` for `right-hand`, versus both pairs for the full turn. These are held
    now only pending a **scoping decision**, alongside the parallel `down_the_hall` `moving:
    center` / `outsides` cases in the Held table.
- **sources:** CallersCompendium taxonomy `turn_as_couples` MoveDef (new since our previous
  snapshot; declared alongside and modeled on `california_twirl` / `star_through`).
  ContraDanceVerifier `TryTurnAsCouples` (FigureSimulator.cs:3030) implements it **only inside a
  line of four** — `[a,b,c,d] → [b,a,d,c]` **plus** a line-direction flip `up`↔`down`, i.e. exactly
  swap-the-pair + reverse-facing — with `centers`/`left-hand`/`right-hand` sub-variants; outside a
  line it makes no grid change, which reads as an unimplemented path rather than a claim (the same
  file handles `california_twirl` off-line). User: implement as the `california_twirl` twin, with
  the line-of-four `who` values deferred.

### `orbit`

- **summary:** The `who` dancers travel **around the outside of the hands four** — a rotation about
  the h4 centre — typically while the other dancers turn in the middle. First-class as of
  CallersCompendium v19.
- **params** (meets CallersCompendium baseline `{who, direction, travel, beats}`):
  - `who` — dancer set, default `role1s` (`ones` until taxonomy v38). The orbiting dancers.
  - `direction` — **spin direction** {`clockwise`, `counterclockwise`}, default `clockwise`.
    `orbit` is one of four moves that use this spin-direction domain, alongside
    `facing_star`, `poussette`, and `promenade`. **No net-position effect** for whole/half amounts
    (180° lands the same either way).
  - `travel` — **rotation fraction**, default `0.5`. The `0.5` default matches the retired
    fused move's `outer` value.
  - `beats` — int, default 8 (baseline good=[8]).
- **preconditions:** the `who` pair must be resolvable within the h4.
- **effect (by `amount`):**
  - **whole** (integer) → **no-op** (all the way round, back to place).
  - **half** (half-integer, incl. default 0.5) → **swap the `who` pair.** Same-role `who` →
    Larks `(r0,c4)↔(r1,c0)` / Robins `(r0,c0)↔(r1,c4)` in DI (a diagonal); couple `who` → the
    couple's two dancers swap (row-mates in DI → column swap). Role, number, and couple-identity
    travel with each dancer.
  - **quarter** → **deferred** (`UnsupportedParam`); the verifier records "no clean 2x2 model."
    The one exception is a Celtic knot quarter, a `meanwhile` of the other role's
    `shoulder_round` ¾ and this orbit ¼ the other way round, which turns the band's four into a
    line through the centre (fundamentals §8.5.18; Hudson's drawing, agent's call 2026-12-09).
- **why the same-role case is provable:** in DI the two Larks stand at `(r0,c4)` and `(r1,c0)` —
  **diagonally opposite**. A true 180° rotation about the h4 centre maps exactly those two cells
  onto each other, so "orbit half way round" and "swap the pair" are the *same* operation. Same for
  the two Robins.
- ⚠️ **Known caveat — couple `who` (`ones` / `twos`).** For a couple the swap rule is **not** a
  true orbit. The 1s are row-mates in DI, so rotating them 180° about the h4 centre would carry
  them onto **the 2s' cells**, which only resolves once the centre figure's outcome is known — the
  **meanwhile** dependency (see the Held table). The verifier instead swaps the couple's two
  dancers inside their own row, and independently lists `^ones\s+orbit\b` in its
  **unsupported-patterns** table (FigureSimulator.cs:894), i.e. it declares those `ones`/`twos`
  branches unsupported. **Recorded per the user's ruling to implement all `who` values with the
  swap rule**; flagged here for revisit alongside the meanwhile mechanism. Note the baseline
  default `who` is `ones`, so the default invocation is the caveated case.
- **normalization:** none.
- **facing (output):** **Flexible** (like `circle` / `star`) — an orbit's ending facing is not
  determined by the sources and was not specified; Flexible is the conservative choice (it
  satisfies any downstream facing precondition). Refine if a determinate rule is needed.

  > ⚠️ **Documented, not yet implemented.** When `circle`, `star` and `facing_star` were brought
  > up to this contract, `orbit` was deliberately left out: those three rotate a whole ring, so
  > loosening the whole band is exactly right, whereas an orbit moves only its `who` — usually
  > two of the four. Loosening the band here would discard the facing of dancers who never
  > moved. The fix wants a `who`-scoped loosening, and the question of whether the *orbiting*
  > dancers' facing is genuinely indeterminate (rather than simply unrecorded) should be
  > settled first. Until then `orbit` carries each dancer's previous facing forward.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** yes (per D5; the half-orbit swap carries the displacement).
- **supersedes `allemande_orbit`.** The fused `allemande_orbit` (X allemande while Y orbits) was
  **retired at Compendium v19** and its stored figures migrated to `meanwhile[allemande, orbit]`
  (CompendiumDatabase schema v18). Express that shape as an `allemande` plus an `orbit` under the
  meanwhile mechanism — never as a single fused figure.
- **sources:** CallersCompendium taxonomy `orbit` MoveDef (new since our previous snapshot; issue
  #295 — TCB writes the orbit side standalone, e.g. "Men orbit clockwise 1/2", and is the source
  since ContraDB has only the combined form). ContraDanceVerifier `TryOrbit`
  (FigureSimulator.cs:1403 — `amount 0.5` → `SwapPos` of the `who` pair, full orbit → no-op,
  quarters → "no clean 2x2 model"), with `^ones\s+orbit\b` in the unsupported-patterns list at
  :894. User: implement all `who` values with the swap rule; re-scope the stale `allemande_orbit`
  hold onto the meanwhile mechanism.

### `down_the_hall`

- **summary:** The h4 forms a **line of four** (§8.1 of `fundamentals.md`) and travels **down**
  the hall, finishing with an `ender` that reshapes or reorients the line. Travel itself is
  **positionally inert** — going down the hall is not a matrix transformation, it is a movement
  of the entire matrix — so every real state change comes from the **gather** and the **ender**.
  This is the whole-hands-four figure; a lead by part of the set displaces dancers and never
  gathers (see "Led by part of the set", below).
- **params** (meets CallersCompendium baseline `{who, moving, facing, ender, beats}`):
  - `who` — dancer set, default `everyone`. The baseline couples this to `moving`
    (`everyone` ↔ `all`). `everyone` is the line of four specified below; leaders named by
    membership are the separate case "Led by part of the set", further down.
  - `moving` — choice `{all, center, outsides}`, default `all`. For the whole hands four only
    **`all`** is implemented; `center` / `outsides` → **deferred** (`UnsupportedParam`) — they
    leave part of the line behind, producing a shape that is not a line of four.
  - `facing` — choice `{forward, forwardThenBackward, backward}`, default `forward`. Sets the
    **ending facing** (below); does not affect position, since travel is inert.
    Caller's Box writes a line backing along the hall as "go up the hall (backwards)", which
    the import states as `backward`. An older import kept it only as the note
    `backwards`, which is not read *(user-ruled 2026-12-29: importing the dance again fills
    it)*.
  - `ender` — choice, default `turnCouple`. 8 of 12 values implemented (below).
  - `beats` — int, default 8 (baseline good=[8]).
- **preconditions:** the h4 must be **complete** (four dancers). When the input is not already a
  line of four, the gather must be resolvable — two dancers in `c0` and two in `c4`; otherwise
  `UnresolvableDancerSet`.
- **effect — three phases, in order:**

  **1. Gather (conditional).** *Only if the h4 is not already a line of four.* Each **column
  pair** collapses into the two-cell segment on its own side — c0-pair → `{c0, c1}`, c4-pair →
  `{c3, c4}`, `c2` left empty — in the facing-derived row, normalized lark-left/robin-right
  relative to the **ending facing** (§7). This is the `swing` `where:sides` rule verbatim.

  **Except when a couple faces the other along the hall** *(user-chosen 2026-11-23)*. When
  one row of the h4 holds a couple (partners) alone on the side lines, both already facing
  toward the other row and the way the line will end up facing (the travel, unless it goes
  `facing: backward`), and the other row holds a pair alone on the side lines, the facing couple **walks forward into the middle of the other row**, each
  beside the dancer on their own side, and everyone faces the travel. After "Ones swing"
  (ones facing down, toward the twos) "go down the hall" lines up twos on the ends and ones in
  the middle — the maintainer's own grid, `L2-B R1-A . L1-A R2-B`, written Caller's Box style
  as "W2-M1-W1-M2" read from the east. The import keeps that stated order only in the walk's
  note, where no rule reads it, so this one takes it from where the dancers stand and face. This was the maintainer's pick of a positional
  guess over carrying the order through the import, knowing a set that starts facing along
  the hall (a Caller's Box improper start) now gathers this way too: "Merry Dance"'s opening
  "(M1-W2-M2-W1)" line, which wants the ones on the ends, is the known casualty. The twos
  facing up and walking into the ones' row going up the hall is the mirror case *(agent's
  call)*. The standing pair's facing is not checked, a couple whose facing is flexible (as
  the twos are after "Ones swing") never walks, and in each h4 the first qualifying couple
  walks *(agent's calls)*.

  **The same couple keeps the middle when it stands ahead of the other pair** *(agent's call,
  2026-12-22)*. A couple (partners) alone on the side lines of its row and facing the way the
  line will end up facing takes the middle of the line whichever row of the h4 it stands in:
  behind the other pair it walks forward into their row, as above, and ahead of them, facing
  away, the other pair takes its ends. After a neighbour swing the ones stand in
  the lower row of their h4, so "Ones swing" then leaves them below the twos, facing down, and
  "go down the hall" still lines up twos on the ends and ones in the middle; the swing gather
  had stood the ones on the ends. A couple behind is looked for first, so nothing the rule
  above arranged changes. It comes from the Caller's Box records that state their line's
  order, which is still not read: Ray's Ribs (#17792) follows a neighbour swing and "Ones
  swing" with a line "W2-M1-W1-M2", and A Pocketful of Pumpernickel (#17964) is the mirror,
  "Twos swing" and a line up the hall with the twos in the middle. The rule reads where the
  couple stands and which way it faces, not that it swung: a couple still facing that way
  from the start qualifies as well, as the ones do standing below the twos after a roll away
  (the same knowing choice as in the rule above). Measured on the corpus, stepping each dance
  through as first read (not by whichever reading it compiles by), the rule changes the line
  of 13 dances that state its order (25 lines); none agreed with the stated order before and
  all do now, and no stated line that agreed stopped agreeing. Eight dances that landed
  elsewhere compile (5947, 15416, 15421, 17774, 17775, 17777, 17792, 17964) and none is lost.
  Two dances that compiled with the ones on the ends still compile by another reading. June
  Cold Spell (#15343) now takes the N2 reading, with its progression on the ones' swing where
  its record marks the line "[with N2]", and its lines stand as stated there. Its original
  version (#12617) does not: as first read it now forms the stated line and lands elsewhere,
  and it compiles from the short waves its shoulder round can leave (`fundamentals.md`
  §8.5.8), where the twos stand behind the ones facing down, so the twos take the middle, as
  the couple behind does, and its stated lines still disagree.

  > ⚠️ **The gather is conditional, and must be.** If it re-ran on a line that already exists,
  > it would silently re-normalize it — and `turnAlone` would be erased by the `up_the_hall`
  > that follows it, making "down the hall, turn alone, come back" undo itself. An existing
  > line is passed through **untouched**, inverted or not (§8.1).

  Base ring input `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]`, `facing:forward` (⇒ facing Down):
  - gather → `[[R1-A,L2-B,0,R2-B,L1-A],[0,0,0,0,0]]` — line in the **upper** row.
    (Identical to `swing` `where:sides face:down`, as required.)

  **2. Travel.** **Identity.** No displacement, no facing change. (`long_lines` precedent.)

  **3. Ender.** Applied to the line. Slot indices below are `s0=c0, s1=c1, s2=c3, s3=c4`;
  all examples continue from the gathered line above (facing Down, upper row).

  | `ender` | Effect | Result |
  |---|---|---|
  | `none` | identity — the line stays a line | `[[R1-A,L2-B,0,R2-B,L1-A],[0,0,0,0,0]]` · Down |
  | `turnCouple` | each column pair swaps (`[s1,s0,s3,s2]`) + facing reverses | `[[0,0,0,0,0],[L2-B,R1-A,0,L1-A,R2-B]]` · Up |
  | `turnAlone` | slots **preserved**, facing reverses | `[[0,0,0,0,0],[R1-A,L2-B,0,R2-B,L1-A]]` · Up |
  | `slidingDoors` | the two **halves swap** (`[s2,s3,s0,s1]`) + facing reverses | `[[0,0,0,0,0],[R2-B,L1-A,0,R1-A,L2-B]]` · Up |
  | `bendTheLine` | line folds into a ring — **ends** to the row toward travel, **centers** to the other row, all four to the outer columns; everyone faces **across / in** | `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]` · Across (in) |
  | `circle` | **synonym of `bendTheLine`** — see below | same as `bendTheLine` |

  - **`turnCouple` self-renormalizes.** The pair swap alone lands lark-left/robin-right for the
    reversed direction — no separate normalization step. It is our `turn_as_couples` applied to
    the line (rigid couple wheel: handedness preserved, so reversing the facing reverses which
    slot is "left"). Its result is exactly `swing` `where:sides face:up`.
  - **`turnAlone` and `slidingDoors` leave the line inverted**, and that is correct — both
    reverse facing without reordering slots, so the dancer on your left is now on your right
    (§8.1). Do not normalize these results.
  - **`bendTheLine` lands on the canonical across-in ring** as a *consequence*, not an
    imposition: ends keep their outer columns, centers move to the outer columns of the other
    row, and the result satisfies §8 across-normalization on its own. Its output here is
    identical to `swing` `where:sides face:in`.
  - **`circle` ≡ `bendTheLine`.** As an *ender*, "circle" means only that the line closes into a
    ring; any actual circling is a separate `circle` figure line, which is why the ender carries
    no `places` or direction. **May be merged with `bendTheLine` in a later taxonomy version.**
  - **`rightHandHigh`** and **`rightHandHighRole2`** (fundamentals §10.17, from Hudson's grids
    for Quern of the Century, #9721; the second is CallersCompendium taxonomy v42, #3191): in
    each line the lark, or for `rightHandHighRole2` the robin, who stands in the middle raises
    the hand; the two dancers either side of them trade slots, the raiser and the other dancer of
    that role keep theirs, and the line ends facing the other way. A line with both dancers of
    that role in the middle, or both at the ends, is refused.
  - **deferred enders (4):** `cozy`, `cloverleaf`, `threadNeedle`, `face`
    (CallersCompendium v41, #2911) → `UnsupportedParam`. See the Held table.
- **`facing` — sets the ending facing:**
  | value | ending facing | note |
  |---|---|---|
  | `forward` | = travel direction (Down) | ordinary case; facing and travel coincide |
  | `backward` | = **opposite** of travel (Up) | "back down the hall" |
  | `forwardThenBackward` | = travel direction (Down) | the round trip is **complete within this figure** — suppresses the one-sided-hall warning |

  With `backward`, facing and travel disagree. **Normalization keys off facing, never travel**
  (§7 defines left/right by facing), and the row stays **facing-derived** with no exception —
  so a line backing down the hall sits in the *lower* row. The row is a normalization slot, not
  a hall position (§8.1).
- **normalization:** on the **gather** only, relative to ending facing. Never re-applied to an
  existing line, and never applied after an ender.
- **facing (output):** determinate — set by `facing`, then reversed by `turnCouple` /
  `turnAlone` / `slidingDoors`, or set to across-in by `bendTheLine` / `circle`.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0 (no displacement).
- **progression-eligible:** no for the whole hands four (travel is inert; no net displacement
  to carry); yes when led by part of the set (below).
- **diagnostics:** a dance containing a `down_the_hall` with no corresponding `up_the_hall`
  (or vice versa) raises the **`oneSidedHall` warning** — non-fatal, because the two need not be
  adjacent. Not raised when `facing: forwardThenBackward` completes the round trip.
- **ruled:** if the input is *already* a line whose facing runs against this figure's travel
  facing, the figure performs an **un-signalled turn** (e.g. a Down-facing line meeting
  `up_the_hall` `facing:forward`). Mechanically `facing` is authoritative and **wins** — the
  figure runs and the line ends facing where the figure says — but the turn is movement nobody
  called, so it also raises the **`hallFacingConflict` warning**. Compared against the *travel*
  facing rather than the figure's direction, because `facing: backward` legitimately wants the
  line facing against its travel. The common sequence is unaffected — after `turnCouple` the
  line already faces up, so the following `up_the_hall` `facing:forward` agrees.
- **sources:** CallersCompendium taxonomy `down_the_hall` MoveDef (`who` everyone, `moving` all,
  `facing` forward, `ender` **turnCouple**, beats 8; `_downTheHallEnders` shared with
  `up_the_hall`, `bendTheLine` added at v10 when the CallersBox cross-line merge began folding a
  following bend-the-line into the preceding hall, and `face` at v41 when it began folding a
  following counted facing line, #2911, and `rightHandHighRole2` at v42, #3191).
  ContraDanceVerifier `TryLineOfFour`
  (FigureSimulator.cs:2939 — transient `("line", order, direction)` state),
  `TryBendTheLine` (:2995 — "going UP: ends above (row 0), inners below (row 1)"; our derivation
  matches independently), `TryTurnAsCouples` (:3030 — `[a,b,c,d]→[b,a,d,c]`),
  `TryLongLines` (:1789 — net-zero precedent). No verifier basis exists for `cozy`,
  `threadNeedle`, or `slidingDoors`; `TryCloverleaf` (:1224) is a **different, standalone**
  figure (h4 ring rotation) and "cloverleaf turn single" sits in the unsupported-patterns list
  (:800); `TryRightHandHigh` (:4229) requires a named pivot dancer from free text; here
  the ender's value names that dancer's role (§10.17 of fundamentals).
  User: travel is "not a matrix transformation, but a movement of the entire matrix"; one-sided
  hall is a warning, not an error; `circle` and `bend the line` are synonymous;
  `slidingDoors` worked example supplied directly.
- **Led by part of the set** (`who` other than `everyone`: "ones lead down the center"):
  - **user-ruled (2026-11-23):** the leaders move the set the way a `cast` does — they move
    along the set and each dancer they pass steps one place the other way. No line of four is
    formed and nobody gathers. A hall figure carries no count, so the leaders go **one place**,
    to the other end of their own hands four; that is the reading the ruling was asked on ("ones
    lead down, turn alone, lead up, cast off"). That example is now a **round trip** (below),
    with the same net result; the one-place reading applies to a lead that is not immediately
    followed by its lead back, such as "ones lead down, cast up".
  - Base `[[R1-A,0,0,0,L1-A],[L2-B,0,0,0,R2-B]]`, `who: ones`, `moving: center`, `ender:
    turnAlone` → `[[L2-B,0,0,0,R2-B],[R1-A,0,0,0,L1-A]]`; the ones face **Up**, the twos are
    flexible.
  - **facing (output):** leaders face their travel, reversed by `turnAlone`. The dancers passed
    end flexible, as in `cast`: they step along to make room.
  - Only the active hands fours lead; a couple standing out at an end neither leads nor is
    passed. A leader with nobody beside it in its column in the travel direction, inside its
    hands four, or whose neighbour there is leading too (every `ones` lead in Becket), is refused
    (`UnresolvableDancerSet`).
  - **agent's calls, not ruled** (each refused as deferred, `UnsupportedParam`, rather than
    guessed): `who` must name leaders by membership (`ones`, `twos`, `role1s`, `role2s`) — a pair
    relation such as `partners` stays deferred; `moving` must be `center` or `outsides`
    (`all` with part of the set leading is refused); `facing` must be `forward`; the `ender`
    must be `none` or `turnAlone` — `turnCouple` would decide which side of the set each leader
    ends on, a question not yet asked, and the other enders reshape a line of four that a
    partial lead does not form.
  - **user-ruled (2026-11-23):** `moving: outsides` ("ones go down the outside") moves the set
    exactly as `center` does: on the grid both pass the same dancers.
  - **progression-eligible:** yes, like `cast` (the whole-hands-four figure stays no).
  - A lead from a band already standing as a line of four is refused
    (`UnresolvableDancerSet`): the leaders have no couple beside them in their column.
  - **diagnostics:** the `oneSidedHall` lint pairs a partial lead like any other hall figure, so
    a lead down returned by a `cast` up still warns, and a partial lead can pair with a
    whole-hands-four figure. Not revisited *(agent's call: the lint's rule is unchanged)*.
  - **A round trip** *(user-ruled 2026-11-23)*: a lead out **immediately** followed by the same
    leaders' lead back (down then up, or up then down) does not move the other dancers. They stay
    in place, and the leaders return to where they started, or to their partner's place if the
    leaders traded on the way. The parser pairs the two adjacent top-level figures: the lead out
    dances the whole trip and the lead back moves nobody, and each keeps its own line and flag.
    A refusal that only the pairing can raise (the leaders, a trade, the formation) is reported
    at the lead out; a leg whose own `moving`, `facing` or `ender` a round trip does not take is
    left unpaired and refused at its own line. Not cast-like, so it needs nobody to pass and
    works in Becket, where the ones share a column. A band already standing as a line of four is
    refused (`UnresolvableDancerSet`), as for a single lead.
    - The pairing is the **parser's** *(agent's call)*: a `Dance` built directly in code, or two
      leads nested inside a container, are danced as two single leads.
    - The leaders trade when the trip has an odd number of `turnCouple` enders (each wheels the
      couple). Only `ones` and `twos` name couples, so a trade led by a role set is deferred, and
      a leader with no leading partner in its hands four is `UnresolvableDancerSet`.
    - Leaders finish facing the lead back's travel, reversed if it ended with a turn *(agent's
      call)*.
    - Otherwise the limits of a single lead apply to both legs (membership `who`, `moving`
      `center` or `outsides`, `facing: forward`), plus `turnCouple` as an ender; everything else
      is deferred *(agent's call)*.
    - A figure between the two leads (e.g. "ones lead down, balance, lead up") leaves each lead
      cast-like on its own, as above: the ruling covers a lead back that immediately follows.
  - **known gap:** the Caller's Box import does not carry how far the leaders go ("past N1;N2"
    is dropped). A single lead written as passing two couples is read as one place; most such
    leads are followed by a cast of two places, which is deferred. Five corpus dances that lead
    past two couples compile: each is now a round trip, so how far the leaders went no longer
    matters. Three of them (Caller's Box 6470, 1292, 18267) come back past fewer couples than
    they went, and the round trip reads that as a full return, per the ruling. Carrying the
    count belongs to the import (`compendium_core`).
  - **corpus note (2026-11-23, `rubric` at `ee39d32f`):** see `status.md`.

### `up_the_hall`

- **summary:** Twin of `down_the_hall` — the h4 forms a **line of four** and travels **up** the
  hall. Mechanically identical in every respect; only the travel direction and the default
  `ender` differ.
- **params** (meets CallersCompendium baseline `{who, moving, facing, ender, beats}`): as
  `down_the_hall`, except **`ender` defaults to `circle`** (≡ `bendTheLine`) rather than
  `turnCouple`. `beats` default 8 (good=[8]).
- **preconditions / effect / normalization / facing / diagnostics:** **see `down_the_hall`** —
  the full specification applies unchanged, reading "Up" for the travel direction. Consequently:
  - `facing: forward` ⇒ ending facing **Up** ⇒ the line occupies its h4's **lower** row;
  - the gather from a base ring yields `[[0,0,0,0,0],[L2-B,R1-A,0,L1-A,R2-B]]` — identical to
    `swing` `where:sides face:up`, as required;
  - `bendTheLine` / `circle` place the **ends** in the **upper** row (the row toward travel) and
    the centers in the lower — the mirror of the `down_the_hall` case;
  - led by part of the set, the leaders move one place **up** and the dancers they pass step
    down (`down_the_hall`, "Led by part of the set").
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** as `down_the_hall`: no for the whole hands four, yes when led by
  part of the set.
- **sources:** CallersCompendium taxonomy `up_the_hall` MoveDef (identical params to
  `down_the_hall`; `ender` default **`circle`**, shared `_downTheHallEnders`). Verifier sources
  as `down_the_hall` — `TryLineOfFour` reads `\bup\b` to set the same transient line state
  (FigureSimulator.cs:2939).

### `form_short_waves`

- **summary:** Each hands four steps into a **wave of four across the set** — see
  `fundamentals.md` §8.5.1 for the geometry this entry applies.
- **params** (meets CallersCompendium baseline `{axis, balance, center, centerHand, sides,
  beats}`):
  - `axis` — direction, default `across`. Legacy `dir` values are accepted during migration;
    every other value raises `unsupportedParam`. `rightDiagonal` / `leftDiagonal` build the
    wave across hands-four boundaries and have no worked example on record; `along` would be
    a long wave (`form_long_waves`), not a short one; `in`, `out`, `up` and `down` name a
    direction of travel, not an axis.
  - `balance` — flag, default `false`. **No end-state effect** (styling), as `petronella`'s.
  - `center` — dancer set, default `role2s`. Who the source says ends in the two centre cells.
  - `centerHand` — handedness, default `left` (the CallersCompendium baseline's stated value).
    The hand the **centre pair** joins — not the hand the wave is
    named for, which is the outer join alternation makes its opposite.
    *(User-ruled: `centerHand` names the centre join, and the canonical duple-improper
    wave is `centerHand: left` — role2s joining left in the middle, neighbours right on the
    sides.)* This default used to read `right`, which contradicted `center` — see *the
    one-bit problem* below.
  - `sides` — dancer set, default `neighbors`. Who the source says the facing pairs are.
  - `beats` — int, default 4. Timing only.
- **the one-bit problem (why three params describe one thing):** a wave alternates hands along
  its length, so naming *either* join fixes the other, and fixing either one fixes every
  dancer's offset. `centerHand`, `center` and `sides` therefore all speak to a **single bit** of
  geometry. That makes two of them redundant — and therefore useful: they are **checked against
  the resulting arrangement rather than trusted**, and a contradiction is `whoMismatch`.

  ✅ **The two defaults used to contradict each other, and we honoured them anyway.**
  The baseline once paired `centerHand: right` with `center: role2s`, which cannot both hold
  from a duple-improper start — the canonical wave there is `centerHand: left` — so a record
  that omitted `centerHand` was refused for a contradiction between two values it never
  stated:

  ```
  REFUSED whoMismatch: form_short_waves names center:role2s with the ends giving left
  hands, but that offset puts L-B and L-A in the middle; the hand and the centre pair
  the figure names disagree
  ```

  That was a defect in the upstream taxonomy, and it was reproduced here deliberately:
  `compendium_rubric` verifies choreography *against* that taxonomy, so silently substituting
  a better default would have made this compiler answer for a dance the record does not
  describe. A pin in `test/io/known_upstream_defects_test.dart` locked the behaviour so that
  the day the default was corrected, that test would fail and point here. It did —
  `compendium_core` #1156 changed the default to `left` — and the pin was retired with the
  defect.

  The `Hand? centerHand` field remains nullable, and when it is absent `center` derives the
  hand (falling back to the canonical wave — centre **left**, sides right — when `center`
  fails to discriminate). The parser never leaves it absent, because upstream owns what an
  omitted parameter means; that path is reached by constructing the figure directly.
- **preconditions:**
  - `axis` other than `across` → `unsupportedParam`.
  - No complete hands four → `unresolvableDancerSet`.
  - A **stated** `sides` not matching the pairs actually standing face to face → `whoMismatch`.
  - A **stated** `center` not matching the pair the chosen hand puts in the middle → `whoMismatch`,
    unless one side of the set trading rows, or else both, makes the stated `center` and `sides`
    fit, when the wave forms that way (the **Gravitational Wave Detector**, `fundamentals.md`
    §8.5.10, user-ruled 2026-12-04, Hudson on Summer of '94, including that it applies to every
    wave, not only after an allemande). One trade serves the whole set,
    and two single trades that both fit are refused as ambiguous *(agent's calls)*.
    `pass_the_ocean` does not trade.
  - An **unstated** `sides` or `center` is not the source's word, so it is not refused: the wave
    forms with whoever is in position, and if the default (`neighbors` / `role2s`) does not hold
    the **`unstatedPairing` warning** says so *(user-ruled 2026-11-23, from the maintainer's own
    suggestion on Real to Unreal: warn rather than refuse when only a defaulted parameter fails)*.
    These two are the only defaults left unstated on parse, because they never move anyone;
    `centerHand` still takes its default, which fixes the geometry. `pass_the_ocean` reads its
    pairing on the wave it lands in.
  - Facing does **not** refuse (it never does): a band not already looking at itself across the
    set raises the **`facingPrecondition` warning** and the figure runs as though they turned.
    It is read on the settled set, where the wave seats the dancers, and a **Flexible** facing
    is skipped *(from review, 2026-12-04)*.
  - The **declared formation does not gate the figure**. Everything above is read off where the
    dancers actually stand. `formation.type` is fixed when the dance is loaded and never tracks
    where earlier figures have left people, so a Becket dance that has manoeuvred into an
    along-facing arrangement forms waves like any other set, and a set genuinely standing across
    is covered by the facing warning above. *(User-ruled: an earlier Becket refusal keyed on
    `formation.type` was dropped as testing the wrong thing.)*
- **effect:** each of the four corner dancers steps to `waveOffsetColumn` for their facing and
  the outer hand — **rows never change** (except by §8.5.10's trade), and the dancer whose step would leave the matrix holds
  while their opposite absorbs the whole offset (§8.5.1).
- **which role lands in the middle is an output, not an input.** The offset is derived from
  facing throughout, so the same hand puts different roles in the centre from different
  arrangements. The corpus confirms this directly: `balance wave of four` annotations carry both
  `(neighbor right, robin left)` — 289 occurrences — and `(neighbor right, lark left)` — 102 —
  i.e. the same outer hand with a different centre role.
- **normalization:** none on entry. On **exit**, §8.5.4 settles the offsets automatically for the
  next figure. This figure does not opt out of that rule, so forming short waves twice re-forms
  the wave from `c0`/`c4` rather than compounding two offsets.
- **facing (output):** **concrete alternating** (§8.5.3) — top row Down, bottom row Up. That is
  the facing the pairs already have at rest, read along the wave, so nothing extra is imposed.
- **interaction scope:** within the hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** CallersCompendium taxonomy `form_short_waves` MoveDef (renamed from
  `form_a_short_wave` at v21/#295). ContraDanceVerifier contributes **nothing**: `TryFormWave` is
  literally `return true`, and its `("wave", order, "RH"|"LH")` overlay never touches grid
  positions — a bookkeeping dodge around a 2×2 grid with nowhere to put an offset dancer
  (§8.5.2). Corpus frequencies from `figure_freq.tsv`.

### `form_long_waves`

- **summary:** The two **side lines** become waves running **along** the set. **Nobody moves** —
  this figure is facing and nothing else.
- **params** (meets CallersCompendium baseline `{who, whom, whomHand, balance, beats}`):
  - `who` — dancer set, default `role1s` (the baseline's value). The pair who
    face **in**; everyone else faces out. The field stays nullable and the *anchors* below can
    still resolve it, but a parsed record never arrives absent, so from JSON the anchors only
    ever corroborate. A `who` stated `unspecified` (v40: The Caller's Box's bare "form long wave")
    reads as `role1s`, as the same line did when it stated nothing *(agent's call, 2026-11-24, at
    the taxonomy-v40 sync; deferring it cost 76 compiling dances)*.
  - `whom` — dancer set, absent by default (the upstream `unspecified` sentinel). Whom you hold.
    An **anchor**: no end-state effect, but verified.
  - `whomHand` — handedness, absent by default (same sentinel). The hand you hold `whom` by. An
    anchor on the same footing; unlike a short wave's, it displaces nobody, because nobody steps
    anywhere to reach it.
  - `balance` — flag, default `false`. No end-state effect.
  - `beats` — int, default 0 (good=[0, 4]) — a formation label, or 4 when a balance is folded in.
- **why there is no offset:** §8.5.1's offset exists to let dancers who face *each other* join
  matching hands. In a long wave you join hands with the dancers **beside** you along your own
  line, whom you do not face, and the line already runs the way the wave does. No sideways step
  is needed — which is also why this figure can be danced by the whole set at once, ends
  included, rather than band by band.
- **`who` is a facing selector, not a set of movers** — it can afford to be, because there is no
  movement to scope. The baseline narrows its domain to invertible pairs for exactly this reason.
- **the anchors (`whom` + `hand`) — read twice over:** *(user-ruled)*
  - **They resolve.** A dancer's hands follow from their facing, and their facing follows from
    `who` — so naming the hold fixes the pair exactly as surely as naming the pair does. When
    `who` is absent, each candidate pair is formed and tested against the anchors, and a
    candidate is adopted **only when it is the only one that fits**. Anything less — no anchors,
    anchors that fit both, anchors that fit neither — falls back to the canonical `role1s`, so a
    record is never silently read as a dance it did not describe.
  - **They corroborate.** Once the pair is fixed, the anchor is a claim *about* the arrangement,
    so it is checked rather than trusted — the same move `form_short_waves` makes with `center`
    and `sides`. A contradiction raises the **`anchorMismatch` warning** and the figure runs
    unchanged: it never needed the anchor, so what is wrong is the description.
  - **Why `who` is nonetheless defaulted.** From a duple-improper start, `whom: neighbors` by the
    `right` is the **robins** facing in, not the baseline's `role1s`, so supplying the default
    on a record's behalf can make it contradict itself over a value it never stated. TCB writes
    exactly such a record: *"Balance long wave (NR, women face in)"*. The baseline's default is
    honoured regardless, by the same ruling that governs `form_short_waves`'s `centerHand`: this
    compiler verifies against the upstream taxonomy rather than improving on it. Here the
    anchors downgrade to `anchorMismatch`, a warning, so the figure still runs rather than
    refusing itself over a value the record never stated.
  - **Worked case:** duple improper, robins facing in ⟺ everyone holds their **neighbours** by
    the **right**. `whom: nextNeighbors` is impossible from there — nobody in a long wave holds
    hands across a grouping boundary — so it warns.
  - **The anchors do not size the set.** `whom` is deliberately *not* reported as a dancer set:
    it describes the hold, it does not reach for it, and a figure where nobody moves has no
    business expanding the set because a record named a distance.
- **preconditions:** none.
- **effect:** positions unchanged. Every dancer standing in a side column is faced **across** the
  set: `who` inward, everyone else outward. A dancer left off the side columns is skipped.
- **normalization:** none on entry beyond §8.5.4's automatic settling, which is what guarantees
  the side columns this figure faces.
- **facing (output):** **across, alternating in and out** — which is what makes balancing a long
  wave a balance right and left along the hall. The alternation follows from the role-scoped
  `who`: roles alternate down a line, so naming one lands the facings in, out, in, out. A `who`
  that does not alternate produces a line of joined hands that is not a wave; the figure still
  runs, since the arrangement is legal and only the label is wrong.
- **interaction scope:** the whole set.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** CallersCompendium taxonomy `form_long_waves` MoveDef (v21/#295 added `whom`,
  `hand` and `balance`; `who` decodes the facing-**in** pair). ContraDanceVerifier contributes
  nothing — see `form_short_waves`.

### `form_a_long_wave`

- **summary:** One role steps into the **centre column** and waves down the middle of the set;
  the other role holds its line.
- **params** (meets CallersCompendium baseline `{who, in, out, balance, beats}`):
  - `who` — dancer set, default `role2s`. Which role forms the wave.
  - `in` — flag, default `true`. Whether `who` steps into the centre column. *(Spelled `stepsIn`
    in code; Dart reserves `in`.)*
  - `out` — flag, default `false`. Whether `who` returns to the side lines. *(`stepsOut`.)*
  - `balance` — flag, default `true`. No end-state effect.
  - `beats` — int, default 8. Timing only.
- **why the figure is role-scoped is structural, not stylistic:** a rank holds **two** dancers
  and `c2` holds **one**, so a centre wave cannot be danced by everyone. Every rank contains
  exactly one of each role, so a role-scoped `who` puts exactly one dancer per rank in the centre
  and the counts land exactly.
- **`out` needs no code.** §8.5.4's normalization has already returned anyone standing in the
  centre to the line they left before this figure runs — and that is the same rule that evicts
  the other role when `who` arrives to take its place. So `in:false` is a positional identity,
  and `in:true` is well defined regardless of who was in the centre beforehand.
- **preconditions:** with `in:true`, every rank of an active hands four must hold exactly two
  dancers, exactly one of them in `who` — otherwise `unresolvableDancerSet`, per the capacity
  argument above. A dancer standing out at an end is outside every hands four and does not step
  in (`fundamentals.md` §10.3.2: she is left in the end row).
  Refusing rather than approximating is deliberate: guessing would strand a dancer in a line that
  is not theirs.
- **effect:** each active rank's `who` dancer moves to `c2`. `c2` is **exact — no offset** (see
  `form_long_waves` for why).
- **normalization:** none on entry beyond §8.5.4.
- **facing (output):** each mover faces **the direction they travelled** — from `c0` across-east,
  from `c4` across-west. This alternates down the set for free, because consecutive ranks step in
  from opposite lines, so nothing is invented. Non-movers keep their facing.
- **interaction scope:** every active hands four.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** CallersCompendium taxonomy `form_a_long_wave` MoveDef.
  ContraDanceVerifier contributes nothing — see `form_short_waves`.

### `rory_o_more`

- **summary:** Dancers standing in a wave balance and then **slide one place sideways**, keeping
  the wave and swapping which hand is which.
- **params** (meets CallersCompendium baseline `{who, balance, slide, beats}`):
  - `who` — dancer set, default `everyone`. Which dancers slide; a role is that role's pass in
    the centre (see "one role's slide" below). *(The baseline also lists
    `centers`; we have no `centers` in `WhoSet`, so a record naming it is a parse error. That is
    the right outcome — inventing a positional `who` value would let it silently mean something
    else.)*
  - `balance` — flag, default `true`. **No end-state effect** (styling).
  - `slide` — hand, default `right`. The side each dancer steps toward.
  - `twoPlaces` — dancer set (taxonomy v40), optional: the dancers who slide **two** places
    rather than one. Caller's Box writes it "Slide right, men slide two places (W past N, M past
    (N;M))": the named pair slides past their neighbour as everyone does, then past each other.
    So after the one-place slide the two of them in each hands four pass along the line: each
    **keeps their row and takes the other's column**, keeping their facing *(user-asked
    2026-12-02; Hudson, 2026-12-09, on New Be Do Be Do: "larks don't trade completely, they retain
    their rows and only trade columns")*. From a short wave facing in, that leaves each row's
    two side by side facing the same way, a two-faced line, and the checks on a two-faced line
    apply after it (a flagged Rory O'More is refused, as any figure leaving one standing is).
    They can pass only as the wave's **two centre dancers** after the one-place slide, so a pair
    the slide leaves at the ends of the wave, a hands four in which other than exactly two of them
    slid, and a set in long waves (whose second place would reach into the next hands four) are
    refused (`unresolvableDancerSet`) *(agent's calls)*. A hands four nobody slid in is left alone.
    Only `role1s` and `role2s` are read; `ends`, which has no `WhoSet`, and any other set are
    deferred. Where a one-place slide would step a dancer off the grid, a `twoPlaces` Rory O'More
    is read as the group's slide alone: the named pair trade columns, and nobody else moves. This
    reading is taken only when `who` is everyone, every active dancer has a settled facing, the
    pair are the short wave's two centres in each hands four, and each of them slides toward the
    other; otherwise the slide's refusal stands. It is chosen for the whole set, not per hands
    four *(agent's calls, 2026-12-03; the one-place-then-pass reading is tried first)*. A slide
    off the set with no `twoPlaces` is refused as before. (Until 2026-12-03 the import also wrote
    `twoPlaces` for "Men slide right (past M)"; that line is now `who`, below.)
  - **one role's slide** (`who` is `role1s` or `role2s`, no `twoPlaces`): Caller's Box "Women
    slide right (past W)" after "Balance wave of four (NL,WR)" (Renewal, 10679). The women, the
    short wave's centres joining the hand they slide toward, slide past each other and **trade
    columns**, each keeping their row and facing, as the pair sliding two places does
    *(agent's call, 2026-12-09, extending Hudson's two-place ruling: before then they traded
    rows too)*; everyone else stays where they are *(Hudson's note on Renewal;
    he chose on 2026-12-03 to record the line as the role's Rory O'More)*. The evidence for
    reading the role as the centres: in the Caller's Box snapshot of 2026-03-04 (24,107 records,
    counted 2026-12-03), every one of the 65 lines "Men/Women slide left/right (past M/W)" that
    follows "Balance wave of four (…)" names that role as the wave's centre, joining the slide's
    hand. The code cites this paragraph. A hands four where the role is not the two centres, or
    where they would slide apart, is refused (`unresolvableDancerSet`), rather than stepped one
    cell each *(agent's call)*.
    From the side lines the figure first forms **that role's** wave: the role in the centre,
    joining the hand it slides toward, the sides as they stand, or with one side or both trading
    rows when only that seats the role there (the Gravitational Wave Detector, `fundamentals.md`
    §8.5.10; user-ruled 2026-12-04, as Renewal and Laura's Contra need it). A dancer facing across the set
    or with no settled facing is turned to face along it as a wave stands (§8.5.1); one facing
    the wrong way along the set is not, and the ordinary reading below is tried instead
    *(agent's calls)*. A `who` naming a number (`ones`, `twos`) still slides step by step.
  - `beats` — int, default 8. Timing only.
- **one rule, both wave orientations:** every sliding dancer steps **one cell toward their own
  named side**, computed from **their own facing** (`turnedRight` / `turnedLeft`, `facing.dart`).
  Because a wave alternates facing, that single sentence produces the two very different-looking
  pictures the figure is known by:
  - **Short wave** (dancers facing along the hall): their sides are **columns**, so the slide moves
    **across** the set and no one changes rank. `[[. R1-A . . L1-A], [L2-B . . R2-B .]]` slides
    right to `[[R1-A . . L1-A .], [. L2-B . . R2-B]]`.
  - **Long waves** (dancers facing across the hall): their sides are **ranks**, so the slide moves
    **along** the set and no one changes column — each band's two ranks trade.
- **facing is unchanged.** A slide changes which hand you give, not where you look. This is what
  makes the return slide an exact inverse.
- **handedness needs no detection.** The slide a given wave cannot take is exactly the one that
  walks a dancer off the end of the matrix, so the grid boundary refuses it and no separate
  reading of the wave's handedness is needed. From the canonical wave a left slide fails; from the
  slid position a right slide fails and a left slide returns everyone home. (With `twoPlaces`, a
  slide the boundary refuses may still be read as the named group's slide alone; see above.)
- **from the side lines:** when every dancer of an active hands four is in `c0` or `c4` (nobody
  stands in a wave) and each pair already looks at the other across its band (top row down,
  bottom row up — the facing `form_short_waves` needs, so nobody is turned), the figure first
  forms the short wave its slide implies: `slide: right` from the right-hand wave (ends giving
  right, the centre pair left), `slide: left` from the left-hand one. Who ends in the centre
  follows from the hand and is not checked against a role (one role's slide forms that role's
  wave instead, turning dancers facing across or unsettled; see above). The whole hands four steps into the
  wave whatever `who` names; `who` still chooses who slides *(agent's call)*. Then it slides as
  below. *(User-ruled 2026-11-23: many Caller's Box records start in or form that wave and the
  import does not carry it; a dancer can slide only toward the hand they hold, so the slide names
  the wave.)* A set already in a wave is slid as it stands. No warning is raised for the formed
  wave: a Rory O'More implies its wave as a `petronella` implies its ring *(user-ruled
  2026-11-23)*.
- **standing out:** a couple standing out at an end neither steps into the wave nor slides
  (`fundamentals.md` §10.3.2).
- **preconditions** (all `unresolvableDancerSet`):
  - Any slider would land **off the grid** → refused. This is the handedness rule above, and it is
    a refusal rather than a silent hold on purpose: a figure that quietly moved nobody is the one
    outcome worth never producing. The exceptions: when `who` is everyone and `twoPlaces`
    names the wave's centre pair, settled and sliding toward each other, that group's slide alone
    is danced instead (see `twoPlaces`); and one role's slide is the centres' pass, not steps
    (see above).
  - Any slider has `Facing.flexible` → refused; there is no side to step toward (except on the
    side lines before one role's slide, which turns them into its wave).
  - A landing is **occupied** — by a held dancer, or by another slider — → refused. (`Formation`
    throws on a shared cell, so this must be caught before projection.)
- **§8.5.4 exemption:** `preservesWaveOffsets => true`. This is a wave figure that reads the wave,
  so normalizing the offsets away before it ran would delete its entire subject. It is on that
  list alongside `balance`, `stand_still` and a quarter-amount `allemande`.
- **effect:** the landings computed above, applied together.
- **interaction scope:** the whole set except a couple standing out (waves span bands).
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** user worked examples — all four short-wave cases (right and left from both the
  canonical and the slid position) and both long-wave slides in *United We Dance*.
  CallersCompendium taxonomy `rory_o_more` MoveDef. ContraDanceVerifier `TrySlide` reads its swap
  targets from free-text annotations rather than the structured `who` and falls back to a
  degenerate row swap, so it contributes nothing.

### `pass_the_ocean`

- **summary:** Facing couples **pass across the set** and land in a **wave of four**.
- **params** (mirror `form_short_waves`' names): `where` (default `across`), `balance`, `center`
  (default `role2s`), `centerHand` (default `left`), `sides` (default `neighbors`), `beats`
  (default 4).
- **effect — three composed steps:**
  1. `reflectBands(columns: true)` — everyone crosses over. Each rank keeps its two dancers and
     they trade columns. *(This is the user-confirmed decoding of the verifier's
     `MapWaveToGrid` net effect, and it is what the prose "pass through" describes.)*
  2. **Impose the wave's resting facing** — top row `down`, otherwise `up`.
  3. Delegate to `form_short_waves` with this figure's own wave params, which applies the §8.5.1
     offset and runs that figure's cross-checks.
- **why step 2 is load-bearing rather than decoration:** the §8.5.1 offset is **derived from
  facing**, and `waveOffsetColumn` returns **zero displacement** for an across-facing dancer. The
  entry state this figure requires is across-facing — so without step 2 the delegate would produce
  a **settled set masquerading as a wave**. It is also what makes the wave's handedness follow the
  stated `centerHand` rather than whichever way the set happened to arrive.
- **entry state — a warning, never a refusal:** the standard definition passes through to face
  your partner first, so the figure wants an across-facing set. A set facing along the hall raises
  the **`facingPrecondition` warning** and the figure runs anyway. *(User-ruled, restating the
  standing rule: facing must only ever be a compiler warning.)*
- **worked example** *(user-ruled — the prose reading)*: from
  `[[L2-B . . . R2-B], [R1-A . . . L1-A]]` with everyone facing across, `centerHand: left` gives
  `[[. R2-B . . L2-B], [L1-A . . R1-A .]]`.
- **preconditions:** inherited wholesale from the delegate — including its `sides` / `center`
  cross-checks and its axis restriction — because the delegation goes through the public `apply`
  rather than round the outside of it. An **unstated** `sides` or `center` that does not hold on
  the landed wave raises the **`unstatedPairing` warning** in this figure's own name, as the
  delegate does *(user-ruled 2026-11-23)*.
- **a numbered neighbour** (`sides: nextNeighbors`, which is how "Pass the ocean" then "Balance
  wave of four (N2R,WL)" arrives; `thirdNeighbors` for "(N3R,WL)"): the figure covers the distance
  once, as every figure naming a distance set does (see "The distance sets are absolute" above),
  and the delegate forms the wave in the hands fours the figure is danced in, with nothing left to
  travel. Until 2026-12-22 the delegate took the whole distance again from no progressions: at an
  odd distance it stepped out a second time and formed or checked the wave in the wrong hands
  fours, and at an even one it refused the couples as still having the distance to travel.
- **interaction scope:** the whole set.
- **h4 contribution** (D7): 0.
- **progression-eligible:** no.
- **sources:** user worked example and ruling. CallersCompendium taxonomy `pass_the_ocean`
  MoveDef. ContraDanceVerifier `TryPassTheOcean` (user-confirmed translation, step 1).

### `hey`

- **summary:** A **reel of four** — the dancers weave past each other along a line of four,
  without taking hands.
- **params** (meets CallersCompendium baseline; no `beats`):
  - `pass1` — dancer set, default `role2s`. The pair, **or pairs**, who dance the first pass. If
    they stand one on each side of the set the hey opens in the **centre**; if they stand as two
    same-side pairs covering the whole hands four, it opens with the **side** pass and the centre
    pass falls to `pass2`.
  - `length` — enum {`lessThanHalf`, `half`, `betweenHalfAndFull`, `full`}, default `half`.
  - `pass2` — dancer set, **nullable**. The pair who dance the **second** pass. Normally an
    **anchor** on the side pass (see below); in a side-opening hey it is instead the **selector**
    for the centre pair, and its absence is a refusal.
  - `meetTarget` — dancer set, **nullable**. Whom the dancers meet when the weave stops part
    way. A `lessThanHalf` hey is danced only when it is stated (see below); it is carried for
    record fidelity and has no further end-state effect. On a `half` or `full` hey it says whom
    the dancers end facing (taxonomy v42, user-ruled 2026-12-29); they land the same whoever that
    is, so it is not read, and no value of it stops the hey (agent's call).
  - `shoulder` — hand, default `right`. Which shoulder passes. **Styling only**, as for `pass_by`.
  - `where` — direction, default `across`. The axis the line of four lies along.
  - `rico1`–`rico4` — flags, default `false`. Ricochets, numbered by centre meeting.

- **⭐ the permutation, derived rather than ported.** A reel is **not** a sequence of pair
  exchanges — composing four literal pair swaps gives the identity, which is plainly wrong for a
  half hey. Each pass instead *advances* a dancer one place along the line. Numbering the line
  `[end, centre, centre, end]` as `[a, b, c, d]`, the four passes of a half hey are:

  | # | pass | line after |
  |---|---|---|
  | 1 | the centres `b, c` meet and pass | `a c b d` |
  | 2 | each pair at the ends passes | `c a d b` |
  | 3 | `a, d` — now the centres — pass | `c d a b` |
  | 4 | each pair at the ends passes | `d c b a` |

  **The line ends reversed.** Reversal maps position 1 ↔ 4 and 2 ↔ 3, so an end lands on the other
  end and a centre on the other centre: **each pair exchanges within its own slot**, and nobody
  moves between the centre and the ends. A full hey is that twice over — the identity.

- **effect:** In each complete hands four, read the band as an across-the-set line of four
  (`west-outer, west-inner | east-inner, east-outer`). The **inner** two are whichever pair
  `pass1` names; the remaining two are the ends **by construction**. Exchange each pair within its
  own slot per the parity rule below (three passes, `lessThanHalf`, place differently; see
  below). Facing is left `flexible`.
- **state-dependent on purpose.** From a Duple Improper start with `pass1: role2s` the Robins are
  diagonally opposite, so this reads as the familiar same-role **diagonal** swap; had the named
  pair been standing across a rank, the identical rule yields a **within-rank** exchange.
  Hard-coding the Duple Improper answer would be wrong everywhere else in the set. *(The prior
  verifier hard-codes exactly that answer — its fixed same-role swap is the DI evaluation of this
  rule, not a competing model. §1.1 held; nothing needed reconciling.)*

- **⭐ ricochets — a suppressed centre meeting.** The pair approach, bump, and return the way they
  came instead of passing through. Re-walking the reel with pass 1 suppressed gives
  `a b c d → d b c a` (the ends traded, the centres did not), so a ricochet is exactly *"that pair
  does not exchange"*.
  - A half hey has **exactly two centre meetings**: the pair who meets first at the first, the
    other pair at the second. *Who* meets in the centre alternates — so `rico1`/`rico3` are the
    **first-meeting pair's** two meetings and `rico2`/`rico4` the other pair's. They are not
    "first and second dancer". When the hey opens in the centre the first-meeting pair is the
    `pass1` pair; when it opens on the side it is the `pass2` pair (see the side-opening section
    below).
  - Because an exchange is an **involution**, two unsuppressed meetings cancel. A pair ends
    swapped exactly when it met an **odd** number of unsuppressed times. This is why a plain full
    hey is the identity, and why `rico1` alone on a full hey *does* produce a swap.
  - **User worked examples**, all from `[[R1-A . . . L1-A], [L2-B . . . R2-B]]`, held verbatim as
    regression anchors in `test/ops/hey_test.dart`:

    | call | result |
    |---|---|
    | plain half | `[[R2-B . . . L2-B], [L1-A . . . R1-A]]` |
    | `rico1` | `[[R1-A . . . L2-B], [L1-A . . . R2-B]]` |
    | `rico2` | `[[R2-B . . . L1-A], [L2-B . . . R1-A]]` |
    | `rico1` + `rico2` | identity |

- **`pass2` names the second pass, not the ends.** A hey's passes alternate between the centre and
  the sides: `pass1` meets in the middle, and the *second* pass happens on the two sides at once.
  Because the centre pair **cross** as they pass, each comes out beside the end dancer who was
  standing on the far side — so the side pairs are centre-west with end-east, and centre-east with
  end-west, never the two ends with each other. In Duple Improper the dancer across the set is the
  partner, so a hey there has a **partner** second pass. A ricochet on that first meeting
  (`rico1`) is the exception: the centre pair do not cross but go back the way they came, so each
  passes the end dancer on their **own** side, and from a Duple Improper start that is the
  neighbour ("Ricochet hey (M ricochet;NL;…)") *(agent's call, 2026-12-02: across the Caller's Box
  corpus this clears the warning from 59 dances and raises it on 1)*.

  > This corrects an earlier reading of `pass2` as "the ends pair", which `compendium_core`'s `hey`
  > MoveDef commented it as until #3199; core's own Caller's Box dialect fills the parameter from
  > the second entry of the pass list, which is the reading above. Note also that `rico1`..`rico4`
  > number **centre meetings only**, so they do not share numbering with `pass1`/`pass2` — the
  > dialect assigns ricochet flags to odd pass-list positions for exactly that reason.

- **`pass2` is an anchor, not a selector** (the `form_long_waves` precedent) **when the hey opens
  in the centre**: once `pass1` is resolved the side pairs follow by construction, so a stated
  `pass2` cannot select anyone. It is checked against the pairs the figure derived and reported
  through `anchorMismatch` when the two disagree. The hey still weaves as `pass1` describes; only
  the second pass is misdescribed.

- **⭐ a hey may open on the side, and then `pass2` does select.** Which pass comes first is read
  off the floor, not declared: a pair standing one on each side of the set can only meet in the
  middle, and a pair standing on the same side can only pass there. So when `pass1` resolves to
  two same-side pairs that between them cover the hands four, the opening pass is the side pass —
  danced on both sides at once — and the centre pass is the second.

  Nothing else can then say who meets in the middle. *The Carousel* (Caller's Box 10324) reaches
  its hey through `role2s allemande left 1½`, which swaps a diagonal and leaves each couple
  standing together on one side; in the state that produces, **both** role pairs span the set, so
  either could be the centre pair. Its record resolves it by naming `pass2: role1s`. An absent
  `pass2` there is a refusal, never a guess, per the anchor doctrine.

  One same-side pair is **not** enough: a side pass happens on both sides simultaneously, so a
  lone pair names half of it. Duple *proper* with `pass1: role2s` is that case — both Robins east,
  nobody named opposite — and it stays an `unresolvableDancerSet` refusal.

  **A side-opening half hey ends like a centre-opening one** *(user-ruled 2026-11-23)*. Walking
  the four passes from `[a, b, c, d]` with the side passes first — `b a d c`, then `a, d` meet in
  the centre → `b d a c`, the sides again → `d b c a`, then `b, c` in the centre → `d c b a` —
  reverses the line, as a centre opening does. So the pair who meet first in the middle (the
  `pass2` pair) exchange, and so does the other pair. On The Carousel's post-allemande state
  `[[R2-B . . . L1-A], [L2-B . . . R1-A]]` with `pass1: partners, pass2: role1s`, a half hey
  gives `[[R1-A . . . L2-B], [L1-A . . . R2-B]]`: each couple ends on the other side. Until
  this ruling it was deferred for want of a worked example.

  **Ricochets are not deferred here.** They number **centre meetings**, never passes (user-ruled;
  the exceptions are out of scope), and opening on the side changes neither how many centre
  meetings a pair has nor which pair has the first of them — it only moves that meeting from pass
  1 to pass 2. So `rico1`/`rico3` still belong to the pair who meets first, which in a side
  opening is the `pass2` pair. Worked through on The Carousel's post-allemande state
  `[[R2-B . . . L1-A], [L2-B . . . R1-A]]`:

  | call | result |
  |---|---|
  | plain full | identity |
  | `rico1` (the Larks, who meet first) | `[[R2-B . . . L2-B], [L1-A . . . R1-A]]` |
  | `rico2` (the Robins) | `[[R1-A . . . L1-A], [L2-B . . . R2-B]]` |
  | `rico1` + `rico3` | identity |
- **⭐ three passes, stopping to face the next neighbours** *(user-ruled 2026-11-24: Caller's
  Box's "Hey 1/2 (…); face N2", and only that wording, is a less-than-half hey stopping at the
  next neighbours)*. The Caller's Box import writes that half hey as `length: lessThanHalf,
  meetTarget: nextNeighbors` (2026-12-29), unless it has a ricochet on either centre meeting or a last pass
  marked partial ("~"), which are left as the import read them (agent's call). The weave stops
  where the last pass of a half hey would begin. Any other `meetTarget` (a ContraDB "hey until
  partners meet", say) is refused. From the half-hey table above:
  - **opening in the centre**, the line after pass 3 is `c d a b`: each centre ends in the place of
    the end on the far side, and that end in the centre's, so in the standard Duple Improper
    hands four `[[R1-A . . . L1-A], [L2-B . . . R2-B]]` (`pass1: role2s`) every couple crosses
    the set in its own row: `[[L1-A . . . R1-A], [R2-B . . . L2-B]]`. Each dancer ends facing the
    one they would have passed next, along the side.
  - **opening on the side**, the walk above gives `d b c a` after pass 3: the `pass2` pair, who
    met in the centre, exchange and the other pair end where they started. On The Carousel's
    post-allemande state with `pass1: partners, pass2: role1s` that is
    `[[R2-B . . . L2-B], [L1-A . . . R1-A]]`.

  Measured on the Caller's Box mirror against `rubric` at `62ff7198`, this compiles four dances
  that failed before and loses *Roll Reversal* (10697), which compiled only with the fourth pass;
  shipping it with that loss was Hudson's call (2026-11-24).
- **preconditions:**
  - `where: along` → `unsupportedParam` (deferred).
  - On a **diagonal** (`leftDiagonal`, `rightDiagonal`), a **half** hey dances as the diagonal
    `right_left_through` on the same diagonal, landing, progression flag and count included, and a
    **full** hey leaves everyone where they stood *(user-ruled 2026-12-05, Hudson: "Diagonal half
    heys work like diagonal right and left throughs. Diagonal full heys are (almost always)
    no-ops.")*. Reading every diagonal full hey as a no-op, and keeping a ricochet or any other
    length on a diagonal deferred (`unsupportedParam`), are the agent's calls. Its passes are not
    walked, so on a diagonal `pass1` chooses no band phase or reach, `pass2` may name `shadows`
    and is not checked as an anchor, the hey leaves no short-wave reading, it does not follow an
    N2 figure one phase over, and Caller's Box Becket dances count a half one as the obvious
    progression move (agent's calls, 2026-12-05).
  - `length` of `betweenHalfAndFull` → `unsupportedParam`. It stops the weave mid-pass, leaving
    dancers in the middle of the set rather than in the corners the matrix is defined over
    (fundamentals §8). "Valid but out of scope", not "malformed".
  - `length` of `lessThanHalf` with a `meetTarget` other than `nextNeighbors`, or with `rico1`
    or `rico2` →
    `unsupportedParam`. Only the three-pass reading below is built.
  - `rico3` / `rico4` below a **full** hey → `unsupportedParam`. Each pair has only one centre
    meeting in a half, so these name a meeting that never happens — refused rather than ignored.
  - `pass1` resolves to neither **one spanning pair** nor **two same-side pairs covering the hands
    four** → `unresolvableDancerSet`. The two readings are the centre opening and the side opening;
    anything else names a pass with no place to happen.
  - A side opening with `pass2` absent, or with a `pass2` that names no single spanning pair →
    `unresolvableDancerSet`. There the anchor is the only thing that can identify the centres.
  - A side opening is danced at `half` and `full`, like a centre opening (user-ruled
    2026-11-23), and at `lessThanHalf` as three passes (see above); `betweenHalfAndFull` is
    refused by the `length` bullet above. Ricochets are
    **not** refused there; see the side-opening section above.
  - A band holds other than four dancers, or there is **no complete hands four** →
    `unresolvableDancerSet`.
- **facing:** `flexible` for all four. A hey ends mid-flow, and what a dancer looks at depends on
  what is called next (fundamentals §6).
- **after an N2 figure:** an unflagged hey across whose first pass names a role set or `partners` (and
  whose second pass names one of those or a distance set an odd distance away), straight after
  a figure reaching an odd distance, is danced in the grouping that figure reached; see "A hey after an N2 figure follows it too" *(agent's
  call, 2026-11-24)*.
- **interaction scope:** one hands four across; two neighbouring hands fours for a diagonal half
  hey, as for the diagonal `right_left_through`.
- **h4 contribution** (D7): 0, or 1 for a diagonal half hey.
- **progression-eligible:** **yes** (user-ruled).
- **sources:** derived from first principles and confirmed against **user worked matrices** (the
  four centre-opening rows above) and user rulings on ricochet numbering, ending facing and
  progression-eligibility. The user's ruling is that `rico1`–`rico4` **always** name centre
  passes, exceptions being out of scope; the side-opening ricochet table above is *derived* from
  that ruling plus the involution argument, not supplied.
  CallersCompendium taxonomy `hey` MoveDef for the param surface — the adapter structures heys
  natively, with names matching this implementation. ContraDanceVerifier `FigureSimulator.cs`
  contributes the DI special case only; **its ricochet code path is not authoritative** —
  `SYSTEM_REFERENCE.md` lists "Ricochet hey" as intentionally skipped and `DanceData.cs` filters
  ricochet dances out of the corpus, so that code was never validated against a real dance.
- **covered by two golden dances**, `last_hey.json` (centre opening, and the record that settled
  `pass2`) and `the_carousel.json` (side opening, where the compile itself is the assertion since
  a centre reading refuses). **Ricochets remain uncovered by any golden**, and cannot easily be:
  no probed corpus dance *discriminates* between the candidate permutations, because a following
  partner swing normalizes the difference away. Confidence there rests on the derivation and the
  worked matrices, not on the corpus.

<!-- Figure entries will be appended here using the template above. -->
