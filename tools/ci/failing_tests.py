#!/usr/bin/env python3
"""Run a `dart test` or `flutter test` command and name the tests that failed.

Usage:
    failing_tests.py [--] <dart|flutter> test [args...]

A failed run's own output is the whole suite's log with the failures somewhere
inside it; neither `dart test` nor `flutter test` lists them again at the end.
A person or an agent reading a red run then reran test files to find which
tests had failed. This wrapper asks the runner for its JSON report as well
(``--file-reporter=json:FILE``, which leaves the console output as it was),
and after the run prints the failing tests grouped by file, between
``SUMMARY_START`` and ``SUMMARY_END``:

    ---- failing tests (2) ----
    test/foo_test.dart
      Foo bar returns the total
        Expected: <3> Actual: <2>
    test/baz_test.dart
      loading test/baz_test.dart
        Failed to load "test/baz_test.dart": ...
    ---- end of failing tests ----

The block is last, so it is the part of a log a tail shows, and
``tools/preflight.py`` keeps it whole when it cuts a long failed step down.

On GitHub Actions the same list is also an ``::error::`` annotation on the run
and is appended to the job summary.

A run that fails with no failing test in the report (an analyzer error, a
crash, a runner that was killed) says so instead of printing an empty list, and
names the tests that had started and not finished: a hung or killed run is
usually in one of them.

The runner's exit status is this script's. ``read_report`` and ``summarise``
are also used by ``run_core_tests_with_coverage.py``, which reads its report
itself. Tests: tools/ci/test_failing_tests.py.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
from collections.abc import Mapping, Sequence
from dataclasses import dataclass, field
from pathlib import Path

SUMMARY_START = "---- failing tests ({count}) ----"
SUMMARY_END = "---- end of failing tests ----"
# The line that opens a summary, whatever its count: what a reader of a log
# (tools/preflight.py) looks for.
SUMMARY_START_PREFIX = "---- failing tests ("

# A summary lists at most this many tests; the rest are counted. Past it the
# list is no longer something to read, and a run this broken has its cause in
# the first few.
MAX_TESTS_SHOWN = 40
# Of one failure's error message, the first lines, cut at this many characters.
ERROR_LINES = 2
ERROR_CHARS = 200
# GitHub shows an annotation's message in full on the run's summary page, but
# the log line that carries it should stay bounded.
ANNOTATION_TESTS = 20


@dataclass
class Failure:
    """One test that failed or reported an error (a test can error after it
    passed)."""

    name: str
    suite: str
    # A file's load test: the one `dart test` runs before any of its tests,
    # outside every group, named "loading <file>".
    is_load: bool
    errors: list[str] = field(default_factory=list)


@dataclass
class Report:
    done: bool = False
    failures: list[Failure] = field(default_factory=list)
    # Tests that had started and not finished when the report ended.
    unfinished: list[Failure] = field(default_factory=list)


def read_report(report: Path) -> Report:
    """What the JSON report at `report` records.

    A missing report reads as an empty one that is not `done`, and so does a
    half-written last line (the runner may still be writing it).
    """
    if not report.exists():
        return Report()
    suites: dict[int, str] = {}
    tests: dict[int, Failure] = {}
    finished: set[int] = set()
    failed: list[int] = []
    errored: set[int] = set()
    done = False
    for line in report.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        kind = event.get("type")
        if kind == "suite":
            suite = event["suite"]
            suites[suite["id"]] = suite.get("path") or ""
        elif kind == "testStart":
            test = event["test"]
            tests[test["id"]] = Failure(
                name=test["name"],
                suite=suites.get(test.get("suiteID"), ""),
                is_load=not test.get("groupIDs"),
            )
        elif kind == "error":
            failure = tests.get(event["testID"])
            if failure is not None:
                failure.errors.append(event.get("error", ""))
                errored.add(event["testID"])
        elif kind == "testDone":
            finished.add(event["testID"])
            if event.get("result") != "success":
                failed.append(event["testID"])
        elif kind == "done":
            done = True
    bad = [*failed, *(i for i in tests if i in errored and i not in failed)]
    return Report(
        done=done,
        failures=[tests[i] for i in bad if i in tests],
        unfinished=[test for i, test in tests.items() if i not in finished],
    )


def _shown(text: str, base: Path | None) -> str:
    """`text` with `base`'s prefix taken off every path in it, so a file reads
    as the run's own path to it (the report holds absolute ones)."""
    if base is None:
        return text
    return text.replace(str(base) + os.sep, "")


