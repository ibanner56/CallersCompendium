#!/usr/bin/env python3
"""Guard: each of preflight's Python gates keeps to itself.

`tools/preflight.py` runs its Python gates several at a time, and a second run
can be going in the same checkout. That is safe only while no gate depends on
what another writes, so the comment on `Step.fast` asks of every gate: nothing
written that git tracks or would list as untracked, nothing in `.git`, and
whatever else it writes, in the temporary directory or an ignored one such as
`build/`, under a name made for that run.

This runs every Python gate twice, in a clone of the checkout made for the
purpose, with an inotify watch on every directory of the clone and on each
run's temporary directory. It fails on:

- a write to a path git tracks, or to one git would list as untracked;
- a write in `.git`;
- a name written in both runs, in an ignored directory or at the top of the
  temporary directory: a name both runs use is not one made for the run.

Python's bytecode caches are left out of the last. Their names are the same
every time, and each file is written whole under a temporary name and renamed
into place.

What it cannot see:

- a write outside the clone and outside the directory `TMPDIR` names, such as
  a path spelled out under `/tmp`;
- what a gate does only on some other host, or only when it fails;
- anything at all off Linux, where there is no inotify: it says so and exits 2.

A watch sees a write however its path was spelled, and sees what is made and
removed again within a run, which a comparison of the checkout before and
after would not. A directory made during a run is watched from a moment after
it is made, so the first writes inside it can be missed; the making of it
cannot, and that is what the rules above turn on.

Usage:
    python3 tools/ci/check_gates_keep_to_themselves.py

It checks the commit that is checked out: uncommitted changes are not in the
clone, and it says so when there are any.
"""

from __future__ import annotations

import ctypes
import ctypes.util
import os
import select
import shutil
import struct
import subprocess
import sys
import tempfile
from collections.abc import Iterable, Sequence
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

# The runs watched: every Python gate, and a gate that cannot run here is a
# failure, not a gate left unwatched.
GATES = (sys.executable, "-B", "tools/preflight.py", "--fast", "--all", "--require-available")

IN_MODIFY = 0x002
IN_ATTRIB = 0x004
IN_MOVED_FROM = 0x040
IN_MOVED_TO = 0x080
IN_CREATE = 0x100
IN_DELETE = 0x200
IN_Q_OVERFLOW = 0x4000
IN_ISDIR = 0x40000000
# Everything that changes a file or a directory's entries. Not IN_CLOSE_WRITE:
# a file opened for writing and closed untouched has not been written.
WRITES = IN_MODIFY | IN_ATTRIB | IN_MOVED_FROM | IN_MOVED_TO | IN_CREATE | IN_DELETE
KINDS = {
    IN_MODIFY: "written",
    IN_ATTRIB: "its times or permissions changed",
    IN_MOVED_FROM: "moved away",
    IN_MOVED_TO: "moved into place",
    IN_CREATE: "made",
    IN_DELETE: "removed",
}
_HEADER = struct.Struct("iIII")


class CannotWatch(Exception):
    """The watch could not be set up, or lost events: there is no verdict."""


@dataclass(frozen=True)
class Write:
    path: Path
    kind: str
    is_dir: bool


