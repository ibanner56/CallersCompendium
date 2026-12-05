#!/usr/bin/env python3
"""Guard: each of preflight's Python gates keeps to itself.

`tools/preflight.py` runs its Python gates several at a time, and a second run
can be going in the same checkout. That is safe only while no gate depends on
what another writes, so the comment on `Step.fast` asks of every gate: nothing
written that git tracks or would list as untracked, nothing in `.git`, and
whatever else it writes, in the temporary directory or an ignored one such as
`build/`, under a name made for that run; and what it makes in the temporary
directory, which every run shares for good, it removes again.

This runs every Python gate four times, in a clone of the checkout made for
the purpose, each run under an inotify watch on every directory of the clone
and on the run's own temporary directory, kept up until nothing the run
started is left. The first two start from a clean clone, as a first run in a
new checkout would. The last two start with the ignored directories either
of the first two left there, each holding only a file that stands for
another run's (a bytecode cache holds nothing), so that each of those
directories is watched from before the run, and a name made and removed again inside one is seen. It
fails on:

- a write, in any of the four, to a path git tracks, or to one git would list
  as untracked;
- a write, in any of the four, in `.git`;
- a write, in the last two, to the file put in each of those ignored
  directories other than a bytecode cache, and at the top of the temporary
  directory, to stand for another run's: a gate that removes or empties one
  of them takes another run's files with it;
- anything, in any of the four, left at the top of the temporary directory
  once the run has ended, other than that file;
- a name written in both runs of a pair, in an ignored directory or at the
  top of the temporary directory: a name both runs use is not one made for
  the run. (The outermost ignored directory itself, where the run only made it
  and it is there after, is not such a name: a gate may make it, and leave
  it. One a run removed or moved took another run's files with it.)

Python's bytecode caches, the `.pyc` files in a `__pycache__` directory and
the directory itself, are left out of the last. Their names are the same every
time, and each file is written whole under a temporary name and renamed into
place.

What it cannot see:

- a write outside the clone and outside the directory `TMPDIR` names, such as
  a path spelled out under `/tmp`;
- a write that reaches a file by a path outside what is watched, through a
  hard link for one, and a write through a memory map, neither of which
  inotify reports against the path watched here;
- removing or emptying an ignored directory that no gate leaves behind, such
  as `coverage/`: the last two runs make only the ones the first two left;
- removing or emptying a bytecode cache, which is left out as above;
- removing only some of what is in an ignored directory or the temporary
  one, by a pattern or by age, that spares the file standing for another
  run's: the names another run would have made there are its own, and
  random;
- a name that collides only some of the time: a name made from the time, or
  from a process number, is different in each run here;
- what a gate does only on some other host, only when it fails, or only
  when it is stopped or killed;
- anything at all off Linux, where there is no inotify: it says so and exits 2.

What is inside a directory made during a run is seen from the moment the watch
reaches it: a write that stays is in the listing, and one made after it is in
the events. What is made in a new directory and removed again before the watch
reaches it is not seen, so a name of that kind, written in both runs of a pair
in an ignored directory, can go unnoticed. A directory made during a run is
itself a write: one git would list as untracked, or a name in an ignored
directory made again by each run of a pair; and what git ignores, it ignores
inside.

Usage:
    python3 tools/ci/check_gates_keep_to_themselves.py

It checks the commit that is checked out: uncommitted changes are not in the
clone, and it says so when there are any.
"""

from __future__ import annotations

import ctypes
import ctypes.util
import errno
import os
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import time
from collections.abc import Iterable, Sequence
from dataclasses import dataclass, replace
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

# The runs watched: every Python gate, and a gate that cannot run here is a
# failure, not a gate left unwatched. (`-B` keeps preflight's own bytecode
# out; the gates' is set apart below.)
GATES = (sys.executable, "-B", "tools/preflight.py", "--fast", "--all", "--require-available")

# How long what a run started may go on after the run has ended, writing what
# the watch still has to see, before the check gives up on a verdict.
OUTLIVED_SECONDS = 60.0

