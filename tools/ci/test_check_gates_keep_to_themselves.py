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
    """A repository with one tracked file, and `build/`, `*.lock` and
    `__pycache__/` ignored."""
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
    (tree / ".gitignore").write_text("build/\n*.lock\n__pycache__/\n", encoding="utf-8")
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
        "fd, name = tempfile.mkstemp(); os.write(fd, b'x'); os.close(fd); os.remove(name)\n"
        "Path('build').mkdir(exist_ok=True)\n"
        "fd, _ = tempfile.mkstemp(dir='build'); os.close(fd)\n"
    )
    assert found == [], found
    for seen in runs:
        # Beside the gate's file, `tempfile` writes and removes a probe of
        # its own, under a random name, to find a directory it can write to.
        assert any(name.startswith("tmp") for name in seen.temporary), seen
        assert any(name.startswith("build/tmp") for name in seen.ignored), seen


def test_a_write_that_stays_in_a_directory_made_under_the_watch_is_seen() -> None:
    """A gate makes a directory and writes into it at once, so the watch can
    reach that directory after the write. The write is in the directory's
    listing if the listing comes after it, and in the watch's events if the
    watch is on the directory before it. A write in the gap between a listing
    and the watch is in neither, so the watch is put on first. The write here
    is made in that gap, as the watch is added, so the test does not depend on
    timing. It covers a write that stays; one made and removed in the gap is
    not seen (see the module docstring)."""
    if not LINUX:
        return
    with tempfile.TemporaryDirectory(prefix="gates-test-") as name:
        tree = Path(name) / "tree"
        tree.mkdir()
        made = tree / "build"
        made.mkdir()
        written = made / "written-in-the-gap"
        watch = guard.Watch()
        try:
            add = watch._add

            def add_after_a_write(directory: Path) -> int:
                if directory == made and not written.exists():
                    written.write_text("x", encoding="utf-8")
                return add(directory)

            watch._add = add_after_a_write  # type: ignore[method-assign]
            found = watch._follow(made)
        finally:
            watch.close()
    assert any(write.path == written for write in found), found


def test_a_directory_made_in_the_gap_is_walked_into() -> None:
    """A directory made, with a file in it, in the gap before the watch
    reaches its parent: the file is seen only if the walk goes down into the
    directory the listing found, as it must, not just the parent's entries."""
    if not LINUX:
        return
    with tempfile.TemporaryDirectory(prefix="gates-test-") as name:
        tree = Path(name) / "tree"
        tree.mkdir()
        made = tree / "build"
        made.mkdir()
        nested = made / "sub"
        written = nested / "written-in-the-gap"
        watch = guard.Watch()
        try:
            add = watch._add

            def add_after_a_nested_write(directory: Path) -> int:
                if directory == made and not written.exists():
                    nested.mkdir()
                    written.write_text("x", encoding="utf-8")
                return add(directory)

            watch._add = add_after_a_nested_write  # type: ignore[method-assign]
            found = watch._follow(made)
        finally:
            watch.close()
    assert any(write.path == written for write in found), found


def test_what_a_run_leaves_in_the_temporary_directory_fails() -> None:
    """A name of the run's own, but not removed: each run of preflight adds
    to the temporary directory for good."""
    if not LINUX:
        return
    found, _ = _check("fd, _ = tempfile.mkstemp(prefix='left-'); os.close(fd)\n")
    assert len(found) == 4 and all(
        line.startswith("left in the temporary directory after run ") and ": left-" in line for line in found
    ), found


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
    found, _ = _check(
        "p = Path(tempfile.gettempdir(), 'fixed.json')\np.write_text('{}')\np.unlink()\n"
    )
    assert found == [
        "the same name written in both runs of a pair, at the top of the temporary directory: fixed.json"
    ], found


def test_the_same_name_in_an_ignored_directory_in_both_runs_fails() -> None:
    """And the ignored directory itself, made by both runs, is not one."""
    if not LINUX:
        return
    found, _ = _check(
        "Path('build').mkdir(exist_ok=True)\nPath('build', 'out.txt').write_text('x')\n"
    )
    assert found == [
        "the same name written in both runs of a pair, in an ignored directory: build/out.txt"
    ], found


def test_a_fixed_name_made_and_removed_inside_an_ignored_directory_fails() -> None:
    """What the `user-docs` tests did before they were fixed: a directory of
    a fixed name, made under `build/` and removed again. Where `build/` was
    itself new to a run, the directory inside it can come and go before the
    watch reaches it; two of the runs start with `build/` already there."""
    if not LINUX:
        return
    found, _runs = _check(
        "import shutil\n"
        "os.makedirs('build/fixed', exist_ok=True)\n"
        "Path('build/fixed/out').write_text('x')\n"
        "shutil.rmtree('build/fixed')\n"
    )
    assert "the same name written in both runs of a pair, in an ignored directory: build/fixed/" in found, found


