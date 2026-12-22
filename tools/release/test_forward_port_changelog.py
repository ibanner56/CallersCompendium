#!/usr/bin/env python3
"""Drive forward_port_changelog.py through two release lines in a throwaway repo.

main ships 1.0.0, branches release/1.0, and moves on to 1.1. Patches on
release/1.0 and the stable promotion on release/1.1 each compile cherry-picked
fragments into sections there; the tool must land those sections on main in
SemVer order, delete the fragments they consumed and keep main's own, refuse a
section both lines changed, and do nothing on a second run.
"""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "forward_port_changelog.py"
STRUCTURE = HERE.parent / "ci" / "check_changelog_structure.py"
MARKER = "<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->"
APP = "app/CHANGELOG.md"
SERVER = "server/CHANGELOG.md"


def _changelog(*sections: str) -> str:
    return "\n".join([MARKER, "# Changelog", "", "## [Unreleased]", "", *sections]).rstrip("\n") + "\n"


def _section(version: str, date: str, *fixed: str) -> str:
    lines = [f"## [{version}] - {date}", "", "### Fixed", ""]
    lines += [f"- {entry}" for entry in fixed]
    return "\n".join(lines) + "\n"


class Repo:
    def __init__(self, root: Path) -> None:
        self.root = root
        self.git("init", "-q", "-b", "main")
        for key, value in (("user.email", "t@example.invalid"), ("user.name", "t"), ("commit.gpgsign", "false"), ("tag.gpgsign", "false")):
            self.git("config", key, value)

    def git(self, *args: str) -> str:
        result = subprocess.run(["git", *args], cwd=self.root, capture_output=True, text=True, check=False)
        if result.returncode != 0:
            raise AssertionError(f"git {' '.join(args)}: {result.stderr}")
        return result.stdout.strip()

    def write(self, path: str, text: str) -> None:
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")

    def read(self, path: str) -> str:
        return (self.root / path).read_text(encoding="utf-8")

    def delete(self, path: str) -> None:
        (self.root / path).unlink()

    def exists(self, path: str) -> bool:
        return (self.root / path).exists()

    def commit(self, message: str) -> None:
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)

    def tag(self, name: str) -> None:
        self.git("tag", "-a", name, "-m", name)

    def forward(self, tag: str, *, write: bool = True) -> subprocess.CompletedProcess[str]:
        args = [sys.executable, str(SCRIPT), "--tag", tag, *(["--write"] if write else [])]
        return subprocess.run(args, cwd=self.root, capture_output=True, text=True, check=False, env=dict(os.environ))

    def structure_ok(self) -> None:
        result = subprocess.run(
            [sys.executable, str(STRUCTURE), APP, SERVER], cwd=self.root, capture_output=True, text=True, check=False
        )
        assert result.returncode == 0, result.stdout + result.stderr


def _ok(result: subprocess.CompletedProcess[str], what: str) -> str:
    out = result.stdout + result.stderr
    assert result.returncode == 0, f"{what}: exit {result.returncode}\n{out}"
    return out


def _headings(text: str) -> list[str]:
    return [line for line in text.splitlines() if line.startswith("## [")]


PUBSPEC = "server/pubspec.yaml"


