# ContraCompiler — Implementation Guide

> **What this doc is for.** The other four docs say *what is true*:
> `fundamentals.md` is the domain state-model (the hall, the matrix, dancers,
> progression), `architecture.md` is the execution model (the pipeline and its
> resolved design decisions), and `taxonomy.md` is the figure catalogue (one
> entry per move, with its params and rulings). `status.md` is the dated corpus
> and implementation snapshot.
>
> **This doc says where that lives in the code and how to change it safely.**
> It is the orientation an incoming session needs before touching anything: the
> layering, the load-bearing invariants, the traps that have actually bitten,
> and the checklist for adding a figure. When this doc and the code disagree,
> **the code is right** — fix this doc.

---

## 1. The one-paragraph model

A dance is an ordered list of parameterized **figures** applied to an immutable
**formation** (a 6-wide matrix of dancers), followed by a check of the resulting
state against an independently computed **oracle**. Everything is a pure
function; errors are values, never exceptions. The compiler's whole job is to
run the fold and answer one question — *did the dancers end up where the dance
claims they would?*

```
JSON record ──parse──▶ Dance ──compile──▶ Compiled | Mismatch | CompileError
                         │                    ▲
                         │                    │
                    figures[]       actual == expected (or ≤1 column off)
                         │                    │
                    fold over ──────▶ actual  │
                                              │
              success criterion ────▶ expected┘   (computed from the START alone)
```

---

## 2. Package map

```
lib/
  contra_compiler.dart          barrel — the public surface
  src/
    domain/                     the state model. no behaviour beyond geometry-free accessors
      dancer.dart               DancerId (invariant) + DancerState (mutable) + bitmask codec
      formation.dart            Formation: entity map -> matrix projection, equality
      formation_type.dart       DupleImproper / ProgressedImproper / BecketCw / BecketCcw + end-number rules
      facing.dart               Facing enum + turnedLeft/turnedRight/reversed
      position.dart             Position(row, col), kColumnCount
      role.dart                 Lark / Robin + bitmask
      couple_number.dart        CoupleNumber one/two + bitmask
      starting_formations.dart  formation type + size -> concrete starting matrix
    geometry/
      geometry.dart             bands, groupings, waiting-out, rings, travel direction
    ops/
      operation.dart            sealed Operation base + `part` directives for every figure
      figures/*.dart            35 part files, one family each (containers.dart: modifier, meanwhile, nested sequence)
      params.dart               shared param enums (Hand, WhoSet, Direction, ...)
      who.dart                  who-set resolution + cross-hands-four refusal
      transforms.dart           reusable state transforms (swaps, reflections, waves)
      diagnostics.dart          ErrorKind / OpError / WarningKind / Warning
    engine/
      compiler.dart             Dance + compile() — the pipeline
      invocation.dart           OperationInvocation — figure + progression flag
      sizing.dart               computeHandsFour
      success_criterion.dart    the oracle
      end_normalization.dart    §10.2 progression end behaviour
      end_effects.dart          §10.7 which waiting pair a refused figure retries with, traded in place; §10.7.1 the circle ½ mirror
      allemande_waves.dart      §8.5.8 the short waves an allemande, shoulder round or hey can leave, and §8.5.11 a pass through out of short waves read on the side lines, for the retries
      spin_orbit.dart           §8.5.9 the Spin Orbit Decoupler: a centre same-role swing ended with each pair in the other's place, for the retry
      figure_fold.dart          FigureFold — threads figures, holds progressions with nobody at an end, mirrors a circle ½
      compile_result.dart       sealed Compiled / Mismatch / CompileError
      result.dart               Result<T, E> — Ok / Err
    io/
      dance_json.dart           the name->constructor registry and the parse boundary
      roles_notation.dart       "R1-A . . . L1-A" <-> Formation, for tests and fixtures
```

**Dependency direction is strictly downward:** `io -> engine -> ops -> geometry
-> domain`. Nothing in `domain` knows a figure exists. `ops` never imports
`engine`.

### 2.1 Why the figures are `part` files

`Operation` is **sealed**, so the taxonomy is a closed set no code outside this
library can extend. Dart only allows a sealed hierarchy to span files via
`part`, so every figure file is a `part of '../operation.dart'`. The cost is
real and worth knowing: **a figure file has no import list of its own** — every
import it needs must be declared in `operation.dart`. Adding a figure that needs
a new type means adding that import at the top of `operation.dart`.

### 2.2 What the barrel does and does not export

`transforms.dart` is **not** exported. It is internal vocabulary; consumers get
`operation.dart`, `who.dart`, `params.dart`, `diagnostics.dart` and the domain.
Anything inside `lib/` that needs a transform imports it directly
(`compiler.dart` does exactly this for `normalizeWaveOffsets`).

---

## 3. The state model

### 3.1 Entity-primary, matrix-derived

`Formation` stores `Map<DancerId, DancerState>`. The matrix is a **projection**
computed on demand by `toMatrix()`. This is the single most consequential design
choice in the codebase:

- **Facing, number and waiting-out travel with the dancer automatically.** A
  figure moves a person; it does not have to remember to carry three other
  fields alongside the position. A figure that means otherwise has to say so:
  a diagonal `chain` leaves the waiting-out mark with the place when it trades
  a dancer with a couple waiting out (`taxonomy.md`, `chain`).
- **Equality is over the projection**, so facing and waiting-out state are
  excluded from success comparison *for free* — they were never in the cell
  value. This is `architecture.md` §3.5 implemented by construction rather than
  by a comparison that remembers to skip fields.
- **The cost:** the map cannot structurally prevent two dancers sharing a cell.
  `toMatrix()` re-imposes that and **throws `FormationProjectionError`** on a
  collision or an off-grid dancer. The `Formation` factory calls `toMatrix()`
  eagerly and discards the result purely to validate.

> **Trap.** `FormationProjectionError` is a genuine *compiler defect* signal, not
> a dance error. If a figure can produce a collision from legal input, catch it
> in that figure's preconditions and return an `OpError` instead. Never let it
> reach the caller — and never wrap the fold in a `try` to make it go away.

### 3.2 Identity vs. state

| | Type | Changes during a dance? |
|---|---|---|
| couple letter + role | `DancerId` | **never** — safe map key |
| position, number, facing, waitingOut | `DancerState` | yes |

`DancerId.coupleIndex` is what `homeGrouping(id) = coupleIndex ~/ 2` reads, and
that is *home*, not *here* — the grouping a couple started the repetition in.
That distinction is load-bearing for the distance-named dancer sets (§6.3).

### 3.3 The cell encoding

`encodeDancer(id, number) = coupleBits | (number.bit << 2) | role.bits`, with the
couple id as a **one-hot** field from bit 3 up. One-hot means a couple's
contribution is stable regardless of set size (A is always 8). `decodeDancer`
validates one-hot-ness and returns `null` for anything malformed.

**Facing is deliberately absent from the encoding.** That is the mechanism
behind §3.5's equality rule.

---

## 4. The execution pipeline, in code

### 4.1 `compile(Dance)` — `engine/compiler.dart`

```
1. seed warnings   <- dance.warnings (parse-time) + _oneSidedHallWarnings (dance-level pre-scan)
2. refuse          <- _unperformedProgression: claims a progression, flags none
3. size + build    <- dance.requiredHandsFour, then dance.instantiate()
4. fold            <- FigureFold(); for each figure:
                        a. figure.operation.lint(state)  -> warnings, stamped with opIndex
                        b. fold.step(figure, state, index:)
                             figure.applyHolding(...) -- a flagged figure with no whole
                               couple at either end is HELD (no change-over yet)
                             a circle taking everyone across trades the couples out at the
                               ends, if a figure other than a progression or swap sent them
                               all out (fundamentals §10.7.1)
                             then, if this figure is flagged and ran its own change-over:
                               any held progression is overtaken (given up, reported)
                             else, if a progression is held:
                               finishHeldProgression(...) once a whole couple is at an end
                             then, if a progression is still held (this figure's own
                               included), the set is Becket, and not inside
                               withEndNumbersAsDanced (step 16):
                               becketCouplesRoundTheEnds(...) -- a couple that has gone
                               round an end in the lines takes its new line's number;
                               the hold itself is left as it was (fundamentals §10.2.5)
                             if flagged, progressions += progressionCount (counted where flagged, held or not; a flagged diagonal slice or diagonal right_left_through counts two)
                        c. Err  -> if the error names a dancer of a pair alone at an end who
                                   stood still while others moved, and who stood out of
                                   that figure or saw every middle dancer move
                                   (endEffectCandidates),
                                   re-fold from here with that pair traded in place
                                   (tradeInPlace; each end at most once); keep it only if it
                                   Compiles, with an endEffectSwap warning (fundamentals §10.7)
                                   else, for each reading of the figure before (the
                                   short waves of waveReadingAfter: allemande, shoulder
                                   round, hey; then a centre same-role swing ended with
                                   each pair in the other's place, spinOrbitReadingAfter;
                                   then a pass through out of short waves settled on the
                                   side lines, settledReadingAfter; then, only inside
                                   withShadowPhaseKept (step 14), the shadows' grouping a
                                   figure naming shadows can leave, shadowPhaseReadingAfter),
                                   if this figure
                                   has not been retried on this path, re-fold from
                                   here with the set in that reading; keep the first that
                                   Compiles, with an allemandeWaveRetry, spinOrbitRetry,
                                   passThroughSettledRetry or shadowPhaseRetry warning
                                   (§8.5.8, §8.5.9, §8.5.11, §10.15)
                                   else, past a whole-turn allemande, re-fold from the
                                   allemande with the short waves of the figure before it
                                   else, for each remembered reading of an earlier figure
                                   (step d), in order, re-fold from the figure after it
                                   with the set in that reading; keep the first that Compiles
                                   else, only inside withEarlierEndTrades (step 9), for each
                                   earlier figure of this fold, in order: each pair
                                   endEffectCandidates offers there (error not checked) that
                                   it would not still offer here, traded in place before
                                   that figure, re-folded from it; keep the first that
                                   Compiles, with an endEffectSwap warning (§10.7)
                                   else return CompileError(opIndex, opName, error, warnings)
                        d. Ok   -> state = value; if the figure has a short-wave or
                                   spin-orbit reading, remember it and the fold so far
   then            <- a held progression never finished -> heldProgressionUnfinished warning
5. oracle          <- expected = _expectedEnd(dance, input)          // from the START:
                      dance.success.expected(input); under withSwinglineStapler, the
                      plain start progressed and put into its lines
                      (Swing.staplerStart), or the progressed set as it stands if
                      it will not take them (fundamentals §10.10)
6. compare         <- normalizeWaveOffsets(state) == expected
                        ? Compiled(state)      // note: the RAW state, offsets and all
                        : endsWithinOneColumn(settled, expected)   // right rows, numbers and order, ≤1 column off
                          ? Compiled(state) + endedColumnOffset warning
                        : an end couple out, its partners traded (architecture §3.5)
                          ? Compiled(state) + endCoupleChangedOver
                          : Mismatch(actual: state, expected: expected)
                      on anything but Compiled, re-fold from the figure after each
                      remembered figure, from each of its readings, and return the
                      first that Compiles, with an allemandeWaveRetry, spinOrbitRetry,
                      passThroughSettledRetry or shadowPhaseRetry warning (fundamentals
                      §8.5.8, §8.5.9, §8.5.11, §10.15; not inside a fold that is
                      itself such a retry)
7. end crossing    <- on anything but Compiled, if a figure names N2, N3 or N4: steps 4-6
                      again inside withEndCrossing, kept only if it Compiles; no
                      warning (fundamentals §10.8)
8. Ring of Power   <- on anything but Compiled, if a figure names any distance: steps
                      4-6 inside withRingOfPower, then (if a figure names N2, N3 or N4)
                      inside both, kept only if it Compiles; no warning
                      (fundamentals §10.9)
9. earlier trades <- on anything but Compiled: steps 4-6 once more inside
                      withEarlierEndTrades, kept only if it Compiles; the first
                      of the last resorts, so it never changes how a dance that
                      compiles otherwise gets there (fundamentals §10.7)
10. weaves         <- on anything but Compiled, if a top-level figure is a zig_zag:
                      steps 4-6 inside withWeavesSendingOut, kept only if it
                      Compiles; no warning (fundamentals §8.5.14)
11. faced-out rings <- on anything but Compiled, if a top-level figure is a circle,
                      balance_the_ring or star: steps 4-6 inside withFacedOutRings,
                      kept only if it Compiles; no warning (fundamentals §10.11)
12. neighbours home <- on anything but Compiled, if a top-level figure names
                      neighbors: steps 4-6 inside withNeighboursHome and
                      withEarlierEndTrades, kept only if it Compiles; no
                      warning (fundamentals §10.12)
13. extra quarter  <- on anything but Compiled, if the plain fold refused at a
                      mixed pair's allemande, shoulder_round or two_hand_turn
                      a quarter past a whole or half that cannot land in a
                      wave, straight after a role1s or role2s turn: the dance
                      compiled again with that turn danced as the nearest
                      whole turn, kept only if it Compiles, with an
                      extraQuarterWholeTurn warning (fundamentals §8.5.6)
14. shadows' grouping <- on anything but Compiled, if a top-level figure names
                      shadows (in its dancer sets, or a pass_through along or across
                      naming them): steps 4-6 inside withShadowPhaseKept and
                      withEarlierEndTrades, kept only if it Compiles; the reading
                      raises a shadowPhaseRetry warning (fundamentals §10.15). Step
                      13's own compile runs this step too, so a turn rounded there
                      with the shadows' grouping is tried before this step alone
14a. numberless    <- on anything but Compiled, if a top-level figure names a
                      neighbour set: steps 4-6 inside withNumberlessNeighbours,
                      then inside it and withEarlierEndTrades, kept only if it
                      Compiles (fundamentals §10.17)
14b. first shadows <- on anything but Compiled, if a top-level figure names
                      shadows: steps 4-6 inside withFirstShadows, alone, with
                      withEarlierEndTrades, and, if a figure names a neighbour
                      set, with withNumberlessNeighbours and with both, kept
                      only if it Compiles (fundamentals §10.17)
15. into centre    <- on anything but Compiled, if steps 1-14 turned a
                      diagonal pair to the corners (watchCornerTurns):
                      the dance compiled again (steps 1-15) with every
                      quarter or three-quarter allemande, containers'
                      children included, turning a diagonal pair into the
                      centre column rather than to the corners, kept only if it
                      Compiles, with a turnIntoCentre warning at the first;
                      step 13's own compile does not run this step
                      (fundamentals §8.5.6)
16. numbers as danced <- on anything but Compiled, if a fold in steps 1-15 gave a
                      Becket couple round an end its new line's number
                      (watchRoundTheEnds): the dance compiled again (steps
                      1-15) inside withEndNumbersAsDanced, where no fold does,
                      kept only if it Compiles; no warning. When it does not,
                      the result of steps 1-15 stands. The dances steps 13
                      and 15 build do not take this step themselves
                      (fundamentals §10.2.5)
   Steps 7 to 15 are skipped inside withoutWholeDanceRetries, which the
   Caller's Box import uses to try every reading without them first. Step
   16 is not: it is what the compile was before the number rule, so it is
   made wherever the rule is.
   Inside withSwinglineStapler, step 3's start is first taken through the
   dance's last swing, facing the starting line's way (Swing.staplerStart),
   when the dance ends with a swing (fundamentals §10.10).
```

