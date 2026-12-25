#!/usr/bin/env python3
"""Create a release tag, check it as ``release.yml`` will, and push it.

``release-tag.yml`` runs this so that a release can be tagged from a session
whose git access cannot push tags. It runs twice: without ``--push`` before the
maintainer approves, and with ``--push`` after. The second run repeats every
check that ``origin`` can change in between. It leaves out the ones that run
the tagged commit's own tools, because that job holds the deploy key.

The tag is annotated, with one ``Release codename:`` line and any
``Not carried:`` lines. It is refused when ``meta`` would refuse it (the
release-line check, the app version, an earlier prerelease of the same core, the
changelog), when a published release already uses it, or when ``origin`` already has it.
``--replaces`` is the exception to the last: it names the tag object ``origin``
must still hold, and the push fails if that changed.

Published release tags are read from stdin, one per line. An empty list is
refused: this repository has published releases, so it means the listing failed.

Exit codes: 0 = OK, 1 = refused, 2 = usage or git error.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from android_version_code import version_code_for_tag
from check_beta_prerelease_history import conflicting_prerelease_tags
from release_lines import (
    _NOT_CARRIED,
    REMOTE,
    GitError,
    _file_at,
    _git,
    check,
    parse_tag,
    release_tags,
    superseded,
)
from resolve_release_codename import extract_codename, validate_codename

_SHA = re.compile(r"[0-9a-f]{40}")
_APP_VERSION = re.compile(r"^version:\s*(\S+)\s*$", re.MULTILINE)


class Refused(Exception):
    """The tag must not be pushed; the message says why."""


def tag_message(tag: str, codename: str, not_carried: str) -> str:
    """The annotated tag's whole message, in the form ``meta`` reads."""
    try:
        name = validate_codename(codename)
    except ValueError as error:
        raise Refused(str(error)) from error
    lines = [line.strip() for line in not_carried.splitlines() if line.strip()]
    for line in lines:
        if not _NOT_CARRIED.fullmatch(line):
            raise Refused(f"not a 'Not carried: <sha> <reason>' line: {line!r}")
    return "\n".join([f"Release {tag}", "", f"Release codename: {name}", *lines]) + "\n"


def remote_tag(tag: str) -> str:
    """The object ``origin``'s tag points at, or '' when it has no such tag."""
    ref = f"refs/tags/{tag}"
    for line in _git("ls-remote", REMOTE, ref).splitlines():
        sha, name = line.split("\t", 1)
        if name == ref:
            return sha
    return ""


def _check_remote(tag: str, replaces: str) -> None:
    current = remote_tag(tag)
    if not replaces:
        if current:
            raise Refused(f"{REMOTE} already has {tag} ({current}); replacing it is a separate gate")
        return
    if not _SHA.fullmatch(replaces):
        raise Refused("--replaces must be the full 40-character SHA of the existing tag object")
    if current != replaces:
        raise Refused(f"{REMOTE}'s {tag} is {current or 'absent'}, not {replaces}")


def _check_version(tag: str, commit: str) -> None:
    release = parse_tag(tag)
    if release is None:
        raise Refused(f"invalid release tag {tag!r}; expected vX.Y.Z or vX.Y.Z-beta")
    core = f"{release.major}.{release.minor}.{release.patch}"
    try:
        version_code_for_tag(tag)
    except ValueError as error:
        raise Refused(str(error)) from error
    found = _APP_VERSION.search(_file_at(commit, "app/pubspec.yaml") or "")
    version = found[1] if found else None
    if version != core:
        raise Refused(f"app/pubspec.yaml at {commit[:12]} has version {version}, not {core}")
    if not release.stable:
        conflicts = conflicting_prerelease_tags(tag, (t for t in _git("tag", "--list").split()))
        if conflicts:
            raise Refused(f"{core} already has prerelease tag(s): {', '.join(conflicts)}")


