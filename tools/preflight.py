#!/usr/bin/env python3
"""One local entry point for the gates CI runs.

A failure found by CI costs a wait, a log fetch, and a full re-reason at the
current prompt size; the same failure found locally costs one line. Several of
this repository's gates are also invisible to the obvious local command --
`dart test` does not run the figure-fixture ratchet over the real suites, and
`flutter test` does not run any of the Python ratchets -- so "the tests passed"
locally has never implied "CI will be green".

Usage:

    python3 tools/preflight.py            # the gates for what this branch changes
    python3 tools/preflight.py --all      # every gate, whatever changed
    python3 tools/preflight.py --list     # what would run, and why
    python3 tools/preflight.py --fast     # only the Python gates, no Dart/Flutter
    python3 tools/preflight.py --only format fixtures
    python3 tools/preflight.py --require-available

A default run is scoped to the change: the paths that differ from the branch
point on `origin/main`, committed, staged, unstaged or untracked. The Python
gates always run. Each Dart/Flutter step runs when those paths route to it, by
the table the pull request's CI uses (`tools/ci/classify_changes.py`): format,
analyze and the fixture ratchet for any change that is not Markdown-only, and a
package's suite when that package's own inputs changed.

A suite then runs only the test files the change reaches, when everything that
changed for it is Dart source: the files that import a changed file, however
indirectly, plus those that read the source tree for themselves
(`tools/ci/select_dart_tests.py`). Any other input -- a pubspec, an ARB file,
an asset, a fixture, Markdown inside the package -- runs the whole suite, as
does a change that every test file imports.

The core and app suites run without coverage unless `--all` is given: collecting
it nearly doubles a small app test file's time (incidents.md, "A full preflight
took 47 minutes"), and only the coverage floors read it. The floors are left to
the pull request's CI, which measures them over the whole suites. A change to a
script that collects or checks a suite's coverage does collect it for that
suite, as does naming the floor beside its suite with `--only`, when the suite
runs whole.

Which suites run is narrower than CI in one way, on purpose: a change to
compendium_core is followed into compendium_core's suite only. The app, the
server and compendium_rubric depend on it, and CI runs all three suites on the
pull request; here they run for their own inputs. A change to
compendium_rubric's library is followed the same way into its own suite only,
leaving the app suite, which depends on it, to CI.

A step left out prints `omit` and its reason, and counts as neither passed nor
skipped; a suite run in part says how many of its test files ran. `--all` turns
all of this off and runs every step whole, with coverage, as does a run that
finds a change to what does the scoping (this file, the test-file selector,
CI's classifier). A run that cannot tell what changed (no `origin/main`, no
merge base in a shallow clone) or finds no change at all runs every step whole
but the coverage floors. `--base REF` compares against another ref. `--only`
runs the steps it names whatever changed; a suite among them still runs in part
when a default run would run it in part, unless `--all` is given too, and a
coverage floor named beside a suite that runs in part is left out.

The Python gates run several at a time, one per CPU up to eight
(`PREFLIGHT_GATE_JOBS` overrides; 1 runs them one after another). The
Dart/Flutter steps run one at a time, after every Python gate has finished.

An interrupt, or a SIGTERM or SIGHUP sent to this process, stops the run: no
further command is started, and each one in flight is killed. On Linux the
processes that command started are killed with it; elsewhere they are left,
as they always were.

Output is one line per step, in the order `--list` gives: a step's line is
written when it and every step listed before it have finished. On failure the
first and last few lines of that step's output are shown, so both the cause at
the start and the error at the end are on screen. When there is more than that, the
whole output (stderr merged in the order it was written) goes to a log file
whose path is printed with them. A test step's output ends with the tests that
failed, named by file (`tools/ci/failing_tests.py`, which every test run goes
through, as CI's do), and that list is shown whole between the two excerpts
however long it is, so a red suite does not have to be rerun in parts to find
what failed. Nothing is retried: a red step is reported as
it failed. The one exception is inside `core-tests` when it collects coverage,
where its driver runs the whole suite again, up to its `MAX_RUNS` runs in all, while a run's only
failures are files whose VM connection dropped while they loaded (#2702).

Missing toolchains are visibly skipped by default, so cloud and local sessions
without FVM still run every applicable Python gate. Pass --require-available
to make a selected unavailable gate fail instead.

The Dart/Flutter steps hold a machine-wide lock, because their cost is measured
in gigabytes rather than seconds: on a 16-thread, 16 GB Windows host `app-tests`
alone peaked at 5.1 GB resident (eight `flutter_tester` processes plus the tool
and its compiler) and drove system commit to 18.46 GB of an 18.8 GB limit. Two
preflights at once therefore do not fit, and the failure is not a red gate --
the second run is killed by whatever reaps processes when the host runs out of
memory, which reads as an infrastructure flake and buys a retry that fails the
same way. Runs now queue instead: the lock is taken before the first Dart step
that will actually run and released at the end, so `--fast` runs and the Python
gates of a full run never wait for it. Pass --no-lock to opt out.

Exit codes: 0 = every selected step passed or was skipped, 1 = invalid selection
or a selected step failed / was unavailable under --require-available.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import contextlib
import dataclasses
import importlib
import os
import posixpath
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import traceback
from collections.abc import Iterable, Iterator, Mapping
from dataclasses import dataclass, field
from pathlib import Path, PurePath
from typing import IO, Sequence

ROOT = Path(__file__).resolve().parent.parent

# CI's own path-to-suite routing, imported rather than restated so that a path
# added to it there reaches the local selection in the same change.
sys.path.insert(0, str(ROOT / "tools" / "ci"))
import select_dart_tests  # noqa: E402
from classify_changes import classify  # noqa: E402

FAIL_HEAD_LINES = 12
FAIL_TAIL_LINES = 12

# One lock per machine, not per checkout: the constraint is the host's memory,
# and the sessions that collide are in *different* worktrees. The per-user temp
# directory is the right home for it -- every session here runs as the same user,
# and a lock that vanishes on reboot is a lock that cannot go stale across one.
TOOLCHAIN_LOCK = Path(tempfile.gettempdir()) / "callers-compendium-preflight.lock"
LOCK_POLL_SECONDS = 2.0

# One test process per CPU the host reports (`os.cpu_count()`, which counts
# hardware threads), capped at 4.
#
# The cap is what bounds memory. `flutter test` otherwise defaults to
# `numberOfProcessors / 2` test processes -- 8 on the 16-thread host this was
# measured on -- and each holds a full engine: 5.1 GB peak at 8 against 3.3 GB
# at 4, for 196s against 208-235s over three capped runs. Half a minute is
# worth 1.8 GB on a host whose spare commit is ~5 GB.
#
# Below the cap every CPU gets a process. Half of them, which this used to
# be, gave a 4-core host 2. Measured twice on one (15 GB, one thread per
# core): 4 was the fastest of 2, 3 and 4 both times, taking 24% to 35% less
# time than 2 for part of the app suite and 36% to 40% less for the core
# suite, and the lowest available memory stayed within 0.4 GB (incidents.md,
# "A full preflight took 47 minutes"). No host with another CPU count below 8
# was measured.
#
# CI pins its own concurrency (`-j 4` on the app test wrapper,
# `--concurrency=4` / `-j 4` on the other test commands, enforced by
# test_preflight.py), so neither rule reaches it.
MAX_TEST_JOBS = 4
TEST_JOBS_ENV = "PREFLIGHT_TEST_JOBS"

# How many Python gates run at once: one per CPU the host reports, capped at 8.
#
# Each gate is a process of its own, and none depends on what another writes.
# A watch on every directory of a checkout, and a trace of the gates' file
# calls, found nothing written that git tracks or would list as untracked,
# and nothing in `.git`. What they do write is Python's bytecode caches under
# `tools/`, each renamed into place whole, and files and directories under
# names made for that run, in the temporary directory and in the ignored
# `build/`. What the gates share is the CPUs, so each gets one.
# When there were 48 of them, on a 4-CPU host they took 121-122s one at a
# time, 60-64s at 2, 41-44s at 3 and 35-37s at 4; at 8, which is twice its
# CPUs, 35-40s (incidents.md, "A full preflight took 47 minutes", has both
# and the timings).
#
# The cap is where more could no longer pay, by arithmetic and not by
# measurement: the longest gate, `sync-invariants`, took 20-24s of the runs
# at up to 4, with its two commands one after the other as they are left, and
# an eighth of all the gates' time is already less than that. No host with
# more than 4 CPUs was measured.
#
# A step that runs this way has to keep to itself: see `Step.fast`.
MAX_GATE_JOBS = 8
GATE_JOBS_ENV = "PREFLIGHT_GATE_JOBS"

# How long a wait for a gate, for a command's output or its end, or for the
# toolchain lock goes on before it looks again at whether the run is being
# stopped. In the main thread it is also how long a signal that asks the run
# to stop can wait to be acted on (`stopped_by_signals`).
STOP_POLL_SECONDS = 0.1

# The signals, besides an interrupt, that stop a run: what `kill` sends unless
# told otherwise, and what a terminal sends as it closes. Left alone, either
# ends this process where it stands, and the commands it started run on.
# (Windows has the first only, and nothing there sends it.)
STOP_SIGNALS = tuple(
    getattr(signal, name) for name in ("SIGTERM", "SIGHUP") if hasattr(signal, name)
)

# Where Linux lists its processes.
PROC = Path("/proc")

# The states a thread is listed in when it can start nothing: stopped (T, and
# t by a debugger), and ended (Z, and X as it goes).
ENDED = (b"Z", b"X")
AT_REST = (b"T", b"t", *ENDED)

# How many times a stopped command's processes are listed before the ones
# found so far are killed as they stand. Each listing stops what the one
# before it missed, so two or three is the rule; this is for a command that
# starts processes faster than they can be stopped.
TREE_LISTINGS = 100

# And for how long they are listed. A hundred listings are over in a second
# or so, unless each one waits `REST_SECONDS` for a process that does not
# stop, or the machine has processes enough to make a listing slow.
TREE_SECONDS = 10.0

# How long a round of stopped processes is waited for to have stopped before
# they are listed again. A process stops a moment after it is sent the signal;
# this is for one that does not. Another user's is one. So is one waiting in
# `vfork` for a child that was itself stopped before it had started its
# program: it stops only when that child is let go, which here is when both
# are killed.
REST_SECONDS = 0.5

# What a step answers for, and so which changes select it in a default run.
# ALWAYS steps run on every invocation. Each of the others is named after the
# `_checks.yml` job that runs the same command, and is selected by the classifier
# output that makes `ci.yml` run that job (see `scopes_for`).
ALWAYS = "always"
VALIDATE = "validate"
CORE = "core"
RUBRIC = "rubric"
APP = "app"
SERVER = "server"
SCOPE_CI_OUTPUT = {
    VALIDATE: "validation_changed",
    CORE: "core_tests_changed",
    RUBRIC: "rubric_tests_changed",
    APP: "app_tests_changed",
    SERVER: "server_tests_changed",
}
CORE_PREFIX = b"packages/compendium_core/"
# The app depends on compendium_rubric as it does on compendium_core
# (ADR-008 §5.6), and a change to it leaves the app suite to CI the same way.
RUBRIC_PREFIX = b"packages/compendium_rubric/"
# Stands for "some change that is not Markdown" when CI's table is asked which
# suites one path selects. It is no path of this repository, and selects none.
NOT_MARKDOWN = b"<a change that is not Markdown>"
DEFAULT_BASE = "origin/main"
# The zone the core, app and server suites run in: `APP_TEST_TZ` in
# `tools/ci/run_app_tests_with_coverage.py` says why. Copied rather than
# imported, so neither coverage wrapper is one of SCOPING_TOOLS;
# `tools/test_preflight.py` holds it equal to theirs and to the `TZ` that
# `_checks.yml` sets for the server suite.
TEST_TZ = "Pacific/Honolulu"
# What decides which steps and test files a default run leaves out. A run
# scoped by a changed one of these is no evidence for what it left out, so a
# change to any of them runs every step, whole. The maintainer's rule is
# `--all` for a change to the tooling itself (verification.md, "What a default
# run selects"); which files that means is this list's reading of it: every
# file under `tools/` that importing this one loads, which
# `tools/test_preflight.py` holds it to.
SCOPING_TOOLS = frozenset(
    {
        b"tools/preflight.py",
        b"tools/ci/select_dart_tests.py",
        b"tools/ci/classify_changes.py",
    }
)

# What collects and checks each suite's coverage. A change to one of these runs
# that suite with coverage: without it, the run would not reach what changed.
# CI's table routes each to its suite, which it runs whole, not being Dart.
COVERAGE_TOOLS = {
    "core-tests": frozenset(
        {
            b"tools/ci/run_core_tests_with_coverage.py",
            b"tools/ci/check_core_coverage.py",
        }
    ),
    "app-tests": frozenset(
        {
            b"tools/ci/run_app_tests_with_coverage.py",
            b"tools/ci/check_app_coverage.py",
        }
    ),
}

# The workspace's packages (the root pubspec's `workspace:` list less
# packages/compendium_rubric, whose step runs its suite whole; test_preflight.py
# holds this to that). Their Dart files are the import graph a
# suite's test files are chosen from.
PACKAGE_DIRECTORIES = ("packages/compendium_core", "app", "server")

def command_characters(windows: bool) -> int:
    """The longest command line a suite's chosen test files are spelled out
    on; past it they are split over several runs.

    On Windows `fvm` and the SDK's `flutter` are batch files, and cmd.exe
    refuses a line of more than 8191 characters, measured after each has put
    its own paths around the arguments it was given: `flutter.bat` alone adds
    four absolute ones. 6000 leaves them 2191. Not run on Windows: the figure
    is from reading the SDK's batch file. Elsewhere the limit is the kernel's,
    and far off.
    """
    return 6000 if windows else 100_000


COMMAND_CHARACTERS = command_characters(os.name == "nt")


@dataclass(frozen=True)
class Suite:
    """A package's test files, for a step that can run only some of them, or
    all of them without collecting coverage."""

    # The package, from the repository root; its tests are under `test/`.
    directory: str
    # Runs the test files named after it, or every one when none is...
    runner: tuple[str, ...]
    # ...as paths relative to this directory, where it is run ("" is the root).
    run_from: str
    # Commands the step runs first whichever files are chosen.
    first: tuple[tuple[str, ...], ...] = ()


@dataclass(frozen=True)
class Step:
    name: str
    why: str
    commands: tuple[tuple[str, ...], ...]
    cwd: Path = ROOT
    # True when the step needs no Dart/Flutter toolchain, so `--fast` can run
    # it in seconds. Not the same as pure-stdlib: `release-tooling` is a fast
    # step that needs the `cryptography` wheel, and reports SKIP without it.
    #
    # These are also the steps that run several at a time (GATE_JOBS), in no
    # fixed order, and two runs can be going in one checkout. So a gate
    # writes nothing that git tracks or would list as untracked, and nothing
    # in `.git`; whatever else it writes (in the temporary directory, or an
    # ignored one such as `build/`) goes under a name made for that run, as
    # `tempfile` and `mktemp` make them. The ignored directory itself a gate
    # may make, and then leave, but neither remove nor empty: that takes
    # another run's files with it. What a gate makes in the temporary
    # directory it removes again: every run shares that one, for good.
    # Python's own bytecode caches need no care.
    # `tools/ci/check_gates_keep_to_themselves.py` checks this on Linux, in
    # CI for a change under `tools/` or to a `.gitignore`, by running every
    # gate under a watch; its docstring says what it cannot see.
    # Not a step here: it runs the gates, this among them.
    fast: bool = True
    # Executable that must be on PATH, or an import that must resolve, for this
    # step to mean anything. A missing one is reported as SKIP with the reason,
    # never as a pass: a step that silently no-ops is worse than one that fails.
    needs_binary: str | None = None
    needs_import: str | None = None
    needs_path: Path | None = None
    # One of the scopes above. The Python gates stay ALWAYS: together they cost
    # megabytes, and several read the Markdown that CI checks in workflows of
    # their own on a Markdown-only pull request.
    scope: str = ALWAYS
    # Set on a step that runs a package's test suite: `commands` runs all of
    # it, and this says how to run part, or all without coverage.
    suite: Suite | None = None
    # Set on a step that reads the coverage report the named suite step's
    # `commands` leave behind. A run that collects no coverage for that suite
    # leaves this step out (`without_coverage`).
    coverage_of: str | None = None
    # Variables set for every command the step runs, whole or in part, on top
    # of preflight's own environment.
    env: tuple[tuple[str, str], ...] = ()


def _jobs(environ: Mapping[str, str], name: str, cap: int, cpu_count: int | None) -> int:
    """The override in the variable `name`, or one per CPU up to `cap`.

    A host that cannot say how many cores it has gets the cap.

    Raises ValueError for an unusable override rather than falling back to the
    default: a typo in a variable that is there to bound what a run costs
    should say so, not silently restore the run it was set to prevent.
    """
    override = environ.get(name)
    if override is not None:
        try:
            jobs = int(override)
        except ValueError:
            raise ValueError(f"{name}={override!r} is not an integer") from None
        if jobs < 1:
            raise ValueError(f"{name}={override!r} must be at least 1")
        return jobs
    return max(1, min(cap, cpu_count or cap))


def test_jobs(environ: Mapping[str, str], cpu_count: int | None) -> int:
    """Concurrency for the core and app test steps: see MAX_TEST_JOBS."""
    return _jobs(environ, TEST_JOBS_ENV, MAX_TEST_JOBS, cpu_count)


def gate_jobs(environ: Mapping[str, str], cpu_count: int | None) -> int:
    """How many Python gates run at once: see MAX_GATE_JOBS."""
    return _jobs(environ, GATE_JOBS_ENV, MAX_GATE_JOBS, cpu_count)


try:
    TEST_JOBS = test_jobs(os.environ, os.cpu_count())
    GATE_JOBS = gate_jobs(os.environ, os.cpu_count())
except ValueError as error:
    sys.exit(f"preflight: {error}")


def _lock_exclusive(handle: IO[str]) -> None:
    """Take a whole-file advisory lock, or raise OSError if another run holds it.

    Both implementations are tied to the open file, so the OS drops the lock when
    this process exits however it exits -- including the low-memory kill this
    lock exists to prevent. That is why there is no PID file and no staleness
    check: a lock that outlives its holder would need one, and this cannot.
    """
    if os.name == "nt":
        import msvcrt

        msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
    else:
        import fcntl

        fcntl.flock(handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)


def _unlock(handle: IO[str]) -> None:
    if os.name == "nt":
        import msvcrt

        msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)
    else:
        import fcntl

        fcntl.flock(handle.fileno(), fcntl.LOCK_UN)


@contextlib.contextmanager
def toolchain_lock() -> Iterator[None]:
    """Serialize the Dart/Flutter steps against every other preflight on the host."""
    with open(TOOLCHAIN_LOCK, "a+", encoding="utf-8") as handle:
        announced = False
        while True:
            try:
                _lock_exclusive(handle)
                break
            except OSError:
                if not announced:
                    print(
                        f"wait {'toolchain':16} another preflight holds "
                        f"{TOOLCHAIN_LOCK.name}; queued behind it",
                        flush=True,
                    )
                    announced = True
                # In turns of STOP_POLL_SECONDS, so that a stop asked for
                # meanwhile is acted on as soon as it is in the other waits.
                waited = time.monotonic() + LOCK_POLL_SECONDS
                while time.monotonic() < waited:
                    time.sleep(STOP_POLL_SECONDS)
                    stop_if_asked()
        try:
            yield
        finally:
            _unlock(handle)


def py(*args: str) -> tuple[str, ...]:
    if not args:
        return (sys.executable,)

    # Automatically switch separators based on the host OS
    normalized_script = str(PurePath(args[0]))
    remaining_args = args[1:]

    return (sys.executable, normalized_script, *remaining_args)


def fvm(*args: str) -> tuple[str, ...]:
    return ("fvm", *args)


def fvm_py(*args: str) -> tuple[str, ...]:
    return fvm("exec", *py(*args))


def naming_failures(up: str, *test_command: str) -> tuple[str, ...]:
    """`test_command` (a `dart test` or `flutter test`) run so that a failed run
    ends by naming the tests that failed, as CI's test steps do
    (tools/ci/failing_tests.py). `up` is the way from the directory it runs in
    to the repository root: "" for the root itself."""
    return fvm_py(f"{up}tools/ci/failing_tests.py", "--", *test_command)


STEPS: tuple[Step, ...] = (
    Step(
        "preflight",
        "the local CI-gate selector and availability policy",
        (py("tools/test_preflight.py"),),
    ),
    Step(
        "classify-gate",
        "the CI path-classification gate's own logic (routes changes to their guards)",
        (py("tools/ci/test_classify_changes.py"),),
    ),
    Step(
        "dart-test-selection",
        "which Dart test files a change reaches: the import graph behind a suite run in part",
        (py("tools/ci/test_select_dart_tests.py"),),
    ),
    Step(
        "agent-context",
        "resident agent instructions stay within their byte budget",
        (
            py("tools/ci/test_check_agent_context_budget.py"),
            py("tools/ci/check_agent_context_budget.py"),
        ),
    ),
    Step(
        "conflict-markers",
        "no tracked text file holds a leftover merge-conflict marker",
        (
            py("tools/ci/test_check_conflict_markers.py"),
            py("tools/ci/check_conflict_markers.py"),
        ),
    ),
    Step(
        "branch-citations",
        "docs and code comments cite no git branch but main, and a decision-sheet "
        "citation in either common wording names a question recorded on main",
        (
            py("tools/ci/test_check_branch_citations.py"),
            py("tools/ci/check_branch_citations.py"),
        ),
    ),
    Step(
        "doc-gate-references",
        "developer docs cite only tool scripts that exist, and cited gates have tests",
        (
            py("tools/ci/test_check_doc_gate_references.py"),
            py("tools/ci/check_doc_gate_references.py"),
        ),
    ),
    Step(
        "doc-link-targets",
        "every relative Markdown link points at a file, and a heading, that exists",
        (
            py("tools/ci/test_check_doc_link_targets.py"),
            py("tools/ci/check_doc_link_targets.py"),
        ),
    ),
    Step(
        "pr-gates",
        "the merge-readiness gate script itself still works",
        (py("tools/ci/test_check_pr_review_gates.py"),),
    ),
    Step(
        "issue-triage",
        "the script that checks and applies Claude's proposed issue triage",
        (py("tools/ci/test_claude_issue_triage.py"),),
    ),
    Step(
        "gate-isolation",
        "the check that each Python gate keeps to itself still catches one that "
        "does not (the check itself runs every gate four times, in CI, not here)",
        (py("tools/ci/test_check_gates_keep_to_themselves.py"),),
    ),
    Step(
        "comment-weight",
        "the comment-weight reporter's own logic (the report itself is on demand)",
        (py("tools/ci/test_report_comment_weight.py"),),
    ),
    Step(
        "package-changelog-advisory",
        "the package-changelog advisory's own logic (the report itself is PR-only)",
        (py("tools/ci/test_report_missing_package_changelog.py"),),
    ),
    Step(
        "figure-namesakes-advisory",
        "the figure-namesake advisory's own logic (the report itself is PR-only)",
        (py("tools/ci/test_report_figure_namesakes.py"),),
    ),
    Step(
        "app-version",
        "the app release-version format and kAppVersion match app/pubspec.yaml",
        (
            py("tools/ci/test_check_app_version.py"),
            py("tools/ci/check_app_version.py"),
        ),
    ),
    Step(
        "linux-runner",
        "the Linux build legs run in the ubuntu:22.04 container that sets the documented glibc floor, and check the bundle against it",
        (
            py("tools/ci/test_check_linux_build_runner.py"),
            py("tools/ci/test_check_linux_glibc_floor.py"),
        ),
    ),
    Step(
        "build-fetch-retry",
        "CI re-runs a Dart or Flutter command on a known fetch failure only, never on a real one, and every such command goes through the wrapper",
        (py("tools/ci/test_retry_transient.py"),),
    ),
    Step(
        "failing-tests",
        "a failed test run ends by naming the tests that failed, in CI's job summary and in preflight's excerpt",
        (py("tools/ci/test_failing_tests.py"),),
    ),
    Step(
        "apple-native-tests",
        "CI's ios and macos build legs run the native Swift RunnerTests when Apple native code changes",
        (
            py("tools/ci/test_check_apple_native_tests.py"),
            py("tools/ci/check_apple_native_tests.py"),
        ),
    ),
    Step(
        "android-unit-tests",
        "ci.yml's Android build leg runs the Kotlin JVM unit tests after the build",
        (py("tools/ci/test_check_android_unit_tests.py"),),
    ),
    Step(
        "ios-privacy-manifest",
        "each shipped iOS target's privacy manifest declares the required-reason APIs its code uses",
        (
            py("tools/ci/test_check_ios_privacy_manifest.py"),
            py("tools/ci/check_ios_privacy_manifest.py"),
        ),
    ),
    Step(
        "android-intents",
        "no BROWSABLE VIEW intent filter lets a web page open a file: or content: URI",
        (
            py("tools/ci/test_check_android_intent_filters.py"),
            py("tools/ci/check_android_intent_filters.py"),
        ),
    ),
    Step(
        "windows-company-name",
        "the Windows CompanyName resource still names the folders v0.8.1 used",
        (
            py("tools/ci/test_check_windows_company_name.py"),
            py("tools/ci/check_windows_company_name.py"),
        ),
    ),
    Step(
        "debug-print",
        "no unguarded debugPrint reaches a release build",
        (
            py("tools/ci/test_check_debug_print.py"),
            py("tools/ci/check_debug_print.py"),
        ),
    ),
    Step(
        "l10n-unused",
        "every ARB key is referenced by app code",
        (
            py("tools/ci/test_check_l10n_unused.py"),
            py("tools/ci/check_l10n_unused.py"),
        ),
    ),
    Step(
        "arb-quote-style",
        "app_en.arb uses straight quotes (allow-list burns down)",
        (
            py("tools/ci/test_check_arb_quote_style.py"),
            py("tools/ci/check_arb_quote_style.py"),
        ),
    ),
    Step(
        "stale-comment-refs",
        "comment citations resolve to code (count ceiling)",
        (
            py("tools/ci/test_check_stale_comment_refs.py"),
            py("tools/ci/check_stale_comment_refs.py"),
        ),
    ),
    Step(
        "doc-line-citations",
        "docs cite by symbol, heading or file, not `file.dart:N`, `doc.md:N` or bare `:N` line (count ceiling)",
        (
            py("tools/ci/test_check_doc_line_citations.py"),
            py("tools/ci/check_doc_line_citations.py"),
        ),
    ),
    Step(
        "kdf-override",
        "no production code assigns the test-only sync KDF iteration override",
        (
            py("tools/ci/test_check_kdf_override_unassigned.py"),
            py("tools/ci/check_kdf_override_unassigned.py"),
        ),
    ),
    Step(
        "caught-errors",
        "every caught user-facing error reaches the diagnostic log",
        (
            py("tools/ci/test_check_caught_error_logged.py"),
            py("tools/ci/check_caught_error_logged.py"),
        ),
    ),
    Step(
        "hot-path-regexp",
        "no per-call RegExp( in the import dedupe and figure-parsing hot paths",
        (
            py("tools/ci/test_check_hot_path_regexp.py"),
            py("tools/ci/check_hot_path_regexp.py"),
        ),
    ),
    Step(
        "export-guard-catches",
        "export/share/backup files catch Object, not Exception",
        (
            py("tools/ci/test_check_export_guard_catches.py"),
            py("tools/ci/check_export_guard_catches.py"),
        ),
    ),
    Step(
        "archive-key-versions",
        "every archive entity key names the version case that stamps it",
        (
            py("tools/ci/test_check_archive_key_versions.py"),
            py("tools/ci/check_archive_key_versions.py"),
        ),
    ),
    Step(
        "settings-reads",
        "raw settings reads filter deleted_at IS NULL",
        (
            py("tools/ci/test_check_settings_marker_reads.py"),
            py("tools/ci/check_settings_marker_reads.py"),
        ),
    ),
    Step(
        "preference-encode",
        "live-preference handlers persist exactly their descriptor's encode",
        (
            py("tools/ci/test_check_preference_encode.py"),
            py("tools/ci/check_preference_encode.py"),
        ),
    ),
    Step(
        "join-columns",
        "repository joins onto dances carry useColumns or a marker",
        (
            py("tools/ci/test_check_join_use_columns.py"),
            py("tools/ci/check_join_use_columns.py"),
        ),
    ),
    Step(
        "sync-resolve-alias-loops",
        "no per-item store.resolveAlias awaited inside a sync loop",
        (
            py("tools/ci/test_check_sync_resolve_alias_loops.py"),
            py("tools/ci/check_sync_resolve_alias_loops.py"),
        ),
    ),
    Step(
        "sync-invariants",
        "soft-delete joins, sync writes, certificate hatches, and normalizers",
        (
            py("tools/ci/test_check_sync_invariants.py"),
            py("tools/ci/check_sync_invariants.py"),
        ),
    ),
    Step(
        "schema-gate",
        "the schema gate's own logic: bump evidence, retired and released versions",
        (py("tools/ci/test_check_schema_migration.py"),),
    ),
    Step(
        "version-history",
        "the version-ledger gate's own logic (the gate itself is PR-only)",
        (py("tools/ci/test_check_version_history.py"),),
    ),
    Step(
        "version-bump-policy",
        "the vNext bump gate's own logic (the gate itself is PR-only)",
        (py("tools/ci/test_check_version_bump_policy.py"),),
    ),
    Step(
        "release-pr-title",
        "the release-PR title gate's own logic (the gate itself is PR-only)",
        (py("tools/ci/test_check_release_pr_title.py"),),
    ),
    Step(
        "claude-isolation",
        "the Claude-workflow isolation gate's own logic (the gate itself is PR-only)",
        (py("tools/ci/test_check_claude_workflow_isolation.py"),),
    ),
    Step(
        "changelog-gate",
        "the CHANGELOG promotion gate's own logic",
        (py("tools/ci/test_check_changelog_promoted.py"),),
    ),
    Step(
        "changelog-structure",
        "every compiled CHANGELOG well-formed, every pending changelog.d fragment valid, "
        "and a release-preparation tree's notes as the tag will check them",
        # Mirrors ci.yml's changelog-structure-gate step for step. The fragment
        # compiler's --check used to run only in CI, so a malformed fragment --
        # the most common PR shape, since every user-visible change adds one --
        # passed --fast and failed on the PR.
        (
            py("tools/ci/test_check_changelog_structure.py"),
            py("tools/release/test_compile_changelog_fragments.py"),
            py("tools/release/compile_changelog_fragments.py", "--check"),
            py("tools/ci/check_changelog_structure.py"),
            # CI's release-preparation check. A shallow local clone has no tags
            # to compare with, so here it says it skipped (`git fetch --tags
            # origin` to run it); CI fetches the tags and never skips.
            py("tools/ci/check_changelog_promoted.py", "--release-prep", "--allow-missing-tags"),
        ),
    ),
    Step(
        "l10n",
        "translation ARBs: parity, freshness, content safety, full coverage",
        (
            py("tools/ci/test_arb_translate.py"),
            py("tools/ci/arb_translate.py", "validate", "--all"),
            py("tools/ci/test_check_arb_translation_coverage.py"),
            py("tools/ci/check_arb_translation_coverage.py"),
        ),
    ),
    Step(
        "user-docs",
        "docs/user is the single source of the in-app bundle, and guides render",
        (
            py("tools/ci/test_sync_user_docs.py"),
            py("tools/ci/sync_user_docs.py", "--check"),
            py("tools/site/test_markdown_to_html.py"),
            py("tools/site/test_render_user_docs.py"),
            py("tools/site/test_privacy_policy.py"),
            py("tools/site/render_user_docs.py", "--check"),
        ),
    ),
    Step(
        "release-tooling",
        "release identity / SBOM / metadata / notes / Pages publishing",
        (
            py("tools/release/test_bash.py"),
            py("tools/release/test_apprun.py"),
            py("tools/release/test_android_version_code.py"),
            py("tools/release/test_check_beta_prerelease_history.py"),
            py("tools/release/test_gen_sbom.py"),
            # Its cmake -P tests are the pdfium-verifier step, which SKIPs without cmake.
            py("tools/release/test_pdfium_pin.py", "--without-cmake"),
            py("tools/release/test_gen_release_metadata.py"),
            py("tools/release/test_gen_release_notes.py"),
            py("tools/release/test_gen_recovery_provenance.py"),
            py("tools/release/test_release_workflow_recovery.py"),
            py("tools/release/test_release_lines.py"),
            py("tools/release/test_release_meta_lines.py"),
            py("tools/release/test_push_release_tag.py"),
            py("tools/release/test_forward_port_changelog.py"),
            py("tools/release/test_deploy_athenaeum.py"),
            py("tools/release/test_release_windows_crt.py"),
            py("tools/release/test_linux_desktop_integration.py"),
            py("tools/release/test_windows_file_association.py"),
            py("tools/release/test_macos_dmg.py"),
            py("tools/release/test_resolve_release_codename.py"),
            py("tools/release/test_publish_pages_manifest.py"),
            py("tools/release/test_publish_pages_site.py"),
            py("tools/release/test_check_pages_signature_files.py"),
        ),
        needs_import="cryptography.hazmat.primitives.asymmetric.ed25519",
    ),
    Step(
        "pdfium-verifier",
        "the pdfium pre-download and hash verifier, run under cmake -P",
        (py("tools/release/test_pdfium_pin.py", "--cmake-only"),),
        needs_binary="cmake",
    ),
    Step(
        "core-flutter-free-tests",
        "the Flutter-free core guard's comment-safe source and graph logic",
        (py("tools/ci/test_check_core_flutter_free.py"),),
    ),
    Step(
        "core-coverage-tests",
        "the Flutter-free core coverage-floor calculation",
        (py("tools/ci/test_check_core_coverage.py"),),
    ),
    Step(
        "app-coverage-tests",
        "the app coverage-floor calculation and the stale-report cleanup",
        (py("tools/ci/test_check_app_coverage.py"),),
    ),
    Step(
        "flutter-version-tests",
        "the .fvmrc-vs-toolchain guard's banner parsing and verdict",
        (py("tools/ci/test_check_flutter_version.py"),),
    ),
    Step(
        "unzip-shim-tests",
        "the 7-Zip stand-in for unzip that the Windows builds give flutter-action",
        (py("tools/ci/test_unzip_via_7z.py"),),
        needs_binary="7z",
    ),
    Step(
        "ios-sdk-floor-tests",
        "the App Store iOS SDK floor guard's version parsing and verdict",
        (py("tools/ci/test_check_ios_sdk_floor.py"),),
    ),
    Step(
        "ios-build-runner",
        "ci.yml and release.yml build iOS on the same runner image, and both run the SDK floor check",
        (py("tools/ci/test_check_ios_build_runner.py"),),
    ),
    Step(
        "format",
        "dart format (resolves packages first, as CI does)",
        (
            # Without .dart_tool/package_config.json, `dart format` cannot read
            # each package's analysis options and reports unchanged files as
            # changed: a fresh clone's first run failed here (audit BASE-01).
            fvm("flutter", "pub", "get", "--enforce-lockfile"),
            fvm("dart", "format", "--output=none", "--set-exit-if-changed", "."),
        ),
        fast=False,
        scope=VALIDATE,
        needs_binary="fvm",
    ),
    Step(
        "flutter-version",
        "the installed Flutter SDK matches .fvmrc",
        (fvm_py("tools/ci/check_flutter_version.py"),),
        fast=False,
        scope=VALIDATE,
        needs_binary="fvm",
    ),
    Step(
        "analyze",
        "flutter analyze --fatal-infos",
        (fvm("flutter", "analyze", "--fatal-infos"),),
        fast=False,
        scope=VALIDATE,
        needs_binary="fvm",
    ),
    Step(
        "l10n-drift",
        "committed localizations match the ARB-generated output; normalised apostrophes render unchanged",
        (
            fvm_py("tools/ci/check_l10n_drift.py"),
            fvm_py("tools/ci/test_arb_quote_style_gen_l10n.py"),
        ),
        fast=False,
        scope=VALIDATE,
        needs_binary="fvm",
    ),
    Step(
        "core-flutter-free",
        "compendium_core's and compendium_rubric's dependency closures and source directives exclude Flutter",
        (fvm_py("tools/ci/check_core_flutter_free.py"),),
        fast=False,
        scope=CORE,
        needs_binary="fvm",
    ),
    Step(
        "fixtures",
        "figure fixtures are valid under the taxonomy -- `dart test` does NOT check this",
        (fvm("dart", "run", "tool/check_fixture_validity.dart"),),
        cwd=ROOT / "packages" / "compendium_core",
        fast=False,
        scope=VALIDATE,
        needs_binary="fvm",
    ),
    Step(
        "licence-notices",
        "THIRD_PARTY_NOTICES.md carries every notice in full, as CI's validate job checks",
        (
            naming_failures(
                "../", "flutter", "test", f"--concurrency={TEST_JOBS}", "test/licenses_notice_test.dart"
            ),
        ),
        cwd=ROOT / "app",
        fast=False,
        scope=VALIDATE,
        needs_binary="fvm",
    ),
    Step(
        "core-tests",
        "compendium_core suite (with CI-equivalent LCOV when coverage is collected)",
        (fvm_py("tools/ci/run_core_tests_with_coverage.py", "-j", str(TEST_JOBS)),),
        fast=False,
        scope=CORE,
        needs_binary="fvm",
        # As for app-tests below.
        env=(("TZ", TEST_TZ),),
        suite=Suite(
            "packages/compendium_core",
            naming_failures("../../", "dart", "test", "-j", str(TEST_JOBS)),
            run_from="packages/compendium_core",
        ),
    ),
    Step(
        "core-coverage",
        "compendium_core's generated-source-excluded 80% coverage floor",
        (fvm_py("tools/ci/check_core_coverage.py"),),
        fast=False,
        scope=CORE,
        needs_binary="fvm",
        coverage_of="core-tests",
    ),
    Step(
        "rubric-tests",
        "compendium_rubric Flutter-free guard, analyzer and suite",
        (
            # The guard reads the whole workspace from the repository root,
            # wherever it is run from; CI runs it in the rubric job too, from
            # the same directory.
            fvm_py("../../tools/ci/check_core_flutter_free.py"),
            fvm("dart", "analyze"),
            naming_failures("../../", "dart", "test", "-j", str(TEST_JOBS)),
        ),
        cwd=ROOT / "packages" / "compendium_rubric",
        fast=False,
        scope=RUBRIC,
        needs_binary="fvm",
    ),
    Step(
        "benchmark",
        "compendium_core search benchmark",
        (fvm("dart", "run", "benchmark/search_benchmark.dart"),),
        cwd=ROOT / "packages" / "compendium_core",
        fast=False,
        scope=CORE,
        needs_binary="fvm",
    ),
    Step(
        "app-tests",
        "app suite (includes the privacy classification ratchets)",
        (fvm_py("tools/ci/run_app_tests_with_coverage.py", "-j", str(TEST_JOBS)),),
        fast=False,
        scope=APP,
        needs_binary="fvm",
        # The coverage wrapper sets it too, for CI; a run without coverage
        # calls `flutter test` directly, so the step carries it as well.
        env=(("TZ", TEST_TZ),),
        suite=Suite(
            "app",
            naming_failures("../", "flutter", "test", f"--concurrency={TEST_JOBS}"),
            run_from="app",
        ),
    ),
    Step(
        "app-coverage",
        "the app's generated-source-excluded line-coverage floor (reads app-tests' report)",
        (fvm_py("tools/ci/check_app_coverage.py"),),
        fast=False,
        scope=APP,
        needs_binary="fvm",
        coverage_of="app-tests",
    ),
    Step(
        "app-week-strip-tz",
        "the week strip's test file in a zone with daylight saving, as CI's app-tests job runs it",
        (
            naming_failures(
                "../",
                "flutter",
                "test",
                f"--concurrency={TEST_JOBS}",
                "test/widgets/weekday_header_strip_test.dart",
            ),
        ),
        cwd=ROOT / "app",
        fast=False,
        scope=APP,
        needs_binary="fvm",
        # Not TEST_TZ: the main suite's zone has no clock change, which is
        # what this step exists for (#3155).
        env=(("TZ", "America/New_York"),),
    ),
    Step(
        "server-tests",
        "Athenaeum server analyzer and endpoint suite",
        (
            fvm("dart", "analyze", "."),
            naming_failures("../", "dart", "test", "test"),
        ),
        # From the package, as `_checks.yml`'s server job runs it. From the
        # repository root, `dart test server/test` hands the test VM no native
        # assets, so every test that opens package:sqlite3 fails to load
        # libsqlite3.so; from here the same suite passes.
        cwd=ROOT / "server",
        fast=False,
        scope=SERVER,
        needs_binary="fvm",
        needs_path=ROOT / "server" / "pubspec.yaml",
        # The suite has no wrapper script (CI sets `TZ` on its step), so this
        # is where a preflight run, whole or in part, gets it.
        env=(("TZ", TEST_TZ),),
        suite=Suite(
            "server",
            naming_failures("../", "dart", "test"),
            run_from="server",
            first=(fvm("dart", "analyze", "."),),
        ),
    ),
)


def _unavailable(step: Step) -> str | None:
    if step.needs_path and not step.needs_path.is_file():
        return f"{step.needs_path.relative_to(ROOT)} is not present"
    if step.needs_binary and shutil.which(step.needs_binary) is None:
        return f"{step.needs_binary} is not on PATH"
    if step.needs_import:
        try:
            importlib.import_module(step.needs_import)
        except (KeyboardInterrupt, SystemExit, Terminated):
            raise
        except ImportError:
            return f"python module {step.needs_import!r} is not installed"
        except BaseException as error:
            # A broken install can import at the top level and then panic in a
            # native submodule; pyo3's PanicException derives from
            # BaseException, so `except Exception` would let it through.
            return (
                f"python module {step.needs_import!r} is not importable: "
                f"{type(error).__name__}"
            )
    return None


class ChangesUnknown(Exception):
    """The changed paths could not be listed; the message says why."""


def _git(root: Path, *args: str) -> bytes:
    try:
        result = subprocess.run(
            ("git", *args), cwd=root, capture_output=True, check=False
        )
    except OSError as error:
        raise ChangesUnknown(f"git did not run: {error}") from None
    if result.returncode:
        lines = result.stderr.decode(errors="replace").strip().splitlines()
        detail = lines[0] if lines else f"exit status {result.returncode}"
        raise ChangesUnknown(f"git {args[0]}: {detail}")
    return result.stdout


def changed_paths(base_ref: str, root: Path = ROOT) -> tuple[str, tuple[bytes, ...]]:
    """The branch point on `base_ref`, and every path that differs from it.

    The comparison is against the merge base rather than `base_ref` itself, so
    what `main` gained after the branch was cut is not counted as this branch's
    change; `ci.yml` classifies a pull request's `base...head` the same way. It
    is against the working tree rather than HEAD, plus untracked files, because
    the steps run on the files as they are on disk: an edit not yet committed,
    or a new test not yet added, selects its suite. `--no-renames` lists both
    sides of a rename, as CI does, so moving a file out of a package still
    counts as changing that package.

    Another repository's working tree inside this one (an agent's worktree, a
    nested clone) is not part of the change. Git lists it as one untracked
    directory, the only kind of untracked path that ends with a slash, and none
    of its files belongs to this branch.

    Raises ChangesUnknown when git cannot answer: no such ref, or no merge base
    because a shallow clone ends before the branch point. A stale `base_ref` is
    not an error and errs wide: its merge base is an older commit, so the diff
    holds main's later changes too.
    """
    try:
        base = _git(root, "merge-base", base_ref, "HEAD").decode().strip()
    except ChangesUnknown as error:
        if str(error).endswith("exit status 1"):
            # How `git merge-base` says "none": status 1 and nothing printed.
            raise ChangesUnknown(
                f"no merge base with {base_ref}; in a shallow clone, "
                "`git fetch --unshallow origin` finds it"
            ) from None
        raise
    tracked = _git(root, "diff", "--no-renames", "--name-only", "-z", base, "--")
    untracked = _git(
        root, "ls-files", "--others", "--exclude-standard", "--full-name", "-z"
    )
    paths = {
        path
        for path in (tracked + untracked).split(b"\0")
        if path and not path.endswith(b"/")
    }
    return base, tuple(sorted(paths))


def dart_sources(root: Path = ROOT) -> tuple[str, ...]:
    """The Dart files of the workspace's packages that are on disk and that git
    does not ignore: what a suite is compiled from, and nothing a build left."""
    listed = _git(
        root,
        "ls-files",
        "--cached",
        "--others",
        "--exclude-standard",
        "--full-name",
        "-z",
        "--",
        *PACKAGE_DIRECTORIES,
    )
    paths = (os.fsdecode(path) for path in listed.split(b"\0") if path)
    return tuple(
        path for path in paths if path.endswith(".dart") and (root / path).is_file()
    )


def earlier_sources(
    base: str, paths: Iterable[str], root: Path = ROOT
) -> dict[str, str | None]:
    """The text each of the changed `paths` held at commit `base`: the Dart
    files of the workspace's packages among them that existed then, deleted
    since or not. None for one that was not text.

    The import graph is read from the files as they are, and cannot show what
    a change removed; `select_dart_tests.load` says what it does with this.
    """
    wanted = {
        path
        for path in paths
        if path.endswith(".dart")
        and path.startswith(tuple(f"{directory}/" for directory in PACKAGE_DIRECTORIES))
    }
    if not wanted:
        return {}
    listed = _git(
        root, "ls-tree", "-r", "--name-only", "--full-tree", "-z", base, "--",
        *PACKAGE_DIRECTORIES,
    )
    existed = {os.fsdecode(path) for path in listed.split(b"\0") if path}
    earlier: dict[str, str | None] = {}
    for path in sorted(wanted & existed):
        held = _git(root, "show", f"{base}:{path}")
        try:
            earlier[path] = held.decode("utf-8")
        except UnicodeDecodeError:
            earlier[path] = None
    return earlier


def scopes_for(paths: Iterable[bytes]) -> tuple[frozenset[str], frozenset[str]]:
    """The scopes a change selects here, and those only its pull request's CI runs.

    The routing is CI's (`classify`), so a path it sends to a job there selects
    that job's steps here. `validate` and `core` are selected exactly when
    `ci.yml` would run those jobs for the same paths.

    The app, server and rubric suites are narrower. CI also runs them for a change to
    compendium_core, because all three depend on it, and the app suite for a
    change to compendium_rubric's library, which the app depends on. Here each
    runs for its own inputs only, which is CI's rule applied to the change with
    the paths of the packages it depends on left out (`_upstream_of`): the
    workspace-wide `analyze` still fails a
    core change that no longer compiles against any of them, and a behavioural break
    costs one CI run rather than most of the app suite on every core edit: that
    is how many of the app's test files import a typical compendium_core
    library. The second set returned is those suites, so the run can say what
    it left to CI.

    What is left are asked about beside a change that is not Markdown, as
    `inputs_of` asks: the paths taken out may be all of the
    change that was not, and Markdown under the app is still the app suite's
    input then.
    """
    paths = tuple(paths)
    ci = classify(paths)
    in_ci = {scope for scope, output in SCOPE_CI_OUTPUT.items() if ci[output]}
    here = {
        scope
        for scope in in_ci
        if scope in (VALIDATE, CORE)
        or classify(
            (*(path for path in paths if not _upstream_of(scope, path)), NOT_MARKDOWN)
        )[SCOPE_CI_OUTPUT[scope]]
    }
    return frozenset(here), frozenset(in_ci - here)


def _upstream_of(scope: str, path: bytes) -> bool:
    """Whether `path` is in a package that `scope`'s suite depends on, rather
    than one of its own inputs: compendium_core for every suite but core's,
    and compendium_rubric as well for the app's."""
    if scope == CORE:
        return False
    if path.startswith(CORE_PREFIX):
        return True
    return scope == APP and path.startswith(RUBRIC_PREFIX)


