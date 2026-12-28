#!/usr/bin/env python3
"""Drive tools/release/release_lines.py against a throwaway repository.

The repository mirrors the release-line model: betas on main, ``release/X.Y``
branched at the beta, patches and promotions cut on the branch, fixes landing
on main first and cherry-picked onto a line. ``origin/*`` refs are written with
``update-ref``, so only the pull-request cases need a remote.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE / "release_lines.py"
sys.path.insert(0, str(HERE))

from release_lines import manifest_channels, parse_tag, superseded  # noqa: E402


class Repo:
    def __init__(self, root: Path) -> None:
        self.root = root
        self.git("init", "--quiet", "-b", "main")
        self.git("config", "user.email", "test@example.com")
        self.git("config", "user.name", "Test")
        self.git("config", "commit.gpgsign", "false")
        self.git("config", "tag.gpgsign", "false")
        self.git("config", "merge.ff", "true")

    def git(self, *args: str) -> str:
        result = subprocess.run(
            ["git", *args], cwd=self.root, capture_output=True, text=True, check=False
        )
        if result.returncode != 0:
            raise AssertionError(f"git {' '.join(args)}: {result.stderr}")
        return result.stdout.strip()

    def commit(self, path: str, text: str, message: str) -> str:
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")
        self.git("add", path)
        self.git("commit", "--quiet", "-m", message)
        return self.git("rev-parse", "HEAD")

    def tag(self, name: str, message: str = "", *, day: int | None = None) -> None:
        """Tag HEAD; ``day`` pins its creation time, so no check can lean on timing."""
        body = message or f"Release {name}\n\nRelease codename: Test"
        if day is None:
            self.git("tag", "-a", name, "-m", body)
            return
        subprocess.run(
            ["git", "tag", "-a", name, "-m", body],
            cwd=self.root, check=True, capture_output=True,
            env=dict(os.environ, GIT_COMMITTER_DATE=f"{1_700_000_000 + day * 86_400} +0000"),
        )

    def remote_ref(self, branch: str, sha: str | None = None) -> None:
        self.git("update-ref", f"refs/remotes/origin/{branch}", sha or "HEAD")

    def run(self, *args: str, stdin: str = "") -> subprocess.CompletedProcess[str]:
        env = dict(os.environ, GIT_CONFIG_NOSYSTEM="1")
        return subprocess.run(
            [sys.executable, str(TOOL), *args],
            cwd=self.root,
            capture_output=True,
            text=True,
            input=stdin,
            env=env,
            check=False,
        )

    def check(self, tag: str, *extra: str) -> subprocess.CompletedProcess[str]:
        commit = self.git("rev-parse", f"refs/tags/{tag}^{{commit}}")
        return self.run("check", "--tag", tag, "--commit", commit, *extra)


def _ok(result: subprocess.CompletedProcess[str], what: str) -> None:
    assert result.returncode == 0, f"{what}: expected pass\n{result.stdout}{result.stderr}"


def _refused(result: subprocess.CompletedProcess[str], what: str, needle: str) -> None:
    assert result.returncode == 1, f"{what}: expected refusal\n{result.stdout}{result.stderr}"
    assert needle in result.stderr, f"{what}: expected {needle!r} in\n{result.stderr}"


def _pure() -> None:
    assert parse_tag("v1.2.0-beta") < parse_tag("v1.2.0") < parse_tag("v1.2.1-beta")
    assert parse_tag("v1.1.9") < parse_tag("v1.2.0-beta")
    assert parse_tag("v1.2.0-beta.1") is None and parse_tag("1.2.0") is None

    # A beta refreshes beta; a stable refreshes both unless a published beta
    # outranks it, and only a published beta counts (drafts are not listed).
    assert manifest_channels("v1.2.0-beta", []) == "beta"
    assert manifest_channels("v1.1.1", ["v1.1.0", "v1.1.0-beta"]) == "stable beta"
    assert manifest_channels("v1.1.1", ["v1.2.0-beta\n", "v1.1.0"]) == "stable"
    assert manifest_channels("v1.2.0", ["v1.2.0-beta"]) == "stable beta"
    assert manifest_channels("v1.2.1", ["v1.2.1-beta", "v1.2.0-beta"]) == "stable beta"
    assert manifest_channels("v1.1.1", ["v1.2.0", "not-a-tag"]) == "stable beta"

    # A stable's notes also carry each lower version of its minor that soaked
    # as a beta and never went stable, back to the minor's last stable.
    tags = [parse_tag(t) for t in ("v1.1.0-beta", "v1.1.1-beta", "v1.1.2-beta", "v1.0.0")]
    assert superseded("v1.1.2", tags) == ["1.1.1", "1.1.0"]
    assert superseded("v1.1.1", tags) == ["1.1.0"]
    assert superseded("v1.1.0", tags) == []
    assert superseded("v1.1.2-beta", tags) == []
    tags.append(parse_tag("v1.1.1"))
    assert superseded("v1.1.2", tags) == [], "stops at the last stable"
    assert superseded("v1.1.3", tags + [parse_tag("v1.1.2")]) == []


def _lines(repo: Repo) -> None:
    server = "server/pubspec.yaml"
    repo.commit(server, "name: server\nversion: 1.0.0\n", "seed")
    repo.commit("app.txt", "1.0\n", "docs(release): prepare v1.0.0-beta")
    repo.tag("v1.0.0-beta")
    repo.commit("app.txt", "1.0 final\n", "docs(release): prepare v1.0.0")
    repo.tag("v1.0.0")
    v100 = repo.git("rev-parse", "HEAD")
    repo.remote_ref("main")

    # The transition: v1.0.0 was tagged on main before any release/1.0 existed.
    # Only a minor's first beta belongs on main; the stable is checked once
    # its line exists.
    _ok(repo.check("v1.0.0-beta"), "a beta on main")
    transition = repo.check("v1.0.0")
    _refused(transition, "a stable on main while its line has no branch", "origin has no release/1.0")
    assert "at v1.0.0's commit" in transition.stderr, transition.stderr
    repo.remote_ref("release/1.0", v100)
    _ok(repo.check("v1.0.0"), "the stable once release/1.0 starts at it")
    assert repo.run("server-changed", "--tag", "v1.0.0").stdout.strip() == "false"
    assert repo.run("server-changed", "--tag", "v1.0.0-beta").stdout.strip() == "true"

    # main moves on; release/1.0 starts at v1.0.0.
    repo.git("branch", "release/1.0", v100)
    feature = repo.commit("feature.txt", "new\n", "feat: something for 1.1")
    fix_f = repo.commit("bug.txt", "fixed F\n", "fix: F")
    fix_k = repo.commit("bug3.txt", "fixed K\n", "fix: K")
    repo.remote_ref("main")

    repo.git("checkout", "--quiet", "release/1.0")
    repo.git("cherry-pick", "-x", fix_f)
    repo.commit("app.txt", "1.0.1\n", "docs(release): prepare v1.0.1")
    repo.tag("v1.0.1")
    repo.remote_ref("release/1.0")
    _ok(repo.check("v1.0.1"), "a patch on its line")
    _ok(repo.check("v1.0.1", "--dispatch-ref", "refs/heads/release/1.0"), "recovery from the line")
    _ok(repo.check("v1.0.1", "--dispatch-ref", "refs/heads/main"), "recovery from main")
    _refused(
        repo.check("v1.0.1", "--dispatch-ref", "refs/heads/release/1.1"),
        "recovery from another line",
        "must be dispatched from main or from release/1.0",
    )
    _refused(
        repo.check("v1.0.1", "--dispatch-ref", "refs/heads/feature"),
        "recovery from a feature branch",
        "must be dispatched",
    )
    assert repo.run("server-changed", "--tag", "v1.0.1").stdout.strip() == "false"

    # A stable tag on main once its line has a branch would ship main's work.
    repo.git("checkout", "--quiet", "main")
    repo.tag("v1.0.2")
    _refused(repo.check("v1.0.2"), "a patch tagged on main", "must be tagged on release/1.0")
    repo.git("tag", "-d", "v1.0.2")

    # No beta for a minor that already went stable.
    repo.git("checkout", "--quiet", "release/1.0")
    repo.tag("v1.0.2-beta")
    _refused(repo.check("v1.0.2-beta"), "a patch beta", "1.0 already went stable (v1.0.0, v1.0.1)")
    repo.git("tag", "-d", "v1.0.2-beta")

    # A commit on neither main nor a line.
    repo.git("checkout", "--quiet", "-b", "stray", feature)
    repo.commit("stray.txt", "x\n", "stray work")
    repo.tag("v1.1.0-beta")
    _refused(repo.check("v1.1.0-beta"), "a beta off main", "must be tagged on main")
    repo.git("tag", "-d", "v1.1.0-beta")

    # The next beta, cut from main after F: F is in its history, so v1.0.1's
    # cherry-pick of F is carried.
    repo.git("checkout", "--quiet", "main")
    repo.tag("v1.1.0-beta")
    _ok(repo.check("v1.1.0-beta"), "a beta whose history has the older line's fix")
    repo.git("branch", "release/1.1")
    repo.remote_ref("release/1.1", "release/1.1")
    _ok(repo.check("v1.1.0-beta"), "the beta once its branch exists")
    # The line takes a commit of its own (a beta blocker's fix), so a later
    # cherry-pick onto it never recreates main's commit byte for byte.
    repo.git("checkout", "--quiet", "release/1.1")
    repo.commit("blocker.txt", "fixed\n", "fix: a 1.1 beta blocker")
    repo.remote_ref("release/1.1")
    repo.git("checkout", "--quiet", "main")
    assert repo.run("server-changed", "--tag", "v1.1.0-beta").stdout.strip() == "false"

    # G lands on main after release/1.1 was cut and reaches only release/1.0
    # (as v1.0.2), with a server change.
    fix_g = repo.commit("bug2.txt", "fixed G\n", "fix: G")
    repo.commit(server, "name: server\nversion: 1.0.1\n", "fix(server): S")
    server_fix = repo.git("rev-parse", "HEAD")
    repo.remote_ref("main")
    repo.git("checkout", "--quiet", "release/1.0")
    repo.git("cherry-pick", "-x", fix_g)
    repo.git("cherry-pick", "-x", server_fix)
    # K needed adapting for 1.0, so its patch differs; only its -x source,
    # which 1.1 has in its history, can show that 1.1 carries it.
    repo.git("cherry-pick", "-x", fix_k)
    (repo.root / "bug3.txt").write_text("fixed K, adapted for 1.0\n", encoding="utf-8")
    repo.git("commit", "--quiet", "--amend", "--no-edit", "-a")
    only_here = repo.commit("legacy.txt", "only on 1.0\n", "fix: code 1.1 removed")
    repo.commit("app.txt", "1.0.2\n", "docs(release): prepare v1.0.2")
    repo.tag("v1.0.2")
    repo.remote_ref("release/1.0")
    assert repo.run("server-changed", "--tag", "v1.0.2").stdout.strip() == "true"

    # Promoting 1.1 without G, S and the 1.0-only fix is refused, naming each.
    repo.git("checkout", "--quiet", "release/1.1")
    repo.commit("app.txt", "1.1.0\n", "docs(release): prepare v1.1.0")
    repo.tag("v1.1.0")
    repo.remote_ref("release/1.1")
    result = repo.check("v1.1.0")
    _refused(result, "a promotion missing an older line's fixes", "lacks commits")
    assert "must be tagged" not in result.stderr, result.stderr
    for subject in ("fix: G", "fix(server): S", "fix: code 1.1 removed"):
        assert f"{subject} (shipped in v1.0.2" in result.stderr, (subject, result.stderr)
    assert "prepare v1.0.2" not in result.stderr, result.stderr
    assert "fix: F" not in result.stderr and "fix: K" not in result.stderr, result.stderr
    repo.git("tag", "-d", "v1.1.0")
    repo.git("reset", "--quiet", "--hard", "HEAD~1")

    # A clean cherry-pick without -x matches by patch. S needed adapting for
    # 1.1 too, so neither patch matches and only the shared -x source does.
    repo.git("cherry-pick", fix_g)
    repo.git("cherry-pick", "-x", server_fix)
    (repo.root / "server" / "notes.txt").write_text("adapted for 1.1\n", encoding="utf-8")
    repo.git("add", "server/notes.txt")
    repo.git("commit", "--quiet", "--amend", "--no-edit")
    repo.commit("app.txt", "1.1.0\n", "docs(release): prepare v1.1.0")
    repo.tag("v1.1.0")
    repo.remote_ref("release/1.1")
    result = repo.check("v1.1.0")
    _refused(result, "only the 1.0-only fix is left", "fix: code 1.1 removed")
    assert "must be tagged" not in result.stderr, result.stderr
    assert "fix: G" not in result.stderr and "fix(server): S" not in result.stderr, result.stderr

    # The tag message can release the line without a fix that does not apply.
    repo.git("tag", "-d", "v1.1.0")
    repo.tag(
        "v1.1.0",
        "Release v1.1.0\n\nRelease codename: Test\n"
        f"Not carried: {only_here[:10]} the 1.0 code it fixed is gone in 1.1\n",
    )
    _ok(repo.check("v1.1.0"), "a promotion carrying or excusing every older fix")
    assert repo.run("server-changed", "--tag", "v1.1.0").stdout.strip() == "true"

    # A bare reason-less exemption is not one.
    repo.git("tag", "-d", "v1.1.0")
    repo.tag("v1.1.0", f"Release v1.1.0\n\nRelease codename: Test\nNot carried: {only_here[:10]}\n")
    _refused(repo.check("v1.1.0"), "an exemption without a reason", "fix: code 1.1 removed")

    # An exemption made when 1.1 went stable holds for every later release:
    # main's next beta lacks the 1.0-only fix too and is not refused for it.
    # It still lacks the 1.1 beta blocker, which was fixed on the line alone.
    repo.git("tag", "-d", "v1.1.0")
    repo.tag(
        "v1.1.0",
        "Release v1.1.0\n\nRelease codename: Test\n"
        f"Not carried: {only_here[:10]} the 1.0 code it fixed is gone in 1.1\n",
    )
    repo.git("checkout", "--quiet", "main")
    repo.tag("v1.2.0-beta")
    result = repo.check("v1.2.0-beta")
    _refused(result, "main's beta without the line-only blocker", "fix: a 1.1 beta blocker (shipped in v1.1.0)")
    assert "fix: code 1.1 removed" not in result.stderr, result.stderr
    repo.git("tag", "-d", "v1.2.0-beta")

    # A 1.0 patch after 1.1 went stable owes nothing to 1.1: only stables
    # ranked below a release are older lines.
    repo.git("checkout", "--quiet", "release/1.0")
    repo.commit("app.txt", "1.0.3\n", "docs(release): prepare v1.0.3")
    repo.tag("v1.0.3")
    repo.remote_ref("release/1.0")
    _ok(repo.check("v1.0.3"), "an older line's patch after the newer line's stable")

    assert repo.run("check", "--tag", "v1.1.0-rc.1", "--commit", "HEAD").returncode == 2
    assert repo.run("server-changed", "--tag", "v9.9.9").returncode == 2


def _picks_and_soaks(repo: Repo) -> None:
    """A squash of several picks, a line cut late, and a stable after a re-soak."""
    repo.commit("app.txt", "1.0\n", "docs(release): prepare v1.0.0-beta")
    repo.tag("v1.0.0-beta")
    repo.commit("app.txt", "1.0 final\n", "docs(release): prepare v1.0.0")
    repo.tag("v1.0.0")
    v100 = repo.git("rev-parse", "HEAD")
    fix_a = repo.commit("a.txt", "fixed A\n", "fix: A")
    beta = repo.commit("app.txt", "1.1\n", "docs(release): prepare v1.1.0-beta")
    repo.tag("v1.1.0-beta")
    fix_b = repo.commit("b.txt", "fixed B\n", "fix: B")
    repo.remote_ref("main")
    repo.remote_ref("release/1.0", v100)
    repo.remote_ref("release/1.1", beta)

    # One PR picked A and B onto 1.0; the squash merge lists both sources.
    repo.git("checkout", "--quiet", "-b", "release/1.0", v100)
    (repo.root / "a.txt").write_text("fixed A\n", encoding="utf-8")
    (repo.root / "b.txt").write_text("fixed B\n", encoding="utf-8")
    repo.git("add", "a.txt", "b.txt")
    repo.git(
        "commit", "--quiet", "-m",
        f"fix: A and B (#7)\n\n* fix: A\n\n(cherry picked from commit {fix_a})\n\n"
        f"* fix: B\n\n(cherry picked from commit {fix_b})",
    )
    squash = repo.git("rev-parse", "HEAD")
    repo.git("commit", "--quiet", "--allow-empty", "-m", "chore: a commit that changes nothing")
    repo.commit("app.txt", "1.0.1\n", "docs(release): prepare v1.0.1")
    repo.tag("v1.0.1")
    repo.remote_ref("release/1.0")
    _ok(repo.check("v1.0.1"), "the squash of two picks ships on 1.0")

    # 1.1 has A in its history but never got B: one carried source is not enough.
    repo.git("checkout", "--quiet", "-b", "release/1.1", beta)
    repo.commit("app.txt", "1.1.0\n", "docs(release): prepare v1.1.0")
    repo.tag("v1.1.0")
    repo.remote_ref("release/1.1")
    result = repo.check("v1.1.0")
    _refused(result, "a promotion with half of a squashed pick", f"{squash[:12]} fix: A and B (#7)")
    assert f"not here: its pick of {fix_b[:12]}" in result.stderr, result.stderr
    assert fix_a[:12] not in result.stderr, result.stderr
    assert "changes nothing" not in result.stderr, result.stderr
    repo.git("tag", "-d", "v1.1.0")
    repo.git("reset", "--quiet", "--hard", "HEAD~1")

    # B needed a schema-free fix only, but it re-soaks 1.1 as v1.1.1-beta.
    repo.git("cherry-pick", "-x", fix_b)
    repo.commit("app.txt", "1.1.1-beta\n", "docs(release): prepare v1.1.1-beta")
    repo.tag("v1.1.1-beta")
    repo.remote_ref("release/1.1")
    _ok(repo.check("v1.1.1-beta"), "a re-soak beta carrying both picks")
    # X.Y.0 never goes stable once the minor re-soaked.
    repo.tag("v1.1.0")
    _refused(repo.check("v1.1.0"), "a stable below its re-soak", "re-soaked as v1.1.1-beta")
    repo.git("tag", "-d", "v1.1.0")
    repo.commit("app.txt", "1.1.1\n", "docs(release): prepare v1.1.1")
    repo.tag("v1.1.1")
    repo.remote_ref("release/1.1")
    _ok(repo.check("v1.1.1"), "the re-soak promoted")
    assert repo.run("superseded", "--tag", "v1.1.1").stdout.strip() == "1.1.0"
    assert repo.run("superseded", "--tag", "v1.1.1-beta").stdout.strip() == ""

    # A line cut from main after its beta holds main work that never soaked.
    repo.git("checkout", "--quiet", "main")
    beta2 = repo.commit("app.txt", "1.2\n", "docs(release): prepare v1.2.0-beta")
    repo.tag("v1.2.0-beta")
    late = repo.commit("c.txt", "unsoaked\n", "feat: after the beta")
    repo.remote_ref("main")
    repo.remote_ref("release/1.2", late)
    _refused(repo.check("v1.2.0-beta"), "a line cut after its beta", "not v1.2.0-beta's commit")
    repo.remote_ref("release/1.2", beta2)
    _ok(repo.check("v1.2.0-beta"), "the line at its beta")
    # A stable tagged on main, its line missing: everything after the beta would ship.
    repo.git("update-ref", "-d", "refs/remotes/origin/release/1.2")
    repo.tag("v1.2.0")
    no_line = repo.check("v1.2.0")
    _refused(no_line, "a stable on main with no line", "origin has no release/1.2")
    assert "at v1.2.0-beta's commit" in no_line.stderr, no_line.stderr
    # A line holding the release but leaving main at another minor's tag.
    repo.git("tag", "-d", "v1.2.0")
    repo.git("checkout", "--quiet", "-b", "wrong-1.2", beta)
    repo.commit("app.txt", "1.2.0 from 1.1\n", "docs(release): prepare v1.2.0")
    repo.tag("v1.2.0")
    repo.remote_ref("release/1.2")
    _refused(repo.check("v1.2.0"), "a line leaving main at a 1.1 tag", "not v1.2.0-beta's commit")
    # A minor's stable on a line cut at that stable, with no beta: the soak skipped.
    repo.git("checkout", "--quiet", "main")
    repo.commit("app.txt", "1.3.0\n", "docs(release): prepare v1.3.0")
    repo.tag("v1.3.0")
    repo.remote_ref("main")
    repo.remote_ref("release/1.3")
    _refused(repo.check("v1.3.0"), "a stable whose line starts at itself", "not v1.3.0-beta's commit")


def _ports_and_recovery(repo: Repo) -> None:
    """A line-only fix ported by an adapted pick; a later patch; a pick in a prep squash."""
    # Every tag is dated, in order, so a check that compared tag times (an
    # earlier round's recovery cutoff did) fails here rather than by chance.
    repo.commit("app.txt", "1.0\n", "docs(release): prepare v1.0.0-beta")
    repo.tag("v1.0.0-beta", day=1)
    v100 = repo.commit("app.txt", "1.0 final\n", "docs(release): prepare v1.0.0")
    repo.tag("v1.0.0", day=2)
    feat = repo.commit("main.txt", "1.1 work\n", "feat: 1.1 work")

    # A fix made on 1.0 itself, where the bug was, shipped as v1.0.1.
    repo.git("checkout", "--quiet", "-b", "release/1.0", v100)
    line_fix = repo.commit("old.txt", "fixed the 1.0 way\n", "fix: only on 1.0")
    repo.commit("app.txt", "1.0.1\n", "docs(release): prepare v1.0.1")
    repo.tag("v1.0.1", day=3)
    repo.remote_ref("release/1.0")
    # Ported to main with -x, adapted to apply there: a different patch.
    repo.git("checkout", "--quiet", "main")
    (repo.root / "new.txt").write_text("fixed the 1.1 way\n", encoding="utf-8")
    repo.git("add", "new.txt")
    repo.git("commit", "--quiet", "-m", f"fix: only on 1.0, ported\n\n(cherry picked from commit {line_fix})")
    repo.commit("app.txt", "1.1\n", "docs(release): prepare v1.1.0-beta")
    repo.tag("v1.1.0-beta", day=4)
    repo.remote_ref("main")
    _ok(repo.check("v1.1.0-beta"), "a beta carrying an adapted -x port of a line fix")

    # v1.0.2 ships while v1.1.0-beta's run is unfinished, with a fix the beta
    # lacks, tagged after it. A recovery only finishes an unpublished draft, so
    # it is refused too, and says to abandon the version, not to re-push it.
    repo.git("checkout", "--quiet", "release/1.0")
    repo.commit("urgent.txt", "fixed\n", "fix: urgent")
    repo.commit("app.txt", "1.0.2\n", "docs(release): prepare v1.0.2")
    repo.tag("v1.0.2", day=5)
    repo.remote_ref("release/1.0")
    pushed = repo.check("v1.1.0-beta")
    _refused(pushed, "a tag push lacking the later patch", "fix: urgent")
    assert "create the tag again" in pushed.stderr and "draft" not in pushed.stderr, pushed.stderr
    recovery = repo.check("v1.1.0-beta", "--dispatch-ref", "refs/heads/main")
    _refused(recovery, "a recovery lacking the later patch", "fix: urgent")
    assert "keep the tag" in recovery.stderr and "create the tag again" not in recovery.stderr, recovery.stderr

    # A preparation PR whose squash also carries a pick of a fix main never got.
    repo.git("checkout", "--quiet", "-b", "topic", v100)
    side_fix = repo.commit("side.txt", "fixed\n", "fix: side")
    repo.git("checkout", "--quiet", "release/1.0")
    (repo.root / "side.txt").write_text("fixed\n", encoding="utf-8")
    (repo.root / "app.txt").write_text("1.0.3\n", encoding="utf-8")
    repo.git("add", "side.txt", "app.txt")
    repo.git(
        "commit", "--quiet", "-m",
        f"docs(release): prepare v1.0.3 (#9)\n\n* fix: side\n\n(cherry picked from commit {side_fix})",
    )
    repo.tag("v1.0.3", day=6)
    # A preparation squash whose pick main already has owes nothing.
    (repo.root / "main.txt").write_text("1.1 work\n", encoding="utf-8")
    (repo.root / "app.txt").write_text("1.0.4\n", encoding="utf-8")
    repo.git("add", "main.txt", "app.txt")
    repo.git(
        "commit", "--quiet", "-m",
        f"docs(release): prepare v1.0.4 (#10)\n\n* feat: 1.1 work\n\n(cherry picked from commit {feat})",
    )
    repo.tag("v1.0.4", day=7)
    repo.remote_ref("release/1.0")
    bundled = repo.check("v1.1.0-beta")
    _refused(bundled, "a pick inside a preparation squash", "docs(release): prepare v1.0.3")
    assert "prepare v1.0.4" not in bundled.stderr, bundled.stderr


def _one_zero_start(repo: Repo) -> None:
    """release/1.0 starts at v1.0.0 itself, not at whatever 1.0 tag sits at its fork."""
    repo.commit("app.txt", "1.0\n", "docs(release): prepare v1.0.0-beta")
    repo.tag("v1.0.0-beta")
    repo.commit("app.txt", "1.0 final\n", "docs(release): prepare v1.0.0")
    repo.tag("v1.0.0")
    repo.commit("c.txt", "unsoaked\n", "feat: after 1.0")
    repo.commit("app.txt", "1.0.1\n", "docs(release): prepare v1.0.1")
    repo.tag("v1.0.1")
    repo.remote_ref("main")
    repo.remote_ref("release/1.0")
    _refused(repo.check("v1.0.1"), "a 1.0 patch starting its own line", "not v1.0.0's commit")


_DB = "packages/compendium_core/lib/src/storage/database.dart"
_DUMP = "packages/compendium_core/drift_schemas/generated/drift_schema_v{}.json"


def _emptied_squashes(repo: Repo, bare: Path) -> None:
    """Squash merges whose message lost its picks: read from the pull request's commits."""
    subprocess.run(["git", "init", "--quiet", "--bare", str(bare)], check=True)
    trace = bare.with_name("trace.log")
    repo.git("remote", "add", "origin", str(bare))

    def asked() -> list[str]:
        """The pull requests whose refs the tool asked origin for since the last call."""
        text = trace.read_text(encoding="utf-8") if trace.exists() else ""
        trace.unlink(missing_ok=True)
        return re.findall(r"ls-remote origin refs/pull/(\d+)/head", text)

    def check(tag: str) -> subprocess.CompletedProcess[str]:
        asked()
        os.environ["GIT_TRACE"] = str(trace)
        try:
            return repo.check(tag)
        finally:
            del os.environ["GIT_TRACE"]

    def squash(
        number: int, picks: list[str], subject: str, *, publish: bool = True,
        then: str = "", merge: str = "",
    ) -> str:
        """Squash-merge a pull request of ``picks`` into HEAD's branch, message emptied.

        Each pick writes a file of its own, so no squash has the patch of what it
        picked. ``then`` adds a last commit that names no pick: it reverts the
        last pick (``revert``), or that and then reapplies it (``reapply``), or
        moves its file (``move``), adds another (``edit``), or merges the line with
        a resolution that drops the pick (``drop``). ``merge`` merges a commit
        in. The pull request's commits exist only on ``origin``.
        """
        base = repo.git("rev-parse", "HEAD")
        branch = repo.git("branch", "--show-current")
        repo.git("checkout", "--quiet", "--detach")
        for index, source in enumerate(picks):
            repo.commit(
                f"pr{number}-{index}.txt", "picked\n",
                f"fix\n\n(cherry picked from commit {source})",
            )
        last = f"pr{number}-{len(picks) - 1}.txt"
        if then in ("revert", "reapply"):
            repo.git("revert", "--no-edit", "HEAD")
        if then == "reapply":
            repo.git("revert", "--no-edit", "HEAD")
        if then == "move":
            repo.git("mv", last, f"moved-{last}")
            repo.git("commit", "--quiet", "-m", "move it")
        if then == "drop":
            tip = repo.git("rev-parse", "HEAD")
            repo.git("checkout", "--quiet", "--detach", base)
            # A pick too, so the merge is the only commit that names none.
            side = repo.commit(
                "side.txt", "side\n", f"fix\n\n(cherry picked from commit {picks[0]})"
            )
            repo.git("checkout", "--quiet", "--detach", tip)
            repo.git("merge", "--quiet", "--no-commit", "--no-ff", side)
            repo.git("rm", "--quiet", "--force", last)
            repo.git("commit", "--quiet", "-m", "Merge the line")
        if then == "edit" or not picks:
            repo.commit(f"pr{number}.txt", "adapted\n", f"adapt for #{number}")
        if merge:
            repo.git("merge", "--quiet", "--no-edit", merge)
        head = repo.git("rev-parse", "HEAD")
        if publish:
            repo.git("push", "--quiet", "origin", f"{head}:refs/pull/{number}/head")
        repo.git("checkout", "--quiet", branch)
        repo.git("merge", "--quiet", "--squash", head)
        repo.git("commit", "--quiet", "-m", f"{subject} (#{number})")
        assert repo.git("rev-parse", "HEAD^") == base
        # Drop the local copy, so the tool has to fetch it.
        repo.git("reflog", "expire", "--expire=now", "--all")
        repo.git("gc", "--quiet", "--prune=now")
        gone = subprocess.run(
            ["git", "cat-file", "-e", head], cwd=repo.root, capture_output=True, check=False
        )
        assert gone.returncode != 0, "the pull request's head must not be local"
        return repo.git("rev-parse", "HEAD")

    def release(tag: str, line: str) -> None:
        repo.commit("app.txt", f"{tag}\n", f"docs(release): prepare {tag}")
        repo.tag(tag)
        repo.remote_ref(line)

    def retract(tag: str, commit: str) -> None:
        repo.git("tag", "-d", tag)
        repo.git("reset", "--quiet", "--hard", commit)

    repo.commit("app.txt", "1.0\n", "docs(release): prepare v1.0.0")
    repo.tag("v1.0.0")
    v100 = repo.git("rev-parse", "HEAD")
    fix_a = repo.commit("a.txt", "A\n", "fix: A (#1)")
    fix_b = repo.commit("b.txt", "B\n", "fix: B (#2)")
    beta = repo.commit("app.txt", "1.1\n", "docs(release): prepare v1.1.0-beta")
    repo.tag("v1.1.0-beta")
    fix_c = repo.commit("c.txt", "C\n", "fix: C (#3)")
    repo.remote_ref("main")
    repo.git("checkout", "--quiet", "-b", "release/1.0", v100)

    # The subject also carries the number of the pull request it picked.
    merged = squash(10, [fix_a, fix_b], "fix: A and B (#1)", then="edit")
    release("v1.0.1", "release/1.0")
    carried = check("v1.1.0-beta")
    assert asked() == ["10"], "T's own line is not read when nothing is missing"
    assert "::warning::#10 also has commits" in carried.stderr, carried.stderr
    assert "the newer line lacks: adapt for #10\n" in carried.stderr, carried.stderr
    _ok(carried, "both picks of an emptied squash are in the beta")
    assert f"{merged[:12]} names no cherry-pick; #10's commits name" in carried.stderr, carried.stderr
    retract("v1.0.1", v100)

    # One pick is missing from the beta: refused, and only that one is named.
    squash(11, [fix_a, fix_c], "fix: A and C")
    release("v1.0.1", "release/1.0")
    half = repo.check("v1.1.0-beta")
    _refused(half, "an emptied squash with a pick the beta lacks", f"not here: its pick of {fix_c[:12]})")
    retract("v1.0.1", v100)

    # So is one its pull request moved, or reverted and then reapplied.
    for number, how in ((23, "move"), (24, "reapply")):
        squash(number, [fix_a, fix_c], f"fix: A and C, {how}", then=how)
        release("v1.0.1", "release/1.0")
        _refused(repo.check("v1.1.0-beta"), how, f"not here: its pick of {fix_c[:12]})")
        retract("v1.0.1", v100)

    # No pull request of that number, or one that picks nothing: still refused.
    squash(12, [fix_a], "fix: A", publish=False)
    release("v1.0.1", "release/1.0")
    _refused(repo.check("v1.1.0-beta"), "a squash whose pull request is gone", "fix: A (#12)")
    retract("v1.0.1", v100)
    squash(13, [], "fix: only on 1.0")
    release("v1.0.1", "release/1.0")
    _refused(repo.check("v1.1.0-beta"), "a pull request with no pick", "fix: only on 1.0 (#13)")
    retract("v1.0.1", v100)

    # A pull request that merged main holds main's commits, pick lines and all.
    repo.git("checkout", "--quiet", "main")
    port = repo.commit("port.txt", "ported\n", f"port\n\n(cherry picked from commit {fix_a})")
    repo.git("checkout", "--quiet", "release/1.0")
    repo.remote_ref("main", port)
    squash(17, [], "fix: only on 1.0", merge=port)
    release("v1.0.1", "release/1.0")
    _refused(repo.check("v1.1.0-beta"), "a pull request that merged main", "fix: only on 1.0 (#17)")
    repo.git("branch", "--force", "main", fix_c)
    repo.remote_ref("main", fix_c)
    retract("v1.0.1", v100)

    # Nor does a pull request with a history of its own.
    lone = repo.git("commit-tree", f"{v100}^{{tree}}", "-m", f"lone\n\n(cherry picked from commit {fix_a})")
    repo.git("push", "--quiet", "origin", f"{lone}:refs/pull/25/head")
    repo.commit("lone.txt", "lone\n", "fix: lone (#25)")
    release("v1.0.1", "release/1.0")
    _refused(repo.check("v1.1.0-beta"), "a pull request of another history", "fix: lone (#25)")
    retract("v1.0.1", v100)

    # A subject naming someone else's pull request (#10 picked A and B) proves
    # nothing, even where it changes a file that one did.
    other = repo.commit("pr10-0.txt", "unrelated\n", "fix: unrelated (#10)")
    release("v1.0.1", "release/1.0")
    _refused(repo.check("v1.1.0-beta"), "a commit that is not #10's merge", "fix: unrelated (#10)")
    # An exemption settles it without asking origin.
    repo.git("tag", "-d", "v1.1.0-beta")
    repo.git("checkout", "--quiet", "--detach", beta)
    repo.tag("v1.1.0-beta", f"Release v1.1.0-beta\n\nNot carried: {other[:12]} not needed")
    repo.git("remote", "set-url", "origin", str(bare) + "-missing")
    _ok(repo.check("v1.1.0-beta"), "an exemption with origin unreachable")
    # Failing to read the pull request is an error, neither a pass nor a refusal.
    repo.git("tag", "-d", "v1.1.0-beta")
    repo.tag("v1.1.0-beta")
    unread = repo.check("v1.1.0-beta")
    assert unread.returncode == 2 and "ls-remote" in unread.stderr, unread.stderr
    # But it does not hide a refusal git could already give.
    both = repo.check("v1.1.0-beta", "--dispatch-ref", "refs/heads/topic")
    _refused(both, "a wrong recovery ref with origin unreachable", "must be dispatched from main")
    assert "cannot tell which older fixes" in both.stderr, both.stderr
    # Nor a fix whose message already shows the beta lacks it.
    repo.git("checkout", "--quiet", "release/1.0")
    repo.commit("c10.txt", "C\n", f"fix: C for 1.0\n\n(cherry picked from commit {fix_c})")
    repo.tag("v1.0.2")
    known = repo.check("v1.1.0-beta")
    _refused(known, "a known missing fix with origin unreachable", f"not here: its pick of {fix_c[:12]})")
    assert "may be incomplete or wrong" in known.stderr and "ls-remote" in known.stderr, known.stderr
    repo.git("tag", "-d", "v1.0.2")
    repo.git("remote", "set-url", "origin", str(bare))
    repo.git("checkout", "--quiet", "release/1.0")
    retract("v1.0.1", v100)

    # A preparation squash with an emptied message: silent when it picked
    # nothing, refused when it picked something the beta lacks.
    squash(14, [], "docs(release): prepare v1.0.1")
    release("v1.0.1", "release/1.0")
    _ok(repo.check("v1.1.0-beta"), "an emptied preparation squash with no pick")
    retract("v1.0.1", v100)
    squash(18, [fix_c], "docs(release): prepare v1.0.1", publish=False)
    release("v1.0.1", "release/1.0")
    _refused(
        repo.check("v1.1.0-beta"), "an emptied preparation squash nothing vouches for",
        "docs(release): prepare v1.0.1 (#18)",
    )
    retract("v1.0.1", v100)
    # One whose message survived says it picked nothing; origin is not asked.
    repo.commit("app.txt", "1.0.1\n", "docs(release): prepare v1.0.1 (#19)\n\nCo-authored-by: T <t@example.com>")
    release("v1.0.1", "release/1.0")
    _ok(check("v1.1.0-beta"), "a preparation squash with its message")
    assert asked() == []
    retract("v1.0.1", v100)
    squash(15, [fix_c], "docs(release): prepare v1.0.1")
    release("v1.0.1", "release/1.0")
    _refused(
        repo.check("v1.1.0-beta"), "an emptied preparation squash with a pick",
        f"not here: its pick of {fix_c[:12]})",
    )

    # The newer line picked C too, in a squash whose message was emptied as well.
    repo.git("checkout", "--quiet", "-b", "release/1.1", beta)
    repo.remote_ref("release/1.1")
    squash(16, [fix_c], "fix: C on 1.1")
    release("v1.1.0", "release/1.1")
    _ok(repo.check("v1.1.0"), "the newer line's own emptied pick")
    # A pull request with any other commit could have undone its pick, as #20 did.
    for number, how in ((20, "revert"), (21, "edit"), (26, "drop")):
        retract("v1.1.0", beta)
        squash(number, [fix_a, fix_c], f"fix: A and C, {how}", then=how)
        release("v1.1.0", "release/1.1")
        result = check("v1.1.0")
        _refused(result, f"a newer line's pick, then {how}", f"not here: its pick of {fix_c[:12]})")
        # main's own pull requests (#1 and #2 are in 1.1's history) are not read.
        assert asked() == ["15", str(number)], how

    # Once the older line's own pull request settles it, the newer line's is not read.
    repo.git("checkout", "--quiet", "release/1.0")
    retract("v1.0.1", v100)
    squash(22, [fix_a], "fix: A")
    release("v1.0.1", "release/1.0")
    _ok(check("v1.1.0"), "a pick the newer line has from its beta")
    assert asked() == ["22"]


