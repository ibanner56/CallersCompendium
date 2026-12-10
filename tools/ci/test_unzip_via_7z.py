#!/usr/bin/env python3
"""Tests for tools/ci/unzip_via_7z.sh and tools/ci/provide_unzip.sh.

Pure-stdlib, assert-based (matching the rest of ``tools/*/test_*.py``). Run::

    python3 tools/ci/test_unzip_via_7z.py

The shim cases run the real script against a real 7-Zip, so they need ``7z``
on PATH, as the Windows and Ubuntu runner images have it. Without one they
fail rather than pass unseen; set ``ALLOW_NO_7Z=1`` to skip them, visibly.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SHIM = HERE / "unzip_via_7z.sh"
PROVIDE = HERE / "provide_unzip.sh"
REPO = HERE.parents[1]
BASH = shutil.which("bash") or "bash"


def _zip(path: Path, files: dict[str, str]) -> None:
    with zipfile.ZipFile(path, "w") as archive:
        for name, text in files.items():
            archive.writestr(name, text)


def _shim(*args: str) -> subprocess.CompletedProcess:
    # From an empty directory, with no input and a time limit: a shim that
    # ignored -d, or let 7-Zip ask before overwriting, fails here instead of
    # writing into the checkout or waiting forever.
    with tempfile.TemporaryDirectory() as cwd:
        try:
            return subprocess.run(
                [BASH, str(SHIM), *args],
                cwd=cwd,
                stdin=subprocess.DEVNULL,
                capture_output=True,
                text=True,
                check=False,
                timeout=60,
            )
        except subprocess.TimeoutExpired:
            raise AssertionError(f"unzip shim did not finish: {args}") from None


def test_unpacks_the_way_flutter_action_calls_it() -> None:
    """`unzip -q -o <archive> -d <dir>`, into a directory with a space in its
    name, twice: the second run overwrites what the first wrote."""
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        archive = root / "sdk.zip"
        dest = root / "runner temp"
        _zip(archive, {"flutter/bin/flutter": "one", "flutter/version": "3.50.2"})
        result = _shim("-q", "-o", str(archive), "-d", str(dest))
        assert result.returncode == 0, result.stderr
        assert (dest / "flutter" / "bin" / "flutter").read_text() == "one"
        assert (dest / "flutter" / "version").read_text() == "3.50.2"
        _zip(archive, {"flutter/bin/flutter": "two"})
        result = _shim("-q", "-o", str(archive), "-d", str(dest))
        assert result.returncode == 0, result.stderr
        assert (dest / "flutter" / "bin" / "flutter").read_text() == "two"


def test_fails_on_a_broken_archive() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        archive = Path(tmp) / "sdk.zip"
        archive.write_bytes(b"not a zip")
        result = _shim("-q", "-o", str(archive), "-d", str(Path(tmp) / "out"))
        assert result.returncode != 0


def test_refuses_any_other_call() -> None:
    """Options it does not implement must fail, not be silently ignored."""
    with tempfile.TemporaryDirectory() as tmp:
        archive = Path(tmp) / "a.zip"
        _zip(archive, {"a": "a"})
        for args in (
            ["-l", str(archive)],
            ["-q", str(archive), "a", "-d", tmp],
            ["-q", "-o"],
            ["-q", str(archive), "-d"],
        ):
            result = _shim(*args)
            assert result.returncode == 2, (args, result.returncode, result.stderr)


def _provide(path_dirs: list[Path], runner_temp: Path, github_path: Path):
    env = {
        "PATH": os.pathsep.join(str(d) for d in path_dirs),
        "RUNNER_TEMP": str(runner_temp),
        "GITHUB_PATH": str(github_path),
    }
    return subprocess.run(
        [BASH, str(PROVIDE)], env=env, capture_output=True, text=True, check=False
    )


def _bin_with(root: Path, tools: list[str]) -> Path:
    """A PATH directory holding only the coreutils the script needs and the
    named tools, linked from the real PATH."""
    bin_dir = root / "bin"
    bin_dir.mkdir()
    for tool in ["mkdir", "cp", "chmod", "dirname", *tools]:
        found = shutil.which(tool)
        assert found, f"{tool} is not on PATH"
        (bin_dir / tool).symlink_to(found)
    return bin_dir


def test_provide_adds_the_shim_only_when_unzip_is_missing() -> bool | None:
    if os.name != "posix":
        print("SKIP the PATH set-up below uses symlinks")
        return False
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        github_path = root / "github_path"
        github_path.touch()
        bin_dir = _bin_with(root, ["7z", "bash", "env"])
        result = _provide([bin_dir], root, github_path)
        assert result.returncode == 0, result.stdout + result.stderr
        added = github_path.read_text().splitlines()
        assert added == [str(root / "unzip-shim")], added
        assert (root / "unzip-shim" / "unzip").read_text() == SHIM.read_text()
        # Called as flutter-action calls it: by name, through PATH, so a lost
        # shebang or executable bit fails here.
        archive = root / "sdk.zip"
        _zip(archive, {"flutter/version": "3.50.2"})
        unpacked = subprocess.run(
            ["unzip", "-q", "-o", str(archive), "-d", str(root / "out")],
            env={"PATH": os.pathsep.join([str(root / "unzip-shim"), str(bin_dir)])},
            cwd=root,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
        assert unpacked.returncode == 0, unpacked.stderr
        assert (root / "out" / "flutter" / "version").read_text() == "3.50.2"

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        github_path = root / "github_path"
        github_path.touch()
        fake_unzip = root / "real"
        fake_unzip.mkdir()
        (fake_unzip / "unzip").write_text("#!/bin/sh\n")
        (fake_unzip / "unzip").chmod(0o755)
        bin_dir = _bin_with(root, ["7z"])
        result = _provide([fake_unzip, bin_dir], root, github_path)
        assert result.returncode == 0, result.stdout + result.stderr
        assert github_path.read_text() == "", "a real unzip is left alone"

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        github_path = root / "github_path"
        github_path.touch()
        result = _provide([_bin_with(root, [])], root, github_path)
        assert result.returncode == 1
        assert "Neither unzip nor 7z" in result.stdout, result.stdout


def _jobs(text: str) -> dict[str, str]:
    """A workflow's jobs, each as the text of its block, keyed by its id."""
    body = text[text.index("\njobs:\n") :]
    jobs: dict[str, list[str]] = {}
    current = None
    for line in body.splitlines()[2:]:
        if re.fullmatch(r"  [A-Za-z0-9_-]+:", line):
            current = line.strip()[:-1]
            jobs[current] = []
        elif current is not None:
            jobs[current].append(line)
    return {name: "\n".join(lines) for name, lines in jobs.items()}


