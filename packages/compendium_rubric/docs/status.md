# Implementation status

> Commits cited below as "`rubric` at `<sha>`" are on the retired `rubric`
> branch, kept reachable by the `rubric-archive` tag (#2816).

> **Measured on 2026-12-23 on `main` at `dc972160b`**, on the toolchain
> `.fvmrc` pins (Flutter 3.50.2, which ships Dart 3.14.2), by running
> `fvm dart run bin/callersbox_harness.dart` with `--report <dir>`,
> `--core-ids <file>` and the corpus directory, over the
> 24,107-file local Caller's Box mirror described in
> [`implementation.md`](implementation.md) §12. The headline, the tables and
> the counts in the sections after the log come from that measurement
> ("Validation and refresh" says how each was counted), except the closed
> entries under "Known crashes", which keep the measurements of their dates.
> It replaces the measurement of 2026-12-22 on `main` at `b768cc3e7` (5,425
> of 6,459 in scope), which replaced the snapshot of September 15, 2026
> (branch `rubric`, taxonomy v35: 2,035 of 3,254 in scope). The log does not
> count up from that snapshot: its first entry starts from 2,517 compiled
> on 2026-11-22, and
> nothing in this file connects the two (ADR 008 records 1,962 of 3,163
> after the taxonomy-v40 sync of that day).
> These numbers are a snapshot: re-run the corpus harness after figure,
> parser, or `compendium_core` changes, and name the commit measured.
>
> **The Seattle core set** is counted from the same run. Of the 911 ids on
> the list, 698 are in scope and **678 compile (97.1%)**. The 20 in-scope
> failures are 9 with a progression this compiler does not read, 8 refused
> at a figure and 3 that ran and landed elsewhere. Outside the scope, 70 are
> deferred, 103 arrive with a figure left as free text or a promenade the
> import could not place, and 40 supplied no figures.
> The list carries the marks of the maintainer's failure sheet, which
> `--core-ids` does not read, and 27 of its ids are marked excluded there.
> They are counted above: 7 compile, 13 fail in scope, 6 are deferred and 1
> is among the 103. Leaving them out, 678 are in scope (not the 678 that
> compile above: the two counts happen to be equal) and 671 of those
> compile (99.0%). The 7 that do not are four-facing-four dances whose
> progression is written "Single. Swap sides" (4182, 10369, 10425, 10686,
> 14259, 14831, 17142), which this compiler does not read. ADR 008's
> criterion 4, as amended, is that every in-scope core-set dance the
> maintainer has not excluded compiles. One id the list marks as passing
> does not compile and is not in scope: Pumpkin Spice Madness (15045),
> deferred at a roll away whose guiding dancer stays put (the log entry of
> 2026-12-23 on a roll away where one dancer stays put).
> The list is kept outside the repository. The maintainer supplied this
> copy on 2026-12-22 as the dances of the Seattle list that matched a
> Caller's Box record. ADR 008 says the set is matched by title and
> choreographer; how this copy was made is not recorded, so it may not be
> the list the log's core-set counts used before 2026-12-22. Those counts,
> and the one under "Known crashes", stand as recorded there, and this
> count does not continue them. The entries of 2026-12-22 and 2026-12-23
> count this copy.
>
> **The log.** The dated entries that follow record what most changes since
> 2026-11-22 measured as they landed, most of them against a commit they
> name. The latest count in it taken before this measurement is the
> headline's, 5,435 compiled of 6,355 in scope, in the entry of 2026-12-23
> on a roll away where one dancer stays put. `main` then took changes to
> the import that have no entry here (#3252, #3254, #3256 and #3257 among
> them). Against a run of `main` at `83f7f6197`, which is before them, 103
> runs differ. None is in scope before or after, and every one had a figure
> left as free text: 31 are now deferred (21 at `sq_sweep_a_quarter`, 9 at
> an English country dance move and 1 at a `mirror` hand), 16 are now
> counted as not progressing, 2 now stop at a promenade the import could
> not place, and 54 still have a figure left as free text, 50 of them fewer
> than before. Nor do the log's earlier entries add up to the measurement
> of 2026-12-22: the last count before it was 5,387 compiled of 6,418 in
> scope, against `main` at `33710375b`, and the right-hand-high hall ender
> (#3190) landed after that with no count of its own. Every entry
> in the log at this measurement is for a change that was on `main` at the
> commit measured above: it is history, and where it and a table disagree
> the table is the later measurement. An entry for a later change records
> something the tables do not count yet, whatever its date; give it a
> sentence saying so, so that the two kinds can be told apart from the
> entries themselves until the tables are next refreshed.
>
> **Added since (2026-11-22):** `slice`, `butterfly_whirl` and `revolving_door`
> are built on user rulings (`taxonomy.md` has each entry). Measured on the
> same mirror against `rubric` at `eb52b309`, they took the in-scope count
> from 2,517 to 2,759 compiled, and Hudson's Seattle core set from 360 to 391,
> with no previously compiling dance lost. `arch_and_dive` and
> `contra_corners` followed, also on rulings: against `rubric` at `11b1860a`
> they took the count from 2,759 to 2,795 and the core set from 391 to 397,
> again losing nothing.
>
> **Becket progressions (2026-11-23):** the Caller's Box bridge now places a
> Becket dance's progression on its first diagonal `chain` or `pass_through`
> along the set, and a Becket progression with no whole couple at an end is
> held until one gets there (both user-ruled). Measured against `rubric` at
> `e88bc9ce`: 2,795 to 2,843 compiled in scope (49 gained, 1 lost: *More
> Summer Haze*, whose pass through along goes to the previous neighbours), and
> the core set from 397 to 410. Holding was then extended to every formation
> (user-ruled the same day). Against `rubric` at `ee39d32f` that changed no
> dance's outcome (3,031 compiled in scope, core set 435): 21 dances that
> already mismatched gain a `heldProgressionUnfinished` warning.
>
> **Diagonal `chain` (2026-11-23)** pairs the dancers who stand on the
> diagonal rather than pairing by couple number (user-ruled). Against
> `rubric` at `64c2803e`, together with an across chain falling back to
> pairing by line when the numbers name no pair (the agent's call), it took
> the count from 3,298 to 3,352 compiled in scope (36 refused and 18
> mismatched dances now compile), and the core set from 473 to 485, with no
> previously compiling dance lost. 8 dances that refused now mismatch and 3
> that mismatched now refuse.
>
> **Your shadow is the same dancer all dance (2026-11-24)**: the first
> figure naming shadows remembers who danced together, and a later one that
> finds shadow pairs in both band phases is danced in the phase that keeps
> those pairs together, instead of being refused (user-ruled 2026-11-23).
> Against `rubric` at `bf4b4c06` it took the count from 4,064 of 5,258 to
> 4,072 of 5,257 compiled in scope (77.3% to 77.5%), losing nothing; the core
> set is unchanged at 532. 8 dances now compile, among them Shadow Boxing
> (7967) and Needle and Thread (18914), and one now reaches a deferred
> allemande and leaves the scope. Dances refused because both phases fit went
> from 36 to 18; 12 of those first meet their shadow in a diagonal "chain to
> shadow", which does not name the set.
>
> **The hands fours follow the dancers (2026-11-24)**: a figure naming
> partners who are not together in the set's current grouping is danced one
> band phase over, and the set stays grouped that way; nobody is moved to
> make a pair. An end couple with no next neighbours swings each other. Both
> are user-ruled; the limits in `taxonomy.md` ("The hands fours follow the
> dancers") are the agent's calls. Against `rubric` at `0ea6dbc8` they took
> the count from 3,962 of 5,149 to 3,973 of 5,146 compiled in scope (76.9% to
> 77.2%), and the core set from 530 to 531, losing nothing: 11 dances now
> compile, among them Prince of Hales (16691) and Bees in a Becket (7978).
> Five that were refused now run to the end and mismatch (10098, 10738,
> 14639, 15271, 7529), and three now reach a deferred figure and leave the
> scope.
>
> **A waiting couple swings on any distance swing (2026-11-24)**: the
> waiting-couple swing built for N0 below now applies to every distance set
> (N0, N2, N3, ...), on Hudson's go-ahead. Against `rubric` at `5dced3a5` it
> took the count from 4,316 to 4,318 of 5,426 compiled in scope (79.5% to
> 79.6%), core set unchanged at 556, losing nothing: Pull a Fast One (6910)
> and Swing the Next One, Too (947) now compile. Measured before the
> end-effect retry it lost Dynamic Appeal (10404) and Composition 88 (14633),
> whose top couple must cross back before the N1 swing; the retry now does
> that, with an `endEffectSwap` warning.
>
> **A pair waiting at an end trades places when a refused figure needs it
> (2026-11-24)**: when a figure refuses and names one of two dancers standing
> alone in an end row who stood out of the figure before, the compile re-runs
> from that figure with the two traded in place, and keeps the retry only if
> the whole dance compiles (`fundamentals.md` §10.7; user-ruled, partners or
> not, and a dance that runs but lands elsewhere is not retried). Against
> `rubric` at `c610d077` it took the count from 4,303 of 5,423 to 4,316 of
> 5,426 compiled in scope (79.3% to 79.5%), and the core set from 554 to 556,
> losing nothing: Jam Doodle (10513) and Some Pig (16666) are the core
> dances, and Kimberley's Here (15249), Swing to Sian (16771) and Redwood Reel
> (8077) compile through a pair that is not a couple. Trading the waiting pair
> ahead of time, whenever every active couple crossed the set, was measured at
> +10 / −687 and not built.
>
> **A waiting couple swings on an N0 swing, and "~" places a progression
> (2026-11-24)**: a couple waiting out at an end when a swing names the
> previous neighbours now swings each other and faces into the set, and when
> neither the positional nor the N2 reading compiles a dance, the last hey
> whose final pass Caller's Box marks "~" is tried as its progression (both
> user-ruled; the core import now keeps that "~" as the note "last pass
> partial"). Against `rubric` at `6e39e4e1` they took the count from 4,298 to
> 4,303 of 5,423 compiled in scope (79.3%), with the core set unchanged at 554
> and nothing lost: Haven't We Met Before? (10129), Be
> Careful What You Wish For (12608) and Reverberations (2630) compile through
> the swing, Rowdy Rendezvous (18981) and Joel and Louise 30th Anniversary
> (4343) through the "~". Two that were refused now run to the end and
> mismatch (14543, 1761).
>
> **Duple Proper starts proper (2026-11-24)**: Caller's Box's "Duple Minor -
> Proper" was read as Duple Improper, with a warning. It now has its own start,
> every lark in c0, with the 1s facing down crossed, so their first swing
> leaves them improper (user-ruled, from Heather's Hop Redux). The bridge also
> reads a swing noted "face up" or "finish proper" as finishing facing up, which
> is how several of them bring the 1s back proper (agent's call). Against
> `rubric` at `a1c3cf7b` the two took the count from 4,195 to 4,228 of 5,425
> compiled in scope (77.3% to 77.9%), with the core set unchanged at 544: 35
> dances now compile, among them Heather's Hop Redux (10172, 10173), Chorus
> Jig (3418) and Festival Jig (3793). Two that compiled no longer do: Venetia
> Burney's Planet (14847), whose neighbours along the side are the same role,
> and the triple-minor Chorus Jig (11113), which no start models. One more that
> was refused now runs to the end and mismatches (2018).
>
> **Progressed Improper starts with the 1s below the 2s (2026-11-24)**:
> Caller's Box's "Duple Minor - Progressed improper" was read as Duple
> Improper, with a warning. It now has its own start, Duple Improper with the
> 1s below the 2s in each hands four (user-ruled). Against `rubric` at
> `58b6d4e4` it took the count from 3,938 to 3,962 of 5,149 compiled in scope
> (76.5% to 76.9%), and the core set from 528 to 530: 25 dances now compile,
> among them Camden's Cap and Gown (10018) and Ice House (10035), and one that
> compiled under the Duple Improper reading, Last Train to Chester (18653), no
> longer does.
>
> **A balanced long wave and a slide is a Rory O'More (2026-11-24)**: Caller's
> Box writes a Rory O'More as "Balance long wave" then "Slide right (past N)",
> which the import reads as a wave and a slide along the set; the bridge now
> records the slide as `rory_o_more` (user-ruled 2026-11-23). Against `rubric`
> at `5e7cfac3` it took the count from 3,874 of 5,119 to 3,908 of 5,118
> compiled in scope (75.7% to 76.4%), and the core set from 519 to 521: 41
> dances now compile, among them Butterbump (10017) and Cards on the Table
> (10019), and 7 that compiled before do not, including Missing Duck (2754,
> core). Each of the 7 refuses on the Rory O'More's own geometry: a long-wave
> slide at the end of the set, or into an occupied cell. One dance (7276) left
> scope, because it now reaches a deferred across-the-set allemande.
>
> **A waiting couple chains on either diagonal (2026-11-23)**: a couple
> waiting out at an end now takes part in a diagonal chain from whichever line
> its chaining dancer stands on (user-ruled, on Ragtime Annie, 10098); a
> dancer stays put only when no couple stands on that diagonal. Against
> `rubric` at `c1f98f57` the count is unchanged at 3,874 of 5,119 compiled in
> scope (75.7%) and the core set at 519; no dance changed status, and six
> still-failing dances report different detail. Ragtime Annie itself still
> fails, at its figure 5 swing.
>
> **Allemande out of a centre long wave (2026-11-24)**: the pair of one hands
> four standing in a centre long wave turns a quarter or three quarters from
> its hold into the centre of a short wave, and the band's side dancers join
> as the ends (the agent's call, not yet ratified). Against `rubric` at
> `3e525db2`, measured on `d8b81b20` (later commits on the PR change only
> comments): 3,908 of 5,118 to 3,938 of 5,149 compiled in scope (76.5%), the
> core set from 521 to 528. 30 refused dances now compile and 1
> now mismatches; no previously compiling dance was lost. The denominator grows
> by those 31 because a dance blocked by a deferral is counted outside it.
>
> **Diagonal right and left through (2026-11-24)**: the west-line couple of
> each hands four trades with the east-line couple of the next hands four on
> the diagonal, the couple left at each end coming back in as the other
> number; a flagged trade is its own progression and spends two of the
> distance count, and the Caller's Box bridge places an unflagged Becket
> progression on it (all the agent's calls, not yet ratified). Against
> `rubric` at `24d0358f`: 3,973 of 5,146 to 4,064 of 5,258 compiled in scope
> (77.3%), the core set from 531 to 532. 91 refused dances now compile and 6
> now mismatch; no previously compiling dance was lost.
>
> **A chain after an N2 figure chains with N2 (2026-11-24)**: an across chain
> straight after a figure danced one grouping over is danced in that grouping
> too, and an allemande half turn along a side line leaves each dancer facing
> the way the turn carried them, so the robins face in after Heather's Hop
> Redux's allemande left (both user-ruled on #10172; the limits are the
> agent's calls). Against `rubric` at `064b4256`: 4,072 to 4,073 of 5,257
> compiled in scope (77.5%), the core set unchanged at 532. Rerouted to
> Tulsa (4959) now compiles; nothing else changed outcome. Heather's Hop
> Redux and its alternate still mismatch, at their final half figure eight.
>
> **A single-file promenade around the major set (2026-11-24)**: "Single
> file promenade clockwise around the major set to N2", which the Caller's
> Box import reads as a single-file circle, is now bridged as a promenade
> along the set, single file, in which every dancer walks one place around
> the outside of the whole set, landing as a slide along the set does,
> ending facing across toward the next neighbours, and progressing the dance
> (user-ruled 2026-11-24 from Hudson's note on Honeymoon; counterclockwise as
> the mirror, the import rewrite, and taking it as the progression on every
> placement retry are the agent's calls). Against `rubric` at
> `75190a5f`: 4,435 of 5,590 to 4,452 of 5,590 compiled in scope (79.6%),
> the core set 568 to 573, no previously compiling dance lost. Honeymoon
> (10500) now compiles, with 16 others.
>
> **Synced with `main` (2026-11-24)**: `rubric` took `main` at `75295d95`,
> with its amended taxonomy v40 (`shift`, `rory_o_more.twoPlaces`, pass by
> merged into pass through), the Caller's Box importer readings ported there
> in #2501, and the shift and two-place Rory readings of #2512 (each
> conflicting importer file taken from `main`, which already held the port).
> Three v40 changes needed a reading here, all the agent's calls: `pass_by`
> is now an alias of `pass_through` with `passType: by` and is built as
> before, deferred when it states a direction or leaves `who` unstated; a
> pass through's new `who` is kept as a description when it names a pairing
> (it is not checked: checking it cost 19 compiling dances, mostly distance
> sets naming whom the pass meets) and deferred when it names one role or
> couple number; a bare "form long wave" now states `who: unspecified` and
> reads as `role1s` facing in, as it did when it stated nothing (deferring it
> cost 76); and a single-file promenade around the set to the next
> neighbours, which the import now writes with that `destination`, is still
> found by the bridge as the dance's progression in the import's new shape,
> and the bridge drops the destination from the promenade it takes. Since the
> import writes this promenade itself, one the bridge leaves alone (a count,
> no "to N2", a dance with another figure flagged) would otherwise be danced
> as an unflagged one-place slide, so a single-file promenade along the set
> is now deferred unless it carries the progression flag, and a stated
> destination is deferred. `shift` is not built yet. (Replaced on 2026-11-25
> by Hudson's ruling above: the destination says how far it travels.)
> Against `rubric` at `6527c9d7`: 4,532 of 5,623 to 4,556 of 5,691 compiled
> in scope (80.6% to 80.1%), the core set 577 to 580. 29 dances now compile
> and 5 no longer do: Spare Parts (12030, core) and Bloomingfoods Reel Food
> (14488), whose pass through now names the next or third neighbours and so
> moves the assumed progression; Mrs. Reilly's Daughter (3917), whose
> single-file circle now imports as a promenade along the set; and All of a
> Sudden (11888) and Enid's Other Delight (959), whose single-file circles
> "around the major set" and back, without "to N2", now import as unflagged
> promenades along the set and are deferred. In the core
> set, 19 dances that were free text now import: 3 compile, 7 stop at
> `shift`, 1 at a `whom: shadows` slot, and 8 refuse at a figure; Lost at Sea
> (18113) moved from refusing to a `shadows` deferral. Pass Thru Two (1005)
> still refuses where it did.
>
> **Hudson's rulings on the sync and the short waves (2026-11-25)**: a
> single-file promenade along the set travels as far as its `destination`
> says, whether or not it is the progression: to the next neighbours is one
> place, and any other destination is deferred. One with no destination is
> deferred too, its distance unknown (the agent's call). Partners after an
> allemande 1½, who finish in one row, now get the short-wave reading like
> any centre pair, and a dance that compiles from an allemande's short waves
> is a plain pass, no longer a near miss that tries the record's next
> progression placement. Against `rubric` at `71cda9a9`: 4,556 of 5,691
> compiled in scope (80.1%) before and after, the core set unchanged at 580,
> no dance gained or lost. Kaiser's Turnstyle (8017) now compiles on its
> positional placement from the short waves rather than on the next
> neighbours.
>
> **`shift` and the across-the-set quarter allemande (2026-11-25)**:
> `shift` (taxonomy v40) is built, with fuzzy travel as Hudson asked on
> 2026-11-24: a dancer whose place is taken, or who would step off an end,
> stays where they are, two shifting into one cell both stay, dancers
> waiting out do not shift, and in a `meanwhile` the shift is danced after
> the other parts, from where they leave the set (all the agent's calls;
> stepping one column inside a taken cell was tried first and gained
> nothing). Built alone it gained no dance, because nearly every shift sits
> beside an allemande ¾ across the set, which was deferred. So an
> allemande ¼ or ¾ across the set now turns into the centre column as a
> centre long wave (`fundamentals.md` §8.5.6; the agent's call). Against
> `rubric` at `4b0ee2e6`: 4,556 of 5,691 to 4,573 of 5,792 compiled in
> scope (80.1% to 79.0%), the core set 580 to 581 (Snake in the Hey, 294),
> no previously compiling dance lost. The rate falls because of the 48
> dances that stopped at `shift`, 9 compile and 39 now run on to a figure
> that refuses (most often a partner swing whose partners are not side by
> side) or land elsewhere, and so join the denominator; 7 of those are in the core set, Mary Cay's Reel (10579)
> among them, which still refuses at its partner swing because "N2 women
> allemande left 3/4" is imported as each hands four's own women. Of the 17
> gained, 8 come from the across quarter alone, and in 5 of the 9 shift
> dances gained the shift moves nobody.
>
> **End crossing (2026-12-01)**: in a figure with the next, third or fourth
> neighbours, the dancers at the ends with nobody at that distance now dance
> it with each other, and after a swing with the couples a distance on the end
> couples go out (`fundamentals.md` §10.8; user-ruled from Hudson's
> figure-by-figure positions for Vote With Your Feet). It runs as a retry over
> the whole dance, kept only if the dance then compiles, after a refusal or a
> dance that lands elsewhere. Measured against `rubric` at `b03408ee`: 4,582
> to 4,592 compiled in scope (78.7% to 78.9%), the core set from 583 to 586,
> 10 gained and none lost, including both versions of Vote With Your Feet,
> Not So Fast!, Four Have Sprung and Epiphany.
>
> **Two-place Rory O'More (2026-12-02)**: a `rory_o_more` with `twoPlaces`
> now slides that pair two places, as one place and then a pass of the two
> of them, which must be the wave's centre dancers (`taxonomy.md`,
> `rory_o_more`). Measured against `rubric` at `26375341`: 4,593 to 4,628
> compiled in scope (78.9% to 79.5%), the core set from 587 to 592, 36
> gained and one lost: I Do Like To Be Beside the Seaside (5803), which
> compiled with its men sliding one place, against the source, and now
> refuses at the partner swing after the men's ¾ allemande.
>
> **Mary Cay's Reel (2026-12-01)**: two behaviours from Hudson's positions
> for it. Under end crossing a `shift` off an end crosses the dancer to the
> other side, and the Caller's Box import has a fourth and last reading of the
> progression, the first role allemande with the next neighbours
> (`implementation.md` §10.1; user-ruled: "The nextRole2s allemande is the
> progression"). Measured against `rubric` at `1950e21c`: 4,592 to 4,593
> compiled in scope, the core set from 586 to 587, Mary Cay's Reel gained and
> none lost. As the positional rule instead of the last retry, the role
> allemande moved 69 placements and gained nothing.
>
> **End crossing is a plain pass (2026-12-02)**: the couples at the ends
> dancing with each other is expected, so a dance compiled through end
> crossing raises no warning (user-ruled; the `endCrossing` warning is
> removed). The Caller's Box import still tries its other readings first:
> every reading is compiled without end crossing or the Ring of Power before
> any is compiled with them, so a plain N2 reading is never displaced (the
> agent's call; letting each reading use them moved the progression of 190
> compiling dances, nearly all from the N2 reading to the last figure).
> The distance check also skips dancers who were waiting out, so a re-band
> that stands them beside someone never refuses them (user-ruled; 0 compile
> change, 10 refusals move on); three wider readings were measured and
> rejected (`fundamentals.md` §10.8). Measured against `rubric` at
> `26375341`: 4,593 compiled in scope before and after, 11 dances no longer
> warn.
>
> **Pass throughs reach their numbered neighbours (2026-12-02)**: a
> `pass_through` naming N2, N3 or N4 is danced with the couples that far on
> (user-ruled: "always reach"), and under end crossing an end couple passes
> through across the set and faces back in, a `box_the_gnat` trades an end
> pair, so two couples at an end with nobody at the distance dance it with
> each other (from Hudson's positions for Pass Thru Two). Measured against
> `rubric` at `26375341` with the change above: 4,593 to 4,598 compiled in
> scope (78.9% to 79.0%), the core set from 587 to 588, 14 gained (all three
> Pass Thru Two versions, A Rare Bird and The Emptied Crack in the core set,
> five Rainmaker versions) and 9 lost (The Hobbit in the core set, both Sure
> Shots, Pass the Pie, Request and Receive B, A Moment in Time, Black Knights
> and White Castles, Salutation {alternate}, Elevenses), which are on the
> positioning sheet for Hudson's positions.
>
> **Alternating dances progress twice (2026-12-04)**: a Caller's Box record
> marked `Single` whose phrases go through the tune twice (`2A1` to `2B2`)
> is read as `Double`, and tries, right after any "face next" reading, one
> with a progression on the same figure each time through
> (`implementation.md` §10.1). User-ruled (Hudson on Alternating Corners);
> reading "the same figure" as the same position in two halves that dance
> the same moves is the agent's call. Against `rubric` at `6d514530`: 4,898 to 4,921 compiled in scope (of 5,816), 23 gained, none
> lost, 6 in the core set (Alternating Corners, Labor of Love, Turning in
> Turn, The Digital Divide, Across the Pond, Hey Man {alternating version}).
>
> **A single progression's "face next" figure (2026-12-04)**: a dance that
> progresses once and ends exactly one figure "face next" progresses on that
> figure, tried before every other reading, as a multiple progression already
> did with one per progression (`implementation.md` §10.1). User-ruled
> (Hudson's note on Spare Parts); it outranks the positional rule in any
> formation, in a Becket dance the obvious-move rule. Against `rubric` at `7712cfd6`: 4,921 to 4,926 compiled
> in scope (of 5,816), 5 gained (Spare Parts and Vallimont's Steamboat in the
> core set, Dancing with a Pirate, Dragon's Blood, Lark and Found), none
> lost. 21 dances that already compiled (17 Becket, 3 progressed improper,
> 1 Indecent) now progress on their "Petronella turn; face next" instead of
> the earlier chain or swing.
>
> **A single-file circle's bare number is times around (2026-12-04)**: the
> Caller's Box import reads `Single file promenade counterclockwise 1` as
> once around, four places, as `Circle left 1` already was (`1 & 1/4` is
> five); `3 places` is still three. User-ruled (Hudson's note on Frannie's
> Alarm Clock: "the 1 here means once around, not one place"); an importer
> change in `compendium_core`, ported to `main` in its own PR. Against
> `rubric` at `f51c68cf`: 4,926 to 4,932 compiled in scope (of 5,816), 6
> gained (Frannie's Alarm Clock in the core set, Before the Alarm and its
> alternate, Uffda, The Devil's Becket, The A&E Contradance), none lost, no
> progression placement moved.
>
> **A weave into a two-faced line (2026-12-04)**: "Weave the line ...;
> form two-faced line" is `zig_zag` with `ender: allemande`, which now stops
> the couples side by side in a two-faced line; the centres can turn a half
> there, and any other figure settles the line into a couple on each side
> (`fundamentals.md` §8.5.12). User-ruled (Hudson's positions for Boys from
> Brooklyn); applying it to every such weave, and reading the clause in the
> bridge, are the agent's calls. Against `rubric` at `ff5fbf47`: 4,932 to
> 4,942 compiled in scope (of 5,816), 10 gained, none lost, 3 in the core
> set (Boys from Brooklyn, Birds from Urbana, The Boys From Urbana).
>
> **A circle of eighths from centre long waves (2026-12-05)**: a `circle`
> of an odd number of eighths ("Single file promenade clockwise 3/8", which
> imports rounded to 2 places) danced from centre long waves lands every
> dancer on a corner, half a place less or more than the amount from where
> the waves settle, by which way they settle (`fundamentals.md` §8.5.13).
> User-ruled (Hudson's positions for A Gift to the Grange); the general rule
> and reading the amount from the note are the agent's calls. Against `rubric` at `9c39dbac`: 4,954 to 4,955 compiled in
> scope (of 5,816), 1 gained (A Gift to the Grange, in the core set), none
> lost.
>
> **Couples a slide sent out change over (2026-12-05)**: a couple an
> unflagged slide, slice or single-file promenade along the set sent out at
> an end has not served a round when the next progression comes, so the
> change-over re-marks it where it stands and gives it the end's number
> (`fundamentals.md` §10.3.2). User-ruled (Hudson on Indifferential
> Equations); limiting it to figures that re-band the set is the agent's
> call. Against `rubric` at `9c39dbac`: 4,954 to 4,962 compiled in scope (of
> 5,816), 8 gained (Indifferential Equations and Riding with Sarah in the
> core set), none lost. 21 dances that already compiled now take another
> reading, most often the circle "with N2" after a slide instead of the
> slide. After review, a flagged figure that reaches along the set (an N2
> swing after the shift, Wandering Soul) keeps the old exemption, and a
> container never counts as the figure that sent a couple out (agent's
> calls). Re-measured with those against `rubric` at `912a024c`: 4,955 to
> 4,963, the same 8 gained, none lost, the same 21 placements moved.
>
> **A diagonal couples trade carries both progressions (2026-12-05)**: a
> `Double` dance that flags nothing and has exactly one right and left
> through on a diagonal, or one couples' slice falling back on the other
> diagonal, tries that figure as both its progressions, right after the
> alternating reading (`implementation.md` §10.1). User-ruled (Hudson on
> Creme Fraiche and Warren's Roadhouse Reel); limiting it to one such figure
> in a `Double` dance is the agent's call. Against `rubric` at `1e70c2be`:
> 4,963 to 4,971 compiled in scope (of 5,816, now 5,817: one gained dance had
> refused on a deferred figure), 8 gained (Creme Fraiche in the core set),
> none lost. Devil's Fantasy, which compiled with the slice and the last
> swing flagged, now progresses on the slice alone. Warren's Roadhouse Reel
> still refuses as recorded: its neighbours after the slice are written N2
> where the slice has carried every couple two places on (N3). (Since
> 2026-12-22 it compiles as recorded, with its neighbours counted after the
> opening slice; see that entry.) Devil's
> Fantasy writes its neighbours after the slice the same way and compiles
> with them written either N2 or N3; without its circle ¾ the N2 version
> refuses as Warren's does, so its new placement is worth Hudson's look.
>
> **A quarter gate from the ring makes a two-faced line (2026-12-06)**: a
> same-sense fractional gate from the ring, whose two halves face opposite
> ways, is no longer refused: the line is held staggered over the band's two
> rows (`fundamentals.md` §8.5.12). Hudson ruled on 2026-12-06 to land it,
> lifting his earlier ruling to keep these refused, from his positions for
> Aiming for Phoenix; the form is the agent's call. A figure that would
> re-group the set while the line stands is refused (agent's call). Against
> `rubric` at `7172ae76`: 5,068 to 5,072 compiled in scope (of 5,865), 4
> gained (Aiming for Phoenix, Circle of Love and Bingham's Pie in the core
> set, and The Vowels of Matrimony), none lost, no placement moved.
>
> **Next-role allemandes (2026-12-06)**: an allemande of one role with the
> next neighbours' (`who: nextRole1s` and the like) of an odd number of
> quarter turns is danced one grouping over, and is tried first as the
> progression; a change-over at one danced on its own, with no shift before
> it, sends nobody out, and the couple alone at each end takes that end's
> number (`fundamentals.md` §10.14, Hudson's rulings for Half Nelson and
> Mary Cay's Reel; limits are the agent's calls). Against `rubric` at
> `a6852d26`: 5,073 to 5,078 compiled in scope (of 5,865), 5 gained (Half
> Nelson in the core set, Chain of Fools, Joseph {Dream Dances version},
> Kiss the Groom, Infinity Continued), none lost, 11 placements moved.
>
> **Quarter turns to the corners, a swing from the centre column, and Triple
> diagonal trades (2026-12-09)**, from Hudson's positioning-sheet notes on
> The Chinese Shoe Breakdown and Sail the Breakers. An `allemande` pair on a
> diagonal, on the side lines with everyone in the hands four facing along
> the set, turns a quarter or three quarters to the corners, as the centres
> of the band's short waves, not into the centre column; a dance that does
> not compile so is compiled once more the old way (`turnIntoCentre`). A
> `swing` walks a dancer in c2 forward to the side line it faces when the
> settled set refuses. A `Triple` dance's one diagonal couples trade is two
> of its progressions (`fundamentals.md` §8.5.6, §8.5.19, §10.16; Hudson
> ruled on 2026-12-09 that the rows follow the turning hand; the rest of
> the layout, the conditions and the Triple reading are the agent's calls).
> Against
> `rubric` at `e0367f3b`: 5,168/6,012 to 5,176/6,011 in scope (one dance
> now refuses on a deferred figure), 8 gained (The Chinese Shoe Breakdown,
> Sail the Breakers, Steam Train, Barbara's Cascade, You got your nutella in
> my petronella, Tides of Love, Embrace {Dream Dances version}, Cottonwood
> Contra), none lost, 5 placements moved; the core set is unchanged.
>
> **Temporal Insanity's diagonal chain (2026-12-09)**: in a diagonal
> `chain` the dancer who courtesy turns stays where they stand, and the
> chained dancer ends beside them on the pull-by side, a row outside the
> hands four in a Becket set whose robins stand on a diagonal of their own
> hands four; an end robin with nobody on her diagonal whose cell is taken
> crosses over, so her couple stands at the end (Hudson's positioning-sheet
> grids for Temporal Insanity; applying it to every diagonal chain, and the
> fall-backs, are the agent's calls). Against `rubric` at `0de6b01c`:
> 5,167 to 5,168 compiled in scope (of 6,012), Temporal Insanity gained,
> none lost; four variants of To Mike, from Jennifer, already failing, now
> end as mismatches rather than refusing their swing.
>
> **The shadows' grouping kept (2026-12-09)**: when a dance with a figure
> naming shadows does not compile any other way, it is run once more with
> the set kept one band phase over after such a figure, or a pass through
> naming shadows danced there, as a reading the retries try
> (`fundamentals.md` §10.15, a `shadowPhaseRetry` warning). From Hudson's
> notes on Another Slice of Pinewoods, Hidebehind Reel and Petro Swing
> ("`shadows` can mean either 'the shadow currently in this hands-four' or
> 'the shadow one offset away from my partner'"); the readings and making
> them a last resort are the agent's calls. Against `rubric` at `d76b9dd4`:
> 5,156 to 5,167 compiled in scope (of 6,012), 11 gained, none lost, no
> placement moved.
>
> **New Be Do Be Do (2026-12-09)**: the pair sliding two places in a
> `rory_o_more` now keeps their rows and trades columns (Hudson: "larks
> don't trade completely, they retain their rows and only trade columns"),
> and so does one role's slide past each other (the agent's call, to
> match). The `meanwhile` of one role's allemande ¾ and the other's orbit
> ¼ is danced a second time out of the long wave down the centre, and an
> orbiter entering the wave faces the way they walked (`fundamentals.md`
> §8.5.17; the agent's reading of Hudson's grids). Against `rubric` at
> `79b28a7d`: New Be Do Be Do compiles, none lost, no placement moved; the
> Rory change alone moves nothing.
>
> **Spin Your Top's spin the top (2026-12-09)**: a `meanwhile` of one
> role's allemande ¾ and the other role's orbit ¼ the other way round,
> from short waves with the turning pair in their centres, turns each
> hands four into the long wave down the centre, and a right and left
> through across is danced out of that wave when its rows hold right
> hands (`fundamentals.md` §8.5.17; Hudson's grids, the moves the agent's
> reading of them). Against `rubric` at `d6b0d1f1`:
> Spin Your Top compiles, none lost, no placement moved. New Be Do Be Do
> is still refused at its meanwhile: Rubric's two-place Rory O'More before
> it leaves the set in other cells than Hudson's grid.
>
> **Diagonal pass through and the N2 allemande beside a shift
> (2026-12-09)**: a `pass_through` on a diagonal now trades couples with
> the next hands four, as the diagonal `right_left_through` does but faced
> out, so the California twirl Caller's Box writes after it in a "modified
> right and left through" lands where the right and left through does
> (`taxonomy.md`, `pass_through`; Hudson's note on Going Out to Denver).
> Like the other couples trades on the diagonal, the bridge places a
> Double dance's progressions on it. A next or previous neighbours' role
> allemande on an odd quarter beside a `shift` in a `meanwhile` takes each
> turner into the row the turn crossed her into (`fundamentals.md` §10.14;
> Hudson's note on The Country of Marriage). The details are the agent's
> calls. Against `rubric` at `57cb13b0`: 5,146 to 5,154 of 6,010 in scope,
> 8 gained (Going Out to Denver and The Country of Marriage in the core
> set, its Lawn Variation, Meander, Return Engagement, Sneaker Reel, Trip
> to Becket and I'll Meet You There), none lost, no placement moved.
>
> **The Celtic knot mirrored (2026-12-09)**: every right-shoulder knot
> move is now the mirror image of the left-shoulder one, the line across
> the set included, and settling it puts each half on its own side
> (`fundamentals.md` §8.5.18, user-ruled). Knit the Knot's line across is
> drawn mirrored from Hudson's first grid. Against `rubric` at
> `527784c2`: no dance changes outcome (still 5,146/6,010 in scope), no
> placement moved.
>
> **The Celtic knot (2026-12-09)**: a `meanwhile` of one role's shoulder
> round ¾ and the other role's orbit ¼ the other way round turns each
> band's four into a line through the centre of its hands four, down the
> set and then across it, with a `pass_by` of the line's facing pairs
> between quarters; any other figure from the line across settles it onto
> the sides, the other side for a right shoulder as Hudson drew it
> (`fundamentals.md` §8.5.18; Hudson's drawing, the moves the agent's
> reading of his grids). Against `rubric` at `edf447b3`: 4 more dances
> compile (The Evil Twin, Knit the Knot, MacNugget's Reel, Winter in the
> Highlands), none lost, no placement moved.
>
> **The long wave down the centre (2026-12-09)**: pairs standing across
> every row that allemande an odd number of quarters go into a long wave
> down the centre, drawn compressed with each pair in its own row; the
> middle role's allemande 1½ while the other orbits ½ trades each band's
> rows, and a second odd-quarter allemande turns them back across
> (`fundamentals.md` §8.5.17; Hudson's drawing, the order along the line
> the agent's call). A one-role shoulder round ¾ across a band, while the
> other role shifts, lands in the centre column where the allemande's does
> (§8.5.6, agent's call). Against `rubric` at `02ff09d5`: 4 more dances
> compile (Pinehurst Road, Blue Persuasion, For Brinda, Are You 'Most
> Done? {Lisa Greenleaf alternate}), none lost, no placement moved.
>
> **The long line down the centre (2026-12-09)**: a partner star promenade
> of an odd number of quarters, with its centre pair stated in the record
> (Caller's Box "(WR)", read from the note), goes into a long line down the
> centre drawn compressed, each couple in one row, and a second one comes
> out of it, pairing the couples by their facing, so a star with the next
> neighbours forms one grouping over and the end couples wait out
> (`fundamentals.md` §8.5.16; Hudson chose the drawing, the rules are the
> agent's calls). Every other figure is refused while the set stands in
> the line, and a dance that ends in it is deferred. Against `rubric` at `f751f63d`, with the quarter turns below: 5
> more deferred dances compile (There is no Way to Peace in the core set),
> none lost, no placement moved; Morning Glory moves from a refusal to
> deferred. Other figures in the line, and entering it
> by an allemande or shoulder round ¾, are not built.
>
> **Quarter turns that land in a wave (2026-12-08)**: three readings from
> Hudson's positions on the Wave Turns sheet, each the agent's call
> (`fundamentals.md` §8.5.6). A `mad_robin` a quarter past a whole or half
> with a stated direction lands in short-wave cells without changing rows,
> facing across. A `shoulder_round` quarter of a pair across the set, one
> dancer on a side line and one in the centre, lands on that side line. A
> mixed pair's turn a quarter past a whole that refuses straight after a turn
> of one role is danced, as a last resort, as the nearest whole turn
> (`extraQuarterWholeTurn`). Against `rubric` at `4aa59427`: 5,100 of 5,866
> to 5,112 of 5,878 compiled in scope, 12 gained (Trip to Joy in the core
> set, It's 3 am and I'm coming home, A Circle of Friends, The Mad Gypsy,
> Lost and Hopefully Found among them), none lost, no placement moved. The long line down the
> centre is the entry above.
>
> **A half or whole allemande in short waves keeps the wave (2026-12-08)**:
> a half (or one-and-a-half) `allemande` whose every named pair already
> holds that hand in a short wave, as a side pair or the centre pair, trades
> each pair's places where they stand, so the set stays in short waves; a
> whole turn leaves them in it (`fundamentals.md` §8.5.15). From Hudson's
> positions for Passing Through; he confirmed the one-and-a-half turn and
> asked for the whole turn to be tried (adopting it is the agent's call). Against `rubric` at `1e83df85`: 5,100 of 5,866
> compiled in scope, unchanged, none gained or lost, no placement moved; 510
> dances reach such a turn in some reading tried (457 of them compile), so
> their positions between figures can change. With whole turns kept too:
> unchanged again; 141 dances reach such a whole turn (111 compile).
>
> **An end couple out may stand changed over (2026-12-08)**: a dance whose
> end differs from the oracle's only in a couple waiting out alone in an end
> row, with the partners in each other's places and the numbers expected,
> compiles as a near miss (`endCoupleChangedOver`), since that couple
> changes over while it waits (`architecture.md` §3.5, Hudson's note on
> Moments of Transition). With the weave change below, against `rubric` at
> `d0bc665c`: 5,080 to 5,100 compiled in scope (of 5,866), 20 gained (both
> Moments of Transition records and Ebb and Flow among them), none lost, 3
> placements moved, all onto a weave.
>
> **A weave to N2 is the progression (2026-12-08)**: a weave the line that
> takes the hands four to the next neighbours ("(R;L to N2; L)") carries the
> progression itself when the source flags none (`implementation.md` §10.1,
> Hudson's note on Ebb and Flow; reading every such weave this way is the
> agent's call). Measured with the end change above: its 9 gains are Ebb and
> Flow, five Woven Road records, Sling Shot and two Cows are Watching
> dances, and Kathy's Smile, Lucky in Love and Zig Zag Contra now progress on
> their weave.
>
> **Synced with `main` (2026-12-08)**: `rubric` took `main` at `fc33db13`,
> with the Caller's Box import changes merged there since `ab6ff70f` (more
> figure wordings read instead of kept as text, links, status and other
> titles) and Caller's Companion ones (an English dance's Improper kept on
> every shape, a Sicilian Circle type). The importer files now match
> `main`'s exactly, since every importer change made here had already been
> ported. Six changelog fragments that `main` had already released were
> removed. Against `rubric` at `1e83df85`: 5,100 of 5,866 to 5,121 of 5,985
> compiled in scope (86.9% to 85.6%), 21 gained, none lost. All 21 were free
> text before the sync, and so were the 317 dances that now import and fail
> where they used to stop at the import. 98 of those are in scope: 63 have a
> progression this compiler does not read ("None" doublets, triplets'
> "231" and "312", "Swap sides"), which it already reported for 59 others,
> 29 refuse at a figure and 6 mismatch. In the core set (`core-ids.txt`),
> Bound States and Autumn Joy now compile, and Diagonal Discovery and Going
> Out to Denver now import and fail (a `nextNeighbors` swing and pass
> through each name dancers who are not in position).
> A figure the import reads from "On slight left diagonal, …" carries a
> full diagonal `where` with "slight left diagonal" only as its note; the
> bridge now defers the dance rather than dance it as a diagonal trade
> with the next hands four (agent's call, awaiting Hudson's ruling). That
> defers 9 dances, The Uphill Battle (2641) the only one that compiled.
> Also the agent's calls, awaiting his ruling, and left as they are: the
> import keeps "on right diagonal" as a note on moves whose `where` holds no
> diagonal (an allemande, a do si do, a swing), and that note is ignored;
> and a shift "to top" or "to bottom" moves one row. Most of the 21 gains
> use one of these shapes or a sashay read as a shift.
>
> **Next neighbours, whoever they are (2026-12-08)**: an allemande with the
> next or previous neighbours' pairs the dancers the token names, told from
> their original places, on every turn: within the hands four or one
> grouping over, wherever they stand, and refused where neither holds them
> (`fundamentals.md` §10.14, Hudson's ruling). Where reaching one grouping
> over fails it is refused, where it used to fall back to the hands four.
> A chain across or hey after it, and its change-over, follow where it was
> danced, not the count of progressions. Other figures naming these tokens
> still pair within the hands four (not built). Against `rubric` at
> `a06dd727`: 5,075 of 5,865 to 5,080 of 5,866 compiled in scope, 7 gained
> (Half Nelson in the core set, Joseph {Dream Dances version}, Kiss the
> Groom, Mary Loo's Reel, Larry's Listening, Embrace {contradb.com version},
> Wicked Brew), 2 lost (Riding the Waves {contradb.com version}, which
> Hudson excludes, and Star Light), 16 placements moved.
>
> **Next and previous counted from the start (2026-12-06)**: the Caller's
> Box bridge no longer counts a Double's second "N2" role allemande from
> where the set stands; "next" and "previous", like N2 and N3, count from the
> dancers' starting places (`fundamentals.md` §10.14, Hudson's ruling).
> Against `rubric` at `7821c141`: 5,078 to 5,075 compiled in scope (of
> 5,865), none gained, 3 lost (Half Nelson in the core set, Joseph {Dream
> Dances version}, Kiss the Groom: each a Double whose B1 "N2 women
> allemande" now pairs within the hands four), no placement moved.
>
> **A twirl from a ring, and end couples crossing over (2026-12-06)**: a
> California twirl from a ring, where facing is unknown, now ends facing
> away from the ring when the couple is across the set and back in when it is
> on the sides (`taxonomy.md` `california_twirl`, Hudson's ruling). Under the
> faced-out ring reading, an end couple still facing out of the set at an
> unflagged pass through crosses over and faces back in (`fundamentals.md`
> §10.11, from Hudson's positions for Pass the Pie; agent's call). Against
> `rubric` at `9485342e`: 5,072 to 5,073 compiled in scope (of 5,865), 1
> gained (Pass the Pie), none lost, no placement moved.
>
> **Ending in the opening waves (2026-12-06)**: a dance whose first and
> last figures both form short waves is also judged against its expected
> end taken into the opening waves (`fundamentals.md` §10.13). From Hudson's
> note on Ad Vielle; the limit to first and last figures is the agent's
> call. Against `rubric` at `57516b50`: 5,066 to 5,068 compiled in scope (of
> 5,862), 2 gained (Ad Vielle, in the core set, and Soul Reversal), none
> lost, no placement moved.
>
> **Neighbours back home (2026-12-06)**: when a dance with a figure naming
> plain neighbours does not compile any other way, it is run once more with
> such a figure, handed the set one grouping over (as a shift leaves it)
> before any progression, danced back in the grouping the dance started in,
> a couple waiting out at an end crossing over to come back in if the figure
> needs it (`fundamentals.md` §10.12). From Hudson's positions for Song in
> the Night, whose "N1 neighbor swing" after a shift and a star "[with N2]"
> is with the original neighbours; making it a last resort, its limits and
> the end crossing are the agent's calls. Against `rubric` at `c1529562`:
> 5,057 to 5,066 compiled in scope (of 5,862), 9 gained (Song in the Night
> in the core set), none lost, no placement moved.
>
> **Facing out of the ring (2026-12-06)**: when a dance does not compile
> any other way, it is run once more with a ring figure (circle, balance the
> ring, star) danced one grouping over, with the couple each faces, when
> every couple faces out of its ring, as a California twirl leaves them
> (`fundamentals.md` §10.11).
> From Hudson's positions for Sure Shot; reading it from the facing, the
> figures it covers and making it a last resort are the agent's calls.
> Against `rubric` at `0efe0360`: 5,055 to 5,057 compiled in scope (of
> 5,862), 2 gained (both versions of Sure Shot), none lost, no placement
> moved. Pass the Pie, whose twirl then left the facing unknown, still
> refused (it compiles since the twirl entry above).
>
> **A Becket weave can send the end couples out (2026-12-05)**: when a
> dance with a weave does not compile any other way, it is run once more
> with each plain Becket `zig_zag` (no `ender`) re-banding the set as a
> slide does, a couple left alone at an end turning back in and waiting out
> (`fundamentals.md` §8.5.14). From Hudson's positions for Sleepy Sam's Late
> Night Jam; the rule's shape and making it a last resort are the agent's
> calls. Against `rubric` at `31d6ce0c`: 5,054 to 5,055 compiled in scope
> (of 5,862), 1 gained (Sleepy Sam's Late Night Jam, in the core set), none
> lost, no placement moved. Read on every weave it lost four dances.
>
> **Stranded partners rejoin at the ends (2026-12-05)**: when a figure that
> mixes the couples leaves each end row holding two waiting dancers of
> different couples, each with their partner straight along the column from
> the other, a dance that otherwise refuses is run again with those pairs
> trading places to stand beside their partners and nobody left waiting
> out (`fundamentals.md` §10.7.2). User-ruled from Hudson's positions for
> The Law Firm of Rob and Sue; trying it before every figure as a last
> resort, only when every waiting end row is such a pair, clearing every
> waiting mark, and leaving Becket sets out are the agent's calls. Against `rubric` at `19f9f9f2`: 5,051 to
> 5,054 compiled in scope (of 5,862), 3 gained (The Law Firm of Rob and Sue,
> in the core set, and its two alternates), none lost, no progression
> placement moved.
>
> **Reverse Progression Improper (2026-12-05)**: Caller's Box "Duple Minor -
> Reverse progression improper" is now its own formation instead of being
> read as Duple Improper. It starts in the Duple Improper matrix, but the 1s
> travel up and the 2s down, so couple B and the next hands four's couple C
> are next neighbours; a couple waits out at either end crossed, lark on the
> right, as in Indecent, and takes #2 at the top and #1 at the bottom. B
> and C as next neighbours and the crossed ends are user-ruled (Hudson's
> note on Galena: "B and C are next neighbors. Couples wait out on the ends
> Indecent, with the lark on the right and the robin on the left"); the
> Duple Improper start, the 1s travelling up and the end numbers are the
> agent's calls that follow from it, as is the progression oracle's second
> round:
> since couples travel away from their own hands four, a couple that waited
> out comes back in by trading with the couple arriving at its end, so the
> oracle moves the waiting couples too and a round that brings them back
> marks nobody new (`fundamentals.md` §10.3.2, which notes the one shape
> the figures could still disagree with it on). Against `rubric` at
> `62d5bb17`: 5,042 to 5,051 compiled in scope (of 5,862), 10 gained
> (Galena in the core set; Retrograde Rotunda is the one Double), 1 lost:
> Balance and Pass Out (6414), which compiled only as Duple Improper: its
> ricochet hey "[with N2]; face N2" lands each couple with its Duple
> Improper next neighbours, so it is for Hudson's look. Two placements moved
> (Frog Mouth Retro to its arch and dive, Flippin' Stars to its star), and
> two dances that refused now reach a deferred hey (Juicy Themes and its
> alternate), so the in-scope count falls by two.
>
> **A revolving door follows its own steps (2026-12-05)**: the Caller's Box
> import now reads a `Revolving door:` from the steps written under it, the
> centre allemande naming who leads and by which hand and the star promenade
> whom they carry, instead of leaving it at the taxonomy's defaults (role2s
> by the right, dropping off partners). User-ruled (Hudson's note on For All,
> There Exists, Such That: role1s, partners, right); reading each step on its
> own is the agent's call. An importer change in `compendium_core`, ported to
> `main` in its own PR. Against `rubric` at `5231eb35`: 5,031 to 5,041
> compiled in scope (of 5,864), 11 gained (For All, There Exists, Such That
> in the core set), 1 lost: Five Threes Walk into a Bar (19802), whose
> "N1 neighbor star promenade 1/2 (N1R)" then "Men allemande right 1/2" now
> reads as the role1s carrying neighbours, and lands elsewhere; it compiled
> only with the defaults; it is the one corpus door whose centre annotation
> (N1R) does not name the role its allemande does, so it is for Hudson's
> look. No progression placement moved.
>
> **A dolphin hey is a no-op (2026-12-05)**: user-ruled (Hudson: "a full
> dolphin hey is a no-op"); the taxonomy gives it no length, so every one is
> read as full. His ruling for a half dolphin hey (it "swaps the two dancers
> not specified as the who pair") is kept as a comment for a future
> structured figure, at his request. No corpus dance reaches it.
>
> **Diagonal heys (2026-12-05)**: a half hey on a diagonal now dances as the
> diagonal right and left through on that diagonal (landing, progression and
> count), and a full one leaves everyone where they stood, both user-ruled
> (Hudson: "Diagonal half heys work like diagonal right and left throughs.
> Diagonal full heys are (almost always) no-ops"). The Caller's Box
> diagonal-trade reading counts a diagonal half hey as a couples trade on the
> diagonal, carrying both progressions of a Double dance, as Hudson ruled for
> Creme Fraiche. Reading every diagonal full hey as a no-op, and keeping a
> ricochet or another length on a diagonal deferred, are the agent's calls.
> Since its passes are not walked, a diagonal hey's pass list chooses no
> band phase or reach, it leaves no short-wave reading, it does not follow an
> N2 figure one phase over, and the Becket default counts a half one as the
> obvious move (agent's calls). Measured on top of the walk forward below:
> 4,994 of 5,817 to 5,031 of 5,864 compiled in scope (85.9% to 85.8%: 47
> dances that stopped at a diagonal hey are now in scope), 37 gained (Weave
> Me the Sunshine 2537 and Twirling at the Altar 3282 in the core set), none
> lost, no progression placement moved among dances that compiled before.
>
> **A walk forward to N2 places the progression (2026-12-05)**: in the N2
> reading, "Walk forward to N2" (a `pass_through` the import notes `to n2`, inside a container too)
> is read as "face N2" is: the walk ends facing the next neighbours, so it is
> the progression. The agent's call, from Hudson's note on Mountains in Sunny
> Windows (9935), whose swing after its pass through along is still with the
> original neighbours. Measured on top of the end trade below: 4,993 to 4,994
> compiled in scope (of 5,817), Mountains in Sunny Windows gained (core set),
> none lost, no other placement moved.
>
> **An end pair trades before an earlier figure (2026-12-05)**: when a figure
> refuses, the end-effect retry now also tries, from each earlier figure in
> turn, trading a pair that stood out at an end there, whatever the error
> names (`fundamentals.md` §10.7). The agent's call, from Hudson's note on
> The Baby Jo (18736), whose end pairs must cross before the shadow
> promenade. Measured on top of the courtesy turn below: 4,986 to 4,993
> compiled in scope (of 5,817), 7 gained (The Baby Jo in the core set;
> Surfing on the Waves 15322, Molly On The Shore 16120, Arborland 19255,
> Carousel 2657, December Joy 2666, Swing and Shift Left 3245), none lost,
> no progression placement moved, and no dance that compiled before gained
> a trade. It is the last resort, made only once every other retry has
> failed: made with the others, it moved Wave Goodby to Winter (7280) and
> Good Omens (8171) from their N2 placement to the last figure, and gave Do
> Re Mi Re Do (18913) two trades it does not need.
>
> **A courtesy turn ends facing in, the lark on the left (2026-12-05)**: a
> standalone `courtesy_turn` no longer always swaps the couple and reverses
> their facing. Each couple keeps its two cells and ends facing in, the
> turner (the lark, unless `whom` says otherwise) on the left, so it trades
> only when the turner started on the right. User-ruled (Hudson's note on The
> Quilting Frolic). The agent's calls: reading "in" as `star_through` does; a
> same-role couple faces in too, trading only when it began facing out; the
> rigid wheel stays for a couple with no "in"; a clockwise turn is the
> mirror, its turner the robin, on the right, so the lark still ends on the
> left by default. Measured on top of the retry below: 4,980 to 4,986 compiled in scope
> (of 5,817), 6 gained (The Quilting Frolic in the core set), none lost, no
> progression placement moved.
>
> **A refusal further on is retried from an earlier short wave (2026-12-05)**:
> when a figure refuses, the compiler now also dances on from the reading of
> each earlier figure that has one (an allemande's or shoulder round's short
> waves, a hey's, a centre swing's Spin Orbit flip, a pass through's side
> lines), in order, as it already did when a dance lands elsewhere; before,
> only the figure straight before the refusal was read. Hudson's note on
> Missing Duck asked that its women's allemande ½ get the same short-wave
> retry as 1 and 1½; that allemande's reading is needed two figures later, at
> the slide, so reaching past the figure straight after is the agent's call.
> Against `rubric` at `423a2d65`: 4,972 to 4,980 compiled in scope (of
> 5,817), 8 gained (Missing Duck in the core set), none lost. Three compiling
> dances now place their progression elsewhere, because a placement the
> Caller's Box bridge tries earlier now compiles: Castle Novo (15054), from
> the allemande to the do-si-do after it; Joel and Louise 30th Anniversary
> (4343), from the hey to the slide, so it no longer needs the "~" reading;
> and Sweet and Sour (6396), from one allemande to the next.
>
> **A comma pass list counts its passes too (2026-12-05)**: the Caller's
> Companion form `Square through (NR, PL, NR)`, with no count, reads as the
> `;` list does: a square through three with the listed dancers and hands and
> no balance. User-ruled (Hudson, answering the Out of Bounds follow-up); a
> comma list with no count that does not decode is kept as the note but not
> counted, and `without hands` still needs a count (agent's calls). An
> importer change in `compendium_core`, ported to `main` in its own PR.
> Against `rubric` at `7273833b`: 4,972 compiled in scope (of 5,817), none
> gained, none lost, no progression placement moved; the corpus has no such
> line, since Caller's Box writes its lists with `;`.
>
> **A square through's pass list counts its passes (2026-12-05)**: the
> Caller's Box import reads `Square through (NR;PL;NR)`, which states no
> count, as a square through three with the listed dancers and hands and no
> balance, instead of the default square through two with a balance.
> User-ruled (Hudson's note on Out of Bounds); only a list with hands is
> read so (agent's call); an importer change in `compendium_core`, to be
> ported to `main` in its own PR. Against `rubric` at `b1467648`: 4,971 to
> 4,972 compiled in scope (of 5,817), 1 gained (Out of Bounds, in the core
> set), none lost, no progression placement moved. Outside the Box, whose
> `(6) Square through (N0L;PR;N0L)` now reads as three passes with the
> previous neighbours and partner, compiled before and still does.
>
> **The end robin joins the centre wave at a change-over (2026-12-05)**: in
> a role allemande ending in a wave (¼, ¾, 1¼, …) that turns pairs across into a centre wave, and is
> (or is part of) the figure flagged as the progression, a dancer of that
> role waiting out at an end steps into the centre of their row beside the
> wave, so the change-over brings them back in there, and a `shift` never
> steps a dancer into a row where anyone waits out (`fundamentals.md`
> §10.2.4). User-ruled (Hudson's positions for One Fish, Two Fish, Right and
> Left Through Fish: the end robins join, "like Mary Cay's Reel or Maid
> Marian's Fancy", and the larks stay out of the end rows); limiting it to the flagged figure is the agent's call
> (on every figure, Cut to the Jack's out lark joined the men's 1¼ wave and
> never left it). Against `rubric` at `e752b2c9`: 5,041 to 5,042 compiled
> in scope (of 5,864), 1 gained (One Fish, Two Fish, in the core set), none
> lost, no progression placement moved; the shift rule alone changes no
> dance's outcome or placement.
>
> **A shadow roll away keeps the shadows' grouping (2026-12-04)**: a
> `roll_away` with the shadows, danced one band phase over because that is
> where they stand, leaves the set in that phase, so the next figures are
> danced with the couples it made (`taxonomy.md` `roll_away`). From Hudson's
> note on Roadkill; limiting it to the roll away is the agent's call.
> Against `rubric` at `dd068262`: 4,885 to 4,898 compiled in scope (of
> 5,816), 13 gained (Roadkill and its alternate, Where Will I Be and its 2010
> alternate, six Dar Trek Voyager versions, Whitewater, Whitewater Roll,
> Janet's Journey A), none lost, 2 in the core set.
>
> **Heys, weaves and "finish proper" come from fields, not notes
> (2026-12-29)**: on Hudson's ruling that figure notes are free text and not
> an input to rely on, the Caller's Box import now writes what the bridge read
> from five notes: a half hey of three passes ending "face N2" is
> `lessThanHalf` with a `meetTarget`, a whole hey ending "face N2" keeps its
> length and takes the target (taxonomy v42), a weave the line that ends
> "form two-faced line" has the `allemande` ender, one of two legs ending "to
> partner" has `places` and `destination`, and a swing that ends "finish
> proper" has `endFacing: up`. The bridge no longer reads those notes, nor
> a swing's "face up", which the import has written as `endFacing` since
> 2026-12-12. A dance imported before keeps the note, and importing it again
> fills the fields *(user-ruled 2026-12-29; rejected: a one-time pass over
> stored dances, and going on reading their notes)*. Measured against `main`
> at `284e938c3` over the mirror less its "Random Dances" records: 5,468
> compiled before and after, none gained or lost. One dance changes its
> failure: Firefly Pedicabs (14434), whose weave is now two places and
> deferred. Read as the import of `284e938c3` left them, 26 dances that
> compile stop compiling until imported again (Boys from Brooklyn, 13694,
> among them), and with swings' "face up" still a note, as before
> 2026-12-12, nine more.
>
> **Nor are "backwards" on a hall figure and a star promenade's centre pair
> (2026-12-29)**: the bridge read both from the notes of older imports, and no
> longer does *(user-ruled 2026-12-29)*. The import writes `facing` and
> `center`/`centerHand`. Against `main` at `663441230`, over the same mirror,
> no dance changes its outcome (5,468 compile). With "backwards" still only a
> note, as imported before 2026-12-26, six dances stop compiling until
> imported again (1013, 10140, 19388, 5373, 5397, 891). With the centre pair
> only a note, as imported before taxonomy v41, five would (10221, 10821,
> 15350, 2716, 7585); the app's one-time pass for v41 has already moved that
> note into the fields where it was the figure's whole note.
>
> **Five simple gaps, and a crash (2026-12-29)**: built at the maintainer's
> request are the English country dance figures that end in place (`ecd_set`,
> `ecd_turn_single`, `ecd_honor`, `ecd_clap`, `ecd_siding`), a `balance` in a
> stated shape, a `petronella` to the left or of any number of places, a
> `pass_through` across by the ones or the twos alone, and a
> `forward_and_back` outside long lines that goes back (`taxonomy.md` has
> each; its limits are the agent's calls). A wave whose pairs each share a row
> settles by its facing, which fixes the only two crashes (541 and 19639;
> `fundamentals.md` §8.5.4). The change is later than the measurement above, so
> the tables do not count it. Against `main` at `12237b7fb`, over the mirror less
> its "Random Dances" records: 5,468 of 6,414 to 5,653 of 6,691 compiled in
> scope (85.3% to 84.5%; the rate falls because 277 dances that were deferred
> came into scope), 185 gained (the two crashes, and five in the core set:
> 522, 2049, 10326, 11665, 19723), none lost. Of the other 167 dances no longer
> stopped by one of the five, 73 stop at another deferral, 72 refuse at a
> later figure and 22 end elsewhere. Possums in the House (12373), in the core
> set, is one of the 72: its partner swing after a petronella from a diamond
> finds other pairs.
>
> **Mirror figures (2026-12-29)**: at the maintainer's request, `mirror` is
> read on every move taxonomy v41 gives it to. A mirror `allemande`,
> `do_si_do`, `shoulder_round` or `mad_robin` turns its two pairs opposite
> ways (`taxonomy.md`, "Mirror turns"; `fundamentals.md` §8.5.20), and a
> mirror `pass_through`, `pass_by` or `pull_by` ends where the plain one does.
> The rules are the agent's calls. The change is later than the measurement
> above, so the tables do not count it. Against the entry above, over the
> same mirror: 5,653 of 6,691 to 5,703 of 6,761 compiled in scope (84.5% to
> 84.4%), 50 gained (five in the core set: 4999, 10398, 13773, 18021, 18064),
> none lost. Of the other 34 dances no longer stopped by a mirror, 14 stop at
> another deferral, 16 refuse and 4 end elsewhere; only two (10419 and 15010)
> refuse at a mirror figure, whose next neighbours are not where it needs
> them.
>
> **Who raises the hand comes from the ender, not the note (2026-12-23)**:
> `rightHandHigh` is the lark's and `rightHandHighRole2` (CallersCompendium
> taxonomy v42, #3191) the robin's, on Hudson's rulings; the Caller's Box
> bridge no longer reads the raiser from the figure's note (`fundamentals.md`
> §10.17). The change is later than the measurement above, so the tables do
> not count it. It was not run on the mirror. It was run on the 64 records The
> Caller's Box's own figure search returned that day with a man's or woman's
> "right hand high and left hand low || … turn alone" line, against `main` at
> `fc815ce9d`: 39 compile before and after (29 of 48 naming a man, 10 of 16
> naming a woman), and no record changes outcome.
>
> **A roll away where one dancer stays put is deferred when it comes
> through the bridge (2026-12-23)**: the import reads "Partner roll away (M
> roll R, W stay put)" as a `roll_away` whose `halfSashay` is false, and the
> parser defers that figure, since the compiler does not model where the
> rolled dancer goes (`taxonomy.md`, `roll_away`). But the parser takes a
> bare `false` for the default a build before taxonomy v41 stored, and
> tells a stay put by the marker core's figure codec stores beside it,
> which the bridge did not write. So every such figure in a Caller's Box
> record, or in a dance stored in the app, was danced as an ordinary roll
> away, a trade. The bridge now writes the marker *(user-ruled 2026-12-22:
> "Carry the marker, accepting the one lost compile")*. The one dance is
> Pumpkin Spice Madness (15045), which compiled with its stay-put roll
> aways danced as trades. In the app it read as working if its last figure
> is the progression; it now reads as one Rubric cannot check yet. It is on
> the Seattle core list, marked there as passing; the choice was put to
> the maintainer before that list was matched to the corpus, so it did not
> say so. Measured against `main` at `95773a6bd`: 5,436 to 5,435 compiled,
> and 6,373 to 6,355 in scope, so the rate goes from 85.3% to 85.5% by the
> denominator while a compile is lost. 23 runs differ, all now deferred at
> the roll away: 15045; four that ran and landed elsewhere
> (9678, 11807, 17895 and 18964); thirteen refused in scope at a later
> figure (3623, 6173, 7607, 14641, 15227, 15274, 17758, 17937, 18642,
> 18997, 18998, 19614 and 20111); and five that were already deferred at
> another figure (3367, 7345, 7346, 8037 and 13888). None is gained. Three
> of the 23 are in the core set: 15045, and Secret Weapon (3623) and La
> Grande Voyage (15227), which the list marks excluded. The core set goes
> from 679 compiled of 701 in scope to 678 of 698, and leaving out the
> excluded ids from 672 of 679 to 671 of 678; the seven that do not compile
> are the same.
>
> **Short waves: the Gravitational Wave Detector, and a pass through out of
> short waves (2026-12-04)**: `form_short_waves` whose stated centre the set
> does not give re-checks each hands four with one side of the set, or both,
> trading rows, every dancer keeping their side and moving one row; and a
> `pass_through` along the set from short waves keeps the wave's columns, so
> it lands in short waves with the couple beyond, the compiler retrying the
> side-line reading when that fails (`fundamentals.md` §8.5.10, §8.5.11).
> Both user-ruled (Hudson on Summer of '94 and Serendipity), as is trading
> rows for every short wave and for a one-role slide's own wave (Hudson,
> 2026-12-04); the other details are the agent's calls. On `7f6e3804` against `rubric` at `ac36ed41`: 4,843 to
> 4,885 compiled in scope (of 5,820; 5,816 after), 42 gained, none lost, 7 in
> the core set.
>
> **Same-role swings in the centre, and the Spin Orbit Decoupler
> (2026-12-03)**: a `role1s` or `role2s` swing is danced in the centre of the
> set, from one side, across or diagonally, each dancer returning to their
> own place; when the next figure refuses or the dance lands elsewhere, the
> compiler retries with the two of each pair in each other's place
> (`fundamentals.md` §8.5.9, `taxonomy.md` `swing`). Both are user-ruled
> (Hudson on Fool Around for Lori); the details are the agent's calls.
> Against `rubric` at `e02ca3dc`: 4,811 to 4,824 compiled in scope (of
> 5,821), 13 gained, none lost, the core set unchanged; 8 from the centre
> swing alone and 5 needing the Decoupler. No compiling dance changed.
>
> **A group's slide alone, and a full hey's wave (2026-12-03)**: a
> `rory_o_more` whose `twoPlaces` group is named, where everyone sliding
> would step a dancer off the grid, is danced as that group's slide alone,
> the wave's centre pair passing each other ("Men slide right (past M)"),
> when everyone slides, every facing is settled and the pair slide toward
> each other;
> and a centre-opening full `hey` now has a short-wave reading, its inner
> pair as the centres (`taxonomy.md` `rory_o_more`, `fundamentals.md`
> §8.5.8). Both are the agent's calls, from Hudson's go-ahead on "slide
> right (past X)"; the user-ruled Rory reading is still tried first.
> Against `rubric` at `8866d1ee`: 4,784 to 4,800 compiled in scope (82.2%
> to 82.5%), 16 gained (three in the core set: Rick O'Shay's Hay, The Queen
> Bee and Catch Me if you Can), none lost; 13 from the Rory reading, 3
> (Rick O'Shay's Hay and both Queen Bees) needing both. One compiling
> dance, Pull a Fast One (6910), moved its assumed progression from the
> hey marked "~" to the next-neighbour placement, through the full hey's
> reading.
>
> **One role's slide (2026-12-03)**: Hudson's note on Renewal (10679):
> "Women slide right (past W)" after a balanced wave is the women passing
> in the centre while the men stay put. He chose to record it as the role's
> Rory O'More (`who: role2s`) rather than `twoPlaces`, so the import now
> writes `who`. `rory_o_more` with a role `who` trades the role's two
> centres and refuses otherwise, and forms that role's wave from the side
> lines (`taxonomy.md` `rory_o_more`). The import now carries a balance's
> hands back to a short wave formed at the end of the previous phrase
> (Hudson, 2026-12-03: read the stated hands rather than guess), and a
> refusal after a whole-turn allemande is retried from the reading of the figure before it
> (`fundamentals.md` §8.5.8); these are the agent's calls. Against
> `rubric` at `b85777f9`: 4,825 to 4,826 compiled in scope (of 5,821), 3
> gained (Renewal, in the core set, Angle of Incidence and The See Saw
> Surfer) and 2 lost (Kindred Spirits {no neighbor swing} and Sliding
> Waves). Both lost dances form their wave in the phrase before its
> balance, and Rubric's wave there disagrees with the hands the balance
> states; they compiled only while those hands were dropped Hudson chose
> (2026-12-03) to carry the hands for every wave anyway.
>
> **A shift in a meanwhile reads its starting facing (2026-12-03)**: in a
> `meanwhile`, a `shift` part's `left` and `right` are now read from the way
> each shifter faced when the meanwhile began, not from a facing another part
> gave them. Hudson's note on Maid Marian's Fancy asked why its "N2 women
> allemande left 3/4 || Men shift left" failed where Mary Cay's Reel's did
> not: the women's ¾ turn from their hold re-faced the men beside them along
> the set, and the shift then had no reading for "left" (Mary Cay's shift
> shares a meanwhile with the women's first allemande instead). Reading the
> starting facing is the agent's call. Against `rubric` at `dfcb6ad4`: 4,777
> to 4,784 compiled in scope (of 5,820), 7 gained (Maid Marian's Fancy, The
> Handmaid's Tale, For David, Triptoflurry, David K's Reel, Reeling Him In,
> One-Third Century Reel, every one an N2 allemande beside a shift), none
> lost. In Maid Marian's Fancy the men still stay where they are, by fuzzy
> travel, because they stand beside the women's wave.
>
> **Multiple progressions placed in full (2026-12-03)**, from Hudson's
> positioning-sheet answers on three Double dances. The N2 reading now
> places a Double dance's last progression, when no farther neighbour marks
> it, on the hey marked "~" or else the last figure; a multiple progression
> tries the N2 reading first when it places every progression; a multiple
> progression with one "face next" figure per progression progresses on
> those figures; and a flagged Becket `petronella` sends an end pair of two
> couples' dancers out where it stands, to come back traded beside their
> partners (`fundamentals.md` §10.2.3). All four were the agent's calls
> (ratified by Hudson 2026-12-03) generalising Hudson's positions for A Dance for Rose 2, Rory O'Most and
> Pigtown Petronella (`implementation.md` §10.1). Against `rubric` at
> `8866d1ee`: 4,784 to 4,793 compiled in scope (of 5,820), the core set
> from 595 to 597 (`diagnostics/core-ids.txt`), 9 gained (Pigtown Petronella
> in the core set and its variant, 500 Miles, One Step at a Time in the core
> set, Passers By, Midsummer Nightmare, The Teaser, A Rock in the Storm,
> California Star Boxing Flea, Airdance), none lost. The placements of 206
> compiling Double and Quadruple dances moved or gained a later flag. The
> Second Ring and its blues variant, and Pigtown Breakdown, have two "face
> next" petronellas too and still fail.
>
> **A ricochet hey's second pass stays on its own side (2026-12-02)**: a
> centre-opening `hey` whose first centre meeting ricochets (`rico1`) is now
> checked as passing the end dancer on each centre dancer's own side, not the
> far one, when its `pass2` anchor is linted. Warnings only; the weave is
> unchanged. Hudson asked for the ricochet hey's placement to be inspected;
> the placement itself held up (dancing the Caller's Box's three-pass
> ricochet, stopping at the ricochet, lost 34 dances and gained none;
> swapping which pair each flag suppresses lost 20 and gained 1), so the
> change is to the lint only, and it is the agent's call. Against `rubric`
> at `46aa9c5b`: 4,777 compiled in scope before and after; the
> misdescribed-second-pass warning falls from 104 to 42 across the corpus,
> cleared from 59 dances and newly raised on 1 (Bobbing for Isaacs); Chili
> Rubbed Contra keeps its one warning, now naming a different pair.
>
> **Shoulder rounds and heys leave short waves too (2026-12-02)**: the
> short-wave retry (`fundamentals.md` §8.5.8) now also reads a
> `shoulder_round` that is not a quarter, and a `hey` whose last pass is in
> the centre, counting a centre-opening half hey as the Caller's Box's three
> passes ("WR;PL;MR"); and a shoulder round ¼ or ¾ from a wave on its
> shoulder side turns rigidly from there, as an allemande does (§8.5.7).
> From Hudson's notes on New Suspect Reel, Cha Cha Chatham and The Two
> Gypsies. Hudson ratified the shoulder round's turn (always on) and a
> moved-on hey having no reading; the ricochet walk and reading from the
> settled set are the agent's calls. Against `rubric` at `261af727`: 4,753 to 4,777 compiled in
> scope (81.7% to 82.1%), 24 gained (one, Coppertunity Knocks, through a
> ricochet hey's reading), none lost, the core set unchanged. Two
> compiling dances moved their assumed progression to the last figure: A
> Dance for Rose 2 (12615) and Rory O'Most (17848).
>
> **N2, N3 and N4 counted from original places (2026-12-02)**: after a
> progression a distance figure travels the distance left, but the couples
> it meets must have started the named distance apart (user-ruled; the
> check used to compare the distance left). Measured against `rubric` at
> `3a64ef83`: 4,660 to 4,678 compiled in scope (80.0% to 80.4%), the core
> set from 597 to 599, 18 gained (The Round Trip, Do Re Mi Re Do, the three
> Touch and Go versions among them) and none lost. Two dances now reach a
> deferred diagonal hey and leave scope. Ten compiling dances changed their
> assumed progression, most back to the N2 reading they had before end
> crossing became a plain pass (Alex is an Aries, Epiphany, both Four Have
> Sprung versions, Not So Fast!). Also checking figures with nothing left to
> travel lost 83 and was not taken (agent's call).
>
> **The Ring of Power (2026-12-02)**: a reach leaves the dancers in the
> ring it found, and a pass through along the set walks them into the
> other one, so the figures between are danced there (`fundamentals.md`
> §10.9; user-ruled from Hudson's positions for The Hobbit and Elevenses,
> and named by him). A retry over the whole dance, like end crossing. Under
> it an across chain or hey after a reach is not moved one phase over, and a
> fold refuses a progression that leaves a hands four holding two 1s or two
> 2s couples (both the agent's calls, from review: Paper Lantern and three
> more had compiled that way). Measured against `rubric` at `986c7571` for
> the whole change (end crossing as a plain pass, the waiting-out skip,
> reaching pass throughs and the ring): 4,628 to 4,660 compiled in scope
> (79.5% to 80.0%), the core set from 592 to 597, 38 gained and 6 lost (both
> Sure Shots, Pass the Pie, Request and Receive B, A Moment in Time,
> Salutation {alternate}, all on the positioning sheet), no crashes. The two
> whole-dance retries gain 43 and lose none against the same code with both
> off. Four compiling dances moved their assumed progression: three through
> the reaching pass throughs (Air Dance {double progression version}; Dance
> One, Pass Two; Right & Left Reel) and one, Not So Fast!, through the
> retries, from the hey marked "~" to the last figure.
>
> **Indecent starts with the 2s improper, and a turn alone before an N2
> right and left through progresses (2026-12-02)**: two of Hudson's
> failure-sheet notes of 2026-11-25. Caller's Box's "Duple Minor - Indecent"
> was read as Duple Improper, with a warning. It now has its own start, the
> 1s proper and the 2s improper (Circular Logic note), each couple crossed
> for its Duple Improper facing, and an end couple stands crossed at either
> end as that start does (the agent's calls). Of the corpus's 136 Indecent
> dances, the in-scope failures went from 69 to 16. The `compendium_core`
> import read "Right and left through with neighbor N2" as a plain
> `right_left_through` and dropped the N2; it now keeps it as the note
> `with N2` (the agent's call), so the next-neighbours reading places the
> progression on the figure before, the turn alone in Portland Reel and The
> Eighteenth of January (Hudson's notes on 11179 and 11480). Measured
> against `rubric` at `83600a24`: 4,678 to 4,747 compiled in scope (80.4% to
> 81.6%), in-scope core failures 78 to 76 (Rhyme or Rhythm, Slam Poetry), 71
> gained (55 from the start, 16 from the note, Contra Madness among them) and
> two Indecent dances lost, which had compiled from the Duple Improper start:
> Passing Through (10637, now lands elsewhere) and Epiphany (18953, now
> refused at its partner swing).
>
> **An Indecent Becket starts with each couple crossed (2026-12-22)**: a
> Caller's Box "Duple Minor - Becket" record whose formation detail reads
> "Indecent becket" was read as a plain Becket. On Hudson's ruling to read it
> strictly, it now has its own start (`fundamentals.md` §9), the Becket one
> with each couple's lark and robin in each other's places, and the plain
> Becket start is not tried as well, nor is the Swingline Stapler. The bridge
> reads the word from the formation's free-text detail, and an end couple
> stands crossed at either end and comes back into its line crossed (the
> agent's calls). Of the corpus's 22 such records that reach the compiler, 20
> are in scope: 2 of them compiled before and 13 do now. Measured against
> `main` at `3ba2df2fe`: 5,356 to 5,367 compiled of 6,418 in scope (83.5% to
> 83.6%), 12 gained (Contradiction, 2662, among them) and one lost that had
> compiled from the plain Becket start, Maggie Brown's Favorite (12760, now
> lands elsewhere: its last figure, "Men orbit clockwise 7/8", arrives as a
> whole orbit, so each couple ends normalized where the start has it crossed;
> that this is the cause is the agent's reading).
>
> **Neighbours counted after the opening progression (2026-12-22)**: a
> record that opens with its progression may number its neighbours from the
> ones that progression brings, so that its N0 is the neighbours the dance
> started beside and each number is one lower than Rubric counts it from the
> starting places. On Hudson's ruling to read such numbers one higher "only
> for dances that open with their progression", a Caller's Box record that
> did not compile as written is read once more with every numbered neighbour
> one grouping further on, where the reading's first figure is its
> progression, and kept only if it compiles, with the warning
> `neighboursCountedAfterOpening` (`fundamentals.md` §10.18; where it is
> tried, what counts as opening with the progression, and the warning are
> the agent's calls). A stored dance, and so the app's check, is not read this way
> (agent's call; whether it should be is open). Measured against `main` at
> `b70e626c`: 5,367 to
> 5,379 compiled of 6,418 in scope (83.6% to 83.8%), 12 gained and none
> lost: Oil Cake (6905), Uncle Fred's Contra (7301), Gateway to Julian #1,
> its alternate and #4 (11408, 11409, 11418), Doubling Back (13799), Warren's
> Roadhouse Reel (14561), A Quarter More or Less (14662), Bicycle (16006),
> Time For a Change (18672), Nothing Burger (19440) and Terpsichore
> Celebrations (19555).
>
> **A couple ahead of the other pair keeps the middle of the line
> (2026-12-22)**: a hall figure's gather stood a couple that had swung in
> its own row in the middle of the line only when it stood behind the other
> pair, facing them (the entry of 2026-11-23). Standing ahead of them,
> facing away, as the ones do when they swing after a neighbour swing has
> left them in the lower row, it now keeps the middle too, and the other
> pair takes its ends (`taxonomy.md`, `down_the_hall`; agent's call, from
> the Caller's Box records that state their line's order, which is still not
> read). Measured against `main` at `14039b302`: 5,379 to 5,387 compiled of
> 6,418 in scope (83.8% to 83.9%),
> 8 gained and none lost: Polar Fleeced (5947), Dance of the Nightingale
> (15416), Brother Mule Boogie (15421), David's Contra #2, #3 and #5 (17774,
> 17775, 17777), Ray's Ribs (17792) and A Pocketful of Pumpernickel (17964).
> June Cold Spell (15343) and its original version (12617) still compile, by
> another reading; 12617's is one in which the twos stand behind the ones
> and take the middle, so its stated lines still disagree there. Stepping
> each dance through as first read, of the 586 lines down the hall whose
> order a record states, 517 now stand as stated, where 505 did.
>
> **A Becket couple that goes round the end in the lines takes its new
> number (2026-12-22)**: a Becket dance that progresses on diagonal chains
> can take a couple round an end without its ever standing across the end
> row. Its progression was then held and never finished, and the couple kept
> the number of the line it had left; the dance still compiled, because 1/2
> numbers are not judged (`fundamentals.md` §10.17). Hudson chose to fix each
> route by which a number goes wrong where it happens. While a progression
> is held, a Becket couple standing at an end in the line its number does
> not name now takes that line's number; the held progression itself is left
> as it was. A dance that then does not compile is compiled once more with
> those numbers as danced, and that run is kept if it compiles, so the rule
> costs no dance (`fundamentals.md` §10.2.5; the rule, reading it off the
> hands fours, only while a progression is held, leaving the hold alone and
> the last resort are the agent's calls). Measured against `main` at
> `33710375b`: 5,387 compiled of 6,418 in scope before and after, none
> gained and none lost; one dance block differs, Erin's Encore (15071),
> which lands elsewhere where it was refused. With only an exact end
> accepted for the whole run, 5,360 to 5,369, none lost: of the 27 dances
> that compile only because numbers are not judged, nine now end with every
> number right (236, 6054, 6984, 9734, 13706, 14006, 14639, 15801, 18425).
> The corpus run sees each dance only with the progressions the import
> guessed, so the app's own check (`verifyDance`) was also run, with the
> rule and with the numbers as danced, over every placement of as many
> marks as the dance has progressions, on each Becket CW or CCW record
> whose figures all import as structured figures: 27,133 placements of
> 2,245 records, a couple renumbered in 1,476 of them. No placement that
> verified stopped verifying and none started to; six failing placements in
> four records (1195, 11013, 6874, 15071) now land elsewhere where a figure
> was refused. Measured the same way and not built: finishing the held
> progressions with the renumbering lost 19 verifying placements in six
> dances; the rule without its last resort lost 14 in three (Chain Bridge,
> 14932; Bubba's Dance, 1564; Bubba's Dance #2, 1565): in the two traced
> (14932, 1565) a right number lets the distance check refuse a couple that
> has gone round the corner of the set; reading the set after every figure,
> with no last resort, lost 35 in four.
>
> **The Swingline Stapler's expected end no longer crashes a Double dance
> (2026-12-22)**: under the Stapler the expected end is the progressed lines
> of four (user-ruled 2026-12-04, Hudson; `fundamentals.md` §10.10), which
> `compile` works out as the plain start progressed and then taken into its
> lines. It did that, but first handed the stapled line itself to the
> progression criterion and threw the result away. From a line the ones
> swing into facing down (or the twos facing up), the criterion's second
> round puts two dancers in one cell, so on a Double dance the compiler
> threw as soon as a reading's figures all ran: Penguin Quits! (2109), the
> one crash in the corpus. The stapled line is no longer handed to the
> criterion. Measured against `main` at `fcaa53b7d`: 5,425 compiled of 6,459
> in scope before and after, none gained and none lost; one dance differs,
> Penguin Quits!, which is now refused at its N2 swing where it crashed, so
> no dance crashes. The core set's counts do not change.
>
> **A pass the ocean with numbered neighbours covers the distance once
> (2026-12-22)**: "Pass the ocean" then "Balance wave of four (N2R,WL)"
> arrives as one `pass_the_ocean` with `sides: nextNeighbors` (or
> `thirdNeighbors`, for "N3R"). The figure stepped out to the hands fours it
> is danced in and then handed the set to its wave step, which took the
> whole distance again from no progressions: at an odd distance it stepped
> out a second time and formed or checked the wave in the wrong hands fours,
> and at an even one it refused the couples as not yet arrived. That
> contradicted the distance rule (`taxonomy.md`, "The distance sets are
> absolute"): a figure covers the distance to its neighbours once, and after
> the progressions that brought them it is danced in place. The wave step
> now has nothing left to travel. Measured against `main` at `4fb34f1ac`:
> 5,425 to 5,428 compiled of 6,459 in scope, none lost. Rum Raisin (19752)
> and two more (6400, 9626) now compile; Swap to Wave (14033) gets past the
> figure and lands elsewhere, and Prodigal Partner (6114) is still refused
> there, for another pair. Six dances that already compiled now do so with
> the progression assumed earlier (16104, 19773, 6188, 6292, 6401, 8010). In
> each, the reading that puts the progression where the named neighbours
> arrive is tried first and was refused at this figure, so the dance
> compiled on the reading that assumes it at a later figure, and only
> through a whole-dance retry; the first reading now compiles, without one.
> No other run differs in outcome, detail, deferral, assumed progression or
> warnings. The core set's counts do not change.
>
> **A chain's courtesy turn ends on the side of the pull-by hand
> (2026-12-02)**: from Hudson's Summer Time Reel note (11551) of 2026-11-25.
> A chain used to swap the chaining dancers and leave the turners where they
> stood. Now each chained dancer ends beside whoever courtesy turns them, on
> the right after a right-hand chain and on the left after a left-hand one,
> both facing into the set. Measured against `rubric` at `01ed9dca`: 4,747
> to 4,753 compiled in scope (81.6% to 81.7%), 20 gained (Summer Time Reel,
> four Weathervanes, three Merry Dance versions, Jackson Four and more) and
> 14 lost. Thirteen of the lost dances have a Caller's Box "Ladies chain ...
> (along the set)", which the import reads as an across chain (most are
> Sicilian circles, read as Duple Improper); they had compiled through that
> misreading. The fourteenth is Carried Away (214), a Becket diagonal chain
> to the shadow, now refused at a later next-neighbours swing.
>
> **The dancer who chains to a waiting couple waits out there
> (2026-12-22)**: on a diagonal chain a couple waiting out at an end takes
> part (user-ruled 2026-11-23), and its chaining dancer trades with one
> from the set. The waiting-out mark went into the set with her, so the end
> row stopped being a waiting row and the figures after it were danced in
> hands fours one row out. The maintainer ruled that the dancer who chains
> to the waiting couple is waiting out afterwards *(user-ruled 2026-12-22;
> `taxonomy.md`, the `chain` entry, quotes the question and the ruling)*.
> It is built as the mark staying with the place on a diagonal, so the one
> she trades with is back in the set and nobody's number changes in the
> chain *(the agent's reading of the ruling)*. The corpus does not test
> that reading: a build that leaves the dancer she trades with marked gives
> the same result for every record. Measured against `main` at
> `bfc68055e`: 5,428 to 5,436 compiled of 6,459 in scope, none lost. Now
> compiling: The Second Ring (10722) and
> its blues variant (10929), Chain the Triangle (10948), Chain the Right
> Triangle (10949), The Vicar's Machine Gun (12225), Swing Fever {alternate
> B2} (18910), Carried Away (214) and Daisy Chain (222). The first two and
> The Vicar's Machine Gun compile with no warning but their assumed
> progressions. The other five carry a warning from the ends or from a
> retry: an end couple changed over (10948), an end-effect swap (10949,
> 214), a shadow-phase retry (18910), and for Daisy Chain a held
> progression left unfinished and an anchor mismatch. Five more still fail,
> in another way: Ragtime Annie Reel (10098), the dance the 2026-11-23
> ruling was made on, ran and landed elsewhere and is now refused at its
> partner swing; Associate Reel (1053) gets past a refused allemande and
> lands elsewhere; The Pantomine Dance (16616), Star Light (2685) and
> Maginel's Mushroom Makeover (6100) are refused as before, for another
> pair or at another figure. Roger's New Contra (16510) still lands
> elsewhere, and its anchor-mismatch warning names another pair. No other
> run differs in outcome, detail, deferral, assumed progression or
> warnings. The Judge (1789), which the ruling names, compiles as it did:
> as this compiler reads it, nobody is waiting out when its diagonal chain
> is danced. The core set's counts do not change.
>
> **A dance whose record says it does not progress is out of the scope
> (2026-12-23)**: a record whose progression is `None` was refused as a
> progression this compiler does not read, and counted in scope. The
> maintainer ruled on 2026-12-22 that such a dance is dropped, not checked
> ("just drop a dance that doesn't progress"), and then, of the options
> put, to "Change the harness so they are out of scope". The harness now
> reports it as `noProgression`: not checked, and outside the scope. Giving
> it an outcome of its own that is not a deferral, and counting there every
> such record that is not stopped before it is parsed, are the agent's
> calls (`implementation.md` §15). Measured against `main` at `0e9577853`:
> the scope goes from 6,459 to 6,373 dances with 5,436 compiled before and
> after, so the rate goes from 84.2% to 85.3% by the denominator alone: no
> dance compiles that did not. That passes the 85% that ADR 008 §6.2 first
> set as its goal, which the maintainer replaced with the core-set bar
> (amended there 2026-12-13); it is not progress in the compiler. 86
> records move from unsupported to `noProgression`: 80 virtual dances and
> 4703, 5918, 14292, 16774, 18773 and 19073. Push Me, Pull You (14292),
> the test fixture, is the one its source marks as broken ("Doesn't
> progress."), and the one duple minor among them. No other run differs.
> The other 220 records with that progression supplied no figures (27),
> have a figure
> left as free text (192) or, for Moon and Stars Circle (4675), a promenade
> the import could not place, and are counted there as before. 13 of the 86
> name an English country dance move, which is deferred in a dance that
> progresses; they are counted as `noProgression`, since building the move
> would not bring them into scope. What the app says of such a dance was
> unchanged by this (agent's call); it has since been given a reason and a
> sentence of its own (`implementation.md` §15). None of the 86 is in the
> core set, whose counts do not change.
>
> **Shadows pair alike at both ends of the set (2026-12-03)**: a figure
> naming shadows now pairs as many dancers as it can, and among those
> pairings takes the one with the most pairs by couple number rather than
> by the end wrap (agent's call, from Hudson's report note on In Cahoots).
> When a couple comes back in at an end, the end hands four holds it and the
> set's last hands four together, and both pairings match there. Taken in
> order, the couple was paired first at the top, where its row is listed
> first, but at the bottom the last hands four's two dancers took each other
> and left the couple out, and the wrong pair was then remembered as shadows
> for the rest of the dance. Measured against `rubric` at `8866d1ee`: 4,784
> of 5,820 to 4,786 of 5,821 compiled in scope, core in-scope failures 74 to
> 73, no previously compiling dance lost. Now compiling: In Cahoots (10508,
> core) and Moving Day (15858). Maybe You Should Write an Easy Dance (634)
> gets past a deferred shoulder round and now refuses at the partner swing
> after it. `swing` and `promenade` still pair by side column first. A
> remembered shadow pair that would leave more dancers unpaired now gives way
> to this largest pairing rather than to first match, so it gives way in more
> bands; the measurement above includes that.
>
> **Lines of four from a swing, and the Swingline Stapler (2026-12-04)**,
> from Hudson's positioning-sheet answers on Kindred Spirits and Ups and
> Downs. A swing finishing across, danced from a line of four, takes the
> line's halves as its pairs and returns each to its own side
> (`fundamentals.md` §8.1; agent's call generalised from Hudson's Kindred
> Spirits grid). The Swingline Stapler, named by Hudson, starts a dance whose
> Caller's Box record begins in a line of four facing up or down and which
> ends with a swing from where that swing leaves the improper start, the
> ones or twos in the centre when they swing; the import tries it as a last
> retry and keeps it only if it compiles (§10.10). Measured against `rubric`
> at `cba2fa12`: 4,942 to 4,953 of 5,816 compiled in scope, 11 gained and
> none lost, core unchanged (43 in-scope failures). The swing out of a line
> gained 7 (Kindred Spirits among them) and the Stapler 4 (The Uphill Train,
> Footloose Contra, Pizza Shop, Lazy Sunday). Then, under the Stapler, the
> expected end became the progressed lines of four, the end hands fours
> included (user-ruled 2026-12-04, Hudson), which compiles Ups and Downs
> (19710, core): measured against `rubric` at `734e42e5`, 1 gained (core),
> none lost.
>
> **A couple sent out mirrors the circle ½ (2026-12-02)**: a couple waiting
> out at an end because a figure other than a progression sent it out (a
> pass through along under the Ring of Power) trades sides when a circle
> takes everyone in the set across (`fundamentals.md` §10.7.1; user-ruled
> from Hudson's positions for Elevenses, whose figures 4 to 10 now match
> them). Limiting it to circles and to couples sent out mid-dance is the
> agent's call, as is counting a swap made without a progression (end
> crossing's swing with the couples a distance on) as a change-over.
> Measured against `rubric` at `0787eb9a`: no dance gained or lost (4,777 of
> 5,820 in scope, core set 601, no crashes), and no compiling dance changed
> its assumed progression (the same at `83600a24`, 4,678). Mirroring the same couples after any figure that
> takes everyone across lost 10; mirroring every couple out lost 29 in
> circles alone and 368 after any such figure.
>
> **Hudson ratified the `shift` and across-quarter calls (2026-12-01)**:
> staying put when the place is taken, two shifting into one cell both
> staying, a `meanwhile`'s shift danced after its other parts, and an
> allemande ¼ or ¾ across the set landing in the centre column are now
> user-ruled. The other `shift` calls (dancers waiting out, the settle
> fallback beside a wave, deferring a dancer facing along the set) remain
> the agent's.
>
> **Synced with `main` (2026-12-01)**: `rubric` took `main` at `31429c4c`.
> Its taxonomy v40 adds four dancer sets, the role1s and role2s among the
> previous and next neighbours (`prevRole1s` … `nextRole2s`), which the
> Caller's Box import now writes for `N2 Men allemande left` where it wrote
> `role1s` with the note "with N2". Unread, they deferred 178 dances, 69 of
> which had compiled. In a figure's own `who` they are now read as the plain
> role (deferred in any other slot), an open chain whose first allemande
> names one is still an open chain, and a `nextRole…` token marks the
> progression as the note did (`taxonomy.md`, "The `who` vocabulary"; the
> agent's calls). Not matched to the old reading: the same import change
> turns `N2 Men roll away neighbor` into `whom: nextNeighbors` and `N2 Men
> cross trails` into `who: nextNeighbors`, which were a skippable note and
> are now param mentions of the next neighbours. The import also reads "men turn around" as
> a `turn_alone` figure of its own rather than a note. Against `rubric` at
> `4d0d0f90`: 4,573 of 5,792 to 4,582 of 5,822 compiled in scope (79.0% to
> 78.7%), the core set 581 to 583. 10 dances now compile and 1 no longer
> does: All Summer (16600), whose "[with N3]" now sits on the split-off
> `turn_alone` and so moves its second progression one figure on. 27 dances
> that were free text now import and refuse at a figure (4 more compile, and
> are among the 10), which is most of the fall in the rate. Mary Cay's Reel (10579) still refuses: its "N2 women
> allemande left 3/4" is now `nextRole2s`, but this reading pairs whichever
> women stand together, as before.
>
> **A dance can go on from the short waves an allemande leaves (2026-11-24)**:
> when the figure straight after an allemande refuses, or the whole dance
> lands somewhere other than its expected end, the compiler dances on again
> from the allemande's short-wave reading: an allemande in the centre steps
> its pairs one column in, and one on the side forms the short wave whose
> centre joins the other hand (user-ruled 2026-11-24, both triggers;
> `fundamentals.md` §8.5.8). The centre pair of a short wave now also turns
> rigidly into a centre long wave (§8.5.7; the agent's call, which Hudson
> said was worth keeping). Against `rubric` at `4cc6c406`: 4,484 of 5,617 to
> 4,532 of 5,623 compiled in scope (79.8% to 80.6%), the core set 573 to 577,
> no previously compiling dance lost. 48 dances now compile, among them
> Jerry Goes to Camp (10518) and Top Spin (11211); 44 of them through the
> retry after a mismatch. The First Fling of Fall (2983) went from refusing
> to mismatching.
>
> **A Progressed Improper end is the Duple Improper end, swapped (2026-11-24)**:
> the oracle now takes the Duple Improper end state for the same number of
> progressions and swaps the 1s and 2s within each hands four (user-ruled
> 2026-11-24 for a double; applying it at every count is the agent's call).
> It replaces the entry below, whose rule matches this one at an odd count
> and differed at an even one. Against `rubric` at `3051da0f`: 4,479 of 5,617
> to 4,481 of 5,617 compiled in scope (79.8%), the core set unchanged at 573,
> no previously compiling dance lost. A Rose by Another Name (519) and The
> Last Wednesday (18654) now compile.
>
> **A couple waiting out at an end passes the next one in (2026-11-24)**: in
> a Double or Triple Progressed Improper dance the oracle's second round put
> the arriving couple on top of the one already waiting out at each end, and
> the compile crashed. That couple now passes the arriving one, travelling on
> its new number, so Progressed Improper after `n` rounds lands where Duple
> Improper does after `n + 1` (agent's call from Hudson's note on Men at
> Work, whose triple ends with D at the top and B beside F; `fundamentals.md`
> §10.3.2). The failure report's next-round reading, which asks the oracle
> for one round more, no longer throws on a mismatching single Progressed
> Improper dance either. Against `rubric` at `0bc7a3cc`: 4,452 of 5,590 to
> 4,454 of 5,590 compiled in scope (79.7%), the core set unchanged at 573,
> no previously compiling dance lost. Men at Work (14689) and Morland Magic
> (14692) now compile; A Rose by Another Name (519) now mismatches instead of
> crashing, in its end rows only, where its two assumed progressions fall on
> the wrong figures.
>
> **"Hey 1/2 (…); face N2" stops after three passes (2026-11-24)**: the
> Caller's Box bridge reads that half hey as a less-than-half hey meeting the
> next neighbours, and the hey dances it as its first three passes, stopping
> where the last pass would begin (user-ruled
> 2026-11-24 for that wording only; leaving ricochet and "~" heys alone, and
> the side-opening walk, are the agent's calls; `taxonomy.md` `hey`).
> Against `rubric` at `62ff7198`: 4,481 of 5,617 to 4,484 of 5,617 compiled
> in scope (79.8%), the core set unchanged at 573. The Girls of Saint Louis
> (10023, 6067), The King's Reel (11282) and Mary Mary (1182) now compile;
> Roll Reversal (10697), which compiled only with the fourth pass, now
> refuses, and shipping with that loss was Hudson's call.
>
> **A dance one column off still compiles (2026-11-24)**: a dance whose
> final state has every dancer in the expected row, with the expected number
> and in the row's expected order, but some up to one column to the side
> (ending in a wave rather than on the side lines), now compiles with an
> `endedColumnOffset` warning instead of mismatching (user-ruled 2026-11-24
> from Hudson's note on Chuck the Budgie; the number and order guards and the
> warning are the agent's calls). The Caller's Box bridge retries its
> alternative progression placement on such a near miss and prefers an exact
> match. Against `rubric` at `f628f80b`: unchanged at 4,435 of 5,590 compiled
> in scope (79.3%), the core set unchanged at 568; no corpus dance ends as
> such a near miss today. Chuck the Budgie (10345) still
> mismatches: its couples end a row out, which Hudson ruled an input issue
> (the source should record it as progressed improper).
>
> **An open chain closes with a full allemande (2026-11-24)**: where Caller's
> Box writes an open chain as a titled line over the chainers' allemande half
> and a courtesy allemande "3/4", the bridge now dances that courtesy
> allemande once around in full (Hudson's report note on Every Second Counts:
> it should be a full allemande, and the source uses quarter allemandes
> inconsistently; reading every open chain that way, and its limits, are the
> agent's calls). Against `rubric` at `cc543ed3`:
> 4,277 of 5,423 to 4,298 of 5,423 compiled in scope (79.3%), the core set
> 551 to 554, no previously compiling dance lost. Every Second Counts (10417)
> now compiles, with 20 others. The Prodigal Daughter (84) still fails, now
> refused at an allemande with the next neighbours rather than mismatching
> at the end.
>
> **A Becket dance's only slide is a progression move (2026-11-24)**: in a
> single-progression Becket dance (including one whose source states no
> tier) whose only slide or slice, counting those inside containers but not a
> Rory O'More's slide, is a `slide_along_set` or a straight slice by couple,
> the import now treats that slide as a progression move in either direction
> and wherever it falls, alongside the diagonal chain, right and left through
> and pass through along the set; the first of them progresses (Hudson's
> report note on Apogee: the slide right is the progression; applying it to
> every such dance, and those limits, are the agent's calls). Against
> `rubric` at `75e4e565` (whose corpus result matches `253f56db`'s): 4,240 of
> 5,425 to 4,277 of 5,423 compiled in scope (78.9%), the core set 547 to
> 551, no previously compiling dance lost. Apogee (10265) now compiles, with
> 36 others. Two failing dances now get further and stop at a deferred
> figure, so they leave the denominator: More New-mown Hay (3115, at a hey
> stopping mid-pass) and Salute to Dave Colestock (14148, at an
> across-the-set quarter allemande).
>
> **Refused when keeping remembered shadows would strand a couple
> (2026-11-24)**: where a remembered shadow pair stand beside each other and
> keeping them would leave dancers in the hands four unpaired who could all
> have been paired, a figure that asks for shadow pairs is now refused instead
> of falling back to first match (user-ruled 2026-11-24, for that pair with
> partners across; testing against the largest pairing, and leaving a pair
> across the set to pair as before, are the agent's calls). Against `rubric`
> at `253f56db`: 4,240 of 5,425 compiled in scope (78.2%) before and after,
> the core set unchanged at 547, and no dance changes outcome: no corpus dance
> reaches the case ruled on.
>
> **Shadows who remember each other dance together (2026-11-24)**: within a
> hands four, a figure naming shadows pairs two dancers who remember each
> other as shadows first, then the rest as before (the user's 2026-11-23
> ruling that your shadow is the same dancer all dance; pairing only a mutual
> memory is the agent's call; where the remembered pairs strand dancers it
> falls back to first match, except in the case refused in the entry above). At an end with nobody out the shadow wraps to
> the neighbour, and the first match had been taking one of a remembered
> pair. Against `rubric` at `9680f588`: 4,228 of 5,425 to 4,240 of 5,425
> compiled in scope (78.2%), the core set 544 to 547, no previously compiling
> dance lost. Now compiling: Lauren's Lagniappe (10025, 6086, 6087), Sawdust
> Liquor (10027, 6126), Chaos Pie (10338), Spare Parts (12030), Train Delay
> (14841), Head of the Bed (4528), Salute to Denice Reese (5437), Moonshadow
> (7966) and Honeyville (7969).
>
> **A diagonal chain from beside a neighbour is to a shadow (2026-11-24)**:
> each robin who stood beside a neighbour before a diagonal chain remembers
> the lark she ends beside as her shadow (user-ruled: the pairing comes from
> where the dancers stand, not from Caller's Box's "to shadow"). A shadow
> promenade across now reads each side column for its own pair, so at an end
> where the shadow wraps to the neighbour a dancer who also matches someone
> across the set no longer hides the pair beside them (agent's call). Against
> `rubric` at `fd6083a1`: 4,194 of 5,426 to 4,195 of 5,425 compiled in scope
> (77.3%), the core set unchanged at 544, no previously compiling dance lost. South
> Carolina Education Lottery (2411) now compiles. Lauren's Lagniappe (10025)
> and Sawdust Liquor (10027) get past the shadow figures and still refuse at
> the B2 partner swing, in the top hands four. One refused dance (15111) now
> reaches a deferred allemande and leaves the scope.
>
> **An arch and dive from a line of four bends it first (2026-11-24)**: "in
> a line of four, go up the hall; ones arch, twos dive" bends the line into a
> ring before the couples trade, and the Caller's Box bridge takes an arch and
> dive straight after a hall figure as the progression (both user-ruled). The
> bridge also reads a hall figure noted "backwards" as a line backing along the
> hall. The bend geometry, that reading and the progression rule's scope are
> the agent's calls. Against `rubric` at `fd3447ef`: 4,073 to 4,090 of 5,257
> compiled in scope (77.5% to 77.8%), the core set unchanged at 532, no
> previously compiling dance lost. 17 dances now compile, among them Peekaboo
> Street (14834) and Ends Turn in Contra (11511). Contra Madness (1013) still
> refuses, at its N3 swing: it needs a second progression. Three refused
> dances now mismatch (2012, 5397, 16963).
>
> **A hey after an N2 figure follows it too (2026-11-24)**: a hey straight
> after a figure danced one grouping over is danced there, like the chain
> (the agent's call, from the maintainer's notes on Haven't We Met Before?
> and Hey-ja Vu). Against `rubric` at `db0f6537`: 4,090 of 5,257 to 4,092 of
> 5,254 compiled in scope (77.9%), the core set from 532 to 533, losing none.
> Blue and Green Candles (16101) and Waylaid in Tulsa (4960) now compile, four
> refused dances now run to the end and mismatch, and three now stop at a
> deferred figure past the hey and leave the scope (945, 946, 18296).
>
> **N3 and N4 place later progressions (2026-11-23)**: on the N2 retry, a
> Double dance flags its second progression by the first N3 mention and a
> Triple its third by the first N4 (user-ruled). Against `rubric` at
> `52009f35` it took the count from 3,835 to 3,874 of 5,119 compiled in scope
> (74.9% to 75.7%), and the core set from 515 to 519, with no previously
> compiling dance lost; 30 refused and 9 mismatched dances now compile.
> Mallomars (10095) now progresses where the maintainer reads it: after the
> ones' swing and at the allemande that faces N3.
>
> **The swung couple walks into the line (2026-11-23)**: a hall figure's
> gather now walks a couple facing the other along the hall into the middle
> of that couple's row (the maintainer's choice of a positional guess, since
> the import drops the stated order). Against `rubric` at `1d5a62bd` it took
> the count from 3,779 to 3,835 of 5,119 compiled in scope (73.8% to 74.9%),
> and the core set from 512 to 515; 10095 Mallomars, which the maintainer
> flagged, now compiles. Six dances that compiled no longer do. Three were
> expected: 3475 and 13043 (Merry Dance, whose opening line wants the ones on
> the ends) and 7387 Jackson Four, which now progresses at its bend the line,
> ahead of the assumed progression. Three are not yet explained: 17577
> Topsy-Turvy and 5502 The New Flow (a hand cast follows the line) and 2109
> Penguin Quits (its bend the line leaves the twos below the ones, where the
> next figure's "[with N2]" wants them above). A line formed in one row of a
> band whose other row is still occupied is no longer collapsed as a wave (it
> crashed Garden Gate).
>
> **"Twos swing" (2026-11-23)**: the twos swing in their own row and finish
> facing up, toward the ones (user-ruled). Against `rubric` at `080d9f1c` it
> took the count from 3,761 to 3,779 of 5,119 compiled in scope (73.5% to
> 73.8%), and the core set from 511 to 512, with no previously compiling dance
> lost; 10 dances that refused now get further and mismatch.
>
> **An unstated short-wave pairing warns (2026-11-23)**: `form_short_waves`
> and `pass_the_ocean` with no stated `sides` or `center` form with whoever is
> in position and raise `unstatedPairing` instead of refusing (user-ruled).
> Against `rubric` at `dfc97ef5` it took the count from 3,729/5,122 to
> 3,761/5,119 compiled in scope (72.8% to 73.5%), and the core set from 507
> to 511, with no previously compiling dance lost; 10 dances that refused now
> get further and mismatch. The in-scope denominator fell by 3 because 159,
> 11216 and 13801 now get as far as a partial `hey`, which is an agreed
> exclusion.
>
> **N2 notes place the progression (2026-11-23)**: when the positional
> placement does not compile, the retry now also reads a figure's note, so
> "[with N2]" and "face N2" place an unflagged progression (user-ruled).
> Against `rubric` at `9c32153f` it took the count from 3,547 to 3,729
> compiled in scope (69.3% to 72.8%), and the core set from 488 to 507
> (`core-set-seattle.txt` with the core-set decisions applied). One dance that
> compiled now mismatches: 16101 Blue and Green Candles, whose first "[with
> N2]" note comes before the param reach that used to place it. Letting
> params win instead saves it but loses 85 others. The excursion skip on its
> own is net +1 (it keeps 14072 and 14858 and costs 13597).
>
> **"Ones swing" (2026-11-23)**: the ones swing in their own row and finish
> facing down, toward the twos (user-ruled). Against `rubric` at `59dfdd15`
> it took the count from 3,352 to 3,536 compiled in scope (65.6% to 69.4%),
> and the core set from 485 to 487, with no previously compiling dance lost;
> 65 dances that refused now get further and mismatch, and 15 now reach a
> deferred figure, which takes the in-scope count from 5,108 to 5,093 (on the
> old count the rate would be 69.2%). Most of the new mismatches gather the
> swung ones into the outside of a line of four, which needs a ruling. Five
> of the compiled dances write "Ones swing; face up", a facing the import
> keeps as a note, so they compile with the ruled `down`.
>
> **`circular_hey` (2026-11-23)** is built on the agent's reading of the core
> definition, not yet ruled. Against `rubric` at `5f683503` it took the count
> from 2,843 to 2,849 compiled in scope, with the core set unchanged at 410 and
> nothing lost.
>
> **`cast` (2026-11-23)** is built on Hudson's ruling for up and down casts,
> one place only. Against `rubric` at `2bf7a0e1` it compiles no new dance yet:
> 147 of the 202 dances it unblocked first stop at a `down_the_hall` led by part
> of the set (mostly "ones lead down"), which was then deferred (built since;
> see below). The count stays
> at 2,849 (the in-scope denominator grows from 4,506 to 4,539), the core set at
> 410, and nothing is lost.
>
> **`modifier` and `meanwhile` (2026-11-23)** are built on user rulings
> (`taxonomy.md`, "Containers"). Against `rubric` at `14ada564` they took the
> count from 2,849 to 3,031 compiled in scope (the denominator grew too, from
> 4,539 to 4,824, as dances these had blocked now reach a verdict), and the
> core set from 410 to 435, with no previously compiling dance lost. No
> corpus dance has two meanwhile parts moving the same dancer.
>
> **Hall figures led by part of the set (2026-11-23)** are built on Hudson's
> rulings ("ones lead down/up" and "go down/up the outside" move the set like a
> cast). Against `rubric` at `ee39d32f` they took the count from 3,031 to
> 3,116 compiled in scope (the denominator grew from 4,824 to 4,970), with the
> core set unchanged at 435 and no previously compiling dance lost. Of the 85
> new passes, 36 are triple-minor dances, which this compiler reads as Duple
> Improper (with its existing warning). Five of the 85 (two duple, three
> triple) lead past two couples in their text, which the import drops, and
> compile on a one-place reading. Five dances that refused now mismatch.
>
> **Side-opening half heys (2026-11-23)** are built on Hudson's ruling: they
> end like a centre-opening half hey, each pair exchanging. Against `rubric` at
> `f18e1b68` they took the count from 3,116 to 3,236 compiled in scope (the
> denominator grew from 4,970 to 5,104), and the core set from 435 to 458, with
> no previously compiling dance lost. All 120 new passes are duple improper or
> Becket; 17 dances that refused now mismatch.
>
> **Hall round trips (2026-11-23)** follow Hudson's ruling that a lead out
> immediately followed by a lead back moves nobody else. Against `rubric` at
> `29402576` they took the count from 3,245 to 3,253 compiled in scope (the
> denominator grew from 5,102 to 5,111), with the core set unchanged at 459
> and no previously compiling dance lost or changed.
>
> **A Rory O'More from the side lines forms its wave first (2026-11-23)**,
> *user-ruled*: the wave its slide implies is formed before the slide.
> Measured on the Caller's Box mirror against `rubric` at `29402576`,
> together with the figure no longer sliding a couple standing out
> (`fundamentals.md` §10.3.2): 45 dances that refused now compile (14 in the
> core set), 2 that refused now mismatch (*Mistletoe*, 15972, and *Mongoose
> Stomp*, 18142, both with the progression assumed at a later figure), and
> none is lost. *(Kept as a note under "Blind spots" until 2026-12-22, when
> that section was re-measured; moved here with its numbers unchanged.)*
>
> **Three Caller's Box line shapes that stayed free text (2026-11-24)** now
> import, on Hudson's rulings: `N2 Men allemande left 3/4` reads as the two
> larks allemanding with a `with N2` note (never as next neighbours), a hey
> pass list may name same-role neighbours (`SRN`), with `with hands` and a
> trailing `[with N1]` kept as notes, and `Pass the ocean (to wave of four
> (NR,WL))` reads its nested wave. The change is in `compendium_core`'s
> Caller's Box dialect. Against `rubric` at `fd3447ef` it took 232 dances out
> of the free-text group and the count from 4,073 to 4,176 compiled in scope
> (the denominator grew from 5,257 to 5,430, so the rate fell from 77.5% to
> 76.9%), and the core set from 532 to 543 (`core-set-seattle.txt` with the
> core-set decisions applied), with no previously compiling dance lost. Of the other 129, the largest group (about 25) is a same-role
> allemande across the set landing in a wave, which is deferred.
>
> **Four more Caller's Box line shapes (2026-11-24)** now import, on Hudson's
> rulings of what each means (accepting the double slice's neighbour spellings
> is the agent's call): `Hey 1/8 (WR)` is one pass by (`pass_by`, the robins by the right
> shoulder, note `1/8 hey`); `As couples, neighbor do si do` is the neighbour
> do si do with the note `as couples`; `Partner Jersey twirl` is a California
> twirl with the note `Jersey twirl`; and a double slice whose diagonals meet
> a neighbour and then the next one (`N1` then `N2`, `N2` then `N3`) is the
> diagonal-return slice, as the `S1`/`S2` spelling already was. Against
> `rubric` at `a657a6b0` it took 169 dances out of the free-text group and the
> count from 4,318 to 4,435 compiled in scope (the denominator grew from 5,426
> to 5,590, so the rate fell from 79.6% to 79.3%), and the core set from 556 to
> 568 (`core-set-seattle.txt` with the core-set decisions applied), with no
> previously compiling dance lost. Of the other 52, 32 refuse, 16 mismatch, 3
> reach unsupported figures, and one, A Rose by Another Name (519), now reaches
> a `gate` in a progressed-improper start that crashes the compiler (see
> Known crashes).
>
> **Two more Caller's Box line shapes (2026-11-24)** now import, on Hudson's
> "try it and see" (each reading is the agent's call): `Men go forward` then
> `Men bring back partner` (or `neighbor`) folds into one `give_and_take`, and
> `Men balance long wave in center` on its own line, if nothing else claimed
> it, is a `balance` of that role with the note `long wave in center` (nothing
> checks that a wave is standing; a balance moves nobody).
> Against `rubric` at `f628f80b`, and again at `75190a5f` with the same
> result, they took 37 dances out of the free-text
> group and the count from 4,435 to 4,460 compiled in scope (the denominator
> grew from 5,590 to 5,617, so the rate went from 79.3% to 79.4%), with the
> core set unchanged at 568 and no previously compiling dance lost. All 25
> new compiles are give and takes. The 12 new refusals are dances whose wave
> balance now imports: 9 then refuse at a same-role allemande across the set
> that lands in a wave, which is deferred, one at a diagonal hey, one at a
> wave of four and one at a swing whose pair are not partners. A role's wave
> balance straight after a `form_a_long_wave`, even across a phrase boundary,
> stays custom.

The compiler implements 59 canonical figures. Twenty have no
figure-specific deferred parameter value, 39 have an implemented core with
explicit deferrals (see
[Implementation summary](#implementation-summary)), and none of the figures
this table has tracked since September remains entirely deferred (`dolphin_hey`, the last, was built as a
no-op 2026-12-05; taxonomy v36 to v40 added five more, of which
`circular_hey` and `cast` are now built, and v40 also added `shift`, built
2026-11-25; see `implementation.md` §15). The three of those five still
unbuilt, and the other moves the corpus names that this compiler does not
build, are counted under [Entirely deferred impact](#entirely-deferred-impact). The
`meanwhile` and `modifier` structural containers are built too, but they are
not normal taxonomy moves and are therefore counted separately. A top-level
`sequence` container is danced as the figures it holds (`implementation.md`
§10.1), and one nested in a container is danced in order (`taxonomy.md`,
"Containers").

The current headline result is **5,435 of 6,355 in-scope dances compiled
(85.5%)**, on `main` at `dc972160b`. "In scope" means the dance parsed
without a custom/free-text figure, was not stopped by a deliberately
deferred move, vocabulary value, or parameter value, and has a record that
does not say the dance does not progress (see the next section).

## What the scope leaves in, and the maintainer's exclusions

The harness's scope is about what stopped a dance, not about what kind of
record it was given, with one exception since 2026-12-23: a record that
says its dance does not progress is left out (below). It applies none of
the exclusions the maintainer set
for surveying the corpus: records marked `Virtual?: Yes`, Singlet and Solo
formations, any dance that mentions phantoms, and the synthetic Mutation,
Hybrid and Generated records, for which there is no permission *(the
maintainer's list, given with the request for the measurement of
2026-12-22; this section is its first record in the repository)*. How each
is recognised below (the id threshold and the names counted as synthetic,
the word "phantom" anywhere in a record) is this count's own reading of
that list. This is where each falls in the 2026-12-23 run.

| Exclusion | Records | Where the harness counts them | In scope | Compiled |
| --- | ---: | --- | ---: | ---: |
| Synthetic records (mirror ids of 99800 and above, named Mutation 2,000, Generated 800, Hybrid 800, Random 230 and Similarity 1) | 3,831 | All under "No figures supplied": their `Permission` is blank, the import reads figures only from a record marked `full`, and so the compiler never sees them | 0 | 0 |
| `Virtual?: Yes` | 301 | 14 with no figures, 181 with a free-text figure, 96 that do not progress, 10 unsupported (2 of them at a deferral) | 8 | 0 |
| Singlet and Solo formations | 205 | 6 with no figures, 155 with a free-text figure, 44 that do not progress | 0 | 0 |
| A record that mentions phantoms (the word anywhere in it) | 167 | 125 with a free-text figure, 40 that do not progress, 2 unsupported (1 of them at a deferral) | 1 | 0 |

The last three overlap: 306 records fall under at least one of them, and 8
of those are in scope. All 8 are virtual dances, and all stop before
compilation at a progression this compiler does not model (`other`). That
is not a deferral, so they stay in the denominator. None compiles. Leaving
all 8 out would make the headline 5,435 of 6,347 (85.6%).

**A dance that does not progress is dropped, not checked** *(user-ruled
2026-12-22: "just drop a dance that doesn't progress")*. The harness counts
a record that gives its progression as `None` as `noProgression`, outside
the scope (the log entry of 2026-12-23 on a dance whose record says it does
not progress). 102 records are counted so: 96 virtual dances and six others
(4703, 5918, 14292, 16774, 18773 and 19073). The other 204 records with
that progression supplied no figures (27), have a figure left as free text
(176) or, for one, a promenade the import could not place, and are counted
there. The measurement of 2026-12-22 on `main` at `b768cc3e7` was taken
before the harness had this category, and counted the 86 such records it
then had in scope.

The maintainer also leaves dances that are not duple minor out of the pass
rates until their formations are modelled (`implementation.md` §15). The
harness does not: a formation it does not model is read as Duple Improper
with an `unrecognizedFormation` warning. Of the in-scope dances, 6,044 are
duple minor (a Caller's Box formation named "Duple Minor - ..."), and 5,367
of them compile (**88.8%**); none of the 8 above is among them. Of the 311
in other formations, 68 compile (41 triple minors, 25 Sicilian circles, a
doublet and a grid contra), each with that warning. The 243 that do not are
led by four facing four (96; pull request #3179 was an open draft for them
on 2026-12-23), triplets (62), Sicilian circles (37) and triple minors (23).
On 2026-12-22 this list also had 53 doublets and 30 Singlets: 48 of those
doublets and all 30 Singlets do not progress, and are out of scope now.

## Implementation summary

"Full parameter surface" means that no value the taxonomy allows for one of
the figure's own parameters is deliberately deferred, either at parse time
(`dance_json.dart` failing with `deferred: true`) or at run time (an
`ErrorKind.unsupportedParam` refusal). A parse-time deferral counts even when
no importer writes the value today, as with the `unspecified` sentinel for a
`circle` or `star` count: what an importer writes can change, and the figure
still refuses the value. Three kinds of refusal are not held against one
figure, because they apply to every figure alike: a dancer-set value the
compiler does not model at all and a role among the neighbours
(`nextRole1s`, ...) outside `who` (both under [Dancer sets](#dancer-sets)),
and a refusal of the set's shape rather than of a parameter (dancing from,
progressing into or ending in the long line down the centre or a Celtic knot
line, or re-grouping while a two-faced line stands). *(Both rules
user-ruled 2026-12-13, ratifying the agent's proposal on #2916. Counting only
reachable deferrals was rejected because it would make the row depend on
importer behaviour outside this package; holding the cross-cutting refusals
against each figure was rejected because nearly every figure has a dancer-set
slot, so the row would say nothing about the figures themselves.)*

"Full parameter surface" does not mean every dance containing the figure
compiles: another figure may fail, the final state may mismatch, or the
implementation may have a defect.

| Status | Count | Figures |
| --- | ---: | --- |
| **Full parameter surface** | 20 | `arch_and_dive`, `balance`, `balance_the_ring`, `box_circulate`, `box_the_gnat`, `butterfly_whirl`, `california_twirl`, `dolphin_hey` (a no-op, user-ruled 2026-12-05), `ecd_clap`, `ecd_honor`, `facing_star`, `form_a_long_wave`, `give_and_take`*, `revolving_door`, `slide_along_set`, `square_through`, `stand_still`, `star_through`, `turn_alone`, `turn_as_couples` |
| **Implemented with explicit deferrals** | 39 | `allemande`, `cast`, `chain`, `circle` (an `unspecified` count, or a `who` but everyone, taxonomy v41), `circular_hey`, `contra_corners` (a half one, taxonomy v41), `courtesy_turn` (`endFacing: shadows`), `cross_trails`, `do_si_do`, `down_the_hall`, `ecd_set` (moving forward), `ecd_siding` and `ecd_turn_single` (a stated ending), `figure_8`, `form_long_waves` (`whom: shadows`), `form_short_waves`, `gate`, `hey`, `long_lines` (and `forward_and_back` in any formation, not going back), `mad_robin`, `orbit`, `pass_the_ocean` (any `where` but across), `pass_through`, `petronella` (by a pair, or by fewer than everyone, taxonomy v41), `poussette`, `promenade`, `pull_by`, `right_left_through`, `roll_away` (a guiding dancer who stays put, taxonomy v41), `rory_o_more` (`twoPlaces: ends`), `shift`, `shoulder_round`, `slice`, `star` (an `unspecified` count, or a `who` but everyone, taxonomy v41), `star_promenade`, `swing`, `two_hand_turn`, `up_the_hall`, `zig_zag` (two places but as the progression, more than two, or half of one, taxonomy v41) |
| **Structural containers** | 3 | `meanwhile` (simultaneous figures by different dancers), `modifier` (a main figure changed by ordered modifier figures) and a nested `sequence`; none is an ordinary taxonomy move. Built 2026-11-23 |

The external vocabulary (`supportedMoves`) reports 70 supported names: the 59
canonical implementations, the three containers, and eight aliases that resolve
onto the canonical figures:

- `meltdown_swing` resolves to `swing`;
- `pull_by_dancers` and `pull_by_direction` resolve to `pull_by`;
- `see_saw` resolves to `do_si_do`;
- `swat_the_flea` resolves to `box_the_gnat`;
- `hand_cast` resolves to `gate`;
- `pass_by` resolves to `pass_through` with `passType: by` (taxonomy v40); a
  pass by that states a direction, or leaves `who` unstated, is deferred;
- `long_lines` resolves to `forward_and_back`, which the table above lists as
  `long_lines`; in any other formation it is built as its own operation.

\* `give_and_take` has no deliberate parameter deferral, but it refuses a
hands four whose two takers stand on the same side of the set; see
[Known crashes](#known-crashes).

## Corpus results by implemented figure

Each dance is counted once for every canonical figure it contains, an alias
under the figure it resolves to (`pass_by` under `pass_through`, and so on).
Two rows carry an alias's name. `balance_the_ring`, core's alias of `balance`
since taxonomy v41, keeps its own row, since this compiler builds it as its
own figure. The `long_lines` row is `forward_and_back`, which that alias
resolves to. Each of the 2,284 dances in its four outcome columns names
`long_lines`: core keeps a forward and back in long lines under that alias,
and one in any other formation was deferred when the record was read at this
measurement (built since, 2026-12-29), so no dance naming `forward_and_back`
is in this table. **Pass** means the
complete dance compiled to its claimed progression. **Mismatch**,
**refused**, and **crash** are also whole-dance outcomes, so those columns
show correlation rather than necessarily blaming the listed figure.

**At figure** is the directly attributable subset: the listed figure was the
first operation to refuse. **Deferred** is the part of it that is a
recognised deferral (an `unsupportedParam` refusal), which takes the dance
out of scope; the rest are in-scope refusals. Unsupported and unstructured
records are excluded from this table because the compiler never ran against
them. **Pass rate** is `pass / (pass + mismatch + refused + crash)`.

| Figure | Status | Pass | Mismatch | Refused | Crash | At figure | Deferred | Pass rate |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `allemande` | Partial | 3,261 | 104 | 497 | 0 | 29 | 4 | 84.4% |
| `arch_and_dive` | Full | 90 | 22 | 38 | 0 | 0 | 0 | 60.0% |
| `balance` | Partial | 205 | 7 | 55 | 0 | 0 | 0 | 76.8% |
| `balance_the_ring` | Full | 888 | 15 | 114 | 0 | 0 | 0 | 87.3% |
| `box_circulate` | Full | 120 | 3 | 9 | 0 | 0 | 0 | 90.9% |
| `box_the_gnat` | Full | 333 | 8 | 33 | 0 | 10 | 0 | 89.0% |
| `butterfly_whirl` | Full | 206 | 7 | 27 | 0 | 1 | 1 | 85.8% |
| `california_twirl` | Full | 498 | 8 | 63 | 0 | 1 | 0 | 87.5% |
| `cast` | Partial | 125 | 4 | 137 | 0 | 54 | 24 | 47.0% |
| `chain` | Partial | 2,321 | 82 | 273 | 0 | 2 | 0 | 86.7% |
| `circle` | Partial | 3,463 | 119 | 482 | 0 | 0 | 0 | 85.2% |
| `circular_hey` | Partial | 11 | 0 | 1 | 0 | 0 | 0 | 91.7% |
| `contra_corners` | Partial | 44 | 2 | 17 | 0 | 0 | 0 | 69.8% |
| `courtesy_turn` | Partial | 33 | 4 | 19 | 0 | 0 | 0 | 58.9% |
| `cross_trails` | Partial | 70 | 1 | 11 | 0 | 0 | 0 | 85.4% |
| `do_si_do` | Partial | 1,565 | 46 | 236 | 0 | 19 | 9 | 84.7% |
| `dolphin_hey` | Full | 3 | 0 | 14 | 0 | 0 | 0 | 17.6% |
| `down_the_hall` | Partial | 603 | 47 | 199 | 0 | 19 | 13 | 71.0% |
| `facing_star` | Full | 49 | 0 | 1 | 0 | 0 | 0 | 98.0% |
| `figure_8` | Partial | 79 | 8 | 22 | 0 | 0 | 0 | 72.5% |
| `form_a_long_wave` | Full | 56 | 2 | 39 | 0 | 3 | 0 | 57.7% |
| `form_long_waves` | Partial | 296 | 6 | 42 | 0 | 0 | 0 | 86.0% |
| `form_short_waves` | Partial | 586 | 15 | 111 | 0 | 13 | 0 | 82.3% |
| `gate` | Partial | 70 | 7 | 36 | 0 | 4 | 1 | 61.9% |
| `give_and_take` | Full* | 326 | 11 | 38 | 0 | 3 | 0 | 86.9% |
| `hey` | Partial | 1,804 | 49 | 330 | 0 | 206 | 194 | 82.6% |
| `long_lines` | Partial | 1,951 | 62 | 271 | 0 | 7 | 7 | 85.4% |
| `mad_robin` | Partial | 308 | 4 | 36 | 0 | 6 | 0 | 88.5% |
| `orbit` | Partial | 156 | 11 | 25 | 0 | 0 | 0 | 81.3% |
| `pass_the_ocean` | Partial | 161 | 6 | 30 | 0 | 6 | 0 | 81.7% |
| `pass_through` | Partial | 1,486 | 50 | 249 | 0 | 11 | 0 | 83.2% |
| `petronella` | Partial | 603 | 19 | 72 | 0 | 0 | 0 | 86.9% |
| `poussette` | Partial | 73 | 1 | 17 | 0 | 0 | 0 | 80.2% |
| `promenade` | Partial | 586 | 19 | 86 | 0 | 20 | 10 | 84.8% |
| `pull_by` | Partial | 305 | 17 | 62 | 0 | 6 | 0 | 79.4% |
| `revolving_door` | Full | 41 | 2 | 11 | 0 | 0 | 0 | 75.9% |
| `right_left_through` | Partial | 1,031 | 33 | 168 | 0 | 2 | 2 | 83.7% |
| `roll_away` | Partial | 567 | 16 | 55 | 0 | 3 | 0 | 88.9% |
| `rory_o_more` | Partial | 159 | 3 | 21 | 0 | 22 | 0 | 86.9% |
| `shift` | Partial | 43 | 5 | 55 | 0 | 0 | 0 | 41.7% |
| `shoulder_round` | Partial | 468 | 22 | 113 | 0 | 10 | 3 | 77.6% |
| `slice` | Partial | 191 | 5 | 24 | 0 | 0 | 0 | 86.8% |
| `slide_along_set` | Full | 580 | 18 | 96 | 0 | 0 | 0 | 83.6% |
| `square_through` | Full | 283 | 10 | 48 | 0 | 3 | 0 | 83.0% |
| `stand_still` | Full | 4 | 0 | 2 | 0 | 0 | 0 | 66.7% |
| `star` | Partial | 1,590 | 76 | 271 | 0 | 0 | 0 | 82.1% |
| `star_promenade` | Partial | 237 | 7 | 34 | 0 | 5 | 2 | 85.3% |
| `star_through` | Full | 98 | 1 | 18 | 0 | 1 | 0 | 83.8% |
| `swing` | Partial | 5,248 | 161 | 834 | 0 | 295 | 0 | 84.1% |
| `turn_alone` | Full | 335 | 15 | 67 | 0 | 0 | 0 | 80.3% |
| `turn_as_couples` | Full | 16 | 1 | 9 | 0 | 1 | 0 | 61.5% |
| `two_hand_turn` | Partial | 24 | 4 | 9 | 0 | 5 | 4 | 64.9% |
| `up_the_hall` | Partial | 602 | 47 | 190 | 0 | 53 | 48 | 71.8% |
| `zig_zag` | Partial | 129 | 1 | 18 | 0 | 2 | 0 | 87.2% |
| `meanwhile` | Container | 196 | 18 | 109 | 0 | 59 | 49 | 60.7% |
| `modifier` | Container | 199 | 5 | 13 | 0 | 0 | 0 | 91.7% |
| `sequence` | Container | 0 | 0 | 0 | 0 | 0 | 0 | - |

The rows count a dance under the figures its record names after import. **At
figure** goes by the figure the compiler names when it refuses. The two
differ for `rory_o_more`: of its 22 at-figure refusals, 9 are among the
row's 21 refused dances, and the other 13 are dances whose record holds a
balanced long wave and a slide, which the bridge reads as a Rory O'More
(2026-11-24). Those 13 are counted in the row's last two columns only.

The container rows count the dances that hold one. No corpus record nests a
`sequence` inside another container; a top-level one is danced as the
figures it holds and is not counted as a move. A refusal inside a
`meanwhile` is attributed to the container, not to the part that refused.

## Explicit deferrals inside implemented figures

### Rotation and wave landings

- `do_si_do` and `shoulder_round` defer across-the-set quarter-turn landings
  (a `shoulder_round` from a wave on its shoulder side turns from there,
  §8.5.7, one whose pair stands in one row with a dancer in the centre
  column lands on that side line, §8.5.6, and a one-role one across a band
  in a `meanwhile` whose other part shifts the other role lands in the
  centre column, §8.5.6).
  An `allemande` across the set turns into the centre column (fundamentals
  §8.5.6), or, when every row holds such a pair, into the long wave down
  the centre (§8.5.17), and defers only when two pairs claim the same centre
  cells, the cells are taken, or a pair turning from its hold lands there;
  turning the
  centre pair of a centre long wave out into a short wave is built too
  (§8.5.7).
- `shift` defers a `left` or `right` step by a dancer facing up, down or
  Flexible.
- `two_hand_turn` and `orbit` defer quarter and three-quarter amounts
  entirely, apart from an orbit ¼ in a Celtic knot quarter (§8.5.18), `star_promenade` does unless the record states its centre pair
  (§8.5.16) and does not state its pick-up as `unspecified` (taxonomy v41,
  #2789), and `mad_robin` does unless its direction
  is stated and every hands four stands as column-mates on the side lines
  (§8.5.6). A mixed pair's `two_hand_turn`, `allemande` or `shoulder_round`
  quarter that refuses straight after one role's turn may still compile, as
  a last resort, as the nearest whole turn (`extraQuarterWholeTurn`).

### Direction and axis

- The direction-selected form of `pull_by` supports the along/across axes
  only; `pass_through` supports them and the diagonals, the diagonals only
  with no couples waiting out.
- `cross_trails` and `form_short_waves` support across only;
  `right_left_through` supports across and the diagonals, the diagonals only
  with no couples waiting out.
- `chain dir:along` is deferred. It is not only four-facing-four
  choreography (`taxonomy.md`, the `chain` entry, has the count), and no
  Caller's Box record reaches it: a chain marked "(along the set)" arrives
  with no direction and is danced across.
- `promenade` supports `where: across` for side-by-side pairs, and single file
  `where: along` the set to the next neighbours. Other single-file
  promenades (one along the set to anyone else, or to no one stated), other
  stated destinations, every other `where`, and a `direction` stated
  `unspecified` are deferred. (A Caller's Box promenade that imports
  with no `where` is not a deferral: see "Entirely deferred impact".)
- Diagonal `hey`: a half hey dances as the diagonal `right_left_through`
  and a full one is a no-op (user-ruled 2026-12-05); a ricochet or another
  length on a diagonal is deferred. Its pass list chooses no band phase or
  reach, is not linted, and leaves no short-wave reading.

### Dancer sets

- `shadows` is modelled (`taxonomy.md`, "Shadows"). `secondShadows`, the
  corner sets and the other dancer sets the compiler does not model (among
  them `threes`, `fours`, `sameRoles`, `opposites`, `centers`, the numbered
  partners and a numbered couple's role, such as `onesRole1`) are still
  deferred at parse time as unmodelled vocabulary values, in every slot the
  parser reads as a dancer set. A slot it does not read is not checked:
  `star_promenade`'s core `center` is read only when it names `role1s` or
  `role2s` and is otherwise ignored, and `form_long_waves`' `whom2` is not
  read at all.
- A role among the previous or next neighbours (`prevRole1s`, `nextRole2s`,
  ...) is read as the plain role in a figure's own `who` slot
  (`WhoSet.fromWhoKey`), except `cast`'s and `form_long_waves`' `who`, which
  defer it (the taxonomy does not admit it in `form_long_waves`' `who`). In any
  other dancer-set slot (`whom`, `who2`, `sides`, ...) it is deferred at
  parse time.
- `shadows` is deferred at parse time in `hey`'s `pass2` (across the set
  only; a diagonal hey reads it) and `meetTarget` (a partial hey only; a `half` or
  `full` one does not read it), `cast`'s `who` and
  `whom`, `circular_hey`'s `who2`, `courtesy_turn`'s `endFacing` and
  `form_long_waves`' `who` and `whom` (`optionalWhoBesidesShadows`; the
  taxonomy admits `shadows` in `form_long_waves`' `whom` only). Most of these
  slots do not choose the band phase, so a shadow pairing there would be
  read in the wrong place.

### Amounts and fractions

- `poussette` and `figure_8` support half and full amounts only.
- A mirror `allemande`, `do_si_do`, `shoulder_round` or `mad_robin` of a
  quarter or three quarters is deferred unless its two pairs stand on the side
  lines and its `center` says which couple goes through the middle; at any
  amount, a `center` of corners is deferred.
- `contra_corners` supports full only: a half one (taxonomy v41, #2847) is
  deferred, as the ruled landing is a full one's.
- `hey` defers mid-pass lengths and late ricochets that cannot occur at the
  stated length. A side-opening half hey is built (user-ruled 2026-11-23).

### Hall figures

- A whole-hands-four `down_the_hall` or `up_the_hall` requires `moving:all`.
- Led by part of the set (`who:ones`, `twos`, `role1s` or `role2s`; user-ruled
  2026-11-23), the leaders move one place and the dancers they pass step back
  one. They take `moving:center` or `outsides`, `facing:forward`, and the
  `none` or `turnAlone` enders; leads by `partners`, a single lead ending
  `turnCouple`, and the rest stay deferred.
- A lead out immediately followed by the same leaders' lead back is a round
  trip (user-ruled 2026-11-23): nobody else moves, and the leaders end where
  they started, or in their partner's place after a `turnCouple`. Role-set
  leaders cannot trade, so their `turnCouple` stays deferred.
- The `cozy`, `cloverleaf`, `threadNeedle` and `face`
  (CallersCompendium v41, #2911) enders remain deferred. `rightHandHigh`
  (the lark raises the hand) and `rightHandHighRole2` (the robin,
  CallersCompendium v42, #3191) are built for the whole hands four
  (2026-12-22, fundamentals §10.17).

### Other boundaries

- `slice` supports `by: couple` with a straight or diagonal return; `by: dancer`
  and `return: none` are deferred.
- `gate` turns a fractional amount (¼, ¾, 1¼) only between a complete hands
  four and a line of four, or into the two-faced line a same-sense gate from
  the ring makes; a figure that would re-group the set while that line stands
  is deferred. An unstated turn is
  refused except for a bare hand cast closing a line of four, which lands as
  `bendTheLine` does. `face:along` is refused.
- `long_lines` requires `goBack:true`, and `forward_and_back` in any other
  formation defers `goBack:false`.
- `circle` and `star` defer a count (`places`) stated as the `unspecified`
  sentinel (taxonomy v39) rather than guessing the default; no importer
  writes the sentinel today. They also defer a `who` other than everyone
  (taxonomy v41, #3022), which would otherwise turn the whole ring.
- `pass_the_ocean` passes across the set only: any other stated `where`
  (along, a diagonal, in, out, up or down) reaches `form_short_waves`'
  across-only wave and is refused.
- `courtesy_turn` defers `endFacing: shadows`, and `form_long_waves` defers
  `whom: shadows` (see [Dancer sets](#dancer-sets)).
- `rory_o_more` takes `twoPlaces` as one role only (`role1s` or `role2s`);
  `ends`, which names no role, is deferred.
- `swing` supports side-column landings but not `where:center`; a `role1s` or
  `role2s` swing is danced in the centre from where the pair stand
  (`fundamentals.md` §8.5.9).
- `roll_away` is built with the guiding dancer half-sashaying across; one who
  stays put (`halfSashay: false` with `guideStaysPut`, taxonomy v41) moves
  only the rolled dancer, which is deferred.
- `zig_zag` is built for one place, and for two as the progression, where it
  is two progressions (fundamentals §10.17); an unflagged two-place weave,
  one in a dance that progresses once, three places, two with an ender, and
  half a place, a veer (#2919), are deferred.
- `petronella` is built for the whole ring, any number of places either way; a
  two-person petronella and one by fewer than everyone (`twoPerson`, `who`,
  taxonomy v41) are deferred.
- `pass_through` by the ones or the twos alone is built across the set only,
  and one by a role is deferred.
- `ecd_set` moving forward, and `ecd_turn_single` or `ecd_siding` with a stated
  ending place (but `place`) or ending facing, are deferred.
- Couple-`who` `orbit` executes under the existing ruling, but its true
  compound `meanwhile` interaction remains unresolved. It is less strongly
  grounded than the same-role case.

## Failure hotspots

The largest directly attributable first-refusal populations are:

| Figure | First refusals | Of which deferred | In scope |
| --- | ---: | ---: | ---: |
| `swing` | **295** | 0 | **295** |
| `hey` | **206** | 194 | 12 |
| `meanwhile` | **59** | 49 | 10 |
| `cast` | **54** | 24 | 30 |
| `up_the_hall` | **53** | 48 | 5 |
| `allemande` | **29** | 4 | 25 |
| `rory_o_more` | **22** | 0 | 22 |
| `promenade` | **20** | 10 | 10 |
| `do_si_do` | **19** | 9 | 10 |
| `down_the_hall` | **19** | 13 | 6 |

`swing` is the largest genuine gap in the active denominator: all 295 of its
first refusals are in scope, and all are `whoMismatch`, where the named
relationship does not match the dancers physically standing in swing
position (192 name partners, 38 neighbours, 48 a neighbour-distance set, 14
the ones, 3 shadows). Most of `hey`'s and `up_the_hall`'s first refusals are
deferrals: a hey of a length that is not built, and the `face` ender or a
lead by partners.

By error kind, the 510 in-scope refusals are `whoMismatch` 403,
`unresolvableDancerSet` 97 and `notAdjacent` 10; the 371 deferred ones are
all `unsupportedParam`.

The largest mismatch associations are `swing` 161, `circle` 119, `allemande`
104, `chain` 82, `star` 76, `long_lines` 62, `pass_through` 50 and `hey` 49.
These are not causally attributed. A mismatch is detected only after the
entire dance runs. The failure report classes the 189 mismatches as 122 that
land elsewhere, 44 with no net progression, 14 one progression too many and
9 one short.

Of the 920 in-scope failures, 221 never reach the compiler: the record
states a progression this compiler does not model, which the import
records as `other`.

## Deferrals by the dances they stop first

The 1,226 deferred dances, by the deferral that stopped each one first. The
harness stops at the first, so each count is a floor on the dances that hold
the deferral and a ceiling on the dances building it would make compile. Five
of these rows were built on 2026-12-29, in whole or in part (the log entry
"Five simple gaps, and a crash"), and the `mirror` row after them ("Mirror
figures").

| Deferral | Dances stopped first |
| --- | ---: |
| `forward_and_back` outside long lines (as couples 64, lines of three 34, custom 23, in a ring 17, lines of four 7, other 2) | 147 |
| English country dance moves (`ecd_turn_single` 38, `ecd_set` 29, `ecd_fall_back` 11, `ecd_lead` 11, `ecd_arch` 6, `ecd_clap` 5, `ecd_honor` 5, `ecd_arm_turn` 4, `ecd_cross` 2, `ecd_siding` 2 and `ecd_face` 1) | 114 |
| `hey` of a length between half and full | 107 |
| A `mirror` hand, shoulder or direction | 88 |
| `hey` shorter than half, other than three passes to the next neighbours | 84 |
| `shadows` in a slot that does not choose the band phase | 78 |
| `pass_through` by the ones or the twos only | 78 |
| The `sameRoles` dancer set | 59 |
| `cast` of more than one place, with no count, or left or right | 59 |
| `balance` in a stated shape (star 28, diamond 13, long lines 6, custom 5, facing star 3) | 55 |
| `petronella` to the left (25), two-person (18) or of more than one place (7) | 50 |
| Hall ender `face` | 44 |
| `zig_zag` of two places not as the progression, of more, or of half a place | 30 |
| A turn that lands in a wave where that is not built: the across-the-set quarter (`do_si_do` 9, `shoulder_round` 4, `allemande` 4), and other than a whole or half turn of `two_hand_turn` (4), `star_promenade` (2) and `orbit` (2) | 25 |
| Other unmodelled dancer sets (`fifthNeighbors` 6, `oppositeNeighbors` 5, `nextPartners` 3, `threes` 3, `prevPartners` 2, `centers` 2, `onesRole1` and `onesRole2` 1 each, `firstCorners` 1, `thirdCorners` 1) | 25 |
| `roll_away` whose guiding dancer stays put | 23 |
| The `secondShadows` dancer set | 22 |
| `sq_sweep_a_quarter` | 21 |
| Hall figure led by partners, or a role lead ending `turnCouple` | 16 |
| `starburst` | 15 |
| `trade_the_wave` | 14 |
| `right_left_through` on a slight diagonal (10), or a diagonal with couples waiting out (2) | 12 |
| `promenade` single file with no destination, or to a stated destination | 10 |
| `shift` left or right by a dancer facing up, down or flexible | 10 |
| `star` or `circle` by fewer than everyone | 9 |
| `long_lines` forward only | 7 |
| `hey_for_three` | 6 |
| `pass_by` with a stated direction | 5 |
| Half `contra_corners` | 3 |
| A full `hey` along the set (2), or on the left diagonal in a form that is not built (1) | 3 |
| `grand_chain` | 3 |
| Dancing from the long line down the centre | 2 |
| `gate` with no stated turn | 1 |
| Hall `moving: center` for the whole hands four | 1 |

## Entirely deferred impact

"Dances mentioning it" includes dances already blocked elsewhere or rejected
as unstructured. "First unsupported blocker" is the direct coverage
opportunity.

| Move | Dances mentioning it | First unsupported blocker |
| --- | ---: | ---: |
| `grand_chain` | 83 | 3 |
| `hey_for_three` | 29 | 6 |
| `trade_the_wave` | 16 | 14 |
| `starburst` | 15 | 15 |
| `ecd_turn_single` | 177 | 38 |
| `ecd_set` | 91 | 29 |
| `ecd_fall_back` | 72 | 11 |
| `ecd_lead` | 55 | 11 |
| `ecd_arch` | 50 | 6 |
| `sq_sweep_a_quarter` | 32 | 21 |
| `ecd_clap` | 29 | 5 |
| `ecd_arm_turn` | 21 | 4 |
| `ecd_cross` | 20 | 2 |
| `ecd_face` | 13 | 1 |
| `ecd_honor` | 11 | 5 |
| `ecd_siding` | 3 | 2 |
| `sq_grand_square`, `ecd_hey_for_six`, `ecd_hand_turn`, `ecd_change_places`, `ecd_hey_for_five`, `ecd_set_and_link`, `ecd_chevron` | 27 | 0 |

The first four are contra taxonomy moves this compiler does not build. The
rest are other dialects' moves that the import recognises in contra records:
English country dance moves and two square dance calls, of which
`sq_sweep_a_quarter` has been read from the Caller's Box's "Sweep a
quarter" since 2026-12-23 (#3252).
The last row adds its seven moves' mentions together (12, 6, 3, 3, 1, 1, 1).

Every figure this table tracked in September has left it: `dolphin_hey`,
the last, when it was built as a no-op (2026-12-05; 17 dances that hold one
reach the compiler now, and 3 compile), `promenade` when its `across` form was built, and
`butterfly_whirl`, `slice`, `revolving_door`, `arch_and_dive` and
`contra_corners` when they were (2026-11-22), and `meanwhile` when it was
(2026-11-23).
On the Caller's Box mirror, 217 dances with no free-text figure hold a promenade
that imports with no `where`
(whole-set, counter-rotating, around-a-dancer and mixer promenades). They are
reported as `unstructured`, an import-pipeline problem, not as a deferral.

## Overall corpus state

| Outcome | Count |
| --- | ---: |
| Compiled | 5,435 |
| Final-state mismatch | 189 |
| Figure refused | 881 |
| Compiler crashed | 0 |
| Unsupported before compilation | 1,076 |
| The record says the dance does not progress | 102 |
| Custom/free-text figure present | 3,816 |
| No figures supplied | 9,017 |
| Adapter failed | 3,591 |
| **Total** | **24,107** |

- **In-scope success:** 5,435 / 6,355, **85.5%**.
- **All-attempted success:** 5,435 / 6,505, **83.6%**.
- **Deferred exclusions:** 1,226 dances (855 unsupported before compilation,
  371 refused at a deferred parameter).
- **Left out by decision:** the 102 whose record says the dance does not
  progress (the section on the scope, above). They are neither attempted
  nor deferred.
- The in-scope rate is a conservative floor. A genuine early refusal may hide
  a later deferred figure, leaving the dance in the denominator.
- "Custom/free-text figure present" is the harness's `unstructured` outcome:
  3,599 records with at least one figure left as `custom`, and the 217 whose
  promenade imported with no `where`. Standing policy rejects the whole dance
  rather than compiling around unknown choreography. The upstream source
  ceiling remains material, at 3,816 of the 11,499 records that carry
  figures.
- "No figures supplied" is 5,186 records the mirror holds as metadata only
  (`Permission` is `search` in 5,184 and `no_figures` in 2) and the 3,831
  synthetic records, whose `Permission` is blank. "Adapter failed" is 3,591
  files that are not JSON. (`implementation.md` §15.1 describes them as a
  bare `NaN`; in the copy of the mirror this measurement read, each holds
  the text `NOT_FOUND`.)

## Known crashes

No crash is open. Every crash below is closed.

*Here's To You Mrs. Robinson* (541) and *You Can Get Your Own* (19639)
crashed on `main` at `12237b7fb`, with `Bad state: Cell collision`, at the
`form_short_waves` after "Women slide right (past W) || Men turn alone" (541
has the roles the other way). At `dc972160b` both still had a figure left as
free text, so neither had reached the compiler. The slide and the turn leave
a wave whose pairs each share a row, which settling now reads by facing
(`fundamentals.md` §8.5.4). Both compile since 2026-12-29, and 541's record is
a regression test.

*Penguin Quits!* (2109) was the one crash on `main` at `b768cc3e7`, with
`Bad state: Cell collision at (r0,c0): L-D and R-B`. It is a Double dance
that starts in a line of four and ends with a swing, so every reading having
failed, the Swingline Stapler runs them again (`fundamentals.md` §10.10). The
throw was in the expected end, not in a figure: under the Stapler the
expected end is worked out from the plain start, but `compile` first handed
the stapled line to the progression criterion and discarded the result, and
from this dance's line (the ones swinging, facing down) that criterion's
second round, which a Double asks for, put two dancers in one cell. The
stapled line is no longer handed to the
criterion (2026-12-22), and the dance is refused at its N2 swing instead.
It is checked in as a regression case
(`test/io/swingline_stapler_expected_end_test.dart`).

Each of the earlier crashes below is described as it was measured on the
date it gives, core-set count included, and not re-measured since. On `main`
at `dc972160b` the dances they name have moved on: 9779 and *The Digital
Divide* (12771) compile, and *Road to Rochester* (4292) lands elsewhere.

Three dances escaped the operation error channel, all with `Bad state: Cell
collision at (r0,c0): L-D and R-B` at a figure the bridge assumed to be the
progression: *Men at Work* (14689) and *Morland Magic* (14692) at a
`box_the_gnat`, and *A Rose by Another Name* (519), a progressed-improper
dance, at a `gate`. The collision was in the oracle's Progressed Improper
end, and all three now compile (see the two Progressed Improper entries
above).

*Gypsy for Chris & Sara* (9779) used to collide at `r0,c2`. It opens with a
slide left, which leaves a couple standing out in each end row, and
`form_a_long_wave` stepped the standing-out dancers into the centre too. The
next settle does not cover those rows, so the other role's step-in landed on
them. `form_a_long_wave` now steps in only the dancers of active hands fours,
as `fundamentals.md` §10.3.2 already required of every figure. Measured on the
Caller's Box mirror against `rubric` at `f18e1b68`: the dance now refuses at
its later allemande, 9 dances that refused or mismatched now compile (1 in the
core set: *Toward Your Partner*), and none is lost.

*The Digital Divide* (12771) and *Road to Rochester* (4292) used to collide at
`r0,c0` inside `give_and_take`: both takers of one hands four stood on the same
side of the set, so each slid along that column into the cell the other's
taken partner was entering. `give_and_take` now refuses that state as an
`unresolvableDancerSet` before moving anyone. *(Proposed as the agent's call on
2026-11-22; user-ruled 2026-11-23: a refusal rather than a crash.)* Measured in a local corpus
sweep on 2026-11-22: both dances now end `FIGUREREFUSED` at their
`give_and_take`. The evidence so far points at an earlier wrong position rather
than at the permutation: both dances progress mid-dance (*The Digital Divide*
repeats its 64 beats with N2; *Road to Rochester* walks forward to N2 in A1),
the importer places the progression on a late figure, and a step trace of *The
Digital Divide* shows that after the N2 swing the original band phase is handed
back, so its first hands four holds two 2s couples when the second
`give_and_take` runs. Neither dance is checked in as a regression case: the
committed Caller's Box corpus was then deliberately one dance.

## Coverage blind spots

- Every implemented figure now has compiler-attempted corpus dances. The
  thinnest are `stand_still` (6 attempted, 4 compile), `circular_hey` (12,
  11), `dolphin_hey` (17, 3), `turn_as_couples` (26, 16) and `two_hand_turn`
  (37, 24); their pass rates say little.
- No corpus record nests a `sequence` inside another container.
- `orbit` is attempted in 192 dances and 156 compile.
- A chain marked "(along the set)" reaches the compiler as a chain across
  (`taxonomy.md`, the `chain` entry). 16 dances with such a line compile
  (122, 861, 2690, 2719, 2741, 3440, 3838, 4302, 5441, 5584, 11831, 15175,
  15888, 17125, 17126, 17130), so their compiling says nothing about that
  chain; 13 more mismatch and 20 are refused.
- `rory_o_more` is named by 183 attempted dances and 159 compile; of the
  other 24, 3 mismatch and 21 refuse, 9 at the figure itself. Another 13
  dances refuse at a Rory O'More the record does not name: the bridge reads
  it from a balanced long wave and a slide. How many dances with that
  reading compile is not counted here. (In September it was
  recognised in 74 attempted dances, of which four compiled. Since
  2026-11-23 a Rory O'More danced from the side lines first forms the wave
  its slide implies, *user-ruled*.)

## Validation and refresh

At this snapshot (`main` at `dc972160b`, against `compendium_core` taxonomy
v41):

- `fvm dart analyze` is clean;
- `fvm dart test` passes **2,372 tests**, with one skipped corpus test.

The headline corpus report can be refreshed from inside the package
directory with:

```powershell
fvm dart run bin\callersbox_harness.dart --quiet $env:RUBRIC_TCB_CORPUS
```

Add `--report <dir>` (and optionally `--core-ids <file>`) to also write a
failure report: each failing dance traced figure by figure, mismatches
classified, failures grouped by cause, and a page to browse them in
(`docs/implementation.md`, the harness paragraph in §12). The report holds
corpus content, so write it outside the repository. The whole mirror takes
a few minutes. `dart compile exe` refuses the harness, because a dependency
(`sqlite3`) has a build hook, so run it with `dart run`.

The harness prints the outcome counts, the two rates and the vocabulary
lines. The other numbers here are not printed by it: they were counted from
the same `DanceRun` results (`runCallersBoxPayload` over every file, which
reproduces the harness's counts) and from the report's `failures.jsonl`.
The per-figure table counts each dance once for each canonical figure it
contains, an alias under the figure this compiler resolves it to, and reads
the first `figureRefused` result to populate the **At figure** column. The
formation and exclusion counts read `FormationBase`, `Virtual?` and the
record's text from the mirror's own files.

The core-set counts come from the same run, which was made with
`--core-ids <file>`: the report's `summary.md` prints how
many of the in-scope failures are in the core set, with a core column by
cause, and the other counts were taken from the same `DanceRun` results for
the listed ids.
