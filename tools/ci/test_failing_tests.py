#!/usr/bin/env python3
"""Tests for tools/ci/failing_tests.py.

Pure-stdlib, assert-based (no pytest, matching the rest of
``tools/ci/test_*.py``). The report below was written by ``flutter test
--file-reporter=json:FILE`` (Flutter 3.50.2, `dart test` writes the same
events) for three files: a failed assertion in a group, a ``setUpAll`` that
threw, and a file that does not load. Its events are the real ones, with the
stack traces and the (unread) metadata dropped and the paths made up.
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import re
import signal
import stat
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import failing_tests  # noqa: E402

BASE = "/work/proj"


def _event(**fields) -> str:
    return json.dumps(fields, separators=(",", ":"))


def _suite(i: int, name: str) -> str:
    return _event(suite={"id": i, "platform": "vm", "path": f"{BASE}/test/{name}"}, type="suite")


def _start(i: int, name: str, suite: int, groups: list[int]) -> str:
    return _event(
        test={"id": i, "name": name, "suiteID": suite, "groupIDs": groups}, type="testStart"
    )


def _done(i: int, result: str = "success", hidden: bool = False) -> str:
    return _event(testID=i, result=result, skipped=False, hidden=hidden, type="testDone")


def _error(i: int, message: str, failure: bool = False) -> str:
    return _event(testID=i, error=message, stackTrace="...", isFailure=failure, type="error")


REAL = [
    _suite(0, "c_test.dart"),
    _start(1, f"loading {BASE}/test/c_test.dart", 0, []),
    _error(1, f'Failed to load "{BASE}/test/c_test.dart": Missing definition of `main` method.'),
    _done(1, "error"),
    _suite(2, "b_test.dart"),
    _start(3, f"loading {BASE}/test/b_test.dart", 2, []),
    _done(3, hidden=True),
    _start(5, "(setUpAll)", 2, [4]),
    _error(5, "boom"),
    _done(5, "error"),
    _start(6, "(tearDownAll)", 2, [4]),
    _done(6, hidden=True),
    _suite(7, "a_test.dart"),
    _start(8, f"loading {BASE}/test/a_test.dart", 7, []),
    _done(8, hidden=True),
    _start(11, "g passes", 7, [9, 10]),
    _done(11),
    _start(12, "g fails", 7, [9, 10]),
    _error(12, "Expected: <3>\n  Actual: <2>\n", failure=True),
    _done(12, "failure"),
    _event(success=False, type="done"),
]


def _write(directory: Path, events: list[str], name: str = "report.json") -> Path:
    path = directory / name
    path.write_text("\n".join(events) + "\n", encoding="utf-8")
    return path


def _emitted(lines, env) -> str:
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        failing_tests.emit(lines, env)
    return out.getvalue()


def test_reads_what_failed(tmp: Path) -> None:
    report = failing_tests.read_report(_write(tmp, REAL))
    assert report.done
    assert [f.name for f in report.failures] == [
        f"loading {BASE}/test/c_test.dart",
        "(setUpAll)",
        "g fails",
    ], report.failures
    assert [f.is_load for f in report.failures] == [True, False, False]
    assert not report.unfinished


def test_summary_names_each_failing_test_under_its_file(tmp: Path) -> None:
    report = failing_tests.read_report(_write(tmp, REAL))
    lines = failing_tests.summarise(report, 1, Path(BASE))
    assert lines == [
        "---- failing tests (3) ----",
        "test/c_test.dart",
        "  loading test/c_test.dart",
        '    Failed to load "test/c_test.dart": Missing definition of `main` method.',
        "test/b_test.dart",
        "  (setUpAll)",
        "    boom",
        "test/a_test.dart",
        "  g fails",
        "    Expected: <3> Actual: <2>",
        "---- end of failing tests ----",
    ], lines
    # The markers are what tools/preflight.py looks for, restated there.
    assert lines[0].startswith(failing_tests.SUMMARY_START_PREFIX)
    assert lines[-1] == failing_tests.SUMMARY_END


def test_a_passing_run_prints_nothing(tmp: Path) -> None:
    ok = [
        _suite(0, "a_test.dart"),
        _start(1, "g passes", 0, [2]),
        _done(1),
        _event(success=True, type="done"),
    ]
    assert failing_tests.summarise(failing_tests.read_report(_write(tmp, ok)), 0) == []
    # Positive control: the same function does name failures, so the empty
    # result above is the report's, not a function that never names any.
    assert failing_tests.summarise(failing_tests.read_report(_write(tmp, REAL)), 0), (
        "failures in the report are named whatever the exit status says"
    )


def test_a_test_that_errors_after_passing_is_named(tmp: Path) -> None:
    events = [
        _suite(0, "late_test.dart"),
        _start(1, "late", 0, [2]),
        _done(1),
        _error(1, "async error after the test finished"),
        _event(success=False, type="done"),
    ]
    report = failing_tests.read_report(_write(tmp, events))
    assert [f.name for f in report.failures] == ["late"], report.failures


def test_a_long_list_is_cut_and_says_so(tmp: Path) -> None:
    count = failing_tests.MAX_TESTS_SHOWN + 7
    events = [_suite(0, "many_test.dart")]
    for i in range(1, count + 1):
        events += [_start(i, f"case {i}", 0, [100]), _error(i, "bad"), _done(i, "failure")]
    events.append(_event(success=False, type="done"))
    lines = failing_tests.summarise(failing_tests.read_report(_write(tmp, events)), 1, Path(BASE))
    assert lines[0] == f"---- failing tests ({count}) ----"
    assert sum(1 for line in lines if line.startswith("  case ")) == failing_tests.MAX_TESTS_SHOWN
    assert "... and 7 more failing test(s)" in lines[-2], lines[-2]
    assert lines[-1] == failing_tests.SUMMARY_END


def test_a_long_error_message_is_cut(tmp: Path) -> None:
    events = [
        _suite(0, "x_test.dart"),
        _start(1, "wide", 0, [2]),
        _error(1, "x" * 500),
        _done(1, "failure"),
        _event(success=False, type="done"),
    ]
    lines = failing_tests.summarise(failing_tests.read_report(_write(tmp, events)), 1, Path(BASE))
    error = lines[3]
    assert len(error.strip()) == failing_tests.ERROR_CHARS and error.endswith("..."), error


def test_a_failed_run_with_no_failing_test_does_not_print_an_empty_list(tmp: Path) -> None:
    # Killed mid-run: no `done`, one test started and not finished.
    events = [
        _suite(0, "slow_test.dart"),
        _start(1, f"loading {BASE}/test/slow_test.dart", 0, []),
        _done(1, hidden=True),
        _start(2, "hangs", 0, [3]),
    ]
    report = failing_tests.read_report(_write(tmp, events))
    assert not report.done and not report.failures
    lines = failing_tests.summarise(report, 137, Path(BASE))
    text = "\n".join(lines)
    assert "exited with status 137" in text and "records no failing test" in text, text
    assert "had started and not finished" in text and "hangs" in text, text
    assert failing_tests.SUMMARY_START_PREFIX not in text
    # No report at all (the command died before writing one) reads the same way.
    nothing = failing_tests.read_report(tmp / "absent.json")
    assert not nothing.done and not nothing.failures
    assert "exited with status 2" in "\n".join(failing_tests.summarise(nothing, 2))
    # A half-written last line is not an error.
    half = _write(tmp, [*REAL[:3], '{"testID":1,"res'], "half.json")
    assert [f.name for f in failing_tests.read_report(half).failures] == [
        f"loading {BASE}/test/c_test.dart"
    ]


def test_a_hung_runs_unfinished_test_is_named_beside_its_failures(tmp: Path) -> None:
    events = [
        _suite(0, "a_test.dart"),
        _start(1, "fails", 0, [9]),
        _error(1, "bad", failure=True),
        _done(1, "failure"),
        _start(2, "hangs", 0, [9]),
    ]
    lines = failing_tests.summarise(failing_tests.read_report(_write(tmp, events)), 1, Path(BASE))
    assert lines[0] == "---- failing tests (1) ----" and lines[-1] == failing_tests.SUMMARY_END, lines
    assert "had started and not finished" in lines[-2] and "hangs" in lines[-2], lines
    # A run that finished has no such line, whatever it left unfinished.
    done = [*events, _event(success=False, type="done")]
    lines = failing_tests.summarise(failing_tests.read_report(_write(tmp, done)), 1, Path(BASE))
    assert not any("not finished" in line for line in lines), lines


def test_github_actions_gets_an_annotation_and_a_job_summary(tmp: Path) -> None:
    lines = ["---- failing tests (1) ----", "test/a_test.dart", "  100% broken", failing_tests.SUMMARY_END]
    summary = tmp / "step-summary.md"
    out = _emitted(lines, {"GITHUB_ACTIONS": "true", "GITHUB_STEP_SUMMARY": str(summary)})
    assert out.startswith("\n".join(lines)), out
    assert (
        "::error title=Failing tests::---- failing tests (1) ----%0Atest/a_test.dart"
        "%0A  100%25 broken%0A" in out
    ), out
    assert "100% broken" in summary.read_text(encoding="utf-8")
    # Off GitHub, only the list; and a summary file that cannot be written is said.
    assert "::error" not in _emitted(lines, {})
    assert "::warning::could not add the failing tests" in _emitted(
        lines, {"GITHUB_ACTIONS": "true", "GITHUB_STEP_SUMMARY": str(tmp)}
    )
    assert _emitted([], {"GITHUB_ACTIONS": "true"}) == ""
    # A failed run that named no test is the step's own failure to read: no
    # annotation, and nothing added to the summary.
    plain = ["The test command exited with status 7, but its report records no failing test"]
    summary.write_text("", encoding="utf-8")
    out = _emitted(plain, {"GITHUB_ACTIONS": "true", "GITHUB_STEP_SUMMARY": str(summary)})
    assert out.strip() == plain[0] and summary.read_text(encoding="utf-8") == "", out


def test_a_name_the_console_cannot_spell_does_not_hide_the_list() -> None:
    """A pipe on Windows is cp1252, and a test's name can hold any character
    (`group('Programs list ▸ Export')` is one here)."""
    code = (
        "import sys; sys.path.insert(0, sys.argv[1]); import failing_tests\n"
        "failing_tests.emit(['---- failing tests (1) ----', 'a \\u25b8 b', "
        "failing_tests.SUMMARY_END])\n"
    )
    result = subprocess.run(
        [sys.executable, "-c", code, str(Path(__file__).resolve().parent)],
        capture_output=True,
        env={**os.environ, "PYTHONIOENCODING": "cp1252", "GITHUB_ACTIONS": ""},
    )
    assert result.returncode == 0, result.stderr.decode()
    assert b"a \\u25b8 b" in result.stdout, result.stdout


def test_a_signal_stops_the_runner_and_keeps_its_status(tmp: Path) -> None:
    if os.name != "posix":
        return
    # A runner killed by a signal reads as a shell reports it.
    code = failing_tests.run([sys.executable, "-c", "import os; os.kill(os.getpid(), 9)"], cwd=tmp)
    assert code == 137, code
    # SIGTERM to the wrapper stops the runner it started, instead of leaving it.
    pidfile = tmp / "child.pid"
    child = (
        "import os, time; open(os.environ['PIDFILE'], 'w').write(str(os.getpid())); time.sleep(60)"
    )
    wrapper = subprocess.Popen(
        [sys.executable, str(Path(__file__).resolve().parent / "failing_tests.py"),
         "--", sys.executable, "-c", child],
        env={**os.environ, "PIDFILE": str(pidfile)},
        stderr=subprocess.DEVNULL,
    )
    try:
        deadline = time.monotonic() + 30
        while not pidfile.exists() or not pidfile.read_text():
            assert time.monotonic() < deadline, "the runner never started"
            time.sleep(0.05)
        runner_pid = int(pidfile.read_text())
        wrapper.send_signal(signal.SIGTERM)
        # Well inside STOP_SECONDS: the runner was asked to stop, not waited out
        # until it was killed.
        wrapper.wait(timeout=failing_tests.STOP_SECONDS / 2)
        try:
            os.kill(runner_pid, 0)
        except ProcessLookupError:
            pass
        else:
            raise AssertionError("the runner outlived the wrapper")
    finally:
        wrapper.kill()
        wrapper.wait()
        if pidfile.exists() and pidfile.read_text():
            try:
                os.kill(int(pidfile.read_text()), 9)
            except ProcessLookupError:
                pass


def test_every_test_step_in_the_workflow_runs_through_the_reporter() -> None:
    """`_checks.yml` runs `dart test` and `flutter test` in five steps, each
    through failing_tests.py (directly or by a coverage driver that uses it)."""
    text = (Path(__file__).resolve().parents[2] / ".github" / "workflows" / "_checks.yml").read_text(
        encoding="utf-8"
    )
    runs = [
        line.strip()
        for line in text.splitlines()
        if line.strip().startswith("run:") and re.search(r"\b(?:dart|flutter) test\b", line)
    ]
    assert len(runs) == 3, runs  # the other two are the coverage drivers, below
    for line in runs:
        assert "tools/ci/failing_tests.py -- " in line, line
    for driver in ("run_core_tests_with_coverage.py", "run_app_tests_with_coverage.py"):
        assert f"python3 tools/ci/{driver}" in text, driver
        assert "import failing_tests" in (
            Path(__file__).resolve().parent / driver
        ).read_text(encoding="utf-8"), driver


_FAKE = r"""#!/usr/bin/env python3
# A stand-in for `dart test`: records what it was run with (in ARGS), writes the
# JSON report it was asked for (the events in REPORT, if any), and exits with
# STATUS.
import os, sys
open(os.environ["ARGS"], "w").write(" ".join(sys.argv[1:]))
for arg in sys.argv[1:]:
    if arg.startswith("--file-reporter=json:"):
        report = arg[len("--file-reporter=json:"):]
        text = open(os.environ["REPORT"]).read() if os.environ.get("REPORT") else ""
        open(report, "w").write(text)
