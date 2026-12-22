#!/usr/bin/env python3
"""Offline tests for ``check_changelog_promoted.py``."""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "check_changelog_promoted.py"
DATABASE = Path("packages/compendium_core/lib/src/storage/database.dart")
TAXONOMY = Path("packages/compendium_core/lib/src/taxonomy/contra_taxonomy.dart")
DANCE_LINK = Path("app/lib/src/export/dance_code.dart")


def run(*args: str, cwd: Path, title: str | None = None) -> subprocess.CompletedProcess[str]:
    """Run the gate; ``title`` is the PR title it reads from ``PR_TITLE`` (unset when None)."""
    env = {k: v for k, v in os.environ.items() if k != "PR_TITLE"}
    if title is not None:
        env["PR_TITLE"] = title
    return subprocess.run(
        [sys.executable, str(SCRIPT), *args],
        cwd=cwd,
        check=False,
        capture_output=True,
        encoding="utf-8",
        env=env,
    )


def write(repo: Path, path: Path, contents: str) -> None:
    destination = repo / path
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(contents, encoding="utf-8")


def database(version: int) -> str:
    return f"const int kCompendiumSchemaVersion = {version};\n"


def taxonomy(version: int) -> str:
    return f"const int contraTaxonomyVersion = {version};\n"


def dance_link(version: int) -> str:
    return f"const int danceLinkVersion = {version};\n"


def changelog(*, unreleased: str, released: str, core: str = "0.1.0") -> str:
    return f"""\
## [Unreleased]

{unreleased}
## [{core}] - 2026-08-07

{released}
"""


FAILURES: list[str] = []


