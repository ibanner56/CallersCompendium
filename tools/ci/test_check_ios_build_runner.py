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
"""

_GUARD = "python3 tools/ci/check_ios_sdk_floor.py"


def _workflow(key: str, ios_os: str = "xcode-27", runs_on: str = "${{ matrix.os }}", guard: str = _GUARD) -> str:
    return _WORKFLOW.format(key=key, ios_os=ios_os, runs_on=runs_on, guard=guard)


def _tree(release: str, ci: str) -> Path:
    root = Path(tempfile.mkdtemp())
    (root / ".github/workflows").mkdir(parents=True)
    (root / ".github/workflows/release.yml").write_text(release, encoding="utf-8")
    (root / ".github/workflows/ci.yml").write_text(ci, encoding="utf-8")
    return root


def _errors(**overrides: dict[str, str]) -> list[str]:
    release = _workflow("platform", **overrides.get("release", {}))
    ci = _workflow("target", **overrides.get("ci", {}))
    return check.check(_tree(release, ci))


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
    root = _tree(_workflow("platform"), _workflow("target").replace("target: ios", "target: tvos"))
    assert any("expected one build matrix entry" in e for e in check.check(root))

    # The real workflows pass.
    real = check.check()
    assert real == [], real


def main() -> int:
    _cases()
    print("all check_ios_build_runner tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
