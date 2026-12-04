#!/usr/bin/env python3
"""Offline tests for ``check_conflict_markers.py`` -- the leftover merge-marker gate.

Pure-stdlib, assert-based, like the rest of ``tools/*/test_*.py``. Run directly::

    python3 tools/ci/test_check_conflict_markers.py
"""

from __future__ import annotations

import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from check_conflict_markers import find_markers, main  # noqa: E402

FAILURES: list[str] = []


def check(name: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  ok   {name}")
        return
    FAILURES.append(f"{name}{': ' + detail if detail else ''}")
    print(f"  FAIL {name}{': ' + detail if detail else ''}")


def lines(text: str) -> list[int]:
    return [number for number, _ in find_markers(text.encode())]


def test_flags_conflicts() -> None:
    print("conflict markers are flagged:")
    conflict = (
        "intro\n"
        "<<<<<<< HEAD\n"
        "ours\n"
        "||||||| merged common ancestors\n"
        "base\n"
        "=======\n"
        "theirs\n"
        ">>>>>>> origin/rubric\n"
    )
    check("a diff3 conflict: open, base and close", lines(conflict) == [2, 4, 8], f"{lines(conflict)}")
    check("bare markers at end of line", lines("<<<<<<<\nx\n>>>>>>>\n") == [1, 3])
    check("CRLF line endings", lines("a\r\n<<<<<<< HEAD\r\nb\r\n") == [2])
    check("last line with no newline", lines("a\n>>>>>>> theirs") == [2])
    check("bare base marker", lines("|||||||\n") == [1])
    check(
        "first line after a UTF-8 byte-order mark",
        [n for n, _ in find_markers(b"\xef\xbb\xbf<<<<<<< HEAD\n")] == [1],
    )


def test_quiet_on_lookalikes() -> None:
    print("lookalikes are not flagged:")
    check("setext heading underline", lines("Title\n=======\n") == [])
    check("indented marker in a code sample", lines("    <<<<<<< HEAD\n") == [])
    check("eight angle brackets", lines("<<<<<<<<\n") == [])
    check("marker glued to text", lines(">>>>>>>x\n") == [])
    check("a Markdown blockquote", lines("> quoted\n>> nested\n") == [])
    check("binary content", find_markers(b"\0<<<<<<< HEAD\n") == [])


def test_main_exit_codes() -> None:
    print("main exits 1 on a marker and 0 on a clean file:")
    with tempfile.TemporaryDirectory() as tmp:
        bad = Path(tmp) / "bad.md"
        bad.write_text("ok\n>>>>>>> branch\n")
        good = Path(tmp) / "good.md"
        good.write_text("Heading\n=======\n")
        check("marker -> 1", main([str(bad)]) == 1)
        check("clean -> 0", main([str(good)]) == 0)
        link = Path(tmp) / "link.md"
        link.symlink_to(bad)
        check("a symlink is skipped", main([str(link)]) == 0)


if __name__ == "__main__":
    test_flags_conflicts()
    test_quiet_on_lookalikes()
    test_main_exit_codes()
    if FAILURES:
        print(f"\n{len(FAILURES)} failure(s)")
        sys.exit(1)
    print("\nall ok")
