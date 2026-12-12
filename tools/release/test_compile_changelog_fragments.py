#!/usr/bin/env python3
"""Offline tests for ``compile_changelog_fragments.py``."""

from __future__ import annotations

import json
import sys
import tempfile
from unittest import mock
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import compile_changelog_fragments as compiler  # noqa: E402

APP = """\
<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->
# Changelog

## [Unreleased]

_Nothing yet._

## [0.1.0] - 2026-01-01

### Added

- Previous app feature.
"""

CORE = """\
<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->
# Changelog

## [Unreleased]

_Nothing yet._

## [0.1.0] - 2026-01-01

### Fixed

- Previous core fix.
"""


# Every CHANGELOG fixture below is written with newline="\n". The compiler
# reads the changelogs back as BYTES (apply_release restores the originals
# byte-exact) and requires the release-managed marker to be followed by "\n",
# as it is in the real files (.gitattributes pins eol=lf). Path.write_text
# without `newline` writes CRLF on Windows, so the marker check used to fail
# inside the fixture rather than in the code under test, and this suite was
# red on every Windows checkout while green in Linux CI.

def write_fragment(directory: Path, identifier: str, contents: object) -> None:
    (directory / f"{identifier}.json").write_text(
        json.dumps(contents), encoding="utf-8"
    )


RUBRIC = CORE.replace("Previous core fix.", "Previous rubric fix.")
SERVER = CORE.replace("Previous core fix.", "Previous server fix.")
PACKAGE_CHANGELOGS = {"core": CORE, "rubric": RUBRIC, "server": SERVER}
PACKAGE_DIRECTORIES = {
    package.audience: package.changelog.parent for package in compiler.PACKAGES
}


def package_changelogs(root: Path) -> dict[str, str]:
    return {
        package.audience: (root / package.changelog).read_text(encoding="utf-8")
        for package in compiler.PACKAGES
    }


def fixture_repo(
    core_version: str = "0.2.0", *, rubric_version: str = "0.1.0", server_version: str = "0.1.0"
) -> tuple[tempfile.TemporaryDirectory[str], Path]:
    """A release-prep fixture. Each ``*_version`` is that package's pubspec
    version; every package changelog records only 0.1.0, so the default core
    0.2.0 is a bump that still needs its core entry, and "0.1.0" is an
    unbumped package."""
    temporary = tempfile.TemporaryDirectory()
    root = Path(temporary.name)
    (root / "changelog.d").mkdir()
    (root / "app").mkdir()
    (root / "app/CHANGELOG.md").write_text(APP, encoding="utf-8", newline="\n")
    (root / "app/pubspec.yaml").write_text(
        "name: compendium_app\nversion: 0.2.0\n", encoding="utf-8"
    )
    versions = {"core": core_version, "rubric": rubric_version, "server": server_version}
    for package in compiler.PACKAGES:
        (root / package.changelog.parent).mkdir(parents=True, exist_ok=True)
        (root / package.changelog).write_text(
            PACKAGE_CHANGELOGS[package.audience], encoding="utf-8", newline="\n"
        )
        (root / package.pubspec).write_text(
            f"name: {package.audience}\nversion: {versions[package.audience]}\n", encoding="utf-8"
        )
    return temporary, root


