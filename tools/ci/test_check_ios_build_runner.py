#!/usr/bin/env python3
"""Unit tests for the iOS build-runner guard (CI and release on one image).

Pure-stdlib, assert-based. Run directly::

    python3 tools/ci/test_check_ios_build_runner.py
"""

from __future__ import annotations

import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_ios_build_runner as check  # noqa: E402

_WORKFLOW = """\
jobs:
  build:
    strategy:
      matrix:
        include:
          - {key}: ios
            arch: universal
            # a comment inside the entry
            os: {ios_os}
          - {key}: windows
            os: windows-latest
    runs-on: {runs_on}
    steps:
      - name: Guard the iOS SDK floor
        run: |
          {guard}
  other:
    runs-on: ubuntu-latest
    steps:
      - run: {other_step}
"""

_GUARD = "python3 tools/ci/check_ios_sdk_floor.py"


def _workflow(
    key: str,
    ios_os: str = "xcode-27",
    runs_on: str = "${{ matrix.os }}",
    guard: str = _GUARD,
    other_step: str = "echo other",
) -> str:
    return _WORKFLOW.format(
        key=key, ios_os=ios_os, runs_on=runs_on, guard=guard, other_step=other_step
    )


def _check_texts(release: str, ci: str) -> list[str]:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / ".github/workflows").mkdir(parents=True)
        (root / ".github/workflows/release.yml").write_text(release, encoding="utf-8")
        (root / ".github/workflows/ci.yml").write_text(ci, encoding="utf-8")
        return check.check(root)


def _errors(release: dict[str, str] | None = None, ci: dict[str, str] | None = None) -> list[str]:
    return _check_texts(
        _workflow("platform", **(release or {})), _workflow("target", **(ci or {}))
    )


def _cases() -> None:
    text = _workflow("platform")
    assert check.ios_leg_os(text, "platform") == ["xcode-27"]
    assert check.ios_leg_os(text, "target") == []
    assert check.ios_job_runs_on(text, "platform") == ["${{ matrix.os }}"]
    assert check.ios_job_runs_sdk_check(text, "platform") == [True]

    # An entry without its own os must not borrow the next entry's.
    missing = """\
        include:
          - platform: ios
            arch: universal
          - platform: windows
            os: windows-latest
"""
    assert check.ios_leg_os(missing, "platform") == [""]

    # A matching pair passes.
    assert _errors() == [], _errors()

    # Different images in CI and the release fail.
    drift = _errors(ci={"ios_os": "xcode-28"})
    assert any("different runner images" in e for e in drift), drift

    # The floating label fails, even when both workflows agree on it.
    floating = _errors(release={"ios_os": "macos-latest"}, ci={"ios_os": "macos-latest"})
    assert any("macos-latest" in e for e in floating), floating

    # A fixed runs-on makes the matrix os decorative.
    fixed = _errors(ci={"runs_on": "macos-latest"})
    assert any("runs-on" in e for e in fixed), fixed

    # The SDK floor check must run, and a commented-out call does not count.
    unguarded = _errors(release={"guard": "# " + _GUARD})
    assert any("never runs" in e for e in unguarded), unguarded

    # A workflow with no iOS entry fails.
    none = _check_texts(_workflow("platform"), _workflow("target").replace("target: ios", "target: tvos"))
    assert any("expected one matrix entry" in e for e in none), none

    # Both legs without an os of their own fail, though they agree.
    no_os = _check_texts(
        _workflow("platform").replace("            os: xcode-27\n", ""),
        _workflow("target").replace("            os: xcode-27\n", ""),
    )
    assert any("no os of its own" in e for e in no_os), no_os

    # The SDK floor check in a later job does not count for the iOS leg's job.
    elsewhere = _errors(release={"guard": "echo build", "other_step": _GUARD})
    assert any("never runs" in e for e in elsewhere), elsewhere

    # Quoting does not make the same label differ.
    assert _errors(release={"ios_os": "'xcode-27'"}, ci={"ios_os": '"xcode-27"'}) == []

    # An os: inside a nested map of the entry is not the leg's runner.
    nested = """\
        include:
          - platform: ios
            env:
              os: xcode-27
            os: macos-latest
"""
    assert check.ios_leg_os(nested, "platform") == ["macos-latest"], check.ios_leg_os(nested, "platform")

    # The real workflows pass.
    real = check.check()
    assert real == [], real


def main() -> int:
    _cases()
    print("all check_ios_build_runner tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
