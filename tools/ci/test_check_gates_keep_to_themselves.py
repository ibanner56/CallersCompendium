#!/usr/bin/env python3
"""Tests for tools/ci/check_gates_keep_to_themselves.py.

Each rule is shown to catch a gate that breaks it, and a gate that keeps to
itself is shown to pass: every check is run against a small repository of its
own and a stand-in for the gates, so that each verdict could have gone the
other way. The watch needs Linux; elsewhere the tests that use it return, and
the one for what the script says off Linux runs instead.

Run:  python3 tools/ci/test_check_gates_keep_to_themselves.py
"""

from __future__ import annotations

import importlib.util
import io
import subprocess
import sys
import tempfile
from contextlib import redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SPEC = importlib.util.spec_from_file_location(
    "check_gates_keep_to_themselves", ROOT / "tools" / "ci" / "check_gates_keep_to_themselves.py"
)
assert SPEC and SPEC.loader
guard = importlib.util.module_from_spec(SPEC)
# Its dataclasses look the module up by name as they are made.
sys.modules[SPEC.name] = guard
SPEC.loader.exec_module(guard)

LINUX = sys.platform.startswith("linux")


def _repository(work: Path) -> Path:
    """A repository with one tracked file, and `build/` ignored."""
    tree = work / "tree"
    tree.mkdir()
    for command in (
        ("git", "init", "--quiet"),
        ("git", "config", "user.email", "test@example.invalid"),
        ("git", "config", "user.name", "test"),
    ):
        subprocess.run(command, cwd=tree, check=True)
    (tree / "tracked.txt").write_text("tracked\n", encoding="utf-8")
    (tree / ".gitignore").write_text("build/\n", encoding="utf-8")
    subprocess.run(("git", "add", "."), cwd=tree, check=True)
    subprocess.run(("git", "commit", "--quiet", "-m", "start"), cwd=tree, check=True)
    return tree


def _gate(body: str) -> tuple[str, ...]:
    """A stand-in for the gates: Python run in the repository, with `os`,
    `sys`, `tempfile` and `Path` to hand."""
    return (sys.executable, "-c", "import os, sys, tempfile\nfrom pathlib import Path\n" + body)


def _check(body: str):
    with tempfile.TemporaryDirectory(prefix="gates-test-") as name:
        work = Path(name)
        tree = _repository(work)
        return guard.check(tree, work, _gate(body))


def test_a_gate_that_keeps_to_itself_passes_and_its_writes_are_seen() -> None:
    """The control: a gate that writes under names made for the run, in the
    temporary directory and in an ignored directory, passes, and the watch
    saw both writes, so a pass is not a watch that saw nothing."""
    if not LINUX:
        return
    found, runs = _check(
        "fd, _ = tempfile.mkstemp(); os.write(fd, b'x'); os.close(fd)\n"
        "Path('build').mkdir(exist_ok=True)\n"
        "fd, _ = tempfile.mkstemp(dir='build'); os.close(fd)\n"
    )
    assert found == [], found
    for seen in runs:
        # Beside the gate's file, `tempfile` writes and removes a probe of
        # its own, under a random name, to find a directory it can write to.
        assert any(name.startswith("tmp") for name in seen.temporary), seen
        assert any(name.startswith("build/tmp") for name in seen.ignored), seen


def test_a_write_to_a_tracked_path_fails() -> None:
    if not LINUX:
        return
    found, _ = _check("Path('tracked.txt').write_text('changed\\n')\n")
    assert any("a path git tracks: tracked.txt" in line for line in found), found


def test_a_write_to_an_untracked_path_fails() -> None:
    if not LINUX:
        return
    found, _ = _check("Path('stray.txt').write_text('x')\nos.remove('stray.txt')\n")
    assert any("untracked: stray.txt" in line for line in found), found


def test_a_write_in_git_fails() -> None:
    if not LINUX:
        return
    found, _ = _check("Path('.git', 'stray').write_text('x')\nos.remove('.git/stray')\n")
    assert any("in .git: .git/stray" in line for line in found), found


def test_the_same_name_in_the_temporary_directory_in_both_runs_fails() -> None:
    if not LINUX:
        return
    found, _ = _check("Path(tempfile.gettempdir(), 'fixed.json').write_text('{}')\n")
    assert found == [
        "the same name written in both runs, at the top of the temporary directory: fixed.json"
    ], found


def test_the_same_name_in_an_ignored_directory_in_both_runs_fails() -> None:
    """And the ignored directory itself, made by both runs, is not one."""
    if not LINUX:
        return
    found, _ = _check(
        "Path('build').mkdir(exist_ok=True)\nPath('build', 'out.txt').write_text('x')\n"
    )
    assert found == [
        "the same name written in both runs, in an ignored directory: build/out.txt"
    ], found


def test_bytecode_caches_are_not_held_against_a_gate() -> None:
    if not LINUX:
        return
    found, runs = _check(
        "Path('build').mkdir(exist_ok=True)\n"
        "Path('build', 'mod.py').write_text('X = 1\\n')\n"
        "sys.path.insert(0, 'build')\nimport mod\n"
        "fd, _ = tempfile.mkstemp(dir='build'); os.close(fd)\n"
    )
    # build/mod.py is the same name both times: the one finding. Its cache is
    # not one.
    assert all("__pycache__" not in line for line in found), found
    assert any(seen.bytecode for seen in runs), runs


def test_a_gate_that_fails_gives_no_verdict() -> None:
    if not LINUX:
        return
    try:
        _check("sys.exit(3)\n")
    except guard.CannotWatch as error:
        assert "exit 3" in str(error), error
    else:
        raise AssertionError("a failed run was given a verdict")


def test_the_findings_are_read_from_both_runs() -> None:
    """A write that breaks the rule is reported whichever run made it; a
    name is the same name only when both runs wrote it."""
    first = guard.Seen(
        frozenset({".git/x (made)"}), frozenset(), frozenset(),
        frozenset({"build/a"}), frozenset(), frozenset({"t1"}),
    )
    second = guard.Seen(
        frozenset(), frozenset({"tracked.txt (written)"}), frozenset({"stray (made)"}),
        frozenset({"build/b"}), frozenset(), frozenset({"t2"}),
    )
    assert guard.findings(first, second) == [
        "a write in .git: .git/x (made)",
        "a write to a path git tracks: tracked.txt (written)",
        "a write to a path git would list as untracked: stray (made)",
    ], guard.findings(first, second)


def test_off_linux_it_says_it_did_not_check() -> None:
    real = guard.sys.platform
    guard.sys.platform = "darwin"
    try:
        said = io.StringIO()
        with redirect_stdout(said):
            code = guard.main()
    finally:
        guard.sys.platform = real
    assert code == 2, code
    assert said.getvalue().startswith("NOT CHECKED"), said.getvalue()


def main() -> int:
    tests = [value for name, value in sorted(globals().items()) if name.startswith("test_")]
    for test in tests:
        test()
    print(f"OK: {len(tests)} gate-isolation tests passed" + ("" if LINUX else " (the watched ones return off Linux)"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