def inputs_of(scope: str, paths: Iterable[bytes]) -> tuple[str, ...]:
    """Those of a change's `paths` that CI's table routes to a scope's suite
    here: what its test files are chosen by.

    Each path is asked about beside a change that is not Markdown. Alone, a
    Markdown file selects nothing, because a pull request of nothing but
    Markdown skips validation; beside anything else, one under a package is
    that package's suite's input like any other file there, and tests do load
    them (the bundled User Guide, a text fixture). A suite only runs here when
    the table reads the change as more than Markdown, so "beside" is the case
    in hand.

    Empty only if the table selected the suite by paths taken together.
    """
    output = SCOPE_CI_OUTPUT[scope]
    return tuple(
        os.fsdecode(path)
        for path in paths
        if not _upstream_of(scope, path)
        and classify((path, NOT_MARKDOWN))[output]
    )


def in_batches(
    command: Sequence[str], files: Sequence[str], limit: int = COMMAND_CHARACTERS
) -> tuple[tuple[str, ...], ...]:
    """`command` followed by `files`, over as many runs as keep each within
    `limit` characters. Every file is in exactly one, in order."""
    batches: list[tuple[str, ...]] = []
    batch: list[str] = []
    empty = size = sum(len(argument) + 1 for argument in command)
    for file in files:
        if batch and size + len(file) + 1 > limit:
            batches.append((*command, *batch))
            batch, size = [], empty
        batch.append(file)
        size += len(file) + 1
    if batch:
        batches.append((*command, *batch))
    return tuple(batches)


