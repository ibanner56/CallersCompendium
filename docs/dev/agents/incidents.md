# Incidents behind the rules

The rules in [`AGENTS.md`](../../../AGENTS.md) and the chapters beside this file
are one-liners. This file is where their evidence lives: the PR numbers, the
SHAs, the reproductions.

Nothing here is resident context. Read the entry when you want to know *why* a
rule exists, when you are tempted to relax one, or when you are writing a new
rule and want the shape of the failure it should prevent.

## #842: suppressed findings accumulate every round

Seven of eight review rounds contained a `Suppressed comments` block (sixteen of
nineteen total findings were suppressed), and only round 1 did not. Checking
once after round 1 would have concluded the pattern did not apply.

The inline comment count held at 4 (2 findings + 2 author replies) through
round 7 while sixteen findings accumulated: `GET /pulls/<N>/comments`,
thread state, and unresolved count are all blind to suppressed findings by
construction. The review **body** is their only surface.

Rule: [code-review.md](code-review.md#reading-a-copilot-review).

## The mismatched reviewer-login filter

`/pulls/<N>/reviews` records the reviewer as
`copilot-pull-request-reviewer[bot]`; `/pulls/<N>/comments` records it as
`Copilot`. Carrying the `/reviews` filter to `/comments` returns an empty set,
which reads as "no inline findings" rather than "filter matched nothing".

This happened across four PRs on this repository in a single day and produced a
wrong conclusion — a real inline security finding had come through the normal
thread channel and the mismatched filter made it invisible. A surprising zero is
evidence about your query before it is evidence about the world.

Rule: [code-review.md](code-review.md#reading-a-copilot-review).

## #842: review freshness read as PASS on a stale review

GitHub records author replies to inline threads as review entries. When an
author reads a review, pushes a fix, and replies to the threads — the normal
review cycle — their replies are appended after the reviewer's entry carrying
the new head SHA. `.[-1].commit_id` then returns the author's reply commit
(which matches head) while the actual Copilot review sits on the superseded
commit. The gate passes; the review does not cover the current diff.

Reproduced on #842: Copilot reviewed `a76f3e0f`, the author replied on
`c11f747e`, and `.[-1].commit_id` returned `c11f747e` — matching head, reading
as PASS. On #746 a review landed six seconds before the next push.

Rule: [merging.md](merging.md#the-gates), automated by
[`tools/ci/check_pr_review_gates.py`](../../../tools/ci/check_pr_review_gates.py).

## #716 and #897: a link created without a closing keyword

A branch named `…issue-716-…` closed #716 on merge even though the PR was
deliberately titled "Part of #716" with no `Closes` keyword — mid-way through a
four-PR sequence, so the issue had to be reopened.

On #897, the prose `Does not close #887` produced a closing reference to an
issue deliberately closed as `NOT_PLANNED`: the string contains `close #887`
and GitHub parses it, ignoring the negation. The author did everything else
right — no `issue-887` in the branch name, no closing keyword intended, an
explicit written denial. The denial itself created the link.

Rule: [merging.md](merging.md#a-branch-name-can-close-an-issue-on-its-own).

## #718 -> #721 -> #722: a false claim chased by citation

One wrong byte-stability claim took three PRs, because each fix chased the
citation the reviewer gave instead of the assertion itself. False claims are
usually copy-pasted; grepping for the claim finds every instance.

But each instance still has to be judged in its own context — the same sentence
can be true in one file and false in another, and a sweep that makes them
uniform will make a correct comment wrong:

- `dancerWords`, a partner-token map where absent entries genuinely force custom, in
  `packages/compendium_core/lib/src/imports/figure_parser.dart` when this was written, and now in
  `packages/compendium_core/lib/src/taxonomy/dance_vocabulary.dart`. It reads:
  "and are absent from this map so they decline the whole line to custom."
  **True there.**
- `packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart`,
  in the doc comment of the shared people-code map `tcbPassPeople`, where it
  read until #917 changed it: "`P6`+ and every `P-n` are absent from this map
  and decline to custom." **False there**, for any decoder that only adds
  params — `_decodeSideRunAnnotation` (then `_sideRunAnnotation`, as the compendium_core CHANGELOG names it) is one — because those decoders fall through to
  the shared recognizer and the line still structures. The block in the same
  doc comment ("what 'declines' costs depends on the decoder") had already
  corrected the general claim, making the `P6`+ sentence a surviving stale
  instance *within* the corrected block.

Rule: [`AGENTS.md`](../../../AGENTS.md) — "Documentation is part of the change".

## #751: the claim nobody would have grepped for

PR #751 falsified two comments asserting that no live taxonomy param pairs
certain kinds with a `choices` list. Neither comment mentions the PR, the issue,
or `ParamKind`, so no citation search would reach them, and the tests stayed
green because they inject a synthetic taxonomy.

Grepping for the claim finds the places that *state* it. Also ask "what did I
just make untrue?" and grep for the *property*.

Related: a stale sentence in `docs/design/dialect.md` survived a rewrite of the
section around it and had to be caught in review — do not carry a claim forward
from adjacent prose just because it was already there. And `star.grip` carried a
doc comment claiming it "is surfaced by the verbose/dialect renderer" while no
renderer referenced it at all: a doc comment that asserts runtime behaviour
should be checkable.

## #729: a measurement that went stale before merge

Corpus figures quoted in the PR body were taken before a sibling PR landed, and
the sibling itself changed them. A measurement quoted in a PR body is taken on
the final head, or it names the tree it was taken on and still holds: nothing
since that tree, in the pull request's own later commits or in a rebase or
sync with `main`, has changed what it measures.

The rule first read "re-take any measurement quoted in a PR body after the
final rebase". The maintainer narrowed it: asked whether a measurement should
stand when it states its tree and the sync did not touch what it measures,
they answered yes (the pull request that added this paragraph quotes the
exchange). Two things in the wording above are the authoring session's, not
the maintainer's:

- **What changes what a figure measures** is read as anything after which the
  figure, taken again, would come out different by more than it varies
  between two takes on one tree. A count, a total or a percentage over files
  does not vary, so any change to what it counts is one; the corpus figures
  above are caught that way. A timing does vary. It is changed by a change to
  the code, tool or setting it times, and by a change to the load it ran only
  when that could show above the spread, which turns on how much of the time
  the changed files are, not on how many changed (the ten slowest of 169 test
  files were 44% of one run's time, below). A figure taken once has no known
  spread to appeal to. Rejected: every file the
  measurement runs or reads, under which any change to the app's sources ends
  every timing of its suite whether or not it could move one, which is the
  case the maintainer was asked about; and the test a sync is judged by
  before a merge
  ([merging.md](merging.md#sync-with-main-when-its-changes-touch-yours)),
  which asks what touches the change, where a figure can count what the
  change never touches.
- **The pull request's own later commits count, as a sync does.** The question
  was about a sync. But the first wording also caught most of a pull request's
  own changes to what it measured, since they come before its final rebase,
  and a rule that looked at syncs alone would have let those through.

The question came out of #2678. A comparison of six timing runs was taken
twice there, 56 and then 59 minutes of runs: on `3a8ae72`, and on `5360ff5`
once `main` had moved to it. `main` then moved again, by one app widget, its
test file and a changelog fragment, and the branch was synced with that.
Quoted in the pull request's body, the comparison was owed a third take under
the first wording, and one more after any later sync; the body pointed to the
record of it instead
(["A full preflight took 47 minutes"](#a-full-preflight-took-47-minutes)).
The comparison is of 2, 3 and 4 test processes over the same 169 app test
files and the whole core suite, and one setting differed by up to 14% between
its two takes. That is an upper bound on the spread, the takes being on
different trees. 37 of the 169 reach the changed widget through their
imports, so by the files it ran it was changed. What changed in the widget
is how one export action treats a second use while the first is still at
work, and the session judged, without measuring it, that no share of an
eleven-to-seventeen-minute run large enough to show above that spread passes
through it. On the reading above its timings stand. Its label does not: "169
of 557 files" is a count, and the sync's new test file made the 557 into 558.

## #747: drifted figure fixtures were invisible to `dart test`

Rendering SUBSTITUTES rather than validates, so an invalid figure param renders
literally and every test still passes. Seven `meanwhile` fixtures went stale
when #697 split `orbit` into a first-class move, unnoticed for a day until #745
fixed them by hand.

`packages/compendium_core/tool/check_fixture_validity.dart` now guards it, run
by `_checks.yml`'s `validate` job (it first sat in `core-tests`, which an
app-test-only PR skips — so a drifted `app/test` fixture reddened `main` one
push later, attributed to the next PR) — but `dart test` does not run it over
the real suites (its own unit test drives synthetic input), so a clean local
`dart test` will not catch a fixture you just invalidated. That is why
[`tools/preflight.py`](../../../tools/preflight.py) exists and runs it.

## The privacy boundary that was prose

A doc comment on `Choreographer` said its `email` and `location` "MUST NOT be
emitted in any shareable export"; nothing enforced it, and the same question had
no answer at all for the 22 columns of `venues`. The boundary is now a registry
under `packages/compendium_core/lib/src/privacy/` with a family of ratchets
across `packages/compendium_core/test/privacy/` and `app/test/data/`, so the
failure mode is a red CI run rather than a silent leak.

The settings ratchet flags `kUpdateManifestPublicKey`, which is the Ed25519 root
of trust for update authenticity rather than a preference; it is excluded **by
name, with a reason**, so that the next non-settings `…Key` constant still fails
loudly. A cleverer pattern would have dropped both silently — do not narrow a
ratchet's detection pattern to make a false positive go away.
(The update key later became the list `kUpdateManifestPublicKeys` (security-2),
which the pattern does not match, and `kPublishedCollectionPublicKey` became
`kPublishedCollectionPublicKeys` (#2161) the same way, so neither exclusion
remains.)

Rule: [`.github/instructions/privacy-registry.instructions.md`](../../../.github/instructions/privacy-registry.instructions.md).

## A guard test that could not fail

One surrogate-pair test was both backwards *and* unreachable — its fixture
exceeded a regex's length cap, so the code under test never ran — and still
passed review. A test can be structurally incapable of failing and still read as
rigorous.

Rule: [verification.md](verification.md#prove-a-new-guard-test-can-fail).

## The stash that was not local

All worktrees share one stash stack (`refs/stash` lives in the common git
directory). A `git stash push -- <path>` on an already-committed file was a
silent no-op, and the paired `pop` therefore popped an entry belonging to a
different worktree.

Later, mid-red-run and while otherwise complying with the "restore from a ref"
rule, `git checkout HEAD -- <path>` discarded the uncommitted change under test:
`HEAD` was the state *before* it. The command succeeded, printed nothing, and
left a tree that still compiled. What caught it was `git status` showing the
file no longer modified.

Rule: [verification.md](verification.md#never-git-stash-in-a-worktree).

## The line-window grep that gave three answers

`ParamSpec` and `MoveDef` declarations span lines, so `grep -A3` under-reports
and a non-greedy regex can run past a short declaration and capture a later
one's field. The same question answered three ways gave 0, 5, and — walking
balanced parens — the truth.

Rule: [verification.md](verification.md#do-not-use-line-window-greps-to-ask-whether-a-declaration-contains-something).

## The corrected figure that was still wrong

A count of "three of five" was corrected to "three of four" by checking only the
denominator; the truth was two of four. The wrong number then carried the
credibility of a correction. Re-derive from source rather than patching one term.

Rule: [`AGENTS.md`](../../../AGENTS.md) — "Say who decided it".

## The comments are 30% of the code, and cutting them is the wrong fix

Measured across hand-written Dart (generated files excluded): comments are 16.9%
of lines but **30% of bytes** — line counts understate them, because comment
lines are dense prose and code lines are short. Eighty-two files (11.5%) carry
more comment bytes than the entire 8 KiB resident budget;
`callersbox_figure_dialect.dart` carries 93.5 KiB at 72% of the file, so one
`view` of it costs roughly 12× every resident rule combined.

The obvious conclusion — trim the comments — is wrong here, and the same
measurement is what rules it out. Across `lib/`: 1,429 comment lines cite an
issue number, 141 cite a design doc, 274 contain "because", 286 say
"deliberately" or "intentionally"; against 45 `Returns the ...` restatements, 5
`Creates a`, and no `// TODO` markers. The type case is `database.dart` (86% comment, 653
comment lines around 194 of code), which records why the FTS5 table deviates
from `docs/design/storage.md`, why only `(move, section)` is indexed, and why the
v14 index survives in `onCreate` after the migration floor moved to v20. Delete
that and the cost does not go away; it moves to the session that re-derives the
reasoning, gets it wrong, and "fixes" the index.

So the tool built for this
([`report_comment_weight.py`](../../../tools/ci/report_comment_weight.py))
reports and never fails a build, unlike the resident-context ratchet beside it.
The asymmetry is the point: every session pays for `AGENTS.md`, so it earns a
hard cap; only some sessions pay for a given file, and a cap there would create
pressure to delete the `because` clauses. What is actionable is placement and
read granularity, not volume.

Decided by the agent that ran the measurement, not by the maintainer. The
alternative considered and rejected was a byte cap per file with a grandfathered
baseline: it would have produced a green build and a slow erosion of the
rationale ledger, with no signal that the erosion was happening.

Rule: [session-cost.md](session-cost.md#comment-weight).

## The two comment blocks that were ledgers, not reasons

The ranking above says what is actionable is placement, not volume — this is the
first change made under it, and it is recorded because the *selection rule* is
reusable and the obvious reading of the ranking ("start deleting at the top") is
not.

Scanning every hand-written `.dart` file for contiguous comment blocks over
4 KiB found ten. Two dwarfed the rest and shared a property none of the others
had:

| Block | Before | After |
| --- | --- | --- |
| `contra_taxonomy.dart` — `contraTaxonomyVersion` log, v2–v28 | 81.3 KiB comment, 73% of file, 2,118 lines | 41.5 KiB, 59%, 1,530 lines |
| `database.dart` — schema log, v1–v25 | 43.7 KiB comment, 86% of file, 877 lines | 25.9 KiB, 79%, 628 lines |

40.7 KiB of the first sat on the single line `const int contraTaxonomyVersion =
28;`. Both were append-only ledgers of decisions already shipped: they constrain
nothing on the declaration they annotate, and they grow on every bump, so the
cost of reading either file rose monotonically forever. Both moved **verbatim**
to the design doc the code already cited, behind a one-line pointer. Repo-wide
comment bytes fell 2,841.7 KiB → 2,784.1 KiB and both files left the top of the
ranking.

What did *not* move is the load-bearing half of the same comment: the four
things a schema bump must ship, and the rule that a bump never rides a PATCH
release, are still on `CompendiumDatabase`, because those constrain the line.
Nor did the third-heaviest block (11.4 KiB on `repositories.dart`), every bullet
of which names a table that must appear in the `readsFrom` set immediately below
it. No comment anywhere was deleted.

Relocating a ledger creates one new failure mode — a later bump appends its
entry nowhere — so the move shipped with
[`check_version_history.py`](../../../tools/ci/check_version_history.py), which
fails a PR that moves either constant without adding an entry naming that
version. It was proven red before green, and then against the naive
implementation it exists to beat: a gate that asked only "did the doc change?"
passes the realistic mistake (bump to v29 while editing the v28 entry), and five
checks in `test_check_version_history.py` catch that mutant.

Decided by the agent that ran the measurement, not by the maintainer, on the
maintainer's instruction to reduce session cost in one PR. The alternative
considered and rejected was leaving the ledgers inline and narrowing reads
instead: it fixes nothing for the sessions that read the taxonomy whole, and the
blocks would have kept growing.

Rule: [session-cost.md](session-cost.md#worked-example-a-ledger-is-not-a-rationale).

## Two preflights at once exhausted the host

At 06:45 on 2026-09-22 a session had two subagents each running a full
`tools/preflight.py` in its own worktree, plus a background
`find / -iname "*.dart" | xargs grep`. The host's process reaper killed all
three, reporting "the system is running low on memory"; the note it attached
said the kill was not a failure of the command, so the subagent correctly
declined to retry and reported that it could not verify its change. One run
finally passed only after the work was serialized by hand.

The measurement, taken one step at a time on that host (16 threads, 15.9 GB RAM,
18.8 GB commit limit, 13.6 GB already committed at idle — 2.9 GB of it the agent
processes themselves):

| step | wall | peak private | system commit |
| --- | --- | --- | --- |
| `app-tests` | 196s | 5.1 GB | 18.46 GB |
| `core-tests` | 97s | 2.5 GB | 16.07 GB |
| `analyze` | 89s | 1.5 GB | 15.10 GB |
| every Python gate | seconds | megabytes | — |

Two findings, both counter to the first guess:

- **No leak.** Commit returns to the 13.6 GB baseline after every step, and
  within a step memory saws up and down with GC rather than climbing. The
  gigabytes are the steady-state cost of the toolchain, not an accumulation.
- **The cost is concurrency inside one step.** `flutter test` defaults to
  `numberOfProcessors / 2` test processes, each holding its own engine: eight
  here against two on CI's 4-core runner. `-j 4` cost 208-235s over three runs
  against 196s uncapped, and peaked at 3.3 GB against 5.1 GB — call it half a
  minute for 1.8 GB. `-j 2` cost 350s and is not worth it; capping `core-tests`
  (118s against 87s for 0.7 GB) is not either.

So the fix is not a smaller suite. `app-tests` caps concurrency
(`PREFLIGHT_TEST_JOBS` overrides), and the Dart/Flutter steps hold a
machine-wide lock so a second run queues rather than dying. The lock is a
whole-file OS lock tied to the open file, which is what makes it safe here: the
process that holds it may be killed without warning by the very reaper this
prevents, and the OS then drops the lock with no PID file to go stale.

Rule: [verification.md](verification.md#one-preflight-per-change-run-by-the-session-that-owns-the-change).

## #1314: a squashed sync pinned the merge base

`athenaeum` was then a long-lived branch synced with `main` in both directions.
A squash rewrites the merge into a single-parent commit, so git never records
the source branch as an ancestor and the merge base does not advance. PR #1314
("Merge main into athenaeum") was squash-merged this way. The *content* of
`main` landed correctly, but the merge base stayed pinned at `8f180a9a`, and
every later merge in either direction re-derived twenty-one commits of
already-resolved diff. `app/lib/main.dart`, `app/test/settings_backup_test.dart`
and `app/test/startup_sequence_test.dart` conflicted again, with the same
hunks, against resolutions that were already committed — and would have
conflicted again on every subsequent sync, because nothing about re-resolving
them teaches git where the real base is.

The rule that came out of it was to merge a sync between long-lived branches
with **Create a merge commit**. `athenaeum` has since been retired, and `main`
accepts squash merges only, so the repair below can land only on a target
branch that allows a merge commit.

If a sync has already been squashed, do not re-resolve the phantom conflicts —
that buries the problem one merge deeper. Restore the missing parent instead,
with a merge that changes no files:

```sh
git checkout athenaeum
git merge -s ours --no-ff <the-source-commit-the-squash-integrated>
git merge main        # now a normal, minimal merge
```

`-s ours` keeps the current tree and records the second parent, so the merge
base advances to `<the-source-commit>`. It asserts that the squash already
integrated that commit faithfully, which is a claim to verify before you make
it, not after — the assertion is permanent. Replay the merge the squash stood
in for and compare:

```sh
git checkout --detach <pre-squash-tip>
git merge --no-commit --no-ff <the-source-commit-the-squash-integrated>
git diff <squash-commit> -- . ':!<each><conflicted><path>'
```

An empty diff means every path git merged on its own matches the squash. Read
the conflicted paths by hand and confirm both sides survived; a file that is
absent from the squash is only correct if the branch deleted it on purpose
(`BackupControllerScope` was such a case — deleted by `athenaeum` in favour of
`SyncWriterLifecycleScope`, and older than the merge base, so its absence was
intent and not loss).

The pinned base also hides release tags. `rubric` accepts squash merges
only, so after its main sync #2791 squashed, `v0.11.1-beta` stopped being an
ancestor of `rubric`. `check_changelog_promoted.py --release-prep` picks the
previous release from the tags HEAD can reach, so it judged the unchanged
`0.11.1` against `v0.10.0-beta` as a release preparation and failed CHANGELOG
validation on every PR into `rubric` (#2794 needed its own `-s ours` merge of
`5440676f`). The repair is the same merge on `rubric`. #2795 tried it but
was squash-merged, which dropped the second parent, so the repair was opened
again (#2797) and landed with "Create a merge commit" while merge commits
were enabled for it.

Rule: [merging.md](merging.md#branch-sync-prs).

## #2222: a relabelled review left `ci` red

The `claude-review` round on head `f58751f7` failed when the maintainer's usage
limit was reached: the model stopped after 0.4 seconds with `is_error: true`
and no turns (run 44390128456, check run 135105197338). Following the
retry advice then in `code-review.md`, the label was removed and added back.
That round (run 44397299671) approved the head, but
`check_pr_review_gates.py ci` still failed, naming `claude-review`.

The cause is the check-runs API's default `filter=latest`, which keeps the
newest run of each check name within one **check suite**. The relabelled round
was a new workflow run, so a new suite (`120184486373`), and the failed run in
the old suite (`120164761182`) stayed in the default listing beside the
passing one. Re-running the failed job made attempt 2 of run 44390128456, in
the same old suite. It passed, the failed check run dropped out of the default
listing (it remains under `filter=all`), and the `ci` gate passed with 22
checks green.

A re-run is a full round, not a status refresh: attempt 2 reviewed the head
again and returned `APPROVE-WITH-NITS` with a finding the previous round had
not raised, which took another push to clear.

Rule: [code-review.md](code-review.md#retrying-a-failed-round).

## A full preflight took 47 minutes

Preflight ran every step on every run, whatever the change, and the suites grew
under it. The maintainer reported that it took exceptionally long and often
timed out, and asked for it to run only what a change can affect, at a finer
grain than "the app changed, so run the app suite". The request was made to
the agent session that wrote the change; the pull request that added this
entry quotes it.

The measurement, one run of every step at `89a9f73` on the host a cloud agent
session gets (4 cores, 15 GB, Linux), with light unrelated work on the host for
part of it:

| steps | wall |
| --- | --- |
| `app-tests` (557 test files) | 2095s |
| `core-tests` (379 test files) | 367s |
| the 47 Python gates (`sync-invariants` is 128s of it) | 215s |
| `format`, `analyze`, `fixtures` and the rest of `validate` | 126s |
| `benchmark`, `server-tests` | 20s each |
| **the whole run**, by the clock (2843.7s) | **47 min 24 s** |

What that table and the import graph said:

- **Which suite runs is most of the saving, except for the app.** A change
  under `tools/` or `docs/` needs no suite, and CI's own classifier already
  says so. But `app-tests` is 74% of the run, and an app change needs it.
- **Following imports literally selects almost everything.** 360 of the 379
  core test files, 407 of the 557 app test files and 269 of the 487 Dart
  files under the app's `lib/` import
  `package:compendium_core/compendium_core.dart`, which has an `export` line
  for 218 of the 246 Dart files under the package's `lib/`. Following an
  `export` only to the libraries whose names the importer mentions is what
  makes the graph selective. Taking each file under a package's `lib/` as the
  one changed file, the median number of test files selected is 126 of 379
  over the 246 core files and 180 of 557 over the 487 app files (90th
  percentile: 328 and 226).
- **A core change reaches most of the app.** Over the same 246 core files, one
  reaches a median of 372 of the app's 557 test files. Running those for every
  core edit would give back most of the saving, so a default run follows a
  core change into core's suite only.
- **Some tests depend on files they do not import.** 41 app, 18 core and 9
  server test files read the source tree at run time, the ratchets that search
  `lib/` among them. They run whenever their suite does.

A one-line change to `app/lib/src/screens/settings_screen.dart` selected 169
of the 557 app test files. Run by themselves on the same host, with nothing
else on it, they took 16 min 9 s (969s). The whole suite took 1791s on that
host with nothing else on it, in a run of every step with this change applied
on top of `aa7a051` (39 min 22 s in all; the table above was taken under some
load). So 30% of the files are 54% of the suite's time: what a change like
this reaches includes the slowest test files. The ten slowest of the 169 were
44% of their time.

What the selection does for whole pull requests is less than those medians
suggest, because the change a run sees just before a push is the whole branch.
Replaying the 50 first-parent commits on `main` up to `aa7a051`, each against
its parent, through `scopes_for` and `inputs_of` as merged: `app-tests` is
left out for 11, left to CI for 8 (only `compendium_core` changed), chosen
from the import graph for 4 (every app input is Dart), and run whole for 27.
In 22 of the 27 the only inputs that are not Dart are ARB files and bundled
User Guide Markdown. So the file-level selection mostly helps while a branch
is still Dart only; which steps run is what helps a finished one.

`select_dart_tests.py` reads Dart with a scanner of its own rather than the
Dart analyzer, so that preflight can plan without a toolchain and in about
four seconds. Its directives and declared names were compared, by a one-off
script, with `package:analyzer` 13.3.0 over all 1,764 Dart files of the three
packages at `89a9f73`: they agreed on every directive and on all 5,095 public
names. That comparison is not a gate. What guards the scanner in CI is its own
tests, the whole-suite fallback for a declaration it cannot account for, and
the check in `tools/test_preflight.py` that the repository's own sources still
read without a problem.

Agreeing with the analyzer on this tree did not make the first version sound.
An independent review of it, before it was proposed for merge, found five
ways it left out a test the change could break. One was live in this
repository: Markdown inside a package, changed beside Dart, was not counted
as an input, and `app/test/calendar_startup_sync_test.dart` reads a bundled
User Guide page that no import leads to. The other four took inputs the
repository does not hold today: a declaration the change deleted (the graph
only held the files as changed), a library imported only by
`flutter_test_config.dart`, a file opening with `#!` or with an annotation
that has type arguments (its directives read as none), and a variable named
with a contextual keyword (`type`) declared beside an ordinary one. Each now
has a test that failed before its fix. A second review, of the fixes, found
two of them incomplete (Markdown under the app beside a change to
`compendium_core` alone, and a part that leaves its library while its file
stays) and one that raised a false alarm on legal Dart (a variable named
`part` added to a string). What remains known and unfixed is listed at the
top of `select_dart_tests.py`.

Who decided what: the request and its grain were the maintainer's. The rules
that follow from it were the calls of the session that wrote the change, none
of them ruled on by the maintainer when it was written: a core change is not
followed into the app and server suites (rejected: running the test files it
reaches there, for the median above); exports are followed by name with a
scanner (rejected: literal following, which selects nearly everything, and the
analyzer, which needs the toolchain and a new dependency); a test that reads
the tree is recognised by its text (rejected: running none of them, or every
one of the 125 test files that import `dart:io`); a coverage floor is left to
CI after part of a suite; and `--only` runs a suite in part when a default run
would. Not built: following declarations rather than files, which a rough
probe put at a median of 139 app test files per changed app library where
following files gives 180.

The maintainer has since ruled on three questions the change left open, in
answers that the pull request which added this paragraph quotes: a core
change stays out of the app and server suites; a change that carries ARB
strings or bundled User Guide Markdown keeps running the whole app suite; and
the session that owns a change runs the scoped default, with `--all` when the
change is to the tooling itself.

Preflight now applies the last of those without being asked: a change to
`tools/preflight.py`, `tools/ci/select_dart_tests.py` or
`tools/ci/classify_changes.py` runs every step, whole. Having the tool do it,
and reading "the tooling" as those three files, are the authoring session's
calls, not the maintainer's. Prose alone had already failed once: the change
to the test-process default below was to `tools/preflight.py`, and a default
run on it selected the Python gates and the `validate` steps and no suite.

Two fixed costs in the table above were taken up next. The maintainer was
asked whether to file follow-up issues for them and answered that they should
be done at once (the same pull request quotes it); what was done about each
is the authoring session's choice. Both were measured on the same kind of
host (4 CPUs, one thread per core, 15 GB):

- **`sync-invariants`.** The gate and its tests each scan the repository, and
  each scan masked every file's strings and comments again for every check,
  and once more for every function the title check looked inside: 5,964
  maskings for 733 files, a character at a time. Masking each file once took
  the gate from 78s to 13s and its tests from 76s to 13s. The Python gates
  together (`--fast`) took 4 min 33 s at `3a8ae72` and 2 min 18 s after.
- **Test processes.** The core and app suites ran with half as many test
  processes as the host reports CPUs (`os.cpu_count()`, which counts hardware
  threads), capped at 4, so this host ran 2 and left two cores idle. Measured
  twice, the six runs one after another each time: first on `3a8ae72` with
  the masking change above applied, then on `5360ff5` with all of this change
  applied. Each cell gives the first figure, then the second:

  | test processes | `app-tests`, 169 of 557 files | `core-tests`, whole | lowest available memory, app / core |
  | --- | --- | --- | --- |
  | 2 | 1032s, 977s | 394s, 409s | 8.9, 8.6 GB / 13.1, 13.2 GB |
  | 3 | 732s, 829s | 283s, 322s | 8.7, 8.6 GB / 13.0, 13.0 GB |
  | 4 | 670s, 743s | 236s, 262s | 8.7, 8.8 GB / 13.0, 12.9 GB |

  The default is now one per reported CPU, still capped at 4. Four was the
  fastest setting for both suites both times: 35% and then 24% less time than
  2 for that part of the app suite, 40% and then 36% less for the core suite,
  for memory within 0.4 GB, and no change on a host that reports eight or
  more. One setting differed by up to 14% between the two times, so the size
  of the gain is known no better than that. Holding one back (3 here) was the
  alternative, and it was slower for both suites both times; choosing between
  them on these numbers was the authoring session's call. A run of every step
  on the second tree, at 4 processes, took 33 min 1 s by the clock: 1460s of
  it `app-tests`, 272s `core-tests`, 26s `sync-invariants`.
  Not measured: any host but this one. The default also changes where a host
  reports 2, 3, 5, 6 or 7 CPUs (from 1, 1, 2, 3 and 3 processes to 2, 3, 4, 4
  and 4), and a host with two threads to a core now gets a process per thread
  up to the cap. `PREFLIGHT_TEST_JOBS` sets it back.

A third was taken up after those: the Python gates ran one after another, on
a host with four CPUs. The maintainer was asked whether to file a follow-up
issue for running them in parallel and answered "do this now" (the pull
request that added this paragraph quotes the exchange); how it was done is
the authoring session's choice. They now run one per reported CPU, capped at
8, and the Dart/Flutter steps start when the last of them has finished.
`PREFLIGHT_GATE_JOBS` sets the count, and 1 is the run as it was. Measured on
the same kind of host, on `ab6ff70` with this change applied, every Python
gate (`--fast --all`) twice at each count:

| gates at a time | by the clock | lowest available memory |
| --- | --- | --- |
| 1 | 122s, 121s | 14.9, 14.8 GB |
| 2 | 60s, 64s | 14.8 GB |
| 3 | 41s, 44s | 14.8 GB |
| 4 | 35s, 37s | 14.8 GB |
| 8 | 35s, 40s | 14.7 GB |

Eight on four CPUs was no faster than four, so the default is the CPU count and
no more. The cap of 8 is arithmetic, not measurement: the longest gate,
`sync-invariants`, took 20 to 24 seconds of the runs at up to four with its
two commands one after the other, as they were left, and an eighth of all the
gates' time is already less than that. No host with more than 4 CPUs was
measured. The lines still come out in the order of the steps (rejected: as
each gate finishes, which shows a finished gate sooner and gives every run a
different order to compare).

Running them together is safe only while no gate depends on what another
writes, so their writes were observed in a fresh clone of the same tree, two
ways: an inotify watch on every directory of the clone, which sees a write
however its path in the clone was spelled (not one through a hard link from
outside it, nor through a memory map), and a `strace` of the file-system
calls, which shows how each was made. A comparison of the checkout before and after a run
would not do: it cannot see what is made and removed within the run, and sees
no bytecode written when the caches are warm. Nothing git tracks or would
list as untracked was written, and nothing in `.git`. Inside the checkout the
gates wrote Python's bytecode caches under `tools/`, 59 files, each under a
temporary name and renamed into place whole, and two directories under the
ignored `build/`, made and removed by the `user-docs` gate's tests and opened
by no other gate. (`build/` itself those tests make where it is missing, and
leave.) Those two had fixed names, which two runs in one checkout
would have shared; each now gets a name of its own. In the temporary
directory two runs each made 1,436 names at the top, and none was in both.
The comment on `Step.fast` asks it of whoever adds a gate, and
`tools/ci/check_gates_keep_to_themselves.py` now checks it, in CI, for a change
under `tools/` or to a `.gitignore`. Its first version ran the gates twice
from one start, and a review showed it passing the very `build/` directories
above: the first run made `build/` itself, and they came and went inside it
before the watch reached them. A second version ran them once unwatched and
then twice with the ignored directories made beforehand, and a second review
showed it passing whatever a gate writes only where it is missing, which only
a first run does. It now runs them four times under the watch: twice from a
clean clone, as a first run would, and twice with the ignored directories
there and empty. A third review showed it excusing a gate that removed
`build/` and made it again, which takes another run's files with it, and any
file under a `__pycache__` directory as bytecode; neither is excused now. A
fourth showed it passing a gate that emptied `build/` without removing it,
so the runs that start with the ignored directories there now also find a
file in each but a bytecode cache, and at the top of the temporary
directory, that stands for another run's, and any write to it fails.

What the gates made in the temporary directory, three of their tests left
there: each preflight run added 46 entries to it for good, and one session's
runs had left 4,645. The trees `test_check_doc_line_citations.py` and
`test_check_stale_comment_refs.py` made with `mkdtemp`, and the build context
the stub `docker` in `test_deploy_athenaeum.py` made with `mktemp -d`, were
never removed. They now go under directories the tests remove, and the check
fails on anything a run leaves at the top of its temporary directory: before
the fix it reported 184, the 46 in each of its four runs.

An interrupted run then killed the gates it had in flight and started no
more: on the same tree, sent an interrupt a second into a run of four at a
time, it had exited 0.12 seconds later. A killed gate did not take the
processes it had started with it, though. One outlived that run, a child of
preflight's own tests that waits up to two minutes before giving up, and it
took the two minutes. A run killed by any other signal stopped nothing
itself, which was as it had been. GNU `timeout` signals the whole process
group, and a run it ended two seconds in left nothing behind. A signal sent
to the preflight process alone left what the run had started, and that was no
longer one command: SIGTERM sent that way a second into such a run left two
gates' commands going, and both had ended by themselves six seconds later.
`timeout --foreground`, which signals the one process, left two gates'
commands in one run and four in another, gone within six seconds both times.

What a stopped run left behind was taken up next. The maintainer was asked
three things at the end of that change's report: whether to file an issue for
killing what a stopped command had started, whether to file one for a check
that a gate keeps to itself, and whether to fix two design notes that still
gave an older rule for re-taking a measurement. The answer was "Fix all three
now" (the pull request that added this paragraph quotes the exchange); taking
that as "do it" and not "file it", and how it was done, are the authoring
session's. A stop now kills, with each command, the processes that command had
started, wherever they can be listed, which is on Linux, from `/proc`. Each is
stopped, and seen to have stopped, before any is killed, and each is killed
before the one that started it, so that none starts another on its way out.
And a SIGTERM or a SIGHUP sent to the preflight process is now a stop like an
interrupt, where it used to end the run where it stood: the run kills its
commands and then ends by the signal. Measured on `7e19094` with this change
applied (and again after the merge of later changes to `main` that touch
nothing here), every Python gate four at a time, the signal sent to the
preflight process alone a second after it had three commands going, ten times
each: after an interrupt the run had exited 0.11 to 0.31 seconds later in nine
runs and 1.27 seconds later in one, after a SIGTERM 0.16 to 0.22, after a
SIGHUP 0.16 to 0.26, and of the four to ten processes then under it none was
left. `timeout --foreground` left none either, twice. A last take, after the
final round of fixes below, gave 0.16 to 0.62 seconds for ten interrupts and
0.16 to 0.32 for 130 more, 0.11 to 0.27 for sixty SIGTERMs and 0.11 to 0.22
for ten SIGHUPs. In one of those 210 runs, an interrupt, one process was still
listed under the run as it exited. It was gone within 200 seconds; the harness
did not record which it was or when it went, and none of the other 209 runs
left one. The count can come out
otherwise: on `3547f99` as it was, the same SIGTERM left eight processes, four
gates' commands and four that those had started, for six seconds, and `timeout
--foreground` left five. SIGKILL sent to the one process still leaves them
all, eight here for eleven seconds, since nothing can act on it. A real suite
was stopped as well: the app's tests, sent a SIGTERM 80 seconds in with nine
processes under the run, three of them test processes, had the run exit 0.07
seconds later. Two of the nine, killed by then, took 0.01 seconds more to go.
In an earlier take of the same stop, eight ended processes of that run stayed
listed for a second or more, until the container's first process collected
them.

A run also stops once now. Python raises a signal's exception wherever the
main thread has got to, and a second signal on the heels of the first was
raised in the middle of what the first had begun. A review of this change
before it merged sent such pairs and found processes left running, and others
left stopped; an interrupt and a SIGTERM handled one straight after the other
ended a run with "RuntimeError: release unlocked lock", out of the lock Python
was giving back as the first passed through it. So the first of an interrupt,
a SIGTERM and a SIGHUP is raised, and another that reaches the run within a
second of it is dropped. One that comes while commands are being killed is put
off until they have been, and is dropped then if that second is not yet over;
if it is, the run ends by that signal and not the first. Once the run is on
its way out, a signal does what it does to any process. Sent in pairs after
that (an interrupt and a SIGTERM in either order, a SIGHUP and then an
interrupt, two interrupts), the second from no gap to 100 ms behind the first,
to a run of four gates and to a run of one toolchain step, 200 runs left
nothing running and nothing stopped, and each ended by one of its two signals.

The same review found two ways the search for a command's processes went
wrong, and each has a guard of its own in `tools/test_preflight.py`. A process
its parent was in the middle of starting as the stop came appeared after the
listing that was believed: of 160 stops timed to land there, 19 left that
process running, and with a wait for each process to be seen stopped before
that listing, none of 160 did. And `/proc` was taken to be this process's own:
started as the first process of a new PID namespace that still showed the
outer `/proc`, a stop killed seven of eight unrelated processes whose numbers
it had read there. `/proc/self` is now asked first, for this process's number
and its parent's, and the same start sent nothing to any of the eight. The
wait has a price where a process cannot be seen to stop. One waiting in
`vfork` for a child that was stopped before it had started its program is such
a process (a program written to hold that state showed the parent in an
uninterruptible wait, the stop still pending), and the stop goes on without it
after half a second. One interrupted run of 108 took 1.02 seconds to exit
where the others took 0.11 to 0.17, and one of ten taken later 1.27 seconds.
Thirty more interrupts, with every wait for processes to stop timed, took 0.27
seconds at most, and no such wait went past 0.15 seconds, so the cause of
those two was not found.

A second review, of the change as the first had left it, found four more ways
a stop went wrong, none of them on the path a run usually takes, and each has
a guard of its own as well. A command started from the main thread, which is
every Dart and Flutter command, lost a signal the run had been started
ignoring: signals were put off while it was started, by a handler that stood
in for "ignore" too, and a handler is not carried into a new program. A run
of one such step under `nohup`, sent the SIGHUP a closing terminal sends,
failed the step, and passes now. Processes were killed in no order. One that
ends can leave a process group with no parent outside it, and the kernel sets
going whatever is stopped in such a group: of ten stops of a command with ten
or forty such groups, whose processes each started another when set going,
four left processes running, twenty in all. Killed each before the one that
started it, none of fifteen did, the last five with 150 groups. A process
whose first thread had ended while another ran on is listed as ended, and was
passed over: it and a process it had started ran on after the stop, and both
are killed now. And the wait for the gate threads kept every signal off for
as long as it lasted. Beside a process held in `vfork`, which each listing
waited out again, a command that went on starting processes took 41 and 43
seconds to stop; and with a gate thread that could not finish (an interrupt
raised, by injection, where Python had just taken the lock that thread
needed) the run was still going 46 seconds and thirty interrupts later. A
process is now waited for once, and signals are kept off that wait for thirty
seconds at most: the same injection, sent an interrupt every second and a
half, ended 33 seconds on.

A third review, of the change as the second had left it, found that a stop
could still go wrong in the first milliseconds of a run, and that its limits
did not fit together. `main` hands the gates to their threads one at a time,
and a thread has its command running before the run has any record of the
thread. A SIGTERM timed to land there (1.2 to 4.5 ms into a run of four gates
with three processes each) ended the run by the signal with one command's
processes behind it, running or stopped for good, in 26 runs of 301, and a
SIGHUP in 22 of 151. Signals are now put off until every gate has been handed
over. That alone was not enough. Of 2,076 runs of the same sweep on it none
left a process, but three ended wrong: one with "RuntimeError: release
unlocked lock", one still going 45 seconds later, and one that lost its
interrupt before the run had begun (below). The first was a single signal
raised inside Python's own wait for a gate, which is enough for what the first
review had seen two do. Where the second was waiting was not seen; a lock left
held, which a raise in that wait can also do, keeps a gate thread from
finishing. So a signal is no longer raised inside the waits the main thread
takes in turns, which are those for the gates and for a command's output and
its end. Each is taken a tenth of a second at a time, signals are put off for
each such turn, and one that came is acted on between two turns, which is why
a run takes up to a tenth of a second longer to stop than it did (the times
given above for the three signals are with this in). The sweep could not have
shown that this works, at two such endings in two thousand runs. A count aimed
at the wait itself does: a signal whose handler raises, sent 20,000 times from
another process as the main thread went into its wait for the gates, left that
wait's lock held four times and given back twice once with signals put off for
the hand-over only, and nine times and once with the turns cut to 2 ms so that
more of them were tried. With each turn held, none of 20,000 did at 2 ms, and
none of 6,000 at a tenth of a second. The sweep itself, 1,506 runs in all with
each of the three signals on Python 3.12 and on 3.13, then ended every run by
its signal with nothing left. Not done: a handler that only records the
signal, for the main thread to raise where it looks. That would leave no list
of places to keep, and would put a stop off for as long as the main thread
went without looking; choosing between the two was the authoring session's
call.

The same review showed that the thirty seconds for which signals are kept off
the gate threads' kills could be shorter than a kill, and that a signal acted
on while a kill is still going leaves that command's processes stopped for
good: 14 of 14 in a run it had slowed to show it. A hundred listings are over
in about a second unless each one waits its half second for a process that
does not stop. A chain of processes each held in `vfork`, starting another
every 20 ms, was stopped in 0.6 seconds on a quiet machine. With 3,000 idle
processes beside it, which made a listing take 43 ms and more, the stop took
59.7 seconds and a hundred listings. The search is now given up after ten
seconds as well, and the same stop took 10.3 seconds with 70 of the chain's
processes left, and in a later take 10.2 seconds with 78, where the longer
search had left 42. A test holds the limits to one another.

A fourth review, of those fixes, found the stop itself sound in 4,770 timed
runs of its own, and four things beside it. Two of the new tests needed two
gates at a time and did not ask for them, so they failed wherever the host or
`PREFLIGHT_GATE_JOBS` gave one. A test held the figures the guide gives to the
constants by reading the guide, and CI does not run that test for a change
that is only Markdown: a reworded guide would have merged green and failed the
next pull request. It now holds the constants to figures of its own, and names
the guide when one of them changes. Only the first signal that came while
signals were put off was given to its handler. That was enough while they were
put off only for a kill. With every turn of a wait held, a SIGTERM 5 ms behind
a SIGHUP that the calling program handled itself was lost, and the run went on
to its end, four times in four; each kind that came is now given, in the order
the handlers took them in (by number, for signals that arrive together), until
one's handler raises. And handlers were put back one at a time: a signal that
raised as its own was put back left the others put off until the run ended, in
3,208 of 24,224 raises in the review's count, with signals sent every
millisecond or so. They are now put back until a whole round of it is done,
and only then does what was raised go on its way, with nothing that came in
the block given after it. A fifth review, of those fixes, found the first
version of that putting back cut short by a second raise, and giving what had
come in the block after the raise: both are guarded now. The fix for the
cut-short putting back tried rounds without end, and a mutant that let a gate
thread swap handlers, which fails every time outside the main thread, hung the
tests instead of failing them. The rounds are now ten at most. A sixth review
found that where they ran out, a stand-in left in place kept every later signal
of its kind for a block that was over; it now hands the signal to its handler,
once the putting back is over. A seventh found that handing it on any sooner
let a signal go ahead of one that came before it, or come twice. An eighth
found two places, of one instruction each, where a raise or a signal forced in
with an opcode trace still leaves a stand-in keeping its signal; they were
left, as part of what a stop flag would remove.

The stop flag replaced all of it. Every one of those reviews had found a hole
in the list of places a raising handler had to be kept out of, so the handler
no longer raises: it notes the signal in a list, which takes no lock, and the
main thread raises for the first one only where it already looks, between the
turns of its waits (for its gates, for a command's output and end, and for the
toolchain lock, whose two-second turns it now takes 0.1 seconds at a time),
as each step ends, between steps, and before each command a Dart step starts. What the putting
off was for, a raise inside Python's own waiting, inside the start of a
command or a gate's thread, or half-way through a kill, can no longer happen,
so `_held_back` and its rounds, the one-second window for dropping a second
signal, and the thirty-second hold on the wait for the gates went with it. A
signal that comes while a run is stopping is now noted and nothing more; one
noted after the run last looked is raised as the run ends, ahead of any error
the run is ending by. A stop that hangs (a command stuck in the kernel, a
write to a pipe nobody reads) can no longer be broken into by a second signal;
only SIGKILL ends it. A handler someone else set for one of these signals, as
a program that calls `main` itself might, is no longer put off: it is theirs.

What a stop does not reach: a process whose parent had ended before the stop,
which nothing lists under the command (one of preflight's own tests hands a
command's output to such a process, to show that a stop does not wait for it);
and anything a command started where its processes cannot be listed. That is
macOS and Windows, neither of which was run, and a container shown another's
`/proc`: the command alone is killed there, as before. Nor does it reach
everything under a command that starts processes faster than they can be
stopped. How often is a matter of timing. One that started another every 3 ms
was caught in eight stops of ten in one take and six in another, in 0.11 to
0.91 seconds; the rest gave up after a hundred listings, about a second on,
with 56 to 60 of its processes left running. Beside a process held in `vfork`,
seven of ten were caught in one take and three in another, in 0.63 to 1.50
seconds, and the rest given up on after 1.4 to 1.5 seconds with 53 to 57 left.
A third take of three stops each caught the first all three times, in 0.75 to
0.98 seconds, and the second none of three, given up on after 1.7 to 3.3
seconds with 34 to 50 left.
And a SIGKILL that comes while a run is stopping can find processes stopped
and not yet killed: sent to a run of four gates from 0 to 120 ms after a
SIGTERM, it left one to seven of 28 processes stopped in three runs of seven
in each of two takes, and two to four in five runs of seven in a third.

A signal can still be lost in one place. One interrupt of the 453 sent in the
sweeps above, 1.6 ms into its run, was raised by Python inside its own import
of a module, where an exception has nowhere to go and is dropped, and that run
went on to its end: the run's guard was not yet in place, and it is as it was
before this change. A second place, Python's own wait for the gate threads
once the thirty seconds of holding signals off were over, went with the stop
flag: a signal that comes there now is noted. A run ending by a stop, its own
or an interrupt raised by a handler someone else set, ends by that one; a run
ending by an error of its own ends by the signal, raised once the wait is
over.

Rule: [verification.md](verification.md#what-a-default-run-selects).

Coverage was taken up after that. The maintainer reported that preflight took
an hour, and a run of every step took 57 min 58 s. Measured on the same kind of
host (4 CPUs, 15 GB), at 4 test processes, on `90dd0ae` or on it with this
change applied, which touches no Dart:

| run | wall |
| --- | --- |
| `app-tests`, whole (646 files, 13,035 tests), with coverage | 2332s |
| the same, no coverage | 1686s |
| `core-tests`, whole, with coverage | 805s |
| the same, no coverage | 117s |
| 15 of its files, a 1-in-40 sample less one slow file, no coverage | 26.7s, 26.2s |
| the same 15, with coverage | 50.0s |
| the same 15, no coverage, split over two `flutter test` runs of 2 processes | 28.7s |
| the same 15, no coverage, bundled into four files | 25.7s |

So coverage was about 22 of the 58 minutes. Each figure is one run, but for the
two of the sample. Compiling, which `flutter test`
does one file at a time, was 215s of the 1686s, which is why splitting and
bundling gained nothing. In `compendium_core`, collecting coverage is also what
opens the connection that drops (#2702) and makes `core-tests` run its suite
again; a sample of its files hit that on the one attempt made with coverage.
Whether the 805s holds such a rerun is not known: a step that passes does not
show its output.

The maintainer was asked whether default runs should skip coverage, with `--all`
and CI keeping it, and answered "skip coverage in default runs" (the pull
request that added this paragraph quotes the exchange). Four readings of that
are the authoring session's. A change to one of `SCOPING_TOOLS` still
collects it, since the maintainer's earlier answer gives that change the `--all`
run (rejected: skipping it there too). A run that cannot tell what changed, or
finds no change, skips it (rejected: keeping it, which would leave a shallow
clone's default run as slow as before). A change to a script that collects or
checks a suite's coverage collects it for that suite: an independent review
found the first version running the whole suite for such a change without
running the script. And `--only` with a floor and its suite collects it, as the
floor was asked for by name.
