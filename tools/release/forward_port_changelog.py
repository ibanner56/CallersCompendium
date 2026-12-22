#!/usr/bin/env python3
"""Carry a release branch's changelog onto ``main``.

A release tagged on ``release/X.Y`` (a stable patch, the line's stable
promotion, or a re-soak beta) compiles its fragments into CHANGELOG sections on
that branch and deletes the fragments there. ``main`` still holds those
fragments, which came to the branch by cherry-pick, and lacks the sections. Left
alone, ``main``'s next release would list the same fixes again and its history
would skip the release. See ``docs/dev/releasing.md#release-lines``.

Run it on a branch off ``main`` once the tag is pushed, and land the result as
a PR. Against the fork point ``merge-base(HEAD, tag)``:

- **Sections.** In ``app/CHANGELOG.md`` and each package CHANGELOG, every
  ``## [V]`` section the tag changed or added since the fork is merged three
  ways. If ``main``'s section is the fork's, or the one an earlier release on
  the same line had (an earlier forward-port: a re-soak beta's section, which
  its promotion re-dates), or both lack it, the tag's is taken, and a new one
  goes in SemVer-descending order. If ``main``'s already equals the tag's,
  nothing changes. Otherwise ``main`` changed the same section another way
  (edited it after a forward-port, or two lines used one package version):
  that is refused and nothing is written.
- **Package versions.** Each package's ``pubspec.yaml`` version on ``main``
  rises to the tag's when the tag's is higher: ``main`` holds every fix the
  line shipped, and its next package bump must start above the line's, not
  reuse its number.
- **Fragments.** Every ``changelog.d/*.json`` that the line added in any commit
  between the fork and the tag, or that was pending at the fork, and that is
  gone at the tag, was compiled into that release. Each one ``main`` still has
  is deleted.

Usage:
    forward_port_changelog.py --tag vX.Y.Z[-beta] [--write]

Without ``--write`` it prints what it would do and changes nothing. Exit codes:
0 = done or nothing to do, 1 = refused (nothing written), 2 = usage or git error.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ci"))

from check_changelog_structure import precedence  # noqa: E402
from compile_changelog_fragments import APP_PATH, FRAGMENTS_PATH, PACKAGES, SECTION  # noqa: E402

_PUBSPEC_VERSION = re.compile(r"^(version:[ \t]*)([^\s#]+)([ \t]*)$", re.MULTILINE)

CHANGELOGS = (APP_PATH, *(package.changelog for package in PACKAGES))
TAG = re.compile(r"^v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:-beta)?$")
UNRELEASED = "Unreleased"


class Refused(Exception):
    """The forward-port cannot be applied as asked; nothing was written."""


class GitError(Exception):
    """git failed or a ref did not resolve."""


def _git(*args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(["git", *args], capture_output=True, text=True, check=False)
    if check and result.returncode != 0:
        raise GitError(f"git {' '.join(args)}: {result.stderr.strip()}")
    return result


def _show(ref: str, path: Path) -> str | None:
    """The file at ``ref``, or None when it does not exist there."""
    result = _git("show", f"{ref}:{path.as_posix()}", check=False)
    return result.stdout if result.returncode == 0 else None


def sections(text: str) -> dict[str, tuple[int, int]]:
    """``version -> (start, end)`` of each ``## [version]`` section, heading included."""
    matches = list(SECTION.finditer(text))
    found: dict[str, tuple[int, int]] = {}
    for index, match in enumerate(matches):
        version = match.group("version")
        if version in found:
            raise Refused(f"duplicate ## [{version}] sections")
        end = matches[index + 1].start() if index + 1 < len(matches) else len(text)
        found[version] = (match.start(), end)
    return found


def _body(text: str, bounds: tuple[int, int] | None) -> str | None:
    return None if bounds is None else text[bounds[0] : bounds[1]].rstrip()


def _splice(text: str, start: int, end: int, section: str) -> str:
    """Put ``section`` at ``text[start:end]``, a blank line before what follows."""
    rest = text[end:]
    return text[:start] + section + ("\n\n" if rest else "\n") + rest


def merge_changelog(
    fork: str | None, tag: str, main: str, *, path: Path, earlier: tuple[str, ...] = ()
) -> tuple[str, list[str]]:
    """``main`` with the tag's changed sections carried over, and what changed.

    ``earlier`` is the file at each earlier release on the tag's line since the
    fork: ``main`` may hold one of their sections from an earlier forward-port.
    Raises Refused when ``main`` changed a section the tag also changed.
    """
    fork_sections = sections(fork) if fork is not None else {}
    earlier_sections = [(text, sections(text)) for text in earlier]
    tag_sections = sections(tag)
    actions: list[str] = []
    for version in fork_sections:
        if version != UNRELEASED and version not in tag_sections:
            raise Refused(f"{path}: the tag removed ## [{version}]; forward-porting cannot remove it")
    for version, bounds in tag_sections.items():
        if version == UNRELEASED:
            continue
        tagged = _body(tag, bounds)
        assert tagged is not None
        forked = _body(fork, fork_sections.get(version)) if fork is not None else None
        if tagged == forked:
            continue
        main_sections = sections(main)
        current = _body(main, main_sections.get(version))
        if current == tagged:
            actions.append(f"{path}: ## [{version}] already matches the tag")
            continue
        bases = {forked} | {_body(text, found.get(version)) for text, found in earlier_sections}
        if current not in bases:
            raise Refused(
                f"{path}: ## [{version}] changed on main and on the release line in "
                "different ways; reconcile it by hand (main edited it after an earlier "
                "forward-port, or two lines used one version number)"
            )
        if version in main_sections:
            start, end = main_sections[version]
            main = _splice(main, start, end, tagged)
            actions.append(f"{path}: replaced ## [{version}] with the tag's")
            continue
        try:
            rank = precedence(version)
        except ValueError as error:
            raise Refused(f"{path}: cannot order ## [{version}]: {error}") from error
        lower = [
            start
            for other, (start, _) in main_sections.items()
            if other != UNRELEASED and precedence(other) < rank
        ]
        released = [other for other in main_sections if other != UNRELEASED]
        if lower:
            position = min(lower)
            main = main[:position] + tagged + "\n\n" + main[position:]
        elif not released:
            main = main.rstrip("\n") + "\n\n" + tagged + "\n"
        else:
            raise Refused(f"{path}: ## [{version}] would go below every released section")
        actions.append(f"{path}: added ## [{version}] from the tag")
    return main, actions


