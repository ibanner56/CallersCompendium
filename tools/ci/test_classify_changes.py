#!/usr/bin/env python3
"""Offline tests for ``classify_changes.py``'s pure decision function.

Pure-stdlib, assert-based (no pytest / no third-party deps, matching the rest of
``tools/*/test_*.py``). Run directly::

    python3 tools/ci/test_classify_changes.py

``classify()`` is a pure function of a changed-path tuple, so these tests drive
it directly with representative path sets rather than building a throwaway git
repository (contrast ``test_check_schema_migration.py``, which must exercise
real git history because its gate reads file contents at two refs).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from classify_changes import changed_paths, classify  # noqa: E402

FAILURES: list[str] = []

ALL_FALSE = {
    "validation_changed": False,
    "core_tests_changed": False,
    "rubric_tests_changed": False,
    "app_tests_changed": False,
    "server_tests_changed": False,
    "builds_changed": False,
    "apple_native_changed": False,
    "docs_bundle_changed": False,
    "changelog_changed": False,
}


def check(name: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  ok   {name}")
        return
    FAILURES.append(f"{name}{': ' + detail if detail else ''}")
    print(f"  FAIL {name}{': ' + detail if detail else ''}")


def expect(name: str, paths: tuple[bytes, ...], **expected: bool) -> None:
    outcome = classify(paths)
    wanted = dict(ALL_FALSE, **expected)
    check(name, outcome == wanted, f"paths={paths!r} -> {outcome}, want {wanted}")


def test_changed_paths_falls_back_to_the_whole_pull_request() -> None:
    ranges: list[str] = []

    def diff(changes: dict[str, tuple[bytes, ...]]):
        def run(diff_range: str) -> tuple[bytes, ...]:
            ranges.append(diff_range)
            return changes.get(diff_range, ())

        return run

    whole = {"base...head": (b"app/lib/a.dart",)}
    check(
        "an incremental range with changes is used alone",
        changed_paths(
            diff({**whole, "green..head": (b"docs/x.md",)}), "base", "head", "green"
        )
        == (b"docs/x.md",)
        and ranges == ["green..head"],
        repr(ranges),
    )
    ranges.clear()
    check(
        "an incremental range with no changes falls back to base...head",
        changed_paths(diff(whole), "base", "head", "green") == (b"app/lib/a.dart",)
        and ranges == ["green..head", "base...head"],
        repr(ranges),
    )
    ranges.clear()
    check(
        "without a previous green gate, the whole pull request is used",
        changed_paths(diff(whole), "base", "head") == (b"app/lib/a.dart",)
        and ranges == ["base...head"],
        repr(ranges),
    )


def test_ordinary_markdown_only_skips_everything() -> None:
    print("ordinary markdown-only diffs skip validation:")
    expect("single README edit", (b"README.md",))
    expect(
        "multiple unrelated markdown files",
        (b"docs/dev/README.md", b"docs/adr/003-linux-native-distribution-channel.md"),
    )


def test_generated_classification_doc_forces_core_tests() -> None:
    print("the generated data-classification doc is validation-relevant:")
    expect(
        "doc alone",
        (b"docs/dev/data-classification.md",),
        validation_changed=True,
        core_tests_changed=True,
    )
    expect(
        "doc plus an unrelated markdown file",
        (b"docs/dev/data-classification.md", b"README.md"),
        validation_changed=True,
        core_tests_changed=True,
    )
    # Only this one generated path is special-cased; every other markdown file
    # under docs/dev/ still skips validation on its own.
    expect(
        "a different docs/dev markdown file is not swept in",
        (b"docs/dev/releasing.md",),
    )


def test_non_markdown_paths_route_to_their_suites() -> None:
    print("non-markdown paths route to the suites that cover them:")
    expect(
        "app/ path",
        (b"app/lib/main.dart",),
        validation_changed=True,
        app_tests_changed=True,
        builds_changed=True,
    )
    # The Android leg of `build` is the only place the Kotlin JVM unit tests
    # run (./gradlew :app:testDebugUnitTest), so a native-only Android change
    # -- test or source -- must reach the build matrix (platform-7).
    expect(
        "native Android test alone",
        (
            b"app/android/app/src/test/kotlin/org/callerscompendium/"
            b"compendiumApp/IncomingFileStagerTest.kt",
        ),
        validation_changed=True,
        app_tests_changed=True,
        builds_changed=True,
    )
    expect(
        "native Android Gradle script alone",
        (b"app/android/app/build.gradle.kts",),
        validation_changed=True,
        app_tests_changed=True,
        builds_changed=True,
    )
    # server/ path-depends on compendium_core (server/pubspec.yaml) and every
    # server library imports the core barrel, so a core change reaches the
    # server suite. Compile breaks were already caught by validate's
    # workspace-root analyze; a *behavioural* regression in a shared wire
    # model or the privacy registry passed analyze and failed only on the
    # post-merge push to main, where ci.yml runs every suite -- attributed to
    # whatever merged next. 117 of 300 recent main commits had this shape.
    expect(
        "packages/compendium_core/ path",
        (b"packages/compendium_core/lib/src/privacy/field_registry.dart",),
        validation_changed=True,
        core_tests_changed=True,
        rubric_tests_changed=True,
        app_tests_changed=True,
        server_tests_changed=True,
        builds_changed=True,
    )
    expect(
        "server/ path",
        (b"server/lib/main.dart",),
        validation_changed=True,
        server_tests_changed=True,
    )
    expect(
        "shared runtime path (.fvmrc) reaches every suite",
        (b".fvmrc",),
        validation_changed=True,
        core_tests_changed=True,
        rubric_tests_changed=True,
        app_tests_changed=True,
        server_tests_changed=True,
        builds_changed=True,
        # The Flutter version decides the engine framework the Swift tests link.
        apple_native_changed=True,
    )
    # Every suite and every platform build runs its Dart and Flutter commands
    # through it, so a broken copy must meet all of them on its own PR.
    expect(
        "the fetch-retry wrapper alone reaches every suite and the builds",
        (b"tools/ci/retry_transient.sh",),
        validation_changed=True,
        core_tests_changed=True,
        rubric_tests_changed=True,
        app_tests_changed=True,
        server_tests_changed=True,
        builds_changed=True,
    )
    # The app depends on compendium_rubric (ADR-008 §5.6), so what the app is
    # built from there -- its library and its pubspec -- reaches the app suite
    # and the builds as well as the rubric suite.
    for path in (
        b"packages/compendium_rubric/lib/src/engine/compiler.dart",
        b"packages/compendium_rubric/lib/compendium_rubric.dart",
    ):
        expect(
            f"rubric library {path.decode()} reaches the rubric and app suites and the builds",
            (path,),
            validation_changed=True,
            rubric_tests_changed=True,
            app_tests_changed=True,
            builds_changed=True,
        )
    # The rest of the package is not compiled into the app.
    for path in (
        b"packages/compendium_rubric/test/io/verification_test.dart",
        b"packages/compendium_rubric/bin/callersbox_harness.dart",
        b"packages/compendium_rubric/tool/probe.dart",
        b"packages/compendium_rubric/analysis_options.yaml",
    ):
        expect(
            f"rubric non-library {path.decode()} reaches only the rubric suite",
            (path,),
            validation_changed=True,
            rubric_tests_changed=True,
        )
    expect(
        "the Flutter-free guard reaches the core and rubric jobs that run it",
        (b"tools/ci/check_core_flutter_free.py",),
        validation_changed=True,
        core_tests_changed=True,
        rubric_tests_changed=True,
    )
    expect(
        "core test driver path reaches only core",
        (b"tools/ci/check_core_coverage.py",),
        validation_changed=True,
        core_tests_changed=True,
    )
    for driver in (b"tools/ci/check_app_coverage.py", b"tools/ci/run_app_tests_with_coverage.py"):
        expect(
            f"app test driver {driver.decode()} reaches the app suite, not the builds",
            (driver,),
            validation_changed=True,
            app_tests_changed=True,
        )
    expect(
        "the failing-test reporter reaches every suite that runs it, not the builds",
        (b"tools/ci/failing_tests.py",),
        validation_changed=True,
        core_tests_changed=True,
        rubric_tests_changed=True,
        app_tests_changed=True,
        server_tests_changed=True,
    )
    expect(
        "unrelated non-markdown path (e.g. a tool script) still runs validation only",
        (b"tools/brand/generate_icons.py",),
        validation_changed=True,
    )


def test_test_input_paths_reach_the_suite_that_reads_them() -> None:
    print("files that are inputs to an app test route to the app suite:")
    # release.yml is read by app/test/application_name_test.dart. Not
    # Markdown, so validation already ran for it; the app suite did not.
    # expect() asserts every unnamed output is False, so this also pins
    # builds_changed=False: a test input cannot break a platform build.
    expect(
        "release.yml alone",
        (b".github/workflows/release.yml",),
        validation_changed=True,
        app_tests_changed=True,
    )


def test_validate_input_paths_reach_validate_alone() -> None:
    print("Markdown read by a check in the validate job routes to validate only:")
    # THIRD_PARTY_NOTICES.md is Markdown, so alone it used to set nothing at
    # all -- and app/test/licenses_notice_test.dart, the only guard that the
    # fmptools notice is still carried in full, never ran for the PR that
    # trimmed it. Worse, ci.yml's push path filter ignores '**.md', so the
    # trimmed notice was never checked on main either: it failed on the next
    # unrelated PR that happened to set app_tests_changed. The validate job
    # now runs that test file itself (see the next test), so the notices need
    # validation_changed and not the whole app suite.
    expect(
        "THIRD_PARTY_NOTICES.md alone",
        (b"THIRD_PARTY_NOTICES.md",),
        validation_changed=True,
    )
    expect(
        "the notices plus an unrelated markdown file",
        (b"THIRD_PARTY_NOTICES.md", b"README.md"),
        validation_changed=True,
    )


# The test file that reads each VALIDATE_INPUT_PATHS entry, relative to app/.
VALIDATE_INPUT_READERS = {
    b"THIRD_PARTY_NOTICES.md": "test/licenses_notice_test.dart",
}


def _validate_job_runs(workflow: str) -> str:
    """The `validate` job's block of _checks.yml: from its key to the next
    key at the same two-space indent."""
    lines = workflow.splitlines()
    start = lines.index("  validate:")
    end = next(
        (
            i
            for i in range(start + 1, len(lines))
            if lines[i].startswith("  ") and not lines[i].startswith("   ")
            and lines[i].strip() and not lines[i].lstrip().startswith("#")
        ),
        len(lines),
    )
    return "\n".join(line for line in lines[start:end]
                     if not line.lstrip().startswith("#"))


def test_validate_runs_the_reader_of_each_validate_input() -> None:
    print("the validate job runs the test that reads each validate input:")
    # Routing THIRD_PARTY_NOTICES.md to validate alone is only safe while
    # validate runs licenses_notice_test.dart; drop that step and a notices
    # change would again reach no test at all.
    import classify_changes

    workflow = (
        Path(__file__).resolve().parents[2] / ".github" / "workflows" / "_checks.yml"
    ).read_text(encoding="utf-8")
    block = _validate_job_runs(workflow)
    readers = set(VALIDATE_INPUT_READERS)
    if readers != classify_changes.VALIDATE_INPUT_PATHS:
        FAILURES.append(
            "VALIDATE_INPUT_READERS names "
            f"{sorted(readers)}, VALIDATE_INPUT_PATHS {sorted(classify_changes.VALIDATE_INPUT_PATHS)}"
        )
        print("  FAIL readers table out of step with VALIDATE_INPUT_PATHS")
        return
    for path, reader in VALIDATE_INPUT_READERS.items():
        command = f"flutter test {reader}"
        if _runs_unconditionally(block, reader):
            print(f"  ok   validate runs `{command}` for {path.decode()}")
        else:
            FAILURES.append(f"_checks.yml validate job does not run `{command}` in app/")
            print(f"  FAIL validate does not run `{command}`")


def _steps(block: str) -> list[dict[str, str]]:
    """Each step of a job block as a mapping of its own top-level keys to
    their one-line values. A step runs from its `- ` line to the next line
    indented no deeper than that dash, so a key written in any order -- before
    or after `run:` -- is part of it."""
    steps: list[dict[str, str]] = []
    lines = block.splitlines()
    i = 0
    while i < len(lines):
        dash = re.match(r"^(\s*)- ", lines[i])
        if dash:
            indent = len(dash.group(1))
            body = [" " * (indent + 2) + lines[i][indent + 2:]]
            i += 1
            while i < len(lines) and (
                not lines[i].strip()
                or len(lines[i]) - len(lines[i].lstrip()) > indent
            ):
                body.append(lines[i])
                i += 1
            keys: dict[str, str] = {}
            for line in body:
                key = re.match(r"^ {%d}([A-Za-z][\w-]*):\s*(.*)$" % (indent + 2), line)
                if key:
                    keys[key.group(1)] = key.group(2).strip()
            steps.append(keys)
        else:
            i += 1
    return steps


def _runs_unconditionally(block: str, reader: str) -> bool:
    """Whether some step of `block` runs `flutter test ... <reader>` in app/
    (optionally through retry_transient.sh and failing_tests.py), with no
    `if:` and no `continue-on-error:` anywhere on that step."""
    run = re.compile(
        r"^(?:bash\s+\S*tools/ci/retry_transient\.sh\s+)?"
        r"(?:python3\s+\S*tools/ci/failing_tests\.py\s+(?:--\s+)?)?"
        r"flutter test(?:\s+-\S+)*\s+" + re.escape(reader) + r"$"
    )
    return any(
        step.get("working-directory") == "app"
        and run.match(step.get("run", ""))
        and "if" not in step
        and "continue-on-error" not in step
        for step in _steps(block)
    )


def test_the_step_guard_reads_the_whole_step() -> None:
    print("the validate step guard reads every key of the step, in any order:")
    reader = "test/licenses_notice_test.dart"
    step = (
        "  validate:\n"
        "    steps:\n"
        "      - run: flutter pub get\n"
        "      - name: Guard\n"
        "        working-directory: app\n"
        "        run: bash ../tools/ci/retry_transient.sh python3"
        " ../tools/ci/failing_tests.py -- flutter test"
        " --concurrency=4 test/licenses_notice_test.dart\n"
    )
    after = "      - run: echo next\n"
    cases = {
        "the step as written": (step + after, True),
        "`if:` after run:": (step + "        if: false\n" + after, False),
        "`continue-on-error:` after run:": (
            step + "        continue-on-error: true\n" + after, False),
        "`if:` before run:": (step.replace(
            "        working-directory: app\n",
            "        if: false\n        working-directory: app\n"), False),
        "another directory": (step.replace("working-directory: app",
                                           "working-directory: server"), False),
        "the next step's `if:` does not count": (
            step + after + "        if: false\n", True),
    }
    for name, (text, want) in cases.items():
        got = _runs_unconditionally(text, reader)
        if got == want:
            print(f"  ok   {name}")
        else:
            FAILURES.append(f"step guard on {name}: got {got}, want {want}")
            print(f"  FAIL {name}: got {got}, want {want}")


def test_packaging_paths_trigger_builds_independently() -> None:
    print("packaging-only diffs still build:")
    expect(
        "linux packaging asset alone",
        (b"packaging/linux/AppRun",),
        validation_changed=True,
        builds_changed=True,
    )
    expect(
        "windows packaging script alone",
        (b"packaging/windows/CallersCompendium.iss",),
        validation_changed=True,
        builds_changed=True,
    )
    # Packaging-only changes have no app/core code in the diff, so they must
    # not falsely light up app_tests_changed -- builds_changed has to be an
    # independent predicate, not just a wider app_tests_changed.
    expect(
        "packaging alone does not imply app_tests_changed",
        (b"packaging/linux/AppRun",),
        validation_changed=True,
        builds_changed=True,
        app_tests_changed=False,
    )
    expect(
        "packaging plus an app change still builds (no interaction bug)",
        (b"packaging/linux/AppRun", b"app/lib/main.dart"),
        validation_changed=True,
        app_tests_changed=True,
        builds_changed=True,
    )
    # Caught by Copilot review on #1322: builds_changed must never be true
    # while validation_changed is false. ci.yml's `build` job requires
    # needs.checks.result == 'success', and `checks` is skipped outright when
    # validation_changed is false -- so a packaging-only .md diff (an
    # all-Markdown diff is exactly what makes validation_changed false) would
    # set builds_changed=true with no way for `build` to ever run, and
    # merge-gate's `require_success 'Platform builds'` would fail closed
    # forever. builds_changed must imply validation_changed.
    expect(
        "an all-Markdown packaging diff does not set builds_changed",
        (b"packaging/README.md",),
    )
    for script in (b"tools/ci/provide_unzip.sh", b"tools/ci/unzip_via_7z.sh"):
        expect(
            f"the Windows legs' unzip shim alone builds ({script.decode()})",
            (script,),
            validation_changed=True,
            builds_changed=True,
            app_tests_changed=False,
        )


def test_apple_native_paths_run_the_swift_tests() -> None:
    print("Apple native paths run the Swift RunnerTests, other app paths do not:")
    for path in (
        b"app/ios/Runner/IncomingFilesPlugin.swift",
        b"app/ios/RunnerTests/RunnerTests.swift",
        b"app/ios/Runner.xcodeproj/project.pbxproj",
        b"app/ios/ShareExtension/ShareViewController.swift",
        b"app/macos/Runner/MainFlutterWindow.swift",
        b"app/macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme",
    ):
        expect(
            path.decode(),
            (path,),
            validation_changed=True,
            app_tests_changed=True,
            builds_changed=True,
            apple_native_changed=True,
        )
    # Dart-only, Android-only and other-desktop changes build but must not pay
    # for two macOS xcodebuild test runs.
    for path in (
        b"app/lib/main.dart",
        b"app/android/app/src/main/kotlin/MainActivity.kt",
        b"app/windows/runner/main.cpp",
        b"packages/compendium_core/lib/src/privacy/field_registry.dart",
        b"packaging/linux/AppRun",
    ):
        outcome = classify((path,))
        check(
            f"{path.decode()} does not run the Swift tests",
            outcome["builds_changed"] and not outcome["apple_native_changed"],
            str(outcome),
        )
    # A Markdown note inside app/ios is not validated, so no build job runs to
    # hold the test step: apple_native_changed must imply builds_changed.
    expect("an all-Markdown app/ios diff", (b"app/ios/README.md",))


def test_docs_bundle_and_changelog_gates_run_on_markdown_only_diffs() -> None:
    print("docs-bundle and changelog gates are not gated on validation_changed:")
    expect(
        "docs/user markdown alone (no other code) still flags docs_bundle_changed",
        (b"docs/user/getting-started.md",),
        docs_bundle_changed=True,
    )
    expect(
        "app/assets/docs bundle path",
        (b"app/assets/docs/getting-started.md",),
        docs_bundle_changed=True,
    )
    expect(
        "site/ path",
        (b"site/index.html",),
        # Not markdown, so validation_changed is already true independent of
        # this predicate -- included for path-prefix coverage, not to test
        # the validation_changed independence claim (see the .md cases above
        # and below for that).
        validation_changed=True,
        docs_bundle_changed=True,
    )
    expect(
        "the sync tool script itself",
        (b"tools/ci/sync_user_docs.py",),
        validation_changed=True,
        docs_bundle_changed=True,
    )
    expect(
        "app CHANGELOG.md alone still flags changelog_changed",
        (b"app/CHANGELOG.md",),
        changelog_changed=True,
    )
    expect(
        # Ends in .md and isn't in GENERATED_MARKDOWN_PATHS, so
        # validation_changed stays false -- exactly the case this predicate
        # exists to still catch independently.
        "core package CHANGELOG.md alone",
        (b"packages/compendium_core/CHANGELOG.md",),
        changelog_changed=True,
    )
    expect(
        # The core version bump is checked against the core changelog and the
        # pending fragments (check_package_versions_recorded), so a PR that changes
        # only this file has to start the changelog gate. It is not Markdown, so
        # it also runs the ordinary suites a pubspec change always has.
        "core package pubspec.yaml starts the changelog gate",
        (b"packages/compendium_core/pubspec.yaml",),
        validation_changed=True,
        core_tests_changed=True,
        rubric_tests_changed=True,
        app_tests_changed=True,
        server_tests_changed=True,
        builds_changed=True,
        changelog_changed=True,
    )
    # The rubric and server CHANGELOGs are compiled from fragments too, and
    # each package's version bump is checked against its own changelog, so
    # their CHANGELOGs and pubspecs start the gate as core's do.
    expect(
        "rubric package CHANGELOG.md alone",
        (b"packages/compendium_rubric/CHANGELOG.md",),
        changelog_changed=True,
    )
    expect(
        "rubric package pubspec.yaml starts the changelog gate",
        (b"packages/compendium_rubric/pubspec.yaml",),
        validation_changed=True,
        rubric_tests_changed=True,
        # The app is built from the package, so its dependencies are the app's.
        app_tests_changed=True,
        builds_changed=True,
        changelog_changed=True,
    )
    expect(
        "server CHANGELOG.md alone",
        (b"server/CHANGELOG.md",),
        changelog_changed=True,
    )
    expect(
        "server pubspec.yaml starts the changelog gate",
        (b"server/pubspec.yaml",),
        validation_changed=True,
        server_tests_changed=True,
        changelog_changed=True,
    )
    expect(
        "a changelog.d fragment",
        (b"changelog.d/1234.added.json",),
        validation_changed=True,
        changelog_changed=True,
    )
    expect(
        "unrelated markdown diff sets neither",
        (b"README.md",),
    )
    # Caught by Copilot review on #1324: docs-bundle-gate and
    # changelog-structure-gate are now DEFINED inside ci.yml (not only in the
    # standalone workflows), so an edit to those job definitions has to be
    # self-validating the same way the standalone workflows self-trigger on
    # their own YAML changing.
    expect(
        "editing ci.yml itself re-triggers both required gates",
        (b".github/workflows/ci.yml",),
        validation_changed=True,
        docs_bundle_changed=True,
        changelog_changed=True,
    )


def test_changelog_paths_cover_every_compiled_package() -> None:
    """Every package the fragment compiler writes starts the changelog gate.

    The compiler's ``PACKAGES`` table, ``CHANGELOG_EXACT_PATHS`` and the two
    ``paths:`` filters in changelog-structure.yml are written out separately; a
    package added to the table alone would have its version bump checked by
    nothing on the PR that makes it.
    """
    print("changelog gate paths cover every compiled package:")
    root = Path(__file__).resolve().parents[2]
    sys.path.insert(0, str(root / "tools" / "release"))
    import classify_changes  # noqa: E402
    import compile_changelog_fragments  # noqa: E402

    required = {"app/CHANGELOG.md"}
    for package in compile_changelog_fragments.PACKAGES:
        required |= {str(package.changelog), str(package.pubspec)}
    exact = {path.decode() for path in classify_changes.CHANGELOG_EXACT_PATHS}
    workflow = (root / ".github/workflows/changelog-structure.yml").read_text(encoding="utf-8")
    blocks = re.findall(r"^    paths:\n((?:      - '[^']+'\n)+)", workflow, re.MULTILINE)
    lists = [set(re.findall(r"- '([^']+)'", block)) for block in blocks]
    for name, paths in (
        ("CHANGELOG_EXACT_PATHS", exact),
        ("changelog-structure.yml push paths", lists[0] if len(lists) > 0 else set()),
        ("changelog-structure.yml pull_request paths", lists[1] if len(lists) > 1 else set()),
    ):
        missing = sorted(required - paths)
        if missing:
            FAILURES.append(f"{name} lacks {missing}")
            print(f"  FAIL {name} lacks {missing}")
        else:
            print(f"  ok   {name}")
    if len(lists) != 2:
        FAILURES.append(f"expected 2 paths: blocks in changelog-structure.yml, found {len(lists)}")


def main() -> int:
    test_changelog_paths_cover_every_compiled_package()
    test_changed_paths_falls_back_to_the_whole_pull_request()
    test_ordinary_markdown_only_skips_everything()
    test_generated_classification_doc_forces_core_tests()
    test_non_markdown_paths_route_to_their_suites()
    test_test_input_paths_reach_the_suite_that_reads_them()
    test_validate_input_paths_reach_validate_alone()
    test_validate_runs_the_reader_of_each_validate_input()
    test_the_step_guard_reads_the_whole_step()
    test_packaging_paths_trigger_builds_independently()
    test_apple_native_paths_run_the_swift_tests()
    test_docs_bundle_and_changelog_gates_run_on_markdown_only_diffs()

    if FAILURES:
        print(f"\n{len(FAILURES)} failure(s):")
        for failure in FAILURES:
            print(f"  - {failure}")
        return 1
    print("\nAll classify_changes tests passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
