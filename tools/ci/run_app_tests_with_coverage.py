#!/usr/bin/env python3
"""Run the Flutter app's tests with coverage, for ``check_app_coverage.py``.

Deletes a stale ``app/coverage/`` first, as ``run_core_tests_with_coverage.py``
does. A report left by an earlier run would otherwise satisfy the floor check
when this run died before writing its own (``flutter test`` exits non-zero then,
but a caller that ignored the status would read the old file).

Usage:
    run_app_tests_with_coverage.py [-j JOBS]

Runs the suite with ``TZ`` set to ``APP_TEST_TZ``, a zone behind UTC. A
local-date rule (a backup's file name, a gig's day) and a UTC one agree in a
UTC+0 zone, which is where CI runners sit, so a test there cannot tell a
regression to UTC from the fix (#2700). Hawaii has no daylight saving, so the
offset is the same whatever the date. Dart reads ``TZ`` on Linux and macOS;
Windows takes its zone from the system and ignores it. An unknown zone, or a
host with no time-zone database, silently means UTC;
``app/test/test_zone_test.dart`` fails then.

Needs ``flutter`` on PATH (``fvm exec`` supplies the pinned one locally; the CI
job's flutter-action supplies it there). Exits with ``flutter test``'s status,
after naming the tests that failed (``failing_tests.py``).
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import failing_tests  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[2]
APP_DIR = REPO_ROOT / "app"
DEFAULT_JOBS = 4
# A zone behind UTC with no daylight saving: see the module docstring.
APP_TEST_TZ = "Pacific/Honolulu"


def run(app_dir: Path = APP_DIR, jobs: int = DEFAULT_JOBS, runner=subprocess.run) -> int:
    coverage_dir = app_dir / "coverage"
    if coverage_dir.exists():
        shutil.rmtree(coverage_dir)
    # which() applies PATHEXT, so Windows resolves the flutter.bat shim.
    flutter = shutil.which("flutter") or "flutter"
    env = {**os.environ, "TZ": APP_TEST_TZ}
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        report = Path(tmp) / "report.json"
        command = [
            flutter,
            "test",
            f"--concurrency={jobs}",
            "--coverage",
            f"--file-reporter=json:{report}",
        ]
        returncode = runner(command, cwd=app_dir, check=False, env=env).returncode
        failing_tests.emit(
            failing_tests.summarise(failing_tests.read_report(report), returncode, app_dir)
        )
    return returncode


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("-j", "--jobs", type=int, default=DEFAULT_JOBS, help=f"test concurrency (default {DEFAULT_JOBS})")
    args = parser.parse_args(argv)
    if args.jobs < 1:
        parser.error("--jobs must be at least 1")
    return run(jobs=args.jobs)


if __name__ == "__main__":
    sys.exit(main())
