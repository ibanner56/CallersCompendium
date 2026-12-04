#!/usr/bin/env python3
"""Merge-conflict marker gate: no tracked text file holds a leftover marker.

A conflicted merge resolved in a hurry can commit git's markers along with the
resolution. Nothing else catches it in a Markdown file, which no compiler reads
and which ``_checks.yml`` skips for a docs-only change; one was committed to a
docs file during #2718 (2026-12-04) and was caught only in review.

What it flags, in every file ``git ls-files`` lists that is not binary (a NUL
byte in its first 8 KiB): a line that starts, at column 0, with seven ``<``,
seven ``>`` or seven ``|`` followed by a space or the end of the line. Those are
the opening, closing and (``diff3``/``zdiff3``) base markers.

A UTF-8 byte-order mark before a marker on the first line is ignored, so that
marker is flagged too.

What it knowingly misses: the ``=======`` separator alone, because the same line
is a Markdown setext heading underline and a common text rule; a real conflict
always has an opening and a closing marker as well, so the separator adds
nothing. Markers that are indented (as inside a code sample) are not flagged,
and a UTF-16 file reads as binary and is skipped (git writes its markers in
ASCII, so such a file would be garbled by them anyway).

Usage:
    check_conflict_markers.py [path ...]

With no paths it checks every tracked file. Exit codes: 0 = none found,
1 = markers found (each printed as ``path:line: text``).
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

MARKER = re.compile(rb"^(<{7}|>{7}|\|{7})(?: |\r?$)")
SNIFF_BYTES = 8192


def is_binary(data: bytes) -> bool:
    return b"\0" in data[:SNIFF_BYTES]


def find_markers(data: bytes) -> list[tuple[int, str]]:
    """Return ``(line number, line text)`` for each marker line in ``data``."""
    if is_binary(data):
        return []
    if data.startswith(b"\xef\xbb\xbf"):
        data = data[3:]
    found = []
    for number, line in enumerate(data.split(b"\n"), start=1):
        if MARKER.match(line):
            found.append((number, line.decode("utf-8", "replace").rstrip("\r")))
    return found


def tracked_files(root: Path) -> list[Path]:
    out = subprocess.run(
        ["git", "ls-files", "-z"], cwd=root, check=True, capture_output=True
    ).stdout
    return [root / os.fsdecode(name) for name in out.split(b"\0") if name]


def main(argv: list[str]) -> int:
    root = Path(__file__).resolve().parents[2]
    paths = [Path(arg) for arg in argv] or tracked_files(root)
    problems = 0
    checked = 0
    for path in paths:
        if not path.is_file() or path.is_symlink():
            continue
        checked += 1
        for number, text in find_markers(path.read_bytes()):
            shown = path.relative_to(root) if path.is_relative_to(root) else path
            print(f"{shown}:{number}: {text}")
            problems += 1
    if problems:
        print(
            f"\n{problems} merge-conflict marker line(s) found. Finish resolving "
            "the conflict and remove the markers.",
            file=sys.stderr,
        )
        return 1
    print(f"No merge-conflict markers in {checked} file(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
