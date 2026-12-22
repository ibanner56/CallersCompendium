#!/usr/bin/env python3
"""Run release.yml's `meta` resolve step against a synthetic origin.

test_release_lines.py proves release_lines.py's rules; this proves release.yml
calls them: a tag on the wrong line or a recovery dispatched from the wrong
branch stops `meta`, an older line's patch leaves the beta channel alone while
a newer beta is published, and `server_changed` reaches the step outputs. The
step body is the workflow's own text, run with bash in a clone of a throwaway
repository that carries copies of the tools the step calls.
"""

from __future__ import annotations

import shutil
import subprocess
import tempfile
from pathlib import Path

from _bash import bash_environ, find_bash
from test_release_workflow_recovery import WORKFLOW, _job_section, _step_script

ROOT = Path(__file__).resolve().parents[2]
TOOLS = (
    "release_lines.py",
    "resolve_release_codename.py",
    "check_beta_prerelease_history.py",
    "android_version_code.py",
)
STEP = "Resolve version/channel and reconcile with pubspec"


def _git(cwd: Path, *args: str) -> str:
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        raise AssertionError(f"git {' '.join(args)}: {result.stderr}")
    return result.stdout.strip()


class Origin:
    """A bare origin and a maintainer clone that commits, branches and tags."""

    def __init__(self, tmp: Path) -> None:
        self.tmp = tmp
        self.bare = tmp / "origin.git"
        _git(tmp, "init", "--quiet", "--bare", "-b", "main", str(self.bare))
        self.dev = tmp / "dev"
        _git(tmp, "clone", "--quiet", str(self.bare), str(self.dev))
        for key, value in (
            ("user.email", "dev@example.com"),
            ("user.name", "Dev"),
            ("commit.gpgsign", "false"),
            ("tag.gpgsign", "false"),
        ):
            _git(self.dev, "config", key, value)
        for name in TOOLS:
            target = self.dev / "tools" / "release" / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(ROOT / "tools" / "release" / name, target)
        self.write("app/pubspec.yaml", "name: app\nversion: 1.0.0\n")
        self.write("server/pubspec.yaml", "name: server\nversion: 1.0.0\n")
        self.commit("seed")

    def write(self, path: str, text: str) -> None:
        file = self.dev / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def commit(self, message: str) -> str:
        _git(self.dev, "add", "-A")
        _git(self.dev, "commit", "--quiet", "-m", message)
        return _git(self.dev, "rev-parse", "HEAD")

    def tag(self, name: str) -> None:
        _git(self.dev, "tag", "-a", name, "-m", f"Release {name}\n\nRelease codename: Test")

    def push(self, *refs: str) -> None:
        _git(self.dev, "push", "--quiet", "--force", "origin", *refs)

    def run(
        self,
        *,
        event: str,
        ref: str,
        sha: str,
        recovery_tag: str = "",
        published: tuple[str, ...] = (),
    ) -> tuple[subprocess.CompletedProcess[str], dict[str, str]]:
        """Run the step in a checkout at `sha` that has the tags but no branches.

        The step must fetch origin/main and origin/release/* itself rather than
        rely on how actions/checkout happened to fetch, so the runner starts
        with neither.
        """
        runner = Path(tempfile.mkdtemp(dir=self.tmp))
        work = runner / "work"
        _git(runner, "init", "--quiet", str(work))
        _git(work, "remote", "add", "origin", str(self.bare))
        _git(work, "fetch", "--quiet", "--tags", "origin", sha)
        _git(work, "checkout", "--quiet", "--detach", sha)
        assert not _git(work, "for-each-ref", "refs/remotes"), "the runner must start without branches"
        stubs = runner / "bin"
        stubs.mkdir()
        (stubs / "gh").write_text(
            "#!/usr/bin/env bash\n"
            'case "$*" in api*releases*) printf "%s\\n" $PUBLISHED ;; *) exit 9 ;; esac\n',
            encoding="utf-8",
        )
        (stubs / "gh").chmod(0o755)
        output = runner / "github_output"
        env = bash_environ(stub_dir=stubs)
        env.update(
            {
                "GITHUB_EVENT_NAME": event,
                "GITHUB_REF": ref,
                "GITHUB_REF_NAME": ref.rsplit("/", 1)[-1],
                "GITHUB_SHA": sha,
                "GITHUB_OUTPUT": str(output),
                "GITHUB_REPOSITORY": "ibanner56/CallersCompendium",
                "RECOVERY_TAG": recovery_tag,
                "GH_TOKEN": "token",
                "PUBLISHED": " ".join(published),
            }
        )
        script = _step_script(_job_section(WORKFLOW.read_text(encoding="utf-8"), "meta"), STEP)
        result = subprocess.run(
            [find_bash(), "-c", script], cwd=work, env=env, capture_output=True, text=True, check=False
        )
        outputs = {}
        if output.exists():
            for line in output.read_text(encoding="utf-8").splitlines():
                key, _, value = line.partition("=")
                outputs[key] = value
        return result, outputs