def check(name: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  ok   {name}")
        return
    FAILURES.append(f"{name}{': ' + detail if detail else ''}")
    print(f"  FAIL {name}{': ' + detail if detail else ''}")


sys.path.insert(0, str(HERE))
import check_changelog_promoted as gate  # noqa: E402


def step(previous_ref: str, version: str, before: int, after: int) -> list[str]:
    return gate._schema_step_errors(
        version=version, previous_ref=previous_ref,
        previous_schema=before, current_schema=after,
    )


def patch_release_rule() -> None:
    """The pure rule: no schema bump in a stable PATCH release; a re-soak beta may."""
    print("patch-release schema rule:")
    must_fail = [
        # (previous published tag, release version, schema before, after, why)
        ("v0.3.0", "0.3.1-beta", 31, 32, "a beta patch after its minor went stable"),
        ("v0.3.0-beta", "0.3.1", 31, 32, "a stable patch bump that skipped the re-soak beta"),
        ("v0.3.0", "0.3.1", 31, 32, "stable to stable patch bump"),
        ("v0.3.1-beta", "0.3.1", 31, 32, "stable promotion of a patch beta still bumping"),
        ("v0.3.0-beta", "0.3.0", 31, 32, "promoting a minor's beta (Z is 0) with a bump picked after it"),
        ("v1.1.0-beta.2", "1.1.0", 31, 32, "promoting a counter-suffixed beta with a bump"),
        ("v0.3.0", "0.3.5", 31, 35, "a larger Z"),
        ("v0.10.0", "0.10.1", 41, 42, "two-digit minor"),
        ("0.3.0", "0.3.1", 31, 32, "a previous ref without the v prefix"),
        ("v0.3.0", "0.3.2-beta", 31, 32, "a larger-Z beta after the minor's stable"),
        ("v0.3.0-beta", "0.3.1-beta", 32, 31, "a re-soak never lowers it"),
        ("v0.3.1-beta", "0.3.2", 33, 32, "a decrease inside a patch line"),
        ("v0.3.0", "0.4.0", 33, 32, "a decrease at a minor step"),
        ("v0.3.0", "1.0.0", 33, 32, "a decrease at a major step"),
        ("abc1234", "0.3.1", 31, 32, "a rise against a ref that is not a release tag"),
        ("v٣.0.0", "0.3.1", 31, 32, "a tag with non-ASCII digits is not a release tag"),
        ("v01.2.3", "0.3.1", 31, 32, "a tag with a leading zero is not a release tag"),
    ]
    for previous, version, before, after, why in must_fail:
        errors = step(previous, version, before, after)
        check(f"fails: {why} ({previous} -> {version}, {before}->{after})",
              len(errors) == 1, str(errors))
    must_pass = [
        ("v0.3.0-beta", "0.4.0-beta", 31, 32, "a minor step with a bump"),
        ("v0.3.0", "1.0.0", 31, 32, "a major step with a bump"),
        ("v0.3.0-beta", "0.3.0", 32, 32, "promoting a minor's beta with its schema"),
        ("v0.2.1", "0.3.0", 31, 32, "a minor step from the previous minor's stable (placement is release_lines.py's)"),
        ("v0.3.0", "0.3.1", 32, 32, "a patch with no schema change"),
        ("v0.3.0-beta", "0.3.1-beta", 32, 32, "a beta patch with no schema change"),
        ("v0.3.0-beta", "0.3.1-beta", 31, 32, "a re-soak beta raising it while the minor has no stable"),
        ("v0.3.0-beta", "0.3.5-beta", 31, 35, "a re-soak with a larger Z"),
        ("v0.3.1-beta", "0.3.2-beta", 32, 33, "a second re-soak raising it again"),
        ("v0.10.0-beta", "0.10.1-beta", 41, 42, "a re-soak on a two-digit minor"),
        ("v0.1.0-beta.7", "0.1.1-beta", 31, 32, "a re-soak after a counter-suffixed beta"),
        ("0.3.0-beta", "0.3.1-beta", 31, 32, "a re-soak against a previous ref without the v prefix"),
        ("v0.3.1-beta", "0.3.1", 32, 32, "promoting a re-soak with its schema"),
        ("v0.9.2-beta", "0.10.1-beta", 31, 32, "0.9 -> 0.10 is a minor step (when 0.10.0 was never published)"),
        ("v0.3.0", "0.4.1", 31, 32, "a minor step that also has a Z"),
        ("abc1234", "0.3.1", 32, 32, "an unclassifiable ref with no schema change"),
    ]
    for previous, version, before, after, why in must_pass:
        errors = step(previous, version, before, after)
        check(f"passes: {why} ({previous} -> {version}, {before}->{after})",
              errors == [], str(errors))

    (message,) = step("v0.3.0", "0.3.1", 31, 32)
    check("the failure names both tags", "v0.3.0" in message and "v0.3.1" in message, message)
    check("the failure names both schema values", "31" in message and "32" in message, message)
    check("the failure names the constant and the rule", "kCompendiumSchemaVersion" in message and "PATCH" in message, message)
    (promote,) = step("v0.3.0-beta", "0.3.0", 31, 32)
    check("a promotion that raises it names the re-soak to tag instead",
          "re-soak" in promote and "v0.3.1-beta" in promote, promote)
    (promote_resoak,) = step("v0.3.1-beta", "0.3.1", 32, 33)
    check("after a re-soak, it names the next one",
          "v0.3.2-beta" in promote_resoak, promote_resoak)
    (down,) = step("v0.3.0", "0.4.0", 33, 32)
    check("a decrease names both tags and values", all(x in down for x in ("v0.3.0", "v0.4.0", "33", "32")), down)


def main() -> int:
    FAILURES.clear()
    patch_release_rule()
    with tempfile.TemporaryDirectory() as temp:
        repo = Path(temp)
        subprocess.run(["git", "init", "-q", "-b", "main"], cwd=repo, check=True)
        (repo / "changelog.d").mkdir()
        subprocess.run(["git", "config", "user.email", "test@example.invalid"],
                       cwd=repo, check=True)
        subprocess.run(["git", "config", "user.name", "Test"], cwd=repo,
                       check=True)
        write(repo, DATABASE, database(20))
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="",
            released="### Added\n\n- Previous release.\n",
        ))
        subprocess.run(["git", "add", "."], cwd=repo, check=True)
        subprocess.run(["git", "commit", "-qm", "previous release"], cwd=repo,
                       check=True)
        subprocess.run(["git", "tag", "v0.1.0-beta"], cwd=repo, check=True)

        # This mirrors a stale beta section plus populated Unreleased.
        write(repo, DATABASE, database(24))
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n- New beta work.\n",
            released=(
                "> Upgrading rewrites stored figures (schema 15 → 20).\n\n"
                "### Data / Migrations\n\n"
                "- Schema advances from version 15 to 20.\n"
            ),
        ))
        stale = run("--version", "0.1.0-beta", "--previous-ref",
                    "v0.1.0-beta", cwd=repo)
        check("stale beta section is rejected", stale.returncode == 1,
              stale.stderr)
        check("unpromoted entries are named", "Unreleased" in stale.stderr,
              stale.stderr)
        check("stale schema range is named", "20" in stale.stderr,
              stale.stderr)

        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n### Fixed\n",
            released=(
                "### Data / Migrations\n\n"
                "- Schema advances from version 20 to 24.\n"
            ),
        ))
        promoted = run("--version", "0.1.0-beta", "--previous-ref",
                       "v0.1.0-beta", cwd=repo)
        check("promoted beta with current migration endpoint passes",
              promoted.returncode == 0, promoted.stderr)

        write(repo, Path("changelog.d/pending.json"), "{}")
        pending = run("--version", "0.1.0-beta", "--previous-ref",
                      "v0.1.0-beta", cwd=repo)
        check("pending fragments reject a tag", pending.returncode == 1,
              pending.stderr)
        check("pending fragment is named", "pending.json" in pending.stderr,
              pending.stderr)
        (repo / "changelog.d/pending.json").unlink()

        write(repo, DATABASE, database(20))
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n",
            released="### Added\n\n- No schema migration.\n",
        ))
        unchanged = run("--version", "0.1.0", "--previous-ref",
                        "v0.1.0-beta", cwd=repo)
        check("unchanged schema needs no migration section",
              unchanged.returncode == 0, unchanged.stderr)

        # A promotion that inserts a second `## [0.1.0]` heading instead of
        # merging into the existing one. This shipped as a real release branch:
        # the gate passed, and gen_release_notes rendered the correct body from
        # the first section, so the orphaned older section was invisible.
        write(repo, Path("app/CHANGELOG.md"), (
            "## [Unreleased]\n\n"
            "## [0.1.0] - 2026-08-11\n\n"
            "### Added\n\n- New beta work.\n\n"
            "## [0.1.0] - 2026-08-01\n\n"
            "### Added\n\n- Previous release.\n"
        ))
        duplicated = run("--version", "0.1.0-beta", "--previous-ref",
                         "v0.1.0-beta", cwd=repo)
        check("a second [0.1.0] heading is rejected",
              duplicated.returncode == 1, duplicated.stderr)
        check("the duplicate error names the count",
              "found 2" in duplicated.stderr, duplicated.stderr)

        # Taxonomy moves are only checked when the taxonomy source exists.
        write(repo, DATABASE, database(20))
        write(repo, TAXONOMY, taxonomy(23))
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="",
            released="### Added\n\n- Previous release.\n",
        ))
        subprocess.run(["git", "add", "."], cwd=repo, check=True)
        subprocess.run(["git", "commit", "-qm", "taxonomy baseline"], cwd=repo,
                       check=True)
        subprocess.run(["git", "tag", "v0.2.0-beta"], cwd=repo, check=True)

        write(repo, TAXONOMY, taxonomy(27))
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n",
            released=(
                "### Data / Migrations\n\n"
                "- Schema unchanged.\n"
            ),
            core="0.2.0",
        ))
        taxonomy_missing = run("--version", "0.2.0-beta", "--previous-ref",
                               "v0.2.0-beta", cwd=repo)
        check("taxonomy move without a note is rejected",
              taxonomy_missing.returncode == 1, taxonomy_missing.stderr)
        check("the taxonomy error names the range",
              "23 -> 27" in taxonomy_missing.stderr, taxonomy_missing.stderr)

        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n",
            released=(
                "### Data / Migrations\n\n"
                "- Taxonomy advances from version 23 to 27.\n"
            ),
            core="0.2.0",
        ))
        taxonomy_noted = run("--version", "0.2.0-beta", "--previous-ref",
                             "v0.2.0-beta", cwd=repo)
        check("taxonomy move with a note passes",
              taxonomy_noted.returncode == 0, taxonomy_noted.stderr)

        write(repo, TAXONOMY, taxonomy(23))
        unchanged_taxonomy = run("--version", "0.2.0-beta", "--previous-ref",
                                 "v0.2.0-beta", cwd=repo)
        check("unchanged taxonomy needs no note",
              unchanged_taxonomy.returncode == 0, unchanged_taxonomy.stderr)

        # A new one-time repair marker, with neither version moving: a PATCH
        # release shipping a repair as a settings marker.
        marker = "const String k = '__example_repair_done__';\n"
        write(repo, DATABASE, database(20) + marker)
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n",
            released="### Fixed\n\n- A repair.\n",
            core="0.2.0",
        ))
        marker_missing = run("--version", "0.2.0-beta", "--previous-ref",
                             "v0.2.0-beta", cwd=repo)
        check("a new repair marker without a note is rejected",
              marker_missing.returncode == 1, marker_missing.stderr)
        check("the repair error names the marker",
              "__example_repair_done__" in marker_missing.stderr,
              marker_missing.stderr)

        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="### Added\n\n",
            released=(
                "### Data / Migrations\n\n"
                "- A one-time pass rewrites stored figures on first launch.\n"
            ),
            core="0.2.0",
        ))
        marker_noted = run("--version", "0.2.0-beta", "--previous-ref",
                           "v0.2.0-beta", cwd=repo)
        check("a new repair marker with a note passes",
              marker_noted.returncode == 0, marker_noted.stderr)
        write(repo, DATABASE, database(20))

        invalid_beta = run("--version", "0.2.0-beta.1", cwd=repo)
        check("beta counters are rejected", invalid_beta.returncode != 0,
              invalid_beta.stderr)

    patch_release_end_to_end()
    release_prep_end_to_end()
    release_prep_resoak()
    forward_ported_resoak()
    dance_link_end_to_end()

    if FAILURES:
        for failure in FAILURES:
            print(f"::error::{failure}")
        print(f"{len(FAILURES)} check(s) failed")
        return 1
    print("OK: all CHANGELOG promotion gate tests passed")
    return 0


