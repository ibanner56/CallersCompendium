#!/usr/bin/env python3
"""Guard the existing-tag recovery path in the release workflow."""

import os
import re
import base64
import subprocess
import sys
import tempfile
from pathlib import Path

from _bash import bash_environ, find_bash


ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "release.yml"
CHECKS_WORKFLOW = ROOT / ".github" / "workflows" / "_checks.yml"
JOB_HEADING = re.compile(r"^  [a-z][a-z0-9_]*:\n", re.MULTILINE)


def _section(text: str, start: str, end: str) -> str:
    start_index = text.index(start)
    end_index = text.index(end, start_index)
    return text[start_index:end_index]


def _job_section(text: str, job: str) -> str:
    match = re.search(rf"^  {re.escape(job)}:\n", text, re.MULTILINE)
    if match is None:
        raise AssertionError(f"missing {job} job")
    next_job = JOB_HEADING.search(text, match.end())
    return text[match.start() : next_job.start() if next_job else len(text)]


def _publish_script(text: str) -> str:
    publish_step = _section(
        text,
        "      - name: Create or update the DRAFT release\n",
        "  # Close the supply-chain loop (#300):",
    )
    run_marker = "        run: |\n"
    _, body = publish_step.split(run_marker, 1)
    lines: list[str] = []
    for line in body.splitlines():
        if line and not line.startswith("          "):
            break
        lines.append(line[10:] if line else "")
    return "\n".join(lines) + "\n"


def _step_script(job: str, step_name: str) -> str:
    """Return the dedented `run:` body of the named step within a job section."""
    marker = f"      - name: {step_name}\n"
    start = job.index(marker) + len(marker)
    following = re.search(r"^      (?:- |# )", job[start:], re.MULTILINE)
    end = start + following.start() if following else len(job)
    step = job[start:end]
    if "        run: |\n" not in step:
        return step.split("        run: ", 1)[1]
    _, body = step.split("        run: |\n", 1)
    lines = []
    for line in body.splitlines():
        if line.strip() and not line.startswith(" " * 10):
            break  # past the block: a job's last step runs into the next job's comments
        lines.append(line[10:] if line else "")
    return "\n".join(lines) + "\n"


def _step_index(job: str, step_name: str) -> int:
    return job.index(f"      - name: {step_name}\n")


def _concurrency_group(text: str, event: str, ref: str, ref_type: str, tag: str) -> str:
    """Evaluate the workflow's concurrency-group expression for one trigger.

    Supports only the `&&` / `||` / `==` / `!=` / `format('<p>{0}', x)` subset the
    expression uses; anything else fails the sanity regex instead of being
    silently mis-evaluated. This is a local re-implementation, not GitHub's
    evaluator.
    """
    match = re.search(r"^  group: release-\$\{\{ (.+) \}\}$", text, re.MULTILINE)
    assert match is not None, "missing release concurrency group"
    expression = re.sub(
        r"format\('([^'{]*)\{0\}', ([a-z_.]+)\)", r"('\1' + \2)", match.group(1)
    )
    contexts = {
        "github.event_name": event,
        "github.ref_type": ref_type,
        "github.ref_name": ref.rsplit("/", 1)[-1],
        "github.ref": ref,
        "inputs.release_tag": tag,
    }
    for name in sorted(contexts, key=len, reverse=True):
        expression = expression.replace(name, repr(contexts[name]))
    expression = expression.replace("&&", " and ").replace("||", " or ")
    leftover = re.sub(r"'[^']*'", "", expression)
    assert re.fullmatch(r"[\s+=!()]*(?:(?:and|or)[\s+=!()]*)*", leftover), expression
    return "release-" + str(eval(expression, {"__builtins__": {}}))  # noqa: S307


def _run_guard_script(
    script: str, is_draft: str, curl_ok: bool, edit_ok: bool = True
) -> tuple[subprocess.CompletedProcess[str], list[str]]:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        fake_bin = root / "bin"
        fake_bin.mkdir()
        calls = root / "calls"
        (fake_bin / "gh").write_text(
            '#!/usr/bin/env bash\n'
            'printf "gh %s\\n" "$*" >> "$CALLS"\n'
            'case "$2" in\n'
            '  view) [ "$IS_DRAFT" != "error" ] || exit 1\n'
            '    state="$IS_DRAFT"\n'
            '    if [ "$state" = "stale" ]; then\n'
            '      state=true; [ "$(grep -c "^gh release view" "$CALLS")" -lt 3 ] || state=false\n'
            '    fi\n'
            '    printf "%s\\n" "$state" ;;\n'
            '  edit) [ "$EDIT_OK" = "1" ] ;;\n'
            '  *) exit 2 ;;\n'
            'esac\n',
            encoding="utf-8",
        )
        (fake_bin / "curl").write_text(
            '#!/usr/bin/env bash\n'
            'printf "curl token=%s %s\\n" "${GH_TOKEN:-unset}" "$*" >> "$CALLS"\n'
            '[ "$CURL_OK" = "1" ]\n',
            encoding="utf-8",
        )
        (fake_bin / "sleep").write_text("#!/usr/bin/env bash\n", encoding="utf-8")
        for name in ("gh", "curl", "sleep"):
            (fake_bin / name).chmod(0o755)
        environment = bash_environ(stub_dir=fake_bin)
        environment.update(
            {
                "CALLS": str(calls),
                "IS_DRAFT": is_draft,
                "CURL_OK": "1" if curl_ok else "0",
                "EDIT_OK": "1" if edit_ok else "0",
                "GH_TOKEN": "secret-token",
                "CHANNELS": "stable beta",
                "TAG": "v0.1.0",
                "GITHUB_REPOSITORY": "ibanner56/CallersCompendium",
            }
        )
        result = subprocess.run(
            [find_bash(), "-c", script],
            cwd=root,
            env=environment,
            capture_output=True,
            text=True,
            check=False,
        )
        recorded = calls.read_text(encoding="utf-8").splitlines() if calls.exists() else []
        return result, recorded


