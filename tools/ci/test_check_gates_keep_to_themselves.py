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
        ("git", "config", "commit.gpgsign", "false"),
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


def _main(body: str, dirty: bool = False) -> tuple[int, str]:
    """`main` on a repository of its own, with a stand-in for the gates."""
    with tempfile.TemporaryDirectory(prefix="gates-test-") as name:
        root = _repository(Path(name))
        if dirty:
            (root / "tracked.txt").write_text("uncommitted\n", encoding="utf-8")
        said = io.StringIO()
        with redirect_stdout(said):
            code = guard.main(root, _gate(body))
        return code, said.getvalue()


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


def test_a_fixed_name_made_and_removed_inside_an_ignored_directory_fails() -> None:
    """What the `user-docs` tests did before they were fixed: a directory of
    a fixed name, made under `build/` and removed again. Where `build/` was
    itself new to the first run, the directory inside it came and went before
    the watch reached it, and the rule, which wants a name in both runs, saw
    it in one; each watched run now starts with `build/` there and empty."""
    if not LINUX:
        return
    for _ in range(3):
        found, _runs = _check(
            "import shutil\n"
            "os.makedirs('build/fixed', exist_ok=True)\n"
            "Path('build/fixed/out').write_text('x')\n"
            "shutil.rmtree('build/fixed')\n"
        )
        assert "the same name written in both runs, in an ignored directory: build/fixed/" in found, found


def test_a_file_made_only_where_it_is_missing_fails() -> None:
    """Two runs at once can both find it missing and both write it, though
    one after another the second finds the first's and writes nothing."""
    if not LINUX:
        return
    found, _ = _check(
        "Path('build').mkdir(exist_ok=True)\n"
        "p = Path('build', 'cache.json')\n"
        "if not p.exists():\n    p.write_text('{}')\n"
    )
    assert found == [
        "the same name written in both runs, in an ignored directory: build/cache.json"
    ], found


def test_a_write_by_what_a_run_left_running_is_seen() -> None:
    """A process the gates started can write after they have ended. The
    watch goes on until nothing the run started is left."""
    if not LINUX:
        return
    found, _ = _check(
        "import subprocess\n"
        "subprocess.Popen([sys.executable, '-c', "
        "'import time, pathlib; time.sleep(1); pathlib.Path(\"tracked.txt\").write_text(\"late\\\\n\")'])\n"
    )
    assert any("a path git tracks: tracked.txt" in line for line in found), found


def test_what_a_run_leaves_running_for_good_gives_no_verdict() -> None:
    if not LINUX:
        return
    was = guard.OUTLIVED_SECONDS
    guard.OUTLIVED_SECONDS = 1.0
    try:
        _check(
            "import subprocess\n"
            "subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(600)'])\n"
        )
    except guard.CannotWatch as error:
        assert "still running" in str(error), error
    else:
        raise AssertionError("a run that left a process running was given a verdict")
    finally:
        guard.OUTLIVED_SECONDS = was


def test_a_watch_that_sees_nothing_gives_no_verdict() -> None:
    """A watch that reported nothing would pass every gate: the control
    write it must see first stops the check."""
    if not LINUX:
        return
    drain = guard.Watch.drain
    guard.Watch.drain = lambda self, wait=0.0: []
    try:
        _check("pass\n")
    except guard.CannotWatch as error:
        assert "was not reported" in str(error), error
    else:
        raise AssertionError("a watch that saw nothing was given a verdict")
    finally:
        guard.Watch.drain = drain


def test_lost_events_give_no_verdict() -> None:
    overflow = guard._HEADER.pack(-1, guard.IN_Q_OVERFLOW, 0, 0)
    try:
        guard.events(overflow, {})
    except guard.CannotWatch as error:
        assert "lost" in str(error), error
    else:
        raise AssertionError("an overflowed queue was read as complete")


def test_main_passes_fails_and_gives_no_verdict_as_the_gates_do() -> None:
    if not LINUX:
        return
    code, said = _main("fd, _ = tempfile.mkstemp(); os.close(fd)\n")
    assert code == 0 and said.splitlines()[-1].startswith("OK"), (code, said)
    code, said = _main("Path('tracked.txt').write_text('changed\\n')\n")
    assert code == 1 and "FAIL: " in said and "tracked.txt" in said, (code, said)
    code, said = _main("sys.exit(4)\n")
    assert code == 1 and said.startswith("NOT CHECKED") and "exit 4" in said, (code, said)
    code, said = _main("pass\n", dirty=True)
    assert code == 0 and said.startswith("note: 1 uncommitted path(s)"), (code, said)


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


def _fails_on(run: int, code: int) -> str:
    """A stand-in that exits with `code` on its `run`th time (0 is the first,
    unwatched, run) and passes on the others, counting in a file beside the
    repository, where nothing is watched."""
    return (
        "count = Path('..', 'count')\n"
        "n = int(count.read_text()) if count.exists() else 0\n"
        "count.write_text(str(n + 1))\n"
        f"sys.exit({code} if n == {run} else 0)\n"
    )


def test_a_first_run_that_fails_gives_no_verdict() -> None:
    if not LINUX:
        return
    try:
        _check(_fails_on(0, 6))
    except guard.CannotWatch as error:
        assert "first" in str(error) and "exit 6" in str(error), error
    else:
        raise AssertionError("a failed first run was given a verdict")


def test_a_watched_run_that_fails_gives_no_verdict() -> None:
    if not LINUX:
        return
    for run in (1, 2):
        try:
            _check(_fails_on(run, 5))
        except guard.CannotWatch as error:
            assert f"run {run} of the gates failed (exit 5)" in str(error), error
        else:
            raise AssertionError(f"a failed watched run {run} was given a verdict")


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