def _resoak() -> None:
    """A re-soak beta forward-ported, then its promotion, which re-dates that section."""
    with tempfile.TemporaryDirectory() as directory:
        repo = Repo(Path(directory))
        repo.write(APP, _changelog(_section("1.1.0", "2027-02-01", "F.")))
        repo.write(SERVER, _changelog(_section("2.0.0", "2027-02-01", "Server launch.")))
        repo.write(PUBSPEC, "name: server\nversion: 2.0.0\n")
        repo.commit("docs(release): prepare v1.1.0-beta")
        repo.tag("v1.1.0-beta")
        repo.git("branch", "release/1.1")
        repo.write("changelog.d/fix-r.json", '{"app": {"fixed": ["R."]}}\n')
        repo.commit("fix: R")

        repo.git("checkout", "-q", "release/1.1")
        repo.write("changelog.d/fix-r.json", '{"app": {"fixed": ["R."]}}\n')
        repo.commit("fix: R (cherry picked)")
        repo.delete("changelog.d/fix-r.json")
        repo.write(APP, _changelog(_section("1.1.1", "2027-02-05", "R."), _section("1.1.0", "2027-02-01", "F.")))
        repo.write(SERVER, _changelog(_section("2.0.1", "2027-02-05", "Server R."), _section("2.0.0", "2027-02-01", "Server launch.")))
        repo.write(PUBSPEC, "name: server\nversion: 2.0.1\n")
        repo.commit("docs(release): prepare v1.1.1-beta")
        repo.tag("v1.1.1-beta")

        repo.git("checkout", "-q", "main")
        out = _ok(repo.forward("v1.1.1-beta", write=False), "dry run of the re-soak")
        assert f"{PUBSPEC}: version 2.0.0 -> 2.0.1, the tag's" in out, out
        assert "version: 2.0.0" in repo.read(PUBSPEC), "a dry run must not write the pubspec"
        out = _ok(repo.forward("v1.1.1-beta"), "forward the re-soak beta")
        assert repo.read(PUBSPEC) == "name: server\nversion: 2.0.1\n", repo.read(PUBSPEC)
        assert not repo.exists("changelog.d/fix-r.json")
        repo.structure_ok()
        repo.commit("docs(release): forward-port v1.1.1-beta")

        # main bumps the server past the line for its own next release.
        repo.write(PUBSPEC, "name: server\nversion: 2.1.0\n")
        repo.commit("main's server moves on")

        # The promotion re-dates [1.1.1] and adds S; main holds the re-soak's copy.
        repo.git("checkout", "-q", "release/1.1")
        repo.write(APP, _changelog(_section("1.1.1", "2027-02-12", "R.", "S."), _section("1.1.0", "2027-02-01", "F.")))
        repo.commit("docs(release): prepare v1.1.1")
        repo.tag("v1.1.1")
        repo.git("checkout", "-q", "main")
        out = _ok(repo.forward("v1.1.1"), "forward the promotion after the re-soak")
        assert f"{APP}: replaced ## [1.1.1] with the tag's" in out, out
        assert "## [1.1.1] - 2027-02-12" in repo.read(APP) and "- R.\n- S." in repo.read(APP), repo.read(APP)
        assert "version: 2.1.0" in repo.read(PUBSPEC), "a higher main version stays"
        assert PUBSPEC not in out, out
        repo.structure_ok()