def _assert_verifier_rejects_tampered_manifest() -> None:
    """Run the real pre-publish verifier on a valid, then tampered, manifest."""
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

    key = Ed25519PrivateKey.generate()
    raw_public = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    script = ROOT / "tools" / "release" / "check_pages_signature_files.py"
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        key_source = root / "key.dart"
        key_source.write_text(
            "const List<String> kUpdateManifestPublicKeys = [\n  '"
            + base64.b64encode(raw_public).decode()
            + "',\n];\n",
            encoding="utf-8",
        )
        manifest = root / "manifest" / "stable.json"
        manifest.parent.mkdir()
        manifest.write_bytes(b'{"version":"1.0.0"}')
        (manifest.parent / "stable.json.sig").write_text(
            base64.b64encode(key.sign(manifest.read_bytes())).decode(),
            encoding="utf-8",
        )
        args = [sys.executable, str(script), str(manifest.parent), "--key-source", str(key_source)]
        ok = subprocess.run(args, capture_output=True, text=True, check=False)
        assert ok.returncode == 0, (ok.stdout, ok.stderr)
        manifest.write_bytes(b'{"version":"9.9.9"}')
        bad = subprocess.run(args, capture_output=True, text=True, check=False)
        assert bad.returncode == 1, (bad.stdout, bad.stderr)


def _run_publish_script(
    script: str, release_state: str
) -> tuple[subprocess.CompletedProcess[str], list[str], list[str]]:
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        fake_bin = root / "bin"
        fake_bin.mkdir()
        calls_path = root / "calls"
        actions_path = root / "actions"
        fake_gh = fake_bin / "gh"
        fake_gh.write_text(
            """#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GH_CALLS"
if [ "$1" != "release" ]; then
  exit 2
fi
case "$2" in
  view)
    if [ "$RELEASE_STATE" = "missing" ]; then
      exit 1
    fi
    if [ "$RELEASE_STATE" = "draft" ]; then
      printf 'true\n'
    else
      printf 'false\n'
    fi
    ;;
  upload)
    printf 'upload\n' >> "$GH_ACTIONS"
    ;;
  create)
    printf 'create\n' >> "$GH_ACTIONS"
    ;;
  *)
    exit 2
    ;;
esac
""",
            encoding="utf-8",
        )
        fake_gh.chmod(0o755)

        environment = bash_environ(stub_dir=fake_bin)
        environment.update(
            {
                "GH_CALLS": str(calls_path),
                "GH_ACTIONS": str(actions_path),
                "RELEASE_STATE": release_state,
                "TAG": "v0.1.0",
                "VERSION": "0.1.0",
                "CHANNELS": "stable beta",
                "PRERELEASE": "true",
                "CODENAME": "v0.1.0",
                "GITHUB_REPOSITORY": "ibanner56/CallersCompendium",
            }
        )
        result = subprocess.run(
            [find_bash(), "-c", script],
            cwd=root,
            env=environment,
            capture_output=True,
            text=True,
            check=False,
        )
        calls = (
            calls_path.read_text(encoding="utf-8").splitlines()
            if calls_path.exists()
            else []
        )
        actions = (
            actions_path.read_text(encoding="utf-8").splitlines()
            if actions_path.exists()
            else []
        )
        return result, calls, actions


def _stub_tool(root: Path, rel: str, label: str) -> None:
    """A stand-in for a repository tool that records how it was called."""
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    if rel.endswith(".py"):
        path.write_text(
            "import os, sys\n"
            "with open(os.environ['TOOL_CALLS'], 'a') as log:\n"
            f"    log.write({label!r} + ' ' + ' '.join(sys.argv[1:]) + '\\n')\n",
            encoding="utf-8",
        )
    else:
        path.write_text(
            f'#!/usr/bin/env bash\nprintf "%s %s\\n" {label!r} "$*" >> "$TOOL_CALLS"\n',
            encoding="utf-8",
        )


