#!/usr/bin/env python3
"""Pull-request path classifier: decides which CI validation is required.

``ci.yml``'s ``classify`` job needs this to answer one question per changed-path
set: which of the expensive validation/build jobs actually have to run? Getting
it wrong in either direction is a real cost — too broad wastes runner minutes on
every PR, too narrow lets a real defect merge past its own guard. The decision
itself (``classify()`` below) is a pure function of the changed-path list, kept
separate from the git/GitHub plumbing in ``main()`` so it can be unit-tested
directly (see ``test_classify_changes.py``) rather than only exercised by a real
Actions run.

Usage (as invoked from ``.github/workflows/ci.yml``):

    classify_changes.py <base_sha> <head_sha> <before_sha>

Reads ``BASE_SHA``/``HEAD_SHA``/``BEFORE_SHA`` semantics from argv (mirroring the
pull_request event's base/head and the push event's ``before``), and the
``GITHUB_TOKEN``/``GITHUB_REPOSITORY``/``GITHUB_OUTPUT`` environment variables
set by Actions. Writes each output as ``name=value`` (lowercase bool) to
``GITHUB_OUTPUT``, matching the job's declared ``outputs:``.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
from collections.abc import Callable
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

# Paths that affect every suite regardless of which directory they sit in:
# the pinned Flutter version, the workspace pubspec (and its lockfile), the
# shared analyzer config, the reusable checks workflow itself, and the wrapper
# that every suite and every platform build runs its Dart and Flutter commands
# through (a broken copy must meet all of them on its own PR, not on main).
SHARED_RUNTIME_PATHS = {
    b".fvmrc",
    b"pubspec.yaml",
    b"pubspec.lock",
    b"analysis_options.yaml",
    b".github/workflows/_checks.yml",
    b"tools/ci/retry_transient.sh",
}

# Scripts only the platform builds run: ci.yml's and release.yml's Windows legs
# put the unzip shim on PATH before flutter-action. A broken copy has to meet a
# Windows build on its own PR, as a packaging/ change does.
BUILD_TOOL_PATHS = {
    b"tools/ci/provide_unzip.sh",
    b"tools/ci/unzip_via_7z.sh",
}

# The reporter every test step runs its `dart test` or `flutter test` through
# (it names the tests that failed). A broken copy fails every suite, so an edit
# to it reaches each of them, through the sets below, but not the platform
# builds, which do not run it.
TEST_REPORTER_PATH = b"tools/ci/failing_tests.py"

# The core suite's own coverage/guard drivers: a change here can break core
# validation without touching anything under packages/compendium_core/.
CORE_TEST_DRIVER_PATHS = {
    TEST_REPORTER_PATH,
    b"tools/ci/run_core_tests_with_coverage.py",
    b"tools/ci/check_core_coverage.py",
    b"tools/ci/check_core_flutter_free.py",
}

# The Flutter-free guard covers compendium_rubric too (ADR-008 §1.5), and the
# rubric job runs it, so an edit to it has to reach that job as well as core's.
RUBRIC_TEST_DRIVER_PATHS = {
    TEST_REPORTER_PATH,
    b"tools/ci/check_core_flutter_free.py",
}

# The server suite has no driver script of its own: only the reporter.
SERVER_TEST_DRIVER_PATHS = {
    TEST_REPORTER_PATH,
}

# What the app is built from in compendium_rubric: its library and its
# dependencies. The app depends on the package (ADR-008 §5.6), so a change here
# can change what the app does or whether it builds. The package's tests, bin/,
# tool/ and docs reach only its own suite: Rubric's compiler work changes those
# far more often than the app's view of it, and the app suite takes about 30
# minutes plus five platform builds.
RUBRIC_APP_SOURCE_PREFIXES = (b"packages/compendium_rubric/lib/",)
RUBRIC_APP_SOURCE_PATHS = {b"packages/compendium_rubric/pubspec.yaml"}

# The app suite's own coverage drivers: a broken wrapper or floor script fails the
# `Test app` job, which only runs when the app suite does, so editing them has to run
# it. They reach the suite, not the platform builds.
APP_TEST_DRIVER_PATHS = {
    TEST_REPORTER_PATH,
    b"tools/ci/run_app_tests_with_coverage.py",
    b"tools/ci/check_app_coverage.py",
}

# Generated Markdown that is actually code: docs/dev/data-classification.md is
# rendered from field_registry.dart by generate_data_classification_doc.dart,
# and packages/compendium_core/test/privacy/data_classification_doc_test.dart
# is the freshness guard that catches drift between the two. Without this,
# an all-Markdown diff limited to this one file sets validation_changed=false
# (every changed path ends in .md) and the guard that exists specifically to
# catch a hand-edit of this file never runs.
GENERATED_MARKDOWN_PATHS = {
    b"docs/dev/data-classification.md",
}

# Files that are INPUTS to an app test rather than code, so they route to the
# suite that reads them. .github/workflows/release.yml is read by
# app/test/application_name_test.dart: not Markdown, so validation already ran
# for it, but the app suite did not. It cannot break a platform build, so it
# reaches app_tests_changed without builds_changed (see classify()).
TEST_INPUT_PATHS = {
    b".github/workflows/release.yml",
}

# Markdown that is an input to a check the validate job runs itself, so it
# needs validation_changed and nothing more. THIRD_PARTY_NOTICES.md is read by
# app/test/licenses_notice_test.dart, the one guard that the fmptools notice is
# still carried in full. As Markdown it alone used to set nothing at all: that
# test never ran for the PR that trimmed the notice, and ci.yml's push filter
# ignores '**.md', so main never checked it either; it failed on the next
# unrelated PR to set app_tests_changed. It then routed to the whole app suite
# (about 30 minutes) for a 12-second test, so _checks.yml's validate job now
# runs that one test file on every run, and this path only has to reach
# validate (the maintainer's call, #2818).
VALIDATE_INPUT_PATHS = {
    b"THIRD_PARTY_NOTICES.md",
}

# Mirrors docs-bundle-check.yml's path filter exactly. That workflow is the
# only PR gate for the in-app User Guide bundle and the hosted-guide
# renderer, and it is not a required status check -- so its result has to
# reach merge-gate through this predicate for the same paths to actually
# block a merge.
DOCS_BUNDLE_PATH_PREFIXES = (
    b"docs/user/",
    b"app/assets/docs/",
    b"site/",
    b"tools/site/",
)
DOCS_BUNDLE_EXACT_PATHS = {
    b"tools/ci/sync_user_docs.py",
    b"tools/ci/test_sync_user_docs.py",
    b".github/workflows/docs-bundle-check.yml",
    # docs-bundle-gate's own job definition lives in ci.yml, not only in the
    # standalone workflow above -- an edit to that job has to re-trigger it,
    # the same way docs-bundle-check.yml self-triggers on its own YAML
    # changing. Caught by review on #1324.
    b".github/workflows/ci.yml",
}

# Mirrors changelog-structure.yml's path filter exactly, same reasoning as
# DOCS_BUNDLE_* above.
CHANGELOG_PATH_PREFIXES = (b"changelog.d/",)
CHANGELOG_EXACT_PATHS = {
    b"app/CHANGELOG.md",
    b"packages/compendium_core/CHANGELOG.md",
    b"packages/compendium_core/pubspec.yaml",
    b"packages/compendium_rubric/CHANGELOG.md",
    b"packages/compendium_rubric/pubspec.yaml",
    b"server/CHANGELOG.md",
    b"server/pubspec.yaml",
    b"tools/release/compile_changelog_fragments.py",
    b"tools/release/test_compile_changelog_fragments.py",
    b"tools/ci/check_changelog_structure.py",
    b"tools/ci/test_check_changelog_structure.py",
    b"tools/ci/check_changelog_promoted.py",
    b".github/workflows/changelog-structure.yml",
    # Same reasoning as DOCS_BUNDLE_EXACT_PATHS above: changelog-structure-gate
    # is defined in ci.yml.
    b".github/workflows/ci.yml",
}

# What the native Swift tests (app/ios/RunnerTests, app/macos/RunnerTests)
# compile against: the two Xcode trees, and the pinned Flutter version, which
# decides the Flutter.framework / FlutterMacOS.framework they link and the
# Xcode build phases the Flutter tool generates. Post-audit finding platform-7.
APPLE_NATIVE_PATH_PREFIXES = (b"app/ios/", b"app/macos/")
APPLE_NATIVE_EXACT_PATHS = {b".fvmrc"}

OUTPUT_KEYS = (
    "validation_changed",
    "core_tests_changed",
    "rubric_tests_changed",
    "app_tests_changed",
    "server_tests_changed",
    "builds_changed",
    "apple_native_changed",
    "docs_bundle_changed",
    "changelog_changed",
)


def classify(paths):
    """Computes the classify job's outputs for a set of changed paths.

    ``paths`` is an iterable of repo-relative paths as ``bytes`` (matching
    ``git diff --name-only -z`` output), with no leading slash.

    Returns a ``dict`` mapping each of ``OUTPUT_KEYS`` to a ``bool``.
    """
    paths = tuple(paths)
    validation_changed = any(
        not path.endswith(b".md")
        or path in GENERATED_MARKDOWN_PATHS
        or path in TEST_INPUT_PATHS
        or path in VALIDATE_INPUT_PATHS
        for path in paths
    )
    core_tests_changed = validation_changed and any(
        path.startswith(b"packages/compendium_core/")
        or path in SHARED_RUNTIME_PATHS
        or path in CORE_TEST_DRIVER_PATHS
        or path in GENERATED_MARKDOWN_PATHS
        for path in paths
    )
    # compendium_rubric depends on compendium_core (its taxonomy and the
    # Caller's Box adapter), so a core change has to re-run the rubric suite
    # as well as its own.
    rubric_tests_changed = validation_changed and any(
        path.startswith(b"packages/compendium_rubric/")
        or path.startswith(b"packages/compendium_core/")
        or path in SHARED_RUNTIME_PATHS
        or path in RUBRIC_TEST_DRIVER_PATHS
        for path in paths
    )
    # The app's source closure: what the app suite and the platform builds
    # both depend on. Split out from app_tests_changed so a test INPUT can run
    # the suite without also running five platform builds.
    app_source_changed = validation_changed and any(
        path.startswith(b"app/")
        or path.startswith(b"packages/compendium_core/")
        or path.startswith(RUBRIC_APP_SOURCE_PREFIXES)
        or path in RUBRIC_APP_SOURCE_PATHS
        or path in SHARED_RUNTIME_PATHS
        for path in paths
    )
    app_tests_changed = app_source_changed or (
        validation_changed
        and any(path in TEST_INPUT_PATHS or path in APP_TEST_DRIVER_PATHS for path in paths)
    )
    server_tests_changed = validation_changed and any(
        path.startswith(b"server/")
        # server/ path-depends on compendium_core (server/pubspec.yaml) and
        # every server library imports the core barrel. validate's
        # workspace-root `flutter analyze` already fails a core change that
        # breaks the server's compile; this is for the behavioural regression
        # analyze cannot see -- a wire-model default, a registry entry --
        # which used to surface only on the post-merge push (where ci.yml
        # runs every suite), attributed to whatever merged next. 117 of 300
        # recent main commits touched core without server/ or a shared path.
        or path.startswith(b"packages/compendium_core/")
        or path in SHARED_RUNTIME_PATHS
        or path in SERVER_TEST_DRIVER_PATHS
        for path in paths
    )
    # builds_changed used to be a bare alias for app_tests_changed, so a diff
    # limited to packaging/ (the Linux AppImage assets and the Windows Inno
    # Setup script -- neither under app/ nor packages/compendium_core/) never
    # ran the build matrix. Widen it independently rather than folding
    # packaging/ into app_tests_changed, since packaging changes have no
    # Flutter app code to test. It follows app_source_changed rather than
    # app_tests_changed because a test input (TEST_INPUT_PATHS) exercises the
    # suite but cannot change what a build produces.
    #
    # The `validation_changed and` guard is load-bearing, not decorative
    # (caught by review on #1322): ci.yml's `build` job requires
    # needs.checks.result == 'success', and `checks` is skipped outright when
    # validation_changed is false. Without this guard, an all-Markdown diff
    # limited to packaging/ (e.g. a hypothetical packaging/README.md) would
    # set builds_changed=true with no way for `build` to ever run, and
    # merge-gate's `require_success 'Platform builds'` would fail closed
    # forever. builds_changed must imply validation_changed, same as every
    # other *_changed output above.
    builds_changed = app_source_changed or (
        validation_changed
        and any(
            path.startswith(b"packaging/") or path in BUILD_TOOL_PATHS
            for path in paths
        )
    )
    # Runs `xcodebuild test` on ci.yml's ios and macos build legs. Those tests
    # are steps of the `build` job, so this must imply builds_changed or they
    # could never run; every path here is under app/ or in
    # SHARED_RUNTIME_PATHS, which app_source_changed already covers, and the
    # `builds_changed and` makes the implication hold by construction rather
    # than by the two path lists happening to agree. A ci.yml-only edit does
    # not set it (that would also run all five platform builds);
    # tools/ci/check_apple_native_tests.py guards the step's shape instead.
    apple_native_changed = builds_changed and any(
        path.startswith(APPLE_NATIVE_PATH_PREFIXES) or path in APPLE_NATIVE_EXACT_PATHS
        for path in paths
    )
    # These two are deliberately NOT gated on validation_changed: their whole
    # reason for existing is that a Markdown-only diff (docs/user/**.md,
    # CHANGELOG.md) can set validation_changed=false, and that is exactly the
    # case each was written to still catch.
    docs_bundle_changed = any(
        path.startswith(DOCS_BUNDLE_PATH_PREFIXES) or path in DOCS_BUNDLE_EXACT_PATHS
        for path in paths
    )
    changelog_changed = any(
        path.startswith(CHANGELOG_PATH_PREFIXES) or path in CHANGELOG_EXACT_PATHS
        for path in paths
    )
    return {
        "validation_changed": validation_changed,
        "core_tests_changed": core_tests_changed,
        "rubric_tests_changed": rubric_tests_changed,
        "app_tests_changed": app_tests_changed,
        "server_tests_changed": server_tests_changed,
        "builds_changed": builds_changed,
        "apple_native_changed": apple_native_changed,
        "docs_bundle_changed": docs_bundle_changed,
        "changelog_changed": changelog_changed,
    }


def _resolve_commit(ref: str) -> bool:
    resolved = subprocess.run(
        ["git", "rev-parse", "--verify", "--quiet", f"{ref}^{{commit}}"],
        capture_output=True,
        check=False,
    )
    return resolved.returncode == 0


def _prior_merge_gate_succeeded(sha: str) -> bool:
    token = os.environ.get("GITHUB_TOKEN")
    repository = os.environ.get("GITHUB_REPOSITORY")
    if not token or not repository:
        print(
            "::notice::Cannot confirm the previous Merge gate; "
            "checking the full pull request diff."
        )
        return False
    request = Request(
        f"https://api.github.com/repos/{repository}/commits/{sha}/check-runs"
        "?check_name=Merge%20gate",
        headers={
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {token}",
            "X-GitHub-Api-Version": "2022-11-28",
        },
    )
    try:
        with urlopen(request, timeout=10) as response:
            check_runs = json.load(response)["check_runs"]
    except (HTTPError, URLError, KeyError, json.JSONDecodeError) as error:
        print(
            "::notice::Cannot confirm the previous Merge gate "
            f"({error}); checking the full pull request diff."
        )
        return False
    return any(
        check_run.get("name") == "Merge gate"
        and check_run.get("status") == "completed"
        and check_run.get("conclusion") == "success"
        and (check_run.get("app") or {}).get("slug") == "github-actions"
        for check_run in check_runs
    )


class DiffError(Exception):
    """``git diff`` could not list a range's paths."""


