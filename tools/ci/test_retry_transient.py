#!/usr/bin/env python3
"""Tests for tools/ci/retry_transient.sh, the build legs' fetch-retry wrapper.

Pure-stdlib, assert-based (matching the rest of ``tools/*/test_*.py``). Run::

    python3 tools/ci/test_retry_transient.py

Each case runs the real script around a fake command that prints a given text
and fails for its first N runs. The transient texts are copied from failed CI
logs (each case names the run), including the carriage returns a Windows leg
prints and the line breaks CMake puts into a message, so a pattern that only
matches a tidied-up copy fails here. The non-transient texts are real failures
too: they must fail at once, with the command's own exit status.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "retry_transient.sh"
REPO = Path(__file__).resolve().parents[2]

# Workflows whose commands can run the Dart build hooks (and so download the
# sqlite3 library) or a native build. Every such command must run under the
# wrapper: run 46706601376 failed on a sqlite3 download in an unwrapped
# `dart run` in _checks.yml after the build legs were wrapped.
WORKFLOWS = (
    ".github/workflows/_checks.yml",
    ".github/workflows/ci.yml",
    ".github/workflows/release.yml",
)
FETCHING_COMMAND = re.compile(
    r"(?<![\w./-])(?:flutter (?:build|test)|dart (?:run|test))\b"
    r"|tools/ci/run_(?:core|app)_tests_with_coverage\.py"
)
# `flutter build ... --config-only` writes the Xcode configuration and builds
# nothing, so it runs no build hook.
EXEMPT = re.compile(r"--config-only\b")


def unwrapped_commands(text: str) -> list[tuple[int, str]]:
    """Lines of a workflow that run a fetching command outside the wrapper.

    Line-based on purpose (no YAML parser in the stdlib): every such command
    in these workflows sits on one line, comments are skipped, and the wrapper
    must be named on the same line as the command it wraps.
    """
    found = []
    for number, line in enumerate(text.splitlines(), 1):
        stripped = line.strip()
        if stripped.startswith("#") or not FETCHING_COMMAND.search(line):
            continue
        if "tools/ci/retry_transient.sh" in line or EXEMPT.search(line):
            continue
        found.append((number, stripped))
    return found

# Fails with exit status $FAKE_STATUS until it has run $FAKE_FAILURES times;
# then prints "fake build ok" and succeeds. A failing run prints $FAKE_TEXT
# ($FAKE_LATER_TEXT instead from the second run on, when set) to file
# descriptor $FAKE_FD (1 or 2), then $FAKE_TRAILING ordinary lines, as a build
# prints after its first error. $FAKE_NUL=1 prints a NUL byte first. The run
# count is kept in $FAKE_COUNTER.
_FAKE = r"""
n=$(cat "$FAKE_COUNTER" 2>/dev/null || echo 0)
n=$((n + 1))
echo "$n" > "$FAKE_COUNTER"
if [ "$n" -le "$FAKE_FAILURES" ]; then
  text="$FAKE_TEXT"
  if [ "$n" -gt 1 ] && [ -n "$FAKE_LATER_TEXT" ]; then text="$FAKE_LATER_TEXT"; fi
  if [ "$FAKE_NUL" = 1 ]; then printf 'tool output\000with a NUL\n'; fi
  printf '%s\n' "$text" >&"$FAKE_FD"
  i=0
  while [ "$i" -lt "$FAKE_TRAILING" ]; do echo "build output line $i"; i=$((i + 1)); done
  exit "$FAKE_STATUS"
