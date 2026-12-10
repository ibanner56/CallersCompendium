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
loads: the file fails with ``LOAD_DROP_MESSAGE`` before any of its tests run,
and the runner then never exits (#2702; dart-lang/native#3738). So the run is
watched: once the runner reports it is done, it gets ``EXIT_GRACE_SECONDS`` to
exit and is then stopped; it is stopped regardless after ``DEADLINE_SECONDS``.
When the only failures are files that failed to load with that message, the
whole suite runs once more, coverage included, and that run's result is the
step's. A failed test, any other load error, or the same drop twice fails the
step as before.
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

REPO_ROOT = Path(__file__).resolve().parents[2]
CORE_DIR = REPO_ROOT / "packages" / "compendium_core"
DEFAULT_JOBS = 4
CORE_TEST_TZ = "Pacific/Honolulu"

LOAD_DROP_MESSAGE = "Connection closed before full header was received"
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
    # Name of each failed test ("loading <file>" for a file that did not load)
    # and the error messages reported for it.
    failures: dict[str, list[str]] = field(default_factory=dict)

    def load_drops(self) -> list[str]:
        """The files that failed only by losing the VM service connection
        while loading, or [] if any other failure (or none) is in the run."""
        if not self.done or not self.failures:
            return []
        files = []
        for name, errors in self.failures.items():
            if not name.startswith("loading ") or not errors:
                return []
            if not all(LOAD_DROP_MESSAGE in error for error in errors):
                return []
            files.append(name[len("loading ") :])
        return files


def read_report(report: Path) -> tuple[bool, dict[str, list[str]]]:
    """Whether the JSON report has its final ``done`` event, and the failed
    tests with their errors."""
    names: dict[int, str] = {}
    errors: dict[int, list[str]] = {}
    failed: list[int] = []
    done = False
    if not report.exists():
        return False, {}
    for line in report.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue  # the last line can be half written while the run goes on
        kind = event.get("type")
        if kind == "testStart":
            names[event["test"]["id"]] = event["test"]["name"]
        elif kind == "error":
            errors.setdefault(event["testID"], []).append(event.get("error", ""))
        elif kind == "testDone" and event.get("result") != "success":
            failed.append(event["testID"])
        elif kind == "done":
            done = True
    failures = {names.get(i, f"test {i}"): errors.get(i, []) for i in failed}
    return done, failures


def _stop(process: subprocess.Popen) -> None:
    """Stop the runner and every process it started (the test VMs and the
    coverage service), which would otherwise keep the step's output open."""
    try:
        if os.name == "posix":
            os.killpg(process.pid, signal.SIGKILL)
        else:
            process.kill()
    except ProcessLookupError:
        pass
    process.wait()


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
        full, cwd=core_dir, env=env, start_new_session=os.name == "posix"
    )
    started = time.monotonic()
    done_at: float | None = None
    stopped = False
    while process.poll() is None:
        now = time.monotonic()
        if done_at is None and read_report(report)[0]:
            done_at = now
        if done_at is not None and now - done_at > grace:
            reason = f"did not exit {grace:.0f}s after reporting it was done"
        elif now - started > deadline:
            reason = f"was still running after {deadline:.0f}s"
        else:
            time.sleep(POLL_SECONDS)
            continue
        print(f"::error::dart test {reason}; stopping it.", flush=True)
        _stop(process)
        stopped = True
        break
    done, failures = read_report(report)
    returncode = process.returncode
    if stopped and returncode == 0:
        returncode = 1
    return Outcome(returncode=returncode, done=done, stopped=stopped, failures=failures)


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
    with tempfile.TemporaryDirectory() as tmp:
        report = Path(tmp) / "report.json"
        outcome = run_once(command, core_dir, env, report, deadline=deadline, grace=grace)
        drops = outcome.load_drops()
        if not drops:
            return outcome.returncode
        print(
            "::warning::These test files failed to load because the test VM's "
            f"service connection dropped ({LOAD_DROP_MESSAGE!r}), before any of "
            "their tests ran: "
            + ", ".join(drops)
            + ". No test failed. Running the whole suite once more (#2702).",
            flush=True,
        )
        retry = run_once(command, core_dir, env, report, deadline=deadline, grace=grace)
        if retry.load_drops():
            print(
                "::error::The test VM's service connection dropped again on the "
                "second run: " + ", ".join(retry.load_drops()),
                flush=True,
            )
        return retry.returncode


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
    return run(jobs=args.jobs)


if __name__ == "__main__":
    sys.exit(main())