def cases() -> None:
    temporary, root = fixture_repo()
    try:
        fragments = root / "changelog.d"
        write_fragment(
            fragments,
            "100-feature",
            {
                "id": "100-feature",
                "user_visible": True,
                "app": {"added": ["You can export a dance."]},
                "core": {"added": ["Add export encoding."]},
            },
        )
        write_fragment(
            fragments,
            "101-fix",
            {
                "id": "101-fix",
                "user_visible": True,
                "app": {"fixed": ["Export no longer drops titles."]},
            },
        )

        entries = compiler.load_fragments(fragments)
        assert [entry.identifier for entry in entries] == ["100-feature", "101-fix"]
        app, packages = compiler.compile_changelogs(
            app_changelog=(root / "app/CHANGELOG.md").read_text(encoding="utf-8"),
            package_changelogs=package_changelogs(root),
            fragments=entries,
            app_version="0.2.0",
            package_versions={"core": "0.2.0"},
            release_date="2026-02-02",
        )
        assert "## [0.2.0] - 2026-02-02" in app
        assert "### Added\n\n- You can export a dance." in app
        assert "### Fixed\n\n- Export no longer drops titles." in app
        core = packages["core"]
        assert "## [0.2.0] - 2026-02-02" in core
        assert "Add export encoding." in core
        assert packages["rubric"] == RUBRIC and packages["server"] == SERVER

        try:
            compiler.compile_changelogs(
                app_changelog=(root / "app/CHANGELOG.md").read_text(encoding="utf-8"),
                package_changelogs=package_changelogs(root),
                fragments=entries,
                app_version="0.2.0",
                package_versions={"core": "0.2.0"},
                release_date="2026-02-31",
            )
        except compiler.FragmentError as error:
            assert "calendar date" in str(error)
        else:
            raise AssertionError("impossible release date was accepted")

        result = compiler.apply_release(
            root=root,
            fragments=entries,
            app_version="0.2.0",
            package_versions={"core": "0.2.0"},
            release_date="2026-02-02",
        )
        assert result.app_entries == 2 and result.core_entries == 1
        assert not list(fragments.glob("*.json"))
        assert "You can export a dance." in (root / "app/CHANGELOG.md").read_text(
            encoding="utf-8"
        )

        write_fragment(
            fragments,
            "102-beta-fix",
            {
                "id": "102-beta-fix",
                "user_visible": True,
                "app": {"fixed": ["A beta regression is fixed."]},
            },
        )
        beta, _ = compiler.compile_changelogs(
            app_changelog=(root / "app/CHANGELOG.md").read_text(encoding="utf-8"),
            package_changelogs=package_changelogs(root),
            fragments=compiler.load_fragments(fragments),
            app_version="0.2.0",
            package_versions={"core": None},
            release_date="2026-02-03",
        )
        assert beta.count("## [0.2.0]") == 1
        assert "A beta regression is fixed." in beta

        (root / "app/CHANGELOG.md").write_text(
            APP.replace("_Nothing yet._", "- A direct edit."), encoding="utf-8", newline="\n"
        )
        try:
            compiler.check_pending_state(root)
        except compiler.FragmentError as error:
            assert "changelog.d fragment" in str(error)
        else:
            raise AssertionError("direct Unreleased edit passed")

        for direct_content in ("Unexpected prose.", "### Unexpected heading"):
            (root / "app/CHANGELOG.md").write_text(
                APP.replace("_Nothing yet._", direct_content), encoding="utf-8", newline="\n"
            )
            try:
                compiler.check_pending_state(root)
            except compiler.FragmentError:
                pass
            else:
                raise AssertionError(f"direct content passed: {direct_content}")

        (root / "app/CHANGELOG.md").write_text(
            APP.replace("_Nothing yet._", "- A direct edit."), encoding="utf-8", newline="\n"
        )
        write_fragment(
            fragments,
            "103-write-guard",
            {
                "id": "103-write-guard",
                "user_visible": True,
                "app": {"fixed": ["A write guard is present."]},
            },
        )
        before = (root / "app/CHANGELOG.md").read_text(encoding="utf-8")
        try:
            compiler.apply_release(
                root=root,
                fragments=compiler.load_fragments(fragments),
                app_version="0.2.0",
                package_versions={"core": None},
                release_date="2026-02-03",
            )
        except compiler.FragmentError:
            pass
        else:
            raise AssertionError("write accepted a direct Unreleased edit")
        assert (root / "app/CHANGELOG.md").read_text(encoding="utf-8") == before
        assert (fragments / "103-write-guard.json").exists()
        (root / "app/CHANGELOG.md").write_text(APP, encoding="utf-8", newline="\n")
        before = (root / "app/CHANGELOG.md").read_text(encoding="utf-8")
        try:
            compiler.apply_release(
                root=root,
                fragments=compiler.load_fragments(fragments),
                app_version="0.2.1",
                package_versions={"core": None},
                release_date="2026-02-03",
            )
        except compiler.FragmentError as error:
            assert "app version" in str(error)
        else:
            raise AssertionError("write accepted a stale app version")
        assert (root / "app/CHANGELOG.md").read_text(encoding="utf-8") == before
        assert (fragments / "103-write-guard.json").exists()
    finally:
        temporary.cleanup()

    for name, create in (
        ("unexpected-extension", lambda directory: (directory / "note.txt").write_text("x")),
        ("nested-fragment", lambda directory: (directory / "nested").mkdir()),
        ("readme-directory", lambda directory: (directory / "README.md").mkdir()),
    ):
        temporary, root = fixture_repo()
        try:
            create(root / "changelog.d")
            try:
                compiler.load_fragments(root / "changelog.d")
            except compiler.FragmentError as error:
                assert "unexpected entries" in str(error)
            else:
                raise AssertionError(f"{name} passed")
        finally:
            temporary.cleanup()

    for name, contents in (
        ("mismatch", {"id": "other", "user_visible": True, "app": {"added": ["x"]}}),
        ("empty", {"id": "empty"}),
        ("unknown", {"id": "unknown", "user_visible": True, "app": {"security": ["x"]}}),
        ("blank-entry", {"id": "blank-entry", "user_visible": True, "app": {"added": [" "]}}),
        (
            "invisible-app",
            {
                "id": "invisible-app",
                "user_visible": False,
                "app": {"added": ["This must be user-visible."]},
            },
        ),
        (
            "multiline-entry",
            {
                "id": "multiline-entry",
                "user_visible": True,
                "app": {"added": ["A note\n\n### Injected heading"]},
            },
        ),
    ):
        temporary, root = fixture_repo()
        try:
            write_fragment(root / "changelog.d", name, contents)
            try:
                compiler.load_fragments(root / "changelog.d")
            except compiler.FragmentError:
                pass
            else:
                raise AssertionError(f"{name} fragment passed")
        finally:
            temporary.cleanup()

    for name, contents in (
        (
            "duplicate-top-level",
            '{"id":"duplicate-top-level","user_visible":true,'
            '"app":{"added":["first"]},"app":{"fixed":["second"]}}',
        ),
        (
            "duplicate-nested",
            '{"id":"duplicate-nested","user_visible":true,'
            '"app":{"added":["first"],"added":["second"]}}',
        ),
    ):
        temporary, root = fixture_repo()
        try:
            (root / "changelog.d" / f"{name}.json").write_text(contents, encoding="utf-8")
            try:
                compiler.load_fragments(root / "changelog.d")
            except compiler.FragmentError as error:
                assert "duplicate JSON key" in str(error)
            else:
                raise AssertionError(f"{name} fragment passed")
        finally:
            temporary.cleanup()

    temporary, root = fixture_repo()
    try:
        write_fragment(
            root / "changelog.d",
            "core-only",
            {
                "id": "core-only",
                "user_visible": False,
                "core": {"fixed": ["Fix parser state."]},
            },
        )
        entries = compiler.load_fragments(root / "changelog.d")
        try:
            compiler.compile_changelogs(
                app_changelog=APP,
                package_changelogs=PACKAGE_CHANGELOGS,
                fragments=entries,
                app_version="0.2.0",
                package_versions={"core": "0.2.0"},
                release_date="2026-02-02",
            )
        except compiler.FragmentError as error:
            assert "app entries" in str(error)
        else:
            raise AssertionError("core-only entries created an empty app release")
        try:
            compiler.compile_changelogs(
                app_changelog=APP,
                package_changelogs=PACKAGE_CHANGELOGS,
                fragments=entries,
                app_version="0.2.0",
                package_versions={"core": None},
                release_date="2026-02-02",
            )
        except compiler.FragmentError as error:
            assert "core version" in str(error)
        else:
            raise AssertionError("core entries accepted without a core version")
        try:
            compiler.compile_changelogs(
                app_changelog=APP,
                package_changelogs=PACKAGE_CHANGELOGS,
                fragments=entries,
                app_version="0.1.0",
                package_versions={"core": "0.1.0"},
                release_date="2026-02-02",
            )
        except compiler.FragmentError as error:
            assert "already has a changelog section" in str(error)
        else:
            raise AssertionError("core entries were merged into an existing version")
    finally:
        temporary.cleanup()

    # Every package is bumped and written, so the rollback has to restore each.
    temporary, root = fixture_repo(rubric_version="0.2.0", server_version="0.2.0")
    try:
        fragments = root / "changelog.d"
        for identifier, text in (
            ("100-first", "First entry."),
            ("101-second", "Second entry."),
        ):
            write_fragment(
                fragments,
                identifier,
                {
                    "id": identifier,
                    "user_visible": True,
                    "app": {"added": [text]},
                    **{audience: {"added": [text]} for audience in compiler.PACKAGE_AUDIENCES},
                },
            )
        original_app = (root / "app/CHANGELOG.md").read_bytes()
        original_packages = {
            package.audience: (root / package.changelog).read_bytes() for package in compiler.PACKAGES
        }
        original_fragments = {
            path.name: path.read_bytes() for path in fragments.glob("*.json")
        }
        unlink = Path.unlink

        def fail_second_fragment(path: Path, *args: object, **kwargs: object) -> None:
            if path.name == "101-second.json":
                raise OSError("simulated fragment deletion failure")
            unlink(path, *args, **kwargs)

        with mock.patch.object(Path, "unlink", fail_second_fragment):
            try:
                compiler.apply_release(
                    root=root,
                    fragments=compiler.load_fragments(fragments),
                    app_version="0.2.0",
                    package_versions={audience: "0.2.0" for audience in compiler.PACKAGE_AUDIENCES},
                    release_date="2026-02-02",
                )
            except compiler.FragmentError as error:
                assert "rolled back" in str(error)
            else:
                raise AssertionError("fragment deletion failure was accepted")
        assert (root / "app/CHANGELOG.md").read_bytes() == original_app
        assert {
            package.audience: (root / package.changelog).read_bytes() for package in compiler.PACKAGES
        } == original_packages
        assert {
            path.name: path.read_bytes() for path in fragments.glob("*.json")
        } == original_fragments
    finally:
        temporary.cleanup()