def check_with_its_own_tools(tag: str, commit: str, published: set[str]) -> None:
    """Run the checks ``meta`` runs from the tagged commit, on that commit.

    A tag push runs the commit's own ``release.yml`` and tools, and a release
    line's copy can differ from ``main``'s. The local tag must already exist.
    """
    channel = "beta" if tag.endswith("-beta") else "stable"
    also = superseded(tag, release_tags()) if channel == "stable" else []
    merged = _git("tag", "--merged", commit, "--sort=-creatordate").split()
    previous = next((t for t in merged if t in published), None)
    release = "tools/release"
    commands = [
        [f"{release}/release_lines.py", "check", "--tag", tag, "--commit", commit],
        [f"{release}/release_lines.py", "server-changed", "--tag", tag],
        [f"{release}/android_version_code.py", "--tag", tag],
        [f"{release}/compile_changelog_fragments.py", "--check"],
        [
            f"{release}/gen_release_notes.py", "--check", "--version", tag.removeprefix("v"),
            "--tag", tag, "--channel", channel, "--changelog", "app/CHANGELOG.md",
            *(arg for version in also for arg in ("--also-version", version)),
        ],
        [
            "tools/ci/check_changelog_promoted.py", "--version", tag.removeprefix("v"),
            *(["--previous-ref", previous] if previous else []),
        ],
    ]
    with tempfile.TemporaryDirectory() as directory:
        tree = str(Path(directory) / "tree")
        _git("worktree", "add", "--quiet", "--detach", tree, commit)
        try:
            for command in commands:
                result = subprocess.run(
                    [sys.executable, *command], cwd=tree, capture_output=True, text=True, check=False
                )
                if result.returncode != 0:
                    output = (result.stdout + result.stderr).strip()
                    raise Refused(f"{command[0]} refuses {commit[:12]}:\n{output}")
        finally:
            _git("worktree", "remove", "--force", tree)


def create(
    tag: str, commit: str, codename: str, not_carried: str, replaces: str, published: set[str]
) -> None:
    """Create the local tag, or raise with nothing pushed."""
    if not _SHA.fullmatch(commit):
        raise Refused("the commit must be a full 40-character SHA")
    # A checkout holds the branches as they were when the run was dispatched.
    _git(
        "fetch", "--no-tags", "--quiet", REMOTE,
        "+refs/heads/main:refs/remotes/origin/main",
        "+refs/heads/release/*:refs/remotes/origin/release/*",
    )
    # A tag object's SHA would peel to a commit and be tagged as itself.
    if _git("cat-file", "-t", commit, check=False).strip() != "commit":
        raise Refused(f"no commit {commit} in this repository")
    _check_version(tag, commit)
    message = tag_message(tag, codename, not_carried)
    if not published:
        raise Refused("the list of published releases is empty, so it was not read")
    if tag in published:
        raise Refused(f"{tag} is a published release; ship the fix as a new version")
    _check_remote(tag, replaces)
    # release_lines reads the message of the local tag, so it must exist first.
    _git("tag", "--annotate", "--force", tag, commit, "--file=-", stdin=message)
    # The codename's own rule allows line separators that split a tag message.
    message = _git("for-each-ref", "--format=%(contents)", f"refs/tags/{tag}")
    try:
        carried = extract_codename(message)
    except ValueError as error:
        raise Refused(str(error)) from error
    if carried != codename.strip():
        raise Refused(f"the tag would carry the codename {carried!r}, not {codename!r}")
    errors = check(tag, commit, None)
    if errors:
        raise Refused("\n".join(errors))


def push(tag: str, commit: str, replaces: str) -> None:
    """Push the tag alone, then read it back."""
    ref = f"refs/tags/{tag}"
    lease = [f"--force-with-lease={ref}:{replaces}"] if replaces else []
    _git("push", *lease, REMOTE, f"{ref}:{ref}")
    local = _git("rev-parse", ref).strip()
    remote = remote_tag(tag)
    if remote != local:
        raise GitError(f"pushed {tag} as {local}, but {REMOTE} has {remote or 'nothing'}")
    print(f"{REMOTE} has {tag}: tag object {remote}, commit {commit}")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n", 1)[0])
    parser.add_argument("--tag", required=True)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--codename", required=True)
    parser.add_argument("--not-carried", default="")
    parser.add_argument("--replaces", default="")
    parser.add_argument("--push", action="store_true")
    args = parser.parse_args(argv[1:])
    published = {line.strip() for line in sys.stdin if line.strip()}
    try:
        old = ""
        if args.replaces and remote_tag(args.tag) == args.replaces:
            old_commit = _git("rev-parse", f"{args.replaces}^{{commit}}").strip()
            old = f"REPLACES the {args.tag} on {REMOTE}: {args.replaces}, at commit {old_commit}\n"
        create(args.tag, args.commit, args.codename, args.not_carried, args.replaces, published)
        if not args.push:
            check_with_its_own_tools(args.tag, args.commit, published)
        print(f"{args.tag} passes on {args.commit}")
        print(f"  {_git('log', '-1', '--format=%s', args.commit).strip()}")
        print(old or f"{REMOTE} has no {args.tag} yet.\n")
        print(_git("for-each-ref", "--format=%(contents)", f"refs/tags/{args.tag}").strip())
        if args.push:
            push(args.tag, args.commit, args.replaces)
    except Refused as error:
        for line in str(error).splitlines():
            print(f"::error::{line}", file=sys.stderr)
        return 1
    except (ValueError, GitError) as error:
        print(f"::error::{error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