class Watch:
    """An inotify watch on directories, and on those made under them."""

    def __init__(self) -> None:
        self._libc = ctypes.CDLL(ctypes.util.find_library("c") or "libc.so.6", use_errno=True)
        self._fd = self._libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
        if self._fd < 0:
            raise CannotWatch(f"inotify_init1: {os.strerror(ctypes.get_errno())}")
        self._directories: dict[int, Path] = {}
        self._shallow: set[int] = set()

    def close(self) -> None:
        os.close(self._fd)

    def _add(self, directory: Path) -> int:
        descriptor = self._libc.inotify_add_watch(self._fd, os.fsencode(directory), WRITES)
        if descriptor < 0:
            error = ctypes.get_errno()
            raise CannotWatch(
                f"cannot watch {directory}: {os.strerror(error)}"
                + (
                    " (fs.inotify.max_user_watches is too low for this checkout)"
                    if error == 28
                    else ""
                )
            )
        self._directories[descriptor] = directory
        return descriptor

    def add_tree(self, root: Path) -> None:
        """Watch `root` and every directory under it, and those made later."""
        for directory, _names, _files in os.walk(root):
            self._add(Path(directory))

    def add_top(self, directory: Path) -> None:
        """Watch the entries of `directory` itself and nothing under them."""
        self._shallow.add(self._add(directory))

    def drain(self, wait: float = 0.0) -> list[Write]:
        """The writes seen since the last call, waiting up to `wait` for one."""
        writes: list[Write] = []
        while select.select([self._fd], [], [], wait)[0]:
            wait = 0.0
            try:
                data = os.read(self._fd, 1 << 16)
            except BlockingIOError:
                break
            offset = 0
            while offset < len(data):
                descriptor, mask, _cookie, length = _HEADER.unpack_from(data, offset)
                offset += _HEADER.size
                name = data[offset : offset + length].split(b"\0", 1)[0]
                offset += length
                if mask & IN_Q_OVERFLOW:
                    raise CannotWatch("events came faster than they were read, and some are lost")
                directory = self._directories.get(descriptor)
                if directory is None or not name:
                    continue
                path = directory / os.fsdecode(name)
                is_dir = bool(mask & IN_ISDIR)
                for bit, kind in KINDS.items():
                    if mask & bit:
                        writes.append(Write(path, kind, is_dir))
                arrived = mask & (IN_CREATE | IN_MOVED_TO)
                if is_dir and arrived and descriptor not in self._shallow:
                    writes.extend(self._follow(path))
        return writes

    def _follow(self, made: Path) -> list[Write]:
        """Watch a directory made under a watched one, and what is in it by now."""
        found: list[Write] = []
        try:
            for directory, names, files in os.walk(made):
                self._add(Path(directory))
                found.extend(Write(Path(directory, name), "made", True) for name in names)
                found.extend(Write(Path(directory, name), "made", False) for name in files)
        except CannotWatch:
            # Made and removed again before it could be watched: the making
            # of it has been recorded, and there is nothing left to watch.
            if made.exists():
                raise
        return found


def proven(watch: Watch, directory: Path) -> None:
    """Show that the watch reports a write made in `directory` by another
    process, so that a run it reports nothing for did write nothing."""
    watch.drain()
    probe = directory / f"watch-control-{os.getpid()}"
    subprocess.run(
        (sys.executable, "-c", "import os, sys; open(sys.argv[1], 'w').close(); os.remove(sys.argv[1])", str(probe)),
        check=True,
    )
    seen = {write.kind for write in watch.drain(wait=5.0) if write.path == probe}
    seen |= {write.kind for write in watch.drain(wait=0.2) if write.path == probe}
    if not {"made", "removed"} <= seen:
        raise CannotWatch(f"a file made and removed in {directory} was not reported (saw {sorted(seen)})")


def watched_run(watch: Watch, command: Sequence[str], cwd: Path, tmpdir: Path) -> tuple[int, str, list[Write]]:
    """Run `command` with `tmpdir` as its temporary directory; what it said and
    every write seen while it ran."""
    environment = {**os.environ, "TMPDIR": str(tmpdir)}
    writes: list[Write] = []
    with tempfile.TemporaryFile(mode="w+", encoding="utf-8", errors="replace") as said:
        process = subprocess.Popen(command, cwd=cwd, env=environment, stdout=said, stderr=subprocess.STDOUT)
        try:
            while process.poll() is None:
                writes.extend(watch.drain(wait=0.05))
        except BaseException:
            process.kill()
            process.wait()
            raise
        writes.extend(watch.drain(wait=0.2))
        said.seek(0)
        return process.returncode, said.read(), writes


def _git(tree: Path, *arguments: str, stdin: bytes | None = None, ok: Iterable[int] = (0,)) -> bytes:
    done = subprocess.run(("git", "-C", str(tree), *arguments), input=stdin, capture_output=True)
    if done.returncode not in ok:
        raise CannotWatch(f"git {' '.join(arguments)}: {done.stderr.decode(errors='replace').strip()}")
    return done.stdout


def tracked_paths(tree: Path) -> set[str]:
    return {os.fsdecode(path) for path in _git(tree, "ls-files", "-z").split(b"\0") if path}


def ignored_paths(tree: Path, paths: Iterable[str]) -> set[str]:
    """Those of `paths` (relative, a directory ending in a slash) git ignores."""
    asked = sorted(set(paths))
    if not asked:
        return set()
    stdin = b"\0".join(os.fsencode(path) for path in asked) + b"\0"
    # Exit 1 is "none of them is ignored".
    out = _git(tree, "check-ignore", "-z", "--stdin", stdin=stdin, ok=(0, 1))
    return {os.fsdecode(path) for path in out.split(b"\0") if path}


@dataclass(frozen=True)
class Seen:
    """One run's writes, sorted into what each rule asks about."""

    in_git: frozenset[str]
    tracked: frozenset[str]
    untracked: frozenset[str]
    ignored: frozenset[str]
    bytecode: frozenset[str]
    temporary: frozenset[str]