def expect_error(fn, needle: str, what: str) -> None:
    try:
        fn()
    except compiler.FragmentError as error:
        assert needle in str(error), f"{what}: wrong message: {error}"
    else:
        raise AssertionError(f"{what}: accepted")


def package_version_cases() -> None:
    """Each package's version bumps if and only if pending fragments carry its entries."""
    for package in compiler.PACKAGES:
        audience = package.audience
        what = f"{audience}: "

        def repo(version: str) -> tuple[tempfile.TemporaryDirectory[str], Path]:
            # Every other package stays unbumped at 0.1.0, which its changelog records.
            versions = {"core_version": "0.1.0", "rubric_version": "0.1.0", "server_version": "0.1.0"}
            versions[f"{audience}_version"] = version
            return fixture_repo(**versions)

        entry = {
            "id": f"200-{audience}",
            "user_visible": False,
            audience: {"added": [f"Add a {audience} codec."]},
        }
        app_entry = {"id": "201-app", "user_visible": True, "app": {"fixed": ["A bug is fixed."]}}

        # A bump with no entry to record: refused, by version, at both PR and write time.
        temporary, root = repo("0.2.0")
        try:
            write_fragment(root / "changelog.d", "201-app", app_entry)
            fragments = compiler.load_fragments(root / "changelog.d")
            expect_error(
                lambda: compiler.check_package_versions_recorded(root, fragments),
                f"no pending fragment has a {audience} entry", what + "bumped, no entry (check)",
            )
            assert compiler.main(["--root", str(root), "--check"]) == 1, what + "--check accepted a bump with no entry"
            expect_error(
                lambda: compiler.apply_release(
                    root=root, fragments=fragments, app_version="0.2.0",
                    package_versions={}, release_date="2026-02-02",
                ),
                "has no [0.2.0] section", what + "bumped, no entry (write)",
            )
            assert (root / "changelog.d/201-app.json").exists(), what + "a refused write consumed a fragment"
            # The number is the maintainer's: a different bumped number is refused the same way.
            (root / package.pubspec).write_text(f"name: {audience}\nversion: 9.9.9\n", encoding="utf-8")
            expect_error(
                lambda: compiler.check_package_versions_recorded(root, fragments),
                "9.9.9", what + "any bumped number",
            )
        finally:
            temporary.cleanup()

        # The same bump with its entry pending: allowed, whatever the number is.
        temporary, root = repo("0.2.0")
        try:
            write_fragment(root / "changelog.d", entry["id"], entry)
            compiler.check_package_versions_recorded(root, compiler.load_fragments(root / "changelog.d"))
            assert compiler.main(["--root", str(root), "--check"]) == 0, what + "bump with its entry refused"
        finally:
            temporary.cleanup()

        # Unbumped (its section exists), with and without app-only entries: allowed.
        temporary, root = repo("0.1.0")
        try:
            compiler.check_package_versions_recorded(root, [])
            write_fragment(root / "changelog.d", "201-app", app_entry)
            compiler.check_package_versions_recorded(root, compiler.load_fragments(root / "changelog.d"))
            assert compiler.main(["--root", str(root), "--check"]) == 0
        finally:
            temporary.cleanup()

        # A suffixed version can never have a section; the message says why.
        temporary, root = repo("0.2.0-dev")
        try:
            expect_error(
                lambda: compiler.check_package_versions_recorded(root, []),
                "bare X.Y.Z", what + "suffixed version",
            )
        finally:
            temporary.cleanup()

        # An unreadable pubspec is an error, not a pass.
        temporary, root = repo("0.1.0")
        try:
            (root / package.pubspec).write_text(f"name: {audience}\n", encoding="utf-8")
            expect_error(
                lambda: compiler.check_package_versions_recorded(root, []),
                "no version field", what + "no version",
            )
        finally:
            temporary.cleanup()

        # Entries need a version passed to --write, matching the pubspec, and a new section.
        temporary, root = repo("0.1.0")
        try:
            write_fragment(root / "changelog.d", entry["id"], entry)
            write_fragment(root / "changelog.d", "201-app", app_entry)
            fragments = compiler.load_fragments(root / "changelog.d")
            expect_error(
                lambda: compiler.apply_release(
                    root=root, fragments=fragments, app_version="0.2.0",
                    package_versions={audience: "0.2.0"}, release_date="2026-02-02",
                ),
                f"{audience} version must match", what + "version differs from pubspec",
            )
            assert len(list((root / "changelog.d").glob("*.json"))) == 2, what + "a refused write consumed a fragment"
            expect_error(
                lambda: compiler.compile_changelogs(
                    app_changelog=APP, package_changelogs=PACKAGE_CHANGELOGS, fragments=fragments,
                    app_version="0.2.0", package_versions={}, release_date="2026-02-02",
                ),
                f"a valid {audience} version is required", what + "entries without a version",
            )
            expect_error(
                lambda: compiler.compile_changelogs(
                    app_changelog=APP, package_changelogs=PACKAGE_CHANGELOGS, fragments=fragments,
                    app_version="0.2.0", package_versions={audience: "0.1.0"}, release_date="2026-02-02",
                ),
                "already has a changelog section", what + "entries merged into an existing version",
            )
        finally:
            temporary.cleanup()

        # The full write: only this package's changelog gains a section, from its own audience.
        temporary, root = repo("0.2.0")
        try:
            write_fragment(root / "changelog.d", entry["id"], entry)
            write_fragment(root / "changelog.d", "201-app", app_entry)
            before = package_changelogs(root)
            assert compiler.main([
                "--root", str(root), "--write", "--app-version", "0.2.0",
                package.option, "0.2.0", "--date", "2026-02-02",
            ]) == 0, what + "--write failed"
            after = package_changelogs(root)
            assert "## [0.2.0] - 2026-02-02\n\n### Added\n\n- Add a " + audience + " codec." in after[audience], after[audience]
            for other in compiler.PACKAGE_AUDIENCES:
                if other != audience:
                    assert after[other] == before[other], f"{what}{other} changed"
            app = (root / "app/CHANGELOG.md").read_text(encoding="utf-8")
            assert f"{audience} codec" not in app, what + "a package entry reached the app notes"
            assert not list((root / "changelog.d").glob("*.json")), what + "fragments not consumed"
        finally:
            temporary.cleanup()

        # A direct edit to this package's [Unreleased] is refused like the app's.
        temporary, root = repo("0.1.0")
        try:
            (root / package.changelog).write_text(
                PACKAGE_CHANGELOGS[audience].replace("_Nothing yet._", "- A direct edit."),
                encoding="utf-8", newline="\n",
            )
            expect_error(
                lambda: compiler.check_pending_state(root),
                f"{package.changelog}: [Unreleased] is release-managed", what + "direct Unreleased edit",
            )
        finally:
            temporary.cleanup()

        # A package changelog without the marker is not release-managed yet.
        temporary, root = repo("0.1.0")
        try:
            (root / package.changelog).write_text(
                PACKAGE_CHANGELOGS[audience].removeprefix(compiler.MARKER + "\n"),
                encoding="utf-8", newline="\n",
            )
            expect_error(
                lambda: compiler.check_pending_state(root),
                "missing release-managed marker", what + "unmarked changelog",
            )
        finally:
            temporary.cleanup()