# prctl: orphans of this process's descendants become its children rather
# than the system's, so that one that left its session is still found.
PR_SET_CHILD_SUBREAPER = 36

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


def events(data: bytes, directories: dict[int, Path]) -> list[tuple[Write, int]]:
    """The writes in a buffer read from an inotify descriptor, each with the
    watch it came from. Raises CannotWatch where the queue overflowed."""
    found: list[tuple[Write, int]] = []
    offset = 0
    while offset < len(data):
        descriptor, mask, _cookie, length = _HEADER.unpack_from(data, offset)
        offset += _HEADER.size
        name = data[offset : offset + length].split(b"\0", 1)[0]
        offset += length
        if mask & IN_Q_OVERFLOW:
            raise CannotWatch("events came faster than they were read, and some are lost")
        directory = directories.get(descriptor)
        if directory is None or not name:
            continue
        path = directory / os.fsdecode(name)
        is_dir = bool(mask & IN_ISDIR)
        for bit, kind in KINDS.items():
            if mask & bit:
                found.append((Write(path, kind, is_dir), descriptor))
    return found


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
            if error in (errno.ENOENT, errno.ENOTDIR) and not directory.is_dir():
                # Gone again before it could be watched: its making has been
                # recorded, and there is nothing left in it to watch.
                return -1
            raise CannotWatch(
                f"cannot watch {directory}: {os.strerror(error)}"
                + (
                    " (fs.inotify.max_user_watches is too low for this checkout)"
                    if error == errno.ENOSPC
                    else ""
                )
            )
        self._directories[descriptor] = directory
        return descriptor

    def add_tree(self, root: Path) -> None:
        """Watch `root` and every directory under it, and those made later."""

        def unreadable(error: OSError) -> None:
            raise CannotWatch(f"cannot list {error.filename}: {error.strerror}")

        for directory, _names, _files in os.walk(root, onerror=unreadable):
            self._add(Path(directory))

    def become_reaper(self) -> None:
        """Make what this process's descendants leave behind its own children."""
        if self._libc.prctl(PR_SET_CHILD_SUBREAPER, 1, 0, 0, 0) != 0:
            raise CannotWatch(f"prctl(PR_SET_CHILD_SUBREAPER): {os.strerror(ctypes.get_errno())}")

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
            for write, descriptor in events(data, self._directories):
                writes.append(write)
                arrived = write.kind in ("made", "moved into place")
                if write.is_dir and arrived and descriptor not in self._shallow:
                    writes.extend(self._follow(write.path))
        return writes

    def _follow(self, made: Path) -> list[Write]:
        """Watch a directory made under a watched one, and what is in it by now.

        Each directory is watched before it is listed. A write between a
        listing and the watch is in neither, and a gate writes into the
        directory it has just made, so the listing comes second."""
        found: list[Write] = []
        pending = [made]
        while pending:
            directory = pending.pop()
            if self._add(directory) < 0:
                # Gone again before it could be watched; its making was recorded.
                continue
            try:
                entries = list(os.scandir(directory))
            except FileNotFoundError:
                continue
            except OSError as error:
                raise CannotWatch(f"cannot list {directory}: {error.strerror}") from error
            for entry in entries:
                path = Path(entry.path)
                try:
                    is_dir = entry.is_dir()
                except OSError:
                    # Gone since it was listed, as os.walk takes it: a file.
                    is_dir = False
                found.append(Write(path, "made", is_dir))
                if is_dir and not entry.is_symlink():
                    pending.append(path)
        return found


def proven(watch: Watch, directory: Path) -> None:
    """Show that the watch reports a write made in `directory` by another
    process, so that a run it reports nothing for did write nothing. Reads
    every event the watch has, so call it before a run, not during one."""
    watch.drain()
    probe = directory / f"watch-control-{os.getpid()}"
    subprocess.run(
        (sys.executable, "-c", "import os, sys; open(sys.argv[1], 'w').close(); os.remove(sys.argv[1])", str(probe)),
        check=True,
    )
    seen = {write.kind for write in watch.drain(wait=5.0) if write.path == probe}
    if not {"made", "removed"} <= seen:
        seen |= {write.kind for write in watch.drain(wait=0.5) if write.path == probe}
    if not {"made", "removed"} <= seen:
        raise CannotWatch(f"a file made and removed in {directory} was not reported (saw {sorted(seen)})")