Two subtleties worth internalizing:

- **The oracle is computed from the dance's start (`input`, or under the Swingline
  Stapler the plain start), never from `state`.** That independence
  is the entire value of the check. Any change that lets the oracle see the
  figure list turns the compiler into a tautology.
- **Settle-before-compare is a comparison rule, not a state change.** A dance may
  legitimately *end* in a wave, which sits at `{c0,c1,c3,c4}`. The comparison
  settles offsets so a correct dance is not failed for standing where it ends;
  the **reported** state is still the raw one. *(User-ruled.)*

### 4.2 `OperationInvocation.apply` — `engine/invocation.dart`

The progression flag lives here, not on `Operation`, because the same figure
progresses in one dance and not in another. Ordering:

```
operation.apply(...)                       the figure's own transform
                                           (inside asChangeOver when flagged)
  └─ if progression flag:
       applyEndNormalization(next, servedRound: waitingCouples(BEFORE))
       └─ if the figure also reached along the set: toggleBandPhase(...)
```

A flagged figure's own transform runs inside `asChangeOver`, so a role
allemande in it knows a change-over follows and takes the end dancers of its
role into its centre wave (`fundamentals.md` §10.2.4).

`applyHolding` (the path `FigureFold` takes) also takes `notServed`: the
couples an unflagged slide, slice or single-file promenade along the set sent
out since the last change-over. They are left out of `servedRound`, so they are
re-marked, unless the flagged figure reached along the set or is danced in
several progression steps (`OperationInvocation.reMarksNotServed`,
`fundamentals.md` §10.3.2). `finishHeldProgression` subtracts them the same way.

`applyHolding` is the same, except that a flagged figure (not its own
progression, not reaching) whose transform leaves no whole couple at either end
returns its transform with `held: true` and no change-over; `FigureFold` owes
it one (`fundamentals.md` §10.2.1).