fi
echo "fake build ok"
"""

# Stands in for sleep(1) on PATH: records each wait instead of waiting.
_FAKE_SLEEP = '#!/bin/sh\necho "$1" >> "$FAKE_SLEEP_LOG"\n'

# Verbatim from failed build jobs; the GitHub log timestamps are removed.
TRANSIENT = {
    # Run 42463869103, Build (android): the sqlite3 hook, run by Gradle.
    "sqlite3 hash (android)": (
        "Bad state: Hash of downloaded file libsqlite3.arm.android.so is "
        "bef140a1a96994029153dca8c00b1750b9a5a764fb9db2dc68d7bb40e8a29e8a, expected "
        "a42fa9d0f5c006d30b000d4904bc497705191c5d7330b178618546004295bb49."
    ),
    # Run 46607045409, Build (macos).
    "sqlite3 hash (macos)": (
        "Bad state: Hash of downloaded file libsqlite3.arm64.macos.dylib is "
        "671457248715db5136db17fa33ce718a9b5a1fb0ca3a5a7491635c150b1e0e60, expected "
        "649fdf22050829816ebec7dbeab5e7b974bd72487f84cbcf3529f3bd7b756430."
    ),
    # Run 42463869103, Build (linux): Flutter printed no more than this.
    "sqlite3 hook (linux)": (
        "ERROR: Unhandled exception:\n"
        "ERROR:   Building assets for package:sqlite3 failed.\n"
        "ERROR: Target build_hooks failed: Error: Building native assets failed. "
        "See the logs for more details."
    ),
    # Not seen yet: the sqlite3 hook's own message when the connection fails
    # (CouldNotDownloadException in sqlite3 3.7.0's hook/compile/description.dart).
    "sqlite3 connection": (
        "By default, this package downloads a pre-compiled SQLite library."
    ),
    # Run 42463869103, Build (windows): CRLF line ends, message wrapped by CMake.
    "pdfium HTTP error (windows)": (
        "CMake Error at D:/a/CallersCompendium/CallersCompendium/packaging/pdfium/pdfium.cmake:145 (message):\r\n"
        "  pdfium: download of\r\n"
        "  https://github.com/bblanchon/pdfium-binaries/releases/download/chromium/5200/pdfium-win-x64.tgz\r\n"
        '  failed (22: "HTTP response code said error").\r'
    ),
    # Run 44260118282, Build (linux).
    "pdfium DNS (linux)": (
        "CMake Error at /__w/CallersCompendium/CallersCompendium/packaging/pdfium/pdfium.cmake:145 (message):\n"
        "  pdfium: download of\n"
        "  https://github.com/bblanchon/pdfium-binaries/releases/download/chromium/5200/pdfium-linux-x64.tgz\n"
        '  failed (6: "Couldn\'t resolve host name").'
    ),
    # Runs 40977202774, 43798256663, 44590135552, 45292639640, Build (android).
    "NDK install (android)": (
        "Warning: An error occurred while preparing SDK package NDK (Side by side) "
        "28.2.13676358: Error on ZipFile unknown archive."
    ),
    # Runs 43503146579, 45623104262, Build (android).
    "Kotlin plugin (android)": (
        "- Plugin Repositories (could not resolve plugin artifact "
        "'org.jetbrains.kotlin.android:org.jetbrains.kotlin.android.gradle.plugin:2.4.21')"
    ),
    # Not seen yet: Gradle's wording for an HTTP failure fetching an artifact.
    "Gradle HTTP": (
        "> Could not GET 'https://dl.google.com/dl/android/maven2/com/android/tools/"
        "build/gradle/8.13.0/gradle-8.13.0.pom'. Received status code 502 from server: Bad Gateway"
    ),
}

# Real failures that must not be retried.
NOT_TRANSIENT = {
    # Run 40889193652, flutter analyze.
    "analyzer error": (
        "  error • Undefined name '_error'. Try correcting the name to one that is "
        "defined, or defining the name • app/lib/src/screens/shorthand_mapping_editor_screen.dart:153:7 "
        "• undefined_identifier"
    ),
    # pdfium.cmake's pin check: a changed archive must fail, never be retried.
    "pdfium pin mismatch": (
        "  pdfium: SHA-256 mismatch for https://github.com/bblanchon/pdfium-binaries/"
        "releases/download/chromium/5200/pdfium-linux-x64.tgz"
    ),
    # Runs 42463869103 and 46607045409, Build (ios): the cause is not in the
    # log, so it is not known to be a fetch.
    "iOS build, cause hidden": (
        "Failed to build iOS app\nEncountered error while building for device."
    ),
    # A socket error a test prints (run 37411190333) is not a fetch failure.
    "socket error in output": (
        "SocketException: Connection reset by peer (OS Error: Connection reset by peer, "
        "errno = 104), address = 127.0.0.1, port = 48614"
    ),
    "Gradle compile error": "e: file:///app/MainActivity.kt:12:5 Unresolved reference 'foo'.",
    # Near misses: each shares the opening words of a pattern, so a pattern
    # widened to those words would retry it.
    "another package's hook": "ERROR:   Building assets for package:objective_c failed.",
    "Gradle script error": "> Could not find method implementation() for arguments [foo].",
    "a local Gradle URL": "> Could not GET 'file:///tmp/repo/foo.pom'.",
    "an error that is not sdkmanager's": "An error occurred while compiling Kotlin sources.",
    "a hash without a download": (
        "Hash of downloaded file libsqlite3.so could not be computed: Permission denied"
    ),
    "a resolution failure that is not a plugin's": (
        "> Could not resolve all files for configuration ':app:debugCompileClasspath'."
    ),
}

# A failure ends this many lines after its first error at most and still
# counts as a fetch (the wrapper reads the last 80 lines; the real failures
# ended within 31).
WINDOW = 80


def _run(
    tmp: Path,
    text: str,
    failures: int,
    *,
    status: int = 1,
    attempts: str | None = None,
    command: list[str] | None = None,
    later_text: str = "",
    fd: int = 1,
    trailing: int = 0,
    nul: bool = False,
) -> tuple[int, str, int]:
    """Runs the wrapper; returns (exit status, combined output, fake runs).

    The waits it asked for are left in tmp/"sleeps", one per line.
    """
    counter = tmp / "count"
    counter.unlink(missing_ok=True)
    sleeps = tmp / "sleeps"
    sleeps.unlink(missing_ok=True)
    bindir = tmp / "bin"
    bindir.mkdir(exist_ok=True)
    fake_sleep = bindir / "sleep"
    fake_sleep.write_text(_FAKE_SLEEP)
    fake_sleep.chmod(0o755)
    env = dict(os.environ)
    env.update(
        FAKE_TEXT=text,
        FAKE_LATER_TEXT=later_text,
        FAKE_FD=str(fd),
        FAKE_TRAILING=str(trailing),
        FAKE_NUL="1" if nul else "0",
        FAKE_FAILURES=str(failures),
        FAKE_STATUS=str(status),
        FAKE_COUNTER=str(counter),
        FAKE_SLEEP_LOG=str(sleeps),
        PATH=f"{bindir}{os.pathsep}{env['PATH']}",
    )
    # The script's own defaults are under test; the fake sleep makes them free.
    env.pop("RETRY_TRANSIENT_DELAY_SECONDS", None)
    env.pop("RETRY_TRANSIENT_ATTEMPTS", None)
    if attempts is not None:
        env["RETRY_TRANSIENT_ATTEMPTS"] = attempts
    if command is None:
        command = ["bash", "-c", _FAKE]
    result = subprocess.run(
        ["bash", str(SCRIPT), *command],
        env=env,
        capture_output=True,
        timeout=60,
    )
    runs = int(counter.read_text()) if counter.exists() else 0
    # Bytes, decoded by hand: text=True would turn every "\r" into "\n" and
    # hide a carriage return left in an annotation.
    out = (result.stdout + result.stderr).decode("utf-8")
    return result.returncode, out, runs


def _cases(tmp: Path) -> None:
    # Success at once: one run, output passed through, no annotation.
    code, out, runs = _run(tmp, "unused", failures=0)
    assert (code, runs) == (0, 1), (code, runs, out)
    assert "fake build ok" in out, out
    assert "::warning::" not in out and "::error::" not in out, out

    warning = "::warning::Build failed with a known fetch-failure message on attempt"

    # Each transient signature: retried once, then the build passes, and the
    # retry is announced with the line that matched. Whether the tool printed
    # it to stdout or stderr (Flutter, CMake and Gradle use stderr).
    for name, text in TRANSIENT.items():
        for fd in (1, 2):
            code, out, runs = _run(tmp, text, failures=1, fd=fd)
            assert (code, runs) == (0, 2), (name, fd, code, runs, out)
            assert f"{warning} 1 of 3" in out, (name, fd, out)
            # The annotation is one line. split("\n"), not splitlines(): the
            # latter also splits at "\r" and would hide one left in.
            assert "\r" not in out.split("::warning::", 1)[1].split("\n", 1)[0], (name, out)

    # Each real failure: run once, its own status kept, no retry.
    for name, text in NOT_TRANSIENT.items():
        code, out, runs = _run(tmp, text, failures=5, status=7)
        assert (code, runs) == (7, 1), (name, code, runs, out)
        assert "::warning::" not in out, (name, out)

    # A fetch that keeps failing: exactly the configured number of attempts,
    # waiting 30 s then 60 s, then the command's own status and an error.
    text = TRANSIENT["NDK install (android)"]
    code, out, runs = _run(tmp, text, failures=10, status=5)
    assert (code, runs) == (5, 3), (code, runs, out)
    assert out.count("::warning::") == 2, out
    assert "::error::Build failed 3 times, last with a known fetch-failure message" in out, out
    assert (tmp / "sleeps").read_text().split() == ["30", "60"], (tmp / "sleeps").read_text()

    # Only the end of the output counts: an early message the build went on
    # past is not why it failed.
    code, out, runs = _run(tmp, text, failures=1, trailing=WINDOW - 1)
    assert (code, runs) == (0, 2), (code, runs, out[-300:])
    code, out, runs = _run(tmp, text, failures=5, status=7, trailing=WINDOW + 20)
    assert (code, runs) == (7, 1), (code, runs, out[-300:])

    # A fetch failure, then a real one: the second must stop at once. Each
    # attempt is judged on its own output, not on what an earlier one printed.
    code, out, runs = _run(
        tmp, text, failures=5, status=7, later_text=NOT_TRANSIENT["analyzer error"]
    )
    assert (code, runs) == (7, 2), (code, runs, out)
    assert out.count("::warning::") == 1 and "::error::" not in out, out

    # A NUL byte in the output does not hide the message.
    code, out, runs = _run(tmp, text, failures=1, nul=True)
    assert (code, runs) == (0, 2), (code, runs, out)

    # Two matching lines still make one annotation, quoting the first.
    code, out, runs = _run(
        tmp, TRANSIENT["sqlite3 hash (android)"] + "\n" + TRANSIENT["sqlite3 hash (macos)"],
        failures=1,
    )
    assert (code, runs) == (0, 2), (code, runs, out)
    annotation = out.split("::warning::", 1)[1].split("\n", 1)[0]
    assert "android.so" in annotation and "macos" not in annotation, annotation
    assert out.count("libsqlite3.arm64.macos.dylib") == 1, out

    code, out, runs = _run(tmp, text, failures=10, status=5, attempts="1")
    assert (code, runs) == (5, 1), (code, runs, out)
    assert "::warning::" not in out and "::error::" in out, out

    # Succeeds on the last allowed attempt.
    code, out, runs = _run(tmp, text, failures=2)
    assert (code, runs) == (0, 3), (code, runs, out)

    # The command's arguments reach it unchanged, spaces included.
    code, out, _ = _run(
        tmp, "", failures=0,
        command=["bash", "-c", 'printf "<%s>" "$@"', "argv0", "a b", "--x=1 2"],
    )
    assert code == 0 and "<a b><--x=1 2>" in out, (code, out)

    # A command that cannot be run is not a fetch failure.
    code, out, _ = _run(tmp, "", failures=0, command=["no-such-command-retry-transient"])
    assert code == 127, (code, out)
    assert "::warning::" not in out, out

    # Bad usage.
    code, out, _ = _run(tmp, "", failures=0, command=[])
    assert code == 2 and "usage" in out, (code, out)
    for bad in ("0", "two", "-1"):
        code, out, runs = _run(tmp, "", failures=0, attempts=bad)
        assert code == 2 and runs == 0, (bad, code, out)


def _workflow_cases() -> int:
    """Every fetching command in the real workflows runs under the wrapper."""
    # The scanner itself, on synthetic text.
    sample = (
        "      - run: dart run tool/x.dart\n"
        "        # dart run in a comment is not a command\n"
        "      - run: bash ../tools/ci/retry_transient.sh flutter build apk\n"
        "        run: python3 tools/ci/run_app_tests_with_coverage.py -j 4\n"
        "          flutter build ios --config-only --debug\n"
        "          fvm flutter test\n"
        "          (cd server && dart test)\n"
        "        run: python3 tools/ci/test_check_flutter_version.py\n"
        "        run: flutter pub get --enforce-lockfile\n"
    )
    assert [n for n, _ in unwrapped_commands(sample)] == [1, 4, 6, 7], unwrapped_commands(sample)

    # The real tree: nothing unwrapped, and (positive control) the scan does
    # see the wrapped commands, so a scan that matched nothing cannot pass.
    wrapped = 0
    for workflow in WORKFLOWS:
        text = (REPO / workflow).read_text(encoding="utf-8")
        missing = unwrapped_commands(text)
        assert not missing, (
            f"{workflow} runs a command that can download the sqlite3 library "
            f"or a native build dependency outside tools/ci/retry_transient.sh: {missing}"
        )
        wrapped += sum(
            1 for line in text.splitlines()
            if not line.strip().startswith("#")
            and FETCHING_COMMAND.search(line)
            and "tools/ci/retry_transient.sh" in line
        )
    assert wrapped >= 12, wrapped
    return wrapped


def main() -> int:
    wrapped = _workflow_cases()
    if shutil.which("bash") is None:
        print("SKIP: bash is not installed; the wrapper's own cases did not run")
        return 0
    with tempfile.TemporaryDirectory() as tmp:
        _cases(Path(tmp))
    print(
        f"ok: retry_transient.sh ({len(TRANSIENT)} transient signatures retried, "
        f"{len(NOT_TRANSIENT)} real failures not retried, "
        f"{wrapped} workflow commands wrapped)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