def sort_writes(writes: Iterable[Write], tree: Path, tmpdir: Path, tracked: set[str]) -> Seen:
    """Sort a run's writes by where they landed.

    Paths in the clone are relative to it, a directory's with a slash at its
    end; a temporary name is the entry at the top of the run's temporary
    directory that the write was to or under.
    """
    in_git: set[str] = set()
    hit: set[str] = set()
    others: dict[str, str] = {}
    temporary: set[str] = set()
    for write in writes:
        if tmpdir in write.path.parents:
            temporary.add(write.path.relative_to(tmpdir).parts[0])
            continue
        if tree not in write.path.parents:
            continue
        relative = write.path.relative_to(tree)
        name = relative.as_posix()
        described = f"{name}{'/' if write.is_dir else ''} ({write.kind})"
        if relative.parts[0] == ".git":
            in_git.add(described)
        elif name in tracked:
            hit.add(described)
        else:
            others.setdefault(name + ("/" if write.is_dir else ""), described)
    ignored = ignored_paths(tree, others)
    untracked = {described for name, described in others.items() if name not in ignored}
    cached = {name for name in ignored if "__pycache__" in Path(name).parts}
    return Seen(
        frozenset(in_git),
        frozenset(hit),
        frozenset(untracked),
        frozenset(ignored - cached),
        frozenset(cached),
        frozenset(temporary),
    )


def findings(first: Seen, second: Seen) -> list[str]:
    """What two runs' writes break of the rule, one line each."""
    found: list[str] = []
    for label, pick in (
        ("in .git", lambda seen: seen.in_git),
        ("to a path git tracks", lambda seen: seen.tracked),
        ("to a path git would list as untracked", lambda seen: seen.untracked),
    ):
        for path in sorted(pick(first) | pick(second)):
            found.append(f"a write {label}: {path}")
    for path in sorted(first.ignored & second.ignored):
        found.append(f"the same name written in both runs, in an ignored directory: {path}")
    for name in sorted(first.temporary & second.temporary):
        found.append(f"the same name written in both runs, at the top of the temporary directory: {name}")
    return found


def check(tree: Path, work: Path, command: Sequence[str]) -> tuple[list[str], list[Seen]]:
    """Run `command` twice in `tree` under a watch; the findings, and what
    each run was seen to write. Raises CannotWatch where there is no verdict,
    a failed run included."""
    tracked = tracked_paths(tree)
    watch = Watch()
    try:
        watch.add_tree(tree)
        proven(watch, tree)
        runs: list[Seen] = []
        for number in (1, 2):
            tmpdir = work / f"tmp-{number}"
            tmpdir.mkdir()
            watch.add_top(tmpdir)
            proven(watch, tmpdir)
            code, said, writes = watched_run(watch, command, tree, tmpdir)
            if code != 0:
                raise CannotWatch(f"run {number} of the gates failed (exit {code}):\n{said}")
            # The control's own file is not the run's.
            writes = [write for write in writes if not write.path.name.startswith("watch-control-")]
            runs.append(sort_writes(writes, tree, tmpdir, tracked))
    finally:
        watch.close()
    return findings(*runs), runs


def main() -> int:
    if not sys.platform.startswith("linux"):
        print("NOT CHECKED: this needs Linux's inotify, and this is " + sys.platform)
        return 2
    work = Path(tempfile.mkdtemp(prefix="gates-watched-"))
    try:
        tree = work / "tree"
        head = _git(ROOT, "rev-parse", "HEAD").decode().strip()
        dirty = [line for line in _git(ROOT, "status", "--porcelain").decode().splitlines() if line]
        subprocess.run(("git", "clone", "--quiet", "--no-checkout", str(ROOT), str(tree)), check=True)
        subprocess.run(("git", "-C", str(tree), "checkout", "--quiet", "--detach", head), check=True)
        if dirty:
            print(f"note: {len(dirty)} uncommitted path(s) are not in the clone; this checks {head[:12]}")
        try:
            found, runs = check(tree, work, GATES)
        except CannotWatch as error:
            print(f"NOT CHECKED: {error}")
            return 1
    finally:
        shutil.rmtree(work, ignore_errors=True)
    for number, seen in enumerate(runs, start=1):
        print(
            f"run {number}: {len(seen.bytecode)} bytecode file(s), {len(seen.ignored)} other name(s) "
            f"in ignored directories, {len(seen.temporary)} name(s) at the top of the temporary directory"
        )
    if found:
        print(f"FAIL: {len(found)} write(s) a Python gate must not make (see the comment on Step.fast in tools/preflight.py):")
        for line in found:
            print(f"  {line}")
        return 1
    print("OK: every Python gate ran twice under a watch, and kept to itself")
    return 0


if __name__ == "__main__":
    sys.exit(main())
