#!/usr/bin/env python3
"""Focused regression tests for local CI-gate selection and availability policy."""

from __future__ import annotations

import collections
import contextlib
import dataclasses
import errno
import importlib.abc
import importlib.machinery
import importlib.util
import io
import json
import os
import queue
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time
import types
import _thread
from pathlib import Path, PurePath

SCRIPT = Path(__file__).resolve().with_name("preflight.py")
ROOT = SCRIPT.parent.parent
WORKFLOWS = ROOT / ".github" / "workflows"
SPEC = importlib.util.spec_from_file_location("preflight_under_test", SCRIPT)
assert SPEC and SPEC.loader
preflight = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = preflight
SPEC.loader.exec_module(preflight)

FAST_STEP = preflight.Step("fast", "test fast", (("echo", "fast"),))
SLOW_STEP = preflight.Step("slow", "test slow", (("echo", "slow"),), fast=False)
# Runs for real (`echo` is not an executable on Windows), so the steps whose
# point is the lock around them can actually be executed.
NOOP = (sys.executable, "-c", "pass")
RUNNABLE_SLOW_STEP = preflight.Step("slow", "test slow", (NOOP,), fast=False)
RUNNABLE_FAST_STEP = preflight.Step("fast", "test fast", (NOOP,))
UNAVAILABLE_STEP = preflight.Step(
    "unavailable",
    "test unavailable",
    (("echo", "unavailable"),),
    needs_binary="__preflight_test_missing_binary__",
)


@contextlib.contextmanager
def steps_for_test(*steps):
    previous = preflight.STEPS
    preflight.STEPS = tuple(steps)
    try:
        yield
    finally:
        preflight.STEPS = previous


@contextlib.contextmanager
def private_lock_path():
    """Point the machine-wide lock at a temp file, so tests cannot queue behind
    (or stall) a real preflight running on the same host."""
    previous = preflight.TOOLCHAIN_LOCK
    previous_poll = preflight.LOCK_POLL_SECONDS
    with tempfile.TemporaryDirectory() as directory:
        preflight.TOOLCHAIN_LOCK = Path(directory) / "test-preflight.lock"
        preflight.LOCK_POLL_SECONDS = 0.02
        try:
            yield preflight.TOOLCHAIN_LOCK
        finally:
            preflight.TOOLCHAIN_LOCK = previous
            preflight.LOCK_POLL_SECONDS = previous_poll


def invoke(*argv: str) -> tuple[int, str]:
    output = io.StringIO()
    with contextlib.redirect_stdout(output):
        code = preflight.main(list(argv))
    return code, output.getvalue()


# Exits 1, so a run that reaches it says FAIL: a scoped step that must be
# left out is given this, and "it did not run" is then an exit code, not the
# absence of a line.
MUST_NOT_RUN = (sys.executable, "-c", "raise SystemExit(1)")
APP_CHANGE = (b"app/lib/src/screens/home.dart",)
CORE_CHANGE = (b"packages/compendium_core/lib/src/model/dance.dart",)


def scoped_step(scope: str, command=MUST_NOT_RUN, **kwargs):
    return preflight.Step(f"{scope}-step", f"test {scope}", (command,), scope=scope, **kwargs)


@contextlib.contextmanager
def changes_for_test(paths=None, error=None):
    """Stand in for git: the run sees `paths` as its change, or cannot tell."""
    calls: list[str] = []

    def fake(base_ref, root=None):
        calls.append(base_ref)
        if error is not None:
            raise preflight.ChangesUnknown(error)
        return "0123456789abcdef", tuple(paths)

    previous = preflight.changed_paths
    preflight.changed_paths = fake
    try:
        yield calls
    finally:
        preflight.changed_paths = previous


def test_fast_only_slow_step_is_invalid() -> None:
    """Regression: this formerly ran and skipped ``slow`` with exit code zero."""
    with steps_for_test(FAST_STEP, SLOW_STEP):
        code, output = invoke("--fast", "--only", "slow")
    assert code == 1
    assert "cannot select non-fast step(s) with --fast: slow" in output


def test_default_skips_unavailable_gate() -> None:
    with steps_for_test(UNAVAILABLE_STEP):
        code, output = invoke()
    assert code == 0
    assert "skip unavailable" in output


def test_require_available_fails_unavailable_gate() -> None:
    with steps_for_test(UNAVAILABLE_STEP):
        code, output = invoke("--require-available")
    assert code == 1
    assert "FAIL unavailable" in output
    assert "not on PATH" in output


def test_toolchain_steps_use_pinned_fvm_commands() -> None:
    toolchain_steps = [step for step in preflight.STEPS if not step.fast]
    assert len(toolchain_steps) == 15
    for step in toolchain_steps:
        assert step.needs_binary == "fvm", step.name
        assert all(command[0] == "fvm" for command in step.commands), step.name


def test_rubric_tests_are_wired_end_to_end() -> None:
    """compendium_rubric's suite runs locally, is routed by the PR classifier,
    and reaches the reusable checks workflow: dropping any link leaves every
    other test green while the rubric suite silently stops running."""
    rubric = next(step for step in preflight.STEPS if step.name == "rubric-tests")
    assert rubric.cwd == preflight.ROOT / "packages" / "compendium_rubric"
    assert rubric.commands == (
        preflight.fvm_py("../../tools/ci/check_core_flutter_free.py"),
        preflight.fvm("dart", "analyze"),
        preflight.naming_failures("../../", "dart", "test", "-j", str(preflight.TEST_JOBS)),
    )

    classifier = _classify_changes()
    assert "rubric_tests_changed" in classifier.OUTPUT_KEYS
    for path in (
        b"packages/compendium_rubric/lib/src/engine/compiler.dart",
        b"packages/compendium_core/lib/src/taxonomy/contra_taxonomy.dart",
        b"pubspec.lock",
    ):
        assert classifier.classify((path,))["rubric_tests_changed"], path
    assert not classifier.classify((b"app/lib/main.dart",))["rubric_tests_changed"]

    ci = (preflight.ROOT / ".github" / "workflows" / "ci.yml").read_text()
    checks = (
        preflight.ROOT / ".github" / "workflows" / "_checks.yml"
    ).read_text()
    assert (
        "rubric_tests_changed: "
        "${{ steps.classify.outputs.rubric_tests_changed }}"
    ) in ci
    assert "echo 'rubric_tests_changed=true'" in ci
    assert (
        "run_rubric_tests: "
        "${{ needs.classify.outputs.rubric_tests_changed == 'true' }}"
    ) in ci

    assert "run_rubric_tests:" in checks
    rubric_job = checks.split("\n  rubric-tests:\n", 1)[1]
    rubric_job = rubric_job.split("\n  app-tests:\n", 1)[0]
    assert "if: inputs.run_rubric_tests" in rubric_job
    assert "working-directory: packages/compendium_rubric" in rubric_job
    assert "run: dart analyze" in rubric_job
    assert re.search(
        r"run: bash \.\./\.\./tools/ci/retry_transient\.sh python3 \.\./\.\./tools/ci/failing_tests\.py -- dart test -j \d+",
        rubric_job,
    )


def _classify_changes():
    spec = importlib.util.spec_from_file_location(
        "classify_changes",
        Path(__file__).resolve().parent / "ci" / "classify_changes.py",
    )
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_format_resolves_packages_before_formatting() -> None:
    """Regression: in a fresh clone no step had resolved packages yet, so
    `dart format` could not read each package's analysis options, reported
    hundreds of unchanged files as changed and failed the first run (audit
    BASE-01). Every other Dart step resolves packages itself; format does not.
    """
    (step,) = [step for step in preflight.STEPS if step.name == "format"]
    resolve, *rest = step.commands
    assert resolve[:3] == ("fvm", "flutter", "pub"), step.commands
    assert resolve[3] == "get", step.commands
    assert "--enforce-lockfile" in resolve, "a gate must not rewrite pubspec.lock"
    assert any("format" in command for command in rest), step.commands
    assert step.cwd == preflight.ROOT, "the workspace root resolves every package"


def test_docstring_only_examples_name_real_steps() -> None:
    """Regression: the usage example said `--only privacy fixtures`, and there
    is no `privacy` step, so the copied example exited 1 (audit H-11)."""
    names = {step.name for step in preflight.STEPS}
    examples = re.findall(r"--only((?:[ \t]+[a-z][a-z0-9-]*)+)", preflight.__doc__)
    assert examples, "the usage text no longer shows an --only example"
    for example in examples:
        unknown = set(example.split()) - names
        assert not unknown, f"usage example names unknown step(s): {sorted(unknown)}"


def test_failed_step_keeps_the_start_of_its_output() -> None:
    """Regression: a failed step printed only its last 12 lines, so an error
    at the start of a long output, such as the cause before a stack trace, was
    discarded and three sessions could not tell why core-tests had failed
    (the maintainer's decision, 2026-11-28: keep the start as well as the end;
    no retry). The full output goes to a file whose path is printed."""
    # Split literals: the failure detail echoes the command, so a marker
    # written whole here would be found in the command, not the output.
    # stderr is written first and the child is unbuffered (-u), so only a real
    # merge in write order puts it before the noise: joining stdout and stderr
    # afterwards would put it last.
    script = (
        "import sys\n"
        "print('stderr ' + 'first', file=sys.stderr)\n"
        "print('ROOT ' + 'CAUSE: the first line')\n"
        "for i in range(200): print(f'noise {i}')\n"
        "sys.exit(3)\n"
    )
    step = preflight.Step(
        "noisy", "fails with its cause first", ((sys.executable, "-u", "-c", script),)
    )
    status, detail = preflight.run_step(step)
    match = re.search(r"full output: (.+)$", detail, re.MULTILINE)
    log = Path(match.group(1)) if match else None
    try:
        assert status == "FAIL", status
        assert log is not None, detail
        assert "ROOT CAUSE: the first line" in detail, detail
        assert "noise 199" in detail, "the end is kept too"
        assert "noise 100" not in detail, "the middle should be left to the log file"
        text = log.read_text(encoding="utf-8")
        assert "ROOT CAUSE" in text and "noise 100" in text, text[:200]
        assert text.index("stderr first") < text.index("noise 0"), text[:200]
    finally:
        if log is not None:
            log.unlink(missing_ok=True)


def test_short_failed_output_is_shown_whole_with_no_log() -> None:
    script = "print('only ' + 'line'); raise SystemExit(1)"
    step = preflight.Step("short", "fails briefly", ((sys.executable, "-c", script),))
    status, detail = preflight.run_step(step)
    _command, output = detail.split("\n", 1)
    assert status == "FAIL" and "only line" in output, detail
    assert "full output:" not in detail, detail


def test_an_unwritable_log_does_not_hide_the_failure() -> None:
    script = "for i in range(100): print(f'line {i}')\nraise SystemExit(1)"
    step = preflight.Step("nolog", "fails long", ((sys.executable, "-c", script),))
    real = preflight.tempfile.mkstemp

    def refuse(*_args, **_kwargs):
        raise OSError(28, "No space left on device")

    preflight.tempfile.mkstemp = refuse
    try:
        status, detail = preflight.run_step(step)
    finally:
        preflight.tempfile.mkstemp = real
    assert status == "FAIL", status
    assert "line 0" in detail and "line 99" in detail, detail
    assert "could not be written" in detail, detail


def test_a_failed_test_steps_list_of_failing_tests_is_kept_whole() -> None:
    """The list `failing_tests.py` ends a failed test run with is what a
    reader wants from it, and 40 names do not fit in the last 12 lines: the
    excerpt keeps the whole list, cuts what precedes it to the head, and
    still says where the full log is."""
    import failing_tests

    # Restated in preflight, which cannot import the module (SCOPING_TOOLS).
    assert preflight.FAILING_TESTS_START == failing_tests.SUMMARY_START_PREFIX
    assert preflight.FAILING_TESTS_END == failing_tests.SUMMARY_END

    names = [f"case {i}" for i in range(40)]
    block = [
        failing_tests.SUMMARY_START.format(count=len(names)),
        "test/many_test.dart",
        *(f"  {name}" for name in names),
        failing_tests.SUMMARY_END,
    ]
    output = "\n".join(
        ["ROOT CAUSE first", *(f"noise {i}" for i in range(200)), *block, "closing line"]
    )
    step = preflight.Step("tests", "fails with a list", ())
    shown = preflight._failure_excerpt(step, output)
    log = Path(re.search(r"full output: (.+)$", shown, re.MULTILINE).group(1))
    try:
        assert all(f"  {name}" in shown for name in names), shown
        assert "ROOT CAUSE first" in shown and "closing line" in shown, shown
        assert "noise 100" not in shown and "noise 199" not in shown, shown
        assert shown.index("full output:") < shown.index(block[0]), shown
        assert "noise 100" in log.read_text(encoding="utf-8")
    finally:
        log.unlink(missing_ok=True)

    # Control: the same output without a list is the head and the tail, so the
    # list is what kept the names.
    plain = preflight._failure_excerpt(step, "\n".join(output.splitlines()[:-43]))
    log = Path(re.search(r"full output: (.+)$", plain, re.MULTILINE).group(1))
    log.unlink(missing_ok=True)
    assert "noise 199" in plain and "case 5" not in plain, plain

    # A list near the start leaves no gap before it: nothing is dropped twice.
    short = "\n".join(["first", *block, *(f"after {i}" for i in range(30))])
    shown = preflight._failure_excerpt(step, short)
    log = Path(re.search(r"full output: (.+)$", shown, re.MULTILINE).group(1))
    log.unlink(missing_ok=True)
    assert shown.splitlines()[0] == "first" and "  case 39" in shown, shown
    assert "after 29" in shown and "after 0" not in shown, shown


def test_every_test_run_names_its_failing_tests() -> None:
    """Each step that runs `dart test` or `flutter test` runs it through
    `failing_tests.py`, by a path that reaches the script from where the step
    runs it: a wrong `../` fails the step, not the guard."""
    script = (ROOT / "tools" / "ci" / "failing_tests.py").resolve()
    wrapped: set[str] = set()
    for step in preflight.STEPS:
        runs = [(step.cwd, command) for command in step.commands]
        if step.suite:
            runs.append((ROOT / step.suite.run_from, step.suite.runner))
        for cwd, command in runs:
            words = list(command)
            runs_tests = any(
                words[i : i + 2] in (["dart", "test"], ["flutter", "test"])
                for i in range(len(words) - 1)
            )
            if not runs_tests:
                continue
            reporter = [w for w in words if PurePath(w).name == "failing_tests.py"]
            assert reporter, f"{step.name}: a test run that does not name its failures: {words}"
            assert (Path(cwd) / reporter[0]).resolve() == script, (step.name, cwd, reporter)
            assert words[words.index(reporter[0]) + 1] == "--", words
            wrapped.add(step.name)
    # core-tests and app-tests run the whole suite through their own wrappers
    # (which name failures themselves): they appear here for the part of the
    # suite they run alone. Positive control: the steps that run tests at all.
    assert wrapped == {
        "licence-notices",
        "core-tests",
        "rubric-tests",
        "app-tests",
        "app-week-strip-tz",
        "server-tests",
    }, wrapped


def test_default_test_jobs_are_one_per_cpu_capped_at_four() -> None:
    """The cap is what bounds memory; below it, a CPU left idle is time lost.
    Half the CPUs gave a 4-CPU host two test processes; with four its suites
    took a quarter to two fifths less time over two measurements, for much the
    same lowest available memory."""
    assert preflight.test_jobs({}, 16) == 4
    assert preflight.test_jobs({}, 8) == 4
    assert preflight.test_jobs({}, 5) == 4
    assert preflight.test_jobs({}, 4) == 4
    assert preflight.test_jobs({}, 3) == 3
    assert preflight.test_jobs({}, 2) == 2
    assert preflight.test_jobs({}, 1) == 1
    assert preflight.test_jobs({}, None) == 4


def test_test_jobs_override_is_honoured_and_validated() -> None:
    assert preflight.test_jobs({preflight.TEST_JOBS_ENV: "8"}, 16) == 8
    for bad in ("0", "-1", "", "four", "4.5"):
        try:
            preflight.test_jobs({preflight.TEST_JOBS_ENV: bad}, 16)
        except ValueError:
            continue
        raise AssertionError(f"{bad!r} should be rejected, not silently defaulted")


def test_app_tests_cap_flutter_test_concurrency() -> None:
    """Unbounded, `flutter test` starts one engine per two cores: 5.1 GB here."""
    (step,) = [step for step in preflight.STEPS if step.name == "app-tests"]
    (command,) = step.commands
    # The step runs the coverage wrapper, which turns `-j N` into
    # `flutter test --concurrency=N --coverage`.
    assert "tools/ci/run_app_tests_with_coverage.py" in " ".join(command)
    assert command[command.index("-j") + 1] == str(preflight.TEST_JOBS)
    # The step runs what `test_jobs` chose, which is what holds the default to
    # the cap. Not `TEST_JOBS <= MAX_TEST_JOBS`: `PREFLIGHT_TEST_JOBS` may ask
    # for more, and that is the choice of whoever set it, not a failure here.
    assert preflight.TEST_JOBS == preflight.test_jobs(os.environ, os.cpu_count())


def test_app_core_and_server_tests_run_behind_utc() -> None:
    """A UTC+0 runner cannot tell a local-date rule from a UTC one (#2700)."""
    sys.path.insert(0, str(ROOT / "tools" / "ci"))
    import run_app_tests_with_coverage as wrapper

    core = _core_coverage_driver()
    assert preflight.TEST_TZ == wrapper.APP_TEST_TZ == core.CORE_TEST_TZ, (
        preflight.TEST_TZ,
        wrapper.APP_TEST_TZ,
        core.CORE_TEST_TZ,
    )
    for name in ("app-tests", "core-tests", "server-tests"):
        (step,) = [step for step in preflight.STEPS if step.name == name]
        assert dict(step.env).get("TZ") == preflight.TEST_TZ, (name, step.env)
        seen: list[object] = []
        real = preflight.run_command
        preflight.run_command = (
            lambda command, cwd, stopped, env=None: seen.append(env) or (0, "")
        )
        try:
            status, _ = preflight.run_step(
                dataclasses.replace(step, needs_binary=None, commands=(("noop",),))
            )
        finally:
            preflight.run_command = real
        assert status == "ok", (name, status)
        assert seen == [{"TZ": preflight.TEST_TZ}], (name, seen)


def test_the_week_strip_runs_in_a_zone_with_daylight_saving_in_ci_and_here() -> None:
    """The main suites run in a zone with no clock change, so the week strip's
    daylight-saving test (#3155) has its own run, in the same zone and on the
    same file in `_checks.yml` and in preflight."""
    (step,) = [step for step in preflight.STEPS if step.name == "app-week-strip-tz"]
    zone = dict(step.env).get("TZ")
    assert zone == "America/New_York", step.env
    assert zone != preflight.TEST_TZ
    (command,) = step.commands
    test_file = command[-1]
    assert test_file == "test/widgets/weekday_header_strip_test.dart", command
    job = workflow_jobs((WORKFLOWS / "_checks.yml").read_text(encoding="utf-8"))[
        "app-tests"
    ]
    chunks = re.split(r"\n      - ", job)
    (ci,) = [s for s in chunks if test_file in s]
    assert f"          TZ: {zone}" in ci.splitlines(), ci
    assert "        working-directory: app" in ci.splitlines(), ci
    # It runs after the main suite, not instead of it.
    # Compare the steps' own `run:` lines: a comment names the script too.
    (main,) = [
        s
        for s in chunks
        if re.search(r"\n        run: .*run_app_tests_with_coverage\.py", "\n" + s)
    ]
    assert chunks.index(main) < chunks.index(ci), "the week strip runs before the main suite"


def test_ci_runs_the_server_suite_behind_utc() -> None:
    """The server suite has no wrapper script, so `_checks.yml` sets its `TZ`
    on the step that runs it."""
    job = workflow_jobs((WORKFLOWS / "_checks.yml").read_text(encoding="utf-8"))[
        "server-tests"
    ]
    steps = re.split(r"\n      - ", job)
    (step,) = [step for step in steps if "dart test" in step]
    env = re.search(r"\n        env:\n((?:          .*\n?)+)", step)
    assert env, step
    assert f"          TZ: {preflight.TEST_TZ}" in env.group(1).splitlines(), env.group(1)


def test_the_server_suite_runs_from_the_directory_ci_runs_it_from() -> None:
    """Run from the repository root, `dart test server/test` gives the test VM
    no native assets, and every test that opens package:sqlite3 fails to load
    libsqlite3.so; CI runs the suite from the package, where it passes. A run
    of part of the suite goes there too (`Suite.run_from`)."""
    job = workflow_jobs((WORKFLOWS / "_checks.yml").read_text(encoding="utf-8"))[
        "server-tests"
    ]
    steps = re.split(r"\n      - ", job)
    directories = set()
    for word in ("dart analyze", "dart test"):
        (step,) = [step for step in steps if word in step]
        found = re.search(r"\n        working-directory: (\S+)", step)
        assert found, step
        directories.add(found.group(1))
    (directory,) = directories
    (server,) = [step for step in preflight.STEPS if step.name == "server-tests"]
    assert server.cwd == ROOT / directory, (server.cwd, directory)
    assert server.suite.run_from == directory, (server.suite.run_from, directory)


def test_a_command_s_env_is_laid_over_preflight_s_own() -> None:
    command = (
        sys.executable,
        "-c",
        "import os; print(os.environ['PREFLIGHT_TEST_VALUE'], 'PATH' in os.environ)",
    )
    code, output = preflight.run_command(
        command, ROOT, threading.Event(), {"PREFLIGHT_TEST_VALUE": "seen"}
    )
    assert (code, output) == (0, "seen True\n"), (code, output)


def test_default_gate_jobs_are_one_per_cpu_capped_at_eight() -> None:
    assert preflight.gate_jobs({}, 16) == 8
    assert preflight.gate_jobs({}, 8) == 8
    assert preflight.gate_jobs({}, 4) == 4
    assert preflight.gate_jobs({}, 1) == 1
    assert preflight.gate_jobs({}, None) == 8
    # What a run uses is what `gate_jobs` chose (see the same line for
    # TEST_JOBS, and why it is not a comparison with the cap).
    assert preflight.GATE_JOBS == preflight.gate_jobs(os.environ, os.cpu_count())


def test_gate_jobs_override_is_honoured_and_validated() -> None:
    assert preflight.gate_jobs({preflight.GATE_JOBS_ENV: "1"}, 16) == 1
    assert preflight.gate_jobs({preflight.GATE_JOBS_ENV: "12"}, 4) == 12
    # Each override is its own: one does not set the other.
    assert preflight.gate_jobs({preflight.TEST_JOBS_ENV: "1"}, 4) == 4
    assert preflight.test_jobs({preflight.GATE_JOBS_ENV: "1"}, 4) == 4
    for bad in ("0", "-1", "", "four", "4.5"):
        try:
            preflight.gate_jobs({preflight.GATE_JOBS_ENV: bad}, 16)
        except ValueError as error:
            assert preflight.GATE_JOBS_ENV in str(error), error
            continue
        raise AssertionError(f"{bad!r} should be rejected, not silently defaulted")


@contextlib.contextmanager
def gate_jobs_for_test(jobs: int):
    previous = preflight.GATE_JOBS
    preflight.GATE_JOBS = jobs
    try:
        yield
    finally:
        preflight.GATE_JOBS = previous


# Makes the file named first, then waits for the file named second: exits 0
# once it is there, 1 if the seconds given third pass without it.
MEET = (
    "import os, sys, time\n"
    "mine, theirs, patience = sys.argv[1], sys.argv[2], float(sys.argv[3])\n"
    "open(mine, 'w').close()\n"
    "deadline = time.monotonic() + patience\n"
    "while not os.path.exists(theirs):\n"
    "    if time.monotonic() > deadline:\n"
    "        sys.exit(1)\n"
    "    time.sleep(0.01)\n"
)
# Exit 7 is this script giving up by itself, which a test can tell from the
# command having been killed.
GAVE_UP = 7
# Makes the file named first, then waits to be killed: for the file named
# second, which the tests that use this never make while they are asserting.
HANG = MEET.replace("sys.exit(1)", f"sys.exit({GAVE_UP})")
# Long enough that a loaded host does not reach it; reached only by a run
# that is already going to fail.
PATIENCE = "120"
TOUCH = "import sys; open(sys.argv[1], 'w').close()"


def python_step(name: str, script: str, *arguments: object, fast: bool = True):
    command = (sys.executable, "-c", script, *(str(argument) for argument in arguments))
    return preflight.Step(name, f"test {name}", (command,), fast=fast)


def wait_until(condition, seconds: float = 60) -> bool:
    deadline = time.monotonic() + seconds
    while not condition():
        if time.monotonic() > deadline:
            return False
        time.sleep(0.01)
    return True


def wait_for(path: Path, seconds: float = 60) -> bool:
    return wait_until(path.exists, seconds)


@contextlib.contextmanager
def started_processes():
    """Every process preflight starts, so a test can ask how each one ended."""
    started: list[subprocess.Popen] = []
    real = preflight.subprocess.Popen

    def recording(*args, **kwargs):
        process = real(*args, **kwargs)
        started.append(process)
        return process

    # preflight.subprocess is the process-wide module: restore it.
    preflight.subprocess.Popen = recording
    try:
        yield started
    finally:
        preflight.subprocess.Popen = real


def test_python_gates_run_at_the_same_time() -> None:
    """The Python gates were run one after another, which left all but one of
    a host's CPUs idle for as long as they took (incidents.md, "A full
    preflight took 47 minutes", has the measurements). Each of the two here
    waits for a file the other makes as it starts, so one after another the
    first gives up."""
    with tempfile.TemporaryDirectory() as directory:
        one, two = Path(directory) / "one", Path(directory) / "two"
        steps = (
            python_step("first", MEET, one, two, PATIENCE),
            python_step("second", MEET, two, one, PATIENCE),
        )
        with steps_for_test(*steps), gate_jobs_for_test(2):
            code, output = invoke()
    assert code == 0, output
    assert "OK: 2 step(s) passed" in output, output