def _steps(block: str) -> list[str]:
    """A job's steps, each as its text without comment lines."""
    lines = [l for l in block.splitlines() if not l.strip().startswith("#")]
    steps: list[list[str]] = []
    for line in lines:
        if re.match(r"      - ", line):
            steps.append([line])
        elif steps and (line.startswith("        ") or not line.strip()):
            steps[-1].append(line)
        elif steps and not line.startswith("      "):
            break  # past the steps list
    return ["\n".join(step) for step in steps]


def test_every_windows_flutter_setup_runs_it_first() -> None:
    """In each workflow job with a Windows leg that sets up Flutter, a step
    that runs the shim script, on exactly that leg, comes before
    subosito/flutter-action."""
    seen = 0
    for name in ("ci.yml", "release.yml"):
        text = (REPO / ".github" / "workflows" / name).read_text(encoding="utf-8")
        for job, block in _jobs(text).items():
            leg = re.search(
                r"^\s*- (\w+): windows\n(?:[ \t]+\w+: .*\n)*?[ \t]+os: windows-", block, re.M
            )
            if not leg or "subosito/flutter-action@" not in block:
                continue
            seen += 1
            key = leg.group(1)
            steps = _steps(block)
            setup = next(i for i, s in enumerate(steps) if "subosito/flutter-action@" in s)
            shim = [
                i
                for i, s in enumerate(steps)
                if re.search(r"^\s+run: bash tools/ci/provide_unzip\.sh$", s, re.M)
            ]
            assert shim, f"{name} job {job}: no step runs provide_unzip.sh"
            step = steps[shim[0]]
            assert shim[0] < setup, f"{name} job {job}: provide_unzip.sh runs after flutter-action"
            condition = re.search(r"^\s+if: (.+)$", step, re.M)
            assert condition and condition.group(1).strip() == f"matrix.{key} == 'windows'", (
                f"{name} job {job}: the shim step must run on the Windows leg "
                f"(if: matrix.{key} == 'windows'), not {condition.group(1) if condition else 'always'}"
            )
    assert seen == 2, f"expected the build jobs of ci.yml and release.yml, saw {seen}"


def main() -> int:
    has_7z = shutil.which("7z") is not None
    if not has_7z and os.environ.get("ALLOW_NO_7Z") != "1":
        print("FAIL: 7z is not on PATH (set ALLOW_NO_7Z=1 to skip the shim cases)")
        return 1
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    ran = 0
    for test in tests:
        if not has_7z and test.__name__ != "test_every_windows_flutter_setup_runs_it_first":
            print(f"SKIP {test.__name__}: no 7z")
            continue
        if test() is not False:
            ran += 1
    print(f"OK: {ran} unzip shim tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
