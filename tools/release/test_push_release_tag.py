#!/usr/bin/env python3
"""Drive push_release_tag.py against a throwaway origin, and pin its workflow."""

from __future__ import annotations

import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from unittest import mock

from _bash import bash_environ, find_bash
from push_release_tag import create, push
from release_lines import GitError
from test_release_meta_lines import Origin, _git
from test_release_workflow_recovery import _step_script

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / "tools" / "release" / "push_release_tag.py"
WORKFLOW = ROOT / ".github" / "workflows" / "release-tag.yml"
TAG = "v1.1.0-beta"
CHANGELOG_TOOLS = (
    "tools/release/compile_changelog_fragments.py",
    "tools/release/gen_release_notes.py",
    "tools/ci/check_changelog_promoted.py",
)


class Case:
    """A 1.0 release and a prepared, untagged 1.1.0-beta on main."""

    def __init__(self, tmp: Path) -> None:
        self.origin = Origin(tmp)
        # Stand-ins for the commit's own changelog tools: record the call, and
        # refuse where the tree has a file named after them.
        for path in CHANGELOG_TOOLS:
            self.origin.write(
                path,
                "import pathlib, sys\n"
                f"open({str(tmp / 'calls')!r}, 'a').write(' '.join(sys.argv) + '\\n')\n"
                f"sys.exit(pathlib.Path({Path(path).name + '.refuse'!r}).exists())\n",
            )
        self.origin.commit("tools")
        self.tag("v1.0.0", day=1)
        self.origin.write("app/pubspec.yaml", "name: app\nversion: 1.1.0\n")
        self.sha = self.origin.commit("docs(release): prepare v1.1.0-beta")
        self.origin.push("main", "v1.0.0", "main:refs/heads/release/1.0")
        # release/1.0 starts at v1.0.0, not at the preparation.
        self.origin.push("v1.0.0^{commit}:refs/heads/release/1.0")
        _git(self.origin.dev, "checkout", "--quiet", "-b", "topic")
        self.unmerged = self._commit_file("extra", "never merged")
        self.broken = {}
        for number, path in enumerate(CHANGELOG_TOOLS):
            _git(self.origin.dev, "checkout", "--quiet", "-b", f"broken{number}", self.sha)
            self.broken[path] = self._commit_file(Path(path).name + ".refuse", path)
        self.origin.push("topic", *(f"broken{n}" for n in range(len(CHANGELOG_TOOLS))))
        self.calls = tmp / "calls"
        self.work = tmp / "work"
        _git(tmp, "clone", "--quiet", str(self.origin.bare), str(self.work))

    def tag(self, name: str, *, day: int) -> None:
        """Tag HEAD on a pinned day: the previous release is found by tag date."""
        date = {"GIT_COMMITTER_DATE": f"{1_700_000_000 + day * 86_400} +0000"}
        with mock.patch.dict(os.environ, date):
            self.origin.tag(name)

    def _commit_file(self, path: str, message: str) -> str:
        self.origin.write(path, message)
        return self.origin.commit(message)

    def run(self, *extra: str, published: str = "v1.0.0\n", **args: str):
        values = {"tag": TAG, "commit": self.sha, "codename": "Test Name", **args}
        flags = [f"--{name.replace('_', '-')}={value}" for name, value in values.items()]
        env = dict(
            os.environ,
            GIT_COMMITTER_NAME="bot",
            GIT_COMMITTER_EMAIL="bot@example.com",
            GIT_CONFIG_GLOBAL=os.devnull,
        )
        return subprocess.run(
            [sys.executable, str(TOOL), *flags, *extra],
            cwd=self.work, env=env, input=published, capture_output=True, text=True, check=False,
        )

    def remote(self, tag: str = TAG) -> str:
        return _git(self.origin.bare, "for-each-ref", "--format=%(objectname)", f"refs/tags/{tag}")

    def refused(self, why: str, *extra: str, code: int = 1, **args: str) -> None:
        before = self.remote(args.get("tag", TAG))
        result = self.run("--push", *extra, **args)
        assert result.returncode == code, (why, result.returncode, result.stderr)
        assert why in result.stderr, (why, result.stderr)
        assert self.remote(args.get("tag", TAG)) == before, f"{why}: the remote tag changed"


