# Verification and red runs

Load this chapter before any red-run that mutates the working tree, and when
deciding what a new guard test should be falsified against.

## Prove a new guard test can fail

Run it against the unfixed code and watch it go red before making it green. A
test can be structurally incapable of failing and still read as rigorous — one
surrogate-pair test was both backwards *and* unreachable (its fixture exceeded a
regex's length cap, so the code under test never ran), and still passed review.

## Choose the right thing to falsify against

"Does it fail if I undo my work?" is the wrong question; ask **"what mutation
would this test catch?"**

- For a *regression* guard, reverting the fix is the right target — but make
  sure the revert still **builds**. A revert that fails to compile proves
  nothing, and will happen if the fix and the helpers it needs are in one
  commit. Split commits so the revert target is buildable.
- For a guard on a hazard introduced by *new* behaviour, revert is the wrong
  target: the old code cannot exercise the hazard at all, so the test goes red
  for an incidental reason. Instead **mutate out the guard** — implement the
  naive version a future simplification would produce — and confirm the test
  catches that.

## Never `git stash` in a worktree

All worktrees of a repository share **one stash stack** — `refs/stash` lives in
the common git directory (`git rev-parse --git-common-dir`), not the per-worktree
one. A `git stash push` in one worktree is visible to, and poppable by, every
other, so a stash/pop pair that looks local is not.

This has caused a real near-miss: a `git stash push -- <path>` on an
already-committed file was a silent no-op, and the paired `pop` therefore popped
an entry belonging to a different worktree.

For red-run verification, restore from a ref instead — it is scoped to the
worktree and cannot touch anyone else's state.

### Commit before you mutate, and restore from *that commit* — not `HEAD`

The rule above names the mechanism (a ref, not the stash) but not the referent,
and the referent is where it bites. `git checkout HEAD -- <path>` **discards
uncommitted work**: if the change under test has not been committed yet, `HEAD`
is the state *before* it, so the "restore" wipes the file instead of removing the
mutation. The command succeeds, prints nothing, and leaves a tree that still
compiles — so the next test run reports on code that is no longer the change.

This has happened, mid-red-run, on work that was otherwise complying with the
rule. What caught it was `git status` showing the file no longer modified; a
rule fully complied with that still permits the damage is a defective rule, not
a user error.

So: **commit the change first, then mutate, then restore from that commit's
SHA.**

```sh
git commit -m "..."               # the change under test now has a SHA
# ...apply the mutation, run the test, watch it go red...
git checkout <that-sha> -- <path> # removes the mutation, keeps the change
```

Verify the restore rather than assuming it: `grep` for the mutation marker and
confirm the file still contains the change, because "the mutation is gone" and
"the change is still there" are different facts and only the first is obvious.

## Do not use line-window greps to ask whether a declaration contains something

`ParamSpec` and `MoveDef` declarations span lines, so `grep -A3` under-reports
and a non-greedy regex can run past a short declaration and capture a later
one's field. The same question answered three ways gave 0, 5, and (walking
balanced parens) the truth. Walk the delimiters.

## Run the gates locally before pushing

```sh
python3 tools/preflight.py          # the gates the branch's changes route to
python3 tools/preflight.py --all    # every gate, whatever changed
```