def _git_in(root: Path, *args: str) -> str:
    return subprocess.run(
        ["git", *args], cwd=root, capture_output=True, text=True, check=True
    ).stdout.strip()


def _run_step_with_stubs(script: str, tools: dict[str, str], env: dict[str, str]) -> list[str]:
    """Run a step body in a one-commit repository whose tools are recording stubs."""
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        work = root / "work"
        work.mkdir()
        _git_in(work, "init", "--quiet")
        for rel, label in tools.items():
            _stub_tool(work, rel, label)
        _git_in(work, "add", "-A")
        _git_in(work, "-c", "user.email=t@e", "-c", "user.name=t", "commit", "--quiet", "-m", "seed")
        calls = root / "calls"
        calls.touch()
        stubs = root / "bin"
        stubs.mkdir()
        (stubs / "gh").write_text("#!/usr/bin/env bash\nexit 1\n", encoding="utf-8")
        (stubs / "gh").chmod(0o755)
        run_env = bash_environ(stub_dir=stubs)
        run_env.update(env, TOOL_CALLS=str(calls), RUNNER_TEMP=str(root))
        result = subprocess.run(
            [find_bash(), "-c", script], cwd=work, env=run_env, capture_output=True, text=True, check=False
        )
        assert result.returncode == 0, (result.stdout, result.stderr)
        return calls.read_text(encoding="utf-8").splitlines()


def _assert_notes_get_superseded_sections(text: str) -> None:
    """Both notes calls pass meta's notes_also on, and pass nothing when it is empty."""
    meta = _job_section(text, "meta")
    publish_draft = _job_section(text, "publish_draft")
    assert "notes_also: ${{ steps.resolve.outputs.notes_also }}" in meta
    for job, step, source in (
        (meta, "Require current CHANGELOG release notes", "steps.resolve.outputs.notes_also"),
        (publish_draft, "Generate release notes from CHANGELOG", "needs.meta.outputs.notes_also"),
    ):
        assert f"NOTES_ALSO: ${{{{ {source} }}}}" in job, step
        script = _step_script(job, step)
        tools = {
            "tools/release/gen_release_notes.py": "notes",
            "tools/release/compile_changelog_fragments.py": "compile",
            "tools/ci/check_changelog_promoted.py": "promoted",
        }
        env = {"VERSION": "1.1.1", "TAG": "v1.1.1", "CHANNEL": "stable", "GITHUB_REPOSITORY": "o/r"}
        calls = _run_step_with_stubs(script, tools, {**env, "NOTES_ALSO": "1.1.0 1.0.9"})
        notes = [call for call in calls if call.startswith("notes ")]
        assert len(notes) == 1 and "--also-version 1.1.0 --also-version 1.0.9" in notes[0], (step, calls)
        calls = _run_step_with_stubs(script, tools, {**env, "NOTES_ALSO": ""})
        notes = [call for call in calls if call.startswith("notes ")]
        assert len(notes) == 1 and "--also-version" not in notes[0], (step, calls)


def _assert_pages_publishes_with_workflow_publisher(text: str) -> None:
    """The pages job runs the publisher of the workflow's commit, not the tag's."""
    pages_job = _job_section(text, "pages")
    assert "WORKFLOW_SHA: ${{ github.workflow_sha }}" in pages_job
    script = _step_script(pages_job, "Publish signed manifests to gh-pages")
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        origin = root / "origin"
        origin.mkdir()
        _git_in(origin, "init", "--quiet")
        commit = ["-c", "user.email=t@e", "-c", "user.name=t", "commit", "--quiet", "-m"]
        _stub_tool(origin, "tools/release/publish_pages_manifest.sh", "tag-publisher")
        _git_in(origin, "add", "-A")
        _git_in(origin, *commit, "the tag's tree")
        tag_tree = _git_in(origin, "rev-parse", "HEAD")
        _stub_tool(origin, "tools/release/publish_pages_manifest.sh", "workflow-publisher")
        _git_in(origin, "add", "-A")
        _git_in(origin, *commit, "the workflow's commit")
        workflow = _git_in(origin, "rev-parse", "HEAD")
        work = root / "work"
        subprocess.run(["git", "clone", "--quiet", str(origin), str(work)], check=True)
        _git_in(work, "checkout", "--quiet", "--detach", tag_tree)
        calls = root / "calls"
        calls.touch()
        env = bash_environ()
        env.update(
            CHANNELS="stable beta", TAG="v1.0.0", WORKFLOW_SHA=workflow,
            TOOL_CALLS=str(calls), RUNNER_TEMP=str(root),
        )
        result = subprocess.run(
            [find_bash(), "-c", script], cwd=work, env=env, capture_output=True, text=True, check=False
        )
        assert result.returncode == 0, (result.stdout, result.stderr)
        lines = calls.read_text(encoding="utf-8").splitlines()
        assert [line.split()[0] for line in lines] == ["workflow-publisher"] * 2, lines
        assert "--channel stable" in lines[0] and "--channel beta" in lines[1], lines