sys.exit(int(os.environ.get("STATUS", "0")))
"""


def _run(tmp: Path, args: list[str], report: Path | None, status: int) -> tuple[int, str]:
    fake = tmp / "fakedart"
    fake.write_text(_FAKE, encoding="utf-8")
    fake.chmod(fake.stat().st_mode | stat.S_IXUSR)
    env = {
        "STATUS": str(status),
        "GITHUB_ACTIONS": "",
        "REPORT": str(report) if report else "",
        "ARGS": str(tmp / "args.txt"),
    }
    previous = {key: os.environ.get(key) for key in env}
    os.environ.update(env)
    out = io.StringIO()
    try:
        with contextlib.redirect_stdout(out):
            code = failing_tests.run([str(fake), *args], cwd=tmp)
    finally:
        for key, value in previous.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
    return code, out.getvalue()


def test_run_asks_for_the_report_and_keeps_the_exit_status(tmp: Path) -> None:
    report = _write(tmp, REAL, "fixture.json")
    code, out = _run(tmp, ["test", "-j", "2"], report, 1)
    assert code == 1, out
    args = (tmp / "args.txt").read_text(encoding="utf-8")
    assert args.startswith("test -j 2 --file-reporter=json:"), args
    assert "---- failing tests (3) ----" in out and "  g fails" in out, out

    code, out = _run(tmp, ["test"], None, 0)
    assert code == 0 and failing_tests.SUMMARY_START_PREFIX not in out, (code, out)

    # Positive control for the exit status: it is the command's, whatever
    # the report holds.
    for status in (0, 1, 79):
        code, _ = _run(tmp, ["test"], None, status)
        assert code == status, (status, code)


def test_main_drops_a_leading_separator_and_needs_a_command(tmp: Path) -> None:
    with contextlib.redirect_stderr(io.StringIO()) as usage:
        assert failing_tests.main([]) == 2
        assert failing_tests.main(["--"]) == 2
    assert "usage" in usage.getvalue()
    fake = tmp / "fakedart"
    fake.write_text(_FAKE, encoding="utf-8")
    fake.chmod(fake.stat().st_mode | stat.S_IXUSR)
    args = tmp / "args.txt"
    os.environ["ARGS"] = str(args)
    try:
        assert failing_tests.main(["--", str(fake), "test", "x_test.dart"]) == 0
    finally:
        del os.environ["ARGS"]
    assert args.read_text(encoding="utf-8").startswith("test x_test.dart --file-reporter=json:")


def main() -> int:
    tests = [value for name, value in sorted(globals().items()) if name.startswith("test_")]
    for test in tests:
        with tempfile.TemporaryDirectory() as tmp:
            if test.__code__.co_argcount:
                test(Path(tmp))
            else:
                test()
        print(f"  ok   {test.__name__}")
    print(f"OK: {len(tests)} failing_tests tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