@dataclass(frozen=True)
class Plan:
    """What a change-scoped run does differently from running every step."""

    # One line on what the scope is.
    note: str
    # Step name -> why the step is left out.
    omitted: Mapping[str, str] = field(default_factory=dict)
    # Step name -> the step with the commands that run part of its suite.
    narrowed: Mapping[str, Step] = field(default_factory=dict)
    # Step name -> which part, for a narrowed step.
    parts: Mapping[str, str] = field(default_factory=dict)
    # The suite steps the change asks for coverage from (COVERAGE_TOOLS).
    coverage: frozenset[str] = frozenset()


NOT_ROUTED = "no changed path routes to it"
LEFT_TO_CI = (
    "a package it depends on changed and this suite's own inputs did not: "
    "the pull request's CI runs it"
)
CORE_LEFT_TO_CI = (
    "; what changed in the packages it depends on is followed into this suite by CI only"
)
NOTHING_REACHED = "no test file imports what changed"
COVERAGE_LEFT_TO_CI = (
    "{step} is not run with coverage: the pull request's CI measures this (--all does here)"
)


def plan(steps: Sequence[Step], base_ref: str, named: bool = False) -> Plan:
    """How this run is scoped to what differs from `base_ref`.

    Anything short of a known, non-empty change leaves no step out here. An
    empty one is treated like an unknown one, as `classify_changes.py` refuses
    to skip validation for a pull request with no changed paths: a tree
    identical to its branch point is someone checking the toolchain or `main`
    itself. So is a change to one of SCOPING_TOOLS: what would scope the run
    is what changed.

    `named` is a run whose steps were chosen with `--only`. None of them is
    left out for the change not routing to it, and a suite the change does not
    route to runs whole; one it does route to runs in part as it would have,
    which after a change to one of SCOPING_TOOLS is whole as well.

    That last kind of change asks for coverage from every suite, which makes it
    the run `--all` gives; one to COVERAGE_TOOLS asks for its own suite's. What
    a run without coverage does is `without_coverage`'s.
    """
    try:
        base, paths = changed_paths(base_ref)
    except ChangesUnknown as error:
        return Plan(f"every step but the coverage floors: cannot tell what changed ({error})")
    if not paths:
        return Plan(
            "every step but the coverage floors: "
            f"nothing differs from {base_ref} at {base[:10]}"
        )
    scoping = sorted(os.fsdecode(path) for path in paths if path in SCOPING_TOOLS)
    if scoping:
        return Plan(
            f"every step: {', '.join(scoping)} changed, and a run scoped by what "
            "changed is no evidence for the steps it leaves out",
            coverage=frozenset(COVERAGE_TOOLS),
        )
    here, ci_only = scopes_for(paths)
    omitted = {
        step.name: LEFT_TO_CI if step.scope in ci_only else NOT_ROUTED
        for step in steps
        if step.scope != ALWAYS and step.scope not in here and not named
    }
    narrowed: dict[str, Step] = {}
    parts: dict[str, str] = {}
    suites = [step for step in steps if step.suite and step.scope in here]
    whole = ""
    if suites:
        try:
            workspace = select_dart_tests.load(
                ROOT,
                PACKAGE_DIRECTORIES,
                dart_sources(),
                earlier_sources(base, (os.fsdecode(path) for path in paths)),
            )
        except ChangesUnknown as error:
            suites, whole = [], f"; whole suites: {error}"
    for step in suites:
        suite = step.suite
        inputs = inputs_of(step.scope, paths)
        if not inputs:
            parts[step.name] = "the whole suite: no one changed path selects it"
            continue
        tests, why = select_dart_tests.narrow(workspace, suite.directory, inputs)
        if tests is None:
            parts[step.name] = f"the whole suite: {why}"
            continue
        files = [posixpath.relpath(test, suite.run_from or ".") for test in tests]
        commands = (*suite.first, *in_batches(suite.runner, files))
        if not commands:
            omitted[step.name] = NOTHING_REACHED
            continue
        narrowed[step.name] = dataclasses.replace(
            step, commands=commands, cwd=ROOT / suite.run_from
        )
        parts[step.name] = why + (
            CORE_LEFT_TO_CI
            if any(_upstream_of(step.scope, path) for path in paths)
            else ""
        )
    selected = [scope for scope in SCOPE_CI_OUTPUT if scope in here]
    return Plan(
        f"{len(paths)} path(s) differ from {base_ref} at {base[:10]}: "
        f"the Python gates{''.join(', ' + scope for scope in selected)}{whole}",
        omitted,
        narrowed,
        parts,
        frozenset(
            name for name, tools in COVERAGE_TOOLS.items() if tools.intersection(paths)
        ),
    )