def _pushes(case: Case) -> None:
    dry = case.run()
    assert dry.returncode == 0, dry.stderr
    calls = case.calls.read_text(encoding="utf-8").splitlines()
    assert calls == [
        "tools/release/compile_changelog_fragments.py --check",
        "tools/release/gen_release_notes.py --check --version 1.1.0-beta "
        f"--tag {TAG} --channel beta --changelog app/CHANGELOG.md",
        "tools/ci/check_changelog_promoted.py --version 1.1.0-beta --previous-ref v1.0.0",
    ], calls
    assert "origin has no" in dry.stdout and "docs(release): prepare" in dry.stdout
    assert len(_git(case.work, "worktree", "list").splitlines()) == 1
    assert "Release codename: Test Name" in dry.stdout
    assert not case.remote(), "a run without --push must push nothing"

    exemption = f"Not carried: {'a' * 40} the code it fixed is gone"
    done = case.run("--push", not_carried=exemption)
    assert done.returncode == 0, done.stderr
    assert len(case.calls.read_text(encoding="utf-8").splitlines()) == 3, (
        "the job that holds the key must not run the tagged commit's tools"
    )
    bare = case.origin.bare
    assert _git(bare, "cat-file", "-t", f"refs/tags/{TAG}") == "tag"
    assert _git(bare, "rev-parse", f"refs/tags/{TAG}^{{commit}}") == case.sha
    assert _git(bare, "for-each-ref", "--format=%(contents)", f"refs/tags/{TAG}") == (
        f"Release {TAG}\n\nRelease codename: Test Name\n{exemption}"
    )


def _refusals(case: Case) -> None:
    case.refused("full 40-character SHA", commit=case.sha[:12])
    case.refused("no commit", commit="0" * 40)
    case.refused("invalid release tag", tag="v1.1")
    case.refused("invalid release tag", tag="v1.\u0661.0-beta")
    case.refused("v1.1000.0-beta", tag="v1.1000.0-beta")
    case.refused("must be tagged on main", commit=case.unmerged)
    case.refused("no commit", commit=_git(case.work, "rev-parse", "v1.0.0"))
    case.refused("has version 1.1.0, not 1.2.0", tag="v1.2.0-beta")
    case.refused("must not be empty", codename=" ")
    case.refused("control characters", codename="One\nRelease codename: Two")
    case.refused("exactly one release codename", codename="One\u2028Release codename: Two")
    case.refused("would carry the codename 'One'", codename="One\u0085Two")
    case.refused("not a 'Not carried:", not_carried="Release codename: Two")
    case.refused("is a published release", published=f"v1.0.0\n{TAG}\n")
    case.refused("it was not read", published="")
    # The release-line rule: a stable is cut from its line, not from main.
    case.refused("has no release/1.1", tag="v1.1.0")
    # Each of the commit's own changelog tools can refuse it, before the approval.
    for number, (path, sha) in enumerate(case.broken.items()):
        case.origin.push(f"broken{number}:main")
        result = case.run(commit=sha)
        assert result.returncode == 1 and f"{path} refuses" in result.stderr, result.stderr
    case.origin.push("main")
    _git(case.work, "tag", "v1.1.0-beta.1", case.sha)
    case.refused("already has prerelease tag(s)")


def _own_tools(case: Case) -> None:
    """The commit's own line tool decides too, not only the copy running here."""
    dev = case.origin
    _git(dev.dev, "checkout", "--quiet", "--detach", case.sha)
    unversioned = case._commit_file("server/pubspec.yaml", "name: server\n")
    dev.push(f"{unversioned}:refs/heads/main")
    result = case.run(commit=unversioned)
    assert result.returncode == 1 and "release_lines.py refuses" in result.stderr, result.stderr

    _git(dev.dev, "checkout", "--quiet", "--detach", case.sha)
    stub = "import sys\nsys.exit('check' in sys.argv and 'its own rule')\n"
    own = case._commit_file("tools/release/release_lines.py", stub)
    dev.push(f"{own}:refs/heads/main")
    result = case.run(commit=own)
    assert result.returncode == 1 and "its own rule" in result.stderr, result.stderr


def _stable(case: Case) -> None:
    """A stable that promotes a re-soak, on a line that moved after the clone."""
    dev = case.origin
    _git(dev.dev, "checkout", "--quiet", "--detach", case.sha)
    case.tag(TAG, day=2)
    dev.push(TAG, f"{case.sha}:refs/heads/release/1.1")
    dev.write("app/pubspec.yaml", "name: app\nversion: 1.1.1\n")
    dev.commit("docs(release): prepare v1.1.1-beta")
    case.tag("v1.1.1-beta", day=3)
    sha = case._commit_file("notes", "docs(release): prepare v1.1.1")
    dev.push("v1.1.1-beta", f"{sha}:refs/heads/release/1.1")
    _git(case.work, "fetch", "--quiet", "origin", "tag", TAG, "tag", "v1.1.1-beta")
    # v1.1.1-beta is a draft here, so the previous published release is v1.1.0-beta.
    done = case.run("--push", tag="v1.1.1", commit=sha, published=f"v1.0.0\n{TAG}\n")
    assert done.returncode == 0, done.stderr
    assert case.remote("v1.1.1"), "the stable must be pushed"
    dry = case.run(
        tag="v1.1.1", commit=sha, published=f"v1.0.0\n{TAG}\n", replaces=case.remote("v1.1.1")
    )
    assert dry.returncode == 0, dry.stderr
    calls = case.calls.read_text(encoding="utf-8").splitlines()
    assert calls[1:] == [
        "tools/release/gen_release_notes.py --check --version 1.1.1 --tag v1.1.1 "
        "--channel stable --changelog app/CHANGELOG.md --also-version 1.1.0",
        f"tools/ci/check_changelog_promoted.py --version 1.1.1 --previous-ref {TAG}",
    ], calls