def earlier_line_tags(fork: str, tag_commit: str, tag: str) -> list[str]:
    """Release tags on the tag's line after the fork, other than the tag itself."""
    out = _git("tag", "--list", "v*", "--merged", tag_commit, "--no-merged", fork).stdout
    return [name for name in out.split() if name != tag and TAG.fullmatch(name)]


def raised_pubspec(main: str, tag: str) -> tuple[str, str, str] | None:
    """``(main's text with the tag's version, old, new)`` when the tag's version is higher."""
    current, tagged = _PUBSPEC_VERSION.search(main), _PUBSPEC_VERSION.search(tag)
    if current is None or tagged is None:
        return None
    try:
        if precedence(tagged.group(2)) <= precedence(current.group(2)):
            return None
    except ValueError as error:
        raise Refused(f"cannot compare package versions: {error}") from error
    text = main[: current.start(2)] + tagged.group(2) + main[current.end(2) :]
    return text, current.group(2), tagged.group(2)


def consumed_fragments(fork: str, tag: str) -> list[str]:
    """Fragments compiled into the tag's release: added on the line or pending at the fork, gone at the tag."""
    directory = FRAGMENTS_PATH.as_posix()
    added = _git(
        "log", "--diff-filter=A", "--name-only", "--format=", f"{fork}..{tag}", "--", directory
    ).stdout.split()
    at_fork = _git("ls-tree", "-r", "--name-only", fork, "--", directory).stdout.split()
    at_tag = set(_git("ls-tree", "-r", "--name-only", tag, "--", directory).stdout.split())
    candidates = {p for p in (*added, *at_fork) if p.endswith(".json")}
    return sorted(p for p in candidates if p not in at_tag)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--tag", required=True, help="the release-branch tag to carry onto main")
    parser.add_argument("--write", action="store_true", help="apply the changes (default: dry run)")
    args = parser.parse_args(argv)
    if not TAG.fullmatch(args.tag):
        print(f"::error::{args.tag!r} is not a vX.Y.Z or vX.Y.Z-beta tag", file=sys.stderr)
        return 2
    try:
        tag_commit = _git(
            "rev-parse", "--verify", "--quiet", f"refs/tags/{args.tag}^{{commit}}", check=False
        ).stdout.strip()
        if not tag_commit:
            raise GitError(f"no tag {args.tag}; fetch tags first")
        if _git("merge-base", "--is-ancestor", tag_commit, "HEAD", check=False).returncode == 0:
            print(f"OK: {args.tag} is already part of HEAD; nothing to forward-port.")
            return 0
        fork = _git("merge-base", "HEAD", tag_commit).stdout.strip()
        root = Path(_git("rev-parse", "--show-toplevel").stdout.strip())

        writes: dict[Path, str] = {}
        actions: list[str] = []
        earlier_tags = earlier_line_tags(fork, tag_commit, args.tag)
        for path in CHANGELOGS:
            tagged = _show(tag_commit, path)
            if tagged is None:
                continue
            current = (root / path).read_text(encoding="utf-8")
            earlier = tuple(text for text in (_show(t, path) for t in earlier_tags) if text is not None)
            merged, done = merge_changelog(
                _show(fork, path), tagged, current, path=path, earlier=earlier
            )
            actions.extend(done)
            if merged != current:
                writes[path] = merged
        for package in PACKAGES:
            tagged = _show(tag_commit, package.pubspec)
            pubspec = root / package.pubspec
            if tagged is None or not pubspec.exists():
                continue
            raised = raised_pubspec(pubspec.read_text(encoding="utf-8"), tagged)
            if raised is not None:
                writes[package.pubspec] = raised[0]
                actions.append(
                    f"{package.pubspec}: version {raised[1]} -> {raised[2]}, the tag's"
                )
        deletions: list[Path] = []
        for fragment in consumed_fragments(fork, tag_commit):
            if (root / fragment).exists():
                deletions.append(Path(fragment))
                actions.append(f"{fragment}: compiled into {args.tag}; deleted")
            else:
                actions.append(f"{fragment}: compiled into {args.tag}; not on this branch")
    except Refused as error:
        print(f"::error::{error}. Nothing was written.", file=sys.stderr)
        return 1
    except (GitError, OSError, ValueError) as error:
        print(f"::error::{error}", file=sys.stderr)
        return 2

    for action in actions:
        print(action)
    if not writes and not deletions:
        print(f"OK: main already carries {args.tag}'s changelog.")
        return 0
    if not args.write:
        print("Dry run: nothing written. Re-run with --write to apply.")
        return 0
    for path, text in writes.items():
        (root / path).write_text(text, encoding="utf-8")
    for fragment in deletions:
        (root / fragment).unlink()
    print(
        f"Wrote {len(writes)} file(s) and deleted {len(deletions)} fragment(s). "
        "Run python3 tools/ci/check_changelog_structure.py, review the diff, and "
        "open it as a PR into main."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