def test_one_gate_job_runs_the_gates_one_after_another() -> None:
    """`PREFLIGHT_GATE_JOBS=1` is the run as it was. The first gate cannot be
    met by a second that has not started, however long it waits, so its wait
    is short; the second finds the first's file already there."""
    with tempfile.TemporaryDirectory() as directory:
        one, two = Path(directory) / "one", Path(directory) / "two"
        steps = (
            python_step("first", MEET, one, two, "0.2"),
            python_step("second", MEET, two, one, PATIENCE),
        )
        with steps_for_test(*steps), gate_jobs_for_test(1):
            code, output = invoke()
    assert code == 1, output
    assert "FAIL first" in output and "ok   second" in output, output


def test_step_lines_keep_the_order_of_the_steps() -> None:
    """A gate that finishes first is not printed first: the lines come in the
    order `--list` gives, whichever run they are from. The first gate here
    ends only once the second has made its file, which is all the second does."""
    with tempfile.TemporaryDirectory() as directory:
        one, two = Path(directory) / "one", Path(directory) / "two"
        steps = (
            python_step("first", MEET, one, two, PATIENCE),
            python_step("second", TOUCH, two),
            python_step("third", TOUCH, Path(directory) / "three"),
        )
        with steps_for_test(*steps), gate_jobs_for_test(3):
            code, output = invoke()
    assert code == 0, output
    assert [line.split()[1] for line in output.splitlines()[:3]] == [
        "first",
        "second",
        "third",
    ], output


def test_a_toolchain_step_starts_after_every_python_gate() -> None:
    """A Dart step is budgeted the machine's memory and timed on all its CPUs,
    so no gate runs beside it: not even one listed after it, which is where
    this one is. The gate waits a moment for the toolchain step to start, then
    makes the file that step needs to find when it does."""
    with tempfile.TemporaryDirectory() as directory:
        early, done = Path(directory) / "early", Path(directory) / "done"
        toolchain = (
            "import os, sys\n"
            "if not os.path.exists(sys.argv[1]):\n"
            "    open(sys.argv[2], 'w').close()\n"
            "    sys.exit(1)\n"
        )
        gate = (
            "import os, sys, time\n"
            "deadline = time.monotonic() + 0.3\n"
            "while not os.path.exists(sys.argv[2]) and time.monotonic() < deadline:\n"
            "    time.sleep(0.01)\n"
            "open(sys.argv[1], 'w').close()\n"
        )
        steps = (
            python_step("slow", toolchain, done, early, fast=False),
            python_step("fast", gate, done, early),
        )
        with private_lock_path(), steps_for_test(*steps), gate_jobs_for_test(2):
            code, output = invoke()
        assert not early.exists(), "the toolchain step started beside a gate"
    assert code == 0, output


def test_a_stopped_run_starts_no_command() -> None:
    """Asked of what was started, not of what a command got done: one that
    is started and then killed can die before it has anything to show."""
    stopped = threading.Event()
    stopped.set()
    with started_processes() as processes:
        try:
            preflight.run_command(NOOP, ROOT, stopped)
        except preflight.RunStopped:
            pass
        else:
            raise AssertionError("a command ran in a run that had been stopped")
    assert not processes, "the command was started, then disowned"


def test_a_command_s_output_is_what_subprocess_run_gave() -> None:
    """The output is read by a thread of preflight's own, where
    `subprocess.run` used to read it; the text has to be the same: every
    kind of line ending as a newline, bytes that are not UTF-8 replaced,
    stderr where it was written, and more than a pipe holds."""
    script = (
        "import os, sys\n"
        "out = sys.stdout.buffer\n"
        "out.write(b'one\\r\\ntwo\\rthree\\n\\xff\\xfe caf\\xc3\\xa9\\n')\n"
        "out.write(b'x' * 300000 + b'\\n')\n"
        "out.flush()\n"
        "os.write(2, b'last, on stderr\\n')\n"
        "sys.exit(5)\n"
    )
    command = (sys.executable, "-c", script)
    expected = subprocess.run(
        command,
        cwd=ROOT,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        encoding="utf-8",
        errors="replace",
    )
    assert expected.returncode == 5, expected
    assert expected.stdout.startswith("one\ntwo\nthree\n\ufffd\ufffd caf\u00e9\nxxx"), (
        expected.stdout[:40]
    )
    assert expected.stdout.endswith("xxx\nlast, on stderr\n"), expected.stdout[-40:]
    code, output = preflight.run_command(command, ROOT, threading.Event())
    assert (code, output) == (5, expected.stdout), (code, len(output), output[:40])


def handed_on(directory: Path):
    """A command that hands its output on, then waits to be killed, and the
    four files that say how far things have got.

    The process that ends up holding the output was started by one the
    command started and waited for, which ended at once. So by the time the
    command makes `started`, the holder is no longer the command's: a stop
    that kills what a command started, as one on Linux does, does not find
    it. It makes `child_started` once it is running, holds the output until
    `release` is made, two minutes at most, and makes `gone` as it ends.
    """
    started, release = directory / "started", directory / "release"
    child_started, gone = directory / "child-started", directory / "gone"
    holder = (
        "import os, sys, time\n"
        "open(sys.argv[3], 'w').close()\n"
        "deadline = time.monotonic() + 120\n"
        "while not os.path.exists(sys.argv[1]) and time.monotonic() < deadline:\n"
        "    time.sleep(0.01)\n"
        "open(sys.argv[2], 'w').close()\n"
    )
    between = (
        "import subprocess, sys\n"
        f"subprocess.Popen([sys.executable, '-c', {holder!r}, *sys.argv[1:4]])\n"
    )
    parent = (
        "import subprocess, sys\n"
        f"subprocess.run([sys.executable, '-c', {between!r}, sys.argv[2], *sys.argv[4:6]], check=True)\n"
        f"exec({HANG!r})\n"
    )
    command = (
        sys.executable, "-c", parent,
        str(started), str(release), PATIENCE, str(gone), str(child_started),
    )
    return command, started, child_started, release, gone


def test_stopping_a_run_does_not_wait_for_what_a_command_started() -> None:
    """A killed command's output stays open while anything that was handed it
    still holds it, and not everything a gate's tests start is still theirs
    to be killed with them. The command here hands its output to a process
    that outlives it; the wait for the command must end when the run stops,
    not when that process lets go."""
    with tempfile.TemporaryDirectory() as directory:
        command, started, child_started, release, gone = handed_on(Path(directory))
        stopped = threading.Event()
        outcome: list[object] = []

        def run() -> None:
            try:
                outcome.append(preflight.run_command(command, ROOT, stopped))
            except BaseException as error:  # noqa: BLE001 - recorded for the assertion
                outcome.append(error)

        with started_processes() as processes:
            waiter = threading.Thread(target=run)
            waiter.start()
            try:
                assert wait_for(started) and wait_for(child_started), "the command never started"
                stopped.set()
                waiter.join(timeout=30)
                held = not gone.exists()
                returned = not waiter.is_alive()
            finally:
                release.write_text("", encoding="utf-8")
                waiter.join(timeout=180)
                assert wait_for(gone, 180), "the started process did not end by itself"
        assert held, "the started process had already let go; this showed nothing"
        assert returned, "the wait went on until the started process let go"
        assert isinstance(outcome[0], preflight.RunStopped), outcome
        (process,) = processes
        assert process.returncode not in (None, GAVE_UP), process.returncode


@contextlib.contextmanager
def exit_waited_for():
    """An event set once preflight has waited for a process to exit."""
    waited = threading.Event()
    real = preflight.subprocess.Popen

    class Watched(real):
        def wait(self, timeout=None):
            waited.set()
            return super().wait(timeout)

    # preflight.subprocess is the process-wide module: restore it.
    preflight.subprocess.Popen = Watched
    try:
        yield waited
    finally:
        preflight.subprocess.Popen = real


def test_stopping_a_run_does_not_wait_for_a_command_that_closed_its_output() -> None:
    """A command can close its output and go on running. The end of its
    output is then not the end of the wait for it, and a stop has to be
    noticed in the wait that follows. The stop here comes only once that
    wait has begun, so it is that wait which has to notice it."""
    quiet = "import os\nos.close(1)\nos.close(2)\n" + HANG
    with tempfile.TemporaryDirectory() as directory:
        started, release = Path(directory) / "started", Path(directory) / "release"
        command = (sys.executable, "-c", quiet, str(started), str(release), PATIENCE)
        stopped = threading.Event()
        outcome: list[object] = []

        def run() -> None:
            try:
                outcome.append(preflight.run_command(command, ROOT, stopped))
            except BaseException as error:  # noqa: BLE001 - recorded for the assertion
                outcome.append(error)

        with exit_waited_for() as waited, started_processes() as processes:
            waiter = threading.Thread(target=run)
            waiter.start()
            try:
                assert wait_for(started), "the command never started"
                assert waited.wait(60), "the end of the output was never reached"
                stopped.set()
                waiter.join(timeout=30)
                returned = not waiter.is_alive()
            finally:
                release.write_text("", encoding="utf-8")
                waiter.join(timeout=180)
        assert returned, "the wait went on until the command ended by itself"
        assert isinstance(outcome[0], preflight.RunStopped), outcome
        (process,) = processes
        assert process.returncode not in (None, 0, GAVE_UP), process.returncode


# A run of its own, as far as one command goes: it loads the preflight named
# first, stops the command (the fourth argument on) once the two files named
# second and third are there, says so, and ends by running off its end.
STOPPED_RUN = (
    "import importlib.util, os, sys, threading, time\n"
    "spec = importlib.util.spec_from_file_location('preflight_in_a_run', sys.argv[1])\n"
    "preflight = importlib.util.module_from_spec(spec)\n"
    "sys.modules[spec.name] = preflight\n"
    "spec.loader.exec_module(preflight)\n"
    "stopped = threading.Event()\n"
    "def stop():\n"
    "    deadline = time.monotonic() + 120\n"
    "    while not all(map(os.path.exists, sys.argv[2:4])) and time.monotonic() < deadline:\n"
    "        time.sleep(0.01)\n"
    "    stopped.set()\n"
    "threading.Thread(target=stop, daemon=True).start()\n"
    "try:\n"
    "    preflight.run_command(sys.argv[4:], os.getcwd(), stopped)\n"
    "except preflight.RunStopped:\n"
    "    print('stopped', flush=True)\n"
    "else:\n"
    "    sys.exit(3)\n"
)


def test_a_run_ends_while_a_killed_command_s_output_is_still_held() -> None:
    """The thread that reads a command's output ends only when everything
    that was handed it has let go of it, and Python does not exit while a
    thread that is not a daemon is running. A stopped run has to be able to
    end all the same. The run here is an interpreter of its own: it stops
    its one command, whose output a process that is no longer the command's
    still holds, and has to have exited before that process lets go."""
    with tempfile.TemporaryDirectory() as directory:
        command, started, child_started, release, gone = handed_on(Path(directory))
        said = Path(directory) / "said"
        with said.open("w", encoding="utf-8") as output:
            run = subprocess.Popen(
                (
                    sys.executable, "-c", STOPPED_RUN,
                    str(SCRIPT), str(started), str(child_started), *command,
                ),
                cwd=ROOT,
                stdout=output,
                stderr=subprocess.STDOUT,
            )
        try:
            began = wait_for(started) and wait_for(child_started)
            try:
                run.wait(timeout=30 if began else 0)
            except subprocess.TimeoutExpired:
                pass
            ended = run.returncode is not None
            held = not gone.exists()
        finally:
            release.write_text("", encoding="utf-8")
            run.wait(timeout=180)
            left = began and not wait_for(gone, 180)
        text = said.read_text(encoding="utf-8")
        assert began, f"the command never started: {text}"
        assert not left, "the started process did not end by itself"
        assert held, "the started process had already let go; this showed nothing"
        assert ended, "the run did not end until the started process let go"
        assert (run.returncode, text.strip()) == (0, "stopped"), (run.returncode, text)


@contextlib.contextmanager
def unreadable_output(error: BaseException):
    """Every process preflight starts has output that raises `error` when read."""
    real = preflight.subprocess.Popen

    class Unreadable(real):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)

            def read(*_size):
                raise error

            self.stdout.read = read

    # preflight.subprocess is the process-wide module: restore it.
    preflight.subprocess.Popen = Unreadable
    try:
        yield
    finally:
        preflight.subprocess.Popen = real


class _Unreadable(BaseException):
    """Not an Exception, so that it is passed on for what it is, not its kind."""


def test_an_error_reading_a_command_s_output_ends_the_wait_for_it() -> None:
    """The output is read in a thread of its own. An error there, of any
    kind, has to come out where the output is waited for: left in that
    thread, the wait would never end, and passed over, the command would be
    waited for as if it had written nothing. The command is killed, as for
    any other error."""
    error = _Unreadable("the output could not be read")
    with tempfile.TemporaryDirectory() as directory:
        started, release = Path(directory) / "started", Path(directory) / "release"
        command = (sys.executable, "-c", HANG, str(started), str(release), PATIENCE)
        stopped = threading.Event()
        outcome: list[object] = []

        def run() -> None:
            try:
                outcome.append(preflight.run_command(command, ROOT, stopped))
            except BaseException as raised:  # noqa: BLE001 - recorded for the assertion
                outcome.append(raised)

        with unreadable_output(error), started_processes() as processes:
            waiter = threading.Thread(target=run)
            waiter.start()
            try:
                waiter.join(timeout=30)
                returned = not waiter.is_alive()
            finally:
                release.write_text("", encoding="utf-8")
                stopped.set()
                waiter.join(timeout=180)
        assert returned, "the wait went on after the output could not be read"
        assert outcome == [error], outcome
        (process,) = processes
        assert process.returncode not in (None, 0, GAVE_UP), process.returncode


def test_a_command_s_output_is_closed_once_it_has_been_read() -> None:
    """Each command has a pipe of its own. The thread that read it closes
    it; left open, it would last until the garbage collector got to it."""
    with started_processes() as processes:
        code, _ = preflight.run_command(NOOP, ROOT, threading.Event())
    (process,) = processes
    assert code == 0 and process.stdout.closed, (code, process.stdout)


class _ClosedOutput(io.StringIO):
    """Where the run's lines go, once whatever was reading them has gone."""

    def write(self, text: str) -> int:
        raise BrokenPipeError(32, "Broken pipe")


def test_a_run_that_fails_itself_stops_its_gates() -> None:
    """With one step at a time, a run that died while printing a line had
    nothing left running. Now the other gates are, in threads the run waits
    for as it leaves. The first gate here ends once the second has started,
    and its line cannot be written; the second never ends by itself."""
    with tempfile.TemporaryDirectory() as directory:
        one, two = Path(directory) / "one", Path(directory) / "two"
        never = Path(directory) / "never"
        steps = (
            python_step("first", MEET, one, two, PATIENCE),
            python_step("second", HANG, two, never, PATIENCE),
        )
        with steps_for_test(*steps), gate_jobs_for_test(2), started_processes() as processes:
            try:
                with contextlib.redirect_stdout(_ClosedOutput()):
                    preflight.main([])
            except BrokenPipeError:
                pass
            else:
                raise AssertionError("the run went on without anywhere to print")
    assert len(processes) == 2, processes
    for process in processes:
        assert process.returncode not in (None, GAVE_UP), process.returncode


def _interrupted_run_stops(step_is_fast: bool) -> None:
    with tempfile.TemporaryDirectory() as directory:
        started, never = Path(directory) / "started", Path(directory) / "never"
        step = python_step("hangs", HANG, started, never, PATIENCE, fast=step_is_fast)

        def interrupt() -> None:
            if wait_for(started):
                _thread.interrupt_main()

        # An interrupt is only an exception while Python's own handler is
        # installed, and it is not in a process started with SIGINT ignored
        # (a script's background job, for one).
        previous = signal.signal(signal.SIGINT, signal.default_int_handler)
        interrupter = threading.Thread(target=interrupt)
        try:
            with private_lock_path(), steps_for_test(step), started_processes() as processes:
                interrupter.start()
                try:
                    invoke()
                except KeyboardInterrupt:
                    pass
                else:
                    raise AssertionError("the run was not interrupted")
        finally:
            interrupter.join()
            signal.signal(signal.SIGINT, previous)
    (process,) = processes
    assert process.returncode not in (None, GAVE_UP), process.returncode


def test_an_interrupt_stops_a_python_gate() -> None:
    """The run waits for a gate in turns: an interrupt is noted, acted on at
    the next turn, and the gate is killed rather than waited for."""
    _interrupted_run_stops(step_is_fast=True)


def test_an_interrupt_stops_a_toolchain_step() -> None:
    _interrupted_run_stops(step_is_fast=False)


def _ended(pid: int) -> bool:
    """Whether the process with this number has ended. One that has ended
    and not been waited for is still listed, on Linux as a zombie."""
    # Signal 0 asks and sends nothing, where signals are; on Windows `os.kill`
    # would end the process instead.
    assert os.name == "posix", os.name
    try:
        stat = Path("/proc", str(pid), "stat").read_bytes()
    except OSError:
        pass
    else:
        return stat.rpartition(b")")[2].split()[0] == b"Z"
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return True
    except PermissionError:
        pass
    return False


# One process in a line of them, the first argument saying how many more come
# after it: it starts the next, writes its own number where the test reads it
# (`pid-0` is the last of the line), and waits to be killed: for `release`,
# which the tests that use this do not make while they are asserting. It is
# given its own text as its last argument, to hand on.
CHAIN = (
    "import os, subprocess, sys, time\n"
    "more, directory, patience = int(sys.argv[1]), sys.argv[2], float(sys.argv[3])\n"
    "if more:\n"
    "    subprocess.Popen([sys.executable, '-c', sys.argv[4], str(more - 1), *sys.argv[2:]])\n"
    "name = os.path.join(directory, f'pid-{more}')\n"
    "with open(name + '.part', 'w') as file:\n"
    "    file.write(str(os.getpid()))\n"
    "os.replace(name + '.part', name)\n"
    "deadline = time.monotonic() + patience\n"
    "while not os.path.exists(os.path.join(directory, 'release')):\n"
    "    if time.monotonic() > deadline:\n"
    f"        sys.exit({GAVE_UP})\n"
    "    time.sleep(0.01)\n"
)


def chain(directory: str, more: int):
    """A command that is the first of a line of `more + 1` processes, and the
    files their numbers are read from, the command's own first."""
    command = (sys.executable, "-c", CHAIN, str(more), directory, PATIENCE, CHAIN)
    return command, [Path(directory) / f"pid-{left}" for left in range(more, -1, -1)]


def numbers_in(files) -> list[int]:
    return [int(file.read_text(encoding="utf-8")) for file in files]


def test_stopping_a_command_kills_what_it_started() -> None:
    """A killed command's own processes ran on behind the run that had
    stopped it: a gate's test runner was killed and the tests it had started
    were not (incidents.md, "A full preflight took 47 minutes"). The command
    here starts a process that starts another. Both have to have ended once
    the stop returns, and nothing but the stop has told them to.

    Where the processes a command started cannot be listed they are left, as
    they always were, and there is nothing here to ask."""
    if not preflight._listed_here():
        return
    with tempfile.TemporaryDirectory() as directory:
        command, files = chain(directory, more=2)
        stopped = threading.Event()
        outcome: list[object] = []
        below: list[int] = []

        def run() -> None:
            try:
                outcome.append(preflight.run_command(command, ROOT, stopped))
            except BaseException as error:  # noqa: BLE001 - recorded for the assertion
                outcome.append(error)

        with started_processes() as processes:
            waiter = threading.Thread(target=run)
            waiter.start()
            try:
                assert all(wait_for(file) for file in files), "the processes never started"
                below = numbers_in(files[1:])
                stopped.set()
                waiter.join(timeout=30)
                returned = not waiter.is_alive()
                ended = returned and wait_until(lambda: all(map(_ended, below)), 30)
            finally:
                (Path(directory) / "release").write_text("", encoding="utf-8")
                waiter.join(timeout=180)
                assert wait_until(lambda: all(map(_ended, below)), 180), (
                    "the test left a process behind"
                )
        assert returned, "the stop did not end the wait for the command"
        assert isinstance(outcome[0], preflight.RunStopped), outcome
        assert ended, "what the command had started ran on after the stop"
        (process,) = processes
        assert process.returncode not in (None, 0, GAVE_UP), process.returncode


# A process whose first thread ends and leaves another running, until
# `release` is there or its patience (the second argument) is out. Before
# that it starts the last of a line of processes (`CHAIN`, its third
# argument), and it writes its own number to `first`.
FIRST_THREAD_ENDS = (
    "import ctypes, os, subprocess, sys, threading, time\n"
    "directory, patience = sys.argv[1], float(sys.argv[2])\n"
    "subprocess.Popen([sys.executable, '-c', sys.argv[3], '0', *sys.argv[1:4]])\n"
    "def runs_on():\n"
    "    deadline = time.monotonic() + patience\n"
    "    while not os.path.exists(os.path.join(directory, 'release')):\n"
    "        if time.monotonic() > deadline:\n"
    "            break\n"
    "        time.sleep(0.01)\n"
    "threading.Thread(target=runs_on).start()\n"
    "name = os.path.join(directory, 'first')\n"
    "with open(name + '.part', 'w') as file:\n"
    "    file.write(str(os.getpid()))\n"
    "os.replace(name + '.part', name)\n"
    # The C library's end of a thread: of this one, and not of the process.
    "ctypes.CDLL(None).pthread_exit(None)\n"
)
# A command that starts one of those, and waits to be killed.
STARTS_IT = (
    "import subprocess, sys\n"
    "subprocess.Popen([sys.executable, '-c', sys.argv[4], sys.argv[5], sys.argv[3], sys.argv[6]])\n"
    + HANG
)


def _thread_states(pid: int) -> list[bytes]:
    """The state of each thread of a process, read here and not by preflight."""
    states = []
    try:
        for thread in os.listdir(f"/proc/{pid}/task"):
            stat = Path("/proc", str(pid), "task", thread, "stat").read_bytes()
            states.append(stat.rpartition(b")")[2].split()[0])
    except OSError:
        pass
    return states


def test_stopping_a_command_reaches_a_process_whose_first_thread_has_ended() -> None:
    """The command here starts a process whose first thread ends while
    another runs on, and which has started a process of its own. Linux lists
    it as ended. Both have to have been killed once the stop returns: passed
    over as ended, it ran on, and what it had started was never found."""
    if not preflight._listed_here():
        return
    with tempfile.TemporaryDirectory() as directory:
        started, first, last = (Path(directory) / name for name in ("started", "first", "pid-0"))
        command = (
            sys.executable, "-c", STARTS_IT,
            str(started), str(Path(directory) / "release"), PATIENCE,
            FIRST_THREAD_ENDS, directory, CHAIN,
        )
        stopped = threading.Event()
        outcome: list[object] = []
        numbers: list[int] = []

        def run() -> None:
            try:
                outcome.append(preflight.run_command(command, ROOT, stopped))
            except BaseException as error:  # noqa: BLE001 - recorded for the assertion
                outcome.append(error)

        def running(pid: int) -> bool:
            return any(state not in (b"Z", b"X") for state in _thread_states(pid))

        def first_thread_ended(pid: int) -> bool:
            states = _thread_states(pid)
            return len(states) == 2 and states.count(b"Z") == 1 and running(pid)

        waiter = threading.Thread(target=run)
        waiter.start()
        try:
            began = all(wait_for(file) for file in (started, first, last))
            if began:
                numbers = numbers_in((first, last))
            as_meant = began and wait_until(lambda: first_thread_ended(numbers[0]))
            listed_as = Path("/proc", str(numbers[0]), "stat").read_bytes() if as_meant else b""
            stopped.set()
            waiter.join(timeout=30)
            returned = not waiter.is_alive()
            ended = returned and wait_until(
                lambda: not running(numbers[0]) and _ended(numbers[1]), 30
            )
        finally:
            (Path(directory) / "release").write_text("", encoding="utf-8")
            waiter.join(timeout=180)
            assert wait_until(
                lambda: not any(map(running, numbers)), 180
            ), "the test left a process behind"
    assert as_meant, "the process never came to have its first thread ended and another running"
    assert listed_as.rpartition(b")")[2].split()[0] == b"Z", listed_as
    assert returned, "the stop did not end the wait for the command"
    assert isinstance(outcome[0], preflight.RunStopped), outcome
    assert ended, "the process listed as ended, or what it had started, ran on after the stop"


def test_the_process_table_is_read_past_a_name_that_looks_like_one() -> None:
    """A process's name is its own to set, and sits in the line the parent is
    read from, in brackets, before it. One with a bracket and numbers of its
    own in it must not be read as the fields that follow. A process that has
    ended and not been waited for is still listed, and is not one to stop."""
    if not preflight._listed_here():
        return
    assert preflight._parents()[os.getpid()] == os.getppid()
    with tempfile.TemporaryDirectory() as directory:
        started, release = Path(directory) / "started", Path(directory) / "release"
        renamed = "open('/proc/self/comm', 'w').write('a) R 1 (b')\n" + HANG
        named = subprocess.Popen((sys.executable, "-c", renamed, str(started), str(release), "60"))
        ended = subprocess.Popen(NOOP)
        try:
            assert wait_for(started), "the process never started"
            assert wait_until(lambda: _ended(ended.pid)), "the process never ended"
            parents = preflight._parents()
        finally:
            release.write_text("", encoding="utf-8")
            named.wait(timeout=180)
            ended.wait(timeout=180)
    assert parents[named.pid] == os.getpid(), parents[named.pid]
    assert ended.pid not in parents, parents[ended.pid]


@contextlib.contextmanager
def proc_for_test(directory: Path):
    """A process table that is written out, so that a test can hold it still."""
    previous = preflight.PROC
    preflight.PROC = directory
    try:
        yield
    finally:
        preflight.PROC = previous