def main() -> None:
    text = WORKFLOW.read_text(encoding="utf-8")
    _assert_notes_get_superseded_sections(text)
    _assert_pages_publishes_with_workflow_publisher(text)

    assert "release_tag:" in text, "workflow_dispatch must accept a recovery tag"
    assert "is_release: ${{ steps.resolve.outputs.is_release }}" in text
    assert "recovery: ${{ steps.resolve.outputs.recovery }}" in text
    assert "release_ref: ${{ steps.resolve.outputs.release_ref }}" in text
    assert "source_sha: ${{ steps.resolve.outputs.source_sha }}" in text
    assert "codename: ${{ steps.resolve.outputs.codename }}" in text
    assert "resolve_release_codename.py --tag-message" in text
    assert 'tag_object_type="$(git cat-file -t "$release_ref")"' in text
    assert "codename_required=false" in text
    assert "codename_required=true" in text
    assert '--title "$CODENAME"' in text
    # A recovery is dispatched from main or from the tag's own release line;
    # test_release_meta_lines.py runs the step to prove which refs pass.
    resolve = _step_script(_job_section(text, "meta"), "Resolve version/channel and reconcile with pubspec")
    assert 'line_args+=(--dispatch-ref "$GITHUB_REF")' in resolve
    assert resolve.index('release_lines.py check "${line_args[@]}"') < resolve.index(
        'git checkout --detach "$source_sha"'
    ), "release-line checks run from the workflow's commit, before the tagged checkout"

    metadata_step = _section(
        text,
        "      - name: Generate SHA256SUMS + channel manifests",
        "      # The manifest signature is a publication gate.",
    )
    assert "          RELEASE_CODENAME: ${{ needs.meta.outputs.codename }}" in metadata_step
    assert "metadata_args=(" in metadata_step
    assert "gen_release_metadata.py --help" in metadata_step
    assert 'metadata_args+=(--codename "$RELEASE_CODENAME")' in metadata_step
    assert 'gen_release_metadata.py "${metadata_args[@]}"' in metadata_step
    assert '--codename "$RELEASE_CODENAME"' in metadata_step
    assert '--codename "${{ needs.meta.outputs.codename }}"' not in metadata_step
    # End-of-life announcements: guarded like --codename so a recovery run of
    # a tag that predates the option still generates its manifests, and fed
    # from the checked-in file that test_gen_release_metadata.py validates.
    assert 'grep -Fq -- "--retirements" <<<"$metadata_help"' in metadata_step
    assert (
        "metadata_args+=(--retirements tools/release/retirements.json)"
        in metadata_step
    )

    codename_define = (
        '--dart-define=CALLERS_COMPENDIUM_RELEASE_CODENAME="$CODENAME"'
    )
    assert text.count(codename_define) == 6

    build_job = _job_section(text, "build")
    # macOS runners' /bin/bash is 3.2, where "${arr[@]}" of an empty array is
    # an unbound variable under `set -u`: an input-free dry run (no codename)
    # stopped the iOS build there (pre-release audit finding H-03). A step that
    # sets -u must expand the array in the form that is safe on bash 3.2.
    bare_expansion = '"${codename_define[@]}"'
    safe_expansion = '${codename_define[@]+"${codename_define[@]}"}'
    # `set -u`, `set -Eeuo pipefail`, `set -e -u`, `set -o nounset`, ...
    nounset = re.compile(r"^\s*set\b[^\n#]*?(?:\s-[A-Za-z]*u|-o\s+nounset)", re.MULTILINE)
    # A `shell:` that turns nounset on, at the workflow's or the build job's
    # `defaults.run`, or on the step itself.
    shell_nounset = re.compile(
        r"^\s+shell:[^\n]*(?:\s-[A-Za-z]*u|-o\s+nounset)", re.MULTILINE
    )
    workflow_defaults = text[: text.index("\njobs:\n")]
    job_defaults = build_job[: build_job.index("\n    steps:\n")]
    inherited_nounset = bool(
        shell_nounset.search(workflow_defaults) or shell_nounset.search(job_defaults)
    )
    nounset_steps = []
    for step_name in re.findall(r"^      - name: (.+)$", build_job, re.MULTILINE):
        try:
            script = _step_script(build_job, step_name)
        except IndexError:  # a `uses:` step, with no run: body
            continue
        if "codename_define" not in script:
            continue
        marker = f"      - name: {step_name}\n"
        step_keys = build_job[build_job.index(marker) :].split("        run: |\n", 1)[0]
        if inherited_nounset or shell_nounset.search(step_keys) or nounset.search(script):
            nounset_steps.append(step_name)
            assert bare_expansion not in script.replace(safe_expansion, ""), (
                f"{step_name!r} runs under set -u and expands codename_define "
                "bare, which bash 3.2 rejects when the array is empty"
            )
            assert safe_expansion in script, step_name
    assert "Build signed iOS .ipa (App Store archive)" in nounset_steps, nounset_steps
    # The same rule for every array a step starts empty. The steps that run on
    # Ubuntu's newer bash are held to it too: this file runs some of them with
    # the local bash, which is 3.2 on a Mac.
    guarded_arrays = set()
    for step in re.split(r"^      - ", text, flags=re.MULTILINE)[1:]:
        if not (inherited_nounset or shell_nounset.search(step) or nounset.search(step)):
            continue
        for array in re.findall(
            r"^\s*(?:(?:declare|local)\s+(?:-\w+\s+)*)?(\w+)=\(\s*\)", step, re.MULTILINE
        ):
            safe = f'${{{array}[@]+"${{{array}[@]}}"}}'
            # Any other expansion: "${a[@]}", ${a[*]}, "${a[@]:0}". ${#a[@]} is safe.
            assert not re.search(rf"\$\{{{array}\[[@*]\]", step.replace(safe, "")), (
                f"{step.splitlines()[0]!r} runs under set -u, starts {array} empty "
                f"and expands it other than as {safe}, which bash 3.2 may reject "
                "when it stays empty"
            )
            guarded_arrays.add(array)
    # The loop must have seen the arrays it is here for.
    assert guarded_arrays >= {"also", "codename_define", "existing_keychains", "pre_flag"}, (
        guarded_arrays
    )
    assert "      CODENAME: ${{ needs.meta.outputs.codename }}" in build_job
    # Only the Google Play bundle tells the installed app it came from a store
    # (install_kind.dart); the sideload APK shares the manifest channel, so it
    # must keep updating itself.
    play_define = "--dart-define=CALLERS_COMPENDIUM_PLAY_BUILD=true"
    assert text.count(play_define) == 1, "exactly one build may set PLAY_BUILD"
    assert play_define in _step_script(
        build_job, "Build Android App Bundle (signed .aab)"
    ), "the Play .aab build must set PLAY_BUILD"
    # The whole build matrix waits on the release-signing approval gate.
    assert "\n    environment: release-signing\n" in build_job, (
        "the build matrix must declare environment: release-signing"
    )

    # Every source checkout must pin the resolved commit, not the mutable tag
    # ref, so a tag moved mid-run cannot make assurance validate one commit while
    # build/publish ship another. release_ref is retained only where the tag NAME
    # is required (e.g. the recovery provenance predicate), never as a checkout.
    # Match the checkout step's own indentation so the checks job's
    # `checkout_ref:` pass-through (which also ends in "ref:") is not counted.
    assert text.count("\n          ref: ${{ needs.meta.outputs.source_sha }}") == 4, (
        "build (every platform, Windows included), publish, server deploy, and "
        "Pages jobs must all check out the resolved source SHA"
    )
    assert text.count("\n          ref: ${{ needs.meta.outputs.release_ref }}") == 0, (
        "no job may check out the mutable release_ref; the tag name is passed via "
        "meta outputs where needed, not as a checkout ref"
    )

    # The reusable assurance checks must run against the SAME resolved commit as
    # the build/publish jobs, not the dispatch ref. On a recovery dispatch (which
    # must be launched from main) a ref-less reusable checkout validated main
    # while the build packaged the tagged commit. The checks job therefore has to
    # depend on meta and pass the resolved commit down into _checks.yml.
    checks_job = _job_section(text, "checks")
    assert "uses: ./.github/workflows/_checks.yml" in checks_job, (
        "the release checks job must delegate to the reusable checks workflow"
    )
    assert re.search(r"^    needs:\s*(meta\b|\[[^\]]*\bmeta\b[^\]]*\])", checks_job, re.MULTILINE), (
        "the checks job must depend on meta so the resolved commit is available"
    )
    assert "checkout_ref: ${{ needs.meta.outputs.source_sha }}" in checks_job, (
        "the checks job must pin the reusable checks to the resolved release commit"
    )

    # And _checks.yml must actually honour that input in every job's checkout,
    # while defaulting to the triggering ref so the PR gate (ci.yml passes no
    # checkout_ref) is unaffected.
    checks_text = CHECKS_WORKFLOW.read_text(encoding="utf-8")
    assert re.search(
        r"^      checkout_ref:\n(?:.*\n)*?        default:\s*''\n",
        checks_text,
        re.MULTILINE,
    ), "_checks.yml must declare a checkout_ref input defaulting to the triggering ref"
    checkouts = checks_text.count("uses: actions/checkout@")
    assert checkouts >= 5, "expected the validate, core, rubric, app and server jobs"
    assert checks_text.count("ref: ${{ inputs.checkout_ref }}") == checkouts, (
        "every _checks.yml checkout must check out the passed-in ref, so a "
        "job added later cannot validate the dispatch ref instead"
    )
    assert text.count("needs.meta.outputs.is_release == 'true'") == 5, (
        "draft, mobile, server deploy, provenance verification, and Pages must "
        "share the release guard"
    )

    ios_gate = _section(
        text,
        "      - name: Determine iOS signing availability",
        "      - name: Set up JDK 21 (Temurin)",
    )
    assert 'if [ "$RECOVERY" = "true" ]; then' in ios_gate
    assert "signing=skipped-recovery" in ios_gate

    ios_build = _section(
        text,
        "      - name: Build signed iOS .ipa (App Store archive)",
        "      - name: Clean up iOS signing material",
    )
    assert "Upload iOS build to TestFlight" not in ios_build
    assert "ios-testflight-status" in ios_build

    publish_draft = _job_section(text, "publish_draft")
    assert "runs-on: ubuntu-latest" in publish_draft
    assert "environment: release-signing" not in publish_draft
    assert "      - name: Create or update the DRAFT release" in publish_draft
    assert 'TARGET_SHA: ${{ needs.meta.outputs.source_sha }}' not in publish_draft
    assert '--target "$TARGET_SHA"' not in publish_draft

    publish_script = _publish_script(text)
    published_result, published_calls, published_actions = _run_publish_script(
        publish_script, "published"
    )
    published_output = published_result.stdout + published_result.stderr
    assert published_result.returncode != 0, published_output
    assert (
        "::error::Release v0.1.0 is already published; refusing to overwrite assets."
        in published_output
    ), published_output
    assert not any(call.startswith("release upload ") for call in published_calls), (
        published_calls,
        published_actions,
    )
    assert 'gh release view "$TAG" --json isDraft --jq \'.isDraft\'' in publish_draft
    assert 'if [ "$is_draft" != "true" ]; then' in publish_draft

    draft_result, draft_calls, draft_actions = _run_publish_script(
        publish_script, "draft"
    )
    assert draft_result.returncode == 0, (
        draft_result.stdout,
        draft_result.stderr,
    )
    assert any(
        call.startswith("release view v0.1.0 --json isDraft --jq .isDraft")
        for call in draft_calls
    ), draft_calls
    assert any(
        call.startswith("release upload ") and "--clobber" in call
        for call in draft_calls
    ), draft_calls
    assert "upload" in draft_actions, draft_actions

    missing_result, missing_calls, missing_actions = _run_publish_script(
        publish_script, "missing"
    )
    assert missing_result.returncode == 0, (
        missing_result.stdout,
        missing_result.stderr,
    )
    assert any(
        call.startswith("release create ") and "--draft" in call
        for call in missing_calls
    ), missing_calls
    assert "create" in missing_actions, missing_actions

    publish_mobile = _job_section(text, "publish_mobile")
    assert "runs-on: macos-latest" in publish_mobile
    assert "environment: release-publication" in publish_mobile
    needs_match = re.search(r"^\s*needs:\s*\[([^\]]+)\]\s*$", publish_mobile, re.MULTILINE)
    assert needs_match is not None and {"meta", "verify"}.issubset(
        {item.strip() for item in needs_match.group(1).split(",")}
    )
    assert "needs.meta.outputs.recovery != 'true'" in publish_mobile
    assert "name: ios-testflight-status" in publish_mobile
    assert "      - name: Upload iOS build to TestFlight" in publish_mobile
    assert "EVENT_NAME: ${{ github.event_name }}" in publish_mobile
    assert '[[ "$REF" == refs/tags/v* ]]' in publish_mobile

    # Google Play upload: same real-tag guard and approval gate as TestFlight,
    # SHA-pinned action, safe defaults, and independent of the iOS step's result.
    assert "      - name: Determine Google Play upload availability" in publish_mobile
    assert "secrets.PLAY_SERVICE_ACCOUNT_JSON" in publish_mobile
    play_gate = _section(
        publish_mobile,
        "      - name: Determine Google Play upload availability",
        "      - name: Download signed iOS .ipa",
    )
    assert '[ "$EVENT_NAME" = "push" ] && [[ "$REF" == refs/tags/v* ]]' in play_gate
    assert "exit 1" not in play_gate  # a Play misconfiguration must not skip iOS
    play_upload = publish_mobile.split(
        "      - name: Upload Android .aab to Google Play", 1
    )[1]
    assert re.search(
        r"uses: r0adkll/upload-google-play@[0-9a-f]{40} # v\d+\.\d+\.\d+", play_upload
    )
    assert "if: ${{ !cancelled() && steps.play.outputs.upload == 'true' }}" in play_upload
    assert "packageName: org.callerscompendium.compendiumApp" in play_upload
    assert "tracks: ${{ vars.PLAY_TRACK || 'internal' }}" in play_upload
    assert "status: ${{ vars.PLAY_RELEASE_STATUS || 'draft' }}" in play_upload
    assert "name: android-aab" in publish_mobile

    provenance = _section(
        text,
        "      # A recovery run's workflow comes from main or the tag's line",
        "      # Attest the SBOM",
    )
    assert "      - name: Check out recovery provenance helper" in provenance
    assert "path: workflow-tools" in provenance
    assert "ref: ${{ github.sha }}" in provenance
    assert "python3 workflow-tools/tools/release/gen_recovery_provenance.py" in provenance
    assert "REPOSITORY_ID: ${{ github.repository_id }}" in provenance
    assert "REPOSITORY_OWNER_ID: ${{ github.repository_owner_id }}" in provenance
    assert "RUNNER_ENVIRONMENT: ${{ runner.environment }}" in provenance
    assert '--repository-id "$REPOSITORY_ID"' in provenance
    assert '--repository-owner-id "$REPOSITORY_OWNER_ID"' in provenance
    assert '--runner-environment "$RUNNER_ENVIRONMENT"' in provenance
    assert provenance.count("actions/attest-build-provenance@") == 2
    assert "needs.meta.outputs.recovery != 'true'" in provenance
    assert "needs.meta.outputs.recovery == 'true'" in provenance
    assert "predicate-path: recovery-provenance.json" in provenance

    # Issue 07: every run targeting one tag shares a concurrency group, whether
    # it began as a tag push or a main-dispatched recovery.
    tag_push = _concurrency_group(text, "push", "refs/tags/v0.1.0", "tag", "")
    recovery = _concurrency_group(
        text, "workflow_dispatch", "refs/heads/main", "branch", "v0.1.0"
    )
    line_recovery = _concurrency_group(
        text, "workflow_dispatch", "refs/heads/release/0.1", "branch", "v0.1.0"
    )
    assert line_recovery == tag_push, (line_recovery, tag_push)
    dry_run = _concurrency_group(text, "workflow_dispatch", "refs/heads/main", "branch", "")
    branch_like_tag = _concurrency_group(
        text, "workflow_dispatch", "refs/heads/v0.1.0", "branch", ""
    )
    other_tag = _concurrency_group(text, "push", "refs/tags/v0.2.0", "tag", "")
    assert tag_push == recovery, (tag_push, recovery)
    assert len({tag_push, dry_run, branch_like_tag, other_tag}) == 4, (
        tag_push,
        dry_run,
        branch_like_tag,
        other_tag,
    )
    assert "  cancel-in-progress: false" in text

    # The Athenaeum server deploys after provenance verification and before any
    # client can reach the release: the mobile uploads and the update manifest
    # both wait on it, so a failed deploy stops the run before either starts.
    deploy_server = _job_section(text, "deploy_server")
    assert "    environment: release-server\n" in deploy_server, (
        "the server deploy must sit behind its own approval environment"
    )
    deploy_needs = re.search(r"^    needs:\s*\[([^\]]+)\]\s*$", deploy_server, re.MULTILINE)
    assert deploy_needs is not None and {"meta", "verify"}.issubset(
        {item.strip() for item in deploy_needs.group(1).split(",")}
    ), "deploy_server must wait for provenance verification"
    assert "needs.meta.outputs.recovery" not in deploy_server, (
        "a recovery run must still deploy: the manifest waits on this job"
    )
    assert "continue-on-error" not in deploy_server, "a failed deploy must fail the run"
    assert "permissions:\n      contents: read\n" in deploy_server
    assert "persist-credentials: false" in deploy_server
    assert "StrictHostKeyChecking=yes" in deploy_server, "the host key must be pinned"
    assert 'bash -s -- "$SOURCE_SHA" "$VERSION" "$SERVER_CHANGED"' in deploy_server
    assert "SOURCE_SHA: ${{ needs.meta.outputs.source_sha }}" in deploy_server
    assert "VERSION: ${{ needs.meta.outputs.version }}" in deploy_server
    assert "SERVER_CHANGED: ${{ needs.meta.outputs.server_changed }}" in deploy_server
    assert "server_changed: ${{ steps.resolve.outputs.server_changed }}" in text
    assert "< tools/release/deploy_athenaeum.sh" in deploy_server
    assert deploy_server.index("refusing to deploy") < deploy_server.index("\n          ssh "), (
        "the SHA, version and server flag must be validated before ssh joins them into a command"
    )
    assert '[[ ! "$SERVER_CHANGED" =~ ^(true|false)$ ]]' in deploy_server
    for name in (
        "secrets.ATHENAEUM_DEPLOY_SSH_KEY",
        "secrets.ATHENAEUM_DEPLOY_KNOWN_HOSTS",
        "vars.ATHENAEUM_DEPLOY_HOST",
        "vars.ATHENAEUM_DEPLOY_USER",
    ):
        assert name in deploy_server, name
    for downstream in ("publish_mobile", "pages"):
        needs = re.search(
            r"^    needs:\s*\[([^\]]+)\]\s*$", _job_section(text, downstream), re.MULTILINE
        )
        assert needs is not None and "deploy_server" in {
            item.strip() for item in needs.group(1).split(",")
        }, f"{downstream} must wait for the server deploy"

    # Issues 04/05/06: one approval publishes the draft and then advances the
    # channel, only after verification. Ordering against publish_mobile is deliberately NOT asserted.
    pages_job = _job_section(text, "pages")
    pages_needs = re.search(r"^    needs:\s*\[([^\]]+)\]\s*$", pages_job, re.MULTILINE)
    assert pages_needs is not None and {"meta", "publish_draft", "verify"}.issubset(
        {item.strip() for item in pages_needs.group(1).split(",")}
    ), "pages must wait for provenance verification"
    assert "    environment: release-manifest\n" in pages_job, (
        "pages publishes the release, so it must sit behind its approval"
    )
    draft_step = "Publish the draft release"
    public_step = "Require a public release with downloadable manifests"
    install_step = "Install Ed25519 verification dependency"
    verify_step = "Verify manifest signatures before publishing"
    publish_step = "Publish signed manifests to gh-pages"
    assert (
        _step_index(pages_job, install_step)
        < _step_index(pages_job, verify_step)
        < _step_index(pages_job, draft_step)
        < _step_index(pages_job, public_step)
        < _step_index(pages_job, publish_step)
    ), "pages must check signatures, publish the draft, check it is public, then move the channel"
    assert "continue-on-error" not in pages_job
    assert not re.search(r"^ {6}(?:- |  )if:", pages_job, re.MULTILINE), (
        "a step condition could publish the release after the signature check failed"
    )
    assert "    name: Publish release and update manifest\n" in pages_job, (
        "docs/dev/agents/release-gates.md tells the pipelines apart by this name"
    )
    assert text.count("--draft=false") == 1 and "--draft=false" in pages_job, (
        "only the approved pages job may publish a release"
    )
    assert (
        _step_script(pages_job, verify_step).splitlines()[0]
        == "python3 tools/release/check_pages_signature_files.py manifest"
    )
    assert "publish_pages_manifest.sh" not in pages_job[: _step_index(pages_job, publish_step)]

    publish_release = _step_script(pages_job, draft_step)
    edit_call = "gh release edit v0.1.0 --repo ibanner56/CallersCompendium --draft=false"
    result, calls = _run_guard_script(publish_release, "true", True)
    assert result.returncode == 0, (result.stdout, result.stderr)
    assert calls[-1] == edit_call and len(calls) == 2, calls
    result, _ = _run_guard_script(publish_release, "true", True, edit_ok=False)
    assert result.returncode != 0, "a refused publish must fail the job"
    # A re-run, or a release published by hand, is already public.
    result, calls = _run_guard_script(publish_release, "false", True)
    assert result.returncode == 0 and "already public" in result.stdout, (
        result.stdout,
        result.stderr,
    )
    assert edit_call not in calls, calls
    # An unreadable or unexpected state publishes nothing and is not a success.
    for state in ("error", "", "null"):
        result, calls = _run_guard_script(publish_release, state, True)
        assert result.returncode != 0 and edit_call not in calls, (state, calls)

    guard = _step_script(pages_job, public_step)
    result, calls = _run_guard_script(guard, "false", True)
    assert result.returncode == 0, (result.stdout, result.stderr)
    curls = [call for call in calls if call.startswith("curl ")]
    assert len(curls) == 2 and all("token=unset" in call for call in curls), calls
    assert any(call.endswith("/v0.1.0/stable.json") for call in curls), calls
    assert all("--retry-all-errors" in call for call in curls), (
        "a release published seconds ago can 404 briefly, which plain --retry does not retry"
    )
    result, calls = _run_guard_script(guard, "true", True)
    assert result.returncode != 0 and "still a draft" in result.stdout + result.stderr
    assert not any(call.startswith("curl ") for call in calls), calls
    # A read that lags the publish step is retried, not taken as a failure.
    result, calls = _run_guard_script(guard, "stale", True)
    assert result.returncode == 0, (result.stdout, result.stderr)
    assert sum(call.startswith("gh release view") for call in calls) == 3, calls
    result, calls = _run_guard_script(guard, "error", True)
    assert result.returncode != 0 and not any(call.startswith("curl ") for call in calls)
    result, _ = _run_guard_script(guard, "false", False)
    assert result.returncode != 0 and "not publicly downloadable" in (
        result.stdout + result.stderr
    )

    # The pre-publish verifier itself must reject a tampered manifest.
    _assert_verifier_rejects_tampered_manifest()

    print("release workflow recovery guards: OK")


if __name__ == "__main__":
    main()