def main() -> None:
    _resoak()
    with tempfile.TemporaryDirectory() as directory:
        repo = Repo(Path(directory))
        repo.write(APP, _changelog(_section("1.0.0", "2026-12-20", "Launch.")))
        repo.write(SERVER, _changelog(_section("2.0.0", "2026-12-20", "Server launch.")))
        repo.write("changelog.d/README.md", "fragments\n")
        repo.commit("docs(release): prepare v1.0.0")
        repo.tag("v1.0.0")
        repo.git("branch", "release/1.0")

        # main: fix A (a promotion-bar fix, cherry-picked below) and a feature.
        repo.write("changelog.d/fix-a.json", '{"app": {"fixed": ["A."]}}\n')
        repo.commit("fix: A")
        repo.write("changelog.d/feature.json", '{"app": {"added": ["F."]}}\n')
        repo.commit("feat: F")

        # release/1.0: cherry-pick A, prepare and tag v1.0.1 (app and server).
        repo.git("checkout", "-q", "release/1.0")
        repo.write("changelog.d/fix-a.json", '{"app": {"fixed": ["A."]}}\n')
        repo.commit("fix: A (cherry picked)")
        repo.delete("changelog.d/fix-a.json")
        repo.write(APP, _changelog(_section("1.0.1", "2026-12-22", "A."), _section("1.0.0", "2026-12-20", "Launch.")))
        repo.write(SERVER, _changelog(_section("2.0.1", "2026-12-22", "Server A."), _section("2.0.0", "2026-12-20", "Server launch.")))
        repo.commit("docs(release): prepare v1.0.1")
        repo.tag("v1.0.1")
        patch_app = repo.read(APP)

        # main corrects a typo in a released section the line leaves alone.
        repo.git("checkout", "-q", "main")
        repo.write(APP, repo.read(APP).replace("- Launch.", "- Launched."))
        repo.commit("docs: typo in the 1.0.0 notes")
        before = (repo.read(APP), repo.read(SERVER))
        out = _ok(repo.forward("v1.0.1", write=False), "dry run")
        assert "Dry run" in out and "added ## [1.0.1]" in out, out
        assert (repo.read(APP), repo.read(SERVER)) == before, "a dry run must not write"
        assert repo.exists("changelog.d/fix-a.json"), "a dry run must not delete"

        out = _ok(repo.forward("v1.0.1"), "forward v1.0.1")
        assert _headings(repo.read(APP)) == ["## [Unreleased]", "## [1.0.1] - 2026-12-22", "## [1.0.0] - 2026-12-20"], repo.read(APP)
        assert repo.read(APP) == patch_app.replace("- Launch.", "- Launched."), (
            "the tag's new section, and main's own edit to a section the line left alone"
        )
        assert "## [2.0.1] - 2026-12-22" in repo.read(SERVER), repo.read(SERVER)
        assert not repo.exists("changelog.d/fix-a.json"), "the fragment v1.0.1 compiled is deleted on main"
        assert repo.exists("changelog.d/feature.json"), "main's own pending fragment stays"
        assert repo.exists("changelog.d/README.md")
        repo.structure_ok()
        repo.commit("docs(release): forward-port v1.0.1")
        out = _ok(repo.forward("v1.0.1"), "second run")
        assert "already carries" in out and "already matches" in out, out

        # main prepares 1.1.0-beta (compiling F), and branches release/1.1.
        repo.delete("changelog.d/feature.json")
        app = repo.read(APP).replace("## [1.0.1]", _section("1.1.0", "2026-12-23", "F.") + "\n## [1.0.1]", 1)
        repo.write(APP, app)
        repo.commit("docs(release): prepare v1.1.0-beta")
        repo.tag("v1.1.0-beta")
        repo.git("branch", "release/1.1")
        out = _ok(repo.forward("v1.1.0-beta"), "a tag already on main")
        assert "already part of HEAD" in out, out

        # main: fix C lands after the beta and is cherry-picked onto release/1.1.
        repo.write("changelog.d/fix-c.json", '{"app": {"fixed": ["C."]}}\n')
        repo.commit("fix: C")
        repo.git("checkout", "-q", "release/1.1")
        repo.write("changelog.d/fix-c.json", '{"app": {"fixed": ["C."]}}\n')
        repo.commit("fix: C (cherry picked)")
        repo.delete("changelog.d/fix-c.json")
        promoted = repo.read(APP).replace(_section("1.1.0", "2026-12-23", "F."), _section("1.1.0", "2026-12-30", "C.", "F."))
        assert promoted != repo.read(APP)
        repo.write(APP, promoted)
        repo.commit("docs(release): prepare v1.1.0")
        repo.tag("v1.1.0")

        # release/1.0: a second patch, v1.0.2, while 1.1 is on main.
        repo.git("checkout", "-q", "release/1.0")
        repo.write("changelog.d/fix-b.json", '{"app": {"fixed": ["B."]}}\n')
        repo.commit("fix: B (1.0 only)")
        repo.delete("changelog.d/fix-b.json")
        repo.write(APP, repo.read(APP).replace("## [1.0.1]", _section("1.0.2", "2026-12-28", "B.") + "\n## [1.0.1]", 1))
        repo.commit("docs(release): prepare v1.0.2")
        repo.tag("v1.0.2")

        repo.git("checkout", "-q", "main")
        out = _ok(repo.forward("v1.0.2"), "forward v1.0.2")
        assert _headings(repo.read(APP)) == [
            "## [Unreleased]",
            "## [1.1.0] - 2026-12-23",
            "## [1.0.2] - 2026-12-28",
            "## [1.0.1] - 2026-12-22",
            "## [1.0.0] - 2026-12-20",
        ], repo.read(APP)
        assert "changelog.d/fix-b.json: compiled into v1.0.2; not on this branch" in out, out
        assert f"{APP}: ## [1.0.1] already matches the tag" in out, "the earlier patch's section is already on main"
        repo.structure_ok()
        repo.commit("docs(release): forward-port v1.0.2")

        out = _ok(repo.forward("v1.1.0"), "forward v1.1.0")
        assert "replaced ## [1.1.0]" in out, out
        assert "- C.\n- F." in repo.read(APP) and "## [1.1.0] - 2026-12-30" in repo.read(APP), repo.read(APP)
        assert "## [1.0.2] - 2026-12-28" in repo.read(APP), "the promotion must not drop main's other sections"
        assert not repo.exists("changelog.d/fix-c.json")
        repo.structure_ok()
        repo.commit("docs(release): forward-port v1.1.0")

        # Both lines wrote server 2.0.2: refused, and nothing is written.
        repo.write(SERVER, repo.read(SERVER).replace("## [2.0.1]", _section("2.0.2", "2026-12-31", "Main's 2.0.2.") + "\n## [2.0.1]", 1))
        repo.write("changelog.d/fix-d.json", '{"app": {"fixed": ["D."]}}\n')
        repo.commit("main used server 2.0.2")
        repo.git("checkout", "-q", "release/1.0")
        repo.write("changelog.d/fix-d.json", '{"app": {"fixed": ["D."]}}\n')
        repo.commit("fix: D (cherry picked)")
        repo.delete("changelog.d/fix-d.json")
        repo.write(SERVER, repo.read(SERVER).replace("## [2.0.1]", _section("2.0.2", "2027-01-02", "1.0's 2.0.2.") + "\n## [2.0.1]", 1))
        repo.write(APP, repo.read(APP).replace("## [1.0.2]", _section("1.0.3", "2027-01-02", "D.") + "\n## [1.0.2]", 1))
        repo.commit("docs(release): prepare v1.0.3")
        repo.tag("v1.0.3")
        repo.git("checkout", "-q", "main")
        before = (repo.read(APP), repo.read(SERVER))
        result = repo.forward("v1.0.3")
        assert result.returncode == 1 and "## [2.0.2] changed on main and on the release line" in result.stderr, result.stderr
        assert "Nothing was written" in result.stderr
        assert (repo.read(APP), repo.read(SERVER)) == before and repo.exists("changelog.d/fix-d.json")

        # A fragment pending where the line forked, compiled by the line's release.
        repo.write("changelog.d/early.json", '{"app": {"fixed": ["E."]}}\n')
        repo.write("changelog.d/later.json", '{"app": {"fixed": ["L."]}}\n')
        repo.commit("fix: E, and L, which the line leaves for the next release")
        repo.git("checkout", "-q", "-b", "release/1.2")
        repo.delete("changelog.d/early.json")
        repo.write("changelog.d/fix-d.json", "{}\n")
        repo.delete("changelog.d/fix-d.json")
        repo.write(APP, repo.read(APP).replace("## [1.1.0]", _section("1.2.0", "2027-01-05", "E.") + "\n## [1.1.0]", 1))
        repo.commit("docs(release): prepare v1.2.0-beta on its branch")
        repo.tag("v1.2.0-beta")
        repo.git("checkout", "-q", "main")
        out = _ok(repo.forward("v1.2.0-beta"), "a fragment pending at the fork")
        assert not repo.exists("changelog.d/early.json"), out
        assert not repo.exists("changelog.d/fix-d.json"), "pending at the fork and compiled there too"
        assert repo.exists("changelog.d/later.json"), "a fragment still pending at the tag stays"

        repo.commit("docs(release): forward-port v1.2.0-beta")

        # A tag that dropped a released section cannot be forward-ported.
        repo.git("checkout", "-q", "release/1.2")
        app = repo.read(APP)
        repo.write(APP, app[: app.index("## [1.0.0]")].rstrip("\n") + "\n")
        repo.commit("drop the 1.0.0 notes")
        repo.tag("v1.2.0")
        repo.git("checkout", "-q", "main")
        result = repo.forward("v1.2.0")
        assert result.returncode == 1 and "the tag removed ## [1.0.0]" in result.stderr, result.stderr

        for tag, needle in (("v1.0", "is not a vX.Y.Z"), ("v9.9.9", "no tag v9.9.9")):
            result = repo.forward(tag)
            assert result.returncode == 2 and needle in result.stderr, (tag, result.stderr)

    print("forward_port_changelog: OK")


if __name__ == "__main__":
    main()