def test_processes_are_listed_only_from_a_table_of_this_process_s_own() -> None:
    """A process can be shown another's table: a container can be handed its
    host's. The numbers in it are other processes' numbers here, and a
    signal sent on the strength of them goes to the wrong ones. `self`, in
    the table, names the process that is reading it and gives its parent.
    Both have to be this process's: one number can be the same in two tables
    by chance."""
    if os.name != "posix":
        return

    def listed(itself: int | None, parent: int | None = None, group: int = 0) -> bool:
        with tempfile.TemporaryDirectory() as name, proc_for_test(Path(name)):
            if itself is not None:
                os.symlink(str(itself), Path(name) / "self")
            if parent is not None:
                (Path(name) / str(itself)).mkdir()
                # The name is the process's own to set, as it is in any line.
                line = f"{itself} (a) R 1 (b) S {parent} {group} 0"
                (Path(name) / str(itself) / "stat").write_text(line, encoding="utf-8")
            return preflight._listed_here()

    pid, parent = os.getpid(), os.getppid()
    found = {
        "no table": listed(None),
        "another process": listed(pid + 1, parent),
        "another parent": listed(pid, parent + 1),
        # The field after the parent is the process group, which can have
        # any process's number.
        "another parent, in a group with this parent's number": listed(pid, parent + 1, parent),
        "no parent to read": listed(pid),
        "this process": listed(pid, parent),
    }
    assert found == {
        "no table": False,
        "another process": False,
        "another parent": False,
        "another parent, in a group with this parent's number": False,
        "no parent to read": False,
        "this process": True,
    }, found
    # The tests of what happens to real processes pass over a host that
    # cannot list them, which a Linux host can be (the container above). The
    # one CI runs these on must not be, or none of them would say anything.
    if os.environ.get("GITHUB_ACTIONS") == "true" and sys.platform.startswith("linux"):
        assert preflight._listed_here(), "the processes here are not listed"


def written_process(directory: Path, pid: int, *threads: bytes) -> None:
    """A process in a table that is written out: a line for each of its
    threads, and for the process the line of its first, as Linux lists it."""
    for number, stat in enumerate(threads):
        thread = directory / str(pid) / "task" / str(pid + number)
        thread.mkdir(parents=True)
        (thread / "stat").write_bytes(stat)
    (directory / str(pid) / "stat").write_bytes(threads[0])


def test_a_process_is_listed_for_as_long_as_any_thread_of_it_runs() -> None:
    """A process is listed in the state of its first thread, and that thread
    can end and leave the others running. Such a process is listed as ended
    and is as live as any, with everything it started still under it: passed
    over, it and all of that ran on after a stop. A process all of whose
    threads have ended starts nothing, and is not one to stop. An entry that
    is not a process, or that went as it was being read, is passed over, and
    a table that cannot be read lists nothing."""
    with tempfile.TemporaryDirectory() as name, proc_for_test(Path(name)):
        directory = Path(name)
        written_process(directory, 100, b"100 (a) Z 1 0", b"101 (a) S 1 0")
        written_process(directory, 200, b"200 (a) Z 1 0")
        written_process(directory, 300, b"300 (a) Z 1 0", b"301 (a) X 1 0")
        written_process(directory, 400, b"400 (a) S 100 0")
        # Gone between the listing and the read: of the process, and of its
        # threads.
        (directory / "500").mkdir()
        (directory / "600").mkdir()
        (directory / "600" / "stat").write_bytes(b"600 (a) Z 1 0")
        # Not a process, whatever is in it.
        written_process(directory / "self", 700, b"700 (a) S 1 0")
        (directory / "self" / "stat").write_bytes(b"700 (a) S 1 0")
        parents = preflight._parents()
    assert parents == {100: 1, 400: 100}, parents
    with proc_for_test(Path(name)):
        assert not os.path.exists(name)
        assert preflight._parents() == {}


def test_a_process_is_at_rest_once_every_thread_of_it_has_stopped() -> None:
    """Any thread of a process can be the one that is in the middle of
    starting another, so one stopped thread does not show that a process
    will start nothing. A name is the process's own to set, and one that
    looks like a state must not be read as one."""
    with tempfile.TemporaryDirectory() as name, proc_for_test(Path(name)):
        directory = Path(name)
        written_process(directory, 100, b"100 (a) T 1 0", b"101 (a) T 1 0")
        written_process(directory, 200, b"200 (a) T 1 0", b"201 (a) S 1 0")
        written_process(directory, 300, b"300 (a) Z 1 0", b"301 (a) X 1 0")
        written_process(directory, 400, b"400 (b) R 1 (c) t 1 0")
        # A thread that ended between being listed and being read, and one
        # whose line was read with nothing in it.
        (directory / "500" / "task" / "500").mkdir(parents=True)
        written_process(directory, 700, b"700 (a) T 1 0", b"")
        at_rest = {pid: preflight._at_rest(pid) for pid in (100, 200, 300, 400, 500, 600, 700)}
    assert at_rest == {
        100: True, 200: False, 300: True, 400: True, 500: True, 600: True, 700: True
    }, at_rest


def test_the_wait_for_processes_to_stop_ends_when_they_have_or_gives_up() -> None:
    """A process stops a moment after it is sent the signal, and one that
    cannot be stopped never does: the wait is for the first, and must not
    go on for the second. Here 1 is stopped from the start, 2 at the fourth
    look and 3 never. The clock is the test's own, and a sleep is what moves
    it, so nothing here takes the time it speaks of."""
    looks: collections.Counter[int] = collections.Counter()

    def at_rest(pid: int) -> bool:
        looks[pid] += 1
        if looks[pid] > 100_000:
            raise AssertionError("the wait went on long after it should have given up")
        return pid == 1 or (pid == 2 and looks[pid] > 3)

    began = 1000.0
    now = [began]

    def sleep(seconds: float) -> None:
        assert seconds > 0, seconds
        now[0] += seconds

    real = preflight._at_rest
    preflight._at_rest = at_rest
    try:
        with clock_for_test(now, sleep):
            stopped = preflight._rest((1, 2))
            assert (stopped, looks[1], looks[2]) == (True, 1, 4), (stopped, looks)
            assert now[0] - began < preflight.REST_SECONDS, now[0] - began
            began = now[0]
            assert preflight._rest((1, 3)) is False
            # One that is at rest is not looked at again while another is
            # waited for.
            assert looks[1] == 2, looks
            waited = now[0] - began
            assert preflight.REST_SECONDS < waited < preflight.REST_SECONDS * 1.5, waited
    finally:
        preflight._at_rest = real


def _another_request_to_stop_waits_for_the_gates(how: str) -> None:
    """The run of the three tests below. "one gate": interrupted once its
    command has started. "as handed over": something goes wrong as the gate
    after that one is being handed to its thread. "two gates": interrupted
    once both commands have started, and the first of them to be killed is
    killed at once."""
    if os.name != "posix":
        return
    left = threading.Event()
    quick = threading.Semaphore(1 if how == "two gates" else 0)
    order: list[str] = []
    handed: list = []
    real = preflight._kill_tree
    real_threads = preflight.concurrent.futures.ThreadPoolExecutor

    def kill_tree(process) -> None:
        if quick.acquire(blocking=False):
            real(process)
            order.append("the command was killed")
            return
        if how == "two gates":
            # Not until the other gate is done, which is when a run that
            # waited for the first of its gates only would go on.
            done = preflight.concurrent.futures.wait(
                handed, timeout=60, return_when=preflight.concurrent.futures.FIRST_COMPLETED
            ).done
            assert done, "the gate whose command was killed at once never finished"
        for _ in range(3):
            os.kill(os.getpid(), signal.SIGTERM)
            if left.wait(0.2):
                order.append("the run ended")
                break
        real(process)
        order.append("the command was killed")

    with tempfile.TemporaryDirectory() as directory:
        started, never = Path(directory) / "started", Path(directory) / "never"
        next_started = Path(directory) / "next"
        steps = (
            python_step("hangs", HANG, started, never, PATIENCE),
            python_step("next", HANG, next_started, never, PATIENCE),
        )

        class Watched(real_threads):
            """Keeps what it hands over. "as handed over", its second gate is
            not: an error is raised there instead, once the first gate's
            command has started."""

            def submit(self, *args, **kwargs):
                if how == "as handed over" and handed:
                    assert wait_for(started), "the first gate's command never started"
                    raise KeyboardInterrupt
                handed.append(super().submit(*args, **kwargs))
                return handed[-1]

        def interrupt() -> None:
            if how == "as handed over" or not wait_for(started):
                return
            if how == "one gate" or wait_for(next_started):
                _thread.interrupt_main()

        previous = signal.signal(signal.SIGINT, signal.default_int_handler)
        interrupter = threading.Thread(target=interrupt)
        preflight._kill_tree = kill_tree
        # preflight.concurrent is the process-wide module: restore it.
        preflight.concurrent.futures.ThreadPoolExecutor = Watched
        try:
            # Two at a time, whatever this host or its environment would give.
            running = steps[: 1 if how == "one gate" else 2]
            with steps_for_test(*running), gate_jobs_for_test(2), signals_as(signal.SIG_DFL):
                interrupter.start()
                try:
                    invoke()
                except BaseException as raised:  # noqa: BLE001 - kept for the assertion
                    outcome = raised
                else:
                    outcome = None
                finally:
                    left.set()
                    # Every gate that was handed over, whatever became of it.
                    preflight.concurrent.futures.wait(handed, timeout=180)
        finally:
            interrupter.join()
            preflight.concurrent.futures.ThreadPoolExecutor = real_threads
            preflight._kill_tree = real
            signal.signal(signal.SIGINT, previous)
    killed = 2 if how == "two gates" else 1
    assert order == ["the command was killed"] * killed, order
    # The run ends by the stop it acted on; the signals after it were noted,
    # and nothing more.
    assert type(outcome) is KeyboardInterrupt, outcome
    assert outcome.__context__ is None, outcome.__context__


def test_another_request_to_stop_waits_for_the_gates_to_be_killed() -> None:
    """A run that is stopping waits for its gate threads, and each of those
    has, for a moment, processes it has stopped and not yet killed. A signal
    that ended the run during that wait would leave them stopped, for good.
    The run here is interrupted. Its gate thread, as it comes to kill its
    command, sends the run SIGTERM, more than once, and gives the main
    thread time to leave the run on it, which it must not do before the
    command has been killed. A stopping run notes such a signal and nothing
    more, and ends by the interrupt.

    The time given is a time in which a run that does not wait would have
    left. A machine too busy for that hides such a run; it cannot make one
    that waits look as if it had not."""
    _another_request_to_stop_waits_for_the_gates("one gate")


def test_the_wait_for_the_gates_to_be_killed_is_for_every_one_of_them() -> None:
    """Gates do not take the same time to kill their commands. The run waits
    for the last of them: here one gate's command is killed at once, and the
    other's thread sends its signal only when that gate is done, which is
    when a wait for the first gate to finish would be over."""
    _another_request_to_stop_waits_for_the_gates("two gates")


def test_a_stop_as_the_gates_are_handed_over_waits_for_those_that_were() -> None:
    """The gates are handed to their threads one by one, and that can go
    wrong part of the way through: a thread cannot always be started. The
    gates already handed over are running commands, and the wait for them to
    be killed is the same wait: a run that knew of its gates only once all
    were handed over waited for none of them here."""
    _another_request_to_stop_waits_for_the_gates("as handed over")


def test_a_signal_as_the_gates_are_handed_over_is_acted_on_once_all_have_been() -> None:
    """A gate's thread is started as the gate is handed over, and until that
    returns the run has no record of the thread or of the gate. A signal
    that ended the run there left a run that ended without a wait for that
    thread, with the thread's command running on, or stopped and never
    killed. The signal here comes once the first gate's command has started
    and before the run is told that the gate was handed over. The run has
    to act on it with both gates handed over, and leave with both commands
    killed."""
    if os.name != "posix":
        return
    order: list[str] = []
    handed: list = []
    known: list[int] = []
    real = preflight._kill_tree
    real_threads = preflight.concurrent.futures.ThreadPoolExecutor
    real_stop = preflight.stop_if_asked

    def kill_tree(process) -> None:
        real(process)
        order.append("a command was killed")

    def stop_if_asked() -> None:
        try:
            real_stop()
        except BaseException:
            known.append(len(handed))
            raise

    with tempfile.TemporaryDirectory() as directory:
        never = Path(directory) / "never"
        started = [Path(directory) / "first", Path(directory) / "second"]
        steps = [python_step(path.name, HANG, path, never, PATIENCE) for path in started]

        class Signalled(real_threads):
            """Sends the signal from inside the handing over of its first
            gate, and hands over nothing more until a gate's command has
            started."""

            def submit(self, *args, **kwargs):
                future = super().submit(*args, **kwargs)
                assert wait_for(started[len(handed)]), "a gate's command never started"
                if not handed:
                    signal.raise_signal(signal.SIGTERM)
                handed.append(future)
                return future

        preflight._kill_tree = kill_tree
        preflight.stop_if_asked = stop_if_asked
        # preflight.concurrent is the process-wide module: restore it.
        preflight.concurrent.futures.ThreadPoolExecutor = Signalled
        try:
            # Two at a time, whatever this host or its environment would give.
            with steps_for_test(*steps), gate_jobs_for_test(2), signals_as(signal.SIG_DFL):
                try:
                    invoke()
                except BaseException as raised:  # noqa: BLE001 - kept for the assertion
                    outcome = raised
                else:
                    outcome = None
                finally:
                    order.append("the run ended")
                    preflight.concurrent.futures.wait(handed, timeout=180)
        finally:
            preflight.concurrent.futures.ThreadPoolExecutor = real_threads
            preflight._kill_tree = real
            preflight.stop_if_asked = real_stop
    assert known == [2], known
    assert order == ["a command was killed"] * 2 + ["the run ended"], order
    assert type(outcome) is preflight.Terminated and outcome.signum == signal.SIGTERM, outcome


def test_a_command_is_killed_whatever_becomes_of_killing_what_it_started() -> None:
    """Killing what a command started is the longer way of killing it, with
    more to go wrong. Whatever does, the command itself is killed and waited
    for, as it was when that was all a stop did."""
    error = _Unreadable("what the command started could not be killed")

    def fails(process) -> None:
        raise error

    with tempfile.TemporaryDirectory() as directory:
        started, release = Path(directory) / "started", Path(directory) / "release"
        command = (sys.executable, "-c", HANG, str(started), str(release), PATIENCE)
        stopped = threading.Event()
        outcome: list[object] = []

        def run() -> None:
            try:
                outcome.append(preflight.run_command(command, ROOT, stopped))
            except BaseException as raised:  # noqa: BLE001 - recorded for the assertion
                outcome.append(raised)

        real = preflight._kill_tree
        preflight._kill_tree = fails
        try:
            with started_processes() as processes:
                waiter = threading.Thread(target=run)
                waiter.start()
                try:
                    assert wait_for(started), "the command never started"
                    stopped.set()
                    waiter.join(timeout=30)
                    returned = not waiter.is_alive()
                finally:
                    release.write_text("", encoding="utf-8")
                    waiter.join(timeout=180)
        finally:
            preflight._kill_tree = real
        (process,) = processes
        ended = process.returncode
        process.wait(timeout=180)
    assert returned, "the stop did not end the wait for the command"
    assert outcome == [error], outcome
    assert ended not in (None, 0, GAVE_UP), ended


def test_a_stop_while_a_command_is_being_started_waits_until_it_has_been() -> None:
    """An interrupt that raised wherever the main thread had got to, raised
    while a command was being started, left the command running with
    nothing to say it had been started, so nothing killed it. The run notes
    it, and acts on it at the first turn of the wait for the command, which
    it then kills. The interrupt here comes as the command's start is on
    the point of being returned."""
    if os.name != "posix":
        return
    real = preflight.subprocess.Popen
    made: list[subprocess.Popen] = []

    class Interrupted(real):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            made.append(self)
            signal.raise_signal(signal.SIGINT)

    previous = signal.signal(signal.SIGINT, signal.default_int_handler)
    # preflight.subprocess is the process-wide module: restore it.
    preflight.subprocess.Popen = Interrupted
    try:
        with tempfile.TemporaryDirectory() as directory:
            started, release = Path(directory) / "started", Path(directory) / "release"
            command = (sys.executable, "-c", HANG, str(started), str(release), "30")
            try:
                with signals_as(signal.SIG_DFL), preflight.stopped_by_signals():
                    preflight.run_command(command, ROOT, threading.Event())
            except KeyboardInterrupt:
                interrupted = True
            else:
                interrupted = False
            finally:
                (process,) = made
                ended = process.returncode
                release.write_text("", encoding="utf-8")
                process.wait(timeout=180)
    finally:
        preflight.subprocess.Popen = real
        signal.signal(signal.SIGINT, previous)
    assert interrupted, "the interrupt was dropped"
    # Killed: not left to run on to its end.
    assert ended not in (None, 0, GAVE_UP), ended


def test_a_stop_while_a_command_fails_to_start_is_not_lost() -> None:
    """A stop that comes as a command cannot be started is not lost to the
    failure, which ends the run with nowhere left to look: the run ends by
    the stop, with the failure as its cause. Of two that came, it is the
    first."""
    if os.name != "posix":
        return
    error = OSError("the command could not be started")

    def fails(*_args, **_kwargs):
        signal.raise_signal(signal.SIGINT)
        signal.raise_signal(signal.SIGTERM)
        raise error

    real = preflight.subprocess.Popen
    previous = signal.signal(signal.SIGINT, signal.default_int_handler)
    # preflight.subprocess is the process-wide module: restore it.
    preflight.subprocess.Popen = fails
    outcome = None
    try:
        with signals_as(signal.SIG_DFL), preflight.stopped_by_signals():
            preflight.run_command((sys.executable, "-c", ""), ROOT, threading.Event())
    except BaseException as raised:  # noqa: BLE001 - kept for the assertion
        outcome = raised
    finally:
        preflight.subprocess.Popen = real
        signal.signal(signal.SIGINT, previous)
    assert type(outcome) is KeyboardInterrupt, outcome
    assert outcome.__cause__ is error, outcome.__cause__


def test_a_command_is_started_with_an_ignored_signal_still_ignored() -> None:
    """A run started with a signal ignored, under `nohup` for one, is meant
    to outlive it, and so are its commands: what a signal does is handed on
    to a command only where that is nothing, since a handler is not carried
    into a new program. A run that put its own handler in place of "ignore"
    would start every command with the hangup doing what it does by
    default, which is to end it. It takes over only signals that do what
    they do by default: the interrupt here, and not the hangup."""
    if not hasattr(signal, "SIGHUP"):
        return
    assert threading.current_thread() is threading.main_thread()
    says = "import signal; print(signal.getsignal(signal.SIGHUP) is signal.SIG_IGN)"
    hangup = signal.signal(signal.SIGHUP, signal.SIG_IGN)
    interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
    try:
        with preflight.stopped_by_signals():
            inside = signal.getsignal(signal.SIGHUP), signal.getsignal(signal.SIGINT)
            code, said = preflight.run_command((sys.executable, "-c", says), ROOT, threading.Event())
    finally:
        signal.signal(signal.SIGINT, interrupt)
        signal.signal(signal.SIGHUP, hangup)
    assert inside[0] is signal.SIG_IGN, inside
    # And the run's own handler stands in for the interrupt's.
    assert inside[1] is not signal.default_int_handler, inside
    assert (code, said.strip()) == (0, "True"), (code, said)


COMMAND = 10


class _FakeCommand:
    """What `_kill_tree` asks of a command, and a record of what it was sent.

    `ended` is a command that turns out to have ended when a signal is about
    to be sent to it, which is when that is asked.
    """

    def __init__(self, events: list, ended: bool = False) -> None:
        self.pid = COMMAND
        self.returncode: int | None = None
        self._events = events
        self._ended = ended

    def _send(self, what: object) -> None:
        if self._ended:
            self.returncode = 0
        else:
            self._events.append((what, self.pid))

    def send_signal(self, signum: int) -> None:
        self._send(signum)

    def kill(self) -> None:
        self._send("kill")


@contextlib.contextmanager
def listed_processes(
    events: list, *listings: dict[int, int], during=lambda number: None, born_at_rest=()
):
    """Stand-ins for the process table, for the wait for processes to stop
    and for the signals sent on the strength of the two.

    Each listing is the next of `listings`, and the last of them from then
    on; with none, the processes cannot be listed here. `born_at_rest` are
    processes (number, parent) that are in every listing taken after the
    first wait: started by one that had been sent the signal to stop and
    had not stopped yet. `during` is called wherever the processes are
    looked at: with -1 when it is asked whether they can be listed, and with
    how many listings had been taken before each one. Every listing is added
    to `events` as "listed", every wait as ("rested", the numbers waited
    for), and every signal as (signal, number).
    """
    taken = 0
    rested = False

    def listed_here() -> bool:
        during(-1)
        return bool(listings)

    def parents() -> dict[int, int]:
        nonlocal taken
        during(taken)
        events.append("listed")
        taken += 1
        listing = dict(listings[min(taken, len(listings)) - 1])
        if rested:
            listing.update(born_at_rest)
        return listing

    def rest(pids) -> bool:
        nonlocal rested
        rested = True
        events.append(("rested", frozenset(pids)))
        return True

    real = preflight._listed_here, preflight._parents, preflight._rest, preflight._signal
    preflight._listed_here, preflight._parents, preflight._rest = listed_here, parents, rest
    preflight._signal = lambda pid, signum: events.append((signum, pid))
    try:
        yield
    finally:
        preflight._listed_here, preflight._parents, preflight._rest, preflight._signal = real


def between_listings(events: list) -> list[set]:
    """What was sent before the first listing, between each two, and after
    the last."""
    groups: list[set] = [set()]
    for event in events:
        if event == "listed":
            groups.append(set())
        elif event[0] != "rested":
            groups[-1].add(event)
    return groups


def test_where_processes_cannot_be_listed_a_stop_kills_the_command_alone() -> None:
    """Which is everywhere but Linux, Windows among them, where there is no
    signal to stop a process with either: the command is killed as it always
    was, and nothing else is sent to anything."""
    events: list = []
    with listed_processes(events):
        preflight._kill_tree(_FakeCommand(events))
    assert events == [("kill", COMMAND)], events


def test_a_command_s_processes_are_all_stopped_before_any_is_killed() -> None:
    """Killed as they were listed, a process could start another between the
    listing and its own end, and nothing would find that one: its parent
    would be gone. So the command is stopped before anything is listed, each
    process found is stopped, and none is killed until a listing finds no
    more. Here 13 is in the second listing only: 12 started it before 12 was
    stopped. 20 is someone else's throughout."""
    if not hasattr(signal, "SIGSTOP"):
        return
    stop, kill = signal.SIGSTOP, signal.SIGKILL
    first = {COMMAND: 1, 11: COMMAND, 12: 11, 20: 1}
    events: list = []
    with listed_processes(events, first, {**first, 13: 12}):
        preflight._kill_tree(_FakeCommand(events))
    assert between_listings(events) == [
        {(stop, COMMAND)},
        {(stop, 11), (stop, 12)},
        {(stop, 13)},
        {(kill, 11), (kill, 12), (kill, 13), ("kill", COMMAND)},
    ], events


def test_each_process_is_killed_before_the_one_that_started_it() -> None:
    """A process that ends can leave a process group with no parent outside
    it, and the kernel sets going whatever is stopped in such a group.
    Stopped by this run and not yet killed, a process set going so could
    start another that nothing would find. So everything a process started
    is killed before it is, and the command last of all. Neither the numbers
    here nor the listing are in the order the processes were started in."""
    if not hasattr(signal, "SIGSTOP"):
        return
    started_by = {13: 12, 21: COMMAND, 12: 11, 15: 21, 11: COMMAND}
    events: list = []
    with listed_processes(events, {COMMAND: 1, **started_by, 20: 1}):
        preflight._kill_tree(_FakeCommand(events))
    killed = [
        event[1]
        for event in events
        if isinstance(event, tuple) and event[0] in (signal.SIGKILL, "kill")
    ]
    assert sorted(killed) == sorted([COMMAND, *started_by]), killed
    for pid, parent in started_by.items():
        assert killed.index(pid) < killed.index(parent), (pid, parent, killed)


def test_a_process_started_as_its_parent_was_stopping_is_found() -> None:
    """A process does not stop the moment it is sent the signal, and one it
    was in the middle of starting appears a moment later: after a listing
    that shows nothing new, if that listing is taken at once. So what was
    just sent the signal is waited for to have stopped before the listing
    that is believed. Here 12 is one such, started by 11, and in no listing
    taken before a wait."""
    if not hasattr(signal, "SIGSTOP"):
        return
    stop, kill = signal.SIGSTOP, signal.SIGKILL
    events: list = []
    with listed_processes(events, {COMMAND: 1, 11: COMMAND}, born_at_rest={12: 11}.items()):
        preflight._kill_tree(_FakeCommand(events))
    assert between_listings(events) == [
        {(stop, COMMAND)},
        {(stop, 11)},
        {(stop, 12)},
        {(kill, 11), (kill, 12), ("kill", COMMAND)},
    ], events
    # Each wait comes after that round's stops and before the next listing.
    # The first is for the command too, which is as likely as any to have
    # been starting something. One that has been waited for is not waited
    # for again: seen to have stopped, it stays stopped, and one that could
    # not be stopped would be waited out every round.
    def in_order() -> list:
        return [event for event in events if event == "listed" or event[0] in (stop, "rested")]

    assert in_order() == [
        (stop, COMMAND),
        "listed",
        (stop, 11),
        ("rested", frozenset({COMMAND, 11})),
        "listed",
        (stop, 12),
        ("rested", frozenset({12})),
        "listed",
    ], in_order()
    # The command can be the one: with nothing under it yet in a first
    # listing, which is then no reason to stop looking.
    events = []
    with listed_processes(events, {COMMAND: 1}, born_at_rest={11: COMMAND}.items()):
        preflight._kill_tree(_FakeCommand(events))
    assert between_listings(events) == [
        {(stop, COMMAND)},
        set(),
        {(stop, 11)},
        {(kill, 11), ("kill", COMMAND)},
    ], events
    assert in_order() == [
        (stop, COMMAND),
        "listed",
        ("rested", frozenset({COMMAND})),
        "listed",
        (stop, 11),
        ("rested", frozenset({11})),
        "listed",
    ], in_order()