A flagged figure danced in more than one progression step
(`Operation.progressionSteps`; today only a `slice` back on the diagonal, which
is two slides) runs each step as its own flagged invocation, with its own
change-over, and spends one progression per step (`progressionCount`). Neither
`apply` nor `applyHolding` holds that path. *(User-ruled 2026-11-23: a flagged
diagonal slice is two progressions.)* Tools that trace a dance step by step
(`tool/probe_dance.dart`, the golden test's failure report) fold through
`FigureFold` too, so a trace cannot disagree with `compile`, with one
exception: `FigureFold` does not run the end-effect retry (`fundamentals.md`
§10.7), the short-wave retry (§8.5.8), the Spin Orbit Decoupler (§8.5.9), the pass through's
side-line retry (§8.5.11), end crossing (§10.8),
the Ring of Power (§10.9) or the earlier end trades last resort (§10.7), and follows the other
last resorts (weaves sending the ends out, §8.5.14; faced-out ring figures, §10.11; neighbours back
home, §10.12) only when their zones are set, never makes the shadows' grouping retry (§10.15), and gives a
Becket couple round an end its new number (§10.2.5) unless `withEndNumbersAsDanced` is set, so a
dance that compiled only after a waiting pair traded places (an `endEffectSwap` warning), from
an allemande's, shoulder round's or hey's short waves (an `allemandeWaveRetry` warning), from a
centre swing ended with each pair in the other's place (a `spinOrbitRetry` warning), from a pass
through out of short waves settled on the side lines (a `passThroughSettledRetry` warning), from
the shadows' grouping a figure naming shadows can leave (a `shadowPhaseRetry` warning), or with end crossing, the Ring of
Power or a weave, faced-out ring or neighbours-home last resort (which raise no warning), or with the numbers
as danced (no warning either), traces as refusing or mismatching where `compile` retried.

- **`servedRound` is read from the state the figure *started* in.** Only a
  figure that changes waiting-out state itself can tell the difference.
  `slide_along_set` (and `slice`, which dances it) is the one the rule is for:
  it sets its own waiting-out state, and reading the served list afterwards
  would retire the couples it had just sent out. A diagonal `chain` that
  trades a dancer with a waiting couple changes who is marked too
  (`taxonomy.md`, `chain`): a change-over it runs itself reads the couples
  waiting when it began, and one a later figure runs, or finishes for a held
  chain, reads them as the chain left them.
- **A reaching figure that is also flagged advances twice.** Stepping out to the
  next neighbours is itself movement along the set; the flag names more.
  `slide_along_set`, `slice` and a diagonal `right_left_through` are exempt
  via `isItsOwnProgression`, because for them the displacement *is* the
  progression.

### 4.3 `Operation.apply` — `ops/operation.dart`

```
1. settle wave offsets      unless preservesWaveOffsets
2. reaching sets            if the figure names a cross-hands-four set:
                              - more than one distinct set -> unresolvableDancerSet
                              - exactly one -> _applyReaching (see §6.3), even
                                when the figure also names shadows (§6.4)
   shadows                  else, if the figure names shadows ->
                              _applyWithShadows (see §6.4)
3. checkPreconditions       -> Err short-circuits
4. perform                  the figure's transform (@protected)
5. other band phase         if 3 or 4 failed with whoMismatch, partners are
                              the only set the figure names, and the other
                              phase has a hands four: steps 3-4 again one band
                              phase over,
                              keeping that phase on success; otherwise the
                              first failure is returned
```

> **Trap.** `perform` is `@protected`. A figure delegating to another figure must
> call the public `.apply(...)` so the delegate's own preconditions run. See
> `PassTheOcean`, which delegates to `FormShortWaves` exactly this way. A
> delegate naming only partners can come back danced, and left, one band phase
> over (step 5). A delegate handed the outer figure's **distance set** must also
> be told the distance is covered (`.apply(..., progressions: <the set's
> distance>)`, as `PassTheOcean` does): the outer `apply` has already stepped
> out for it, and a bare `.apply(...)` takes the distance a second time.

### 4.4 Sizing — `engine/sizing.dart` + `Dance.requiredHandsFour`

```
required = kBaseHandsFour (2)
         + success.hands4Contribution           // (count - 1) for progressions
         + Σ per-figure-instance hands4Contribution
         + max over figures of reachAfter(progressions-so-far)
```

Reach is a **max**, everything else **sums**. Reaching is transient — the figure
steps into another band phase and hands it back — so two figures reaching three
and two groupings need three of room, not five.

Reach is also **effective, not nominal**: the distance sets are anchored at the
start of the dance, so each progression that runs first closes the gap by one.
`_widestReach` walks the list in order counting progressions. *Airpants* is the
worked case — it progresses and only then names its next neighbours, so it sizes
to two hands four where a nominal reading would demand three and then refuse.

---

## 5. Geometry — the vocabulary figures are written in

`geometry/geometry.dart` is small and every function in it is load-bearing.

### 5.1 Bands, groupings, and waiting-out

- **`waitingOutRows`** — rows where *every* dancer present is marked out. An
  **empty** row is not a waiting row (a line of four empties the partner row of
  an active band).
- **`handsFourBands`** — pairs off the non-waiting rows top to bottom. Derived
  from **waiting-out state**, not couple numbers or orientation. Those earlier
  signals were only readable on a settled shape, and every state a figure sees
  is mid-dance; they were empirically unresolvable on intermediate states of
  both golden fixtures. This rule is **total** and formation-independent.
- **`groupingsDownTheSet`** — bands *plus* single-row waiting couples, ordered by
  top row. The diagonal figures are defined over **groupings**, because a
  waiting couple still participates as its own single-couple grouping. A
  diagonal `chain` pairs by line within groupings *(user-ruled 2026-11-23)*,
  and a waiting couple takes part from either line (also user-ruled);
  `across` pairs by couple number, falling back to line when the numbers name
  no pair.
- **`toggleBandPhase`** — the band grid has exactly two phases: aligned (bands
  from row 0, nobody out) and shifted (from row 1, ends stranded). Toggling is
  what a figure does when it carries dancers into the grouping beside them.
  Idempotent **only if no dancer moved in between**, since the marking is
  positional.

### 5.2 `travelDirection(formation, id)`

Which way "on down the set" points for one dancer. **Duple Improper** (and
Progressed Improper, Duple Proper and Indecent): by
number, 1s `+1` (down), 2s `-1`. **Reverse Progression Improper** reverses
that: 1s `-1` (up), 2s `+1`. **Becket:** by line and Becket sense — under CW
the c4 line shifts down, CCW mirrors (`FormationType.progressesClockwise`; an
Indecent Becket travels as the plain Becket of its direction). The line is read from the dancer's
**number** (c4 = 1s line, c0 = 2s line, `fundamentals.md` §10.2.2), never from
their current column: mid-dance a couple can stand across the set.

Shared deliberately between the progression oracle, the distance-named dancer
sets and `form_long_waves`' distance check, so "on down the set" cannot come to
mean two different things.

### 5.3 Rings

`handsFourRing(band)` is the clockwise corner ring `[TL, TR, BR, BL]` — the
middle columns are never part of it. `rotateHandsFourRings(steps:)` applies
`new[O[k]] = old[O[(k + steps) % 4]]`; **positive is counter-clockwise**. Bands
whose four corners are not all occupied are **skipped**.

> **Trap.** `CircleDirection.left` is *clockwise* and `right` is
> *counter-clockwise* — the reverse of the naive reading. Both `CircleDirection`
> and `SpinDirection` expose `ringSign` so this is stated once per vocabulary
> rather than re-derived per figure.

---

## 6. The `who` system

### 6.1 Two predicates that are not interchangeable

| | Question | Note |
|---|---|---|
| `whoMatches(f, a, b, who)` | are **a and b** in this relationship? | relational; used to *pair* and to *validate* |
| `whoIncludes(f, id, who)` | is **id** one of these dancers? | unary; the relational sets are **total** — every dancer has a partner and a neighbour, so `partners`/`neighbors` include everyone |

> **Trap.** `whoMatches` deliberately **collapses all five neighbour sets** into
> one test. By the time a figure asks, `Operation.apply` has already re-banded
> the set, so your next neighbours are simply the neighbours you are standing
> with. Any check that needs the *distance* must ask separately — see
> `FormLongWaves._holds` and `crossHandsFourRefusal`.

### 6.2 `resolveWhoPairs` / `whoPairsInSet`

`resolveWhoPairs` pairs greedily within one band and marks dancers taken, so no
dancer is in two pairs. `whoPairsInSet` maps it over every band.

### 6.3 Reaching across hands four

A `WhoSet` with a non-null `distance` is cross-hands-four. `Operation.apply`
routes those through `_applyReaching`:

```
distance = who.distance! - progressions
distance == 0  ->  dance in place (the progression already delivered us)
otherwise      ->  phase = distance.isOdd ? toggleBandPhase(f) : f
                   crossHandsFourRefusal(...)      // sizing + relationship checks
                   perform(phase)
                   toggle back if we toggled
```

**Phase is fixed by the parity of the distance**, not by toggling from wherever
the set happens to be. The band grid has two phases, so only parity survives —
and deriving it from the distance is what lets a figure list *retrace*: a grand
right and left goes out to the fourth neighbours and comes back past the third
and second, and each must land in the phase its own label names.

`crossHandsFourRefusal` checks the relationship against each couple's
**`homeGrouping`**, not against where they are standing now. An earlier version
read the grouping off the formation and had to be abandoned — half way through a
grand right and left the third neighbours stand *one* grouping apart, not two.

### 6.4 Shadows

`shadows` has no distance: `Operation.apply` routes a figure naming it through
`_applyWithShadows`, which dances it in whichever band phase has a shadow pair
standing together in every hands four, and hands the original phase back,
except after a `roll_away` with the shadows (`Operation.keepsShadowPhase`),
which leaves the set grouped with the couples it made.
Neither phase is `whoMismatch`; both is `unresolvableDancerSet`, unless the
dancers' remembered shadows (`DancerState.shadow`, set by the first figure
routed through `_applyWithShadows` that each dancer dances, or by a diagonal
`chain` from beside a neighbour, user-ruled 2026-11-24; a `meanwhile`
carries a part's memory across its merge) are kept together by exactly one
phase, which is then used (user-ruled 2026-11-23; `_identityPicksCurrent`).
Whichever phase is danced, `resolveWhoPairs` pairs two dancers who remember
each other first (the user's 2026-11-23 identity ruling, applied as the
agent's call of 2026-11-24). A figure that asks for shadow pairs which that
would leave stranded is refused: `resolveWhoPairs` reports the band to the
`watchShadowStrands` zone that `_tryGuardingShadowMemory` runs the figure in,
on the shadows path and on the distance path alike (user-ruled 2026-11-24
for a pair beside each other with partners across; the general test,
`shadowMemoryStrandsDancers`, is the agent's call); the agent's calls around
it are listed in
`docs/taxonomy.md`, "Shadows". A figure
that also names a distance set is danced in the phase the distance picks, and
the shadows phase rule is not applied, though remembered pairs still pair first and a stranding pairing is still refused (the agent's call, following the
user's ruling that nothing ties the two sets together). Only `dancerSets` choose the phase, so the
parser defers `shadows` in slots that cannot choose it: `hey.pass2`/
`meetTarget` (the target on a partial hey only; a `half` or `full` one is not
read) and `form_long_waves.who`/`whom` (outside it) and
`courtesy_turn.endFacing` (whom you face afterwards). `whoMatches`
reads the numbers as they stand, so a couple waiting out at an end has the
same-number couple beside it as its shadows; with nobody out at an end, the
neighbours in that end hands four are shadows too. A dance naming shadows is
sized with at least three hands four (`Dance._widestReach`), so the set has a
middle where the two differ. The rulings and a worked example are in
`docs/taxonomy.md`, "Shadows".

---

## 7. Diagnostics

### 7.1 Errors — five kinds, and that is the whole set

| Kind | Means |
|---|---|
| `whoMismatch` | the stated `who` relation is not in position |
| `notAdjacent` | the pair have no hand to give (diagonal) |
| `unresolvableDancerSet` | the named dancers cannot be resolved to a figure this set can dance |
| `unsupportedParam` | representable, legal upstream, **not implemented here** |
| `unperformedProgression` | dance-level: claims a progression, flags none |

`unsupportedParam` is the deferral channel and it is used heavily and on
purpose. The param enums (`Direction` especially) are **deliberately wider than
any figure implements**, because "valid but out of scope" is only expressible if
the parser can *represent* the value. Narrowing the enums would collapse that
into "malformed input".

`unperformedProgression` is the only **dance-level** error and carries no figure
index.

### 7.2 Warnings

| Kind | Raised by | When |
|---|---|---|
| `oneSidedHall` | engine pre-scan | a hall figure with no matching return |
| `hallFacingConflict` | figure lint | the line was already facing the other way along the hall; it turns around before travelling |
| `facingPrecondition` | figure lint | dancers are not facing the way the figure assumes |
| `unstatedPairing` | figure lint | a `form_short_waves` / `pass_the_ocean` with no stated `sides` or `center` formed with dancers who are not the default pairing *(user-ruled 2026-11-23)* |
| `archFromLine` | figure lint | `arch_and_dive` was called on a line of four that cannot bend into a ring (it does not face one way along the hall); the row swap moves the whole line *(user-ruled 2026-11-23; a line that can bend bends first, user-ruled 2026-11-24)* |
| `anchorMismatch` | figure lint | a descriptive param contradicts the derived arrangement |
| `unrecognizedFormation` | **the parser** | unknown shape; falls back to `dupleImproper` |
| `assumedProgression` | **an import bridge** | the source flagged no progression, so one was assumed (§10.1) |
| `heldProgressionUnfinished` | engine (`FigureFold`) | a held progression's change-over never ran |
| `endEffectSwap` | engine (`compile`) | a pair waiting at an end traded places so a refused figure could be danced, and the dance then compiled |
| `allemandeWaveRetry` | engine (`compile`) | the dance was danced on from the short waves an allemande can leave, after the next figure or one further on refused, or the dance landed elsewhere, and then compiled *(user-ruled 2026-11-24)* |
| `passThroughSettledRetry` | engine (`compile`) | the dance was danced on from a pass through out of short waves read on the side lines instead of in short waves with the couple beyond, after the next figure or one further on refused, or the dance landed elsewhere, and then compiled *(the pass through landing in short waves user-ruled 2026-12-04; this retry and its warning are the agent's calls)* |
| `shadowPhaseRetry` | engine (`compile`) | the dance was danced on from the shadows' grouping a figure naming shadows can leave (the set kept one band phase over after it, or a pass through naming shadows danced there), after the next figure or one further on refused, or the dance landed elsewhere, and then compiled; only in the last resort of §10.15 *(from Hudson's notes on three dances, 2026-12-09; the readings, the last-resort placement and the warning are the agent's calls)* |
| `spinOrbitRetry` | engine (`compile`) | the dance was danced on with a centre same-role swing ended with each pair in the other's place (the Spin Orbit Decoupler), after the next figure or one further on refused, or the dance landed elsewhere, and then compiled *(retry user-ruled 2026-12-03; the warning, and the retry on a dance that lands elsewhere, are the agent's calls)* |
| `extraQuarterWholeTurn` | engine (`compile`) | a mixed pair's turn a quarter past a whole or half that could not land in a wave, straight after a one-role turn, was danced as the nearest whole turn, and the dance then compiled *(agent's call, 2026-12-08, from Hudson's Wave Turns sheet notes)* |
| `turnIntoCentre` | engine (`compile`) | a dance that did not compile with its diagonal pairs' quarter allemandes turning to the corners compiled with every such allemande turning into the centre column instead *(agent's call, 2026-12-09)* |
| `endedColumnOffset` | engine (comparison) | the dance compiled with every dancer in the expected row but some one column off *(user-ruled 2026-11-24)* |
| `endCoupleChangedOver` | engine (comparison) | the dance compiled with a couple waiting out alone at an end standing with its partners in each other's places *(Hudson's note on Moments of Transition, 2026-12-08; the waiting-out and number limits and the near miss are the agent's calls)* |
| `neighboursCountedAfterOpening` | **an import bridge** | a Caller's Box record that opens with its progression did not compile with its numbered neighbours counted from the starting places, and was read with each one grouping further on (`fundamentals.md` §10.18) *(the reading is user-ruled 2026-12-22; trying it last, only for an import, what counts as opening with the progression, and the warning itself are the agent's calls)* |

Three rules about warnings:

1. **Facing is only ever a warning, never an error.** *(User-ruled, repeatedly.)*
   Dancers turn on the spot; a figure that would be danceable after a quarter
   turn must not be refused.
2. **`Operation.lint(Formation)` returns warnings without an `opIndex`** — the
   engine stamps it, because only the engine knows where the figure sits.
   Linting happens against the state the figure is **handed**, before it runs.
3. **`Dance.warnings` is the parse-time channel.** Everything else is an
   observation about a formation; `unrecognizedFormation` is a fact about the
   *notation*, already absorbed by the time a `Dance` exists. Carrying it on the
   `Dance` is what stops it being dropped between parser and result.

---

## 8. Anchors — a recurring pattern worth naming

Several params **describe** an arrangement the figure already derives. The ruled
treatment (*user-ruled on `form_long_waves`*) is:

> If it is there and it can eliminate ambiguity, **use it**. If it is present and
> impossible, treat it as a **compiler warning** — never let it move anybody.

Implemented on `FormLongWaves` (`whom`, `hand`) and `HeyForFour` (`pass2`). The
shape:

- the param is **nullable**, so "absent" stays distinct from any value — supplying
  a baseline default on the record's behalf would let the figure refuse itself
  for a contradiction of our own making;
- when the primary selector is absent, the anchor may **resolve** it, but only if
  exactly one candidate fits — never guess;
- when both are present and disagree, raise `anchorMismatch` and proceed with the
  primary selector;
- **an anchor is not in `dancerSets`.** It describes a hold; it does not reach for
  one. Listing it there would silently enlarge the set (`reachAfter`) for a
  figure where nobody travels.

> **An anchor is only as good as what you check it against.** `hey`'s `pass2`
> was checked against the pair standing at the *ends*, on the strength of
> `compendium_core`'s `hey` MoveDef, which commented it as "the ends pair" until
> #3199. That was wrong, and core's own Caller's Box dialect says so: it fills `pass2` from
> the *who of the second pass code* (`callersbox_figure_dialect.dart`, the
> `position == 2` branch). A hey's passes alternate centre and side, so the
> second pass is danced on the **sides**, pairing a centre dancer with the end
> dancer standing where that centre dancer arrives after crossing (or, when
> that first meeting is a ricochet, on the centre dancer's own side). The check now
> runs against those derived side pairs. A misread anchor is invisible to a
> compile check — it only ever warns — so the golden that covers it asserts the
> **absence** of `anchorMismatch`, not merely that the dance lands.

---

## 9. Waves

Waves are the subtlest geometry in the codebase; `fundamentals.md` §8.5 is the
authority. Implementation notes:

- Offsets are a **sub-position within the side columns**, derived from facing —
  they are not a separate grid state and there is **no stored wave flag**.
- `Operation.apply` **settles offsets before every figure** except those with
  `preservesWaveOffsets` — which is exactly `balance`, `stand_still`,
  `forward_and_back` outside long lines, the English figures in place,
  `rory_o_more`, `shift`, a quarter or three-quarter `allemande` or
  `shoulder_round` (fundamentals §8.5.7) and a quarter or three-quarter mirror
  turn, which refuses a short wave rather than settle it (§8.5.20), and those whose `keepsWaveOffsetsIn` reads the set
  they are handed (an odd-quarter `star_promenade` keeps the centre line it
  stands in, §8.5.16, a `right_left_through` across reads the long wave
  down the centre, §8.5.17, and a `swing` that refuses from the settled set
  walks a dancer in c2 forward to the side it faces, §8.5.19). A set standing in that line, or in the long
  wave down the centre (§8.5.17), refuses every figure but the ones that
  read it (`readsCentreLine`: such a star promenade, an odd-quarter
  `allemande` out of the wave, or a `right_left_through` across out of a
  right-hand wave; `meanwhile` handles the wave's middle-role trade itself,
  and turns each hands four into the wave from short waves, and back out
  of it, when one role allemandes ¾ while the other orbits ¼). From the Celtic knot's line down the set (§8.5.18) only a
  `pass_by` is danced, and `meanwhile` turns the knot's quarters itself;
  any other figure settles the knot's line across the set onto the sides
  first (`settleCelticKnot`). The test is the figure's *premise* (is it danceable while
  standing in a wave?), **not** whether it happens to move anybody.
  `balance_the_ring` and `long_lines` move nobody and still settle, because
  neither shape is a wave.
- `RoryOMore` refuses on geometry it cannot express, using
  `unresolvableDancerSet` *(user-ruled: no new error kind)*.
- Danced from the side lines with each pair facing across its band,
  `RoryOMore` first forms the short wave its slide implies (slide right from
  the right-hand wave, slide left from the left-hand one) through
  `FormShortWaves`, then slides *(user-ruled 2026-11-23)*. Many records start
  in or form that wave and the import does not carry it. A couple standing
  out neither steps in nor slides (§10.3.2).

> **Trap.** `waveOffsetColumn` returns **0 displacement for across-facing** and
> silently holds off-grid values. Both are deliberate no-ops in context and both
> are silent. Never reuse it without guarding for those two cases.

---

## 10. The IO boundary

`io/dance_json.dart` is the single place raw maps exist. Past it, everything is
typed.

- **`_registry`** maps `move` string -> builder. **62 entries** (the 59 figures and
  the three containers of §15). A move not in the
  table is an error, never a skip: silently dropping a figure would change the
  dance and then compare the result against the oracle anyway.
- **`_Params`** helpers: `enumOr` (with default), `optionalEnum` (no default),
  `intOr`, `numberOr`, `boolOr`, `optionalString`, `optionalNumber`.
- **The `unspecified` sentinel** is handled centrally in `_first` as "not
  stated", which falls back to the default. A param that admits the sentinel
  but keeps a concrete default (since taxonomy v39, `circle.places` and
  `star.places`) is the exception: a stated `unspecified` is deferred
  (`_statedPlaces`), and the alignment test fails when upstream adds another.
- **Alias lists** let a wire spelling and our own name both be accepted
  (`['turn', 'circling']`, `['endFacing', 'face']`). `_blameKey` reports the
  spelling **the author actually wrote**, so a refusal points at a key that is
  really in their file.
- **`_parseFormation(raw, warnings)`** warns and falls back to `dupleImproper` on
  an unknown shape *(user-ruled)*, rather than refusing.
- **Aliases are resolved, not reimplemented.** `compendium_core` names nine
  moves as aliases of others, most with parameters pinned — `see_saw` →
  `do_si_do` `{shoulder: left}`, `swat_the_flea` → `box_the_gnat` `{hand: left}`,
  `meltdown_swing` → `swing` `{prefix: meltdown}`, `long_lines` →
  `forward_and_back` `{formation: longLines}`, `pass_by` → `pass_through`
  `{passType: by}`, `hand_cast` → `gate` (no pins), `balance_the_ring` →
  `balance` (by everyone, in a ring, with no hand stated), and the two v35
  pull-by migration aliases. `_parseFigure` reads
  `contraTaxonomy.aliases` directly rather than keeping a table of its own.
  Eight are built as their target. `balance_the_ring` has an operation of its
  own here: the parser builds it while the figure holds every pin, and for a
  `balance` that holds every pin too (stated, or left at a default equal to
  it), as core's `resolvedMoveId` routes one.
  A pin fills only a param the record leaves unstated, as
  `Taxonomy.effectiveParams` does upstream: a stated value that contradicts the
  pin is read as the target move with that value (core's `resolvedMoveId`
  routes it there), so a `long_lines` stating `formation: inARing` is a forward
  and back in a ring. Until the taxonomy-v40 sync the pins
  overwrote the record instead; that was changed to match upstream (the sync
  session's call). `supportedMoves` lists aliases alongside the registry.
- **Upstream defaults govern what an omitted parameter means** *(user-ruled)*.
  Where `compendium_core`'s taxonomy states a `defaultValue`, this parser
  supplies it — even where a better value is available and even where the
  taxonomy is wrong. See §15 for the one case where it is wrong.
  *(One ruled exception, 2026-11-23: `form_short_waves` and `pass_the_ocean`
  leave an omitted `sides` or `center` unstated. Those two only verify the
  pairing and never move anyone, so an unstated one warns
  (`unstatedPairing`) instead of refusing on a default the source never
  stated. The alignment test names them.)*

> **`turn` is polymorphic — resolve it per move.** `taxonomy.md` rules **three
> meanings**: a rotation *amount* (`allemande`, `do_si_do`, `gate`, `mad_robin`,
> `shoulder_round`, `star_promenade`, `two_hand_turn`), a *spin sense*
> (`facing_star`, `orbit`, `poussette`, `promenade`), and a *direction*
> (`circle`, `zig_zag`).
>
> In code that third meaning resolves through **two different types**: `circle`
> reads `CircleDirection`, `zig_zag` reads `Hand` (it is a shoulder, not a ring
> sense — both happen to be `{left, right}`). So there are three *semantic*
> meanings but **four** Dart resolution targets, and picking the wrong type is a
> compile error rather than a silent mis-read. The builders carry a comment at
> each site.

### 10.1 The Caller's Box import boundary

`io/callersbox_source.dart` is the *second* IO surface, and where
`compendium_core`'s dances enter this package. Three other files import core:
`io/verification.dart` (below) and `io/failure_report.dart`, which runs the
Caller's Box adapter itself to diagnose a failure, both read core's dances
through this file's bridge; `io/dance_json.dart` imports only core's
taxonomy. It turns a Caller's Box JSON payload into a
`DanceRun` by way of `core.CallersBoxAdapter`, and it exists so that real
choreography can be compiled without hand-authoring fixtures (§12).

The path is `runCallersBoxPayload` → `runCoreDance` → `bridgeCoreDance` →
`parseDance` → `compile`, and each stage has one job. A dance already stored
in the app takes the same path from `runStoredDance` instead of
`runCoreDance`, and `verifyDance` (`io/verification.dart`) maps the resulting
`DanceRun` onto ADR-008 §3.1's five states for the app: see that file and the
package README. A stored dance skips the alternating reading (it keeps no
phrase names), and its Caller's Box-only stops (a promenade with no `where`,
a "slight diagonal" note) apply only when its provenance is The Caller's Box
*(agent's call, 2026-12-09)*. Nor are its neighbours ever counted after the
opening progression, whatever its provenance (`fundamentals.md` §10.18;
*agent's call, 2026-12-22*).

An `unstructured` run splits in two there: a free-text figure is
`CannotCheckReason.freeText`, and a Caller's Box promenade with no `where` is
`CannotCheckReason.unsupported`, since it is a structured figure and not text
*(agent's call; a reason of its own was rejected, since the app would word it
the same)*.
Both name the figure *(user-ruled 2026-12-22)*; with several free-text figures
it is the first *(agent's call)*.

- **`runCoreDance`** sorts a dance into a `DanceOutcome` before anything else
  gets a chance to. It rejects an empty dance, then rejects any dance with a
  `custom` figure *(user-ruled — a custom figure can never compile, so counting
  it as a compiler failure would be a lie)*, then rejects a Caller's Box
  promenade that imported with no `where` the same way, as `unstructured`
  *(user-ruled: a line that does not import cleanly is the import pipeline's
  problem)*, then defers a Caller's Box record with a "slight diagonal" note
  (the comment at that stop in `_runDance` says whose call that is), then
  drops a dance whose record says it does not progress, as `noProgression`
  *(dropping it is user-ruled 2026-12-22; the outcome of its own and its
  place after the stops before it are the agent's calls, §15)*, then bridges,
  parses, and compiles.
  The `compile` call sits in a `try`/`catch`: a figure that throws lands in
  `crashed` rather than taking a 24,000-file sweep down with it.
- **`dancedFigures`** is the figure list every later stage reads: the decoded
  transcription with each top-level `sequence` container spliced into its
  children. Core defines a sequence as figures danced one after another and
  shown on one line, so splicing is that definition read literally, and doing it
  first means the progression rules below see the figures actually danced. A
  sequence flagged as the progression hands the flag to its last child *(agent's
  call, unratified; the alternative was refusing it)*. A top-level open
  chain (a sequence whose title contains "chain" and whose exactly two
  children are a `role1s`/`role2s` allemande `0.5` and then an allemande
  `0.75`) has that closing allemande danced as `1.0` (Hudson's report note on
  Every Second Counts, 2026-11-24; generalising it, with those limits, was the
  agent's proposal, ratified by the user 2026-11-24). The same chain inside a container is danced as written, and
  the bridge adds no warning when it rewrites the turn. A `meanwhile` or
  `modifier` stays one figure here, children and all (a sequence inside one
  stays inside it), and the parser builds it as a container
  (`docs/taxonomy.md`, "Containers"). Every figure index reported from here on (warnings, a refusal's
  "figure N", `assumedProgressionAt`) counts danced figures, not source lines,
  so after a sequence it can run past `totalFigures` *(agent's call,
  unratified; the alternative was mapping each index back to a source line)*.
- **`bridgeCoreDance`** rewrites a `core.Dance` into the record this package's
  parser reads: `title`, `form`, `formation.shape` (the core shape's name,
  except that a Becket whose free-text formation detail says "Indecent" is
  written as `indecent_becket_cw` or `indecent_becket_ccw`, a start the core
  shapes have no name for: `rubricFormationKey`, `fundamentals.md` §9;
  *user-ruled 2026-12-22 to read Caller's Box's "Indecent becket" strictly,
  reading the word from the detail being the agent's call*), `progression` (the success
  criterion — single or double — not the flag), and `figures` (the danced
  figures above), each carrying its
  `move` and `params` (a container's child figures become figure records of
  their own under `params.figures`), plus `progression: true` on each figure
  that progresses: the source's own flags, or, when it flags none, the one the
  assumed-progression rule below places (and, on its N2 retry, the later ones
  N3 and N4 place). The bridge *adds* other fields, this among them: a
  `roll_away` whose `halfSashay` is false gets `guideStaysPut: true`, the
  marker core's figure codec stores beside a stay put and a figure in memory
  never holds: the parser reads a bare `false` as the default a build before
  taxonomy v41 stored, so without the marker a stay-put roll away was danced
  as a trade (`taxonomy.md`, `roll_away`; *user-ruled 2026-12-22 to carry
  it*). Among the figures it *rewrites* are a single-file circle around the
  major set, in a dance read before the import wrote the promenade along the
  set itself, which the bridge records as that promenade (`taxonomy.md`,
  `promenade`), and a slide after a balanced long
  wave: Caller's Box writes a Rory O'More as two lines, "Balance long wave"
  then "Slide right (past N)", and the import reads them as `form_long_waves`
  (balance) and `slide_along_set`. Danced from the wave, that slide is each
  dancer sliding toward their own side, so the bridge records it as
  `rory_o_more` with `balance: false` (the wave's balance is already danced),
  the slide's own direction (`left` when it states none, as
  `slide_along_set` reads it) and beats, and, when the wave was formed with a
  later neighbour set ("N2R"), that set as `who`. The slide is then checked as
  any figure naming that set is: danced in place once the progressions have
  brought those couples together, refused while they stand a grouping apart
  *(user-ruled 2026-11-23 that the shape is a Rory O'More; carrying the
  wave's neighbour set is the agent's call, which on the corpus compiled four
  dances that dropping it did not and lost none)*. A slide inside a container
  is not rewritten.
- **`DanceOutcome`** keeps nine buckets deliberately separate, because the
  ones that are problems have different owners. `compiled` is the one that
  is not a problem. `unstructured` is upstream's (the import pipeline's);
  `unsupported`, `mismatch`, `figureRefused` and `crashed` are ours; `empty`
  and `adapterFailed` are the corpus's. `noProgression` is nobody's: a dance
  whose record says it does not progress, which is dropped, not checked
  *(dropping it is user-ruled 2026-12-22; giving it an outcome of its own is
  the agent's call, §15)*.
- **`CorpusReport`** makes every rate name its own denominator. A "compile rate"
  over all files and one over dances the compiler actually attempted differ by a
  factor of three, and an unlabelled percentage invites the wrong one. The
  headline rate is `inScopeRate`, whose denominator additionally drops the
  dances a deferred figure blocked (`DanceRun.blockedByDeferral`), so the
  number measures the compiler against what it is aiming at rather than against
  its own backlog, and the dances whose records say they do not progress
  (`DanceOutcome.noProgression`), which are not its to compile. See §15.1 for
  exactly what counts as deferred and why an unmodelled progression tier
  deliberately does not.

> **The assumed-progression rule** *(user-ruled).* `CallersBoxAdapter` never sets
> `Figure.progression` — the Caller's Box records do not carry it. Rather than
> refuse every imported dance, `assumedProgressionIndex` assumes a placement.
> First, in any formation, a **single-file promenade around the major set to
> N2** progresses: Hudson ruled (2026-11-24) that it carries every dancer on to
> the next neighbours, and taking it as the progression, on the positional
> reading and on every retry below (so no retry moves it), is the agent's
> call. Otherwise the placement is
> the **last figure**, except in a Becket dance. There, a first figure that is
> `slide_along_set` sliding left, or a `slice` left (which lands exactly like
> one, user-ruled 2026-11-22), progresses; otherwise the **first diagonal
> `chain` or `pass_through` along the set** does (user-ruled 2026-11-23: a
> Becket progression is the obvious move), or a diagonal `right_left_through`
> (agent's call 2026-11-24, by analogy with the diagonal chain). In a
> single-progression dance (which includes one whose source states no tier)
> whose only `slide_along_set` or `slice`, counting those inside containers
> but not a Rory O'More's slide, is a slide or a straight slice by couple,
> that slide joins those moves in either direction, wherever it falls
> (Hudson's Apogee note 2026-11-24 named its slide right; generalising it,
> with those limits, was the agent's proposal, ratified by the user
> 2026-11-24). Only a Becket dance with none of
> these falls back to the last figure. Outside Becket,
> an `arch_and_dive` straight after a hall figure progresses before the last
> figure does (user-ruled 2026-11-24: the line bends into a ring and the arch
> and dive carries the couples on). A `modifier` is read by its main
> figure for every Becket rule, so "slice left while partner roll away"
> opening the dance progresses there (user-ruled 2026-11-23: a modifier's
> progression is its main figure's). (Core's `slide_along_set.slide` and
> `slice.slice` both default to `left`, so a bare slide or slice takes the
> Becket branch.) A diagonal chain or pass through usually progresses before
> any couple stands whole at an end, so the compiler **holds** such a
> progression until one does (`OperationInvocation.applyHolding`,
> `fundamentals.md` §10.2.1). The assumption **always warns**, with `assumedProgression`, even when
> the dance compiles — a green result resting on a guess must not read like a
> green result resting on the record.
>
> This is a property of the *bridge*, not of the compiler. The compiler's own
> rule is untouched: an unflagged record still refuses with
> `unperformedProgression`. **The bridge assumes; the compiler never infers.**
>
> **One retry by the next neighbours** *(user-ruled)*. When the positional placement does
> not compile, or compiles only as a near miss (one column off,
> `endedColumnOffset`, or with a couple waiting out at an end changed over,
> `endCoupleChangedOver`; a retry then replaces it only if it matches exactly;
> extending the retries to near misses is the agent's call, 2026-11-24; a
> compile from an allemande's short waves is a plain pass, user-ruled
> 2026-11-25),
> `runCoreDance` tries a
> second: the figure **immediately before the
> first `nextNeighbors` reach**, in a param or (below) a note
> (`nextNeighborsProgressionIndex`). A figure
> reaching for the next couple is naming people this hands four has not met yet,
> so the progression must already have happened — which makes the figure before
> it the latest point the progression can sit and still leave that reach meaning
> what it says. A reach inside a container counts: a roll away with the next
> neighbours inside a modifier is danced in the modifier's slot *(agent's call,
> 2026-11-23)*.
>
> **A figure's note counts too** *(user-ruled 2026-11-23)*. Caller's Box uses N2
> for the rest of a dance after its progression, and the import keeps some of
> those mentions only as a note. A note dancing *with* the next neighbours
> ("[with N2]", imported as `with nextNeighbors`) is a reach like a param. A note
> ending *facing* them ("face N2") places the progression on that figure itself,
> since it must be done by then. So does a hey whose `meetTarget` is
> `nextNeighbors`, which is how the import writes "Hey …; face N2" since
> 2026-12-29 (its `meetTarget` is not the param mention above; agent's call),
> and so does a walk forward to them ("Walk
> forward to N2", imported as a `pass_through` noted `to n2`, however the walkers or annotations are
> written) *(agent's call,
> 2026-12-05, from Hudson's note on Mountains in Sunny Windows)*. A weave the
> line that takes the hands four to the next neighbours ("Weave the line with
> partner (R;L to N2; L)", a `zig_zag` with a note clause `to N2` that speaks
> of the whole hands four, a one-place `zig_zag` whose `destination` is
> `nextNeighbors` (taxonomy v41), or such a weave inside a container) is the
> progression itself (unless the figure also names `nextNeighbors` in a
> param, which places the progression before it) and is never skipped as an
> excursion, also in the alternating
> reading's first half *(Hudson's note on Ebb and Flow, 2026-12-08:
> "Progression is on figure 1"; every such weave is the agent's call)*. A note-only mention followed later by a figure
> naming plain `neighbors` is an excursion out of the minor set and back, so it
> is skipped and the scan goes on; a param mention is never skipped, but a hey's `meetTarget`
> is read as the note "face N2" is, whatever the dance came from. A note
> clause that speaks of only some dancers or of other neighbours too ("M1 with
> N2, W1 with N1", "Heads with N2", "face N2 M2") is not a mention. Notes inside
> a container count, as params do *(agent's call)*.
>
> **Later progressions follow N3 and N4** *(user-ruled 2026-11-23: "N3 marks
> the second", "N4 marks a third")*. In the same N2 reading, a Double dance also
> flags its second progression by the first mention of the third neighbours
> after the first progression, and a Triple (or longer) its third by the first
> mention of the fourth (`laterNeighborsProgressionIndex`). The reading is the
> N2 one: a `thirdNeighbors` param or a "with N3" note puts it on the figure
> before, "face N3" on that figure, a note-only mention followed by a nearer
> neighbour set again is an excursion, and a clause about only some dancers
> does not count. Each must fall after the progression before it. The engine
> already dances several flags (`progressionCount`, `reachAfter`); only the
> bridge was placing one. Positional placement never adds a second, and the
> retry is compiled whenever it adds a later progression even if its first
> matches the positional one.
>
> **The last progression no farther neighbour marks** *(agent's call,
> ratified by Hudson 2026-12-03, from Hudson's positioning-sheet answers on A Dance for Rose 2,
> #12615, and Rory O'Most, #17848, both Double)*. When N2 and the farther
> neighbours place every progression but the last, the N2 reading takes the
> last one from the hey marked "~" if it comes after the previous one, or
> else from the dance's last figure (`lastProgressionIndex`). Hudson placed
> Rory O'Most's second on its "~" hey ("The half hey is the second
> progression") and A Dance for Rose 2's on its last figure. A Quadruple gets
> its fourth this way only when N3 and N4 placed the second and third.
>
> **A multiple progression tries the N2 reading first** when that reading
> places every one of its progressions (`placesEveryProgression`), and keeps
> it if it compiles; otherwise the order below is unchanged *(agent's call,
> 2026-12-03, ratified by Hudson the same day)*. Both dances above compiled positionally with one flag on the
> last figure, where Hudson put the first progression on the figure before
> the first N2 mention ("The next figure is annotated as [With N2],
> indicating that this figure was the progression"). Measured against
> `rubric` at `8866d1ee`: 7 dances gained, none lost, and the placements of
> 206 compiling Double and Quadruple dances moved or gained a second flag.
>
> **An alternating dance progresses each time through** *(user-ruled
> 2026-12-04: "any dance marked as a single progression with twice as many
> phrases (2A1-2B2) should be assumed to carry two progressions and they are
> likely on the same effective figure each time through (both B2 swings in
> Alternating Corners, for example)")*. An alternating dance goes through the
> tune twice, the ones active the first time and the twos the second.
> Caller's Box records it as `Single` and names the second time through's
> phrases `2A1` to `2B2`; the import keeps only the figures, so
> `isAlternating` reads the names from the raw record, and `danceAsDanced`
> reads the dance as `Double` before every reading below. Its own reading,
> tried right after the "face next" one and kept if it compiles
> (`alternatingProgressionIndexes`), puts the two progressions on the same
> figure each time through: the first where the first N2 mention puts it,
> when that falls in the first time through, else on the first time
> through's last figure. *(Agent's calls: "the same figure" is the same
> position in two halves of equal length that dance the same moves in the
> same order, and a dance whose halves differ (an odd number of figures, or
> one time through imported as more figures than the other) does not get
> this reading; a record already `Double` or more is
> left alone, since Caller's Box counts it over both times through (Summer
> Haze); a dance going through three times (`3A1`) is not read as
> alternating, as none in the corpus is structured.)* Measured against the
> 128-beat phrase structure as the test instead, which some once-through
> dances also have: 21 gained and 2 lost, where the phrase names gain 22 and
> lose none; the same-figure reading adds Hey Man {alternating version},
> whose first N2 mention is in the second time through.
>
> **A couples trade on the diagonal carries both progressions** *(user-ruled
> 2026-12-05, Hudson's failure-sheet notes on Creme Fraiche, #16401: "Because
> it's a diagonal right+left through it carries both of the progressions for
> this dance. A half hey or any other couples trade on the diagonal does the
> same. A single-dancer trade along the diagonal does not", and on Warren's
> Roadhouse Reel, #14561: "because it's a diagonal return that slice carries
> both progressions")*. When a `Double` dance flags nothing and exactly one
> top-level figure trades couples on the diagonal, a `right_left_through` on
> a diagonal or a couples' `slice` falling back on the other diagonal, that
> figure is both its progressions (`diagonalTradeProgressionIndex`). Both
> figures already spend two progressions when flagged; this reading only
> places the flag. It is tried right after the alternating reading and kept
> if it compiles. *(Agent's calls: only a `Double` dance (and a `Triple`, below),
> only when one figure qualifies, and that order. A half hey on the diagonal, which dances as the
> diagonal right and left through (user-ruled 2026-12-05), is read too; a
> diagonal partner promenade across is not,
> which the import does not yet structure. An alternating dance, read as
> `Double`, can get this reading when the same-figure one does not compile;
> a single-file promenade around the major set keeps the progression.)*
> A `Triple` dance gets the same reading *(agent's call, 2026-12-09, from
> Hudson's positioning-sheet grids for Sail the Breakers, #14276)*: the one
> diagonal couples trade is two of its progressions, and the third is placed
> by the first mention of the fourth neighbours after it, or else by
> `lastProgressionIndex` (the last hey marked "~", or the last figure),
> `fundamentals.md` §10.16.
>
> **"Face next" figures** *(multiple progressions: agent's call, ratified
> by Hudson 2026-12-03, from Hudson's answer on Pigtown Petronella, #10654:
> "After this petronella is the first progression. Dancers turn away from
> the first ring and face the next"; a single progression: user-ruled,
> Hudson's failure-sheet note on Spare Parts, #12030, 2026-12-04: "The
> progression is after figure 7 - the petronella turn with the 'face next'
> annotation")*. When a dance has exactly as many top-level figures whose
> note has the clause `face next` as it progresses, those figures are its
> progressions (`faceNextProgressionIndexes`). This reading is tried before
> every other and kept if it compiles. A clause about some dancers only
> ("ones face next") does not count, and a single-file promenade around the
> major set still keeps the progression. Where a dance writes "face next",
> that outranks the positional rule in any formation (the last figure, or the
> Becket ruling above: the obvious move, not a later petronella), which still
> holds when it writes none.
> It needs the Becket end pairs of `fundamentals.md` §10.2.3 to compile.
>
> **A third reading: the hey marked "~"** *(user-ruled 2026-11-24: a "~" on a
> hey pass marks that last pass as the progression)*. When neither the
> positional placement nor the N2 retry compiles exactly (a one-column near
> miss counts as not exact), `runCoreDance` tries a third:
> the last `hey` whose final pass Caller's Box marks partial ("~"), which the
> core import keeps as the note clause `last pass partial`
> (`partialPassProgressionIndex`). Trying it only after the other two, so it
> never displaces a reading that compiles exactly, and taking the **last** marked hey
> rather than the first, are the agent's calls; the second follows Hudson's
> description of Haven't We Met Before?, whose two hey halves are both marked
> and whose second progresses. It places one progression and no later ones.
>
> **After the readings, the Swingline Stapler** *(user-ruled 2026-12-04, named by
> Hudson)*. When no reading compiles, with or without the whole-dance
> retries, and the record's formation detail states a line of four facing
> up or down (and does not say Indecent, `fundamentals.md` §10.10) and the
> dance ends with a swing that states no other facing
> (`stapleLineFacing`), `runCoreDance` runs every reading once more inside
> `withSwinglineStapler`, where the bridge gives that last swing the line's
> facing and `compile` starts from the line it leaves (`fundamentals.md`
> §10.10). The result is kept only if it compiles, or if it crashes, so a
> crash is reported rather than hidden.
>
> **A fourth and last reading: a role allemande with N2** *(user-ruled
> 2026-12-01, Mary Cay's Reel: "The nextRole2s allemande is the progression",
> and "that's not always the case but it is for this dance and likely many
> others")*. When none of the three readings above compiled as a full pass (a near miss
> is a lesser one), `runCoreDance` places the
> progression on the first `allemande` whose `who` is `nextRole1s` or
> `nextRole2s` (`roleAllemandeProgressionIndex`), unless that figure was
> already tried. Tried last, rather than as the positional rule, is the agent's
> call: as the positional rule it moved 69 dances' placements and compiled none
> more; as the last retry, with end crossing for shifts (`fundamentals.md`
> §10.8), it gained Mary Cay's Reel and lost none (rubric `1950e21c`). Taking
> the first such allemande, and only an allemande, are the agent's calls too.
> Since 2026-12-06 the allemande may also be a part of a `meanwhile` ("N2
> allemande || men shift left"), and when it turns an odd number of quarters
> (`fundamentals.md` §10.14), this reading
> is tried **first**, before the positional one, and kept if it compiles
> *(user-ruled for Half Nelson; trying it first is the agent's call)*. In a
> dance with several progressions and exactly one such allemande for each,
> it places every progression on them.
>
> **The whole-dance retries come last** *(agent's call, 2026-12-02)*. All four
> readings are first compiled without end crossing, the Ring of Power, or an
> end trade before an earlier figure (`withoutWholeDanceRetries`, `fundamentals.md` §10.9); only when none
> compiles are they compiled again, in the same order, with all three, and a
> compile or a crash on that second pass is kept. Letting each reading use
> them moved the progression of 190 compiling dances, nearly all from the N2
> reading to the last figure, and 62 more through the ring.
>
> **Last of all, the neighbours counted after the opening progression**
> *(user-ruled 2026-12-22)*. When a Caller's Box record has not compiled as
> written, by any reading, under the Stapler, or in the run that accepts an
> end differing only in 1/2 numbers, `runCoreDance` runs all of that once
> more inside `withNeighboursCountedAfterOpening`, where
> every numbered neighbour is one grouping further on (`fundamentals.md`
> §10.18). Only a reading whose first figure carries its progression
> (`opensWithItsProgression`) is compiled there; any other is left as it
> failed, without compiling. The result is kept only if it compiles, or
> crashes, and carries the warning `neighboursCountedAfterOpening`.
> `runStoredDance`, and so the app's check, never reads a dance this way.
> The reading, and that it is only for a dance that opens with its
> progression, are Hudson's. Trying it last, only for an import, taking
> "opens" as the first figure carrying the reading's progression, and the
> warning are the agent's calls.
>
> This stays inside rule 5 because the landmark comes from the *record*: it reads
> figure parameters and notes, exactly as the positional rule reads formation and
> move names. Nothing looks at where the dancers ended up. It is also not a search —
> seven placements at most are ever tried (each compiled at most twice, without and with
> the whole-dance retries, the N2 one up to twice more when a multiple progression
> tries it first, and the role-allemande one up to twice more when it is tried first; under the Swingline Stapler retry, as often again; all of that once more when the first run, with only an exact end accepted (`withExactEnds`), refused some end only for its 1/2 numbers, `fundamentals.md` §10.17; and, for a record that still has not compiled, all of that once more for the readings that open with their progression, with the neighbours counted after it, `fundamentals.md` §10.18), each chosen by a named rule — which matters, because 155 of the
> 416 dances a perfect oracle would rescue admit **more than one** working
> placement, and a search would have no principled way to choose among them.
>
> Two things the retry deliberately will not do: it never second-guesses a
> source that *did* flag a figure, and it never retries a **crash**. The compiler
> throwing is a defect here, and a second placement that happened to land would
> bury it.

---

## 11. Adding a figure — the checklist

Worked most recently on `hey` (`ops/figures/hey.dart`). In order:

1. **Get the rulings first.** Do not implement on conjecture. Derive the
   permutation independently, check it against any worked example you were
   given, and **ask** about anything the examples do not pin down. Model the
   *rule*, not the Duple-Improper evaluation of the rule — several figures read
   as a fixed same-role swap from a DI start and are nothing of the kind.
2. **New part file** in `ops/figures/`, or extend an existing family file.
3. **Register the `part`** in `ops/operation.dart`, and add any imports the new
   file needs *to `operation.dart`* (§2.1).
4. **Implement:** `name`, `dancerSets`, `hands4Contribution`,
   `progressionEligible`, `preservesWaveOffsets` (rarely), `checkPreconditions`,
   `lint`, `perform`, plus `==` / `hashCode` / `toString`.
5. **Defer honestly.** Any param value you have not modelled gets
   `unsupportedParam` with a message saying *why*, not a silent approximation.
6. **Register the builder** in `io/dance_json.dart` `_registry` + a `_buildX`.
7. **Tests** — a dedicated `test/ops/<figure>_test.dart` covering the
   permutation, every refusal, and the metadata; plus rows in
   `test/io/parser_defaults_test.dart` (registry defaults) and
   `test/ops/value_semantics_test.dart` (every param participates in equality).
   Both are **exhaustive-by-construction** harnesses and *will* fail until the
   new figure is added.
8. **Taxonomy entry** in `docs/taxonomy.md`, and delete its row from the Held
   table if it had one.
9. **Gate:** `fvm dart analyze`, `fvm dart format .`, `fvm dart test`.

---

## 12. Testing topology

| Path | Covers |
|---|---|
| `test/domain/`, `test/geometry/` | the state model and geometry primitives |
| `test/ops/<figure>_test.dart` | one figure or family, in depth |
| `test/ops/figure_families_test.dart` | shared behaviour across a family |
| `test/ops/operation_framework_test.dart` | `apply`, reaching, sizing, lint plumbing |
| `test/ops/value_semantics_test.dart` | **every figure**: `==`, `hashCode`, `toString`, and that each param participates |
| `test/io/parser_defaults_test.dart` | **every registry entry** and its defaults |
| `test/io/core_taxonomy_alignment_test.dart` | **every move**, cross-checked against `compendium_core`'s taxonomy |
| `test/golden/*.json` + `golden_dances_test.dart` | whole real dances, end to end |
| `test/io/callersbox_integration_test.dart` | the `compendium_core` seam — committed Caller's Box records, imported and compiled |

**Golden dances are sourced, never authored.** *(User-ruled, absolute.)* The only
acceptable ingestion path from the legacy corpus is the CallersCompendium
adapter — `packages/compendium_core/lib/src/imports/callersbox_adapter.dart`.
**If any figure in a dance parses to `custom`, the dance is rejected outright**:
a custom figure can never compile, so a fixture containing one is not a test, it
is a guaranteed failure. Never hand-translate a dance record into a fixture.

**Only a few Caller's Box payload files are committed** (tests also inline
individual records). The corpus runs to
tens of thousands of files and belongs nowhere near this repository, so
`callersbox_integration_test.dart` proves the seam on a single dance
(`test/io/callersbox/once_more_with_feeling.json`). The other records under
`test/io/callersbox/` are each the verbatim record of one dance a guard test
pins (permission `full`, nothing left as free text, never a synthetic
record). The same code answers to a command line for everything else:

```
fvm dart run bin/callersbox_harness.dart <file-or-directory>...
```

Directory arguments expand to `*.json`. `-q`/`--quiet` prints only the report;
the default prints a line for every dance that did **not** compile, naming the
figure, the move, the error kind and the message — which is what corpus tallies
get parsed out of. `-v`/`--verbose` lists every dance, with warnings. The same
sweep runs as a test when `RUBRIC_TCB_CORPUS` names a directory, and skips
otherwise.

`--report <dir>` adds a **failure report** for working on the failures rather
than counting them (`io/failure_report.dart`). Every dance that mismatched,
refused or crashed is re-run figure by figure through `FigureFold` on the same
primary bridge the verdict came from; one that did not parse is reported with
its figures and the figure the parse error names, but no trace. All are
written to `<dir>`:

- `failures.jsonl`, one record per dance: the source's phrases as written, the
  figures as the compiler read them (after the bridge's rewrites, such as a
  balanced long wave and slide read as `rory_o_more`, with every progression
  flag it placed or assumed marked), the set after every figure up to the one
  that refused,
  and for a mismatch the expected and actual end states, the dancers that are
  off, and a class (`noNetProgression`, `oneProgressionTooMany`,
  `oneProgressionShort`, `numbersOnly`, `elsewhere`);
- `summary.md`, the failures grouped by a **signature** (the refusal with
  figure numbers, dancer labels and counts stripped), in-scope and deferred
  apart;
- `index.html` and `report.js`, a page to browse the groups and step through
  one dance. It opens from disk.

For a dance whose progression was assumed, the report also records a
**placement hint**: the other figures that compile when the flag is moved onto
them alone. It is diagnostic only *(agent's call, 2026-11-23)*: the scored run
still tries only the placements described in §10.1, and nothing in the
report changes an outcome, a rate or the exit code. `--core-ids <file>` (one
Caller's Box id per line) marks a focus set such as the Seattle core set, and
every group then counts its members too.

**Guard a full hey from the other side.** A full hey returns every dancer to
where they started, so a golden covering one compiles just as well with the hey
deleted — the obvious guard cannot fail. `last_hey.json`'s guard substitutes a
**half** hey and requires a `Mismatch`, which does bite. Ask what mutation a
test catches, not whether undoing your own work reddens it.

**…and check that the substitute fails for the reason you claim.** The same
half-hey substitution was carried over to `the_carousel.json` and *passed on the
first run* — against the side-opening deferral, before any geometry was
computed. It would have gone green no matter what the weave did. A guard
inherited from a sibling fixture is not verified by the sibling; it has to be
made to fail *there*. The test now pins the deferral and says in as many words
that Last Hey's argument does not transfer to it. Where a side-opening hey's
weave *can* be guarded is the unit layer, on the state the dance actually
reaches — `test/ops/hey_test.dart` §'HeyForFour opening on the side', which
opens with a precondition test asserting the state really is side-on, so the
rest cannot pass for the wrong reason.
*(Since 2026-11-23 a side-opening half hey is built, on a user ruling, and
The Carousel's half-hey substitution now asserts a `Mismatch` like Last Hey's.)*

---

## 13. Standing rules (carried across sessions)

1. **§1.1 governing rule.** When a legacy-project claim or an inherited doc
   contradicts this model, **assume this implementation is correct and ask.**
   Zero exceptions without explicit confirmation. The legacy project has a
   different data model and taxonomy; its answers are evidence, not authority.
   *(And check whether the legacy actually validated the thing it appears to
   implement — its ricochet hey is real code that its own docs list as
   unimplemented and its corpus filters out.)*
2. **Never implement on conjecture.** Read the code or doc in full; verify
   empirically with a probe before believing a derivation.
3. **Ask before recording a domain decision.**
4. **Facing is only ever a warning.**
5. **Progression is never inferred from state** — only the explicit flag.
6. **Never use the word "gypsy."** The figure is `shoulder_round`.
7. **`compendium_core` is consumed, never modified.** *(User-ruled.)* It owns
   the dance representation and the taxonomy; this package verifies
   choreography against them. An alignment mismatch is always fixed here — and
   where upstream is genuinely wrong, the defect is reproduced and pinned in a
   `test/io/known_upstream_defects_test.dart` rather than papered over, because
   silently substituting a better answer means answering for a dance the record
   does not describe. Such a pin is **written to fail when the defect is
   fixed**, so an upstream correction lands as a red test rather than as a
   silent change in what this compiler believes — which is exactly how the one
   pin this package has held so far was retired (§12). **The register is
   currently empty**, and the file is recreated when there is something to put
   in it. Note this is a **narrowing of rule 1**: §1.1 still governs the
   *legacy .NET project*, but `compendium_core` is upstream, not legacy.
8. **Ask before pushing.**

---

## 14. Environment

- **Use `fvm dart`.** The toolchain is pinned by the repository's `.fvmrc`
  (Flutter 3.50.2 / Dart 3.14.2 when last checked, 2026-12-22; see
  `architecture.md` §7).
- **The repository's gates are Python** (`python3 tools/preflight.py` from the
  repository root runs this package's analyzer and suite among them).
- **This package lives inside the CallersCompendium repository** — the pub
  workspace at `packages/compendium_rubric`; work on it branches from `main`. Run `analyze`,
  `format` and `test` from **inside the package directory**, not the repo root.
  Ask before pushing (§13 rule 8), and never `git stash`: worktrees share one
  stash stack.
- `fvm dart format --output=none --set-exit-if-changed .` **does not write** — run
  `fvm dart format .` to apply.
- Coverage: `fvm dart test --coverage=coverage` then
  `fvm dart pub global run coverage:format_coverage --lcov --in=coverage --out=coverage\lcov.info --report-on=lib --check-ignore`;
  sum `LF:`/`LH:`. **Delete `coverage/` afterwards.** Floor is 80%; recent
  measurements sit around 96%.
- Probe a fixture end-to-end with `fvm dart run tool/probe_dance.dart <file.json>`
  — it prints per-figure state, bands and waiting-out rows, which is far faster
  than reasoning about a mismatch from the final matrix alone.

---

## 15. Current state and known debt

- **2,372 tests green (one corpus sweep skipped without `RUBRIC_TCB_CORPUS`);
  `analyze` clean; `format` clean** — on `main` at `dc972160b` (2026-12-23),
  against `compendium_core` taxonomy v41,
  with `promenade` across and single file along the set, and `shift`, built.
- **59 figures registered**, five of them the English country dance figures that
  end in place, whose ids come from `ecdTaxonomy`, plus the three containers (`modifier`,
  `meanwhile`, and `sequence` when nested in one; `docs/taxonomy.md`,
  "Containers"), plus 8 upstream aliases resolved to them
  (`hand_cast` → `gate`, `long_lines` → `forward_and_back`, `meltdown_swing`,
  `pass_by` → `pass_through`, `pull_by_dancers`, `pull_by_direction`,
  `see_saw`, `swat_the_flea`).
- **Schema-aligned with `compendium_core`** (`test/io/core_taxonomy_alignment_test.dart`).
  Every move id resolves upstream, every advertised move parses, and every
  default matches the taxonomy's. The check is deliberately mapping-free: it
  builds each figure from an empty param map and again from
  `Taxonomy.effectiveParams`, and compares the two Operations.
- ✅ **The one reproduced upstream defect has been fixed upstream and retired.**
  `form_short_waves`'s baseline defaults used to declare `centerHand: right`
  alongside `center: role2s`, which cannot both hold from a duple-improper
  start, so a record omitting `centerHand` refused itself with `whoMismatch`.
  Honouring it was user-ruled (rule 7) and pinned in a test written to fail on
  the day it was corrected. It did: `compendium_core` #1156 changed the default
  to `left`, the pin went red on the merge, and the parser now simply carries
  that default. The pin's own note prescribed restoring `optionalEnum` so
  `center` derived the hand — **that instruction was not followed, and
  deliberately.** It was written when the default was wrong, and deriving was
  the workaround for it. With the default correct, rule 7 says upstream owns
  what an omitted parameter means, and deriving would have broken the alignment
  invariant (an omitted param must build the same figure as the stated default)
  for no gain. *(Since then, 2026-11-23: `sides` and `center` are left
  unstated when omitted, by ruling; `centerHand` still takes the default.)*
  The figure keeps its `center`-derives-hand path for direct construction.
- **`hey` has a full `docs/taxonomy.md` entry** and is out of the Held table.
- **`hey` is covered by a golden.** `last_hey.json` (Caller's Box #14417) is the
  first sourced dance containing one. Two things had to be settled to land it:
  the imported record's `length: half` was wrong for a sixteen-beat, seven-pass
  hey and was corrected to `full`; and the `pass2` anchor was being read as the
  ends pair, which is what §8 now records as a misreading of upstream's comment.
  The first of those has since been fixed at the source — `compendium_core`
  #1159 changed the import dialect so an unqualified `Hey (...)` reads as
  `full` rather than `half` — so the fixture's corrected value is now what a
  fresh import would produce, and the correction is no longer a divergence from
  the adapter. (The *taxonomy's* `length` default is still `half`; that is the
  schema's answer for a param nobody stated, which is a different question from
  how TCB's prose reads.)
- **`hey` has a second golden, for the side opening.** `the_carousel.json`
  (Caller's Box #10324) is the record the side-opening reading was derived from,
  and it went in verbatim — it already flagged its B2 neighbour swing as the
  progression. Its A2 `role2s` allemande leaves the partners sharing a side, so
  `pass1: partners` names a pass that cannot happen in the middle; read as a
  centre opening the figure refuses, which makes **the compile itself** the
  load-bearing assertion here. It also carries the worked example of `pass2` as
  a *selector* rather than an anchor: after that allemande both role pairs span
  the set, so nothing but `pass2` can choose the centres, and removing it is
  required to refuse with `unresolvableDancerSet` rather than pick one.
- **Deferred, with worked examples still needed** (the Held table, and the
  deferrals in each figure's `docs/taxonomy.md` entry): `promenade`
  beyond `where: across` and single file along the set (whole-set promenades
  and stated destinations),
  `slice` by a single dancer or with no return, and the moves
  taxonomy v36–v41
  added and not yet built (`trade_the_wave`, `starburst`, `hey_for_three`,
  `grand_chain`),
  `orbit` couple-`who` (still the swap rule; `meanwhile` is now built but
  runs each part as it already runs), hall `ender` values `cozy`/`cloverleaf`/
  `threadNeedle`/`face`, hall
  `moving` values `center`/`outsides` for the whole hands four, and hall figures led by a pair relation
  (`partners`) or ending `turnCouple`.
- **Deferred param values inside implemented figures** raise
  `unsupportedParam` — notably `along` `right_left_through` and a diagonal one
  with couples already waiting out,
  `chain dir:along`, `swing where:center`, `long_lines goBack:false`, and
  `hey`'s `betweenHalfAndFull` length, a `lessThanHalf` one that does not stop
  at the next neighbours or has a ricochet, and non-`across` `dir`, and a `circular_hey` `who2`
  reaching another hands four (`shadows` there is a parse-time deferral), and
  a `cast` left or right, of more than one place, with no direction, places or
  casters, or to a stated destination. Three
  taxonomy v39 values are
  refused earlier, at parse time, as a deferred `DanceParseError`: a
  `forward_and_back` outside long lines that does not go back, a `figure_8` marked `double`, and a
  `circle` or `star` whose `places` is stated `unspecified`.
- **`hey` diagonals:** a half hey on a diagonal dances as the diagonal
  `right_left_through` and a full one is a no-op (user-ruled 2026-12-05); a
  ricochet or another length on a diagonal stays deferred.
- `FormLongWaves.hand` **without** `whom` currently asserts nothing falsifiable.
  Deliberate and documented in its test; revisit if a record turns up that means
  something by it.
- **No crash is open.** The last two, *Here's To You Mrs. Robinson* (Caller's Box
  #541) and *You Can Get Your Own* (#19639), collided settling a wave whose
  pairs share a row, until 2026-12-29 (`fundamentals.md` §8.5.4). Before them, *Penguin Quits!* (Caller's Box #2109), a
  Double dance, collided at `r0,c0` under the Swingline Stapler retry: not in
  the end the Stapler uses, but in the progression of the stapled line that
  `compile` worked out first and discarded. The stapled line is no longer
  handed to the progression criterion (2026-12-22; `status.md`, "Known
  crashes"). The `crashed` outcome still keeps a sweep alive through a
  crash. *Gypsy for
  Chris & Sara* (#9779), which this bullet used to name, no longer collides: its
  `form_a_long_wave` now steps in only the dancers of active hands fours
  (`status.md`). The two former
  `give_and_take` crashes, *The Digital Divide* and *Road to Rochester*, put
  both takers of a hands four on one side of the set; `give_and_take` now
  refuses that with an `OpError` instead of colliding. *(User-ruled
  2026-11-23.)* Both dances progress mid-dance, so the
  same-side state looks like the result of a misplaced progression rather
  than a wrong permutation; see `status.md`.
- **A hey may open on the side, and now does.** `pass1` names the first pass,
  which is not always the centre one. Which it is gets read off the floor: a
  pair standing one on each side of the set can only meet in the middle, and two
  same-side pairs covering the hands four can only pass on the sides. In the
  side-opening case `pass2` stops being an anchor and becomes the selector for
  the centre pair — necessarily, because in the state *The Carousel* reaches its
  hey from, both role pairs span the set and nothing else could choose. An
  absent `pass2` there is a refusal, never a guess. A side-opening **half** hey
  is built too (user-ruled 2026-11-23): walking its four passes reverses the
  line exactly as a centre opening does, so the pair who meet first in the
  middle exchange and so does the other pair. *(Until then it was deferred for
  want of a worked example.)*
- **Ricochets survive the side opening, on a user ruling.** `rico1`–`rico4`
  always name **centre passes** — the user ruled the exceptions out of scope.
  That is what makes them portable: opening on the side moves the first centre
  meeting from pass 1 to pass 2, but it changes neither how many centre meetings
  a pair has nor which pair has the first, and `_exchanges` reads nothing but
  the per-pair meeting parity. So `rico1`/`rico3` still belong to whichever pair
  meets first — the `pass1` pair in a centre opening, the `pass2` pair in a side
  one, both already resolved before the flags are read. The deferral that had
  been carried for want of this ruling is retired. Note the ricochet flags were
  never renumbered, only re-attributed; the three replacement tests assert exact
  matrices and were mutation-verified by swapping which flag pair feeds which
  dancer pair, which reddens them.
  **It earned no coverage, and that was measured rather than assumed.** 496
  corpus files mention a ricochet; swept as a subset they compile 76 either
  way, with the deferral lifted or temporarily restored. So no corpus dance
  combines a ricochet with a side-opening hey, and this reading rests on the
  user ruling and the derivation alone — there is no dance behind it.
- **Set dances and other non-duple formations are not modelled (open item).**
  Caller's Box gives a set dance's progression as an order: `231` is the order
  of the couples in the set at the end of the dance. It reads like `BCA`, so
  the couple that started second is now at the top *(user-ruled 2026-12-22, on
  Home Brew, Caller's Box 1048)*. A set dance has no 1s and 2s to pair up: its
  couples are numbered to the bottom of the set, and the choreography decides
  who dances with whom *(user-ruled, same note)*. On `main` at `45082d6f`,
  compiling one would need, at least:
  - the order itself. `compendium_core`'s `Progression` has no value for it, so
    the import records `other` and reports the text in an import message, and
    `parseDance` refuses the record;
  - couple numbers past 2 (`CoupleNumber` is a one-bit enum) and a starting
    matrix that is not built from hands fours;
  - a check on the final order of a fixed set, with nobody waiting out, beside
    `ProgressionCriterion`;
  - the couples each figure names. The import keeps a leading `[Ones and
    threes]` only as the figure's free-text note, so *Home Brew*'s B1 swing
    reaches this compiler as a plain neighbour swing. Of the 244 triplets with
    figures in the local mirror, 183 open at least one figure with a bracket
    like this (not counting `[All six]`);
  - its own figure definitions ([`fundamentals.md`](fundamentals.md) §2): contra
    corners, for instance, uses all three couples.

  The maintainer said to leave this open for the time being if looking into it
  raised more questions than answers, which it did (the agent's judgement, for
  the reasons above), and that triple minor and three facing three come later,
  in another workstream *(2026-12-22)*. Until then the maintainer excludes
  dances that are not duple minor from the pass rates (four facing four counts
  once it is implemented). The harness does not apply that exclusion: it still
  counts them, and since an unmodelled formation is read as Duple Improper with
  an `unrecognizedFormation` warning, some triple minors and Sicilian circles
  compile.
- **A duple minor written "Single. Swap sides" is not read (open item).**
  `compendium_core`'s `Progression` has no value for it either, so the
  import records `other` and `parseDance` refuses the record. Six duple
  minors with exactly those words reach that refusal on the Caller's Box
  mirror. Four are written once through (3040, 3304, 4027 and 4028). The
  maintainer was asked about those four on 2026-12-23, by an agent session
  and not on GitHub: what should the check ask for at the end of the one
  time through? Of the three answers put to him ("One
  place on, with partners having traded sides", dancing the record twice
  and asking for a double progression from the first formation, or leaving
  them out of the pass rate) he chose the first, and added "but I'm not
  confident". Nothing is built on it, and it is not a settled ruling.
  The other two, 140 and 930, write out two times through, and he was not
  asked about them. Nor is the answer about the four-facing-four dances
  written with the same words, for which pull request #3179 was an open
  draft that day. Asked later that day whether to build the check on his
  answer or wait, of the two answers put to him he chose "Wait. Leave it
  as an open item until four facing four has landed and you are surer."
  (the "you" of that answer is the maintainer), and said of Anna's Reel
  (140): "Anna's reel is a Becket where dancers alternate which side of
  the set they end on and the dance flips between being CW and CCW. It's a
  special case, just like I imagine any other Duple minor dances with this
  note to be." (Its record gives the formation as "Becket ccw // Becket
  cw".) So one end check for all six may be the wrong shape: each may need
  reading on its own *(agent's inference from that sentence)*. The pull
  request that added this item quotes both questions in full.
- **A dance that does not progress is dropped, not checked** *(user-ruled
  2026-12-22: "just drop a dance that doesn't progress")*. Caller's Box gives
  such a dance's progression as `None`. The harness leaves it out of the
  scope *(user-ruled 2026-12-22: of the options put to the maintainer,
  "Change the harness so they are out of scope")*. The rest is the agent's
  call:
  - It has an outcome of its own, `noProgression`, which is not a deferral.
    The alternative was a flag on an `unsupported` run, which the failure
    report would have listed among the deferrals.
  - A record stopped before it is parsed keeps the outcome it had: one with
    no figures or with a figure left as free text, and a Caller's Box record
    with a promenade the import could not place or on a slight diagonal. Any
    other record that says it does not progress is counted as
    `noProgression`, before it is parsed, which is where it used to be
    refused. That includes a record naming a move this compiler
    defers, since building the move would not bring the dance into scope.
    The alternative, counting it ahead of the slight-diagonal deferral,
    would have changed what the app says of a stored Caller's Box dance
    with both.

  The app gives such a dance a sentence of its own, and still files it
  under "Can't check yet" *(the maintainer chose both on 2026-12-23, each
  of two answers put to him; ADR 008 §3.1 says where)*. `verifyDance` now
  gives the dance a reason of its own, `CannotCheckReason.noProgression`,
  so that the app can say the dance's progression is "No progression"
  where its general sentence says the check does not handle something
  "yet" *(agent's calls: the sentence's wording, for which ADR 008 §3.1's
  note gives the reason, and the separate reason and its name)*.

  The measurement on `main` at `dc972160b` counts 102 such records, outside
  the scope (`status.md`, "What the scope leaves in, and the maintainer's
  exclusions").

### 15.1 What the corpus says

Measured over the full 24,107-file Caller's Box mirror (not in this repository;
see §12) at commit `9fcef5b`. This subsection preserves the evidence and
attribution from that measurement, and its counts are that commit's, not
today's. [`status.md`](status.md) holds the current snapshot: on `main` at
`dc972160b` (2026-12-23, taxonomy v41) 5,435 of 6,355 in-scope dances
compile (85.5%), 1,226 are deferred, 3,816 arrive with a figure left as
free text or a promenade the import could not place, 102 are left out
because their record says the dance does not progress, and `swing` raising
`whoMismatch` is still the largest in-scope gap, at 295 dances.

- **Fewer than half the files are dances.** 9,017 are empty and 3,591 contain a
  bare `NaN`, which is the Caller's Box API's answer for a dance it will not
  serve. That leaves **11,499 real dances**. *(In the mirror as measured on
  2026-12-22 those 3,591 files hold the text `NOT_FOUND`; whether the mirror
  or the description changed was not established.)*
- **Most are lost upstream, not here.** 6,490 — **56%** of the real dances —
  arrive with at least one figure left as free text, so the compiler never sees
  them. Raising the ceiling on this project is upstream recognition work far
  more than it is figure work.
- **The headline is the in-scope rate: 1,950 of 3,285, or 59.4%.** The
  denominator is every dance that parsed *minus* the ones a deferred figure
  blocked — 1,724 of them — because a dance the compiler has not yet been
  taught is a backlog item, not a failure. That exclusion is carried by a
  structured `deferred` flag on `DanceParseError` rather than by matching on
  message text, so it cannot drift as wording changes. It is set for an
  unimplemented move, an unmodelled vocabulary value, and an `unsupportedParam`
  refusal inside a figure that *is* implemented. It is deliberately **not** set
  for an unmodelled progression tier (43 dances): that is a property of the
  dance rather than of any figure in it, so those stay in the denominator.
  The rate is a **floor, not a flattered number** — a dance that refuses at
  figure 2 for a genuine reason may still hide a deferred figure 5 that was
  never reached, and it counts as in scope.
- Against the older all-attempted denominator the same 1,950 is **54.6% of
  3,574**. That number is kept as a secondary because the movements in it are
  the historical record: the `nextNeighbors` retry described in §10.1 took it
  from 39.6% to 45.7% (+215, drawn from `figureRefused` 198 and `mismatch` 17),
  and then merging `compendium_core` `main` plus the side-opening hey took it to
  54.6% (+344). **That +344 was attributed by measurement rather than assumed.**
  Re-running the sweep with the side-opening recognition forced off gives 1,917,
  so the hey work is worth **+33 compiled** — it also moved 10 dances from
  refusal to mismatch, and 43 out of `figureRefused` altogether. The other
  **+311 is upstream**: #1159 changed the import dialect so an unqualified
  `Hey (...)` reads as `full`, and #1156 corrected the `form_short_waves`
  centre hand.
- **The dialect fix mattered far more than its one-line diff suggests.** Of the
  1,393 bare `Hey (...)` lines in the corpus, **1,390 state seven or more
  passes** — they are full heys — and every one of them used to import as
  `half`. Only 162 hey lines anywhere carry an explicit fraction. A full hey is
  a positional identity and a half hey is not, so this was not a coverage
  problem alone: it silently applied the wrong figure.
- **Vocabulary coverage is high**: 44 of the 49 moves this package advertises are
  exercised by real choreography. The genuine backlog named by the corpus is
  `butterfly_whirl`, `contra_corners`, `promenade`, `revolving_door` and `slice`.
  *(Since then `promenade` across and single file along the set are built,
  its other forms still deferred,
  and `butterfly_whirl`, `revolving_door`, `slice`, `arch_and_dive` and
  `contra_corners` are built on user rulings of 2026-11-22.)*
- **`rory_o_more` appears in none of the 24,107 dances**, which is not credible
  for a figure this common — the likely explanation is that core's adapter does
  not recognise its wording. Worth confirming; it would be an upstream finding.
  *(No longer so: the import names the figure, and on `main` at `dc972160b`
  234 records do, of which 183 reach the compiler and 159 compile.
  Separately, since 2026-11-24 the bridge reads a balanced long wave and a
  slide as a Rory O'More in records that do not name it. Why this sweep
  found none is not recorded.)*
- **Refusals, measured fresh at the current head**: `whoMismatch` 894,
  `unsupportedParam` 332, `unresolvableDancerSet` 23, `notAdjacent` 9. The
  single largest genuine gap in the compiler is **`swing` raising
  `whoMismatch` in 587 dances** — bigger than every deferred move except
  `promenade`, and it sits squarely inside the in-scope denominator.
  *(Since then, 2026-11-23: its largest cause, "Ones swing" in the ones' own
  row, is built on a user ruling (`taxonomy.md`, `swing`), with the measurement
  in `status.md`; "Twos swing" in a row is built too, and so is the line of
  four that follows the ones' swing (the hall gather's walk-in, `taxonomy.md`,
  `down_the_hall`).)* Among deferred
  parameters, **diagonal `right_left_through` (78 dances) is the highest-value
  unblock** — it also gated the hey diagonals, built since (2026-12-05).
- **What the 1,724 deferred dances are blocked by**, first blocker only (the
  harness stops at the first, so each of these is a floor): unimplemented moves
  1,082, led by `promenade` 547, `butterfly_whirl` 175, `slice` 146,
  `meanwhile` 132, `revolving_door` 42 and `contra_corners` 40; unmodelled
  vocabulary values 310, almost all the `shadows` who-value at 305 (since
  modelled: `docs/taxonomy.md`, "Shadows"); and
  `unsupportedParam` refusals 332, led by `hey` 191 (105 side-opening non-full,
  since built, 59 partial length, 27 diagonal) and `right_left_through` 78. *(This
  bullet and the `swing` one above predate `promenade` across. Its Caller's Box
  lines with no `where` are now reported as `unstructured`, an import problem;
  its other forms are still deferred.)*
- **The assumed-progression rule's cost was measured, and it is a minority
  one.** ⚠️ *Measured at the 3,516-attempted / 1,606-compiled baseline, before
  the core merge; the shape of the finding survives but the absolute figures do
  not.* Every one of the 3,516 attempted dances was recompiled with each figure
  flagged in turn. The positional placement landed for 1,391; a *different*
  placement landed for **416** where it did not; and **1,709 compiled under no
  placement at all**. So a perfect oracle would have reached about 51% *at that
  baseline* — the compiler has since passed that figure by other means, which
  is the point: the ceiling the probe measured was a ceiling on progression
  placement, not on the compiler. Half the failures were genuine geometry. This
  refuted a plausible earlier reading — that the large `whoMismatch` bucket was
  mostly progression misplacement measured from a wrong baseline.
- **The `nextNeighbors` retry captures 215 of those 416**, a little over half,
  without searching. The remainder are spread thinly: among the 416, the
  progression belongs mid-dance far more often than at either end, and the move
  carrying it is diffuse — `pass_through`, `star`, `swing`, `allemande` and
  `chain` lead, none decisively. There is no second landmark of the
  `nextNeighbors` rule's quality visible in the data, so closing the rest would
  mean searching, which §13 rule 5 forbids.