def descendants() -> list[int]:
    """The processes under this one that are still running, having first
    collected any that have ended and been left to it.

    It collects every ended child, a `Popen` of this process's own among them,
    whose `wait` would then report 0 whatever it exited with: call it only
    once each `Popen` started here has been waited for."""
    while True:
        try:
            if os.waitpid(-1, os.WNOHANG)[0] == 0:
                break
        except ChildProcessError:
            break
    parent_of: dict[int, int] = {}
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        try:
            fields = Path("/proc", entry, "stat").read_bytes().rpartition(b")")[2].split()
        except OSError:
            continue
        if fields[0] not in (b"Z", b"X"):
            parent_of[int(entry)] = int(fields[1])
    found: list[int] = []
    frontier = [os.getpid()]
    while frontier:
        parent = frontier.pop()
        children = [pid for pid, ppid in parent_of.items() if ppid == parent]
        found.extend(children)
        frontier.extend(children)
    return found


def watched_run(watch: Watch, command: Sequence[str], cwd: Path, tmpdir: Path) -> tuple[int, str, list[Write]]:
    """Run `command` with `tmpdir` as its temporary directory; what it said and
    every write seen while it, and anything it started, ran."""
    environment = {**os.environ, "TMPDIR": str(tmpdir)}
    writes: list[Write] = []
    with tempfile.TemporaryFile(mode="w+", encoding="utf-8", errors="replace") as said:
        process = subprocess.Popen(command, cwd=cwd, env=environment, stdout=said, stderr=subprocess.STDOUT)
        try:
            while process.poll() is None:
                writes.extend(watch.drain(wait=0.05))
            # Only now: collecting what has ended must not take the run's own
            # exit status from it.
            deadline = time.monotonic() + OUTLIVED_SECONDS
            while (left := descendants()) and time.monotonic() < deadline:
                writes.extend(watch.drain(wait=0.05))
            if left:
                raise CannotWatch(
                    f"{len(left)} process(es) the run started still running "
                    f"{OUTLIVED_SECONDS:.0f} s after it ended"
                )
            # Every write by now is in the queue: what made them has ended.
            writes.extend(watch.drain())
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
            for _ in range(50):
                if not (left := descendants()):
                    break
                for pid in left:
                    try:
                        os.kill(pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                time.sleep(0.02)
        said.seek(0)
        return process.returncode, said.read(), writes


def _git(tree: Path, *arguments: str, stdin: bytes | None = None, ok: Iterable[int] = (0,)) -> bytes:
    # Not the user's own excludes file: what is ignored is what the
    # repository says, as in CI.
    done = subprocess.run(
        ("git", "-c", f"core.excludesFile={os.devnull}", "-C", str(tree), *arguments),
        input=stdin,
        capture_output=True,
    )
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


def ignored_directories(tree: Path) -> list[str]:
    """The outermost ignored directories in `tree`, each with a slash."""
    listed = _git(tree, "ls-files", "--others", "--ignored", "--exclude-standard", "--directory", "-z")
    return [name for name in (os.fsdecode(entry) for entry in listed.split(b"\0") if entry) if name.endswith("/")]


def reset(tree: Path, keep: Sequence[str] = ()) -> None:
    """Make `tree` a clean checkout again, then make each of `keep` there,
    empty."""
    _git(tree, "reset", "--quiet", "--hard")
    _git(tree, "clean", "--quiet", "-ffdx")
    for name in keep:
        (tree / name).mkdir(parents=True, exist_ok=True)


@dataclass(frozen=True)
class Seen:
    """One run's writes, sorted into what each rule asks about."""

    in_git: frozenset[str]
    tracked: frozenset[str]
    untracked: frozenset[str]
    ignored: frozenset[str]
    bytecode: frozenset[str]
    temporary: frozenset[str]
    # Names in the clone, outside .git and what git tracks, that the run only
    # made: never wrote, removed, moved or touched.
    only_made: frozenset[str] = frozenset()
    # Writes to the file put there to stand for another run's.
    disturbed: frozenset[str] = frozenset()
    # What is at the top of the run's temporary directory once it has ended,
    # other than the file standing for another run's.
    left_in_tmp: frozenset[str] = frozenset()


def sort_writes(
    writes: Iterable[Write], tree: Path, tmpdir: Path, tracked: set[str], placed: frozenset[Path] = frozenset()
) -> Seen:
    """Sort a run's writes by where they landed.

    Paths in the clone are relative to it, a directory's with a slash at its
    end; a temporary name is the entry at the top of the run's temporary
    directory that the write was to or under. A write to one of `placed`,
    the files that stand for another run's, is a write to another run's.
    """
    in_git: set[str] = set()
    hit: set[str] = set()
    others: dict[str, str] = {}
    kinds: dict[str, set[str]] = {}
    temporary: set[str] = set()
    disturbed: set[str] = set()
    tracked_directories = {parent.as_posix() for name in tracked for parent in Path(name).parents}
    for write in writes:
        if write.path in placed:
            if tmpdir in write.path.parents:
                disturbed.add(f"{write.path.relative_to(tmpdir).as_posix()} ({write.kind}), at the top of the temporary directory")
            elif tree in write.path.parents:
                disturbed.add(f"{write.path.relative_to(tree).as_posix()} ({write.kind})")
            continue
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
        elif name in tracked or (write.is_dir and name in tracked_directories):
            hit.add(described)
        else:
            key = name + ("/" if write.is_dir else "")
            others.setdefault(key, described)
            kinds.setdefault(key, set()).add(write.kind)
    ignored = ignored_paths(tree, others)
    untracked = {described for name, described in others.items() if name not in ignored}
    cached = {name for name in ignored if is_bytecode(name)}
    return Seen(
        frozenset(in_git),
        frozenset(hit),
        frozenset(untracked),
        frozenset(ignored - cached),
        frozenset(cached),
        frozenset(temporary),
        frozenset(name for name, seen in kinds.items() if seen == {"made"}),
        frozenset(disturbed),
    )


# CPython writes `<module>.<tag>.pyc` in `__pycache__`, by way of a temporary
# `<module>.<tag>.pyc.<number>` renamed into place.
_BYTECODE = re.compile(r".+\.pyc(\.[0-9]+)?")


def is_bytecode(name: str) -> bool:
    """A bytecode cache directory, or a bytecode file in one."""
    parts = Path(name).parts
    if parts[-1] == "__pycache__":
        return name.endswith("/")
    return len(parts) > 1 and parts[-2] == "__pycache__" and _BYTECODE.fullmatch(parts[-1]) is not None


# The runs compared for the same name: the two from a clean clone, and the two
# with the ignored directories made beforehand.
PAIRS = ((0, 1), (2, 3))

# A file of this name stands in, in two of the runs, for another run's: one is
# put in each ignored directory made beforehand, other than a bytecode cache,
# and at the top of the temporary directory. Any write to it is a write to
# another run's file.
LEFT_BY_ANOTHER_RUN = "left-by-another-run"


def findings(runs: Sequence[Seen]) -> list[str]:
    """What the runs' writes break of the rule, one line each."""
    found: list[str] = []
    for label, pick in (
        ("to a file another run left", lambda seen: seen.disturbed),
        ("in .git", lambda seen: seen.in_git),
        ("to a path git tracks", lambda seen: seen.tracked),
        ("to a path git would list as untracked", lambda seen: seen.untracked),
    ):
        for path in sorted(set().union(*(pick(seen) for seen in runs))):
            found.append(f"a write {label}: {path}")
    ignored: set[str] = set()
    temporary: set[str] = set()
    for first, second in PAIRS:
        ignored |= runs[first].ignored & runs[second].ignored
        temporary |= runs[first].temporary & runs[second].temporary
    for path in sorted(ignored):
        found.append(f"the same name written in both runs of a pair, in an ignored directory: {path}")
    for name in sorted(temporary):
        found.append(f"the same name written in both runs of a pair, at the top of the temporary directory: {name}")
    for number, seen in enumerate(runs):
        for name in sorted(seen.left_in_tmp):
            found.append(f"left in the temporary directory after run {number + 1}: {name}")
    return found


def check(tree: Path, work: Path, command: Sequence[str]) -> tuple[list[str], list[Seen]]:
    """Run `command` four times in `tree` under a watch; the findings, and
    what each run was seen to write. Raises CannotWatch where there is no
    verdict, a failed run included."""
    tracked = tracked_paths(tree)
    runs: list[Seen] = []
    keep: list[str] = []
    # What the first two runs leave, so that a directory only a first run
    # makes is there for the last two as well.
    left_by_first_two: set[str] = set()
    for number in range(4):
        if number == 2:
            keep = sorted(left_by_first_two)
        reset(tree, keep)
        tmpdir = work / f"tmp-{number}"
        tmpdir.mkdir()
        # Not in a bytecode cache, which needs no care: what is in one is
        # made again.
        directories = [tree / name for name in keep if not is_bytecode(name)]
        if number >= 2:
            directories.append(tmpdir)
        placed = frozenset(directory / LEFT_BY_ANOTHER_RUN for directory in directories)
        for path in placed:
            path.write_text("another run's\n", encoding="utf-8")
        watch = Watch()
        try:
            watch.become_reaper()
            watch.add_tree(tree)
            watch.add_top(tmpdir)
            proven(watch, tree)
            proven(watch, tmpdir)
            code, said, writes = watched_run(watch, command, tree, tmpdir)
        finally:
            watch.close()
        if code != 0:
            raise CannotWatch(f"run {number + 1} of the gates failed (exit {code}):\n{said}")
        seen = sort_writes(writes, tree, tmpdir, tracked, placed)
        # The ignored directory itself a gate may make, and leave: one that
        # is there after the run, and that the run only made, is not a name
        # the runs share. One it removed, or moved, took another run's files
        # with it.
        there = set(ignored_directories(tree))
        if number < 2:
            left_by_first_two |= there
        left = there & seen.only_made
        # Every run of preflight shares the one temporary directory, so what
        # a gate leaves there piles up for good.
        left_in_tmp = frozenset(entry.name for entry in tmpdir.iterdir() if entry not in placed)
        runs.append(replace(seen, ignored=seen.ignored - left, left_in_tmp=left_in_tmp))
    return findings(runs), runs


def main(root: Path = ROOT, command: Sequence[str] = GATES) -> int:
    if not sys.platform.startswith("linux"):
        print("NOT CHECKED: this needs Linux's inotify, and this is " + sys.platform)
        return 2
    work = Path(tempfile.mkdtemp(prefix="gates-watched-"))
    try:
        tree = work / "tree"
        try:
            head = _git(root, "rev-parse", "HEAD").decode().strip()
            dirty = [line for line in _git(root, "status", "--porcelain").decode().splitlines() if line]
            _git(root, "clone", "--quiet", "--no-checkout", str(root), str(tree))
            _git(tree, "checkout", "--quiet", "--detach", head)
            if dirty:
                print(f"note: {len(dirty)} uncommitted path(s) are not in the clone; this checks {head[:12]}")
            found, runs = check(tree, work, command)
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
        print(f"FAIL: {len(found)} thing(s) a Python gate must not do (see the comment on Step.fast in tools/preflight.py):")
        for line in found:
            print(f"  {line}")
        return 1
    print("OK: every Python gate ran four times under a watch, and kept to itself")
    return 0


if __name__ == "__main__":
    sys.exit(main())