One entry point for the gates CI runs, including
`packages/compendium_core/tool/check_fixture_validity.dart`, which `dart test`
does **not** run over the real suites — an invalid figure param renders
literally and every test still passes, so a drifted fixture is invisible
locally. See [incidents.md](incidents.md#747-drifted-figure-fixtures-were-invisible-to-dart-test).

`.github/workflows/copilot-setup-steps.yml` installs the pinned Flutter SDK for
Copilot cloud sessions with `flutter-action`; it does not install `fvm`. Every
Dart/Flutter step here runs through `fvm`, and on a host with none on PATH the
Python gates still run and each Dart/Flutter step prints `skip` with the
reason.

## What a default run selects

Every step on every run stopped fitting a working loop
([incidents.md](incidents.md#a-full-preflight-took-47-minutes)), so a default
run is scoped to the change twice over: which steps run, and which test files a
suite step runs.

- **The change** is every path that differs between the working tree and the
  point where the branch left `origin/main`: committed, staged, unstaged and
  untracked. Another working tree inside the checkout, such as an agent's
  worktree, is not part of it. `--base REF` measures from another ref.
- **The Python gates always run.** Several read the Markdown that CI checks in
  workflows of their own on a Markdown-only pull request.
- **Each Dart/Flutter step runs when the change routes to the CI job that runs
  it**, by CI's own table, `classify()` in
  [`tools/ci/classify_changes.py`](../../../tools/ci/classify_changes.py):
  `format`, `flutter-version`, `analyze`, `l10n-drift`, `fixtures` and
  `licence-notices` (the `validate` job) for any change that is not
  Markdown-only, or that touches Markdown the job reads
  (`THIRD_PARTY_NOTICES.md`, for one), and a package's suite when CI would run
  it for that package's own inputs. A path added to the
  classifier therefore reaches the local selection in the same change, and
  `tools/test_preflight.py` fails if a step is scoped to a different job from
  the one `_checks.yml` runs it in.
- **A suite runs the test files the change reaches.** `core-tests`, `app-tests`
  and `server-tests` run the test files that import a changed file, however
  indirectly, and a changed test file runs itself.
  [`tools/ci/select_dart_tests.py`](../../../tools/ci/select_dart_tests.py)
  reads the `import`, `export` and `part` directives of the three packages'
  Dart files for this; it compiles and runs nothing. An `export` is followed by
  name: importing a library that re-exports others depends on the ones whose
  declarations the importer mentions, not on all of them. Followed literally,
  the one import of `package:compendium_core/compendium_core.dart` that most
  test files carry would reach every one of them.
- **What a change took away counts.** The graph is read from the files as they
  are now, so a changed file also answers to the names it declared at the
  branch point: a test that still mentions a declaration the change deleted or
  renamed runs. A changed file that re-exports anything, now or then, counts
  as used by everything that can see it, and so does one whose `part` lines
  changed.
- **`flutter_test_config.dart` is imported by no test** and wraps every test
  beside or below it, so the files it imports reach all of those.
- **A test file that reads the source tree always runs.** A ratchet that
  searches `lib/` for a pattern depends on files it never imports. A test file
  counts as one when the code under `test/` that it runs, itself and the
  helpers it imports, both imports `dart:io` and names a way to the sources:
  `Directory.current`, a `..` segment, a path through `lib` and the like.
- **A suite runs whole** when anything that selects it is not Dart source in
  one of the packages (a pubspec, an ARB file, an asset, a golden image, a
  fixture, `flutter_test_config.dart` itself, and Markdown inside the package
  when anything that is not Markdown changed with it), when the import graph
  cannot be read (a directive naming a workspace file that is not there, a
  file the scanner cannot follow, a deleted file that was a `part` or held
  one), and when the change reaches every test file anyway.
- **What selection can still miss** is listed at the top of
  `select_dart_tests.py`. The two that matter: a test that finds the source
  tree by a route `names_the_tree` does not recognise, and a declaration the
  scanner misreads without noticing. Nothing in CI compares the scanner with
  the Dart analyzer; the pull request's whole-suite run is what catches either.
- **A default run collects no coverage.** `core-tests` and `app-tests` run
  without it, whole or in part, because collecting it nearly doubles a small
  app test file's time. The coverage floors, `core-coverage` and
  `app-coverage`, print `omit` and the pull request's CI checks them: a change
  that drops coverage below a floor fails there, not here. `--all` collects it.
  So does a change to what does the scoping (below); a change to a script that
  collects or checks a suite's coverage, for that suite; and naming a floor
  beside its suite with `--only`, unless the suite runs in part. That default
  runs skip coverage is the maintainer's decision, and the exceptions are the
  authoring session's
  ([incidents.md](incidents.md#a-full-preflight-took-47-minutes)).
- **Which suites run is narrower than CI in one way.** The app, the server and
  `compendium_rubric` depend on `compendium_core`, so CI runs their suites for
  a core change, and the app depends on `compendium_rubric`, so CI runs the
  app suite for a change to its library or pubspec. A default run
  follows a change to either package into that package's own suite only; the
  workspace-wide `analyze` still fails one that no longer compiles against
  what depends on it. A change that breaks a dependent only in behaviour
  therefore fails on the pull request, not here. When a change touches both,
  the dependents' test files are chosen by their own packages' changes, and
  the step's line says so.
- **A step left out prints `omit` and the reason**, and counts as neither
  passed nor skipped. A suite run in part prints a `note` line first, such as
  `169 of 557 test files: 130 import what changed, 39 read the source tree`,
  and the last line counts the steps run in part. `skip` still means a gate
  that could not run for want of a toolchain, and `--require-available` fails
  on a `skip` and not on an `omit`.
- **Everything runs, whole and with coverage,** with `--all`, and when the
  change is to what does the scoping: `tools/preflight.py`,
  `tools/ci/select_dart_tests.py` or `tools/ci/classify_changes.py`.
  Everything but the coverage floors runs, and whole, when the change cannot
  be told (no `origin/main`, or no merge base because a shallow clone ends
  before the branch point) and when nothing differs at all. Except with
  `--all`, the first line of the run says which applied.
- `--only` runs the steps it names whatever changed, except a coverage floor
  named beside a suite that runs in part, which prints `omit`. A suite among them still
  runs in part when a default run would have run it in part, and whole when a
  default run would have run every step: beside a change to one of the three
  scoping files, `--only app-tests` is the whole app suite. `--only app-tests
  --all` runs it whole in any case. `--fast` runs the Python gates and asks
  git nothing.

A green default run is evidence for the steps and the test files it ran. Its
`omit` and `note` lines are the list of what it is not evidence for, and
`--list` prints them without running anything. Reach for `--all` when the
change is to `compendium_core` and its effect on the app or the server is the
point of it: a wire-model default, a registry entry, a schema bump.

A change to the tooling itself is checked with every step. The maintainer was
asked which run a session should follow, with the recommendation "the scoped
run, with `--all` when a change touches the tooling itself", and answered
"Correct" (the pull request that added this paragraph quotes the exchange).
Three things here are the authoring session's and not theirs: the reason (a
scoped run made by a changed scoper is no evidence for what it left out); the
reading of "the tooling" as the three files that decide what a run leaves
out, `tools/preflight.py`, `tools/ci/select_dart_tests.py` and
`tools/ci/classify_changes.py`; and having preflight apply the rule itself,
as `SCOPING_TOOLS`, where it was first left to whoever ran it. The cost is
that a one-line edit to any of the three makes the default run a whole one;
`--fast` stays the quick loop while editing them, and runs their own tests. A
change to any other script a run depends on is scoped like any other change,
and takes an explicit `--all` when what the run leaves out is the point.

## One preflight per change, run by the session that owns the change

The Dart/Flutter steps are expensive in memory: measured on a 16-thread, 16 GB
Windows host, `app-tests` peaks at **5.1 GB** and takes system commit to
18.46 GB of an 18.8 GB limit, `core-tests` at 2.5 GB, `analyze` at 1.5 GB. The
Python gates together cost megabytes. That budget fits one run, not two, which
is why the Dart/Flutter steps hold a machine-wide lock and a second run now
queues behind them rather than being killed by the host
([incidents.md](incidents.md#two-preflights-at-once-exhausted-the-host)).

Queueing is the fallback, not the plan. Divide the work so it is not needed:

- A subagent verifying its own edits runs the gates that cover them —
  `--fast` for the Python ratchets, `--only analyze app-tests` and the like for
  the rest. `--list` says what each step is for. `--fast` does not run
  `fixtures`, `format` or `analyze`, because they need Dart: a change to a Dart
  file or a test also runs `--only fixtures format analyze`. A test that built a
  `Figure` from a variable passed `--fast` and failed `fixtures` in CI (#1814).
- The session that owns the change runs preflight once, on the final tree,
  after its subagents have finished. A subagent's pass on a subset is not
  evidence for the merged result. A later sync with `main` whose only change
  is the merge itself is left to CI
  ([merging.md](merging.md#sync-with-main-when-its-changes-touch-yours)).
- Never run a whole-disk search (`find / …`) next to a gate run. One at 06:45 on
  2026-09-22 was reaped alongside two preflights.

`PREFLIGHT_TEST_JOBS` overrides how many test processes the core and app suites
run (default: one per CPU the host reports, capped at 4) when a host has more
or less memory to spare. `--no-lock`
runs the toolchain steps without the machine-wide lock; use it when you know
nothing else is running, not to jump a queue.

The Python gates run several at a time: one per CPU the host reports, capped
at 8, with `PREFLIGHT_GATE_JOBS` to override it (`1` runs them one after
another). All of them finish before the first Dart/Flutter step starts, and
the lines come out in the order `--list` gives, so a gate's line can wait for
a slower gate listed before it. Four at a time took the 48 gates there were
then from about two minutes to 35 to 37 seconds on a 4-CPU host
([incidents.md](incidents.md#a-full-preflight-took-47-minutes)). A gate added
to `tools/preflight.py` runs beside the others, and beside another run's in
the same checkout, so it has to keep to itself: it writes nothing that git
tracks or would list as untracked and nothing in `.git`, and whatever else it
writes, in the temporary directory or an ignored one such as `build/`, goes
under a name made for that run, as `tempfile` and `mktemp` make them. (The
ignored directory itself it may make, and then leave, but neither remove nor
empty: that takes another run's files with it.) What it makes in the temporary
directory it removes again, since every run shares that one for good. On Linux,
`tools/ci/check_gates_keep_to_themselves.py` checks it: in a clone of the
checkout it runs every gate four times under an inotify watch, twice from a
clean clone and twice with the ignored directories either of those left
there, until nothing a run started is left. It fails on a write to a tracked or untracked
path or in `.git`, and on a name both runs of a pair wrote in an ignored
directory or at the top of the temporary directory, an ignored directory a
run removed and made again among them, and on a write to a file put in those
ignored directories (other than a bytecode cache), and at the top of the
temporary directory, to stand for another run's, and on anything a run leaves
at the top of the temporary directory. CI runs it for a change
under `tools/` or to a `.gitignore`. It does not see a path spelled out under
`/tmp` rather than taken from `TMPDIR`, a write through a hard link from
outside the clone or through a memory map, the removing or emptying of an
ignored directory no gate leaves behind, a removal of only some of what is in
one that spares that file, a name that collides only some of
the time (one made from the time or a process number), nor what a gate does
only on some other host, only when it fails, or only when it is stopped
or killed.

An interrupt stops the run: it starts no more commands and kills each one in
flight. So does a SIGTERM sent to the preflight process, which is what `kill`
and `timeout --foreground` send, and a SIGHUP, which is what a closing
terminal sends; the run then ends as that signal ends any process. (A run
started with one of the two ignored, under `nohup` for one, leaves it ignored,
and so do its commands.) The signal is only noted where it comes; the run acts
on it where it looks for it, between the turns of its waits (for its gates,
for a command's output and end, and for the toolchain lock), before each
command a Dart step starts, as each step ends, before its result is reported
(a Ctrl-C reaches the step's command too, and is not reported as its
failure), and between steps, so up to 0.1 seconds after it comes, and never
in the middle of starting or killing a command. (A gate, in a thread of its
own, can start one in that time; it is killed with the rest.) The run stops
once, on the first such signal: one that
comes while it is stopping is noted and nothing more, so a run that is killing
its commands goes on until it has. For each, that is about 10 seconds at most
of finding its processes, then a wait for the command to end, which a killed
command does unless it is stuck in the kernel. A run held up there, or in
writing a line to a pipe that nothing reads, is ended only by SIGKILL. A
signal that comes after the run last looked, as it prints its last line or as
it ends by an error of its own, is acted on as the run ends, so the run still
ends by it, having first printed the error, if any, where it still can. Once the run has put the
signals back as it found them, on its way out, a signal does what it does to
any process. On
Linux a killed command takes with it the processes it had started. They are
found by their parents, so one whose parent had already ended is not found,
and runs on to its own end; and a command that starts processes faster than
they can be stopped, or whose processes do not stop, is given up on after 100
listings or 10 seconds: what had been stopped, and was then seen again under
the command, is killed, and the rest is left running. On macOS and Windows,
and in a container that is shown another's `/proc`, the command alone is
killed and what it started is left, as it was everywhere before.

A run ended by SIGKILL stops nothing: nothing can act on that signal. The
commands in flight run on to their own end unless it reached them too, as it
does when GNU `timeout -s KILL`, without `--foreground`, sends it to the
whole process group. Sent to a run that is already stopping, it can find a
command's processes stopped and not yet killed, and those stay stopped until
something sends them SIGCONT or kills them.