def _error_line(failure: Failure, base: Path | None) -> str:
    lines: list[str] = []
    for error in failure.errors:
        lines.extend(line.strip() for line in error.splitlines() if line.strip())
        if len(lines) >= ERROR_LINES:
            break
    text = " ".join(lines[:ERROR_LINES])
    text = _shown(text, base)
    if len(text) > ERROR_CHARS:
        text = text[: ERROR_CHARS - 3] + "..."
    return text


def summarise(
    report: Report, returncode: int, base: Path | None = None
) -> list[str]:
    """The lines to print after a run that ended with `returncode`: empty for
    a run that passed. `base` is the directory the run was made in."""
    if not report.failures and returncode == 0:
        return []
    lines: list[str] = []
    if report.failures:
        lines.append(SUMMARY_START.format(count=len(report.failures)))
        by_file: dict[str, list[Failure]] = {}
        for failure in report.failures:
            by_file.setdefault(_shown(failure.suite, base), []).append(failure)
        shown = 0
        for path, failures in by_file.items():
            if shown >= MAX_TESTS_SHOWN:
                break
            lines.append(path or "(file not named in the report)")
            for failure in failures:
                if shown >= MAX_TESTS_SHOWN:
                    break
                shown += 1
                lines.append(f"  {_shown(failure.name, base)}")
                error = _error_line(failure, base)
                if error:
                    lines.append(f"    {error}")
        if shown < len(report.failures):
            lines.append(
                f"... and {len(report.failures) - shown} more failing test(s); "
                "the run's own output above has all of them"
            )
        lines.append(SUMMARY_END)
        return lines
    # Failed with no failing test recorded: do not print an empty list.
    lines.append(
        f"The test command exited with status {returncode}, but its report "
        "records no failing test: the cause is in the output above (a compile "
        "or analyzer error outside a test file, a crash, or a killed run)."
    )
    if report.unfinished:
        names = [_shown(test.name, base) for test in report.unfinished]
        lines.append(
            f"{len(names)} test(s) had started and not finished when the "
            "report ended: " + "; ".join(names[:10]) + ("; ..." if len(names) > 10 else "")
        )
    return lines


def _escape_annotation(text: str) -> str:
    """A workflow command's message: `%`, CR and LF are escaped."""
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def emit(lines: Sequence[str], env: Mapping[str, str] | None = None) -> None:
    """Print `lines`; on GitHub Actions also annotate the run with them and
    add them to the job summary."""
    if not lines:
        return
    env = os.environ if env is None else env
    print("\n".join(lines), flush=True)
    if env.get("GITHUB_ACTIONS") != "true":
        return
    # The annotation carries the list itself, a bounded part of it.
    body = list(lines)
    if len(body) > ANNOTATION_TESTS * 3:
        body = [*body[: ANNOTATION_TESTS * 3], "..."]
    print(f"::error title=Failing tests::{_escape_annotation(chr(10).join(body))}", flush=True)
    target = env.get("GITHUB_STEP_SUMMARY")
    if target:
        try:
            with open(target, "a", encoding="utf-8") as summary:
                summary.write("### Failing tests\n\n```text\n" + "\n".join(lines) + "\n```\n")
        except OSError as error:
            print(f"::warning::could not add the failing tests to the job summary: {error}", flush=True)


def run(command: Sequence[str], cwd: Path | None = None, env: Mapping[str, str] | None = None) -> int:
    """Run the test `command` with a JSON report, print what failed, and
    return the command's exit status."""
    base = (cwd or Path.cwd()).resolve()
    # which() applies PATHEXT, so Windows resolves the dart.bat and flutter.bat shims.
    resolved = [shutil.which(command[0]) or command[0], *command[1:]]
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        report = Path(tmp) / "report.json"
        returncode = subprocess.run(
            [*resolved, f"--file-reporter=json:{report}"],
            cwd=cwd,
            env=None if env is None else {**os.environ, **env},
            check=False,
        ).returncode
        emit(summarise(read_report(report), returncode, base))
    return returncode


def main(argv: Sequence[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    # `fvm exec` may or may not hand on a `--`; either way it is not the command.
    if args and args[0] == "--":
        args = args[1:]
    if not args:
        print(f"usage: {Path(__file__).name} [--] <dart|flutter> test [args...]", file=sys.stderr)
        return 2
    return run(args)


if __name__ == "__main__":
    sys.exit(main())