def test_a_fixed_name_written_only_where_the_directory_was_there_fails() -> None:
    """The other half of the first-run case: a gate that writes a fixed name
    only into a directory that was there when it started, as a cache does.
    Only the runs that start with the ignored directories made see it."""
    if not LINUX:
        return
    found, _ = _check(
        "existed = Path('build').exists()\n"
        "Path('build').mkdir(exist_ok=True)\n"
        "if existed:\n    Path('build', 'fixed').write_text('x')\n"
    )
    assert found == [
        "the same name written in both runs of a pair, in an ignored directory: build/fixed"
    ], found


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
        "the same name written in both runs of a pair, in an ignored directory: build/cache.json"
    ], found


def test_a_name_written_only_by_a_first_run_fails() -> None:
    """A first run in a new checkout finds no ignored directory at all, and
    two first runs at once both make the one they write in, and what they
    write there."""
    if not LINUX:
        return
    found, _ = _check(
        "if not Path('build').exists():\n"
        "    Path('build').mkdir()\n    Path('build', 'stamp').write_text('x')\n"
    )
    assert "the same name written in both runs of a pair, in an ignored directory: build/stamp" in found, found


def test_a_loose_ignored_file_written_where_it_is_missing_fails() -> None:
    if not LINUX:
        return
    found, _ = _check("p = Path('gates.lock')\nif not p.exists():\n    p.write_text('x')\n")
    assert found == [
        "the same name written in both runs of a pair, in an ignored directory: gates.lock"
    ], found


def test_an_untracked_file_left_behind_fails_though_only_a_first_run_writes_it() -> None:
    if not LINUX:
        return
    found, _ = _check("p = Path('stray.txt')\nif not p.exists():\n    p.write_text('x')\n")
    assert any("untracked: stray.txt" in line for line in found), found


def test_a_write_in_git_made_only_where_it_is_missing_fails() -> None:
    if not LINUX:
        return
    found, _ = _check("p = Path('.git', 'stamp')\nif not p.exists():\n    p.write_text('x')\n")
    assert any("in .git: .git/stamp" in line for line in found), found


def test_a_tracked_file_touched_without_being_written_fails() -> None:
    """Its times changed: a build tool reads that as a change."""
    if not LINUX:
        return
    found, _ = _check("os.utime('tracked.txt')\n")
    assert any("a path git tracks: tracked.txt (its times or permissions changed)" in line for line in found), found


def test_a_write_by_what_a_run_left_running_is_seen() -> None:
    """A process the gates started can write after they have ended. The
    watch goes on until nothing the run started is left."""
    if not LINUX:
        return
    found, _ = _check(
        "import subprocess\n"
        "subprocess.Popen([sys.executable, '-c', "
        "'import time, pathlib; time.sleep(0.3); pathlib.Path(\"tracked.txt\").write_text(\"late\\\\n\")'])\n"
    )
    assert any("a path git tracks: tracked.txt" in line for line in found), found