def test_a_number_that_went_to_another_process_is_let_go() -> None:
    """A process can end, and its number be given to an unrelated one, between
    the listing that showed it and the signal sent on the strength of that.
    So only a process that is still under the command in a listing taken
    after it was stopped is killed. Here 12 is not: it was stopped, is let go
    on, and is sent nothing else, in that round or the one after, which 13
    is there to bring about."""
    if not hasattr(signal, "SIGSTOP"):
        return
    stop, go_on, kill = signal.SIGSTOP, signal.SIGCONT, signal.SIGKILL
    events: list = []
    with listed_processes(
        events,
        {COMMAND: 1, 11: COMMAND, 12: COMMAND},
        {COMMAND: 1, 11: COMMAND, 12: 1, 13: 11},
    ):
        preflight._kill_tree(_FakeCommand(events))
    assert between_listings(events) == [
        {(stop, COMMAND)},
        {(stop, 11), (stop, 12)},
        {(go_on, 12), (stop, 13)},
        {(kill, 11), (kill, 13), ("kill", COMMAND)},
    ], events
    assert [event for event in events if isinstance(event, tuple) and event[1] == 12] == [
        (stop, 12),
        (go_on, 12),
    ], events


def test_nothing_is_looked_for_under_a_command_that_had_ended() -> None:
    """A command that has ended, and been waited for, has nothing under it:
    what it started was passed to another parent as it ended. Its number is
    free to be given to an unrelated process, though, and whatever that one
    started would be found under it."""
    if not hasattr(signal, "SIGSTOP"):
        return
    events: list = []
    with listed_processes(events, {COMMAND: 1, 11: COMMAND}):
        preflight._kill_tree(_FakeCommand(events, ended=True))
    assert events == [], events


def test_listing_a_command_s_processes_gives_up_in_the_end() -> None:
    """A command that starts processes faster than they are stopped would be
    listed for ever. After `TREE_LISTINGS` of them, what has been seen
    stopped is killed, and the one stopped since the last listing, which
    nothing has shown to be the command's still, is let go on."""
    if not hasattr(signal, "SIGSTOP"):
        return
    stop, go_on, kill = signal.SIGSTOP, signal.SIGCONT, signal.SIGKILL
    listings = [{COMMAND: 1, **{pid: COMMAND for pid in range(11, last)}} for last in range(12, 20)]
    events: list = []
    previous = preflight.TREE_LISTINGS
    preflight.TREE_LISTINGS = 3
    try:
        with listed_processes(events, *listings):
            preflight._kill_tree(_FakeCommand(events))
    finally:
        preflight.TREE_LISTINGS = previous
    assert between_listings(events) == [
        {(stop, COMMAND)},
        {(stop, 11)},
        {(stop, 12)},
        {(stop, 13), (go_on, 13), (kill, 11), (kill, 12), ("kill", COMMAND)},
    ], events


def test_listing_a_command_s_processes_gives_up_in_time_too() -> None:
    """A hundred listings are soon over, unless each waits out a process
    that does not stop, or the machine has processes enough to make a
    listing slow: fifty seconds and more, of a stop that signals are kept
    off for thirty. So the search has `TREE_SECONDS` as well. Each listing
    here takes two fifths of that, on the test's own clock. The third is
    the last, and what it shows for the first time is let go without having
    been stopped: there is no time left for a listing to confirm it."""
    if not hasattr(signal, "SIGSTOP"):
        return
    stop, go_on, kill = signal.SIGSTOP, signal.SIGCONT, signal.SIGKILL
    listings = [{COMMAND: 1, **{pid: COMMAND for pid in range(11, last)}} for last in range(12, 20)]
    events: list = []
    now = [1000.0]

    def during(number: int) -> None:
        if number >= 0:
            now[0] += preflight.TREE_SECONDS * 0.4

    with clock_for_test(now), listed_processes(events, *listings, during=during):
        preflight._kill_tree(_FakeCommand(events))
    assert between_listings(events) == [
        {(stop, COMMAND)},
        {(stop, 11)},
        {(stop, 12)},
        {(go_on, 13), (kill, 11), (kill, 12), ("kill", COMMAND)},
    ], events


def test_the_limits_on_a_stop_change_with_the_guide() -> None:
    """`docs/dev/agents/verification.md` tells whoever stops a run what a
    stop gives up on and when, in numbers, and those are constants here. One
    changed alone leaves the guide saying what is no longer so, so a change
    to one fails here until the figures below are changed with it, and the
    failure names the guide. (The guide itself is not read. A test that read
    it would fail on a change to the guide alone, and CI does not run this
    file for a change that is only Markdown.)"""
    limits = {
        name: getattr(preflight, name)
        for name in ("STOP_POLL_SECONDS", "TREE_LISTINGS", "TREE_SECONDS")
    }
    assert limits == {
        "STOP_POLL_SECONDS": 0.1,
        "TREE_LISTINGS": 100,
        "TREE_SECONDS": 10.0,
    }, f"docs/dev/agents/verification.md gives these figures, and changes with them: {limits}"


def test_a_signal_to_a_process_that_has_gone_is_not_an_error() -> None:
    """A process can end between the listing that showed it and the signal
    sent to it, and its number can by then be another user's process. Either
    is the end of what there was to do to it, and must not end the killing
    of the rest. Any other error is one."""
    sent: list[tuple[int, int]] = []
    refused = OSError(errno.EINVAL, "no such signal")
    errors = {1: ProcessLookupError(), 2: PermissionError(), 3: refused}

    def kill(pid: int, signum: int) -> None:
        sent.append((pid, signum))
        if pid in errors:
            raise errors[pid]

    real = os.kill
    # preflight.os is the process-wide module: restore it.
    preflight.os.kill = kill
    try:
        for pid in (0, 1, 2):
            assert preflight._signal(pid, signal.SIGTERM) is None
        try:
            preflight._signal(3, signal.SIGTERM)
        except OSError as error:
            assert error is refused, error
        else:
            raise AssertionError("an error that is not a missing process was passed over")
    finally:
        preflight.os.kill = real
    assert sent == [(pid, signal.SIGTERM) for pid in (0, 1, 2, 3)], sent


class _Broke(BaseException):
    """A signal's handler ran, and raised."""


def test_a_second_signal_does_not_break_into_the_killing() -> None:
    """Python runs a signal's handler in the main thread, which is where a
    toolchain step's command is killed. A signal that raised there half-way
    would cut the listing short, and could leave processes stopped and not
    killed, for good. One of each that stops a run comes wherever the
    processes are looked at here, from the first look on, and every process
    is killed all the same. The run then acts on the first of them, once."""
    if not hasattr(signal, "SIGSTOP"):
        return
    kill = signal.SIGKILL
    signals = (signal.SIGINT, *preflight.STOP_SIGNALS)
    # Not in the order they are taken over in.
    signals = (*signals[-1:], *signals[:-1])
    events: list = []
    outcome = None
    interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
    try:
        with signals_as(signal.SIG_DFL), preflight.stopped_by_signals():
            with listed_processes(
                events,
                {COMMAND: 1, 11: COMMAND},
                {COMMAND: 1, 11: COMMAND, 12: 11},
                during=lambda number: [signal.raise_signal(signum) for signum in signals],
            ):
                preflight._kill_tree(_FakeCommand(events))
                sent = list(events)
            try:
                preflight.stop_if_asked()
            except BaseException as raised:  # noqa: BLE001 - kept for the assertion
                outcome = raised
            # Once: the others were noted, and the run has acted.
            preflight.stop_if_asked()
    finally:
        signal.signal(signal.SIGINT, interrupt)
    assert between_listings(sent)[-1] == {(kill, 11), (kill, 12), ("kill", COMMAND)}, sent
    assert sent.count("listed") == 3, sent
    assert type(outcome) is preflight.Terminated and outcome.signum == signals[0], outcome


def test_a_signal_is_acted_on_between_the_turns_of_a_wait_and_not_in_one() -> None:
    """The main thread waits in turns: for the gates, and for the output and
    the end of a command it runs itself. Python's own waiting takes locks
    and gives them back in several steps, and a handler that raised between
    two of them ended a run with "RuntimeError: release unlocked lock", or
    left a lock held that a gate thread then waited on for good. The signal
    here comes in the middle of each of those in turn, and of the start of
    the thread that reads a command's output: it has to be acted on only
    once that is over, and then at once."""
    if os.name != "posix":
        return
    order: list[str] = []
    real_stop = preflight.stop_if_asked

    def stop_if_asked() -> None:
        try:
            real_stop()
        except BaseException:
            order.append("the signal was acted on")
            raise

    def signalled(what):
        """`what`, sent the signal as its first call begins."""

        def during(*arguments, **named):
            if not order:
                signal.raise_signal(signal.SIGTERM)
                order.append("what it came in went on")
            return what(*arguments, **named)

        return during

    class Waited(subprocess.Popen):
        """A command sent the signal in its first turn of a wait for it to end."""

        def wait(self, timeout=None):
            return (super().wait if timeout is None else signalled(super().wait))(timeout)

    # Each wait ends by itself after this long, so that a signal which is
    # never acted on fails this test and does not hang it.
    limit = 30
    sleeps = (sys.executable, "-c", f"import time; time.sleep({limit})")
    closes = (sys.executable, "-c", f"import os, time; os.close(1); os.close(2); time.sleep({limit})")

    def gates_wait() -> None:
        gate = preflight.concurrent.futures.Future()
        gives_up = threading.Timer(limit, gate.set_result, [("", "")])
        gives_up.start()
        try:
            preflight._finished([gate])
        finally:
            gives_up.cancel()

    def command(argv):
        return lambda: preflight.run_command(argv, ROOT, threading.Event())

    real_wait, real_output = preflight.concurrent.futures.wait, preflight._output
    seen = {}
    preflight.stop_if_asked = stop_if_asked
    try:
        for where, patched, run in (
            ("a turn of the wait for the gates", ("wait", signalled(real_wait)), gates_wait),
            ("a turn of the wait for a command's output", ("wait", signalled(real_wait)), command(sleeps)),
            ("a turn of the wait for a command to end", ("Popen", Waited), command(closes)),
            ("the start of the thread that reads a command's output", ("_output", signalled(real_output)), command(sleeps)),
        ):
            del order[:]
            # preflight.concurrent and preflight.subprocess are the
            # process-wide modules: restore them.
            owner = {"wait": preflight.concurrent.futures, "Popen": preflight.subprocess, "_output": preflight}[patched[0]]
            real = getattr(owner, patched[0])
            setattr(owner, patched[0], patched[1])
            started = time.monotonic()
            try:
                with signals_as(signal.SIG_DFL), preflight.stopped_by_signals():
                    try:
                        run()
                    except preflight.Terminated as raised:
                        outcome = raised.signum
                    else:
                        outcome = None
            finally:
                setattr(owner, patched[0], real)
            seen[where] = (list(order), outcome, time.monotonic() - started < limit / 2)
    finally:
        preflight.stop_if_asked = real_stop
    expected = (["what it came in went on", "the signal was acted on"], signal.SIGTERM, True)
    assert seen == dict.fromkeys(seen, expected), seen


@contextlib.contextmanager
def signals_as(handler):
    """The test's own process with each stop signal handled as given, then as
    it was. SIGTERM and SIGHUP whatever preflight takes for stop signals: a
    test that sends itself one has to get as far as saying what went wrong,
    and not be ended by it."""
    named = (getattr(signal, name) for name in ("SIGTERM", "SIGHUP") if hasattr(signal, name))
    signals = dict.fromkeys((*preflight.STOP_SIGNALS, *named))
    previous = {signum: signal.signal(signum, handler) for signum in signals}
    try:
        yield
    finally:
        for signum, was in previous.items():
            signal.signal(signum, was)


@contextlib.contextmanager
def clock_for_test(now: list[float], sleep=None):
    """preflight's clock read from `now`, so that a test says what time it
    is, and with `sleep` what a sleep does."""
    real = preflight.time
    preflight.time = types.SimpleNamespace(monotonic=lambda: now[0], sleep=sleep or real.sleep)
    try:
        yield
    finally:
        preflight.time = real


def test_a_signal_stops_a_run_once() -> None:
    """The handler only notes a signal: it never raises, wherever it runs.
    The run acts on the first that asked it to stop, once, and in the main
    thread only; those that come after are noted and nothing more.
    Afterwards each signal does again what it did. A handler is called as a
    signal would call it, so that nothing here waits on a signal."""
    assert signal.SIGTERM in preflight.STOP_SIGNALS
    asked = (signal.SIGINT, *preflight.STOP_SIGNALS)
    as_they_were = [signal.default_int_handler, *[signal.SIG_DFL] * len(preflight.STOP_SIGNALS)]

    def sent(signum: int) -> BaseException | None:
        try:
            signal.getsignal(signum)(signum, None)
        except BaseException as stop:  # noqa: BLE001 - returned for the assertion
            return stop
        return None

    def acted() -> BaseException | None:
        try:
            preflight.stop_if_asked()
        except BaseException as stop:  # noqa: BLE001 - returned for the assertion
            return stop
        return None

    interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
    try:
        with signals_as(signal.SIG_DFL):
            for first in asked:
                with preflight.stopped_by_signals():
                    handlers = [signal.getsignal(signum) for signum in asked]
                    assert all(map(callable, handlers)), handlers
                    assert signal.default_int_handler not in handlers
                    assert acted() is None
                    assert sent(first) is None
                    # Not acted on in any thread but the main one.
                    elsewhere: list = []
                    other = threading.Thread(target=lambda: elsewhere.append(acted()))
                    other.start()
                    other.join()
                    assert elsewhere == [None], elsewhere
                    stop = acted()
                    if first == signal.SIGINT:
                        assert type(stop) is KeyboardInterrupt, stop
                    else:
                        assert type(stop) is preflight.Terminated, stop
                        assert stop.signum == first, stop.signum
                    noted = [sent(signum) for signum in asked]
                    assert noted == [None] * len(asked), (first, noted)
                    assert acted() is None
                after = [signal.getsignal(signum) for signum in asked]
                assert after == as_they_were, after
    finally:
        signal.signal(signal.SIGINT, interrupt)


def test_a_signal_noted_and_not_yet_acted_on_is_raised_as_the_run_ends() -> None:
    """A signal that comes after the run last looked, as its last line is
    printed, is not lost: the run still ends by it, once the handlers have
    been put back. So too when the run is ending by an error of its own,
    which the stop carries as its cause."""
    if not hasattr(signal, "SIGTERM"):
        return
    interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
    try:
        with signals_as(signal.SIG_DFL):
            handlers = None
            try:
                with preflight.stopped_by_signals():
                    signal.raise_signal(signal.SIGTERM)
                    handlers = "the block went on"
            except preflight.Terminated as stop:
                outcome = stop.signum
                put_back = signal.getsignal(signal.SIGTERM)
            else:
                outcome = put_back = None
            error = ValueError("the run's own")
            try:
                with preflight.stopped_by_signals():
                    signal.raise_signal(signal.SIGTERM)
                    raise error
            except BaseException as raised:  # noqa: BLE001 - kept for the assertion
                instead = raised
    finally:
        signal.signal(signal.SIGINT, interrupt)
    assert handlers == "the block went on", handlers
    assert outcome == signal.SIGTERM, outcome
    assert put_back is signal.SIG_DFL, put_back
    assert type(instead) is preflight.Terminated, instead
    assert instead.__cause__ is error, instead.__cause__
    # A block already ending by a stop raises no second one, whatever raised
    # the first.
    for own in (KeyboardInterrupt(), preflight.Terminated(signal.SIGTERM)):
        interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
        try:
            with signals_as(signal.SIG_DFL):
                try:
                    with preflight.stopped_by_signals():
                        signal.raise_signal(signal.SIGTERM)
                        raise own
                except BaseException as raised:  # noqa: BLE001 - kept for the assertion
                    ended = raised
        finally:
            signal.signal(signal.SIGINT, interrupt)
        assert ended is own, (own, ended)


def test_a_block_inside_another_leaves_the_signals_to_it() -> None:
    """The outer block's handler is the one set, so the inner one takes over
    no signal. Had it put a record of its own in the outer's place, nothing
    would ever be noted in it, and a stop in the inner block would wait for
    the outer one to end."""
    if not hasattr(signal, "SIGTERM"):
        return
    inside = after = None
    with signals_as(signal.SIG_DFL):
        try:
            with preflight.stopped_by_signals(), preflight.stopped_by_signals():
                signal.raise_signal(signal.SIGTERM)
                try:
                    preflight.stop_if_asked()
                except preflight.Terminated as stop:
                    inside = stop.signum
        except preflight.Terminated as stop:
            after = stop.signum
        put_back = signal.getsignal(signal.SIGTERM)
    assert inside == signal.SIGTERM, (inside, after)
    assert after is None, after
    assert put_back is signal.SIG_DFL, put_back


def test_an_interrupt_as_the_handlers_are_set_or_put_back_leaves_none_behind() -> None:
    """An interrupt that comes before the run's handler for it is set, or
    once Python's own is back, raises where it comes. Either way the run's
    handlers are all put back, and its record cleared: left set, it would
    make every later run take itself for one nested in this one, and set no
    handler at all."""
    if not hasattr(signal, "SIGTERM"):
        return
    real = preflight.signal.signal
    left: list[tuple[object, object]] = []
    interrupt = real(signal.SIGINT, signal.default_int_handler)
    try:
        for when in ("set", "set later", "put back"):
            def interrupted(signum, handler, when=when):
                # As Python's own handler would, on an interrupt that comes
                # just before the run's is set, or just after it is back; or
                # as a caller's own would, as a later signal's is being set.
                ours = handler is signal.default_int_handler
                if signum == signal.SIGINT and when == "set" and not ours:
                    raise KeyboardInterrupt
                if signum == preflight.STOP_SIGNALS[-1] and when == "set later" and callable(handler):
                    raise KeyboardInterrupt
                previous = real(signum, handler)
                if signum == signal.SIGINT and when == "put back" and ours:
                    raise KeyboardInterrupt
                return previous

            with signals_as(signal.SIG_DFL):
                # preflight.signal is the process-wide module: restore it.
                preflight.signal.signal = interrupted
                try:
                    with preflight.stopped_by_signals():
                        pass
                except KeyboardInterrupt:
                    pass
                finally:
                    preflight.signal.signal = real
                left.append((preflight._ASKED, signal.getsignal(signal.SIGTERM)))
                preflight._ASKED = None
    finally:
        real(signal.SIGINT, interrupt)
    assert left == [(None, signal.SIG_DFL)] * 3, left


def test_a_command_is_not_started_once_a_stop_has_been_noted() -> None:
    """A Dart step's commands run one after another in the main thread. A
    stop noted as one ends, after the run last looked, is acted on before the
    next is started, not once it is under way."""
    if not hasattr(signal, "SIGTERM"):
        return
    real = preflight.subprocess.Popen
    made: list[subprocess.Popen] = []

    class Recorded(real):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            made.append(self)

    outcome = None
    # preflight.subprocess is the process-wide module: restore it.
    preflight.subprocess.Popen = Recorded
    try:
        with signals_as(signal.SIG_DFL), preflight.stopped_by_signals():
            signal.raise_signal(signal.SIGTERM)
            preflight.run_command(NOOP, ROOT, threading.Event())
    except preflight.Terminated as stop:
        outcome = stop.signum
    finally:
        preflight.subprocess.Popen = real
        for process in made:
            process.wait(timeout=180)
    assert not made, "a command was started after a stop was noted"
    assert outcome == signal.SIGTERM, outcome


def test_a_signal_between_steps_is_acted_on_before_the_next_step_is_reported() -> None:
    """A signal that comes as one step's line is printed stops the run there,
    though the next step's gate has finished: the run looks as each step
    ends, and the next line is not printed. (The waits here are made whole,
    so that only that look can act on it.)"""
    if not hasattr(signal, "SIGTERM"):
        return
    lines: list[str] = []
    real_finished = preflight._finished

    def finished(futures) -> None:
        preflight.concurrent.futures.wait(list(futures))

    def reporting(*args, **_kwargs) -> None:
        lines.append(" ".join(str(arg) for arg in args))
        if lines[-1].startswith("ok   first"):
            signal.raise_signal(signal.SIGTERM)

    first = preflight.Step("first", "test first", (NOOP,))
    second = preflight.Step("second", "test second", (NOOP,))
    preflight._finished = finished
    preflight.print = reporting
    outcome = None
    try:
        with steps_for_test(first, second), signals_as(signal.SIG_DFL):
            invoke()
    except preflight.Terminated as stop:
        outcome = stop.signum
    finally:
        preflight._finished = real_finished
        del preflight.print
    assert outcome == signal.SIGTERM, (outcome, lines)
    assert [line.split()[:2] for line in lines if line.startswith("ok")] == [["ok", "first"]], lines


def test_a_stop_that_ends_the_steps_command_too_is_not_reported_as_its_failure() -> None:
    """A signal sent to the whole process group, as a terminal's Ctrl-C is,
    kills the step's command as well as reaching the run, and the step ends
    by it as a failure, with no wait left to time out and look. The run acts
    on the signal before it reports the step: a FAIL line here would be a
    failure that was only the stop. Both for a gate and for a step run in the
    main thread."""
    if not hasattr(signal, "SIGTERM"):
        return
    real_run_step, real_finished = preflight.run_step, preflight._finished
    waiting = threading.Event()

    def finished(futures) -> None:
        waiting.set()
        real_finished(futures)

    def killed(_step, _stopped):
        # A gate's ends while the run waits for it, not before.
        if threading.current_thread() is not threading.main_thread():
            assert waiting.wait(60), "the run never waited for the gate"
        signal.raise_signal(signal.SIGTERM)
        return "fail", "ended by the signal"

    for fast in (True, False):
        step = preflight.Step("killed", "test killed", (NOOP,), fast=fast)
        preflight.run_step, preflight._finished = killed, finished
        waiting.clear()
        outcome = None
        try:
            with steps_for_test(step), signals_as(signal.SIG_DFL):
                captured = io.StringIO()
                with contextlib.redirect_stdout(captured):
                    try:
                        preflight.main(["--no-lock"])
                    except preflight.Terminated as stop:
                        outcome = stop.signum
                output = captured.getvalue()
        finally:
            preflight.run_step, preflight._finished = real_run_step, real_finished
        assert outcome == signal.SIGTERM, (fast, outcome, output)
        assert "FAIL" not in output, (fast, output)


def test_a_signal_between_steps_is_acted_on_before_the_toolchain_lock_is_taken() -> None:
    """A signal that comes as a gate's line is printed, with a Dart step
    next, stops the run before it takes the toolchain lock: a stopped run
    that took it, or queued for it, would hold up another run for nothing.
    (The waits here are made whole, so that only the look between steps can
    act on it.)"""
    if not hasattr(signal, "SIGTERM"):
        return
    lines: list[str] = []
    tries: list[object] = []
    real_finished, real_lock = preflight._finished, preflight._lock_exclusive

    def finished(futures) -> None:
        preflight.concurrent.futures.wait(list(futures))

    def locking(handle) -> None:
        tries.append(handle)
        real_lock(handle)

    def reporting(*args, **_kwargs) -> None:
        lines.append(" ".join(str(arg) for arg in args))
        if lines[-1].startswith("ok   gate"):
            signal.raise_signal(signal.SIGTERM)

    gate = preflight.Step("gate", "test gate", (NOOP,))
    dart = preflight.Step("dart", "test dart", (NOOP,), fast=False)
    preflight._finished, preflight._lock_exclusive = finished, locking
    preflight.print = reporting
    outcome = None
    try:
        with private_lock_path(), steps_for_test(gate, dart), signals_as(signal.SIG_DFL):
            invoke()
    except preflight.Terminated as stop:
        outcome = stop.signum
    finally:
        preflight._finished, preflight._lock_exclusive = real_finished, real_lock
        del preflight.print
    assert outcome == signal.SIGTERM, (outcome, lines)
    assert tries == [], (tries, lines)


def test_a_stop_while_waiting_for_the_toolchain_lock_is_acted_on() -> None:
    """Another run can hold the toolchain lock for as long as its Dart steps
    take. A run waiting for it acts on a stop as soon as it would anywhere
    else, and does not take the lock first."""
    if not hasattr(signal, "SIGTERM"):
        return
    tries: list[float] = []
    real_lock, real_poll, real_path = preflight._lock_exclusive, preflight.LOCK_POLL_SECONDS, preflight.TOOLCHAIN_LOCK
    begun = time.monotonic()

    def held_elsewhere(_handle) -> None:
        tries.append(time.monotonic())
        if len(tries) == 1:
            # Comes once the lock has been found held, as the wait begins.
            signal.raise_signal(signal.SIGTERM)
        # Given up on after a while, so that a wait that never acts on the
        # stop fails here and does not hang.
        if time.monotonic() - begun < 20:
            raise OSError("held by another run")

    with tempfile.TemporaryDirectory() as directory:
        preflight._lock_exclusive = held_elsewhere
        preflight.LOCK_POLL_SECONDS = 5.0
        preflight.TOOLCHAIN_LOCK = Path(directory) / "lock"
        interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
        try:
            with signals_as(signal.SIG_DFL), preflight.stopped_by_signals(), contextlib.redirect_stdout(io.StringIO()):
                try:
                    with preflight.toolchain_lock():
                        outcome = "the lock was taken"
                except preflight.Terminated as stop:
                    outcome = stop.signum
        finally:
            signal.signal(signal.SIGINT, interrupt)
            preflight._lock_exclusive, preflight.LOCK_POLL_SECONDS, preflight.TOOLCHAIN_LOCK = real_lock, real_poll, real_path
    assert outcome == signal.SIGTERM, outcome
    # Acted on between the turns of the wait, not once the lock was tried
    # again.
    assert len(tries) == 1, tries