def without_coverage(
    steps: Sequence[Step], omitted: Mapping[str, str], covered: Iterable[str] = ()
) -> tuple[list[Step], dict[str, str]]:
    """`steps` with each suite that has a coverage floor running all of its
    tests without collecting coverage, and `omitted` with those floors added.
    The suites named in `covered` are left as they are, and so are their floors.

    A floor whose suite is not among `steps` (`--only app-coverage`) stays, and
    reads whatever report an earlier run left. With none, the app's fails and
    core's passes, as `check_core_coverage.py` takes that for a package with no
    tests. A floor already left out keeps its reason.
    """
    names = {step.name for step in steps}.difference(covered)
    floors = {
        step.name: step.coverage_of for step in steps if step.coverage_of in names
    }
    measured = {step.coverage_of for step in STEPS if step.coverage_of}
    plain = [
        dataclasses.replace(
            step,
            commands=(*step.suite.first, step.suite.runner),
            cwd=ROOT / step.suite.run_from,
        )
        if step.suite and step.name in measured.intersection(names)
        else step
        for step in steps
    ]
    left = {
        name: COVERAGE_LEFT_TO_CI.format(step=suite) for name, suite in floors.items()
    }
    return plain, {**left, **omitted}


def _failure_excerpt(step: Step, output: str) -> str:
    """The first and last lines of a failed step's output, and where the rest is.

    Keeping only the end hid causes printed first: a stack trace's end is the
    least informative part of it. When the output is longer than both
    excerpts together, it is written whole to a log file (named after the step,
    in the system temp directory), and a marker line between the two excerpts
    gives its path. If the log cannot be written, the marker says so and the
    excerpts are still returned: the step's own failure must not be lost.

    A test step ends by naming the tests that failed (`failing_tests.py`). That
    list is what a reader wants from the output, and a long one does not fit in
    the last lines, so it is kept whole, in place of the tail: the lines
    before it are cut to the head, and what follows it (the step's own closing
    lines) to the tail.
    """
    lines = [line for line in output.splitlines() if line.strip()]
    if len(lines) <= FAIL_HEAD_LINES + FAIL_TAIL_LINES:
        return "\n".join(lines)
    named = _named_failures(lines)
    if named:
        first, last = named
        head = lines[: min(FAIL_HEAD_LINES, first)]
        kept = lines[first:last]
        tail = lines[last:][-FAIL_TAIL_LINES:]
    else:
        head, kept, tail = lines[:FAIL_HEAD_LINES], [], lines[-FAIL_TAIL_LINES:]
    omitted = len(lines) - len(head) - len(kept) - len(tail)
    if not omitted:
        return "\n".join(lines)
    try:
        fd, path = tempfile.mkstemp(prefix=f"preflight-{step.name}-", suffix=".log")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as log:
                log.write(output)
        except OSError:
            Path(path).unlink(missing_ok=True)
            raise
        where = f"full output: {path}"
    except OSError as error:
        where = f"full output could not be written: {error}"
    return "\n".join(
        [
            *head,
            f"... {omitted} line(s) omitted; {where}",
            *kept,
            *tail,
        ]
    )