def package_table_cases() -> None:
    """The real paths: a package dropped from the table would skip every case above."""
    assert {
        package.audience: (str(package.changelog), str(package.pubspec)) for package in compiler.PACKAGES
    } == {
        "core": ("packages/compendium_core/CHANGELOG.md", "packages/compendium_core/pubspec.yaml"),
        "rubric": ("packages/compendium_rubric/CHANGELOG.md", "packages/compendium_rubric/pubspec.yaml"),
        "server": ("server/CHANGELOG.md", "server/pubspec.yaml"),
    }


def audience_cases() -> None:
    """A package-only fragment is internal; an unknown audience is refused."""
    temporary, root = fixture_repo(core_version="0.1.0")
    try:
        for identifier, contents in (
            ("server-only", {"id": "server-only", "user_visible": False, "server": {"fixed": ["x"]}}),
            ("rubric-only", {"id": "rubric-only", "user_visible": False, "rubric": {"changed": ["x"]}}),
        ):
            write_fragment(root / "changelog.d", identifier, contents)
        loaded = compiler.load_fragments(root / "changelog.d")
        assert [fragment.package("rubric") for fragment in loaded] == [{"changed": ("x",)}, {}]
        assert [fragment.package("server") for fragment in loaded] == [{}, {"fixed": ("x",)}]
    finally:
        temporary.cleanup()
    for name, contents in (
        ("unknown-audience", {"id": "unknown-audience", "user_visible": False, "athenaeum": {"fixed": ["x"]}}),
        ("server-data-migrations", {"id": "server-data-migrations", "user_visible": False, "server": {"data_migrations": ["x"]}}),
        ("server-visible-no-app", {"id": "server-visible-no-app", "user_visible": True, "server": {"fixed": ["x"]}}),
        ("rubric-empty", {"id": "rubric-empty", "user_visible": False, "rubric": {}}),
    ):
        temporary, root = fixture_repo(core_version="0.1.0")
        try:
            write_fragment(root / "changelog.d", name, contents)
            try:
                compiler.load_fragments(root / "changelog.d")
            except compiler.FragmentError:
                pass
            else:
                raise AssertionError(f"{name} fragment passed")
        finally:
            temporary.cleanup()


if __name__ == "__main__":
    cases()
    package_table_cases()
    package_version_cases()
    audience_cases()
    print("OK: changelog fragment compiler tests passed")