def _schema(repo: Repo, version: int, dumps: dict[int, str], message: str) -> str:
    """Commit ``database.dart`` at ``version`` and the given schema dumps."""
    files = {_DB: f"const int kCompendiumSchemaVersion = {version};\n"}
    files.update({_DUMP.format(v): text for v, text in dumps.items()})
    for path, text in files.items():
        file = repo.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")
        repo.git("add", path)
    repo.git("commit", "--quiet", "-m", message)
    return repo.git("rev-parse", "HEAD")


def _schema_agreement(repo: Repo) -> None:
    """A re-soak's new schema version must be the one main ships under that number."""
    _schema(repo, 44, {44: '{"t": [1]}'}, "docs(release): prepare v1.1.0-beta")
    repo.tag("v1.1.0-beta")
    repo.remote_ref("release/1.1")
    _schema(repo, 45, {45: '{"t": [1], "f": 1}'}, "feat: vNext 45")
    fix = _schema(repo, 45, {45: '{"t": [1], "f": 1, "x": 1}'}, "fix: migration x joins vNext")
    repo.remote_ref("main")
    repo.git("checkout", "--quiet", "-b", "line", "v1.1.0-beta")
    _schema(
        repo, 45, {45: '{"x": 1, "t": [1]}'},
        f"fix: migration x\n\n(cherry picked from commit {fix})",
    )
    repo.tag("v1.1.1-beta")
    repo.remote_ref("release/1.1")
    _ok(repo.check("v1.1.1-beta"), "a re-soak raising the schema while main has not released it")

    repo.git("checkout", "--quiet", "main")
    repo.tag("v1.2.0-beta")
    _refused(
        repo.check("v1.2.0-beta"),
        "main releasing a v45 that is not the one the line shipped",
        "schema v45 is not the v45 that v1.1.1-beta shipped",
    )
    repo.git("tag", "-d", "v1.2.0-beta")
    # Realigned: main's v45 is the line's (keys in another order is the same
    # JSON), and main's own v45 work moved to v46.
    _schema(
        repo, 46, {45: '{"t": [1], "x": 1}', 46: '{"t": [1], "x": 1, "f": 1}'},
        "fix(schema): realign v45 with v1.1.1-beta",
    )
    repo.remote_ref("main")
    repo.tag("v1.2.0-beta")
    _ok(repo.check("v1.2.0-beta"), "main after realigning v45 with the line")

    # Retiring v44 and v45 deletes their dumps; a database at either cannot
    # upgrade to this tree, so they are not compared.
    (repo.root / _DB).write_text(
        "const int kCompendiumSchemaVersion = 46;\nconst int kMinSupportedSchemaVersion = 46;\n",
        encoding="utf-8",
    )
    repo.git("rm", "--quiet", _DUMP.format(44), _DUMP.format(45))
    repo.git("add", _DB)
    repo.git("commit", "--quiet", "-m", "chore(schema): retire v44 and v45")
    repo.remote_ref("main")
    repo.tag("v1.3.0-beta")
    _ok(repo.check("v1.3.0-beta"), "main after retiring the version the line shipped")

    # The other way round: the line still has v45, which a newer main tag
    # retired. A database at v45 cannot open that tag, so v45 is not compared.
    repo.git("checkout", "--quiet", "line")
    (repo.root / "notes.txt").write_text("fix y\n", encoding="utf-8")
    repo.git("add", "notes.txt")
    repo.git("commit", "--quiet", "-m", "fix: y")
    repo.tag("v1.1.2-beta")
    repo.remote_ref("release/1.1")
    _ok(repo.check("v1.1.2-beta"), "a line release holding a version main has since retired")
    repo.git("checkout", "--quiet", "main")


