#!/usr/bin/env python3
"""Drive tools/release/deploy_athenaeum.sh against a local origin and stub docker.

The script runs on the production host, so the properties worth pinning are the
ones that protect it: it builds the commit the tag names (not main, and not
whatever else is in the host's working tree), it never
touches the running container if the build fails, it fails when the new server
does not come up, and it rejects arguments that are not a SHA and a release
version before running anything.
"""

import os
import shlex
import subprocess
import tempfile
from pathlib import Path

from _bash import bash_environ, find_bash

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools" / "release" / "deploy_athenaeum.sh"


def _git(cwd: Path, *args: str) -> str:
    res = subprocess.run(
        ["git", *args], cwd=str(cwd), capture_output=True, text=True, check=True
    )
    return res.stdout.strip()


def _write_stub(path: Path, body: str) -> None:
    path.write_text("#!/bin/sh\n" + body, encoding="utf-8")
    path.chmod(0o755)


def _setup(tmp: Path) -> tuple[Path, str, str]:
    """An origin with a tagged commit, a later main commit, and a host checkout."""
    origin = tmp / "origin.git"
    _git(tmp, "init", "--quiet", "--bare", "-b", "main", str(origin))
    seed = tmp / "seed"
    _git(tmp, "clone", "--quiet", str(origin), str(seed))
    _git(seed, "config", "user.email", "seed@example.com")
    _git(seed, "config", "user.name", "Seed")
    (seed / "marker.txt").write_text("tagged\n", encoding="utf-8")
    # Unchanged by the later commit, so a local edit to it survives checkout.
    (seed / "stable.txt").write_text("committed\n", encoding="utf-8")
    (seed / ".gitignore").write_text("ignored.txt\n", encoding="utf-8")
    _git(seed, "add", "marker.txt", "stable.txt", ".gitignore")
    _git(seed, "commit", "--quiet", "-m", "tagged")
    tagged = _git(seed, "rev-parse", "HEAD")
    (seed / "marker.txt").write_text("later\n", encoding="utf-8")
    _git(seed, "commit", "--quiet", "-am", "later main commit")
    later = _git(seed, "rev-parse", "HEAD")
    _git(seed, "push", "--quiet", "origin", "HEAD:main")
    host = tmp / "host"
    _git(tmp, "clone", "--quiet", str(origin), str(host))
    return host, tagged, later


def _run(
    tmp: Path,
    host: Path,
    sha: str,
    version: str,
    *,
    docker_fail: str = "",
    heartbeat_ok: bool = True,
    inspect: str | None = None,
    existing_container: bool = True,
    running_image: str = "callers-compendium-athenaeum:2026-10-17",
    server_changed: str | None = None,
) -> tuple[subprocess.CompletedProcess, list[str]]:
    stubs = tmp / "stubs"
    stubs.mkdir(exist_ok=True)
    log = tmp / "calls.log"
    log.write_text("", encoding="utf-8")
    _write_stub(stubs / "sudo", '[ "$1" = "-n" ] && shift\nexec "$@"\n')
    # Fed on stdin like the real `ssh ... bash -s`; the docker stub drains stdin,
    # so a script that is not parsed whole loses its tail and fails below.
    # `docker build` also records what its build context held, so the test can
    # assert the image was built from the tagged tree and nothing else. A `-`
    # context is a tar on stdin; any other is a directory.
    _write_stub(
        stubs / "docker",
        f"""echo "docker $*" >> {shlex.quote(str(log))}
# A stdin reader must not swallow the rest of the script, so every call drains
# stdin; `docker build -` drains it by reading the tar context from it.
[ "$1" = build ] || cat > /dev/null
case "$1" in
  build)
    for last in "$@"; do :; done
    if [ "$last" = - ]; then
      ctx=$(mktemp -d {shlex.quote(str(tmp))}/context.XXXXXX)
      tar -xf - -C "$ctx" || exit 1
    else
      cat > /dev/null
      ctx=$last
    fi
    echo "tree=$(cat "$ctx/marker.txt")" >> {shlex.quote(str(log))}
    echo "stable=$(cat "$ctx/stable.txt")" >> {shlex.quote(str(log))}
    for extra in untracked.txt ignored.txt; do
      [ -e "$ctx/$extra" ] && echo "context has $extra" >> {shlex.quote(str(log))}
    done
    ;;
  container) [ "{int(existing_container)}" = 1 ] || exit 1 ;;
  inspect) case "$*" in
    *RestartCount*) echo '{inspect if inspect is not None else "true callers-compendium-athenaeum:" + version + " 0"}' ;;
    *) echo '{running_image}' ;;
  esac ;;
esac
[ "$1" = "{docker_fail}" ] && exit 1
exit 0
""",
    )
    _write_stub(stubs / "curl", f'echo "curl $*" >> {shlex.quote(str(log))}\nexit {0 if heartbeat_ok else 22}\n')
    _write_stub(stubs / "sleep", "exit 0\n")
    env = bash_environ()
    env["PATH"] = f"{stubs}{os.pathsep}{env['PATH']}"
    env["ATHENAEUM_REPO_DIR"] = str(host)
    env["ATHENAEUM_HEARTBEAT_ATTEMPTS"] = "3"
    args = [sha, version] if server_changed is None else [sha, version, server_changed]
    res = subprocess.run(
        [find_bash(), "-s", "--", *args],
        stdin=SCRIPT.open("rb"),
        env=env,
        capture_output=True,
        text=True,
    )
    return res, log.read_text(encoding="utf-8").splitlines()


