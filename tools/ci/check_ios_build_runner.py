#!/usr/bin/env python3
"""Guard: CI and the release build the iOS app on the same runner image.

The iOS SDK an App Store build uses comes from the runner image's selected
Xcode, and App Store Connect refuses builds below its SDK floor (ITMS-90725:
the iOS 27 SDK from April 2027). ``release.yml``'s iOS leg builds the shipped
``.ipa``; ``ci.yml``'s iOS leg is what proves, on every PR and on main, that the
tree still builds and its native tests pass. If the two legs name different
runner images, CI proves a toolchain the release does not use.

So this walks each workflow's build matrix to its iOS entry and fails unless:

- both workflows have exactly one iOS entry, and its own ``os`` is set (a key
  of a neighbouring entry is never read as the iOS leg's);
- the two ``os`` values are the same, and neither is ``macos-latest``, whose
  default Xcode is not chosen for its iOS SDK;
- the job holding each entry has ``runs-on: ${{ matrix.os }}`` at job level (a
  fixed value there would make the matrix entry decorative);
- that job has a step that runs ``tools/ci/check_ios_sdk_floor.py``, which
  reads the SDK the runner actually selected and fails below the floor. (This
  reads the job's text; it does not evaluate the step's ``if:``.)

Change the image in both workflows together.

Usage: ``check_ios_build_runner.py`` (no arguments). Exit 0 when the legs
match, 1 otherwise.
"""

from __future__ import annotations

import re
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

# (workflow path, matrix key naming the leg)
LEGS = (
    (Path(".github/workflows/release.yml"), "platform"),
    (Path(".github/workflows/ci.yml"), "target"),
)

LEG = "ios"
SDK_CHECK = "python3 tools/ci/check_ios_sdk_floor.py"
MATRIX_RUNS_ON = "${{ matrix.os }}"
# GitHub moves this label between images on its own schedule, so the Xcode it
# selects is not chosen for the iOS SDK App Store Connect requires.
FLOATING_LABEL = "macos-latest"

_ENTRY_RE = re.compile(r"^(?P<indent>\s*)-\s+(?P<key>[\w-]+):\s*(?P<value>\S+)\s*$")
_JOB_RE = re.compile(r"^  (?P<job>[\w-]+):\s*(?:#.*)?$")
_OS_RE = re.compile(r"^(?P<indent>\s*)os:\s*(?P<value>\S+)\s*(?:#.*)?$")
_RUNS_ON_RE = re.compile(r"^    runs-on:\s*(?P<value>.+?)\s*$")


def _ios_entries(lines: list[str], key: str) -> list[tuple[int, int]]:
    """(line index, dash indentation) of every ``- key: ios`` entry."""
    found = []
    for i, line in enumerate(lines):
        entry = _ENTRY_RE.match(line)
        if entry and entry.group("key") == key and entry.group("value").strip("'\"") == LEG:
            found.append((i, len(entry.group("indent"))))
    return found


def ios_leg_os(text: str, key: str) -> list[str]:
    """The ``os`` of every ``key: ios`` matrix entry, ``""`` when it has none.

    An entry's own keys sit deeper than its ``- ``; it ends at the first
    non-blank, non-comment line at or above the dash's indentation."""
    lines = text.splitlines()
    values: list[str] = []
    for i, dash_indent in _ios_entries(lines, key):
        found = ""
        for follow in lines[i + 1 :]:
            stripped = follow.strip()
            if not stripped or stripped.startswith("#"):
                continue
            if len(follow) - len(follow.lstrip()) <= dash_indent:
                break
            match = _OS_RE.match(follow)
            # Only the entry's own key, two deeper than its dash: an os: in a
            # nested map inside the entry is not the leg's runner.
            if match and len(match.group("indent")) == dash_indent + 2:
                found = match.group("value").strip("'\"")
                break
        values.append(found)
    return values


def _job_bodies(text: str, key: str) -> list[list[str]]:
    """For every ``key: ios`` entry, the lines of the job holding it."""
    lines = text.splitlines()
    bodies: list[list[str]] = []
    for i, _ in _ios_entries(lines, key):
        body: list[str] = []
        start = next((j for j in range(i - 1, -1, -1) if _JOB_RE.match(lines[j])), None)
        if start is not None:
            for follow in lines[start + 1 :]:
                stripped = follow.strip()
                if stripped and not stripped.startswith("#"):
                    if len(follow) - len(follow.lstrip()) <= 2:
                        break
                body.append(follow)
        bodies.append(body)
    return bodies


def ios_job_runs_on(text: str, key: str) -> list[str]:
    """For every ``key: ios`` entry, its job's job-level ``runs-on``."""
    values: list[str] = []
    for body in _job_bodies(text, key):
        found = ""
        for line in body:
            match = _RUNS_ON_RE.match(line)
            if match:
                found = match.group("value").strip("'\"")
                break
        values.append(found)
    return values


def ios_job_runs_sdk_check(text: str, key: str) -> list[bool]:
    """For every ``key: ios`` entry, whether its job runs the SDK floor check
    on a line that is not a comment."""
    return [
        any(SDK_CHECK in line and not line.strip().startswith("#") for line in body)
        for body in _job_bodies(text, key)
    ]


def check(root: Path = REPO_ROOT) -> list[str]:
    errors: list[str] = []
    runners: dict[str, list[Path]] = {}
    for rel, key in LEGS:
        path = root / rel
        if not path.is_file():
            errors.append(f"{rel}: missing.")
            continue
        text = path.read_text(encoding="utf-8")
        oses = ios_leg_os(text, key)
        if len(oses) != 1:
            errors.append(
                f"{rel}: expected one matrix entry '- {key}: {LEG}' in the file "
                f"(written as the entry's first key), found {len(oses)}."
            )
        for runner in oses:
            if not runner:
                errors.append(f"{rel}: the iOS build leg has no os of its own.")
            elif runner == FLOATING_LABEL:
                errors.append(
                    f"{rel}: the iOS build leg runs on '{FLOATING_LABEL}', whose default "
                    "Xcode is not chosen for the iOS SDK App Store Connect requires; "
                    "name the Xcode image (e.g. 'xcode-27')."
                )
            else:
                runners.setdefault(runner, []).append(rel)
        for runs_on in ios_job_runs_on(text, key):
            if runs_on != MATRIX_RUNS_ON:
                errors.append(
                    f"{rel}: the job holding the iOS build leg has runs-on "
                    f"'{runs_on or '(none)'}', not '{MATRIX_RUNS_ON}', so the matrix "
                    "os does not decide where it runs."
                )
        for runs_check in ios_job_runs_sdk_check(text, key):
            if not runs_check:
                errors.append(
                    f"{rel}: the job holding the iOS build leg never runs "
                    f"'{SDK_CHECK}', so nothing checks the SDK the runner selected."
                )
    if len(runners) > 1:
        errors.append(
            "the iOS build legs use different runner images: "
            + "; ".join(f"{', '.join(map(str, rels))}: {r}" for r, rels in runners.items())
            + ". CI must prove the toolchain the release builds with; change them together."
        )
    return errors


def main() -> int:
    errors = check()
    for error in errors:
        print(f"::error::{error}")
    if errors:
        return 1
    print("OK: CI and the release build iOS on the same runner image and check its SDK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
