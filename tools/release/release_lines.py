#!/usr/bin/env python3
"""Keep parallel release lines apart: where a tag may sit, what it owes the
other line, and which update channels and server it may move.

Releases run on lines (docs/dev/releasing.md, "Release lines"). ``main``
develops the next minor. A minor's beta is tagged on ``main`` and
``release/X.Y`` starts at that commit; the beta soaks there, is promoted to
``vX.Y.0`` there, and every later ``vX.Y.Z`` patch is cut there too. Fixes land
on ``main`` first and are cherry-picked onto a line, so at any moment one line
may be in beta while an older one ships patches. Every subcommand reads git
only, never the working tree, so ``release.yml`` runs it from the
workflow's own commit even when a recovery run builds an older tag. ``check``
alone may contact ``origin``: it fetches a merged pull request's commits when a
squash merge's message does not say what it picked (:func:`pull_request_sources`).

Subcommands:

``check --tag T --commit SHA [--dispatch-ref REF]``
    Fail when T would ship from the wrong place. A minor's first beta,
    ``vX.Y.0-beta``, must be on ``origin/release/X.Y`` when that branch exists
    and otherwise on ``origin/main``; every other release (a stable, a re-soak
    beta, a patch) must be on ``origin/release/X.Y``, which must exist. The
    line must leave ``main`` at its first beta's commit (1.0's at ``v1.0.0``:
    :func:`line_start`),
    so it does not start from ``main``'s later work and its stable cannot skip
    the beta. A ``vX.Y.Z-beta`` is refused
    once a stable ``X.Y`` release ranks below it: after a minor goes stable
    its fixes ship as patches, with no beta. A stable ``vX.Y.Z`` is refused
    once ``X.Y`` re-soaked as a higher ``vX.Y.W-beta``. A recovery run
    (``--dispatch-ref``) must be dispatched from ``main`` or from T's own line.
    And every commit an older stable line shipped since the lines forked must
    also be in T, so a newer release never lacks a fix an older one has (see
    :func:`missing_fixes`). Every schema version another line's release shipped,
    down to either tree's schema floor, must have the same drift schema dump in T, so no
    upgrade skips a migration step (see :func:`schema_agreement_errors`).

``channels --tag T`` (published release tags on stdin, one per line)
    Print the update channels T's run refreshes. A beta refreshes ``beta``. A
    stable release refreshes ``stable beta`` unless a published beta outranks
    it, in which case it leaves the beta channel alone and prints ``stable``.

``superseded --tag T``
    Print the ``X.Y.W`` versions whose CHANGELOG sections a stable T's
    release notes also carry: each lower ``X.Y`` version, back to the last
    ``X.Y`` stable, that soaked as a beta and never went stable. After a
    re-soak, ``vX.Y.1`` is the minor's first stable, and its users have not
    seen ``X.Y.0``'s notes. Prints nothing for a beta.

``server-changed --tag T``
    Print ``true`` when ``server/pubspec.yaml``'s version at T differs from the
    previous release on T's line (or there is none), else ``false``. A server
    change raises that version (releasing.md, step 2), so ``false`` means T
    carries no server the newest line lacks.

Exit codes: 0 = OK, 1 = the release is refused, 2 = usage or git error.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections.abc import Iterable
from dataclasses import dataclass

REMOTE = "origin"
_CORE = r"(?P<major>0|[1-9]\d*)\.(?P<minor>0|[1-9]\d*)\.(?P<patch>0|[1-9]\d*)"
_TAG_RE = re.compile(rf"^v{_CORE}(?P<beta>-beta)?$")
# `git cherry-pick -x` appends this line; the SHA is the commit picked.
_PICKED_FROM = re.compile(r"^\(cherry picked from commit ([0-9a-f]{40})\)$", re.MULTILINE)
# GitHub ends a squash merge's subject with its pull request's number. A picked
# commit's subject can already end in another; the last is the merge's own.
_PULL_REQUEST = re.compile(r"\(#([1-9]\d*)\)$")
# A line in the annotated tag message that releases T without one of the older
# line's commits, for a fix that does not apply to T (the code it fixed is gone).
_NOT_CARRIED = re.compile(r"^Not carried: ([0-9a-f]{7,40})\s+(\S.*)$", re.MULTILINE)
# Release-preparation commits compile changelogs for one line only; the
# changelog itself reaches main through forward_port_changelog.py.
_RELEASE_PREP_SUBJECT = "docs(release):"
_SERVER_VERSION = re.compile(r"^version:\s*(\S+)\s*$", re.MULTILINE)
_SCHEMA_SOURCE = "packages/compendium_core/lib/src/storage/database.dart"
_SCHEMA_VERSION = re.compile(r"const\s+int\s+kCompendiumSchemaVersion\s*=\s*(\d+)\s*;")
_SCHEMA_FLOOR = re.compile(r"const\s+int\s+kMinSupportedSchemaVersion\s*=\s*(\d+)\s*;")
_SCHEMA_DUMP = "packages/compendium_core/drift_schemas/generated/drift_schema_v{}.json"


class GitError(RuntimeError):
    """A git command failed; never mistaken for "nothing to check"."""


@dataclass(frozen=True, order=True)
class Release:
    """A release tag's identity, ordered as the updater orders it."""

    major: int
    minor: int
    patch: int
    stable: bool  # X.Y.Z-beta sorts below X.Y.Z
    tag: str = ""

    @property
    def line(self) -> str:
        return f"release/{self.major}.{self.minor}"

    @property
    def key(self) -> tuple[int, int, int, bool]:
        return (self.major, self.minor, self.patch, self.stable)