def _named_failures(lines: Sequence[str]) -> tuple[int, int] | None:
    """Where `failing_tests.py`'s list of failed tests is in `lines`: the index
    of its first line, and of the first one after its last. None when the
    output has no such list. The last list is the one meant: a step that ran
    more than once ends with the run that decided it."""
    for end in range(len(lines) - 1, -1, -1):
        if lines[end] != FAILING_TESTS_END:
            continue
        for first in range(end - 1, -1, -1):
            if lines[first].startswith(FAILING_TESTS_START):
                return first, end + 1
        return None
    return None


# The lines that open and close the list of failed tests that
# `tools/ci/failing_tests.py` prints. Restated rather than imported: an import
# would make that module one of SCOPING_TOOLS, and an edit to a reporter would
# then run every step, not only the suites CI's table routes it to. tools/test_preflight.py holds them equal.
FAILING_TESTS_START = "---- failing tests ("
FAILING_TESTS_END = "---- end of failing tests ----"

COMMAND_SHOWN = 240


def _spelled(command: Sequence[str]) -> str:
    """A failed command as one line: whole, or when it names hundreds of test
    files, its start and how many arguments are not shown."""
    shown: list[str] = []
    for argument in command:
        if shown and len(" ".join((*shown, argument))) > COMMAND_SHOWN:
            return f"{' '.join(shown)} ... ({len(command) - len(shown)} more)"
        shown.append(argument)
    return " ".join(shown)