def _docker_verbs(calls: list[str]) -> list[str]:
    return [c.split()[1] for c in calls if c.startswith("docker ")]


def main() -> None:
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        host, tagged, later = _setup(tmp)

        # Happy path: builds the TAGGED commit (not main's later one), tags the
        # image with the release version, then swaps the container.
        res, calls = _run(tmp, host, tagged, "0.7.0-beta")
        out = res.stdout + res.stderr
        assert res.returncode == 0, out
        assert _git(host, "rev-parse", "HEAD") == tagged
        assert "tree=tagged" in calls, calls
        assert any(
            c.startswith("docker build ")
            and "--tag callers-compendium-athenaeum:0.7.0-beta" in c
            and "--file server/Dockerfile" in c
            for c in calls
        ), calls
        verbs = _docker_verbs(calls)
        assert verbs.index("build") < verbs.index("stop") < verbs.index("rm") < verbs.index("run"), verbs
        run_call = next(c for c in calls if c.startswith("docker run "))
        for flag in (
            "--name athenaeum", "--network host", "--restart unless-stopped",
            "--read-only", "--env-file /root/athenaeum.env",
            "callers-compendium-athenaeum:0.7.0-beta",
        ):
            assert flag in run_call, (flag, run_call)
        assert any(c.startswith("curl ") for c in calls), calls

        # Local state in the host checkout never reaches the image: a
        # non-conflicting edit to a tracked file, an untracked file, and an
        # ignored file all survive `git checkout`, and the build must see none
        # of them.
        (host / "stable.txt").write_text("edited on the host\n", encoding="utf-8")
        (host / "untracked.txt").write_text("stray\n", encoding="utf-8")
        (host / "ignored.txt").write_text("build output\n", encoding="utf-8")
        res, calls = _run(tmp, host, tagged, "0.7.0-beta")
        assert res.returncode == 0, res.stdout + res.stderr
        assert _git(host, "rev-parse", "HEAD") == tagged
        assert "tree=tagged" in calls and "stable=committed" in calls, calls
        assert not any(c.startswith("context has ") for c in calls), calls
        (host / "untracked.txt").unlink()
        (host / "ignored.txt").unlink()
        _git(host, "checkout", "--", "stable.txt")

        # A first deploy has no container to stop; that must not be an error.
        res, calls = _run(tmp, host, tagged, "0.7.0", existing_container=False)
        assert res.returncode == 0, res.stdout + res.stderr
        assert "stop" not in _docker_verbs(calls) and "run" in _docker_verbs(calls), calls

        # A failed build must leave the running container alone.
        res, calls = _run(tmp, host, tagged, "0.7.0-beta", docker_fail="build")
        assert res.returncode != 0
        assert not {"stop", "rm", "run"} & set(_docker_verbs(calls)), calls

        # A failed `docker run` fails the deploy.
        res, _ = _run(tmp, host, tagged, "0.7.0-beta", docker_fail="run")
        assert res.returncode != 0

        # A server that never answers /heartbeat fails the deploy.
        res, _ = _run(tmp, host, tagged, "0.7.0-beta", heartbeat_ok=False)
        assert res.returncode != 0 and "did not answer" in res.stdout + res.stderr

        # A container that is answering but is restarting, or is not the new
        # image, fails the deploy.
        for state in ("true callers-compendium-athenaeum:0.7.0-beta 2",
                      "true callers-compendium-athenaeum:0.6.0-beta 0",
                      "false callers-compendium-athenaeum:0.7.0-beta 0"):
            res, _ = _run(tmp, host, tagged, "0.7.0-beta", inspect=state)
            assert res.returncode != 0 and "is not the fresh" in res.stdout + res.stderr, state

        # The server is never downgraded: an older (or beta-of-the-same-core)
        # release that changes the server is refused before anything is fetched
        # or built, while the same version, a newer one, and a legacy
        # date-tagged container proceed. Without the third argument a release
        # counts as changing the server.
        image = "callers-compendium-athenaeum:"
        for running, new_version, changed, outcome in (
            ("0.8.0-beta", "0.7.0-beta", None, "refused"),
            ("0.8.0-beta", "0.7.0-beta", "true", "refused"),
            ("0.7.0", "0.7.0-beta", "true", "refused"),
            ("0.10.0", "0.9.0", None, "refused"),
            ("0.7.0-beta", "0.7.0-beta", None, "deployed"),
            ("0.7.0-beta", "0.7.0", "true", "deployed"),
            ("0.7.0", "0.10.0", None, "deployed"),
            ("2026-10-17", "0.7.0-beta", None, "deployed"),
            # An older line's patch while a newer beta's server is live: when
            # it changes no server there is nothing to deploy, and the newer
            # server stays. A same-or-newer release still deploys.
            ("1.2.0-beta", "1.1.1", "false", "skipped"),
            ("1.1.1", "1.1.0", "false", "skipped"),
            ("1.1.0", "1.1.1", "false", "deployed"),
            ("1.1.1", "1.1.1", "false", "deployed"),
        ):
            res, calls = _run(
                tmp,
                host,
                tagged,
                new_version,
                running_image=image + running,
                server_changed=changed,
            )
            out = res.stdout + res.stderr
            verbs = set(_docker_verbs(calls))
            case = (running, new_version, changed, out)
            if outcome == "refused":
                assert res.returncode != 0 and "refusing to downgrade" in out, case
                assert not {"build", "stop", "rm", "run"} & verbs, calls
            elif outcome == "skipped":
                assert res.returncode == 0, case
                assert "nothing deployed" in out and f"{running} keeps serving" in out, case
                assert not {"build", "stop", "rm", "run"} & verbs, calls
                assert _git(host, "rev-parse", "HEAD") == tagged, case
            else:
                assert res.returncode == 0, case
                assert {"build", "run"} <= verbs, calls

        # A commit origin does not have fails before anything is built or replaced.
        missing = "0" * 40
        res, calls = _run(tmp, host, missing, "0.7.0-beta")
        assert res.returncode != 0, res.stdout + res.stderr
        assert not {"build", "stop", "rm", "run"} & set(_docker_verbs(calls)), calls

        # Malformed arguments are rejected before git or docker run.
        for sha, version in (
            ("main", "0.7.0-beta"),
            (tagged[:12], "0.7.0-beta"),
            (tagged.upper(), "0.7.0-beta"),
            (tagged, "v0.7.0-beta"),
            (tagged, "0.7.0-rc.1"),
            (tagged, "0.7.0; touch pwned"),
            (tagged, "01.7.0"),
        ):
            res, calls = _run(tmp, host, sha, version)
            assert res.returncode != 0, (sha, version, res.stdout, res.stderr)
            assert not calls, (sha, version, calls)
        for changed in ("yes", "", "false; touch pwned", "TRUE"):
            res, calls = _run(tmp, host, tagged, "0.7.0-beta", server_changed=changed)
            assert res.returncode != 0 and "is not true or false" in res.stderr, (changed, res.stderr)
            assert not calls, (changed, calls)
        assert not (host / "pwned").exists()

    print("deploy_athenaeum.sh guards: OK")


if __name__ == "__main__":
    main()