def _replaces(case: Case) -> None:
    assert case.run("--push", codename="Wrong").returncode == 0
    first = case.remote()
    case.refused("already has")
    case.refused("full 40-character SHA of the existing tag", replaces=first[:12])
    case.refused("not " + "b" * 40, replaces="b" * 40)
    dry = case.run(replaces=first)
    assert f"REPLACES the {TAG} on origin: {first}" in dry.stdout, dry.stdout + dry.stderr
    done = case.run("--push", replaces=first)
    assert done.returncode == 0, done.stderr
    assert case.remote() != first
    message = _git(case.origin.bare, "for-each-ref", "--format=%(contents)", f"refs/tags/{TAG}")
    assert "Release codename: Test Name" in message


def _races(case: Case) -> None:
    """Origin's tag appears or moves between the check and the push."""

    def lose(replaces: str, subject: str) -> str:
        create(TAG, case.sha, "Test Name", "", replaces, {"v1.0.0"})
        _git(case.origin.dev, "tag", "-f", "-a", TAG, "-m", subject, case.sha)
        case.origin.push(f"refs/tags/{TAG}")
        theirs = case.remote()
        try:
            push(TAG, case.sha, replaces)
        except GitError:
            pass
        else:
            raise AssertionError(f"{subject}: the push must fail")
        assert case.remote() == theirs, f"{subject}: the other writer's tag must survive"
        return theirs

    home = Path.cwd()
    _git(case.work, "config", "user.name", "Test")
    _git(case.work, "config", "user.email", "test@example.com")
    os.chdir(case.work)
    try:
        lose(lose("", "appeared"), "moved")
        create(TAG, case.sha, "Test Name", "", case.remote(), {"v1.0.0"})
        with mock.patch("push_release_tag.remote_tag", return_value=""):
            try:
                push(TAG, case.sha, case.remote())
            except GitError as error:
                assert "has nothing" in str(error), error
            else:
                raise AssertionError("a push that is not read back must not report success")
    finally:
        os.chdir(home)


def _workflow() -> None:
    text = WORKFLOW.read_text(encoding="utf-8")
    head, push = text.split("\n  push:\n")
    check = head.split("\n  check:\n")[1]
    assert "secrets." not in head and "--push" not in check, "check must hold no credential"
    assert "    environment: release-tag\n" in push and "    needs: check\n" in push
    assert "ssh-key: ${{ secrets.RELEASE_TAG_DEPLOY_KEY }}" in push
    assert '"$GITHUB_REF" != "refs/heads/main"' in check
    assert re.findall(r"^\s*permissions:\n(?:\s+.*\n)", text, re.MULTILINE) == [
        "\npermissions:\n  contents: read\n"
    ]
    assert "if: github.repository == 'ibanner56/CallersCompendium'" in check
    assert "persist-credentials: false" in check and "persist-credentials" not in push
    # The key's job runs this branch's tools: another `ref:` would run the tagged commit's.
    assert not re.search(r"^\s+(ref|repository):", push, re.MULTILINE)
    assert "'REPLACE tag'" in head
    before = _step_script(check, "Create and check the tag without pushing it")
    after = _step_script(push, "Check the tag again and push it")
    for job, script in ((check, before), (push, after)):
        assert "fetch-depth: 0" in job and "fetch-tags: true" in job
        assert script.startswith("set -euo pipefail\n")
        assert "select(.draft == false)" in script and '<<< "$published"' in script
        for name in ("tag", "commit", "codename", "not-carried", "replaces"):
            assert f'--{name} "${name.replace("-", "_").upper()}"' in script, name
    assert "--push" in after
    for job, step, variable, good, bad in (
        (check, "Require a run from main", "GITHUB_REF", "refs/heads/main", "refs/heads/x"),
        (push, "Require the deploy key", "HAS_KEY", "true", "false"),
    ):
        script = _step_script(job, step)
        for value, code in ((good, 0), (bad, 1)):
            env = {**bash_environ(), variable: value}
            result = subprocess.run([find_bash(), "-c", script], env=env, capture_output=True)
            assert result.returncode == code, (step, value, result.returncode)
    # Inputs reach the shell only through the environment.
    for script in re.findall(r"run: \|\n((?: {10}.*\n|\n)+)", text):
        assert "${{" not in script, script
    assert len(re.findall(r"run: \|", text)) == 4


def main() -> int:
    _workflow()
    for scenario in (_pushes, _refusals, _own_tools, _stable, _replaces, _races):
        with tempfile.TemporaryDirectory() as directory:
            scenario(Case(Path(directory)))
    print("OK: release tag push")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