def dance_link_end_to_end() -> None:
    """A dance link version bump owes Data / Migrations a dance link range."""
    print("dance link range, end to end:")
    with tempfile.TemporaryDirectory() as temp:
        repo = Path(temp)
        git = lambda *args: subprocess.run(["git", *args], cwd=repo, check=True)  # noqa: E731
        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.invalid")
        git("config", "user.name", "Test")
        (repo / "changelog.d").mkdir()
        write(repo, DATABASE, database(20))
        write(repo, DANCE_LINK, dance_link(2))
        write(repo, Path("app/CHANGELOG.md"), changelog(
            unreleased="", released="### Added\n\n- Previous release.\n"))
        git("add", ".")
        git("commit", "-qm", "release")
        git("tag", "v0.3.0-beta")

        def notes(line: str) -> None:
            write(repo, Path("app/CHANGELOG.md"), changelog(
                unreleased="", core="0.4.0",
                released=f"### Data / Migrations\n\n- {line}\n"))

        def judge() -> subprocess.CompletedProcess[str]:
            return run("--version", "0.4.0-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)

        write(repo, DANCE_LINK, dance_link(3))
        notes("Schema unchanged.")
        missing = judge()
        check("a dance link bump without a note is rejected", missing.returncode == 1, missing.stderr)
        check("the error names the dance link range",
              "dance link version changed (2 -> 3)" in missing.stderr, missing.stderr)

        notes("Taxonomy advances from version 2 to 3.")
        other = judge()
        check("another format's range ending at the same number does not count",
              other.returncode == 1, other.stderr)

        notes("Links now open from version 2 to 3.")
        bare = judge()
        check("a range for bare 'links' does not count", bare.returncode == 1, bare.stderr)

        notes("Related-dance links gain a marker; schema 2 → 3.")
        hyphen = judge()
        check("'dance links' inside a hyphenated word does not count",
              hyphen.returncode == 1, hyphen.stderr)

        notes("Dance links move from version 2 to 3: older versions of the app can't open the new ones.")
        noted = judge()
        check("a dance link bump with its range passes", noted.returncode == 0, noted.stderr)

        notes("Dance link version 2 → 3.")
        arrow = judge()
        check("the singular, arrow form also counts", arrow.returncode == 0, arrow.stderr)

        write(repo, DANCE_LINK, dance_link(2))
        notes("Schema unchanged.")
        unchanged = judge()
        check("an unchanged dance link version owes no line", unchanged.returncode == 0, unchanged.stderr)


def patch_release_end_to_end() -> None:
    """The same rule through the CLI, against real tags in a throwaway repository."""
    print("patch-release schema rule, end to end:")
    with tempfile.TemporaryDirectory() as temp:
        repo = Path(temp)
        git = lambda *args: subprocess.run(["git", *args], cwd=repo, check=True)  # noqa: E731
        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.invalid")
        git("config", "user.name", "Test")
        (repo / "changelog.d").mkdir()

        def notes(core: str, schema_from: int | None = None, schema_to: int | None = None) -> str:
            migration = (
                f"### Data / Migrations\n\n- Schema advances from version {schema_from} to {schema_to}.\n"
                if schema_from is not None else "### Added\n\n- Something.\n"
            )
            return f"## [Unreleased]\n\n## [{core}] - 2026-08-07\n\n{migration}"

        write(repo, DATABASE, database(31))
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.0"))
        git("add", ".")
        git("commit", "-qm", "v0.3.0-beta")
        git("tag", "v0.3.0-beta")

        # A re-soak: 0.3.0-beta -> 0.3.1-beta with schema 31 -> 32 and its Data /
        # Migrations note passes while 0.3 has no stable (the maintainer's
        # decision of 2026-12-22; before it, this was the red case).
        write(repo, DATABASE, database(32))
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.1", 31, 32))
        resoak = run("--version", "0.3.1-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("a re-soak beta that bumps the schema passes", resoak.returncode == 0, resoak.stderr)

        stable = run("--version", "0.3.1", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("the same bump in a stable patch release is rejected", stable.returncode == 1, stable.stderr)

        # Once 0.3 is stable, a beta patch is a stable line's patch: refused.
        git("tag", "v0.3.0", "v0.3.0-beta")
        red = run("--version", "0.3.1-beta", "--previous-ref", "v0.3.0", cwd=repo)
        check("a beta patch after the minor's stable that bumps the schema is rejected",
              red.returncode == 1, red.stderr)
        check("the error names both tags and both values",
              all(x in red.stderr for x in ("v0.3.0", "v0.3.1-beta", "31", "32")), red.stderr)
        check("the error says why", "PATCH release" in red.stderr, red.stderr)

        # The same schema change as a minor release passes.
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0", 31, 32))
        minor = run("--version", "0.4.0-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("the same bump in a minor release passes", minor.returncode == 0, minor.stderr)

        # A patch with no schema change passes.
        write(repo, DATABASE, database(31))
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.1"))
        quiet = run("--version", "0.3.1-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("a patch release with no schema change passes", quiet.returncode == 0, quiet.stderr)

        # A decrease fails at any step.
        write(repo, DATABASE, database(30))
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0", 31, 30))
        down = run("--version", "0.4.0-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("a schema decrease is rejected", down.returncode == 1 and "went down" in down.stderr, down.stderr)

        # A previous ref that is not a release tag: a rise cannot be classified.
        write(repo, DATABASE, database(32))
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.1", 31, 32))
        sha = subprocess.run(["git", "rev-parse", "HEAD"], cwd=repo, check=True,
                             capture_output=True, encoding="utf-8").stdout.strip()
        odd = run("--version", "0.3.1-beta", "--previous-ref", sha, cwd=repo)
        check("a rise against a commit ref is refused, not passed",
              odd.returncode == 1 and "not a vX.Y.Z release tag" in odd.stderr, odd.stderr)

        # Errors stack: a patch bump with no Data / Migrations note reports both.
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.1"))
        both = run("--version", "0.3.1", "--previous-ref", "v0.3.0", cwd=repo)
        check("a patch bump without a migration note reports both problems",
              both.returncode == 1 and "PATCH release" in both.stderr
              and "schema range" in both.stderr, both.stderr)

        # No previous published tag: the existing handling, no new failure.
        write(repo, DATABASE, database(32))
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.1", 31, 32))
        first = run("--version", "0.3.1-beta", cwd=repo)
        check("with no previous tag the rule does not apply", first.returncode == 0, first.stderr)



def release_prep_end_to_end() -> None:
    """``--release-prep``: the tag-time gate, run on the release-preparation PR.

    The tag-time run in release.yml is the first place a missing Data /
    Migrations line used to show up (pre-release audit finding H-01): after the
    tag existed. CI runs this mode on every changelog PR. It reads the version
    and the previous tag itself, and judges the tree when no fragment is
    pending or the app version differs from that tag's (the states a
    release-preparation PR leaves); otherwise it passes.
    """
    print("--release-prep, end to end:")
    with tempfile.TemporaryDirectory() as temp:
        repo = Path(temp)
        git = lambda *args: subprocess.run(["git", *args], cwd=repo, check=True)  # noqa: E731

        def tag(name: str, day: int) -> None:
            # Dated explicitly: tags made in the same second tie on creatordate.
            stamp = f"{1_700_000_000 + day * 86_400} +0000"
            subprocess.run(["git", "tag", "-a", name, "-m", name], cwd=repo, check=True,
                           env={**os.environ, "GIT_COMMITTER_DATE": stamp})
        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.invalid")
        git("config", "user.name", "Test")
        (repo / "changelog.d").mkdir()
        write(repo, Path("changelog.d/README.md"), "Fragments go here.\n")
        pubspec = Path("app/pubspec.yaml")

        def notes(core: str, migrations: str = "") -> str:
            body = f"### Data / Migrations\n\n{migrations}" if migrations else "### Added\n\n- Something.\n"
            return f"## [Unreleased]\n\n## [{core}] - 2026-08-07\n\n{body}"

        write(repo, DATABASE, database(31))
        write(repo, TAXONOMY, taxonomy(39))
        write(repo, pubspec, "name: app\nversion: 0.3.0+7\n")
        write(repo, Path("app/CHANGELOG.md"), notes("0.3.0"))
        git("add", ".")
        git("commit", "-qm", "v0.3.0-beta")

        # No tag yet. Whether the tree is a release-preparation one depends on
        # the previous tag, so without tags it is unanswerable -- unless the
        # caller (preflight in a shallow clone) opts into skipping.
        write(repo, Path("changelog.d/pending.json"), "{}")
        pending_untagged = run("--release-prep", cwd=repo)
        check("no v* tag with a fragment pending is unanswerable", pending_untagged.returncode == 2,
              pending_untagged.stderr)
        (repo / "changelog.d/pending.json").unlink()

        untagged = run("--release-prep", cwd=repo)
        check("no v* tag is unanswerable, not a pass", untagged.returncode == 2, untagged.stderr)
        check("no v* tag says to fetch tags", "tags" in untagged.stderr, untagged.stderr)
        allowed = run("--release-prep", "--allow-missing-tags", cwd=repo)
        check("--allow-missing-tags skips without tags", allowed.returncode == 0, allowed.stderr)
        check("the skip is said, not silent", "skipped" in allowed.stdout and "tags" in allowed.stdout,
              allowed.stdout)

        tag("v0.3.0-beta", 1)

        # Fragments pending while the app version still matches the tag: an
        # ordinary PR, so nothing is judged.
        write(repo, Path("changelog.d/pending.json"), "{}")
        skipped = run("--release-prep", cwd=repo)
        check("a pending fragment skips the gate", skipped.returncode == 0, skipped.stderr)
        check("the skip says why", "pending" in skipped.stdout, skipped.stdout)
        (repo / "changelog.d/pending.json").unlink()

        # The H-01 shape: the taxonomy moved since the tag, the fragments were
        # compiled into ## [0.4.0], and no taxonomy line reached it.
        write(repo, TAXONOMY, taxonomy(40))
        write(repo, pubspec, "name: app\nversion: 0.4.0+12\n")
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0"))
        missing = run("--release-prep", cwd=repo)
        check("a release-prep tree without the taxonomy line fails", missing.returncode == 1, missing.stderr)
        check("the failure names the taxonomy range",
              "taxonomy changed (39 -> 40)" in missing.stderr and "## [0.4.0]" in missing.stderr,
              missing.stderr)
        check("the failure names the previous tag it read", "v0.3.0-beta" in missing.stdout, missing.stdout)

        write(repo, Path("app/CHANGELOG.md"),
              notes("0.4.0", "- Taxonomy 39 → 40: something is matched differently.\n"))
        present = run("--release-prep", cwd=repo)
        check("the same tree with the taxonomy line passes", present.returncode == 0, present.stderr)

        # A fragment that reached the PR's merge ref from main after the branch
        # drained changelog.d: the app version has moved past the tag, so this is
        # still a release-preparation tree, and the tag would fail on both counts.
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0"))
        write(repo, Path("changelog.d/late.json"), "{}")
        late = run("--release-prep", cwd=repo)
        check("a moved app version is judged despite a pending fragment", late.returncode == 1, late.stderr)
        check("both the stray fragment and the range are named",
              "late.json" in late.stderr and "taxonomy changed" in late.stderr, late.stderr)
        (repo / "changelog.d/late.json").unlink()
        write(repo, Path("app/CHANGELOG.md"),
              notes("0.4.0", "- Taxonomy 39 → 40: something is matched differently.\n"))

        # The newest tag is the reference, not an older one: after v0.4.0-beta
        # ships, an unchanged taxonomy owes no line again.
        git("add", ".")
        git("commit", "-qm", "v0.4.0-beta")
        tag("v0.4.0-beta", 2)
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0"))
        newest = run("--release-prep", cwd=repo)
        check("the newest merged tag is the previous ref", newest.returncode == 0 and "v0.4.0-beta" in newest.stdout,
              f"{newest.stdout}{newest.stderr}")

        # Right after a release changelog.d is empty, so an ordinary PR is judged
        # too; one that moved the taxonomy without a fragment is told the fix.
        write(repo, TAXONOMY, taxonomy(41))
        unnoted = run("--release-prep", cwd=repo)
        check("a post-release move with no fragment fails", unnoted.returncode == 1, unnoted.stderr)
        check("the failure says a non-release PR needs a fragment",
              "not a release-preparation PR" in unnoted.stderr and "changelog.d" in unnoted.stderr,
              unnoted.stderr)
        write(repo, TAXONOMY, taxonomy(40))

        # A tag on a commit HEAD does not contain is not this tree's previous release.
        git("commit", "-qam", "after v0.4.0-beta")
        git("checkout", "-q", "-b", "side", "HEAD~1")
        git("commit", "-q", "--allow-empty", "-m", "unrelated")
        tag("v9.0.0-beta", 3)  # newest, but not merged
        git("checkout", "-q", "main")
        unmerged = run("--release-prep", cwd=repo)
        check("a tag not merged into HEAD is ignored", unmerged.returncode == 0 and "v0.4.0-beta" in unmerged.stdout,
              f"{unmerged.stdout}{unmerged.stderr}")

        # A fix that landed on main and was cherry-picked onto release/0.4,
        # which promoted it as v0.4.0 under its own notes: the forward-port
        # deleted main's fragment, so main's tree is judged, and owes the
        # marker and the taxonomy range nothing. A marker no line shipped
        # still needs its note.
        line_base = subprocess.run(["git", "rev-parse", "v0.4.0-beta^{commit}"], cwd=repo, check=True,
                                   capture_output=True, encoding="utf-8").stdout.strip()
        repair = "const int kCompendiumSchemaVersion = 31;\nconst m = '__fix_r_done__';\n"
        git("checkout", "-q", "-b", "release/0.4", line_base)
        write(repo, DATABASE, repair)
        write(repo, TAXONOMY, taxonomy(41))
        write(repo, Path("app/CHANGELOG.md"),
              notes("0.4.0", "- Taxonomy 40 → 41, and a pass repairs R.\n"))
        git("commit", "-qam", "docs(release): prepare v0.4.0")
        tag("v0.4.0", 4)
        git("checkout", "-q", "main")
        write(repo, DATABASE, repair)
        write(repo, TAXONOMY, taxonomy(41))
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0"))
        forwarded = run("--release-prep", cwd=repo)
        check("what another line shipped owes main's notes nothing", forwarded.returncode == 0,
              f"{forwarded.stdout}{forwarded.stderr}")
        # A higher-ranked release off HEAD's history shipping N does not
        # excuse it: this release's users never ran that one.
        git("checkout", "-q", "-b", "newer", line_base)
        write(repo, DATABASE, repair + "const n = '__fix_n_done__';\n")
        git("commit", "-qam", "a newer line ships N")
        tag("v0.5.0-beta", 5)
        git("checkout", "-q", "main")
        write(repo, DATABASE, repair + "const n = '__fix_n_done__';\n")
        own = run("--release-prep", cwd=repo)
        check("a marker no line shipped still needs its note",
              own.returncode == 1 and "__fix_n_done__" in own.stderr and "__fix_r_done__" not in own.stderr,
              own.stderr)
        write(repo, DATABASE, repair)
        write(repo, TAXONOMY, taxonomy(42))
        moved = run("--release-prep", cwd=repo)
        check("a taxonomy past what the line shipped needs its range",
              moved.returncode == 1 and "taxonomy changed (40 -> 42)" in moved.stderr, moved.stderr)
        # A line's patch outranks main's app version until main's next
        # preparation moves it (v0.4.1 while main is 0.4.0). Once forward-ported,
        # its section is here and excuses what it shipped; a tree whose
        # CHANGELOG lacks that section (one the forward-port never reached, such
        # as a newer line forked before the patch) still owes the note.
        with tempfile.TemporaryDirectory() as side:
            line_tree = Path(side) / "line"
            git("worktree", "add", "-q", str(line_tree), "release/0.4")
            write(line_tree, DATABASE, repair + "const s = '__fix_s_done__';\n")
            subprocess.run(["git", "commit", "-qam", "docs(release): prepare v0.4.1"],
                           cwd=line_tree, check=True, capture_output=True)
            patch_sha = subprocess.run(["git", "rev-parse", "HEAD"], cwd=line_tree, check=True,
                                       capture_output=True, encoding="utf-8").stdout.strip()
            git("worktree", "remove", "--force", str(line_tree))
        subprocess.run(["git", "tag", "-a", "v0.4.1", "-m", "v0.4.1", patch_sha], cwd=repo, check=True,
                       env={**os.environ, "GIT_COMMITTER_DATE": f"{1_700_000_000 + 6 * 86_400} +0000"})
        write(repo, TAXONOMY, taxonomy(41))
        write(repo, DATABASE, repair + "const s = '__fix_s_done__';\n")
        unported = run("--release-prep", cwd=repo)
        check("a line's patch whose section is not here excuses nothing",
              unported.returncode == 1 and "__fix_s_done__" in unported.stderr, unported.stderr)
        write(repo, Path("app/CHANGELOG.md"),
              "## [Unreleased]\n\n## [0.4.1] - 2026-08-08\n\n### Data / Migrations\n\n"
              "- A pass repairs S.\n\n## [0.4.0] - 2026-08-07\n\n### Added\n\n- Something.\n")
        ported = run("--release-prep", cwd=repo)
        check("a forward-ported patch ranked above main's version excuses what it shipped",
              ported.returncode == 0, f"{ported.stdout}{ported.stderr}")
        # Ranking below this version is not enough: an older line's patch whose
        # notes never reached this CHANGELOG (a newer line that forked first).
        with tempfile.TemporaryDirectory() as side:
            older_tree = Path(side) / "older"
            git("worktree", "add", "-q", "-b", "older", str(older_tree), line_base)
            write(older_tree, DATABASE, repair + "const t = '__fix_t_done__';\n")
            subprocess.run(["git", "commit", "-qam", "docs(release): prepare v0.3.9"],
                           cwd=older_tree, check=True, capture_output=True)
            older_sha = subprocess.run(["git", "rev-parse", "HEAD"], cwd=older_tree, check=True,
                                       capture_output=True, encoding="utf-8").stdout.strip()
            git("worktree", "remove", "--force", str(older_tree))
        subprocess.run(["git", "tag", "-a", "v0.3.9", "-m", "v0.3.9", older_sha], cwd=repo, check=True,
                       env={**os.environ, "GIT_COMMITTER_DATE": f"{1_700_000_000 + 7 * 86_400} +0000"})
        write(repo, DATABASE, repair + "const s = '__fix_s_done__';\nconst t = '__fix_t_done__';\n")
        below = run("--release-prep", cwd=repo)
        check("a lower-ranked patch whose section is not here excuses nothing",
              below.returncode == 1 and "__fix_t_done__" in below.stderr and "__fix_s_done__" not in below.stderr,
              below.stderr)
        write(repo, Path("app/CHANGELOG.md"), notes("0.4.0"))
        write(repo, TAXONOMY, taxonomy(40))
        write(repo, DATABASE, database(31))

        write(repo, pubspec, "name: app\n")
        unversioned = run("--release-prep", cwd=repo)
        check("an unreadable pubspec version is unanswerable",
              unversioned.returncode == 2 and "app/pubspec.yaml" in unversioned.stderr, unversioned.stderr)

        without = run(cwd=repo)
        check("--version is still required without --release-prep", without.returncode == 2, without.stderr)


def release_prep_resoak() -> None:
    """``--release-prep`` judges a re-soak's preparation as the beta it prepares.

    ``app/pubspec.yaml`` says ``0.3.1`` for both ``v0.3.1-beta`` and ``v0.3.1``,
    and only the beta may raise the schema, so the PR title (or, without one,
    the preparation commit's subject) says which tag the tree prepares.
    """
    print("--release-prep, a re-soak that raises the schema:")
    with tempfile.TemporaryDirectory() as temp:
        repo = Path(temp)
        git = lambda *args: subprocess.run(["git", *args], cwd=repo, check=True)  # noqa: E731

        def tag(name: str, day: int) -> None:
            # Dated explicitly: tags made in the same second tie on creatordate,
            # and the newest tag is the previous release here.
            stamp = f"{1_700_000_000 + day * 86_400} +0000"
            subprocess.run(["git", "tag", "-a", name, "-m", name], cwd=repo, check=True,
                           env={**os.environ, "GIT_COMMITTER_DATE": stamp})

        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.invalid")
        git("config", "user.name", "Test")
        write(repo, Path("changelog.d/README.md"), "Fragments go here.\n")
        pubspec = Path("app/pubspec.yaml")
        write(repo, DATABASE, database(31))
        write(repo, TAXONOMY, taxonomy(39))
        write(repo, pubspec, "name: app\nversion: 0.3.0+7\n")
        write(repo, Path("app/CHANGELOG.md"),
              "## [Unreleased]\n\n## [0.3.0] - 2026-08-07\n\n### Added\n\n- Something.\n")
        git("add", ".")
        git("commit", "-qm", "docs(release): prepare v0.3.0-beta")
        tag("v0.3.0-beta", 0)
        write(repo, DATABASE, database(32))
        write(repo, pubspec, "name: app\nversion: 0.3.1+8\n")
        write(repo, Path("app/CHANGELOG.md"),
              "## [Unreleased]\n\n## [0.3.1] - 2026-08-09\n\n### Data / Migrations\n\n"
              "- Schema advances from version 31 to 32.\n\n"
              "## [0.3.0] - 2026-08-07\n\n### Added\n\n- Something.\n")
        git("commit", "-qam", "docs(release): prepare v0.3.1-beta")

        by_commit = run("--release-prep", cwd=repo)
        check("the preparation commit's subject names the re-soak: it passes",
              by_commit.returncode == 0 and "as v0.3.1-beta" in by_commit.stdout,
              by_commit.stdout + by_commit.stderr)
        by_title = run("--release-prep", cwd=repo, title="docs(release): prepare v0.3.1-beta")
        check("a PR titled for the re-soak passes", by_title.returncode == 0,
              by_title.stdout + by_title.stderr)
        stable = run("--release-prep", cwd=repo, title="docs(release): prepare v0.3.1")
        check("the same tree titled for the stable patch is refused",
              stable.returncode == 1 and "PATCH release" in stable.stderr, stable.stderr)
        other = run("--release-prep", cwd=repo, title="docs(release): prepare v0.3.2-beta")
        check("a title naming another version's beta does not make this one a beta",
              other.returncode == 1 and "PATCH release" in other.stderr, other.stderr)
        unrelated = run("--release-prep", cwd=repo, title="chore: tidy")
        check("a title that names no preparation reads as the stable",
              unrelated.returncode == 1, unrelated.stderr)
        git("commit", "-q", "--amend", "-m", "docs(release): prepare v0.3.1")
        stable_commit = run("--release-prep", cwd=repo)
        check("a preparation commit for the stable is refused without a title",
              stable_commit.returncode == 1 and "PATCH release" in stable_commit.stderr,
              stable_commit.stderr)
        git("commit", "-q", "--amend", "-m", "docs(release): prepare v0.3.1-beta (#12)")
        squashed = run("--release-prep", cwd=repo)
        check("a squash-merged preparation subject still names the beta",
              squashed.returncode == 0, squashed.stdout + squashed.stderr)
        pushed = run("--release-prep", cwd=repo, title="")
        check("an empty PR_TITLE (a push) reads the commit's subject",
              pushed.returncode == 0 and "as v0.3.1-beta" in pushed.stdout,
              pushed.stdout + pushed.stderr)
        check("a titled run says how to judge a new title",
              "push to judge it again" in by_title.stdout
              and "push to judge it again" not in pushed.stdout,
              by_title.stdout + pushed.stdout)

        # Once v0.3.1-beta is tagged, the only thing left to prepare is its
        # promotion, whatever the title says, and the stable keeps its schema.
        tag("v0.3.1-beta", 2)
        write(repo, DATABASE, database(33))
        git("commit", "-qam", "fix: a schema change after the re-soak was tagged")
        promoted = run("--release-prep", cwd=repo, title="docs(release): prepare v0.3.1-beta")
        check("a title naming an already-tagged beta is judged as its promotion",
              promoted.returncode == 1 and "as v0.3.1 (" in promoted.stdout
              and "promotes v0.3.1-beta" in promoted.stderr,
              promoted.stdout + promoted.stderr)



def forward_ported_resoak() -> None:
    """``main`` owes no schema range for a version a line's re-soak shipped.

    A migration lands on ``main`` and is cherry-picked onto ``release/0.3``,
    which ships it as the re-soak ``v0.3.1-beta``. The forward-port carries
    ``## [0.3.1]`` to ``main`` and deletes ``main``'s fragment, but leaves its
    app version at 0.3.0, so ``main``'s fragment-less tree is judged: against
    ``v0.3.0-beta``, as its promotion. ``main``'s next minor at that schema
    owes the step no line either: its users took it from ``## [0.3.1]``.
    """
    print("--release-prep, main after a re-soak that raised the schema:")
    with tempfile.TemporaryDirectory() as temp:
        repo = Path(temp)
        git = lambda *args: subprocess.run(["git", *args], cwd=repo, check=True)  # noqa: E731

        def tag(name: str, day: int) -> None:
            stamp = f"{1_700_000_000 + day * 86_400} +0000"
            subprocess.run(["git", "tag", "-a", name, "-m", name], cwd=repo, check=True,
                           env={**os.environ, "GIT_COMMITTER_DATE": stamp})

        beta_notes = "## [0.3.0] - 2026-08-07\n\n### Added\n\n- Something.\n"
        resoak_notes = ("## [0.3.1] - 2026-08-09\n\n### Data / Migrations\n\n"
                        "- Schema advances from version 31 to 32.\n\n")
        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.invalid")
        git("config", "user.name", "Test")
        write(repo, Path("changelog.d/README.md"), "Fragments go here.\n")
        write(repo, DATABASE, database(31))
        write(repo, TAXONOMY, taxonomy(39))
        write(repo, Path("app/pubspec.yaml"), "name: app\nversion: 0.3.0+7\n")
        write(repo, Path("app/CHANGELOG.md"), "## [Unreleased]\n\n" + beta_notes)
        git("add", ".")
        git("commit", "-qm", "docs(release): prepare v0.3.0-beta")
        tag("v0.3.0-beta", 0)
        git("checkout", "-q", "-b", "release/0.3")
        write(repo, DATABASE, database(32))
        write(repo, Path("app/pubspec.yaml"), "name: app\nversion: 0.3.1+8\n")
        write(repo, Path("app/CHANGELOG.md"), "## [Unreleased]\n\n" + resoak_notes + beta_notes)
        git("commit", "-qam", "docs(release): prepare v0.3.1-beta")
        tag("v0.3.1-beta", 2)
        # main: the migration it landed first, its fragment consumed by the
        # forward-port, which carried ## [0.3.1] and left the app at 0.3.0.
        git("checkout", "-q", "main")
        write(repo, DATABASE, database(32))
        write(repo, Path("app/CHANGELOG.md"), "## [Unreleased]\n\n" + resoak_notes + beta_notes)
        git("commit", "-qam", "chore(release): forward-port v0.3.1-beta to main")

        forwarded = run("--release-prep", cwd=repo)
        check("main after forward-porting a re-soak's schema passes",
              forwarded.returncode == 0, forwarded.stdout + forwarded.stderr)
        write(repo, Path("app/pubspec.yaml"), "name: app\nversion: 0.4.0+9\n")
        write(repo, Path("app/CHANGELOG.md"),
              "## [Unreleased]\n\n## [0.4.0] - 2026-08-20\n\n### Added\n\n- More.\n\n"
              + resoak_notes + beta_notes)
        git("commit", "-qam", "docs(release): prepare v0.4.0-beta")
        minor = run("--release-prep", cwd=repo)
        check("main's next minor at the schema the re-soak shipped owes it no range",
              minor.returncode == 0, minor.stdout + minor.stderr)
        at_tag = run("--version", "0.4.0-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("and so does its tag", at_tag.returncode == 0, at_tag.stdout + at_tag.stderr)

        write(repo, DATABASE, database(33))
        past = run("--version", "0.4.0-beta", "--previous-ref", "v0.3.0-beta", cwd=repo)
        check("a schema past what the line shipped still needs its range",
              past.returncode == 1 and "range ending at 33" in past.stderr, past.stderr)
        write(repo, Path("app/pubspec.yaml"), "name: app\nversion: 0.3.0+7\n")
        write(repo, Path("app/CHANGELOG.md"), "## [Unreleased]\n\n" + resoak_notes + beta_notes)
        bumped = run("--release-prep", cwd=repo)
        check("and main's promotion proxy still refuses a bump no line shipped",
              bumped.returncode == 1 and "promotes v0.3.0-beta" in bumped.stderr, bumped.stderr)
        # A previous release above the shipped schema: landing back on what
        # the line shipped is still a lowered schema.
        git("checkout", "-q", "-b", "higher")
        git("commit", "-qam", "a release at 33")
        tag("v0.3.9", 3)
        git("checkout", "-q", "-f", "main")
        lowered = run("--version", "0.4.0-beta", "--previous-ref", "v0.3.9", cwd=repo)
        check("a release that lowers the schema is not excused by a shipped one",
              lowered.returncode == 1 and "went down" in lowered.stderr, lowered.stderr)

if __name__ == "__main__":
    raise SystemExit(main())