class RunStopped(Exception):
    """A command was not started, or was cut short, because its run is ending."""


class Terminated(BaseException):
    """This process was sent a signal that asks it to end.

    Not an Exception, for the reason KeyboardInterrupt is not one: nothing
    that catches a step's own errors should take this for one of them.
    """

    def __init__(self, signum: int) -> None:
        super().__init__(signum)
        self.signum = signum


def _listed_here() -> bool:
    """Whether the processes around this one can be listed from `PROC`.

    They can where there is such a directory, which is on Linux, and it is
    the one for the process numbers this process is given. Where a process
    sees another's `/proc`, as it can in a container handed its host's, the
    numbers listed are other processes' numbers here, and a signal sent on
    the strength of them would go to the wrong ones. So `self`, in it, has
    to name this process, and give it the parent it has: one number can be
    the same in two tables by chance, and two are not likely to be. Where
    the processes cannot be listed, a stop kills the command it is on and
    nothing that command started, which is what every stop did before.
    """
    try:
        if os.readlink(PROC / "self") != str(os.getpid()):
            return False
        fields = _status((PROC / "self" / "stat").read_bytes())
    except OSError:
        return False
    return len(fields) > 1 and fields[1] == str(os.getppid()).encode()


def _status(stat: bytes) -> list[bytes]:
    """The fields of a `stat` file from the process's state on: the state,
    then its parent. The file is "number (name) state parent ...", and the
    name is the process's own to set: it can hold spaces and brackets."""
    return stat.rpartition(b")")[2].split()


def _parents() -> dict[int, int]:
    """Every live process `PROC` lists, and its parent."""
    parents: dict[int, int] = {}
    try:
        entries = os.listdir(PROC)
    except OSError:
        return parents
    for entry in entries:
        if not entry.isdigit():
            continue
        try:
            fields = _status((PROC / entry / "stat").read_bytes())
        except OSError:
            continue  # It ended between the listing and the read.
        if len(fields) > 1 and (fields[0] != b"Z" or _runs_on(int(entry))):
            parents[int(entry)] = int(fields[1])
    return parents


def _thread_states(pid: int) -> list[bytes]:
    """The state of each thread of `pid` that is there to be read: of none,
    if the process has gone."""
    threads = PROC / str(pid) / "task"
    try:
        names = os.listdir(threads)
    except OSError:
        return []
    states = []
    for name in names:
        try:
            fields = _status((threads / name / "stat").read_bytes())
        except OSError:
            continue  # That thread has ended.
        if fields:
            states.append(fields[0])
    return states


def _runs_on(pid: int) -> bool:
    """Whether `pid`, listed as ended, has a thread that has not.

    A process is listed in the state of its first thread. A process all of
    whose threads have ended starts nothing, and there is nothing of it to
    kill. But the first thread can end and leave the others running, and
    that process is as live as any, with everything it started under it.
    """
    return any(state not in ENDED for state in _thread_states(pid))


def _at_rest(pid: int) -> bool:
    """Whether `pid` can start nothing: it has stopped, or it has ended.

    Stopped in every thread, since any of them can be the one that is in the
    middle of starting a process.
    """
    return all(state in AT_REST for state in _thread_states(pid))