def test_two_signals_at_once_raise_one_exception() -> None:
    """Two signals that are both waiting when the main thread next looks have
    their handlers run one straight after the other. A second handler that
    raised would do so inside whatever was cleaning up after the first.
    Both are sent to this thread while it holds them off, and let in
    together: neither raises there, and the run acts on one."""
    if not hasattr(signal, "pthread_sigmask"):
        return
    both = (signal.SIGINT, signal.SIGTERM)
    raised: list[BaseException] = []
    interrupt = signal.signal(signal.SIGINT, signal.default_int_handler)
    try:
        with signals_as(signal.SIG_DFL), preflight.stopped_by_signals():
            signal.pthread_sigmask(signal.SIG_BLOCK, both)
            try:
                for signum in both:
                    signal.pthread_kill(threading.get_ident(), signum)
            finally:
                signal.pthread_sigmask(signal.SIG_UNBLOCK, both)
            try:
                preflight.stop_if_asked()
            except (KeyboardInterrupt, preflight.Terminated) as stop:
                raised.append(stop)
                while raised[-1].__context__ is not None:
                    raised.append(raised[-1].__context__)
    finally:
        signal.signal(signal.SIGINT, interrupt)
    assert len(raised) == 1, raised


def test_a_signal_that_was_ignored_stays_ignored() -> None:
    """A process started with a signal ignored was meant to be left running,
    and a handler someone else set is theirs: neither is replaced."""

    def theirs(signum: int, _frame: object) -> None:
        raise _Broke(signum)

    for handler in (signal.SIG_IGN, theirs):
        with signals_as(handler), preflight.stopped_by_signals():
            now = [signal.getsignal(signum) for signum in preflight.STOP_SIGNALS]
            assert now == [handler] * len(now), now


def test_a_run_outside_the_main_thread_takes_no_signal() -> None:
    """Python has signal handlers set, and runs them, in the main thread
    only. A run started from another has to go without, not fail."""
    outcome: list[object] = []

    def run() -> None:
        try:
            outcome.append(invoke())
        except BaseException as error:  # noqa: BLE001 - recorded for the assertion
            outcome.append(error)

    with steps_for_test(RUNNABLE_FAST_STEP), signals_as(signal.SIG_DFL):
        thread = threading.Thread(target=run)
        thread.start()
        thread.join()
    (result,) = outcome
    assert isinstance(result, tuple) and result[0] == 0, result


def test_a_stop_while_a_module_is_looked_for_is_not_a_missing_module() -> None:
    """A step that needs a module is skipped where the module cannot be
    imported, whatever importing it raised. A stop raised in the middle of
    that import, by a handler of a caller's own (the run's own only notes
    it), is not the module's doing: taken for it, the run would skip
    the step and go on, and never stop."""
    step = preflight.Step("needs", "test needs", (NOOP,), needs_import="preflight_test_module")
    real = preflight.importlib.import_module

    def stopped(name: str):
        raise preflight.Terminated(signal.SIGTERM)

    # preflight.importlib is the process-wide module: restore it.
    preflight.importlib.import_module = stopped
    try:
        preflight._unavailable(step)
    except preflight.Terminated:
        pass
    else:
        raise AssertionError("a stop was taken for a module that is not installed")
    finally:
        preflight.importlib.import_module = real
    # Nor is it an error of a step's own, to anything that catches those.
    assert not issubclass(preflight.Terminated, Exception)


# A run of its own with one step, as the script runs it: it loads the
# preflight named first and gives it the command (the fourth argument on) as
# its only step, a Python gate if the second argument is "gate". The signal
# named third does in it what it does by default, whatever the test's own
# process was started with: one that is ignored is not this run's to take.
SIGNALLED_RUN = (
    "import importlib.util, signal, sys\n"
    "spec = importlib.util.spec_from_file_location('preflight_in_a_run', sys.argv[1])\n"
    "preflight = importlib.util.module_from_spec(spec)\n"
    "sys.modules[spec.name] = preflight\n"
    "spec.loader.exec_module(preflight)\n"
    "kind, name = sys.argv[2:4]\n"
    "step = preflight.Step('hangs', 'test hangs', (tuple(sys.argv[4:]),), fast=kind == 'gate')\n"
    "preflight.STEPS = (step,)\n"
    "signal.signal(getattr(signal, name), signal.SIG_DFL)\n"
    "sys.argv[1:] = ['--all', '--no-lock']\n"
    "preflight.script()\n"
)


def _signal_stops_the_run(name: str, step_is_fast: bool) -> None:
    if os.name != "posix":
        return
    signum = getattr(signal, name)
    with tempfile.TemporaryDirectory() as directory:
        command, files = chain(directory, more=1)
        said = Path(directory) / "said"
        with said.open("w", encoding="utf-8") as output:
            run = subprocess.Popen(
                (
                    sys.executable, "-c", SIGNALLED_RUN,
                    str(SCRIPT), "gate" if step_is_fast else "toolchain", name, *command,
                ),
                cwd=ROOT,
                stdout=output,
                stderr=subprocess.STDOUT,
            )
        numbers: list[int] = []
        try:
            began = all(wait_for(file) for file in files)
            if began:
                numbers = numbers_in(files)
                # To the run alone: not to its command, nor what that started.
                run.send_signal(signum)
            try:
                run.wait(timeout=30 if began else 0)
            except subprocess.TimeoutExpired:
                pass
            ended = run.returncode is not None
            # The command, and where they can be listed, what it started.
            its = numbers if preflight._listed_here() else numbers[:1]
            stopped = ended and wait_until(lambda: all(map(_ended, its)), 30)
        finally:
            (Path(directory) / "release").write_text("", encoding="utf-8")
            run.wait(timeout=180)
            left = not wait_until(lambda: all(map(_ended, numbers)), 180)
        text = said.read_text(encoding="utf-8")
        assert began, f"the command never started: {text}"
        assert not left, "the test left a process behind"
        assert ended, f"the run went on after {name}: {text}"
        assert stopped, f"the run ended and left its command running: {text}"
        # As the signal ends a process that does not handle it, and with
        # nothing said that the run's own lines do not say.
        assert run.returncode == -signum, (run.returncode, text)
        assert "Traceback" not in text, text


def test_sigterm_stops_a_python_gate() -> None:
    """SIGTERM is what `kill` sends, and `timeout --foreground`, and it goes
    to the run alone. It ended the run where it stood, and the commands the
    run had started ran on. Now the run stops them, as for an interrupt, and
    then ends by the signal all the same. The run here is an interpreter of
    its own, and its command has started a process of its own."""
    _signal_stops_the_run("SIGTERM", step_is_fast=True)


def test_sigterm_stops_a_toolchain_step() -> None:
    _signal_stops_the_run("SIGTERM", step_is_fast=False)


def test_sighup_stops_a_run_too() -> None:
    """What a terminal sends as it closes, and it ended the run where it
    stood in the same way."""
    _signal_stops_the_run("SIGHUP", step_is_fast=True)


def test_the_script_ends_through_the_entry_that_ends_by_the_signal() -> None:
    """The runs above call `script` as the file does when it is run. This is
    that it does: `main` called there instead would end a stopped run with a
    traceback and exit 1."""
    text = SCRIPT.read_text(encoding="utf-8")
    assert text.endswith('\n\nif __name__ == "__main__":\n    script()\n'), text[-80:]


# `script`, with a `main` that does nothing but end as one stopped by SIGTERM
# does. Beforehand, as the second argument says: "handled" has a handler set
# for the signal, and "held" has it do nothing to this process.
STOPPED_SCRIPT = (
    "import importlib.util, os, signal, sys\n"
    "spec = importlib.util.spec_from_file_location('preflight_in_a_run', sys.argv[1])\n"
    "preflight = importlib.util.module_from_spec(spec)\n"
    "sys.modules[spec.name] = preflight\n"
    "spec.loader.exec_module(preflight)\n"
    "def main():\n"
    "    if sys.argv[2] == 'interrupted':\n"
    "        raise KeyboardInterrupt\n"
    "    if sys.argv[2] == 'unheard':\n"
    "        class Gone:\n"
    "            def write(self, _text):\n"
    "                raise OSError(5, 'the terminal has gone')\n"
    "            def flush(self):\n"
    "                raise OSError(5, 'the terminal has gone')\n"
    "        sys.stderr = Gone()\n"
    "    if sys.argv[2] in ('after an error', 'unheard'):\n"
    "        with preflight.stopped_by_signals():\n"
    "            signal.raise_signal(signal.SIGTERM)\n"
    "            raise ValueError('the run is ending by its own')\n"
    "    if sys.argv[2] == 'in a turn':\n"
    "        try:\n"
    "            raise preflight.subprocess.TimeoutExpired('a turn', 0.1)\n"
    "        except preflight.subprocess.TimeoutExpired:\n"
    "            raise preflight.Terminated(signal.SIGTERM)\n"
    "    if sys.argv[2] == 'handled':\n"
    "        signal.signal(signal.SIGTERM, lambda signum, frame: None)\n"
    "    else:\n"
    "        os.kill = lambda pid, signum: None\n"
    "    raise preflight.Terminated(signal.SIGTERM)\n"
    "preflight.main = main\n"
    "preflight.script()\n"
    "sys.exit(3)\n"
)


def test_a_stopped_script_ends_by_the_signal_or_as_a_shell_would_say_it_had() -> None:
    """A run stopped by a signal ends the way the signal ends a process, so
    that whoever waits for it is told what they were before a run stopped
    its commands first: whatever was set for the signal in the meantime. And
    where the signal does nothing to this process, as it does nothing to the
    first process of a container, the run still ends, with the status a
    shell gives a command the signal ended. An interrupt is left to Python,
    which ends the process by it as it always did, having said where it was.
    A stop that came as the run was ending by an error of its own says that
    error first, once, and still ends by the signal where it cannot be said;
    a stop raised in a wait's turn says nothing."""
    if os.name != "posix":
        return
    ended = {}
    for how in ("handled", "held", "interrupted", "after an error", "unheard", "in a turn"):
        run = subprocess.run(
            (sys.executable, "-c", STOPPED_SCRIPT, str(SCRIPT), how),
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=180,
        )
        said = run.stdout + run.stderr
        if how == "interrupted":
            assert run.stdout == "" and said.rstrip().endswith("KeyboardInterrupt"), said
        elif how == "after an error":
            assert run.stdout == "" and said.rstrip().endswith(
                "ValueError: the run is ending by its own"
            ), said
            assert said.count("ValueError: the run is ending by its own") == 1, said
        else:
            assert said == "", (how, said)
        ended[how] = run.returncode
    assert ended == {
        "handled": -signal.SIGTERM,
        "held": 128 + signal.SIGTERM,
        "interrupted": -signal.SIGINT,
        "after an error": -signal.SIGTERM,
        "unheard": -signal.SIGTERM,
        "in a turn": -signal.SIGTERM,
    }, ended


def test_workflow_app_tests_pass_explicit_jobs() -> None:
    """The app suite's CI run goes through the coverage wrapper, so the generic
    `flutter test` concurrency guard below no longer sees it; pin the wrapper's `-j`."""
    commands = run_commands_text()
    assert re.search(r"run_app_tests_with_coverage\.py\s+-j\s*\d+", commands), (
        "the app test step must pass -j to tools/ci/run_app_tests_with_coverage.py"
    )


def test_toolchain_lock_excludes_a_second_holder() -> None:
    with private_lock_path() as path:
        with preflight.toolchain_lock():
            with open(path, "a+", encoding="utf-8") as rival:
                try:
                    preflight._lock_exclusive(rival)
                except OSError:
                    pass
                else:
                    preflight._unlock(rival)
                    raise AssertionError("a second preflight took the held lock")


def test_toolchain_lock_is_released_after_the_run() -> None:
    with private_lock_path() as path:
        with steps_for_test(RUNNABLE_SLOW_STEP):
            assert invoke()[0] == 0
        with open(path, "a+", encoding="utf-8") as after:
            preflight._lock_exclusive(after)
            preflight._unlock(after)


def test_toolchain_step_queues_behind_a_held_lock() -> None:
    with private_lock_path() as path:
        handle = open(path, "a+", encoding="utf-8")
        preflight._lock_exclusive(handle)
        released = threading.Event()

        def release() -> None:
            time.sleep(0.2)
            released.set()
            preflight._unlock(handle)
            handle.close()

        waiter = threading.Thread(target=release)
        waiter.start()
        try:
            with steps_for_test(RUNNABLE_SLOW_STEP):
                code, output = invoke()
        finally:
            waiter.join()
        assert code == 0
        assert released.is_set(), "the run started before the lock was released"
        assert "wait toolchain" in output


def test_fast_run_does_not_wait_for_the_toolchain_lock() -> None:
    """The Python gates cost megabytes; queueing them behind a Dart run is pure
    latency, and `--fast` exists to be the cheap answer."""
    with private_lock_path():
        with preflight.toolchain_lock():
            with steps_for_test(RUNNABLE_FAST_STEP, SLOW_STEP):
                code, output = invoke("--fast")
        assert code == 0
        assert "wait toolchain" not in output


def test_no_lock_runs_a_toolchain_step_while_the_lock_is_held() -> None:
    with private_lock_path():
        with preflight.toolchain_lock():
            with steps_for_test(RUNNABLE_SLOW_STEP):
                code, output = invoke("--no-lock")
        assert code == 0
        assert "wait toolchain" not in output
        assert "ok   slow" in output


def test_scopes_follow_ci_routing_narrowed_to_a_suites_own_inputs() -> None:
    V, C, A, S = preflight.VALIDATE, preflight.CORE, preflight.APP, preflight.SERVER
    R = preflight.RUBRIC
    cases = {
        "a rubric library change runs the rubric suite and leaves the app's to CI": (
            (b"packages/compendium_rubric/lib/src/engine/compiler.dart",), {V, R}, {A}),
        "a rubric test change runs the rubric suite only": (
            (b"packages/compendium_rubric/test/io/verification_test.dart",), {V, R}, set()),
        "rubric and app together run both, and leave nothing to CI": (
            (b"packages/compendium_rubric/lib/src/engine/compiler.dart",) + APP_CHANGE,
            {V, R, A}, set()),
        "core and rubric together leave the app and the server to CI": (
            CORE_CHANGE + (b"packages/compendium_rubric/lib/src/engine/compiler.dart",),
            {V, C, R}, {A, S}),
        "an app change runs the app suite, not core's or the server's": (
            APP_CHANGE, {V, A}, set()),
        "an app test alone still runs the app suite": (
            (b"app/test/widgets/chip_test.dart",), {V, A}, set()),
        "a server change runs the server suite": (
            (b"server/lib/src/athenaeum_app.dart",), {V, S}, set()),
        "a core change runs core's suite and leaves its dependents to CI": (
            CORE_CHANGE, {V, C}, {A, S, R}),
        "core and app together run both, and only the server is left to CI": (
            CORE_CHANGE + APP_CHANGE, {V, C, A}, {S, R}),
        "a tool-only change runs the validate steps and no suite": (
            (b"tools/ci/check_debug_print.py",), {V}, set()),
        "Markdown alone selects no Dart step": (
            (b"docs/design/search.md", b"README.md"), set(), set()),
        "the lockfile reaches every suite, as in CI": (
            (b"pubspec.lock",), {V, C, A, S, R}, set()),
        "a core change beside the lockfile leaves nothing to CI": (
            CORE_CHANGE + (b"pubspec.lock",), {V, C, A, S, R}, set()),
        "the generated classification document is core's test input": (
            (b"docs/dev/data-classification.md",), {V, C}, set()),
        "the third-party notices are validate's input, not the app suite's": (
            (b"THIRD_PARTY_NOTICES.md",), {V}, set()),
        "Markdown under the app beside a core change is the app suite's input": (
            CORE_CHANGE + (b"app/assets/docs/user/settings.md",), {V, C, A}, {S, R}),
        "Markdown outside the packages beside a core change is no suite's": (
            CORE_CHANGE + (b"docs/user/settings.md",), {V, C}, {A, S, R}),
    }
    for name, (paths, here, ci_only) in cases.items():
        assert preflight.scopes_for(paths) == (here, ci_only), (
            f"{name}: {preflight.scopes_for(paths)}"
        )


def test_what_is_left_to_ci_is_what_ci_selects() -> None:
    """The narrowing is only safe to describe as "left to CI" while CI's own
    routing still runs those suites for a core change. Control for the test
    above: if `classify` stopped doing that, nothing would run them at all."""
    routed = preflight.classify(CORE_CHANGE)
    assert routed["app_tests_changed"] and routed["server_tests_changed"], routed
    assert routed["rubric_tests_changed"], routed
    here, ci_only = preflight.scopes_for(
        CORE_CHANGE
        + APP_CHANGE
        + (b"server/bin/a.dart", b"packages/compendium_rubric/lib/a.dart")
    )
    assert ci_only == set(), "a suite whose own inputs changed is run here"
    assert here == set(preflight.SCOPE_CI_OUTPUT), here


def test_rubric_change_says_the_app_suite_is_left_to_ci() -> None:
    with steps_for_test(scoped_step(preflight.RUBRIC, NOOP), scoped_step(preflight.APP)):
        with changes_for_test((b"packages/compendium_rubric/lib/src/engine/compiler.dart",)):
            code, output = invoke()
    assert code == 0, output
    assert "ok   rubric-step" in output, output
    assert f"omit app-step         {preflight.LEFT_TO_CI}" in output, output


def test_default_run_omits_a_step_no_changed_path_routes_to() -> None:
    with steps_for_test(RUNNABLE_FAST_STEP, scoped_step(preflight.CORE)):
        with changes_for_test(APP_CHANGE) as calls:
            code, output = invoke()
    assert code == 0, output
    assert calls == [preflight.DEFAULT_BASE], calls
    assert f"omit core-step        {preflight.NOT_ROUTED}" in output, output
    assert "ok   fast" in output, "an unscoped step runs whatever changed"
    assert "1 step(s) passed, 0 skipped, 1 omitted" in output, output


def test_default_run_runs_a_step_the_change_routes_to() -> None:
    with steps_for_test(scoped_step(preflight.APP)):
        with changes_for_test(APP_CHANGE):
            code, output = invoke()
    assert code == 1, "the app-scoped step was not run for an app change"
    assert "FAIL app-step" in output, output


def test_core_change_says_its_dependents_are_left_to_ci() -> None:
    with steps_for_test(scoped_step(preflight.CORE, NOOP), scoped_step(preflight.APP)):
        with changes_for_test(CORE_CHANGE):
            code, output = invoke()
    assert code == 0, output
    assert "ok   core-step" in output, output
    assert f"omit app-step         {preflight.LEFT_TO_CI}" in output, output


def test_all_runs_every_step_whatever_changed() -> None:
    with steps_for_test(scoped_step(preflight.CORE)):
        with changes_for_test(APP_CHANGE) as calls:
            code, output = invoke("--all")
    assert code == 1 and "FAIL core-step" in output, output
    assert calls == [], "--all has no use for the change"


def test_only_runs_a_named_step_whatever_changed() -> None:
    """A subagent's `--only app-tests` is an explicit request for that step."""
    with steps_for_test(scoped_step(preflight.CORE)):
        with changes_for_test(APP_CHANGE) as calls:
            code, output = invoke("--only", "core-step")
    assert code == 1 and "FAIL core-step" in output, output
    assert calls == [], calls


def test_base_names_the_ref_the_change_is_measured_from() -> None:
    with steps_for_test(scoped_step(preflight.CORE)):
        with changes_for_test(APP_CHANGE) as calls:
            code, output = invoke("--base", "upstream/main")
    assert code == 0 and calls == ["upstream/main"], (output, calls)
    assert "differ from upstream/main at 0123456789" in output, output


def test_an_unknown_change_runs_every_step() -> None:
    """Fail closed: a run that cannot tell what changed must not read as a
    pass for the suites it would have left out."""
    with steps_for_test(scoped_step(preflight.CORE)):
        with changes_for_test(error="git merge-base: fatal: bad ref"):
            code, output = invoke()
    assert code == 1 and "FAIL core-step" in output, output
    assert "every step but the coverage floors: cannot tell what changed (git merge-base: fatal: bad ref)" in output


def test_a_change_to_what_scopes_the_run_runs_every_step() -> None:
    """A run scoped by a changed scoper is no evidence for what it leaves out.
    The change that made the test default one process per CPU was to
    `tools/preflight.py`, and a default run on it ran no suite at all, so
    nothing but an explicit `--all` exercised the new default."""
    scoping = (
        b"tools/preflight.py",
        b"tools/ci/select_dart_tests.py",
        b"tools/ci/classify_changes.py",
    )
    for path in scoping:
        with steps_for_test(scoped_step(preflight.CORE), scoped_step(preflight.APP, NOOP)):
            with changes_for_test((b"docs/dev/README.md", path)):
                code, output = invoke()
        assert code == 1 and "FAIL core-step" in output, (path, output)
        assert "ok   app-step" in output, (path, output)
        assert f"every step: {os.fsdecode(path)} changed" in output, (path, output)
    assert preflight.SCOPING_TOOLS == frozenset(scoping)
    # The first line names every one that changed.
    with steps_for_test(scoped_step(preflight.CORE, NOOP)):
        with changes_for_test((scoping[0], b"docs/dev/README.md", scoping[2])):
            code, output = invoke()
    assert code == 0, output
    assert (
        "every step: tools/ci/classify_changes.py, tools/preflight.py changed"
    ) in output, output
    # A suite named with `--only` runs whole as well: what would have chosen
    # its test files is what changed. Without the tool's change it runs in
    # part (test_only_runs_a_named_suite_as_a_default_run_would_have).
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE + (scoping[1],)):
            code, output = invoke("--only", "app-tests")
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    assert "every step: tools/ci/select_dart_tests.py changed" in output, output
    # Controls: another gate's script under tools/, a file of the same name
    # elsewhere, and the name in another case each leave the suites out.
    for other in (
        b"tools/ci/check_sync_invariants.py",
        b"tools/ci/preflight.py",
        b"tools/Preflight.py",
    ):
        with steps_for_test(scoped_step(preflight.CORE)):
            with changes_for_test((other,)):
                code, output = invoke()
        assert code == 0, (other, output)
        assert f"omit core-step        {preflight.NOT_ROUTED}" in output, (other, output)


def test_scoping_tools_are_every_tool_a_run_loads() -> None:
    """SCOPING_TOOLS is a list someone has to keep. Code that decides what a
    run leaves out, moved into a module of its own, would be a scoper whose
    changes got a scoped run. So the list is every file under `tools/` that
    importing preflight loads: a module added to those fails here until it is
    listed, whether or not it scopes anything."""
    listing = subprocess.run(
        [
            sys.executable,
            "-B",
            "-c",
            "import os, sys\n"
            "tools = os.path.join(os.path.realpath(sys.argv[1]), 'tools')\n"
            "sys.path.insert(0, tools)\n"
            "import preflight\n"
            "for module in list(sys.modules.values()):\n"
            "    path = os.path.realpath(getattr(module, '__file__', None) or os.sep)\n"
            "    if path.startswith(tools + os.sep):\n"
            "        print(os.path.relpath(path, os.path.dirname(tools)).replace(os.sep, '/'))\n",
            str(ROOT),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    loaded = frozenset(os.fsencode(line) for line in listing.stdout.split())
    assert loaded == preflight.SCOPING_TOOLS, sorted(loaded ^ preflight.SCOPING_TOOLS)


def test_no_change_at_all_runs_every_step() -> None:
    with steps_for_test(scoped_step(preflight.CORE)):
        with changes_for_test(()):
            code, output = invoke()
    assert code == 1 and "FAIL core-step" in output, output
    assert "every step but the coverage floors: nothing differs from origin/main" in output, output


def test_require_available_does_not_fail_an_omitted_step() -> None:
    unavailable = scoped_step(
        preflight.CORE, needs_binary="__preflight_test_missing_binary__"
    )
    with steps_for_test(unavailable):
        with changes_for_test(APP_CHANGE):
            code, output = invoke("--require-available")
        assert code == 0 and "omit core-step" in output, output
        # Control: the same step, selected, is the failure the flag is for.
        with changes_for_test(CORE_CHANGE):
            code, output = invoke("--require-available")
        assert code == 1 and "FAIL core-step        unavailable" in output, output


def test_omitted_toolchain_step_does_not_take_the_lock() -> None:
    """A run that leaves every Dart step out must not queue behind one that
    needs them. The lock is replaced by a recorder rather than held, so a run
    that wrongly takes it fails here instead of waiting for ever."""
    taken: list[str] = []

    @contextlib.contextmanager
    def recording_lock():
        taken.append("taken")
        yield

    previous = preflight.toolchain_lock
    preflight.toolchain_lock = recording_lock
    try:
        with steps_for_test(scoped_step(preflight.CORE, NOOP, fast=False)):
            with changes_for_test(APP_CHANGE):
                code, output = invoke()
            assert code == 0 and "omit core-step" in output, output
            assert taken == [], "an omitted step took the toolchain lock"
            # Control: selected, the same step does take it.
            with changes_for_test(CORE_CHANGE):
                code, output = invoke()
            assert code == 0 and taken == ["taken"], (output, taken)
    finally:
        preflight.toolchain_lock = previous


def test_fast_run_does_not_ask_git_what_changed() -> None:
    """No Python gate is scoped, so `--fast` has nothing to leave out: it
    should not depend on a merge base, or say anything about one."""
    with steps_for_test(RUNNABLE_FAST_STEP, scoped_step(preflight.CORE, fast=False)):
        with changes_for_test(APP_CHANGE) as calls:
            code, output = invoke("--fast")
    assert code == 0 and calls == [], (output, calls)
    assert "scope" not in output, output


def test_list_marks_the_steps_a_default_run_would_omit() -> None:
    with steps_for_test(RUNNABLE_FAST_STEP, scoped_step(preflight.CORE)):
        with changes_for_test(APP_CHANGE):
            code, output = invoke("--list")
            _code, everything = invoke("--list", "--all")
    assert code == 0, output
    assert "1 path(s) differ from origin/main at 0123456789: the Python gates, validate, app" in output
    assert f"core-step        [omitted: {preflight.NOT_ROUTED}] test core" in output, output
    assert "fast             test fast" in output, output
    assert everything == "fast             test fast\ncore-step        test core\n", everything


TREE = {
    "app/lib/home.dart": "class Home {}\n",
    "app/lib/about.dart": "class About {}\n",
    "app/lib/unused.dart": "class Unused {}\n",
    "app/test/home_test.dart": (
        "import 'package:compendium_app/home.dart';\nvoid main() { Home(); }\n"
    ),
    "app/test/about_test.dart": (
        "import 'package:compendium_app/about.dart';\nvoid main() { About(); }\n"
    ),
    "app/test/core_test.dart": (
        "import 'package:compendium_core/core.dart';\nvoid main() { Core(); }\n"
    ),
    "packages/compendium_core/lib/core.dart": "class Core {}\n",
    "packages/compendium_core/test/core_test.dart": (
        "import 'package:compendium_core/core.dart';\nvoid main() { Core(); }\n"
    ),
}
HOME_CHANGE = (b"app/lib/home.dart",)
TREE_CORE_CHANGE = (b"packages/compendium_core/lib/core.dart",)


@contextlib.contextmanager
def tree_for_test(files=TREE, sources=None, earlier=None):
    """A throwaway checkout holding `files`, in place of the repository, of
    git's list of its Dart sources, and of what git says the changed ones held
    before (`earlier`: nothing, unless given). Yields the log `recording`
    commands write."""
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory).resolve() / "checkout"
        for package, name in (
            ("packages/compendium_core", "compendium_core"),
            ("app", "compendium_app"),
            ("server", "callers_compendium_server"),
        ):
            write_for_test(root, f"{package}/pubspec.yaml", f"name: {name}\n")
        for path, text in files.items():
            write_for_test(root, path, text)
        listed = tuple(path for path in files if path.endswith(".dart"))
        previous = preflight.ROOT, preflight.dart_sources, preflight.earlier_sources
        preflight.ROOT = root
        preflight.dart_sources = sources or (lambda: listed)
        preflight.earlier_sources = earlier or (lambda base, paths: {})
        try:
            yield root.parent / "ran.log"
        finally:
            preflight.ROOT, preflight.dart_sources, preflight.earlier_sources = previous


def recording(log: Path, label: str) -> tuple[str, ...]:
    """A command that appends `label`, the directory it ran in and its further
    arguments to `log`, one line per run."""
    script = (
        "import os, sys\n"
        "words = [sys.argv[2], os.path.basename(os.getcwd()), *sys.argv[3:]]\n"
        "open(sys.argv[1], 'a', encoding='utf-8').write(' '.join(words) + '\\n')\n"
    )
    return (sys.executable, "-c", script, str(log), label)


def ran(log: Path) -> list[str]:
    return log.read_text(encoding="utf-8").splitlines() if log.exists() else []


def suite_step(log: Path, scope: str = "app", directory: str = "app", first=()):
    """A step shaped like `app-tests`: one command for the whole suite, and a
    Suite that says how to run some of its files from the package directory."""
    return preflight.Step(
        f"{scope}-tests",
        f"test {scope} suite",
        (recording(log, "whole"),),
        cwd=preflight.ROOT,
        scope=scope,
        suite=preflight.Suite(
            directory, recording(log, "part"), run_from=directory, first=tuple(first)
        ),
    )


def test_a_suite_runs_only_the_test_files_the_change_reaches() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE):
            code, output = invoke()
        assert code == 0, output
        # From the package directory, with the path the runner expects there.
        assert ran(log) == ["part app test/home_test.dart"], ran(log)
    assert (
        "note app-tests        1 of 3 test files: 1 import what changed, "
        "0 read the source tree\n"
    ) in output, output
    assert "ok   app-tests" in output, output
    assert "1 step(s) passed, 0 skipped, 0 omitted, 1 run in part" in output, output