def _schema_agreement_every_version(repo: Repo) -> None:
    """Each version both sides raised is compared, not only the highest."""
    _schema(repo, 44, {44: '{"t": 1}'}, "docs(release): prepare v2.1.0-beta")
    repo.tag("v2.1.0-beta")
    repo.git("checkout", "--quiet", "-b", "line")
    _schema(repo, 46, {45: '{"a": 1}', 46: '{"b": 1}'}, "fix: two steps")
    repo.tag("v2.1.1-beta")
    repo.remote_ref("release/2.1")
    repo.git("checkout", "--quiet", "main")
    _schema(repo, 46, {45: '{"a": 2}', 46: '{"b": 1}'}, "feat: main's own v45")
    repo.remote_ref("main")
    repo.tag("v2.2.0-beta")
    _refused(
        repo.check("v2.2.0-beta"),
        "a differing v45 under an agreeing v46",
        "schema v45 is not the v45 that v2.1.1-beta shipped",
    )


def main() -> int:
    _pure()
    with tempfile.TemporaryDirectory() as directory:
        _lines(Repo(Path(directory)))
    with tempfile.TemporaryDirectory() as directory:
        _picks_and_soaks(Repo(Path(directory)))
    with tempfile.TemporaryDirectory() as directory:
        _ports_and_recovery(Repo(Path(directory)))
    with tempfile.TemporaryDirectory() as directory:
        _one_zero_start(Repo(Path(directory)))
    with tempfile.TemporaryDirectory() as directory:
        (Path(directory) / "work").mkdir()
        _emptied_squashes(Repo(Path(directory) / "work"), Path(directory) / "origin.git")
    with tempfile.TemporaryDirectory() as directory:
        _schema_agreement(Repo(Path(directory)))
    with tempfile.TemporaryDirectory() as directory:
        _schema_agreement_every_version(Repo(Path(directory)))
    print("OK: release-line guards")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