def _rest(pids: Iterable[int]) -> bool:
    """Wait until every one of `pids` is at rest; False if `REST_SECONDS`
    pass with one that is not."""
    waiting = set(pids)
    deadline = time.monotonic() + REST_SECONDS
    while True:
        waiting = {pid for pid in waiting if not _at_rest(pid)}
        if not waiting:
            return True
        if time.monotonic() > deadline:
            return False
        time.sleep(0.001)


def _started_by(root: int, parents: Mapping[int, int]) -> list[int]:
    """The processes in `parents` that `root` started, however indirectly,
    each after the one that started it."""
    children: dict[int, list[int]] = {}
    for pid, parent in parents.items():
        children.setdefault(parent, []).append(pid)
    found: list[int] = []
    seen = {root}
    started = [root]
    while started:
        starting, started = started, []
        for parent in starting:
            for child in children.get(parent, ()):
                if child not in seen:
                    seen.add(child)
                    found.append(child)
                    started.append(child)
    return found


def _signal(pid: int, signum: int) -> None:
    """Send `signum` to `pid`, if it is still there and this user's."""
    try:
        os.kill(pid, signum)
    except (ProcessLookupError, PermissionError):
        pass


def _kill_tree(process: subprocess.Popen[str]) -> None:
    """Kill `process` and, where they can be listed, every process it started.

    Killing a command alone leaves what it started running behind a run that
    has ended: a test runner's test processes, for one. They are found by
    their parents, so a process whose parent ended before the stop is not
    found, and nothing is where they cannot be listed (`_listed_here`).

    Each one is stopped before any is killed. Killed as they were found, a
    process could start another between the listing and its own end, and
    that one would have no parent left to be found by. A process does not
    stop the moment it is sent the signal, though, and one it was in the
    middle of starting appears a moment later still. So each round of stops
    is followed by a wait for those to have stopped (`_rest`), and the
    search ends with a listing, taken after such a wait, that shows nothing
    new. A process that cannot be stopped is waited for no longer than
    `REST_SECONDS`, once, and the search goes on without that assurance.
    The search is given up after `TREE_LISTINGS` listings or `TREE_SECONDS`,
    whichever comes first: what has been seen stopped under the command is
    killed with it, and the rest is left.

    A listing taken after a process was stopped also shows that its number
    is still its own. A number can pass to an unrelated process in the
    moment between a listing and the signal; one that is no longer under
    the command is let go again, and only those seen there after they were
    stopped are killed.
    """
    if not _listed_here():
        process.kill()
        return
    stopped: set[int] = set()  # Each stopped, then listed under the command.
    unsure: set[int] = set()  # Stopped since the last listing.
    order: list[int] = []  # That listing, each after the one that started it.
    try:
        # Stopped first, so that it starts nothing while it is listed.
        process.send_signal(signal.SIGSTOP)
        # Sending a signal first asks whether the command has ended. One
        # that has leaves nothing under it, and its number is free for an
        # unrelated process to be given: nothing is looked for under it.
        listings = TREE_LISTINGS if process.returncode is None else 0
        given_up = time.monotonic() + TREE_SECONDS
        for listing in range(listings):
            listed = _started_by(process.pid, _parents())
            below = set(listed)
            for pid in (stopped | unsure) - below:
                _signal(pid, signal.SIGCONT)
            confirmed = (stopped | unsure) & below
            stopped, unsure, order = confirmed, below - confirmed, listed
            # Nothing new, in a listing taken after a wait; or no time
            # left for another, and what is new is left as it is.
            if (listing and not unsure) or time.monotonic() > given_up:
                break
            for pid in unsure:
                _signal(pid, signal.SIGSTOP)
            # For those just sent the signal, and the first time for the
            # command. One seen to have stopped stays stopped, and one
            # that was not seen to is not waited for twice.
            _rest(unsure if listing else (process.pid, *unsure))
    finally:
        # Empty unless the search was cut short or given up: not known
        # to be the command's, so let go.
        for pid in unsure:
            _signal(pid, signal.SIGCONT)
        # Each before the one that started it. A process that ends can
        # leave a process group with no parent outside it in its session,
        # and the kernel sets going whatever is stopped in such a group
        # (SIGHUP, then SIGCONT). One already killed is past being set
        # going by the end of the one that started it.
        for pid in reversed(order):
            if pid in stopped:
                _signal(pid, signal.SIGKILL)
        process.kill()


class _Asked:
    """The signals that have asked the run to stop, as `stopped_by_signals`'s
    handler took them, and whether the run has acted on them."""

    def __init__(self) -> None:
        self.signals: list[int] = []
        self.acted = False


# Set for as long as `stopped_by_signals` is in force; None otherwise.
_ASKED: _Asked | None = None


def _stop_for(signum: int) -> BaseException:
    if signum == signal.SIGINT:
        return KeyboardInterrupt()
    return Terminated(signum)


def stop_if_asked() -> None:
    """In the main thread, raise for the first signal that has asked the run
    to stop, if one has and the run has not yet acted on it.

    The handler only takes note of such a signal; it is raised here, or by
    `stopped_by_signals` as the run ends if the run never looked again. The
    main thread comes here between the turns of each of its waits (for the
    gates, for a command's output and its end, for the toolchain lock), so a
    stop is acted on `STOP_POLL_SECONDS` after it is asked for at most; and
    before each command it starts, as each step ends, before its result is
    reported, and before the next step begins. Anywhere else a signal is noted and waits.
    """
    asked = _ASKED
    if (
        asked is None
        or asked.acted
        or not asked.signals
        or threading.current_thread() is not threading.main_thread()
    ):
        return
    asked.acted = True
    raise _stop_for(asked.signals[0])


@contextlib.contextmanager
def stopped_by_signals() -> Iterator[None]:
    """Have a signal that asks this run to stop end it, at a point the run
    chooses (`stop_if_asked`), and only once.

    An interrupt ends it with KeyboardInterrupt, as it would anyway. One of
    `STOP_SIGNALS`, left alone, ends this process where it stands and its
    commands run on; here it ends the run with Terminated. Either is a stop:
    `main` sets the flag the gate threads watch, and the command this thread
    is on is killed on the way out.

    The handler does nothing but note the signal. One that raised did so
    wherever the main thread had got to, and each place that had to be kept
    from it was one more to get wrong: inside the locks of Python's own
    waiting, where a raise left a lock given back twice ("RuntimeError:
    release unlocked lock") or held for good; while a command or a gate's
    thread was being started, which left it running with no record of it;
    half-way through killing a command's processes, which left them stopped
    for good. Noted, a signal breaks into none of that, and needs no taking
    care of. Appending to a list takes no lock, so the handler is safe
    wherever it runs.

    Only once: a signal that comes after the run has acted on one is noted
    and nothing more, since the run is by then killing its commands (each
    looked for no longer than about `TREE_SECONDS`, then waited for) and has
    nothing else left to do. One that has been noted when the block ends
    without having been acted on, from a run that had finished or that is
    ending by an error of its own, is raised then, once the handlers have
    been put back, so that the run still ends by it; the error, if any, is
    its cause. A block already ending by a stop, KeyboardInterrupt or
    Terminated from wherever it came, raises no second one.

    Only in the main thread, which is where Python runs a handler, and only
    for a signal that still does what it does by default, which for an
    interrupt is Python's own handler: a process started with one ignored
    (under `nohup`, for one) was meant to be left running, and a handler
    someone else set is theirs. A block inside another leaves it all to the
    outer one, whose handlers are the ones set.
    """
    global _ASKED
    if threading.current_thread() is not threading.main_thread() or _ASKED is not None:
        yield
        return
    asked = _Asked()

    def note(signum: int, _frame: object) -> None:
        asked.signals.append(signum)

    ours = {
        signum: handler
        for signum in (signal.SIGINT, *STOP_SIGNALS)
        if (handler := signal.getsignal(signum))
        is (signal.default_int_handler if signum == signal.SIGINT else signal.SIG_DFL)
    }
    # An interrupt that comes before its handler here is set, or once Python's
    # own is back, raises where it comes. So the handlers are set and put back
    # inside the `try`, the interrupt's put back last: a raise there leaves
    # neither a handler of this block nor its record behind, and with the
    # record left, every later block would take itself for one nested in it.
    stopping, error = False, None
    try:
        for signum in ours:
            signal.signal(signum, note)
        _ASKED = asked
        yield
    except (KeyboardInterrupt, Terminated):
        stopping = True
        raise
    except BaseException as raised:
        error = raised
        raise
    finally:
        _ASKED = None
        for signum, handler in reversed(ours.items()):
            signal.signal(signum, handler)
        if not stopping and asked.signals and not asked.acted:
            asked.acted = True
            # Its cause, if any, is the error the run was ending by, which
            # `script` then says before the signal ends the process.
            raise _stop_for(asked.signals[0]) from error


def _output(process: subprocess.Popen[str]) -> concurrent.futures.Future[str]:
    """Everything `process` writes, read to its end in a thread of its own.

    A thread, so that whoever waits for the output can stop waiting: it ends
    only when everything that was handed the pipe has let go of it, however
    long ago the command was killed, and a stop does not find all of that to
    kill (see `_kill_tree`). A daemon, so that a run does not wait for it
    either; it closes the pipe when the end does come.
    """
    read: concurrent.futures.Future[str] = concurrent.futures.Future()

    def drain() -> None:
        try:
            with process.stdout:
                text = process.stdout.read()
        except BaseException as error:  # noqa: BLE001 - raised where it is asked for
            read.set_exception(error)
        else:
            read.set_result(text)

    threading.Thread(target=drain, name="preflight-output", daemon=True).start()
    return read


def run_command(
    command: Sequence[str],
    cwd: Path,
    stopped: threading.Event,
    env: Mapping[str, str] | None = None,
) -> tuple[int, str]:
    """Exit code and output of `command`, stderr merged in write order.

    `env`, when given, is laid over this process's environment for the command.

    Raises RunStopped once `stopped` is set: at once for a command not yet
    started, and for one that is running after killing it.

    With one command at a time, an interrupt reached the thread that was
    waiting for it, and `subprocess.run` killed the command on the way out. A
    gate now waits in a thread of its own, where no interrupt arrives; left
    alone it would finish its step behind a run that had already ended, and
    the gates queued after it would start.
    """
    stop_if_asked()
    if stopped.is_set():
        raise RunStopped
    process = None
    try:
        process = subprocess.Popen(
            command,
            cwd=cwd,
            env={**os.environ, **env} if env else None,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            encoding="utf-8",
            errors="replace",
        )
        # Both waits are in turns, not once: a turn's end is where a stop is
        # noticed, the run's own (`stopped`) and, in the main thread, a
        # signal's (`stop_if_asked`). `Popen.communicate(timeout=...)` in
        # turns would do for that, but on POSIX each turn that times out
        # joins up everything read so far, ten times a second for as long as
        # a command that has written a lot runs on. So the output is read
        # once, by `_output`, as `subprocess.run` read it.
        output = _output(process)
        while not concurrent.futures.wait([output], timeout=STOP_POLL_SECONDS).done:
            stop_if_asked()
            if stopped.is_set():
                raise RunStopped
        text = output.result()
        # A command can close its output and go on running.
        while True:
            try:
                return process.wait(timeout=STOP_POLL_SECONDS), text
            except subprocess.TimeoutExpired:
                stop_if_asked()
                if stopped.is_set():
                    raise RunStopped from None
    except BaseException:
        # A stop, or an interrupt or a stop signal in this thread. The output
        # is not waited for: see `_output`.
        if process is not None:
            try:
                _kill_tree(process)
            finally:
                # Whatever became of that, the command itself is killed, and
                # waited for.
                process.kill()
                process.wait()
        raise