def test_a_changed_test_file_runs_itself() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test((b"app/test/about_test.dart", b"docs/dev/notes.md")):
            code, output = invoke()
        assert code == 0 and ran(log) == ["part app test/about_test.dart"], (output, ran(log))


def test_a_suite_runs_whole_for_an_input_that_is_not_dart_source() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE + (b"app/pubspec.yaml",)):
            code, output = invoke()
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    assert (
        "note app-tests        the whole suite: app/pubspec.yaml is not Dart "
        "source the import graph follows"
    ) in output, output
    assert "run in part" not in output, output


def test_markdown_inside_a_package_is_an_input_beside_any_other_change() -> None:
    """The bundled User Guide is Markdown under `app/`, and app tests load it.
    CI runs the app suite for it beside any change that is not Markdown; asked
    about it alone, CI's table says no suite runs, which is how it once went
    missing from the app suite's inputs whenever a Dart file changed with it."""
    guide = b"app/assets/docs/user/settings.md"
    for change in (
        HOME_CHANGE + (guide,),
        # Not Markdown and no package's. Not one of SCOPING_TOOLS either: a
        # change to those runs every step whatever came with it.
        (guide, b"tools/ci/check_sync_invariants.py"),
        (b"app/README.md",) + HOME_CHANGE,
        # What is not Markdown may be compendium_core's: the app suite is then
        # not one left to CI, since an input of its own changed.
        CORE_CHANGE + (guide,),
    ):
        with tree_for_test() as log, steps_for_test(suite_step(log)):
            with changes_for_test(change):
                code, output = invoke()
            assert code == 0 and ran(log) == ["whole checkout"], (change, output, ran(log))
        assert "is not Dart source the import graph follows" in output, (change, output)
    # Control: alone, as in CI, it selects no suite at all.
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test((guide,)):
            code, output = invoke()
        assert code == 0 and ran(log) == [], (output, ran(log))
    assert f"omit app-tests        {preflight.NOT_ROUTED}" in output, output


def test_a_name_a_changed_file_no_longer_declares_still_chooses_its_tests() -> None:
    """What the changed files held at the branch point reaches the selection."""
    files = dict(TREE)
    files["app/lib/all.dart"] = "export 'home.dart';\nexport 'about.dart';\n"
    files["app/lib/about.dart"] = "// About has moved out\n"
    files["app/test/about_test.dart"] = (
        "import 'package:compendium_app/all.dart';\nvoid main() { About(); }\n"
    )
    asked: list = []

    def earlier(base, paths):
        asked.append((base, sorted(paths)))
        return {"app/lib/about.dart": "class About {}\n"}

    change = (b"app/lib/about.dart", b"docs/dev/notes.md")
    with tree_for_test(files, earlier=earlier) as log, steps_for_test(suite_step(log)):
        with changes_for_test(change):
            code, output = invoke()
        assert code == 0 and ran(log) == ["part app test/about_test.dart"], (output, ran(log))
    assert asked == [("0123456789abcdef", ["app/lib/about.dart", "docs/dev/notes.md"])], asked
    # Control: without it the file as it now is declares nothing to depend on.
    with tree_for_test(files) as log, steps_for_test(suite_step(log)):
        with changes_for_test(change):
            code, output = invoke()
        assert code == 0 and ran(log) == [], (output, ran(log))
    # What git cannot say about the past runs the suite whole.
    def unknown(base, paths):
        raise preflight.ChangesUnknown("git show: fatal: bad object")

    with tree_for_test(files, earlier=unknown) as log, steps_for_test(suite_step(log)):
        with changes_for_test(change):
            code, output = invoke()
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    assert "; whole suites: git show: fatal: bad object" in output, output


def test_a_suite_runs_whole_when_its_sources_cannot_be_listed() -> None:
    def unlisted():
        raise preflight.ChangesUnknown("git ls-files: fatal: index file corrupt")

    with tree_for_test(sources=unlisted) as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE):
            code, output = invoke()
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    assert "; whole suites: git ls-files: fatal: index file corrupt" in output, output


def test_a_suite_runs_whole_when_the_import_graph_cannot_be_trusted() -> None:
    files = dict(TREE)
    files["app/lib/about.dart"] = "import 'gone.dart';\nclass About {}\n"
    with tree_for_test(files) as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE):
            code, output = invoke()
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    assert (
        "the whole suite: app/lib/about.dart names gone.dart, which is not a file here"
    ) in output, output


def test_a_suite_no_changed_file_reaches_is_left_out() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test((b"app/lib/unused.dart",)):
            code, output = invoke()
        assert code == 0 and ran(log) == [], (output, ran(log))
    assert f"omit app-tests        {preflight.NOTHING_REACHED}" in output, output


def test_a_suite_s_first_commands_run_whatever_is_chosen() -> None:
    """The server step analyses before it tests; a change that reaches none of
    its test files still has to be analysed."""
    with tree_for_test() as log:
        step = suite_step(log, first=(recording(log, "first"),))
        with steps_for_test(step), changes_for_test((b"app/lib/unused.dart",)):
            code, output = invoke()
        assert code == 0 and ran(log) == ["first app"], (output, ran(log))
        log.unlink()
        with steps_for_test(step), changes_for_test(HOME_CHANGE):
            code, output = invoke()
        assert ran(log) == ["first app", "part app test/home_test.dart"], ran(log)


def floor_step(command=NOOP):
    return preflight.Step(
        "app-floor", "test floor", (command,), scope="app", coverage_of="app-tests"
    )


def test_a_run_without_all_collects_no_coverage() -> None:
    """The step's own command is the one that collects coverage ("whole" in
    the log); the suite's runner ("part") does not. The first is used, and the
    floor checked, for `--all`, for a change to what scopes the run or to what
    collects or checks this suite's coverage, and for a floor that is named."""
    reason = preflight.COVERAGE_LEFT_TO_CI.format(step="app-tests")
    whole = HOME_CHANGE + (b"app/pubspec.yaml",)
    scoping = HOME_CHANGE + (b"tools/preflight.py",)
    wrapper = (b"tools/ci/run_app_tests_with_coverage.py",)
    core_wrapper = b"tools/ci/run_core_tests_with_coverage.py"
    unknown = {"error": "git merge-base: fatal: bad ref"}
    for name, args, change, expected, floor in (
        ("in part", (), (HOME_CHANGE,), ["part app test/home_test.dart"], False),
        ("not reached", (), ((b"app/lib/unused.dart",),), [], False),
        ("whole", (), (whole,), ["part app"], False),
        ("no change", (), ((),), ["part app"], False),
        ("unknown change", (), unknown, ["part app"], False),
        ("suite named", ("--only", "app-tests"), (whole,), ["part app"], None),
        ("floor named", ("--only", "app-tests", "app-floor"), (whole,), ["whole checkout"], True),
        (
            "floor named, suite in part",
            ("--only", "app-tests", "app-floor"),
            (HOME_CHANGE,),
            ["part app test/home_test.dart"],
            False,
        ),
        ("its wrapper", (), (wrapper,), ["whole checkout"], True),
        ("its floor script", (), ((b"tools/ci/check_app_coverage.py",),), ["whole checkout"], True),
        ("core's wrapper", (), (whole + (core_wrapper,),), ["part app"], False),
        ("all", ("--all",), (HOME_CHANGE,), ["whole checkout"], True),
        ("scoping tool", (), (scoping,), ["whole checkout"], True),
    ):
        with tree_for_test() as log, steps_for_test(suite_step(log), floor_step()):
            changes = (
                changes_for_test(**change)
                if isinstance(change, dict)
                else changes_for_test(*change)
            )
            with changes:
                code, output = invoke(*args)
            assert code == 0 and ran(log) == expected, (name, output, ran(log))
            assert ("ok   app-floor" in output) == (floor is True), (name, output)
            left = f"omit app-floor        {reason}" in output
            assert left == (floor is False), (name, output)


def test_coverage_tools_are_what_the_suites_and_floors_run() -> None:
    """COVERAGE_TOOLS is a list someone has to keep: held to the scripts the
    real steps run, and to CI's table sending each to that suite."""
    run: dict[str, set[bytes]] = {}
    for step in preflight.STEPS:
        suite = step.coverage_of or step.name
        if suite in {s.coverage_of for s in preflight.STEPS if s.coverage_of}:
            (command,) = step.commands
            (script,) = [Path(word) for word in command if word.endswith(".py")]
            run.setdefault(suite, set()).add(script.as_posix().encode())
    assert run == {name: set(tools) for name, tools in preflight.COVERAGE_TOOLS.items()}
    scopes = {step.name: step.scope for step in preflight.STEPS}
    for name, tools in preflight.COVERAGE_TOOLS.items():
        for tool in tools:
            assert scopes[name] in preflight.scopes_for((tool,))[0], (name, tool)


def test_a_floor_named_without_its_suite_reads_the_report_there_is() -> None:
    with steps_for_test(floor_step(MUST_NOT_RUN)):
        code, output = invoke("--only", "app-floor")
    assert code == 1 and "FAIL app-floor" in output, output


def test_a_floor_no_changed_path_routes_to_keeps_that_reason() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log), floor_step()):
        with changes_for_test((b"server/lib/a.dart",)):
            code, output = invoke()
    assert code == 0 and f"omit app-floor        {preflight.NOT_ROUTED}" in output, output


def test_no_suite_collects_coverage_without_all() -> None:
    """The real steps: with a floor to read it, a suite's own command is the
    coverage wrapper, and `without_coverage` leaves neither that nor a
    coverage flag."""
    steps, omitted = preflight.without_coverage(preflight.STEPS, {})
    assert sorted(omitted) == ["app-coverage", "core-coverage"], omitted
    before = {step.name: step for step in preflight.STEPS}
    for step in steps:
        if step.name in omitted:
            continue
        if step.name in ("app-tests", "core-tests"):
            assert "with_coverage" in str(before[step.name].commands), step.name
            assert "coverage" not in str(step.commands), step.commands
            assert step.commands == (step.suite.runner,), step.commands
            assert step.cwd == ROOT / step.suite.run_from, step.cwd
            assert step.env == before[step.name].env, step.env
        else:
            assert step == before[step.name], step.name


def test_a_core_change_does_not_choose_another_suite_s_test_files() -> None:
    """`app/test/core_test.dart` imports what changed in compendium_core, and
    would be chosen if the app suite followed that change. It is left to CI,
    and the run says so."""
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(TREE_CORE_CHANGE + HOME_CHANGE):
            code, output = invoke()
        assert code == 0 and ran(log) == ["part app test/home_test.dart"], (output, ran(log))
    assert (
        "1 of 3 test files: 1 import what changed, 0 read the source tree"
        + preflight.CORE_LEFT_TO_CI
    ) in output, output
    # Control: compendium_core's own suite does follow it.
    with tree_for_test() as log:
        core = suite_step(log, preflight.CORE, "packages/compendium_core")
        with steps_for_test(core), changes_for_test(TREE_CORE_CHANGE + (b"app/lib/unused.dart",)):
            code, output = invoke()
        assert ran(log) == ["whole checkout"], "its one test file is the whole suite"
        assert preflight.CORE_LEFT_TO_CI not in output, output


def test_all_runs_a_suite_whole() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE):
            code, output = invoke("--all")
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    assert "note" not in output, output


def test_only_runs_a_named_suite_as_a_default_run_would_have() -> None:
    """`--only app-tests` is how a subagent checks its own edit: it gets the
    test files the edit reaches. Named for a change that does not select the
    suite, the step still runs, and then there is no part to run: all of it."""
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE):
            code, output = invoke("--only", "app-tests")
        assert code == 0 and ran(log) == ["part app test/home_test.dart"], (output, ran(log))
        log.unlink()
        for name, change in (
            ("left to CI", TREE_CORE_CHANGE),
            ("not routed", (b"server/lib/a.dart",)),
        ):
            with changes_for_test(change):
                code, output = invoke("--only", "app-tests")
            assert code == 0 and ran(log) == ["whole checkout"], (name, output, ran(log))
            assert "omit" not in output, (name, output)
            log.unlink()
        with changes_for_test(HOME_CHANGE) as calls:
            code, output = invoke("--only", "app-tests", "--all")
        assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
        assert calls == [], "--all has no use for the change"


def test_list_says_which_part_of_a_suite_would_run() -> None:
    with tree_for_test() as log, steps_for_test(suite_step(log)):
        with changes_for_test(HOME_CHANGE):
            code, output = invoke("--list")
        assert code == 0 and ran(log) == [], (output, ran(log))
    assert "note app-tests        1 of 3 test files" in output, output


def test_a_skipped_suite_is_not_counted_as_run_in_part() -> None:
    with tree_for_test() as log:
        step = suite_step(log)
        step = preflight.dataclasses.replace(
            step, needs_binary="__preflight_test_missing_binary__"
        )
        with steps_for_test(step), changes_for_test(HOME_CHANGE):
            code, output = invoke()
        assert code == 0 and ran(log) == [], (output, ran(log))
    assert output.endswith("OK: 0 step(s) passed, 1 skipped\n"), output


def test_inputs_are_the_paths_ci_routes_to_a_suite() -> None:
    C, A, S = preflight.CORE, preflight.APP, preflight.SERVER
    core, app = CORE_CHANGE[0].decode(), APP_CHANGE[0].decode()
    change = CORE_CHANGE + APP_CHANGE + (
        b"app/README.md",
        b"app/assets/docs/user/settings.md",
        b"packages/compendium_core/test/fixtures/three_dances.md",
        b"docs/dev/notes.md",
        b"tools/preflight.py",
        b"pubspec.lock",
        b"THIRD_PARTY_NOTICES.md",
        b"docs/dev/data-classification.md",
    )
    assert set(preflight.inputs_of(C, change)) == {
        core,
        "packages/compendium_core/test/fixtures/three_dances.md",
        "pubspec.lock",
        "docs/dev/data-classification.md",
    }, preflight.inputs_of(C, change)
    # Not compendium_core's change, which the app suite leaves to CI. Markdown
    # under `app/` is one of them: CI routes it to the suite beside any change
    # that is not Markdown, and a default run with a suite in it is one.
    assert set(preflight.inputs_of(A, change)) == {
        app,
        "app/README.md",
        "app/assets/docs/user/settings.md",
        "pubspec.lock",
    }, preflight.inputs_of(A, change)
    assert preflight.inputs_of(S, change) == ("pubspec.lock",)
    assert preflight.inputs_of(A, CORE_CHANGE) == ()


def test_the_path_inputs_are_asked_beside_selects_nothing_itself() -> None:
    routed = preflight.classify((preflight.NOT_MARKDOWN,))
    suites = {
        output
        for scope, output in preflight.SCOPE_CI_OUTPUT.items()
        if scope != preflight.VALIDATE
    }
    assert routed["validation_changed"], routed
    assert len(suites) == 4 and not any(routed[output] for output in suites), routed


def test_a_suite_selected_by_no_one_path_runs_whole() -> None:
    """CI's table selects a suite by a path of the change. Were it ever to
    select one by paths taken together, no path would be there to choose test
    files by, and none may be left out."""
    previous = preflight.inputs_of
    preflight.inputs_of = lambda scope, paths: ()
    try:
        with tree_for_test() as log, steps_for_test(suite_step(log)):
            with changes_for_test(HOME_CHANGE):
                code, output = invoke()
            assert code == 0 and ran(log) == ["whole checkout"], (output, ran(log))
    finally:
        preflight.inputs_of = previous
    assert "the whole suite: no one changed path selects it" in output, output


def test_test_files_are_spread_over_commands_that_fit() -> None:
    command = ("fvm", "flutter", "test")
    files = [f"test/{'x' * length}_test.dart" for length in (5, 40, 1, 12, 30, 2, 2, 25)]
    batches = preflight.in_batches(command, files, limit=80)
    assert len(batches) > 2, batches
    assert all(batch[:3] == command for batch in batches), batches
    assert [file for batch in batches for file in batch[3:]] == files, "each once, in order"
    assert all(len(" ".join(batch)) <= 80 for batch in batches), batches
    # One file longer than the limit still runs, alone.
    assert preflight.in_batches(command, ["a", "b" * 99, "c"], limit=20) == (
        (*command, "a"), (*command, "b" * 99), (*command, "c")
    )
    assert preflight.in_batches(command, [], limit=80) == ()
    assert preflight.in_batches(command, files) == ((*command, *files),)


def test_a_command_leaves_room_for_what_windows_batch_files_add() -> None:
    """cmd.exe refuses a line of more than 8191 characters, and measures it
    after `fvm` and `flutter.bat` have each put their own paths around the
    arguments. A budget that only fits the arguments fails on the long runs."""
    assert preflight.command_characters(windows=True) <= 8191 - 2000
    assert preflight.command_characters(windows=False) > 8191
    assert preflight.COMMAND_CHARACTERS == preflight.command_characters(os.name == "nt")


def test_a_failed_command_naming_many_files_is_abbreviated() -> None:
    short = ("fvm", "dart", "test", "test/a_test.dart")
    assert preflight._spelled(short) == "fvm dart test test/a_test.dart"
    files = [f"test/number_{index}_test.dart" for index in range(300)]
    spelled = preflight._spelled(("fvm", "dart", "test", *files))
    assert spelled.startswith("fvm dart test test/number_0_test.dart "), spelled
    assert len(spelled) <= preflight.COMMAND_SHOWN + 20, len(spelled)
    shown = len(spelled.split(" ... ")[0].split())
    assert spelled.endswith(f" ... ({303 - shown} more)"), spelled


def test_dart_sources_are_what_git_does_not_ignore_and_is_on_disk() -> None:
    with tempfile.TemporaryDirectory() as directory:
        repo = Path(directory)
        git_for_test(repo, "init", "-q", "-b", "main")
        for path in (
            "app/lib/tracked.dart",
            "app/lib/deleted.dart",
            "app/assets/data.json",
            "server/bin/main.dart",
            "packages/compendium_core/test/a_test.dart",
            "tools/gen/outside.dart",
        ):
            write_for_test(repo, path, "\n")
        write_for_test(repo, ".gitignore", "build/\n")
        git_for_test(repo, "add", "-A")
        git_for_test(repo, "commit", "-q", "-m", "base")
        (repo / "app/lib/deleted.dart").unlink()
        write_for_test(repo, "app/test/untracked_test.dart", "\n")
        write_for_test(repo, "app/build/generated.dart", "\n")
        assert sorted(preflight.dart_sources(repo)) == [
            "app/lib/tracked.dart",
            "app/test/untracked_test.dart",
            "packages/compendium_core/test/a_test.dart",
            "server/bin/main.dart",
        ], preflight.dart_sources(repo)
    with tempfile.TemporaryDirectory() as not_a_repository:
        try:
            preflight.dart_sources(Path(not_a_repository))
        except preflight.ChangesUnknown:
            pass
        else:
            raise AssertionError("a directory that is no repository was not reported")


def test_package_directories_are_the_workspace_s() -> None:
    """A package the root pubspec gains has to be added here too, or imports of
    it are taken for third-party code and its changes run whole suites."""
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    listed = re.search(r"^workspace:\n((?:[ \t]+-[^\n]*\n)+)", pubspec, re.MULTILINE)
    assert listed, "the root pubspec lists no workspace"
    members = tuple(re.findall(r"-\s*(\S+)", listed.group(1)))
    # compendium_rubric: its preflight step runs its suite whole, so
    # no test files are chosen from its import graph.
    members = tuple(m for m in members if m != "packages/compendium_rubric")
    assert members == preflight.PACKAGE_DIRECTORIES, members


def test_the_repository_s_own_sources_can_be_narrowed() -> None:
    """Anything `select_dart_tests` cannot place in the real tree makes every
    suite run whole on every change, and says so only in a note. This says so
    in CI instead, on the change that introduced it."""
    selection = preflight.select_dart_tests
    workspace = selection.load(ROOT, preflight.PACKAGE_DIRECTORIES, preflight.dart_sources())
    assert workspace.problems == (), workspace.problems
    barrel = "packages/compendium_core/lib/compendium_core.dart"
    assert barrel in workspace.files, "the barrel this narrowing exists for has moved"
    for step in preflight.STEPS:
        if step.suite is None:
            continue
        tests, why = selection.narrow(workspace, step.suite.directory, [])
        assert tests is not None, (step.name, why)
        prefix = f"{step.suite.directory}/test/"
        assert all(test.startswith(prefix) for test in tests), step.name
    # The barrel is followed by name: were its exports followed whole, a change
    # to any compendium_core library would select every test that imports it.
    core = "packages/compendium_core"
    importers = [
        path
        for path in workspace.users[barrel]
        if path.startswith(f"{core}/test/") and path.endswith("_test.dart")
    ]
    reached = {
        library: len(selection.narrow(workspace, core, [library])[0] or importers)
        for library in workspace.files
        if library.startswith(f"{core}/lib/src/")
    }
    below = [library for library, count in reached.items() if count < len(importers) / 2]
    assert len(below) > len(reached) / 3, (len(below), len(reached), len(importers))


def test_every_suite_step_can_run_part_of_the_suite_it_runs_whole() -> None:
    names = [step.name for step in preflight.STEPS]
    suites = {step.name: step for step in preflight.STEPS if step.suite}
    assert sorted(suites) == ["app-tests", "core-tests", "server-tests"], sorted(suites)
    for name, step in suites.items():
        suite = step.suite
        assert suite.directory in preflight.PACKAGE_DIRECTORIES, name
        assert (ROOT / suite.directory / "test").is_dir(), name
        assert suite.runner[0] == "fvm" and "test" in suite.runner, suite.runner
        assert step.scope != preflight.ALWAYS and not step.fast, name
        assert step.needs_binary == "fvm", name
    # The cap on test processes holds for part of a suite as for all of it.
    jobs = str(preflight.TEST_JOBS)
    assert suites["app-tests"].suite.runner[-1] == f"--concurrency={jobs}"
    assert suites["core-tests"].suite.runner[-2:] == ("-j", jobs)
    # The server step's two commands, split: analyse first, then the tests.
    server = suites["server-tests"]
    assert server.commands == (
        *server.suite.first,
        (*server.suite.runner, "test"),
    ), server.commands
    assert server.cwd == ROOT / server.suite.run_from, (server.cwd, server.suite.run_from)
    for step in preflight.STEPS:
        if step.coverage_of is not None:
            assert step.coverage_of in suites, (step.name, step.coverage_of)
            assert names.index(step.coverage_of) < names.index(step.name), step.name
            assert step.scope == suites[step.coverage_of].scope, step.name
    assert sorted(step.name for step in preflight.STEPS if step.coverage_of) == [
        "app-coverage",
        "core-coverage",
    ]