def _passes(run: tuple[subprocess.CompletedProcess[str], dict[str, str]], what: str) -> dict[str, str]:
    result, outputs = run
    assert result.returncode == 0, f"{what}: meta failed\n{result.stdout}{result.stderr}"
    return outputs


def _stops(run: tuple[subprocess.CompletedProcess[str], dict[str, str]], what: str, needle: str) -> None:
    result, outputs = run
    assert result.returncode != 0, f"{what}: meta passed\n{result.stdout}{result.stderr}"
    assert needle in result.stderr, f"{what}: expected {needle!r}\n{result.stderr}"
    assert not outputs, f"{what}: meta wrote outputs before stopping: {outputs}"


def main() -> None:
    with tempfile.TemporaryDirectory() as directory:
        origin = Origin(Path(directory))
        origin.write("notes.txt", "1.0 beta\n")
        beta = origin.commit("docs(release): prepare v1.0.0-beta")
        origin.tag("v1.0.0-beta")
        origin.push("main", "v1.0.0-beta")
        out = _passes(
            origin.run(event="push", ref="refs/tags/v1.0.0-beta", sha=beta), "a beta on main"
        )
        assert out["manifest_channels"] == "beta" and out["server_changed"] == "true", out
        assert out["notes_also"] == "", out

        origin.write("notes.txt", "1.0\n")
        stable = origin.commit("docs(release): prepare v1.0.0")
        origin.tag("v1.0.0")
        origin.push("main", "v1.0.0")
        _stops(
            origin.run(event="push", ref="refs/tags/v1.0.0", sha=stable, published=("v1.0.0-beta",)),
            "a stable on main before its line has a branch",
            "origin has no release/1.0",
        )

        # release/1.0 starts at v1.0.0, so its recovery runs; main moves on to 1.1.
        _git(origin.dev, "branch", "release/1.0", stable)
        origin.push("release/1.0")
        out = _passes(
            origin.run(event="push", ref="refs/tags/v1.0.0", sha=stable, published=("v1.0.0-beta",)),
            "the stable once its line exists",
        )
        assert out["manifest_channels"] == "stable beta" and out["server_changed"] == "false", out
        assert out["notes_also"] == "", out
        origin.write("app/pubspec.yaml", "name: app\nversion: 1.1.0\n")
        origin.write("server/pubspec.yaml", "name: server\nversion: 1.1.0\n")
        next_beta = origin.commit("docs(release): prepare v1.1.0-beta")
        origin.tag("v1.1.0-beta")
        origin.push("main", "v1.1.0-beta")
        _passes(origin.run(event="push", ref="refs/tags/v1.1.0-beta", sha=next_beta), "the next beta")

        _git(origin.dev, "checkout", "--quiet", "release/1.0")
        origin.write("fix.txt", "fixed\n")
        line_fix = origin.commit("fix: a 1.0 bug")
        origin.write("app/pubspec.yaml", "name: app\nversion: 1.0.1\n")
        patch = origin.commit("docs(release): prepare v1.0.1")
        origin.tag("v1.0.1")
        origin.push("release/1.0", "v1.0.1")
        out = _passes(
            origin.run(
                event="push",
                ref="refs/tags/v1.0.1",
                sha=patch,
                published=("v1.1.0-beta", "v1.0.0", "v1.0.0-beta"),
            ),
            "a patch on its line while a newer beta is published",
        )
        assert out["manifest_channels"] == "stable", out
        assert out["server_changed"] == "false", out
        assert out["source_sha"] == patch and out["recovery"] == "false", out

        out = _passes(
            origin.run(
                event="workflow_dispatch",
                ref="refs/heads/release/1.0",
                sha=patch,
                recovery_tag="v1.0.1",
            ),
            "a recovery dispatched from the tag's line",
        )
        assert out["recovery"] == "true" and out["source_sha"] == patch, out
        assert out["manifest_channels"] == "stable beta", out
        main_tip = _git(origin.dev, "rev-parse", "main")
        _passes(
            origin.run(
                event="workflow_dispatch", ref="refs/heads/main", sha=main_tip, recovery_tag="v1.0.1"
            ),
            "a recovery dispatched from main",
        )
        _stops(
            origin.run(
                event="workflow_dispatch",
                ref="refs/heads/feature",
                sha=main_tip,
                recovery_tag="v1.0.1",
            ),
            "a recovery dispatched from a feature branch",
            "must be dispatched from main or from release/1.0",
        )

        # A 1.0 patch tagged on main once release/1.0 exists ships main's 1.1 work.
        _git(origin.dev, "checkout", "--quiet", "main")
        origin.write("app/pubspec.yaml", "name: app\nversion: 1.0.2\n")
        wrong = origin.commit("docs(release): prepare v1.0.2")
        origin.tag("v1.0.2")
        origin.push("main", "v1.0.2")
        _stops(
            origin.run(event="push", ref="refs/tags/v1.0.2", sha=wrong),
            "a patch tagged on main",
            "must be tagged on release/1.0",
        )

        # A beta for a minor that already went stable.
        _git(origin.dev, "checkout", "--quiet", "release/1.0")
        origin.write("app/pubspec.yaml", "name: app\nversion: 1.0.2\n")
        patch_beta = origin.commit("docs(release): prepare v1.0.2-beta")
        origin.tag("v1.0.2-beta")
        origin.push("release/1.0", "v1.0.2-beta")
        _stops(
            origin.run(event="push", ref="refs/tags/v1.0.2-beta", sha=patch_beta),
            "a patch beta",
            "1.0 already went stable",
        )

        # 1.1 re-soaks as v1.1.1-beta, so its first stable is v1.1.1, whose
        # notes also carry 1.1.0's section.
        _git(origin.dev, "checkout", "--quiet", "-b", "release/1.1", next_beta)
        _git(origin.dev, "cherry-pick", "-x", line_fix)
        origin.write("app/pubspec.yaml", "name: app\nversion: 1.1.1\n")
        origin.commit("docs(release): prepare v1.1.1-beta")
        origin.tag("v1.1.1-beta")
        origin.write("notes.txt", "1.1.1\n")
        promoted = origin.commit("docs(release): prepare v1.1.1")
        origin.tag("v1.1.1")
        origin.push("release/1.1", "v1.1.1-beta", "v1.1.1")
        out = _passes(
            origin.run(
                event="push",
                ref="refs/tags/v1.1.1",
                sha=promoted,
                published=("v1.1.1-beta", "v1.1.0-beta", "v1.0.1"),
            ),
            "a re-soak promoted",
        )
        assert out["notes_also"] == "1.1.0" and out["manifest_channels"] == "stable beta", out

    print("release.yml meta release-line wiring: OK")


if __name__ == "__main__":
    main()
