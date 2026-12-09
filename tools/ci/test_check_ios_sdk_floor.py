#!/usr/bin/env python3
"""Offline tests for ``check_ios_sdk_floor.py`` -- the App Store iOS SDK floor.

Pure-stdlib, assert-based (no pytest / no third-party deps, matching the rest of
``tools/*/test_*.py``). Run directly::

    python3 tools/ci/test_check_ios_sdk_floor.py

Nothing here runs ``xcrun``: every case supplies the SDK version text itself.
"""

from __future__ import annotations

import contextlib
import io
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import check_ios_sdk_floor as guard  # noqa: E402

FAILURES: list[str] = []


def check(name: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  ok   {name}")
        return
    FAILURES.append(f"{name}{': ' + detail if detail else ''}")
    print(f"  FAIL {name}{': ' + detail if detail else ''}")


def exit_code(argv: list[str]) -> int:
    with contextlib.redirect_stdout(io.StringIO()):
        try:
            return guard.main(argv)
        except SystemExit as stop:
            return int(stop.code or 0)


def test_parsing() -> None:
    print("version parsing:")
    check("xcrun's two-part output", guard.parse_major("27.1") == 27)
    check("a three-part version", guard.parse_major("26.5.1\n") == 26)
    check("a bare major version", guard.parse_major("27") == 27)
    check("no number is a non-match", guard.parse_major("unknown") is None)


def test_verdict() -> None:
    print("exit codes:")
    floor = guard.MIN_IOS_SDK_MAJOR
    check("the floor itself is 27 (ITMS-90725)", floor == 27, repr(floor))
    # The SDK build 0.11.0 (22001) was flagged for.
    check("the iOS 26.5 SDK exits 1", exit_code(["check", "26.5"]) == 1)
    check("the iOS 27.0 SDK exits 0", exit_code(["check", "27.0"]) == 0)
    check("the iOS 27.1 SDK exits 0", exit_code(["check", "27.1"]) == 0)
    check("a later major exits 0", exit_code(["check", "28.0"]) == 0)
    check("an unreadable version exits 2", exit_code(["check", "garbage"]) == 2)


def main() -> int:
    test_parsing()
    test_verdict()
    print()
    if FAILURES:
        print(f"FAILED ({len(FAILURES)}):")
        for failure in FAILURES:
            print(f"  - {failure}")
        return 1
    print("all check_ios_sdk_floor tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