def git_for_test(repo: Path, *args: str, stdin: str | None = None) -> str:
    """git in a throwaway repository, with an identity and no signing so a
    commit does not depend on the host's configuration."""
    result = subprocess.run(
        [
            "git",
            "-c", "user.name=preflight test",
            "-c", "user.email=preflight@example.invalid",
            "-c", "commit.gpgsign=false",
            *args,
        ],
        cwd=repo,
        input=stdin,
        check=True,
        capture_output=True,
        encoding="utf-8",
    )
    return result.stdout.strip()


def write_for_test(repo: Path, path: str, text: str) -> None:
    target = repo / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")


@contextlib.contextmanager
def branch_repository():
    """A `work` branch cut from `main`, after which `origin/main` moved on."""
    with tempfile.TemporaryDirectory() as directory:
        repo = Path(directory)
        git_for_test(repo, "init", "-q", "-b", "main")
        for path in (
            "app/lib/committed.dart",
            "server/lib/staged.dart",
            "docs/unstaged.md",
            "app/lib/deleted.dart",
            "packages/compendium_core/lib/moved.dart",
            "app/lib/untouched.dart",
            "app/test/home_test.dart",
            "app/pubspec.yaml",
        ):
            write_for_test(repo, path, "base\n")
        write_for_test(repo, ".gitignore", "build/\n")
        git_for_test(repo, "add", "-A")
        git_for_test(repo, "commit", "-q", "-m", "base")
        branch_point = git_for_test(repo, "rev-parse", "HEAD")
        git_for_test(repo, "checkout", "-q", "-b", "work")
        git_for_test(repo, "checkout", "-q", "main")
        write_for_test(repo, "server/lib/only_on_main.dart", "main\n")
        git_for_test(repo, "add", "-A")
        git_for_test(repo, "commit", "-q", "-m", "main moves on")
        git_for_test(repo, "update-ref", "refs/remotes/origin/main", "main")
        git_for_test(repo, "checkout", "-q", "work")
        yield repo, branch_point


def test_changed_paths_are_the_branch_s_own_in_every_state() -> None:
    """Committed, staged, unstaged, deleted, renamed and untracked: each is a
    change the steps will run against, and missing one leaves its suite out."""
    with branch_repository() as (repo, branch_point):
        write_for_test(repo, "app/lib/committed.dart", "changed\n")
        git_for_test(repo, "commit", "-q", "-am", "work")
        write_for_test(repo, "server/lib/staged.dart", "changed\n")
        git_for_test(repo, "add", "server/lib/staged.dart")
        write_for_test(repo, "docs/unstaged.md", "changed\n")
        (repo / "app/lib/deleted.dart").unlink()
        git_for_test(
            repo, "mv", "packages/compendium_core/lib/moved.dart", "app/lib/moved.dart"
        )
        write_for_test(repo, "packages/compendium_core/test/untracked_test.dart", "new\n")
        write_for_test(repo, "build/ignored.dart", "ignored\n")

        base, paths = preflight.changed_paths("origin/main", repo)
    assert base == branch_point, "measured from the branch point, not origin/main's tip"
    assert paths == (
        b"app/lib/committed.dart",
        b"app/lib/deleted.dart",
        b"app/lib/moved.dart",
        b"docs/unstaged.md",
        b"packages/compendium_core/lib/moved.dart",
        b"packages/compendium_core/test/untracked_test.dart",
        b"server/lib/staged.dart",
    ), paths


def test_another_working_tree_inside_this_one_is_not_a_change() -> None:
    """An agent's worktree under the checkout is untracked, and git lists it as
    one directory. It holds another branch's files, not a change to this one:
    counted, it would route a Markdown-only change to the Dart steps and stop
    an unchanged tree from running every step."""
    with branch_repository() as (repo, branch_point):
        # Under a name no one's own git configuration ignores: an ignored
        # directory is never listed, and would pass this without the rule.
        git_for_test(repo, "worktree", "add", "-q", "--detach", "nested/worktree", "HEAD")
        base, paths = preflight.changed_paths("origin/main", repo)
        assert (base, paths) == (branch_point, ()), paths
        # Control: an untracked file beside it is still a change.
        write_for_test(repo, "nested/notes.md", "new\n")
        _base, paths = preflight.changed_paths("origin/main", repo)
        assert paths == (b"nested/notes.md",), paths


def test_earlier_sources_are_the_changed_dart_files_as_the_branch_point_had_them() -> None:
    with branch_repository() as (repo, branch_point):
        write_for_test(repo, "app/lib/committed.dart", "changed\n")
        git_for_test(repo, "commit", "-q", "-am", "work")
        (repo / "app/lib/deleted.dart").unlink()
        git_for_test(
            repo, "mv", "packages/compendium_core/lib/moved.dart", "app/lib/moved.dart"
        )
        write_for_test(repo, "app/test/untracked_test.dart", "new\n")
        # A test file is Dart the graph follows too; a pubspec is not.
        write_for_test(repo, "app/test/home_test.dart", "changed\n")
        write_for_test(repo, "app/pubspec.yaml", "changed\n")
        _base, paths = preflight.changed_paths("origin/main", repo)
        assert b"app/pubspec.yaml" in paths, paths
        changed = [os.fsdecode(path) for path in paths] + ["tools/gen/emit.dart"]
        earlier = preflight.earlier_sources(branch_point, changed, repo)
        assert earlier == {
            "app/lib/committed.dart": "base\n",
            "app/lib/deleted.dart": "base\n",
            "app/test/home_test.dart": "base\n",
            "packages/compendium_core/lib/moved.dart": "base\n",
        }, earlier
        # Nothing asked of git when no Dart file of a package changed.
        assert preflight.earlier_sources("no-such-commit", ["docs/unstaged.md"], repo) == {}
        try:
            preflight.earlier_sources("no-such-commit", ["app/lib/committed.dart"], repo)
        except preflight.ChangesUnknown:
            pass
        else:
            raise AssertionError("a commit git does not have was not reported")

    with branch_repository() as (repo, _branch_point):
        git_for_test(repo, "checkout", "-q", "main")
        (repo / "app/lib/latin.dart").write_bytes("// caf\u00e9\n".encode("latin-1"))
        git_for_test(repo, "add", "-A")
        git_for_test(repo, "commit", "-q", "-m", "not text")
        was = git_for_test(repo, "rev-parse", "HEAD")
        assert preflight.earlier_sources(was, ["app/lib/latin.dart"], repo) == {
            "app/lib/latin.dart": None
        }


def test_changed_paths_say_why_when_git_cannot_answer() -> None:
    with branch_repository() as (repo, _branch_point):
        try:
            preflight.changed_paths("origin/no-such-branch", repo)
        except preflight.ChangesUnknown as error:
            assert "origin/no-such-branch" in str(error), error
        else:
            raise AssertionError("a ref that does not resolve was not reported")

        # A shallow clone that ends before the branch point looks like this:
        # two histories with no commit in common.
        tree = git_for_test(repo, "mktree", stdin="")
        unrelated = git_for_test(repo, "commit-tree", tree, "-m", "unrelated")
        try:
            preflight.changed_paths(unrelated, repo)
        except preflight.ChangesUnknown as error:
            assert "no merge base" in str(error) and "--unshallow" in str(error), error
        else:
            raise AssertionError("a missing merge base was not reported")

    with tempfile.TemporaryDirectory() as not_a_repository:
        try:
            preflight.changed_paths("origin/main", Path(not_a_repository))
        except preflight.ChangesUnknown:
            pass
        else:
            raise AssertionError("a directory that is no repository was not reported")


def test_step_lines_reach_a_pipe_as_each_step_finishes() -> None:
    """Into a pipe, Python holds printed lines until its buffer fills or the
    process exits, so a run stopped by a timeout showed none of the steps that
    had finished. The second step here waits for a file this test writes only
    after it has read the first step's line."""
    with tempfile.TemporaryDirectory() as directory:
        release = Path(directory) / "release"
        wait = (
            "import os, sys, time\n"
            "deadline = time.monotonic() + 120\n"
            "while not os.path.exists(sys.argv[1]) and time.monotonic() < deadline:\n"
            "    time.sleep(0.02)\n"
        )
        child = (
            "import importlib.util, sys\n"
            f"spec = importlib.util.spec_from_file_location('preflight_child', {str(SCRIPT)!r})\n"
            "module = importlib.util.module_from_spec(spec)\n"
            "sys.modules[spec.name] = module\n"
            "spec.loader.exec_module(module)\n"
            "module.STEPS = (\n"
            "    module.Step('first', 'test', ((sys.executable, '-c', 'pass'),)),\n"
            f"    module.Step('second', 'test', ((sys.executable, '-c', {wait!r}, {str(release)!r}),)),\n"
            ")\n"
            "sys.exit(module.main([]))\n"
        )
        # PYTHONUNBUFFERED would flush for it and hide a missing flush.
        environment = {k: v for k, v in os.environ.items() if k != "PYTHONUNBUFFERED"}
        process = subprocess.Popen(
            [sys.executable, "-c", child],
            stdout=subprocess.PIPE,
            encoding="utf-8",
            env=environment,
        )
        lines: queue.Queue[str] = queue.Queue()
        threading.Thread(
            target=lambda: lines.put(process.stdout.readline()), daemon=True
        ).start()
        try:
            first = lines.get(timeout=60)
        except queue.Empty:
            first = None
        finally:
            release.write_text("", encoding="utf-8")
            process.wait(timeout=180)
            process.stdout.close()
    assert first is not None, "nothing reached the pipe while the second step ran"
    assert first.startswith("ok   first"), first
    assert process.returncode == 0, process.returncode


def python_test_files() -> list[str]:
    """Every ``tools/**/test_*.py``, repo-relative, forward slashes."""
    return sorted(
        path.relative_to(ROOT).as_posix()
        for path in (ROOT / "tools").rglob("test_*.py")
    )


_RUN_BLOCK_SCALARS = ("", "|", "|-", "|+", ">", ">-", ">+")


def run_commands_from_text(workflow_text: str) -> list[str]:
    """Every ``run:`` command body in one workflow file's text.

    A test file only counts as wired in if a ``run:`` step actually invokes
    it -- naming it elsewhere (a comment, a ``paths:`` trigger filter) proves
    nothing about whether it executes. A single-line form (``run: python3
    x.py``) contributes its remainder; a block-scalar form (``run: |``)
    contributes every following line indented past the ``run:`` key itself,
    which is how a multi-command step (several ``python3 ...`` lines under
    one ``run: |``) is written in this repo's workflows. The block ends at
    the first line whose indentation is not deeper (or end of file).
    """
    lines = workflow_text.splitlines()
    commands: list[str] = []
    i, n = 0, len(lines)
    while i < n:
        line = lines[i]
        if line.lstrip().startswith("#") or "run:" not in line:
            i += 1
            continue
        run_col = line.index("run:")
        rest = line[run_col + len("run:"):].strip()
        i += 1
        if rest not in _RUN_BLOCK_SCALARS:
            commands.append(rest)
            continue
        while i < n:
            cont = lines[i]
            if cont.strip() == "":
                i += 1
                continue
            if len(cont) - len(cont.lstrip()) <= run_col:
                break
            commands.append(cont)
            i += 1
    return commands


def run_commands_text() -> str:
    """Every ``run:`` command body across all workflow files, joined."""
    commands: list[str] = []
    for path in sorted(WORKFLOWS.glob("*.yml")):
        commands.extend(run_commands_from_text(path.read_text(encoding="utf-8")))
    return "\n".join(commands)


def test_every_python_test_file_runs_in_a_workflow() -> None:
    """A test file only ships its guarantee if some workflow executes it.

    Each ``tools/**/test_*.py`` is invoked by name from a ``run:`` line -- there
    is no discovery step -- so a new test file is silent until someone wires
    it. Two were not: ``tools/ci/test_classify_changes.py`` (the test of the
    script that decides which gates run at all) and ``tools/release/test_bash.py``.

    The search is restricted to ``run:`` command bodies, not the whole
    workflow file: a test file's name also appears in a ``paths:`` trigger
    filter in the same repo (``test_compile_changelog_fragments.py`` in
    ``changelog-structure.yml``), and a raw substring search across the
    whole file would call that "run" even if every actual ``run:`` line
    invoking it were deleted (found in review).
    """
    commands = run_commands_text()
    missing = [test for test in python_test_files() if test not in commands]
    assert not missing, f"tools test file(s) not run by any workflow: {missing}"


def test_run_commands_from_text_ignores_non_run_mentions() -> None:
    """A test file named only in a ``paths:`` filter is not "run".

    The naive implementation searched the whole workflow file (minus
    full-line comments), so a script mentioned only in a trigger filter --
    or reinstated there after its ``run:`` line was deleted -- would still
    read as wired in. This pins that the extraction is scoped to ``run:``
    command bodies specifically.
    """
    workflow = (
        "on:\n"
        "  push:\n"
        "    paths:\n"
        "      - 'tools/ci/test_only_in_paths_filter.py'\n"
        "jobs:\n"
        "  checks:\n"
        "    steps:\n"
        "      # tools/ci/test_only_in_comment.py described here\n"
        "      - run: python3 tools/ci/test_single_line.py\n"
        "      - run: |\n"
        "          python3 tools/ci/test_block_first.py\n"
        "          python3 tools/ci/test_block_second.py\n"
        "      - name: next step\n"
        "        run: python3 tools/ci/test_after_block.py\n"
    )
    commands = run_commands_from_text(workflow)
    joined = "\n".join(commands)

    assert "tools/ci/test_only_in_paths_filter.py" not in joined
    assert "tools/ci/test_only_in_comment.py" not in joined
    assert "tools/ci/test_single_line.py" in joined
    assert "tools/ci/test_block_first.py" in joined
    assert "tools/ci/test_block_second.py" in joined
    assert "tools/ci/test_after_block.py" in joined


_TEST_RUNNER = re.compile(r"\b(?:dart|flutter)\s+test\b")
_TEST_CONCURRENCY = re.compile(r"(?:^|\s)(?:-j\s*\d+|--concurrency[= ]\d+)(?=\s|$)")


def unbounded_test_commands(commands_text: str) -> list[str]:
    """``dart test`` / ``flutter test`` commands with no explicit concurrency."""
    return [
        line.strip()
        for line in commands_text.splitlines()
        if _TEST_RUNNER.search(line) and not _TEST_CONCURRENCY.search(line)
    ]


def test_workflow_test_commands_set_explicit_concurrency() -> None:
    """Left to the default, `flutter test` runs nproc/2 processes (2 on the
    4-core runner) and `dart test` its own default; CI pins both."""
    unbounded = unbounded_test_commands(run_commands_text())
    assert not unbounded, f"dart/flutter test without -j/--concurrency: {unbounded}"


def test_unbounded_test_commands_flags_missing_concurrency() -> None:
    workflow = (
        "      - run: flutter test\n"
        "      - run: dart test test\n"
        "      - run: flutter test --concurrency=4\n"
        "      - run: dart test -j 4\n"
        "      - run: python3 tools/ci/run_core_tests_with_coverage.py\n"
    )
    commands = "\n".join(run_commands_from_text(workflow))
    assert unbounded_test_commands(commands) == ["flutter test", "dart test test"]


def workflow_jobs(workflow_text: str) -> dict[str, str]:
    """Each job's text in one workflow file, by job id: the keys indented two
    spaces under the top-level ``jobs:``."""
    jobs: dict[str, list[str]] = {}
    current: list[str] | None = None
    in_jobs = False
    for line in workflow_text.splitlines():
        if not in_jobs:
            in_jobs = line.rstrip() == "jobs:"
            continue
        header = re.fullmatch(r"  ([A-Za-z0-9_-]+):\s*", line)
        if header:
            current = jobs.setdefault(header.group(1), [])
        elif current is not None:
            current.append(line)
    return {job: "\n".join(lines) for job, lines in jobs.items()}


def ci_probes(step) -> set[str]:
    """What to look for in a workflow to find the job that runs a step: each
    command's script when it names one, otherwise its first two words."""
    probes: set[str] = set()
    for command in step.commands:
        # py() writes the script path with the host's separator.
        words = [PurePath(word).as_posix() for word in command]
        # A test command run through failing_tests.py is placed by the command
        # it wraps, as it was before the wrapper: the wrapper is in every job.
        if "--" in words and words[words.index("--") - 1].endswith("failing_tests.py"):
            words = words[words.index("--") + 1 :]
        scripts = [word for word in words if word.endswith((".py", ".dart"))]
        if scripts:
            probes.add(scripts[0])
        else:
            probes.add(" ".join([w for w in words if w not in ("fvm", "exec")][:2]))
    # Resolving packages is a step of every job, so it places nothing.
    probes.discard("flutter pub")
    return probes


JOB_SCOPE = {
    "validate": preflight.VALIDATE,
    "core-tests": preflight.CORE,
    "rubric-tests": preflight.RUBRIC,
    "app-tests": preflight.APP,
    "server-tests": preflight.SERVER,
}


def scopes_running(step, checks_jobs: dict[str, str]) -> set[str]:
    commands = {
        job: "\n".join(run_commands_from_text(text)) for job, text in checks_jobs.items()
    }
    # The rubric job's commands ("dart analyze", "dart test") are the server
    # job's too. The rubric job places only the step run in its package, and
    # only it places that step.
    rubric = ROOT / "packages" / "compendium_rubric"
    in_rubric = {
        job
        for job in commands
        if "working-directory: packages/compendium_rubric" in checks_jobs[job]
    }
    commands = {
        job: text
        for job, text in commands.items()
        if (job in in_rubric) == (Path(step.cwd) == rubric)
    }
    found: set[str] = set()
    for probe in ci_probes(step):
        jobs = {job for job, text in commands.items() if probe in text}
        assert jobs, f"{step.name}: no _checks.yml job runs {probe!r}"
        found |= {JOB_SCOPE[job] for job in jobs}
    return found


def test_every_toolchain_step_is_scoped_to_the_ci_job_that_runs_it() -> None:
    """A step scoped more narrowly than its CI job is left out here for a
    change CI runs it for, which then fails on the pull request alone. The
    fixture ratchet is the worked example: it scans app/test as well, so CI
    moved it from `core-tests` to `validate` (#747), and scoping it to `core`
    here would leave it out of every app-only change."""
    checks_jobs = workflow_jobs((WORKFLOWS / "_checks.yml").read_text(encoding="utf-8"))
    assert set(checks_jobs) == set(JOB_SCOPE), sorted(checks_jobs)
    for step in preflight.STEPS:
        if step.fast:
            assert step.scope == preflight.ALWAYS, f"{step.name}: a Python gate is not scoped"
            continue
        assert scopes_running(step, checks_jobs) == {step.scope}, (
            f"{step.name}: scoped to {step.scope!r}, but _checks.yml runs it in "
            f"{sorted(scopes_running(step, checks_jobs))}"
        )


def test_each_scope_is_selected_by_the_output_that_runs_its_ci_job() -> None:
    """`SCOPE_CI_OUTPUT` restates two pieces of workflow wiring: which
    classifier output `ci.yml` passes for a suite, and that the job obeys it."""
    ci_jobs = workflow_jobs((WORKFLOWS / "ci.yml").read_text(encoding="utf-8"))
    checks_jobs = workflow_jobs((WORKFLOWS / "_checks.yml").read_text(encoding="utf-8"))
    caller = ci_jobs["checks"]
    validation = preflight.SCOPE_CI_OUTPUT[preflight.VALIDATE]
    assert f"if: needs.classify.outputs.{validation} == 'true'" in caller, caller
    for job, scope in JOB_SCOPE.items():
        if scope == preflight.VALIDATE:
            assert "\n    if:" not in "\n" + checks_jobs[job], "validate runs unconditionally"
            continue
        suite_input = f"run_{job.replace('-', '_')}"
        output = preflight.SCOPE_CI_OUTPUT[scope]
        assert f"{suite_input}: ${{{{ needs.classify.outputs.{output} == 'true' }}}}" in caller, (
            f"ci.yml does not pass {output} as {suite_input}"
        )
        assert f"    if: inputs.{suite_input}\n" in checks_jobs[job] + "\n", job


class _Panic(BaseException):
    """Stands in for pyo3's PanicException, which is not an Exception."""


@contextlib.contextmanager
def broken_submodule_package(name: str):
    """A package that imports, whose submodule import panics."""
    import types

    package = types.ModuleType(name)
    package.__path__ = []  # type: ignore[attr-defined]
    submodule = f"{name}.sub"

    class Finder:
        def find_spec(self, fullname, path=None, target=None):
            if fullname != submodule:
                return None
            loader = importlib.abc.Loader()
            loader.create_module = lambda spec: None  # type: ignore[method-assign]

            def exec_module(module):
                raise _Panic("simulated pyo3 panic")

            loader.exec_module = exec_module  # type: ignore[method-assign]
            return importlib.machinery.ModuleSpec(fullname, loader)

    finder = Finder()
    sys.modules[name] = package
    sys.meta_path.insert(0, finder)
    try:
        yield submodule
    finally:
        sys.meta_path.remove(finder)
        sys.modules.pop(name, None)
        sys.modules.pop(submodule, None)


def test_broken_import_probe_reports_unavailable_not_fail() -> None:
    with broken_submodule_package("preflight_stub_pkg") as submodule:
        step = preflight.Step(
            "stub", "test stub", (NOOP,), needs_import=submodule
        )
        reason = preflight._unavailable(step)
    assert reason is not None
    assert "_Panic" in reason


def test_import_probe_does_not_swallow_keyboard_interrupt() -> None:
    class Finder:
        def find_spec(self, fullname, path=None, target=None):
            if fullname == "preflight_stub_interrupt":
                raise KeyboardInterrupt
            return None

    finder = Finder()
    sys.meta_path.insert(0, finder)
    try:
        step = preflight.Step(
            "stub", "test stub", (NOOP,), needs_import="preflight_stub_interrupt"
        )
        try:
            preflight._unavailable(step)
        except KeyboardInterrupt:
            return
        raise AssertionError("KeyboardInterrupt must propagate")
    finally:
        sys.meta_path.remove(finder)


def test_release_tooling_probes_the_ed25519_submodule() -> None:
    (step,) = [step for step in preflight.STEPS if step.name == "release-tooling"]
    assert step.needs_import == "cryptography.hazmat.primitives.asymmetric.ed25519"


def test_pdfium_pin_tests_are_split_across_two_steps() -> None:
    """The cmake -P half must SKIP without cmake, not crash release-tooling,
    and the two halves together must still run the whole file."""
    steps = {step.name: step for step in preflight.STEPS}
    pin = "tools/release/test_pdfium_pin.py"

    def flags(name: str) -> list[tuple[str, ...]]:
        # py() writes the script path with the host's separator.
        posix = [tuple(PurePath(p).as_posix() for p in c) for c in steps[name].commands]
        return [c[c.index(pin) + 1 :] for c in posix if pin in c]

    assert flags("release-tooling") == [("--without-cmake",)]
    assert flags("pdfium-verifier") == [("--cmake-only",)]
    assert steps["pdfium-verifier"].needs_binary == "cmake"


def test_core_tests_step_passes_preflight_jobs() -> None:
    (step,) = [step for step in preflight.STEPS if step.name == "core-tests"]
    (command,) = step.commands
    assert command[-2:] == ("-j", str(preflight.TEST_JOBS))


def test_every_python_test_file_is_a_preflight_step() -> None:
    """Preflight is the local entry point for CI's gates, and it had holes in
    both directions: the changelog-fragment compiler's test and
    ``test_resolve_release_codename.py`` ran only in CI, so a malformed
    ``changelog.d`` fragment passed ``--fast`` and failed on the PR.
    """
    commands = {
        PurePath(part).as_posix()
        for step in preflight.STEPS
        for command in step.commands
        for part in command
    }
    missing = [test for test in python_test_files() if test not in commands]
    assert not missing, f"tools test file(s) with no preflight step: {missing}"


def test_unavailable_toolchain_step_does_not_take_the_lock() -> None:
    unavailable_slow = preflight.Step(
        "slow",
        "test slow",
        (NOOP,),
        fast=False,
        needs_binary="__preflight_test_missing_binary__",
    )
    with private_lock_path():
        with preflight.toolchain_lock():
            with steps_for_test(unavailable_slow):
                code, output = invoke()
        assert code == 0
        assert "wait toolchain" not in output
        assert "skip slow" in output


def _core_coverage_driver():
    spec = importlib.util.spec_from_file_location(
        "run_core_tests_with_coverage",
        Path(__file__).resolve().parent / "ci" / "run_core_tests_with_coverage.py",
    )
    module = importlib.util.module_from_spec(spec)
    # Registered first: its dataclasses look their module up while loading.
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


_FAKE_DART = r"""#!/usr/bin/env python3
# A stand-in for `dart test`: writes the JSON report the driver reads, as the
# run numbered by the count in STATE says, then exits or hangs like the real
# runner after a dropped VM service connection (#2702).
import json, os, subprocess, sys, time
state = os.environ["FAKE_DART_STATE"]
runs = json.load(open(state)) if os.path.exists(state) else []
script = json.loads(os.environ["FAKE_DART_SCRIPT"])
step = script[min(len(runs), len(script) - 1)]
child = subprocess.Popen(["sleep", "120"]).pid if step.get("child") else None
runs.append({"argv": sys.argv[1:], "tz": os.environ.get("TZ"),
             "path": os.environ.get("PATH"), "pid": os.getpid(), "child": child,
             "stale_coverage": os.path.exists("coverage/lcov.info")})
with open(state + ".tmp", "w") as f:
    json.dump(runs, f)
os.replace(state + ".tmp", state)  # a reader never sees it half written
os.makedirs("coverage", exist_ok=True)
open("coverage/lcov.info", "w").close()
report = next(a.split("json:", 1)[1] for a in sys.argv if a.startswith("--file-reporter=json:"))
events = [{"type": "testStart", "test": {"id": 1, "name": "test/a_test.dart: works", "groupIDs": [9]}},
          {"type": "testDone", "testID": 1, "result": "success"}]
if step.get("late_error"):
    events.append({"type": "error", "testID": 1, "error": step["late_error"]})
for i, (name, error, *groups) in enumerate(step.get("fail", []), start=2):
    # A file's load test sits outside every group; a test or setUpAll in a
    # group named "loading ..." does not. A third entry overrides this.
    group = [] if name.startswith("loading ") and "(setUpAll)" not in name else [9]
    group = groups[0] if groups else group
    events += [{"type": "testStart", "test": {"id": i, "name": name, "groupIDs": group}},
               {"type": "error", "testID": i, "error": error},
               {"type": "testDone", "testID": i, "result": "error"}]
if not step.get("no_done"):
    events.append({"type": "done", "success": not (step.get("fail") or step.get("late_error"))})
with open(report, "w") as f:
    f.write("".join(json.dumps(e) + "\n" for e in events))
if step.get("hang"):
    time.sleep(120)  # long enough for any test; a broken driver still ends
time.sleep(step.get("linger", 0))  # as the real runner writes its LCOV after "done"
sys.exit(1 if step.get("fail") or step.get("late_error") else 0)
"""