def run_step(step: Step, stopped: threading.Event | None = None) -> tuple[str, str]:
    """Return (status, detail) where status is one of ok / FAIL / skip.

    `stopped` is set by the run this step is part of, when that run is ending
    early; a step run on its own has nothing to stop it.
    """
    unavailable = _unavailable(step)
    if unavailable:
        return "skip", unavailable

    stopped = stopped or threading.Event()
    started = time.monotonic()
    for command in step.commands:
        returncode, output = run_command(command, step.cwd, stopped, dict(step.env))
        if returncode != 0:
            detail = _failure_excerpt(step, output)
            return "FAIL", f"{_spelled(command)}\n{detail}"
    return "ok", f"{time.monotonic() - started:.1f}s"


def _finished(futures: Iterable[concurrent.futures.Future[tuple[str, str]]]) -> None:
    """Wait until every one of `futures` is done, in turns, and act on a
    signal that asks the run to stop between turns (`stop_if_asked`)."""
    pending = set(futures)
    while pending:
        pending = concurrent.futures.wait(pending, timeout=STOP_POLL_SECONDS).not_done
        if pending:
            stop_if_asked()


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--list", action="store_true", help="show the steps and exit")
    parser.add_argument(
        "--all",
        action="store_true",
        help="run every step, not only those the branch's changes route to",
    )
    parser.add_argument(
        "--base",
        default=DEFAULT_BASE,
        metavar="REF",
        help=f"the ref the branch's changes are measured from (default {DEFAULT_BASE})",
    )
    parser.add_argument(
        "--fast",
        action="store_true",
        help="only the Python gates (skips the Dart/Flutter toolchain)",
    )
    parser.add_argument(
        "--only",
        nargs="+",
        metavar="STEP",
        help="run only these steps (see --list)",
    )
    parser.add_argument(
        "--require-available",
        action="store_true",
        help="fail instead of skipping a selected gate with a missing toolchain",
    )
    parser.add_argument(
        "--no-lock",
        action="store_true",
        help="run the Dart/Flutter steps without the machine-wide memory lock",
    )
    args = parser.parse_args(argv)

    if args.only:
        unknown = sorted(set(args.only) - {s.name for s in STEPS})
        if unknown:
            print(f"unknown step(s): {', '.join(unknown)}")
            return 1
        not_fast = sorted(
            step.name for step in STEPS if step.name in args.only and not step.fast
        )
        if args.fast and not_fast:
            print(
                "cannot select non-fast step(s) with --fast: "
                + ", ".join(not_fast)
            )
            return 1
        steps = [s for s in STEPS if s.name in args.only]
    else:
        steps = [s for s in STEPS if not args.fast or s.fast]

    # Git is not asked at all when nothing selected could be left out or run in
    # part: a `--fast` run, or `--only` naming steps that are not suites.
    scoped = Plan("")
    if not args.all and any(
        s.suite if args.only else s.scope != ALWAYS for s in steps
    ):
        scoped = plan(steps, args.base, named=bool(args.only))
        print(f"note {'scope':16} {scoped.note}", flush=True)
        for step in steps:
            if step.name in scoped.parts and step.name not in scoped.omitted:
                print(f"note {step.name:16} {scoped.parts[step.name]}", flush=True)
    omitted = scoped.omitted
    if not args.all:
        # A floor named with `--only` is a request for what it reads. A suite
        # that runs in part has no report a floor could be held to.
        named = {step.coverage_of for step in steps} if args.only else set()
        steps, omitted = without_coverage(
            steps,
            omitted,
            (scoped.coverage | named).difference(scoped.narrowed, omitted),
        )

    if args.list:
        for step in steps:
            reason = omitted.get(step.name)
            print(f"{step.name:16} {f'[omitted: {reason}] ' if reason else ''}{step.why}")
        return 0

    # Every line is flushed as it is written: into a pipe Python would otherwise
    # hold them all until exit, and a run stopped by a timeout would show none
    # of the steps that had finished. (It still shows none that finished behind
    # a gate listed earlier and not yet done: the lines keep the steps' order.)
    failures: list[str] = []
    skipped = 0
    in_part = 0
    stopped = threading.Event()
    gate_threads = concurrent.futures.ThreadPoolExecutor(
        max_workers=GATE_JOBS, thread_name_prefix="preflight-gate"
    )
    gates: dict[str, concurrent.futures.Future[tuple[str, str]]] = {}
    with contextlib.ExitStack() as lock, stopped_by_signals(), gate_threads as pool:
        try:
            # The Python gates start now, GATE_JOBS at a time, each in a
            # thread that does nothing but wait for its commands. The loop
            # below still goes through the steps in order, so the lines come
            # out in the order they always have, each as soon as the steps
            # before it are done. (Each is kept as it is handed over, so
            # that a stop half-way through knows of those there are.)
            for step in steps:
                if step.fast and step.name not in omitted:
                    gates[step.name] = pool.submit(
                        run_step, scoped.narrowed.get(step.name, step), stopped
                    )
            held = args.no_lock
            for step in steps:
                # As well as at each step's end: a signal that comes as a
                # step's line is printed is acted on before the next step is
                # reported as omitted, or takes the toolchain lock.
                stop_if_asked()
                if step.name in omitted:
                    # Not a skip: `skip` is a gate that could not run, and
                    # --require-available fails on it. This one was not asked for.
                    print(f"omit {step.name:16} {omitted[step.name]}", flush=True)
                    continue
                if step.name in gates:
                    _finished([gates[step.name]])
                    status, detail = gates[step.name].result()
                else:
                    # A Dart step shares the machine with nothing else in
                    # this run: the lock below budgets its memory against the
                    # whole host, and its suites run a test process per CPU.
                    # So every gate is done first, wherever it is listed.
                    # (Another run's Python gates take no lock and can be
                    # running beside it, as they always could; they now use
                    # GATE_JOBS CPUs while they last, not one.)
                    _finished(gates.values())
                    # Lazily, and only for a step that will really run: an
                    # unavailable Dart step costs no memory, and a run that took
                    # the lock to skip eleven of them would stall the run that
                    # needs it. Held from there to the end of the run rather
                    # than per step, so two runs do not trade the lock back and
                    # forth and pay both their compile costs.
                    if not held and _unavailable(step) is None:
                        lock.enter_context(toolchain_lock())
                        held = True
                    status, detail = run_step(
                        scoped.narrowed.get(step.name, step), stopped
                    )
                # A signal sent to the whole process group, as a terminal's
                # Ctrl-C is, kills the step's command too, and the step ends
                # by it as a failure before the run has looked: acted on
                # first, it is not reported as one.
                stop_if_asked()
                in_part += status != "skip" and step.name in scoped.narrowed
                if status == "ok":
                    print(f"ok   {step.name:16} {detail}", flush=True)
                elif status == "skip":
                    if args.require_available:
                        failures.append(step.name)
                        print(f"FAIL {step.name:16} unavailable: {detail}", flush=True)
                    else:
                        skipped += 1
                        print(f"skip {step.name:16} {detail}", flush=True)
                else:
                    failures.append(step.name)
                    print(f"FAIL {step.name:16} {detail}", flush=True)
        except BaseException:
            # An interrupt, a stop signal, or an error of this run's own.
            # The gate threads are left nothing to wait for: each kills the
            # command it is on, and starts no other, and the pool waits for
            # them on the way out of the `with`. A signal that comes
            # meanwhile is noted and nothing more (`stopped_by_signals`). (A run
            # ended by SIGKILL, which nothing can act on, never gets here.
            # Its commands run on to their own end unless the signal reached
            # them too, as it does where GNU `timeout`, without
            # `--foreground`, signals the whole process group. If it came
            # while an earlier stop had a command's processes stopped and
            # not yet killed, those stay stopped.)
            stopped.set()
            raise

    ran = len(steps) - skipped - len(omitted) - len(failures)
    counts = f"{skipped} skipped"
    if omitted or in_part:
        counts += (
            f", {len(omitted)} omitted, {in_part} run in part "
            "(--all runs every step whole, with coverage)"
        )
    if failures:
        print(f"FAIL: {', '.join(failures)} ({ran} passed, {counts})")
        return 1
    print(f"OK: {ran} step(s) passed, {counts}")
    return 0


def script() -> None:
    """Run as a command: `main`, then the end of this process.

    A run stopped by a signal comes here once `main` has waited for its
    commands to be killed. It then ends the way that signal ends a process
    that does not handle it, so whoever sent it, or is waiting for this
    process, is told the same.
    """
    try:
        sys.exit(main())
    except Terminated as ended:
        # Every line of a run is written as it is printed. What is left is
        # the error the run was ending by when the signal came, if it was:
        # the signal ends this process before Python could say it.
        # Said if it can be: where stderr has gone, as a closed terminal's
        # has, the run still ends by the signal.
        if ended.__cause__ is not None:
            error = ended.__cause__
            try:
                traceback.print_exception(type(error), error, error.__traceback__)
            except Exception:  # noqa: BLE001 - nowhere left to say it
                pass
        # The signal is put back to what it does by
        # default, which leaving `main` has done already unless a handler
        # was set since.
        signal.signal(ended.signum, signal.SIG_DFL)
        os.kill(os.getpid(), ended.signum)
        # Reached only where the signal is held up, or does nothing to this
        # process, as it does nothing to the first process of a container.
        # This is how a shell reports a command the signal ended.
        sys.exit(128 + ended.signum)


if __name__ == "__main__":
    script()
