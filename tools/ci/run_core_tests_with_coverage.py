#!/usr/bin/env python3
"""Run compendium_core tests and produce CI-equivalent LCOV output when tests exist.

Runs the suite with ``TZ`` set to ``CORE_TEST_TZ``, the zone the app suite
runs in (``APP_TEST_TZ`` in ``run_app_tests_with_coverage.py`` says why, and
``tools/test_preflight.py`` holds the two equal). Core has local-date defaults
of its own, such as the calendar feed's ``toLocal``, which a UTC+0 runner
cannot tell from UTC. ``test/test_zone_test.dart`` fails if the zone did not
take effect.

With coverage on, ``dart test`` connects to each test file's VM service, and
from Flutter 3.50 (``test`` 1.32) that connection sometimes drops while a file
loads: the file fails with one of ``LOAD_DROP_MESSAGES`` before any of its
tests run, and the runner then never exits (#2702; dart-lang/native#3738). So
the run is watched: once the runner reports it is done, it gets
``EXIT_GRACE_SECONDS`` to exit and is then stopped; it is stopped regardless
after ``DEADLINE_SECONDS``. A run whose report is done and whose only failures
are such drops is stopped at once, without the grace: its result is already
decided (the suite runs again, or after ``MAX_RUNS`` runs the step fails), and a
hung runner may never have written its LCOV.

When the only failures are files that failed to load with a drop, the whole
suite runs again, coverage included, up to ``MAX_RUNS`` runs in all, and the
last run's result is the step's. The dropped files are not rerun by
themselves: every drop seen on CI hung its runner, so that run's LCOV cannot be
merged with theirs. A failed test (one that errors after passing included), any
other load error, or a drop in every one of the ``MAX_RUNS`` runs fails the
step.

The runner has a process group of its own, so that stopping it reaches every
process it started; a signal sent to the driver's group therefore no longer
reaches it. On SIGINT, SIGTERM or SIGHUP the driver stops the runner before it
exits. On Linux the runner is also killed if the driver dies some other way
(SIGKILL), though anything it started may then be left. On Windows only the
runner's own process tree is ended, through ``taskkill``.

The run that decides the step's result ends by naming its failing tests
(``failing_tests.summarise``), in a bounded block that is also an annotation
on the run; a run retried for a drop is not summarised, as no test failed in it.

CI wraps this script in ``retry_transient.sh``, which reruns all of it after a
failed download; each of those attempts can run the suite up to ``MAX_RUNS``
times here.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import failing_tests  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[2]
CORE_DIR = REPO_ROOT / "packages" / "compendium_core"
DEFAULT_JOBS = 4
CORE_TEST_TZ = "Pacific/Honolulu"

# How a file's load fails when its VM service connection drops: both seen on
# CI with the runner's own uri, ".../ws", after them.
LOAD_DROP_MESSAGES = (
    "Connection closed before full header was received",
    "Connection reset by peer",
)
# A drop hit about half the runs sampled on CI on 2026-12-13, retries included.
MAX_RUNS = 4
# A clean run takes about 7 minutes on a CI runner.
DEADLINE_SECONDS = 30 * 60
# Writing the LCOV after the last test takes seconds; the hang never ends.
EXIT_GRACE_SECONDS = 180
POLL_SECONDS = 1.0


@dataclass
class Outcome:
    """What one ``dart test`` run did, read from its JSON report."""

    returncode: int
    done: bool = False
    stopped: bool = False
    # Each test that failed or reported an error, by name ("loading <file>"
    # for a file that did not load), with its error messages and whether it
    # is a file's load test (one outside every group).
    failures: dict[str, tuple[bool, list[str]]] = field(default_factory=dict)
    # The lines that name the failing tests (tools/ci/failing_tests.py), for
    # the run that decides the step's result; empty for a run that passed.
    summary: list[str] = field(default_factory=list)

    def load_drops(self) -> list[str]:
        """The files that failed only by losing the VM service connection
        while loading, or [] if any other failure (or none) is in the run."""
        if not self.done or not self.failures:
            return []
        files = []
        for name, (is_load, errors) in self.failures.items():
            if not is_load or not name.startswith("loading ") or not errors:
                return []
            if not all(
                error.startswith('Failed to load "')
                and any(message in error for message in LOAD_DROP_MESSAGES)
                for error in errors
            ):
                return []
            files.append(name[len("loading ") :])
        return files


def read_report(report: Path) -> tuple[bool, dict[str, tuple[bool, list[str]]]]:
    """Whether the JSON report has its final ``done`` event, and each test
    that failed or reported an error (a test can error after it passed), with
    whether it is a load test and its errors."""
    read = failing_tests.read_report(report)
    return read.done, {
        failure.name: (failure.is_load, failure.errors) for failure in read.failures
    }


def _stop(process: subprocess.Popen) -> None:
    """Stop the runner and every process it started (the test VMs and the
    coverage service), which would otherwise keep the step's output open."""
    if os.name == "posix":
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    else:
        # `dart` resolves to dart.bat: kill() would end only cmd.exe.
        subprocess.run(
            ["taskkill", "/T", "/F", "/PID", str(process.pid)],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    try:
        process.wait(timeout=60)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()


def _die_with_parent() -> None:
    """In the runner, before exec: be killed if the driver dies, however it
    dies (prctl PR_SET_PDEATHSIG), as its own group no longer shares the
    driver's fate."""
    import ctypes

    libc = ctypes.CDLL(None, use_errno=True)
    libc.prctl(1, signal.SIGKILL)  # 1 is PR_SET_PDEATHSIG


def run_once(
    command: list[str],
    core_dir: Path,
    env: dict[str, str],
    report: Path,
    *,
    deadline: float = DEADLINE_SECONDS,
    grace: float = EXIT_GRACE_SECONDS,
) -> Outcome:
    coverage_dir = core_dir / "coverage"
    if coverage_dir.exists():
        shutil.rmtree(coverage_dir)
    report.unlink(missing_ok=True)
    full = [*command, f"--file-reporter=json:{report}"]
    process = subprocess.Popen(
        full,
        cwd=core_dir,
        env=env,
        start_new_session=os.name == "posix",
        preexec_fn=_die_with_parent if sys.platform.startswith("linux") else None,
    )
    started = time.monotonic()
    try:
        stopped = _watch(process, report, started, deadline=deadline, grace=grace)
    except BaseException:
        # Ctrl-C, SIGTERM or SIGHUP: the runner has its own session, so the
        # signal did not reach it.
        _stop(process)
        raise
    if not stopped and os.name == "posix":
        # Anything the runner left behind in its group. On Linux the runner is
        # still an unreaped zombie here (`_exited`), so its pid, the group's
        # id, cannot yet have been handed to another group. Elsewhere it has
        # been reaped, and an empty group's id may already be reused.
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass  # it left nothing (on Linux the zombie runner still answers)
        except OSError as error:
            # Leftovers keep the step's output open; say why they may hang it.
            # Only on Linux, where a group of zombies still takes the signal
            # (macOS may refuse it with EPERM).
            if sys.platform.startswith("linux"):
                print(
                    f"::warning::could not end what dart test left running: {error}",
                    flush=True,
                )
    process.wait()  # reaps the runner, if `_exited` left it unreaped
    read = failing_tests.read_report(report)
    returncode = process.returncode
    if stopped and returncode == 0:
        returncode = 1
    return Outcome(
        returncode=returncode,
        done=read.done,
        stopped=stopped,
        failures={f.name: (f.is_load, f.errors) for f in read.failures},
        summary=failing_tests.summarise(read, returncode, core_dir),
    )


def _exited(process: subprocess.Popen) -> bool:
    """Whether the runner has exited. On Linux it is left unreaped (WNOWAIT),
    so that its pid stays reserved, and with it the id of its process group,
    until `run_once` has signalled the group: once reaped, an empty group's id
    is free for the kernel to give to an unrelated group. Linux only, the
    platform CI runs this on and the tests prove it on; elsewhere the runner is
    reaped as it is found to have exited, as before."""
    if sys.platform.startswith("linux"):
        flags = os.WEXITED | os.WNOHANG | os.WNOWAIT
        try:
            return os.waitid(os.P_PID, process.pid, flags) is not None
        except ChildProcessError:
            # Not waitable: the driver inherited SIGCHLD ignored, so the kernel
            # reaped the runner itself. poll() reads that as an exit with status
            # 0, as before; the group's id is then as unreserved as off Linux.
            pass
    return process.poll() is not None


def _watch(
    process: subprocess.Popen,
    report: Path,
    started: float,
    *,
    deadline: float,
    grace: float,
) -> bool:
    """Waits for the runner to exit; stops it and returns True at a limit,
    or as soon as its report is done with nothing but dropped loads."""
    done_at: float | None = None
    while not _exited(process):
        now = time.monotonic()
        if done_at is None:
            done, failures = read_report(report)
            if done:
                done_at = now
                drops = Outcome(0, done=True, failures=failures).load_drops()
                if drops:
                    print(
                        "::warning::dart test reported a dropped VM service "
                        "connection; stopping it now, as its result is already decided.",
                        flush=True,
                    )
                    _stop(process)
                    return True
        if done_at is not None and now - done_at > grace:
            reason = f"did not exit {grace:.0f}s after reporting it was done"
        elif now - started > deadline:
            reason = f"was still running after {deadline:.0f}s"
        else:
            time.sleep(POLL_SECONDS)
            continue
        print(f"::error::dart test {reason}; stopping it.", flush=True)
        _stop(process)
        return True
    return False


def run(
    core_dir: Path = CORE_DIR,
    jobs: int = DEFAULT_JOBS,
    *,
    dart: str | None = None,
    deadline: float = DEADLINE_SECONDS,
    grace: float = EXIT_GRACE_SECONDS,
) -> int:
    if not any((core_dir / "test").rglob("*_test.dart")):
        print("No tests yet; skipping coverage.")
        return 0

    # which() applies PATHEXT, so Windows resolves the dart.bat shim.
    dart = dart or shutil.which("dart") or "dart"
    # One pass: `dart test` writes the LCOV itself, so there is no separate
    # (and unpinned) `coverage` package to activate and format with.
    command = [dart, "test", "-j", str(jobs), "--coverage-path=coverage/lcov.info"]
    env = {**os.environ, "TZ": CORE_TEST_TZ}
    # A stopped runner on Windows can still hold the report open briefly.
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        report = Path(tmp) / "report.json"
        for attempt in range(1, MAX_RUNS + 1):
            outcome = run_once(
                command, core_dir, env, report, deadline=deadline, grace=grace
            )
            drops = outcome.load_drops()
            if not drops:
                failing_tests.emit(outcome.summary)
                return outcome.returncode
            if attempt == MAX_RUNS:
                break
            print(
                "::warning::These test files failed to load because the test "
                "VM's service connection dropped, before any of their tests ran: "
                + ", ".join(drops)
                + f". No test failed. Running the whole suite again (run "
                f"{attempt + 1} of at most {MAX_RUNS}; #2702).",
                flush=True,
            )
        print(
            f"::error::The test VM's service connection dropped in all {MAX_RUNS} "
            "runs, so the step fails. Last run's drops: " + ", ".join(drops),
            flush=True,
        )
        failing_tests.emit(outcome.summary)
        return outcome.returncode or 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "-j",
        "--jobs",
        type=int,
        default=DEFAULT_JOBS,
        help=f"concurrent test processes (default {DEFAULT_JOBS})",
    )
    args = parser.parse_args(argv)
    if args.jobs < 1:
        parser.error("--jobs must be at least 1")
    for name in ("SIGTERM", "SIGHUP"):
        if hasattr(signal, name):
            # As Ctrl-C does, so the runner is stopped on the way out.
            signal.signal(getattr(signal, name), _raise_interrupt)
    return run(jobs=args.jobs)


def _raise_interrupt(signum, frame) -> None:
    raise KeyboardInterrupt


if __name__ == "__main__":
    sys.exit(main())