def _diff_names(diff_range: str) -> tuple[bytes, ...]:
    result = subprocess.run(
        ["git", "diff", "--no-renames", "--name-only", "-z", diff_range],
        capture_output=True,
        check=False,
    )
    if result.returncode:
        raise DiffError(result.stderr.decode(errors="replace").strip())
    return tuple(path for path in result.stdout.split(b"\0") if path)


def changed_paths(
    diff: Callable[[str], tuple[bytes, ...]],
    base: str,
    head: str,
    incremental_from: str | None = None,
) -> tuple[bytes, ...]:
    """The paths to classify: those changed since [incremental_from] (the
    head of the previous green Merge gate), or the whole pull request's
    ``base...head`` without one.

    A push whose tree is unchanged since that gate, such as a merge of a base
    branch the PR already holds, changes no path, but its PR still does, and
    the new head still needs a gate of its own: so an empty incremental range
    falls back to the whole pull request rather than to nothing.
    """
    if incremental_from is not None:
        paths = diff(f"{incremental_from}..{head}")
        if paths:
            return paths
        print(
            "No changes since the previous Merge gate; classifying the whole "
            "pull request."
        )
    return diff(f"{base}...{head}")


def main(argv: list[str]) -> int:
    base, head, before = argv[1], argv[2], argv[3]

    for label, ref in (("Pull request base", base), ("Pull request head", head)):
        if not _resolve_commit(ref):
            print(f"::error::{label} SHA does not resolve.")
            return 1

    incremental_from = None
    if before and before != head:
        before_resolved = _resolve_commit(before)
        is_ancestor = subprocess.run(
            ["git", "merge-base", "--is-ancestor", before, head],
            capture_output=True,
            check=False,
        )
        if (
            before_resolved
            and is_ancestor.returncode == 0
            and _prior_merge_gate_succeeded(before)
        ):
            incremental_from = before
            print("Classifying only changes since the successful previous Merge gate.")

    try:
        paths = changed_paths(_diff_names, base, head, incremental_from)
    except DiffError as error:
        print(f"::error::Unable to determine pull request changes: {error}")
        return 1
    if not paths:
        print("::error::Pull request has no changed paths; refusing to skip validation.")
        return 1

    outputs = classify(paths)
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output_file:
        for name in OUTPUT_KEYS:
            output_file.write(f"{name}={str(outputs[name]).lower()}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