def test_a_write_by_a_process_that_left_the_run_s_session_is_seen() -> None:
    """One that starts a session of its own, as a daemon does, is still
    under the check, and still waited for."""
    if not LINUX:
        return
    found, _ = _check(
        "import subprocess\n"
        "subprocess.Popen([sys.executable, '-c', "
        "'import time, pathlib; time.sleep(0.3); pathlib.Path(\"tracked.txt\").write_text(\"late\\\\n\")'], "
        "start_new_session=True)\n"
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
    # And it is not left running by the check either.
    assert guard.descendants() == [], guard.descendants()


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


def test_a_directory_gone_before_it_could_be_watched_is_not_a_failure_to_watch() -> None:
    """A directory made and removed again at once is reported as made by the
    watch on its parent; that the watch then finds nothing there to follow is
    not a watch that failed. Whether a run gets there first is a race, so
    this asks it directly."""
    if not LINUX:
        return
    with tempfile.TemporaryDirectory(prefix="gates-test-") as name:
        watch = guard.Watch()
        try:
            assert watch._add(Path(name, "gone")) == -1
        finally:
            watch.close()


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
    code, said = _main("fd, name = tempfile.mkstemp(); os.close(fd); os.remove(name)\n")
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


def test_a_fixed_name_that_is_not_bytecode_in_a_bytecode_cache_fails() -> None:
    if not LINUX:
        return
    found, _ = _check(
        "os.makedirs('build/__pycache__', exist_ok=True)\n"
        "Path('build/__pycache__/state.json').write_text('x')\n"
    )
    assert found == [
        "the same name written in both runs of a pair, in an ignored directory: build/__pycache__/state.json"
    ], found


def test_a_gate_that_removes_an_ignored_directory_fails_though_it_makes_it_again() -> None:
    """Removing `build/` takes another run's files with it, whatever their
    names; that the directory is there again after the run does not excuse
    it, though a gate that only makes it, and leaves it, is excused."""
    if not LINUX:
        return
    found, _ = _check(
        "import shutil\n"
        "shutil.rmtree('build', ignore_errors=True)\n"
        "os.makedirs('build')\n"
        "fd, _ = tempfile.mkstemp(dir='build'); os.close(fd)\n"
    )
    assert found == [
        f"a write to a file another run left: build/{guard.LEFT_BY_ANOTHER_RUN} (removed)",
        "the same name written in both runs of a pair, in an ignored directory: build/",
    ], found


def test_a_gate_that_reads_what_another_run_left_passes() -> None:
    """The control for the file that stands for another run's: listing and
    reading it is no write, and a file of the same name of the gate's own,
    under a directory made for the run, is not it."""
    if not LINUX:
        return
    found, runs = _check(
        "Path('build').mkdir(exist_ok=True)\n"
        "for top in (Path('build'), Path(tempfile.gettempdir())):\n"
        "    for p in top.iterdir():\n"
        "        if p.is_file():\n            p.read_bytes()\n"
        "Path(tempfile.mkdtemp(dir='build'), 'left-by-another-run').write_text('x')\n"
    )
    assert found == [], found
    assert all(not seen.disturbed for seen in runs), runs


def test_a_gate_that_empties_a_bytecode_cache_passes() -> None:
    """Bytecode caches need no care: what is in one is made again."""
    if not LINUX:
        return
    found, _ = _check(
        "p = Path('__pycache__')\np.mkdir(exist_ok=True)\n"
        "for q in p.iterdir():\n    q.unlink()\n"
        "(p / 'mod.cpython-313.pyc').write_bytes(b'')\n"
    )
    assert found == [], found


def test_a_gate_that_empties_an_ignored_directory_it_did_not_make_fails() -> None:
    """Emptying `build/` without removing it takes another run's files with
    it too: two of the runs find a file of another run's there."""
    if not LINUX:
        return
    found, _ = _check(
        "Path('build').mkdir(exist_ok=True)\n"
        "fd, _ = tempfile.mkstemp(dir='build'); os.close(fd)\n"
        "for p in Path('build').iterdir():\n    p.unlink()\n"
    )
    assert found == [
        f"a write to a file another run left: build/{guard.LEFT_BY_ANOTHER_RUN} (removed)"
    ], found


def test_an_ignored_directory_only_a_first_run_leaves_is_there_for_the_last_two() -> None:
    """A gate that makes `build/` only the first time, and empties it every
    time, empties another run's: the last two runs start with what either of
    the first two left, not only the second."""
    if not LINUX:
        return
    found, _ = _check(
        "count = Path('..', 'count')\n"
        "n = int(count.read_text()) if count.exists() else 0\n"
        "count.write_text(str(n + 1))\n"
        "if n == 0:\n    Path('build').mkdir()\n"
        "if Path('build').exists():\n"
        "    for p in Path('build').iterdir():\n        p.unlink()\n"
    )
    assert found == [
        f"a write to a file another run left: build/{guard.LEFT_BY_ANOTHER_RUN} (removed)"
    ], found


def test_a_gate_that_empties_the_temporary_directory_fails() -> None:
    if not LINUX:
        return
    found, _ = _check(
        "top = Path(tempfile.gettempdir())\n"
        "for p in top.iterdir():\n    p.unlink()\n"
    )
    assert found == [
        f"a write to a file another run left: {guard.LEFT_BY_ANOTHER_RUN} (removed), at the top of the temporary directory"
    ], found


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
    """A stand-in that exits with `code` on its `run`th time (from 0) and
    passes on the others, counting in a file beside the repository, where
    nothing is watched."""
    return (
        "count = Path('..', 'count')\n"
        "n = int(count.read_text()) if count.exists() else 0\n"
        "count.write_text(str(n + 1))\n"
        f"sys.exit({code} if n == {run} else 0)\n"
    )


def test_a_run_that_fails_gives_no_verdict_whichever_it_is() -> None:
    if not LINUX:
        return
    for run in range(4):
        try:
            _check(_fails_on(run, 5))
        except guard.CannotWatch as error:
            assert f"run {run + 1} of the gates failed (exit 5)" in str(error), error
        else:
            raise AssertionError(f"a failed run {run + 1} was given a verdict")


def test_the_findings_are_read_from_every_run_and_each_pair() -> None:
    """A write that breaks the rule is reported whichever run made it; a
    name is the same name only when both runs of a pair wrote it."""
    def seen(in_git=(), tracked=(), untracked=(), ignored=(), temporary=()):
        return guard.Seen(
            frozenset(in_git), frozenset(tracked), frozenset(untracked),
            frozenset(ignored), frozenset(), frozenset(temporary),
        )

    runs = [
        seen(in_git={".git/x (made)"}, ignored={"build/a"}, temporary={"t"}),
        seen(ignored={"build/a"}, temporary={"u"}),
        seen(tracked={"tracked.txt (written)"}, ignored={"build/b"}, temporary={"u"}),
        seen(untracked={"stray (made)"}, ignored={"build/c"}, temporary={"t"}),
    ]
    assert guard.findings(runs) == [
        "a write in .git: .git/x (made)",
        "a write to a path git tracks: tracked.txt (written)",
        "a write to a path git would list as untracked: stray (made)",
        "the same name written in both runs of a pair, in an ignored directory: build/a",
    ], guard.findings(runs)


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