def parse_tag(tag: str) -> Release | None:
    match = _TAG_RE.fullmatch(tag)
    if match is None:
        return None
    return Release(
        int(match["major"]),
        int(match["minor"]),
        int(match["patch"]),
        match["beta"] is None,
        tag,
    )


def _require_release(tag: str) -> Release:
    release = parse_tag(tag)
    if release is None:
        raise ValueError(f"invalid release tag '{tag}'; expected vX.Y.Z or vX.Y.Z-beta")
    return release


def _git(*args: str, check: bool = True, stdin: str | None = None) -> str:
    result = subprocess.run(
        ["git", *args], capture_output=True, text=True, input=stdin, check=False
    )
    if check and result.returncode != 0:
        raise GitError(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout


def _ref_exists(ref: str) -> bool:
    return (
        subprocess.run(
            ["git", "rev-parse", "--verify", "--quiet", f"{ref}^{{commit}}"],
            capture_output=True,
            check=False,
        ).returncode
        == 0
    )


def _is_ancestor(ancestor: str, descendant: str) -> bool:
    result = subprocess.run(
        ["git", "merge-base", "--is-ancestor", ancestor, descendant],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode not in (0, 1):
        raise GitError(f"cannot compare {ancestor} with {descendant}: {result.stderr.strip()}")
    return result.returncode == 0


def release_tags() -> list[Release]:
    """Every ``vX.Y.Z`` / ``vX.Y.Z-beta`` tag in the repository."""
    out = _git("tag", "--list", "v*")
    return [r for r in (parse_tag(line.strip()) for line in out.splitlines()) if r]


# --- check -----------------------------------------------------------------


def _tag_commit(tag: str) -> str:
    return _git("rev-parse", f"refs/tags/{tag}^{{commit}}").strip()


def line_start(release: Release) -> str:
    """The tag whose commit ``release``'s line starts at: its minor's first beta.

    1.0 is the exception: its stable, ``v1.0.0``, was tagged on main before
    lines existed, and ``release/1.0`` starts there.
    """
    if (release.major, release.minor) == (1, 0):
        return "v1.0.0"
    return f"v{release.major}.{release.minor}.0-beta"


def placement_errors(release: Release, commit: str, tags: Iterable[Release] = ()) -> list[str]:
    """T sits on its own line's branch; a minor's first beta may sit on main before it exists."""
    line_ref = f"refs/remotes/{REMOTE}/{release.line}"
    main_ref = f"refs/remotes/{REMOTE}/main"
    first_beta = not release.stable and release.patch == 0
    if not _ref_exists(main_ref):
        raise GitError(f"{REMOTE}/main is not fetched; cannot tell where {release.tag} belongs")
    if _ref_exists(line_ref):
        if not _is_ancestor(commit, line_ref):
            return [
                f"{release.tag} must be tagged on {release.line}: {commit[:12]} is not on "
                f"{REMOTE}/{release.line}. A line's beta re-soaks, stable promotion and "
                "patches are all cut from its release branch."
            ]
        return fork_point_errors(release, line_ref, main_ref, tags)
    if not first_beta:
        start = line_start(release)
        return [
            f"{release.tag} is cut from {release.line}, and {REMOTE} has no "
            f"{release.line}. Create the line at {start}'s commit (git push origin "
            f'"refs/tags/{start}^{{commit}}:refs/heads/{release.line}") and tag the '
            "release on it; a tag on main would ship work that never soaked."
        ]
    if _is_ancestor(commit, main_ref):
        return []
    return [
        f"{release.tag} must be tagged on main, or on {release.line} once it exists: "
        f"{commit[:12]} is on neither."
    ]


def fork_point_errors(
    release: Release, line_ref: str, main_ref: str, tags: Iterable[Release]
) -> list[str]:
    """The line leaves main at :func:`line_start`, so it does not start from later main work.

    So a minor's stable cannot skip its beta either. Only where the line starts
    is checked: main work squash-merged into it by a PR does not move the merge
    base, and only review catches that.
    """
    fork = _git("merge-base", main_ref, line_ref).strip()
    start = line_start(release)
    if any(t.tag == start and _tag_commit(t.tag) == fork for t in tags):
        return []
    return [
        f"{release.line} leaves main at {fork[:12]}, which is not {start}'s commit. "
        "A line starts at its minor's first beta (1.0's at v1.0.0, tagged before "
        "lines existed), so everything on it after that came by cherry-pick; this "
        "one holds main work that never soaked as a beta. Recreate the line at "
        f"{start}'s commit, tagging it on main first if there is none."
    ]


def beta_after_stable_errors(release: Release, tags: Iterable[Release]) -> list[str]:
    """No beta for a minor that already shipped a stable release.

    Only a stable ranked below the beta counts: ``v1.0.0`` follows
    ``v1.0.0-beta``, and recovering that older beta stays allowed.
    """
    if release.stable:
        return []
    shipped = sorted(
        t.tag
        for t in tags
        if t.stable and (t.major, t.minor) == (release.major, release.minor) and t < release
    )
    if not shipped:
        return []
    return [
        f"{release.tag}: {release.major}.{release.minor} already went stable "
        f"({', '.join(shipped)}). After that its fixes ship as stable patches with "
        "no beta; a change that needs a soak goes in the next minor's beta."
    ]


def superseded_stable_errors(release: Release, tags: Iterable[Release]) -> list[str]:
    """No stable below a re-soak: ``vX.Y.1-beta`` replaced ``X.Y.0`` as the candidate."""
    if not release.stable:
        return []
    later = sorted(
        (
            t
            for t in tags
            if not t.stable
            and (t.major, t.minor) == (release.major, release.minor)
            and t.patch > release.patch
        ),
    )
    if not later:
        return []
    return [
        f"{release.tag}: {release.major}.{release.minor} re-soaked as "
        f"{', '.join(t.tag for t in later)}, so {release.tag} would promote a build "
        "that soak replaced. Promote the newest beta's version instead."
    ]


def dispatch_ref_errors(release: Release, dispatch_ref: str | None) -> list[str]:
    """A recovery run loads its workflow from main or from the tag's own line."""
    if dispatch_ref is None:
        return []
    allowed = ("refs/heads/main", f"refs/heads/{release.line}")
    if dispatch_ref in allowed:
        return []
    return [
        f"existing-tag recovery of {release.tag} must be dispatched from main or "
        f"from {release.line} (got {dispatch_ref})"
    ]


def _sources(message: str) -> set[str]:
    return set(_PICKED_FROM.findall(message))


def _commits(rev_range: str, *, merges: bool = False) -> list[tuple[str, str, str]]:
    """(sha, subject, full message) of each commit in ``rev_range``, merges only if asked."""
    out = _git("log", *([] if merges else ["--no-merges"]), "--format=%H%x1f%s%x1f%B%x1e", rev_range)
    commits = []
    for record in out.split("\x1e"):
        record = record.strip("\n")
        if not record:
            continue
        sha, subject, body = record.split("\x1f", 2)
        commits.append((sha, subject, body))
    return commits


def _remote_git(*args: str) -> str:
    """A git command that contacts ``origin``; it is stopped after a minute."""
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0")
    command = f"git {' '.join(args)}"
    try:
        result = subprocess.run(
            ["git", *args], capture_output=True, text=True, env=env, check=False, timeout=60
        )
    except subprocess.TimeoutExpired as error:
        raise GitError(f"{command} got no answer from {REMOTE} in 60 s") from error
    if result.returncode != 0:
        raise GitError(f"{command} failed: {result.stderr.strip()}")
    return result.stdout


def pull_request_sources(sha: str, subject: str) -> tuple[set[str], list[str]] | None:
    """What the pull request that ``sha`` squash-merged picked, read from its commits.

    For a squash whose own message names no pick: the message box can be cleared
    when merging, and a merged message cannot be edited. GitHub keeps a pull
    request's commits at ``refs/pull/N/head``. Returns every source they name,
    and the subjects of the commits that name none, merges included: a merge can
    change files of its own.

    None means they cannot be vouched for: there is no such pull request;
    merging it into ``sha``'s parent does not give exactly ``sha``'s tree, so the
    subject names some other one; or it holds commits of ``main``, whose pick
    lines are not its own. Failing to reach ``origin`` raises :class:`GitError`,
    since it says nothing about the picks.
    """
    match = _PULL_REQUEST.search(subject)
    parents = _git("rev-parse", f"{sha}^@").split()
    if match is None or len(parents) != 1:
        return None
    parent = parents[0]
    ref = f"refs/pull/{match[1]}/head"
    listed = _remote_git("ls-remote", REMOTE, ref).split()
    if not listed:
        return None
    head = listed[0]
    if not _ref_exists(head):
        _remote_git("fetch", "--no-tags", "--quiet", "--no-write-fetch-head", REMOTE, ref)
    if not _git("merge-base", parent, head, check=False).strip():
        return None
    merged = subprocess.run(
        ["git", "merge-tree", "--write-tree", parent, head],
        capture_output=True, text=True, check=False,
    )
    if merged.returncode not in (0, 1):
        raise GitError(f"cannot merge {ref} into {parent[:12]}: {merged.stderr.strip()}")
    if merged.returncode == 1 or merged.stdout.strip() != _git("rev-parse", f"{sha}^{{tree}}").strip():
        return None
    own = _git("rev-list", f"{parent}..{head}", f"^refs/remotes/{REMOTE}/main")
    if own != _git("rev-list", f"{parent}..{head}"):
        return None
    sources: set[str] = set()
    unpicked = []
    for _sha, title, body in reversed(_commits(f"{parent}..{head}", merges=True)):
        named = _sources(body)
        sources |= named
        if not named:
            unpicked.append(title)
    return sources, unpicked


def _shipped_by_squash(sha: str, subject: str) -> set[str] | None:
    """Every source an older line's squash names, even one its pull request undid again.

    A fix wrongly thought shipped is a refusal the maintainer can answer; one
    wrongly thought absent would ship a release without it. Commits that name no
    pick are printed as a warning: nothing here can tell follow-up edits from a
    fix made only on that line.
    """
    read = pull_request_sources(sha, subject)
    if read is None:
        return None
    sources, unpicked = read
    if sources:
        number = _PULL_REQUEST.search(subject)[1]
        print(
            f"{sha[:12]} names no cherry-pick; #{number}'s commits name "
            f"{', '.join(sorted(s[:12] for s in sources))}",
            file=sys.stderr,
        )
        if unpicked:
            print(
                f"::warning::#{number} also has commits that name no cherry-pick; check that "
                f"none is a fix the newer line lacks: {'; '.join(unpicked)}",
                file=sys.stderr,
            )
    return sources


def _tag_messages() -> dict[str, str]:
    """Annotated ``v*`` tag -> its message. A lightweight tag has none."""
    out = _git(
        "for-each-ref",
        "--format=%(refname:short)%00%(objecttype)%00%(contents)%00",
        "refs/tags/v*",
    )
    fields = out.split("\0")
    messages = {}
    for index in range(0, len(fields) - 2, 3):
        name, kind, contents = fields[index].lstrip("\n"), fields[index + 1], fields[index + 2]
        if kind == "tag":
            messages[name] = contents
    return messages


def _with_changes(rev_range: str) -> set[str]:
    """Non-merge commits in the range that change any file (an empty commit carries nothing)."""
    return set(_git("log", "--no-merges", "--format=%H", rev_range, "--", ":/").split())


def _same_patch(ours: str, theirs: str) -> set[str]:
    """Commits only on ``theirs`` with an equal patch only on ``ours`` (a pick without -x).

    git compares file headers first and diffs only on a match, so this stays
    cheap however far main has moved since the lines forked.
    """
    out = _git(
        "log", "--no-merges", "--cherry-mark", "--right-only", "--format=%m %H",
        f"{ours}...{theirs}",
    )
    return {line[2:] for line in out.splitlines() if line.startswith("= ")}


def _squashed_on_line(fork: str, commit: str) -> set[str]:
    """Picks named only by the pull requests of ``commit``'s own line, off ``main``.

    Only a pull request made of nothing but picks counts: any other commit in it,
    a merge included, could have undone one. The picks are taken at their word, as
    in a message that lists them.
    """
    off_main = set(_git("rev-list", f"refs/remotes/{REMOTE}/main..{commit}").split())
    carried: set[str] = set()
    for sha, subject, body in _commits(f"{fork}..{commit}"):
        if sha in off_main and not _sources(body):
            sources, unpicked = pull_request_sources(sha, subject) or (set(), [])
            if not unpicked:
                carried |= sources
    return carried


def missing_fixes(release: Release, commit: str, tags: Iterable[Release]) -> list[str]:
    """Commits an older stable line shipped that T does not carry.

    An older line is any stable tag ranked below T that is not already in T's
    history. Every non-merge commit it shipped after forking from T's history
    must be in T, other than release-preparation commits that name no
    cherry-pick and commits that change nothing. A commit counts as carried when every commit it was
    cherry-picked from (``git cherry-pick -x``; a squash merge of a PR with
    several picks lists them all) is in T or was cherry-picked onto T's side
    too, or when T's side has a commit with the same patch (a clean
    cherry-pick without ``-x``). Anything else needs a
    ``Not carried: <sha> <reason>`` line in the message of T's tag or of any
    release tag ranked between the older release and T, so an exemption made
    when the next line went stable holds for every release after it. A commit
    made on the older line itself counts as carried once T's side has a
    ``-x`` pick of it, even one adapted to apply.

    A squash merge that names no pick is read again from its pull request
    (:func:`pull_request_sources`) once nothing above settles it: on the older
    line, a release-preparation commit with an empty message body included, and
    on T's own line, but not on ``main``, where that would mean a fetch for
    every pull request since the lines forked.
    """
    tags = list(tags)
    older = sorted(
        (
            t
            for t in tags
            if t.stable and t < release and t.tag != release.tag
            and not _is_ancestor(f"refs/tags/{t.tag}", commit)
        ),
        reverse=True,
    )
    if not older:
        return []
    messages = _tag_messages()
    later = {t.tag: t for t in tags if t <= release}
    later[release.tag] = release
    missing: list[str] = []
    seen: set[str] = set()
    ours_by_fork: dict[str, set[str]] = {}
    squashed_by_fork: dict[str, set[str]] = {}
    unread = ""

    def not_here(sources: set[str], ours: set[str]) -> list[str]:
        return sorted(
            s for s in sources if s not in ours and not (_ref_exists(s) and _is_ancestor(s, commit))
        )

    for other in older:
        theirs = f"refs/tags/{other.tag}"
        fork = _git("merge-base", commit, theirs).strip()
        if fork not in ours_by_fork:
            ours_by_fork[fork] = set().union(
                set(), *(_sources(body) for _, _, body in _commits(f"{fork}..{commit}"))
            )
        ours_sources = ours_by_fork[fork]
        exempt = tuple(
            prefix
            for name, t in later.items()
            if other < t
            for prefix, _reason in _NOT_CARRIED.findall(messages.get(name, ""))
        )
        unresolved = []
        for sha, subject, body in _commits(f"{fork}..{theirs}"):
            if sha in seen:
                continue
            seen.add(sha)
            if sha in ours_sources:
                continue
            sources = _sources(body)
            # A preparation PR's squash can also carry a pick; its sources still
            # count, and an emptied message body may have named one.
            prep = subject.startswith(_RELEASE_PREP_SUBJECT) and not sources
            if prep and (body.strip() != subject or not _PULL_REQUEST.search(subject)):
                continue
            if sources and not not_here(sources, ours_sources):
                continue
            if any(sha.startswith(prefix) for prefix in exempt):
                continue
            unresolved.append((sha, subject, sources, prep))
        if not unresolved:
            continue
        changed = _with_changes(f"{fork}..{theirs}")
        same_patch = _same_patch(commit, theirs)
        for sha, subject, sources, prep in unresolved:
            if sha not in changed or sha in same_patch:
                continue
            try:
                if not sources:
                    if unread:
                        continue
                    read = _shipped_by_squash(sha, subject)
                    # Skipped only once its pull request is known to have picked nothing.
                    if prep and read is not None and not read:
                        continue
                    sources = read or set()
                if sources and not not_here(sources, ours_sources):
                    continue
                if fork not in squashed_by_fork and not unread:
                    squashed_by_fork[fork] = _squashed_on_line(fork, commit)
            except GitError as error:
                # Ask origin no more, but still name what is known to be missing.
                unread = str(error)
                if not sources:
                    continue
            ours = ours_sources | squashed_by_fork.get(fork, set())
            uncarried = not_here(sources, ours)
            if sha in ours or (sources and not uncarried):
                continue
            picks = (
                f"; not here: its pick of {', '.join(s[:12] for s in uncarried)}"
                if uncarried
                else ""
            )
            missing.append(f"{sha[:12]} {subject} (shipped in {other.tag}{picks})")
    if unread and not missing:
        raise GitError(unread)
    if unread:
        missing.append(f"this list may be incomplete or wrong: a pull request could not be read ({unread})")
    return missing


def _file_at(ref: str, path: str) -> str | None:
    result = subprocess.run(
        ["git", "show", f"{ref}:{path}"], capture_output=True, text=True, check=False
    )
    return result.stdout if result.returncode == 0 else None


def _schema_at(ref: str) -> int | None:
    """``kCompendiumSchemaVersion`` at ``ref``; None only when the file is absent."""
    source = _file_at(ref, _SCHEMA_SOURCE)
    if source is None:
        return None
    match = _SCHEMA_VERSION.search(source)
    if match is None:
        raise GitError(f"cannot read kCompendiumSchemaVersion from {_SCHEMA_SOURCE} at {ref}")
    return int(match.group(1))


def _floor_at(ref: str) -> int:
    """``kMinSupportedSchemaVersion`` at [ref], or 0 if it declares none."""
    match = _SCHEMA_FLOOR.search(_file_at(ref, _SCHEMA_SOURCE) or "")
    return int(match.group(1)) if match else 0


def _same_dump(ours: str | None, theirs: str | None) -> bool:
    if ours is None or theirs is None:
        return False
    try:
        return json.loads(ours) == json.loads(theirs)
    except ValueError:
        return False


def schema_agreement_errors(release: Release, commit: str, tags: Iterable[Release]) -> list[str]:
    """Every schema version another line's release shipped must be the same here.

    A re-soak beta may raise the schema on its line (CONTRIBUTING.md, "Database
    schema migrations"), and ``main`` may have put other work under the same
    number. A user who took that release is stamped with the number, so
    upgrading to a tree whose step for it differs would never run this tree's
    step. For each release not in ``commit``'s history, compare the drift
    schema dumps of the versions both raised since they forked, as JSON.

    It compares dumps only: the data work an ``if (from < N)`` step does is not
    in the dump, so keeping that the same is the cherry-pick's job. Versions
    below either tree's ``kMinSupportedSchemaVersion`` are skipped: their dumps
    are deleted when they retire, and a database at one cannot upgrade to that
    tree at all. A tree with no ``database.dart`` has no schema to compare
    (every release has one).
    """
    mine = _schema_at(commit)
    if mine is None:
        return []
    floor = _floor_at(commit)
    errors: list[str] = []
    reported: set[int] = set()
    for other in sorted(tags):
        ref = f"refs/tags/{other.tag}"
        if other.tag == release.tag or _is_ancestor(ref, commit):
            continue
        theirs = _schema_at(ref)
        if theirs is None:
            raise GitError(f"cannot read the schema version at {other.tag}")
        fork = _git("merge-base", ref, commit).strip()
        start = max(_schema_at(fork) or 0, floor - 1, _floor_at(ref) - 1)
        for version in range(start + 1, min(mine, theirs) + 1):
            if version in reported:
                continue
            path = _SCHEMA_DUMP.format(version)
            if _same_dump(_file_at(commit, path), _file_at(ref, path)):
                continue
            reported.add(version)
            errors.append(
                f"{release.tag}'s schema v{version} is not the v{version} that "
                f"{other.tag} shipped ({path} differs, or one side lacks it). A user "
                f"who took {other.tag} is already at v{version}, so upgrading to "
                f"{release.tag} would never run this tree's v{version} step. Make "
                f"v{version} here exactly {other.tag}'s, moving any other "
                f"v{version} work to the next version, then tag again "
                "(docs/dev/releasing.md, \"Release lines\")."
            )
    return errors


def check(tag: str, commit: str, dispatch_ref: str | None) -> list[str]:
    release = _require_release(tag)
    tags = release_tags()
    errors = dispatch_ref_errors(release, dispatch_ref)
    errors += placement_errors(release, commit, tags)
    errors += beta_after_stable_errors(release, tags)
    errors += superseded_stable_errors(release, tags)
    errors += schema_agreement_errors(release, commit, tags)
    try:
        missing = missing_fixes(release, commit, tags)
    except GitError as error:
        if not errors:
            raise
        # What git already answered still refuses the release.
        errors.append(f"cannot tell which older fixes {tag} carries: {error}")
        return errors
    if missing:
        if dispatch_ref is None:
            remedy = (
                "Cherry-pick each onto this line (git cherry-pick -x), or, for a fix "
                "that does not apply here, add a 'Not carried: <sha> <reason>' line to "
                "the tag message; then create the tag again, replacing it on origin if "
                "it was pushed (a tag meta refuses has built nothing)"
            )
        else:
            remedy = (
                "A recovery only finishes an unpublished draft, which would ship "
                "without them, and the store build numbers this tag yields may "
                "already be spent, so abandon this version: delete its draft "
                "release but keep the tag (a line's first beta also marks where it "
                "starts), cherry-pick each fix onto the line (git cherry-pick -x) or "
                "name it on a 'Not carried: <sha> <reason>' line, and ship them in "
                "the line's next version"
            )
        errors.append(
            f"{tag} lacks commits an older stable line already shipped, so its users "
            f"would lose those fixes on upgrade. {remedy}:\n  "
            + "\n  ".join(missing)
        )
    return errors


# --- channels --------------------------------------------------------------


def manifest_channels(tag: str, published: Iterable[str]) -> str:
    """The channels whose manifest T refreshes, as release.yml's space-separated list."""
    release = _require_release(tag)
    if not release.stable:
        return "beta"
    for other in (parse_tag(p.strip()) for p in published):
        if other is not None and not other.stable and other > release:
            return "stable"
    return "stable beta"


# --- superseded ------------------------------------------------------------


def superseded(tag: str, tags: Iterable[Release]) -> list[str]:
    """Lower X.Y versions a stable T's notes also carry: soaked as betas, never stable."""
    release = _require_release(tag)
    if not release.stable:
        return []
    names = {t.tag for t in tags}
    cores = []
    for patch in range(release.patch - 1, -1, -1):
        core = f"{release.major}.{release.minor}.{patch}"
        if f"v{core}" in names:
            break
        if f"v{core}-beta" in names:
            cores.append(core)
    return cores


# --- server-changed --------------------------------------------------------


def _server_version(ref: str) -> str | None:
    result = subprocess.run(
        ["git", "show", f"{ref}:server/pubspec.yaml"], capture_output=True, text=True, check=False
    )
    if result.returncode != 0:
        return None
    match = _SERVER_VERSION.search(result.stdout)
    return match.group(1) if match else None


def previous_on_line(release: Release, tags: Iterable[Release]) -> Release | None:
    """The highest-ranked release tag in T's history other than T itself."""
    earlier = [
        t
        for t in tags
        if t.tag != release.tag and _is_ancestor(f"refs/tags/{t.tag}", f"refs/tags/{release.tag}")
    ]
    return max(earlier, default=None)


def server_changed(tag: str) -> bool:
    release = _require_release(tag)
    if not _ref_exists(f"refs/tags/{tag}"):
        raise GitError(f"tag {tag} does not exist")
    current = _server_version(f"refs/tags/{tag}")
    if current is None:
        raise GitError(f"cannot read server/pubspec.yaml's version at {tag}")
    previous = previous_on_line(release, release_tags())
    if previous is None:
        return True
    return _server_version(f"refs/tags/{previous.tag}") != current


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n", 1)[0])
    sub = parser.add_subparsers(dest="command", required=True)
    check_parser = sub.add_parser("check")
    check_parser.add_argument("--tag", required=True)
    check_parser.add_argument("--commit", required=True)
    check_parser.add_argument("--dispatch-ref")
    channels_parser = sub.add_parser("channels")
    channels_parser.add_argument("--tag", required=True)
    superseded_parser = sub.add_parser("superseded")
    superseded_parser.add_argument("--tag", required=True)
    server_parser = sub.add_parser("server-changed")
    server_parser.add_argument("--tag", required=True)
    args = parser.parse_args(argv[1:])

    try:
        if args.command == "check":
            errors = check(args.tag, args.commit, args.dispatch_ref)
            for error in errors:
                print(f"::error::{error}", file=sys.stderr)
            if errors:
                return 1
            print(
                f"{args.tag}: on its release line; carries every older line's fixes; "
                "agrees with every other line's schema."
            )
            return 0
        if args.command == "channels":
            print(manifest_channels(args.tag, sys.stdin))
            return 0
        if args.command == "superseded":
            print(" ".join(superseded(args.tag, release_tags())))
            return 0
        print("true" if server_changed(args.tag) else "false")
        return 0
    except (ValueError, GitError) as error:
        print(f"::error::{error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