_DROP = (
    "loading test/b_test.dart",
    'Failed to load "test/b_test.dart": Connection closed before full header '
    "was received, uri = http://127.0.0.1:1/x=/ws",
)
# The other way a drop reads on CI (job 150937364206).
_RESET = (
    "loading test/g_test.dart",
    'Failed to load "test/g_test.dart": Connection reset by peer, '
    "uri = http://127.0.0.1:1/x=/ws",
)


def _proc_stat(pid: int) -> bytes:
    return Path("/proc", str(pid), "stat").read_bytes()


def _own_proc() -> bool:
    """Whether /proc lists this process's PID namespace. A new namespace can
    still show the outer one's (docs/dev/agents/incidents.md), and there a
    number of ours need not be listed at all."""
    try:
        return os.readlink("/proc/self") == str(os.getpid())
    except OSError:
        return False


def _alive(pid: int) -> bool:
    """Whether the process with this number is running. A number the kernel
    has handed to a new process reads as alive: the callers ask within seconds
    of the process ending, and a reuse could only fail them, never pass them."""
    error: OSError | None = None
    for _ in range(2):
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return False
        except PermissionError:
            return True  # another user's: as `_ended` reads it
        if not sys.platform.startswith("linux") or not _own_proc():
            return True  # no /proc of ours to tell a zombie by
        # A killed child of a process that is itself gone is reaped by init; a
        # zombie still answers kill(0), so read its state.
        try:
            stat = _proc_stat(pid)
        except (FileNotFoundError, ProcessLookupError):
            # Reaped since kill(0) answered: before the open (ENOENT) or
            # between the open and the read (ESRCH).
            return False
        except OSError as failed:
            error = failed
            continue  # asked again once, from kill(0)
        return stat.rpartition(b")")[2].split()[0] != b"Z"
    raise AssertionError(f"cannot tell whether process {pid} is alive: {error}")


def test_alive_reads_a_process_reaped_after_kill_as_ended() -> None:
    """`_alive` asks `kill(0)` and then reads /proc for a zombie. A process
    reaped between the two has no /proc entry, and that once read as alive:
    the leftover-process check failed on CI with the child already gone (PR
    #3100, job 154845625566)."""
    if not sys.platform.startswith("linux"):
        return  # no /proc: `_alive` answers from kill(0) alone
    scope = globals()
    real_kill = os.kill
    real_read, real_own = scope.get("_proc_stat"), scope.get("_own_proc")
    own = real_own() if real_own is not None else True
    # No process can have pid_max as its number, so it has no /proc entry: a
    # kill(0) that succeeds and a read that finds nothing is the race.
    gone = int(Path("/proc/sys/kernel/pid_max").read_text())
    try:
        # Where /proc lists another PID namespace, it is read as ours here:
        # what is tested is the reading, not this machine's /proc.
        scope["_own_proc"] = lambda: True
        os.kill = lambda pid, sig: None if pid == gone else real_kill(pid, sig)
        assert not _alive(gone), "a /proc entry that vanished after kill(0)"
        os.kill = real_kill
        if real_own is not None:
            scope["_own_proc"] = real_own

        # Positive controls: a running process is alive; a killed child that
        # is not yet waited for (a zombie) and one that is reaped are not.
        assert _alive(os.getpid())
        child = subprocess.Popen(["sleep", "60"])
        try:
            assert _alive(child.pid)
            if own:  # a zombie is told only by our own /proc
                child.kill()
                give_up = time.monotonic() + 10
                while not _ended(child.pid) and time.monotonic() < give_up:
                    time.sleep(0.01)
                assert _ended(child.pid), "the child is a zombie"
                assert not _alive(child.pid), "a zombie has ended"
        finally:
            child.kill()
            child.wait()
        assert not _alive(child.pid), "a reaped child has ended"

        # Any other failure to read is retried once, then reported, never
        # read as alive.
        reads: list[int] = []

        def unreadable(pid: int) -> bytes:
            reads.append(pid)
            raise PermissionError(errno.EACCES, "denied")

        scope["_own_proc"] = lambda: True
        scope["_proc_stat"] = unreadable
        try:
            _alive(os.getpid())
        except AssertionError as error:
            assert "denied" in str(error), error
        else:
            raise AssertionError("an unreadable /proc entry was given an answer")
        assert reads == [os.getpid()] * 2, reads

        # A /proc that lists another PID namespace has no entry for a number
        # of ours, so a missing one says nothing there: kill(0) answers.
        def unlisted(pid: int) -> bytes:
            raise FileNotFoundError(errno.ENOENT, "not listed")

        scope["_proc_stat"] = unlisted
        assert not _alive(os.getpid()), "the race, with /proc our own"
        scope["_own_proc"] = lambda: False
        assert _alive(os.getpid()), "a foreign /proc"
    finally:
        os.kill = real_kill
        for name, value in (("_proc_stat", real_read), ("_own_proc", real_own)):
            if value is not None:
                scope[name] = value


def _fake_dart_setup(root: Path, script: list[dict]) -> tuple[Path, Path, Path, dict]:
    core = root / "core"
    (core / "test").mkdir(parents=True)
    (core / "test" / "a_test.dart").write_text("", encoding="utf-8")
    dart = root / "dart"
    dart.write_text(_FAKE_DART, encoding="utf-8")
    dart.chmod(0o755)
    state = root / "runs.json"
    # Not on GitHub Actions, whose job summary and annotations a fake suite's
    # failures must not reach when this runs there.
    env = {
        "FAKE_DART_STATE": str(state),
        "FAKE_DART_SCRIPT": json.dumps(script),
        "GITHUB_ACTIONS": "",
    }
    return core, dart, state, env


def _drive_core_coverage(
    script: list[dict], *, seen: list[dict] | None = None, **kwargs
) -> tuple[int, list[dict], str]:
    """Runs the core coverage driver against _FAKE_DART, each run following
    the next entry of [script]; returns its exit code, the runs, and output.
    The runs are also added to [seen], if given, however the driver ends."""
    driver = _core_coverage_driver()
    with tempfile.TemporaryDirectory() as tmp:
        core, dart, state, env = _fake_dart_setup(Path(tmp), script)
        saved = {k: os.environ.get(k) for k in env}
        os.environ.update(env)
        out = io.StringIO()
        raised = True
        try:
            with contextlib.redirect_stdout(out):
                code = driver.run(core, dart=str(dart), **kwargs)
            raised = False
        finally:
            for k, v in saved.items():
                if v is None:
                    os.environ.pop(k, None)
                else:
                    os.environ[k] = v
            runs = json.loads(state.read_text()) if state.exists() else []
            if seen is not None:
                seen.extend(runs)
            if raised:
                # No caller gets these runs back to end what they left.
                _end_runs(runs)
    return code, runs, out.getvalue()


def _end_runs(runs: list[dict]) -> None:
    """Kills each fake runner, and the `sleep` it started, that is still
    running, so a failed driver or assertion leaves nothing behind. Called
    on those failure paths, and where a test leaves a `sleep` running on
    purpose: on a passing path the rest are already gone, and their numbers
    may since belong to someone else's process. Where /proc is ours, a
    number is killed only if it still runs the same command line."""
    for run in runs:
        for pid, marker in ((run["pid"], b"--file-reporter=json:"), (run["child"], b"sleep\x00120\x00")):
            if pid is None or not _alive(pid):
                continue
            if sys.platform.startswith("linux") and _own_proc():
                try:
                    if marker not in Path("/proc", str(pid), "cmdline").read_bytes():
                        continue  # the number has been reused
                except OSError:
                    continue  # gone since
            with contextlib.suppress(ProcessLookupError):
                os.kill(pid, signal.SIGKILL)


def test_drive_core_coverage_ends_the_runners_leftovers_when_the_driver_raises() -> None:
    """A driver that raises returns no runs to its caller, so a caller's own
    cleanup cannot reach the fake runner's `sleep 120`: the helper ends it."""
    if os.name != "posix":
        return
    real_killpg = os.killpg

    def explode(pgid: int, sig: int) -> None:
        raise RuntimeError("the driver broke")

    seen: list[dict] = []
    os.killpg = explode
    try:
        try:
            _drive_core_coverage([{"child": True}], seen=seen, grace=3, deadline=60)
        except RuntimeError:
            pass
        else:
            raise AssertionError("the driver was made to raise")
    finally:
        os.killpg = real_killpg
    try:
        (run,) = seen
        give_up = time.monotonic() + 10
        while (alive := _alive(run["child"])) and time.monotonic() < give_up:
            time.sleep(0.1)
        assert not alive, "the fake runner's child outlived a driver that raised"
    except BaseException:
        _end_runs(seen)
        raise


def test_core_coverage_driver_forwards_jobs_to_dart_test() -> None:
    """CI runs the core suite through this driver with no `-j` of its own
    (`_checks.yml`), so the driver's own `-j` is what pins core-test
    concurrency there (CS-09 T1). Dropping it left every test green."""
    if os.name != "posix":
        return  # the fake runner is a shebang script
    driver = _core_coverage_driver()
    code, runs, _ = _drive_core_coverage([{}], grace=3, jobs=3)
    assert code == 0
    (only,) = runs
    command = only["argv"]
    jobs_at = command.index("-j")
    assert command[jobs_at + 1] == "3", command
    assert "--coverage-path=coverage/lcov.info" in command, command
    assert only["tz"] == driver.CORE_TEST_TZ, only["tz"]
    assert only["path"] == os.environ.get("PATH"), "the rest of the environment is kept"

    seen: list[int] = []
    driver.run = lambda core_dir=None, jobs=None: seen.append(jobs) or 0
    assert driver.main(["-j", "3"]) == 0
    assert driver.main([]) == 0
    assert seen == [3, driver.DEFAULT_JOBS]


def test_core_coverage_driver_reruns_after_a_dropped_load_that_hangs() -> None:
    """The failure #2702 met on CI: a file fails to load because the VM
    service connection dropped, and the runner never exits. The driver stops
    it, and everything it started, as soon as its report is done rather than
    after the grace, and runs the suite again; that run decides the result."""
    if os.name != "posix":
        return
    runs: list[dict] = []
    try:
        code, _, out = _drive_core_coverage(
            [{"fail": [_DROP], "hang": True, "child": True}, {}],
            seen=runs,
            grace=60,
            deadline=120,
        )
        assert code == 0, out
        assert len(runs) == 2, runs
        assert "did not exit" not in out, out
        assert "stopping it now" in out, out
        assert "test/b_test.dart" in out, out
        assert not _alive(runs[0]["pid"]), "the hung runner is stopped"
        assert not _alive(runs[0]["child"]), "and so is what it started"
        assert not runs[1]["stale_coverage"], "the rerun starts without the first run's LCOV"
    except BaseException:
        _end_runs(runs)  # what a failed assertion would leave
        raise


def test_core_coverage_driver_leaves_nothing_running_after_a_clean_run() -> None:
    """A runner that exits but leaves a process behind in its group would
    keep the step's output open; the driver ends it."""
    if os.name != "posix":
        return
    runs: list[dict] = []
    try:
        code, _, out = _drive_core_coverage([{"child": True}], seen=runs, grace=3, deadline=60)
        assert code == 0, out
        give_up = time.monotonic() + 10
        # The reading that ends the loop is the one asserted, so a process that
        # has ended is not asked about again.
        while (alive := _alive(runs[0]["child"])) and time.monotonic() < give_up:
            time.sleep(0.1)
        assert not alive, "the runner's leftover process is ended"
    except BaseException:
        _end_runs(runs)
        raise


def test_core_coverage_driver_signals_the_group_before_reaping_its_leader() -> None:
    """The runner's group id is the runner's own pid. Once the driver has
    reaped the runner, an empty group's id is free for the kernel to hand to
    an unrelated group, which a later killpg would then kill. So the leftovers
    are signalled while the runner is still an unreaped zombie, which keeps
    the id reserved. Linux only: elsewhere the driver reaps first."""
    if not sys.platform.startswith("linux"):
        return
    real_killpg = os.killpg
    unreaped: list[bool] = []

    def check(pgid: int, sig: int) -> None:
        try:
            unreaped.append(
                os.waitid(os.P_PID, pgid, os.WEXITED | os.WNOHANG | os.WNOWAIT) is not None
            )
        except ChildProcessError:
            unreaped.append(False)  # already reaped
        real_killpg(pgid, sig)

    runs: list[dict] = []
    os.killpg = check
    try:
        code, _, out = _drive_core_coverage(
            [{"child": True}], seen=runs, grace=3, deadline=60
        )
        assert code == 0, out
        assert unreaped == [True], unreaped
        unreaped.clear()
        code, _, out = _drive_core_coverage(
            [{"fail": [("test/c_test.dart: fails", "boom")]}], seen=runs, grace=3, deadline=60
        )
        assert code == 1, "the runner's own exit code is still the step's"
        assert unreaped == [True], unreaped
    except BaseException:
        os.killpg = real_killpg
        _end_runs(runs)
        raise
    finally:
        os.killpg = real_killpg


def test_core_coverage_driver_finishes_when_sigchld_is_ignored() -> None:
    """A driver started with SIGCHLD ignored cannot wait for its runner
    without reaping it (the kernel already has), so it falls back to poll()
    rather than failing the step with a traceback. poll() then reads the exit
    status as 0, as it did before the driver waited without reaping."""
    if not sys.platform.startswith("linux"):
        return
    runs: list[dict] = []
    previous = signal.signal(signal.SIGCHLD, signal.SIG_IGN)
    try:
        # A clean run starts no `sleep`, and the kernel reaps the runner.
        code, _, out = _drive_core_coverage([{}], seen=runs, grace=3, deadline=60)
    finally:
        signal.signal(signal.SIGCHLD, previous)
    assert code == 0, out
    assert len(runs) == 1, runs


def test_core_coverage_driver_reports_a_failure_to_end_leftovers() -> None:
    """After a clean run the driver ends what the runner left in its group. A
    group already gone (ESRCH) says nothing; any other failure to kill it is
    named, as the leftovers would keep the step's output open."""
    if os.name != "posix":
        return
    real_killpg = os.killpg
    for error, named in ((ProcessLookupError(errno.ESRCH, "gone"), False),
                         (PermissionError(errno.EPERM, "not permitted"), True)):
        def refuse(pgid: int, sig: int, error=error) -> None:
            raise error

        os.killpg = refuse
        runs: list[dict] = []
        try:
            code, _, out = _drive_core_coverage([{"child": True}], seen=runs, grace=3, deadline=60)
        finally:
            os.killpg = real_killpg
            _end_runs(runs)
        assert code == 0, out
        named = named and sys.platform.startswith("linux")
        assert ("could not end what dart test left running" in out) == named, out
        if named:
            assert "not permitted" in out, out


def test_core_coverage_driver_fails_when_the_load_drops_in_every_run() -> None:
    if os.name != "posix":
        return
    driver = _core_coverage_driver()
    code, runs, out = _drive_core_coverage([{"fail": [_DROP]}], grace=3, deadline=60)
    assert code != 0
    assert len(runs) == driver.MAX_RUNS, runs
    assert f"dropped in all {driver.MAX_RUNS} runs" in out, out
    # The last run decided the step, so it is the one named.
    assert out.count("---- failing tests (") == 1, out


def test_core_coverage_driver_reruns_until_a_run_has_no_drop() -> None:
    """On CI a rerun dropped a file of its own about as often as a first run
    did (#2702), so one rerun is not enough: the driver keeps going, within
    MAX_RUNS, while each run's only failures are drops."""
    if os.name != "posix":
        return
    driver = _core_coverage_driver()
    assert driver.MAX_RUNS >= 3, driver.MAX_RUNS
    code, runs, out = _drive_core_coverage(
        [{"fail": [_DROP]}, {"fail": [_DROP, _RESET]}, {}], grace=3, deadline=60
    )
    assert code == 0, out
    assert len(runs) == 3, runs


def test_core_coverage_driver_reruns_after_a_connection_reset() -> None:
    """A dropped connection can also read "Connection reset by peer"."""
    if os.name != "posix":
        return
    code, runs, out = _drive_core_coverage([{"fail": [_RESET]}, {}], grace=3, deadline=60)
    assert code == 0, out
    assert len(runs) == 2, runs
    assert "test/g_test.dart" in out, out


def test_core_coverage_driver_stops_rerunning_at_a_real_failure() -> None:
    """A rerun that fails for any other reason decides the step at once."""
    if os.name != "posix":
        return
    failing = ("test/c_test.dart: adds", "Expected: 2 Actual: 3")
    code, runs, out = _drive_core_coverage(
        [{"fail": [_DROP]}, {"fail": [failing]}, {}], grace=3, deadline=60
    )
    assert code != 0, out
    assert len(runs) == 2, runs


def test_core_coverage_driver_never_reruns_a_real_failure() -> None:
    """A failed test, a test that errors after passing, or a load failure
    with any other cause fails the step at once, even beside a dropped
    connection; so does a group's setUpAll that a group named "loading ..."
    makes look like a file's load test, even when its error reads like a
    drop."""
    if os.name != "posix":
        return
    failing = ("test/c_test.dart: adds", "Expected: 2 Actual: 3")
    other_load = ("loading test/d_test.dart", 'Failed to load "test/d_test.dart": syntax')
    lookalike = (
        "loading screen (setUpAll)",
        "HttpException: Connection closed before full header was received",
    )
    # Worded exactly like a drop, so only its group gives it away.
    grouped_drop = ("loading screen (setUpAll)", _DROP[1])
    # Outside every group and worded like a drop, but not named as a load test.
    misnamed = ("test/e_test.dart: top level", _DROP[1], [])
    # A load test whose error names the drop but is not a load failure.
    unprefixed = ("loading test/f_test.dart", "HttpException: " + _DROP[1], [])
    for step in (
        {"fail": [failing]},
        {"fail": [_DROP, failing]},
        {"fail": [other_load]},
        {"fail": [_DROP, other_load]},
        {"fail": [lookalike]},
        {"fail": [grouped_drop]},
        {"fail": [misnamed]},
        {"fail": [unprefixed]},
        {"fail": [_DROP], "late_error": "Bad state: timer still pending"},
    ):
        code, runs, out = _drive_core_coverage([step, {}], grace=3, deadline=60)
        assert code != 0, step
        assert len(runs) == 1, (step, runs)


def test_core_coverage_driver_names_the_tests_that_decided_it() -> None:
    """A failed core run ends with the list of its failing tests, and a run
    retried for a dropped connection does not: no test failed in it."""
    if os.name != "posix":
        return
    failing = ("test/c_test.dart: adds", "Expected: 2 Actual: 3")
    code, _runs, out = _drive_core_coverage([{"fail": [failing]}, {}], grace=3, deadline=60)
    assert code != 0, out
    assert "---- failing tests (1) ----" in out and "test/c_test.dart: adds" in out, out
    assert out.rstrip().endswith("---- end of failing tests ----"), out

    code, runs, out = _drive_core_coverage([{"fail": [_DROP]}, {}], grace=3, deadline=60)
    assert code == 0 and len(runs) == 2, (code, runs, out)
    assert "---- failing tests" not in out, out


def test_app_wrapper_names_the_tests_that_failed() -> None:
    """`flutter test` is asked for a JSON report, and a failed run ends with
    its failing tests named; a passing one prints nothing more."""
    sys.path.insert(0, str(ROOT / "tools" / "ci"))
    import run_app_tests_with_coverage as wrapper

    def run_with(events: list[dict], returncode: int) -> tuple[int, list[str], str]:
        seen: list[list[str]] = []

        def runner(command, **_kwargs):
            seen.append(command)
            report = next(a for a in command if a.startswith("--file-reporter=json:"))
            Path(report.split(":", 1)[1]).write_text(
                "\n".join(json.dumps(e) for e in events), encoding="utf-8"
            )
            return subprocess.CompletedProcess(command, returncode)

        out = io.StringIO()
        saved = os.environ.get("GITHUB_ACTIONS")
        os.environ["GITHUB_ACTIONS"] = ""  # a fake failure is not CI's to show
        try:
            with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(out):
                code = wrapper.run(Path(tmp), jobs=2, runner=runner)
        finally:
            if saved is None:
                os.environ.pop("GITHUB_ACTIONS", None)
            else:
                os.environ["GITHUB_ACTIONS"] = saved
        return code, seen[0], out.getvalue()

    events = [
        {"type": "suite", "suite": {"id": 0, "path": "/x/test/a_test.dart"}},
        {"type": "testStart", "test": {"id": 1, "name": "g fails", "suiteID": 0, "groupIDs": [9]}},
        {"type": "error", "testID": 1, "error": "Expected: <3>\n  Actual: <2>"},
        {"type": "testDone", "testID": 1, "result": "failure"},
        {"type": "done", "success": False},
    ]
    code, command, out = run_with(events, 1)
    assert code == 1 and "--coverage" in command and "--concurrency=2" in command, command
    assert "---- failing tests (1) ----" in out and "g fails" in out, out
    code, _command, out = run_with([{"type": "done", "success": True}], 0)
    assert code == 0 and out == "", (code, out)


def test_core_coverage_driver_stops_a_run_that_never_finishes() -> None:
    """A run that hangs without a dropped connection is stopped at the
    deadline and fails, rather than holding the job for hours; a clean report
    from a run that then hangs fails too, as its coverage may be unwritten."""
    if os.name != "posix":
        return
    for step in ({"fail": [_DROP], "hang": True, "no_done": True}, {"hang": True}):
        code, runs, out = _drive_core_coverage([step, {}], grace=1, deadline=15)
        assert code != 0, (step, out)
        assert len(runs) == 1, (step, runs)
        # The grace, not the deadline, stops a run whose report is done.
        reason = "did not exit" if "no_done" not in step else "was still running"
        assert reason in out, (step, out)


def test_core_coverage_driver_lets_a_clean_run_finish_after_done() -> None:
    """Only a run whose failures are all drops is stopped once its report is
    done; a clean run that takes a while to exit (writing its LCOV) is left
    to finish within the grace."""
    if os.name != "posix":
        return
    code, runs, out = _drive_core_coverage([{"linger": 4}], grace=60, deadline=120)
    assert code == 0, out
    assert len(runs) == 1, runs
    assert "stopping it now" not in out, out


def test_core_coverage_driver_stops_the_runner_when_interrupted() -> None:
    """The runner has a session of its own, so a signal sent to the driver's
    process group (Ctrl-C at a terminal, a closed terminal's SIGHUP, a CI
    cancel's SIGTERM) does not reach it: the driver must stop it on its way
    out, or a hung `dart test` outlives it. On Linux the runner dies with the
    driver even when the driver is killed outright (SIGKILL)."""
    if os.name != "posix":
        return
    driver_path = Path(__file__).resolve().parent / "ci" / "run_core_tests_with_coverage.py"
    signals = [signal.SIGINT, signal.SIGTERM, signal.SIGHUP]
    if sys.platform.startswith("linux"):
        signals.append(signal.SIGKILL)
    for sig in signals:
        with tempfile.TemporaryDirectory() as tmp:
            core, dart, state, env = _fake_dart_setup(Path(tmp), [{"hang": True, "child": True}])
            code = (
                "import importlib.util, sys, signal\n"
                # Python sets this at start-up, but not in a process started
                # with SIGINT ignored, as `&` in a script starts one.
                "signal.signal(signal.SIGINT, signal.default_int_handler)\n"
                f"spec = importlib.util.spec_from_file_location('d', {str(driver_path)!r})\n"
                "m = importlib.util.module_from_spec(spec); sys.modules['d'] = m\n"
                "spec.loader.exec_module(m)\n"
                "run = m.run\n"
                f"m.run = lambda jobs: run(__import__('pathlib').Path({str(core)!r}),"
                f" jobs, dart={str(dart)!r}, deadline=600, grace=600)\n"
                "m.main([])\n"
            )
            proc = subprocess.Popen(
                [sys.executable, "-c", code],
                # A driver killed outright cannot remove its report's
                # directory, so it makes it inside this test's own.
                env={**os.environ, **env, "TMPDIR": tmp},
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            try:
                give_up = time.monotonic() + 30
                while not state.exists() and time.monotonic() < give_up:
                    time.sleep(0.1)
                assert state.exists(), "the fake runner started"
                (run,) = json.loads(state.read_text())
                proc.send_signal(sig)
                proc.wait(timeout=30)
                give_up = time.monotonic() + 10
                tied = [run["pid"]] if sig == signal.SIGKILL else [run["pid"], run["child"]]
                while any(map(_alive, tied)) and time.monotonic() < give_up:
                    time.sleep(0.1)
                assert not _alive(run["pid"]), (sig, "runner outlived the driver")
                if sig == signal.SIGKILL:
                    # Only the runner itself is tied to the driver's death.
                    _end_runs([{"pid": None, "child": run["child"]}])
                else:
                    assert not _alive(run["child"]), (sig, "its child outlived the driver")
            except BaseException:
                # The driver (deadline 600 s), the hung runner and its child.
                proc.kill()
                proc.wait()
                _end_runs(json.loads(state.read_text()) if state.exists() else [])
                raise


def main() -> int:
    tests = [value for name, value in sorted(globals().items()) if name.startswith("test_")]
    for test in tests:
        test()
    print(f"OK: {len(tests)} preflight tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
