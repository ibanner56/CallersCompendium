#!/usr/bin/env python3
"""Validate and compile pending JSON changelog fragments into release history.

Normal pull requests add one file to ``changelog.d`` rather than concurrently
editing a compiled CHANGELOG. A release invocation validates every fragment,
builds every output file in memory, writes them, and only then removes the
consumed fragments.

A fragment has an ``app`` audience -- the published release notes -- and one
audience per versioned package in ``PACKAGES``: ``core``
(``packages/compendium_core``), ``rubric`` (``packages/compendium_rubric``) and
``server`` (``server``). Each package has its own CHANGELOG and its own
``pubspec.yaml`` version, independent of the app's, and is bumped if and only if
pending fragments carry entries for it.

Usage:
    compile_changelog_fragments.py --check
    compile_changelog_fragments.py --app-version X.Y.Z --date YYYY-MM-DD --write
    compile_changelog_fragments.py --app-version X.Y.Z [--core-version X.Y.Z] \
        [--rubric-version X.Y.Z] [--server-version X.Y.Z] --date YYYY-MM-DD --write
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from datetime import date
from pathlib import Path

APP_PATH = Path("app/CHANGELOG.md")
APP_PUBSPEC_PATH = Path("app/pubspec.yaml")
FRAGMENTS_PATH = Path("changelog.d")
MARKER = "<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->"
CATEGORIES = ("added", "changed", "fixed", "removed")
APP_CATEGORIES = (*CATEGORIES, "data_migrations")
CATEGORY_HEADINGS = {
    "added": "Added",
    "changed": "Changed",
    "fixed": "Fixed",
    "removed": "Removed",
    "data_migrations": "Data / Migrations",
}
VERSION = re.compile(r"^(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)$")
DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
SECTION = re.compile(r"^## \[(?P<version>[^\]]+)\](?: - \d{4}-\d{2}-\d{2})?$", re.MULTILINE)
CATEGORY = re.compile(r"^### (?P<category>.+?)\s*$", re.MULTILINE)


@dataclass(frozen=True)
class Package:
    """A versioned package whose CHANGELOG is compiled from its own audience."""

    audience: str
    changelog: Path
    pubspec: Path

    @property
    def option(self) -> str:
        return f"--{self.audience}-version"


PACKAGES = (
    Package("core", Path("packages/compendium_core/CHANGELOG.md"), Path("packages/compendium_core/pubspec.yaml")),
    Package("rubric", Path("packages/compendium_rubric/CHANGELOG.md"), Path("packages/compendium_rubric/pubspec.yaml")),
    Package("server", Path("server/CHANGELOG.md"), Path("server/pubspec.yaml")),
)
PACKAGE_AUDIENCES = tuple(package.audience for package in PACKAGES)


class FragmentError(ValueError):
    """A fragment or compilation input violates the release-note contract."""


def _reject_duplicate_keys(pairs: list[tuple[str, object]]) -> dict[str, object]:
    data: dict[str, object] = {}
    for key, value in pairs:
        if key in data:
            raise ValueError(f"duplicate JSON key {key!r}")
        data[key] = value
    return data


@dataclass(frozen=True)
class Fragment:
    identifier: str
    user_visible: bool
    app: dict[str, tuple[str, ...]]
    packages: dict[str, dict[str, tuple[str, ...]]] = field(default_factory=dict)

    @property
    def core(self) -> dict[str, tuple[str, ...]]:
        return self.package("core")

    def package(self, audience: str) -> dict[str, tuple[str, ...]]:
        return self.packages.get(audience, {})


@dataclass(frozen=True)
class ApplyResult:
    app_entries: int
    package_entries: dict[str, int]
    consumed_fragments: int

    @property
    def core_entries(self) -> int:
        return self.package_entries.get("core", 0)


def _entries(value: object, *, identifier: str, audience: str, category: str) -> tuple[str, ...]:
    if not isinstance(value, list) or not value:
        raise FragmentError(f"{identifier}: {audience}.{category} must be a non-empty array")
    if not all(
        isinstance(item, str)
        and item.strip()
        and item.splitlines() == [item]
        for item in value
    ):
        raise FragmentError(
            f"{identifier}: {audience}.{category} entries must be non-empty single-line strings"
        )
    return tuple(item.strip() for item in value)


def _audience(
    value: object, *, identifier: str, audience: str, allowed: tuple[str, ...]
) -> dict[str, tuple[str, ...]]:
    if value is None:
        return {}
    if not isinstance(value, dict) or not value:
        raise FragmentError(f"{identifier}: {audience} must be a non-empty object")
    unknown = set(value) - set(allowed)
    if unknown:
        raise FragmentError(f"{identifier}: unknown {audience} categories: {', '.join(sorted(unknown))}")
    return {
        category: _entries(
            entries, identifier=identifier, audience=audience, category=category
        )
        for category, entries in value.items()
    }


def load_fragments(directory: Path) -> list[Fragment]:
    """Load, fully validate, and return fragments in deterministic ID order."""
    fragments: list[Fragment] = []
    seen: set[str] = set()
    allowed_keys = {"id", "user_visible", "app", *PACKAGE_AUDIENCES}
    for path in fragment_paths(directory):
        try:
            data = json.loads(
                path.read_text(encoding="utf-8"), object_pairs_hook=_reject_duplicate_keys
            )
        except (OSError, ValueError) as error:
            raise FragmentError(f"{path}: invalid JSON: {error}") from error
        if not isinstance(data, dict):
            raise FragmentError(f"{path}: fragment must be a JSON object")
        if set(data) - allowed_keys:
            raise FragmentError(
                f"{path}: only id, user_visible, app, and {', '.join(PACKAGE_AUDIENCES)} are allowed"
            )
        identifier = data.get("id")
        if not isinstance(identifier, str) or not re.fullmatch(r"[a-z0-9][a-z0-9-]*", identifier):
            raise FragmentError(f"{path}: id must be lowercase letters, digits, and hyphens")
        if identifier != path.stem:
            raise FragmentError(f"{path}: id {identifier!r} must match filename {path.stem!r}")
        if identifier in seen:
            raise FragmentError(f"duplicate fragment id: {identifier}")
        seen.add(identifier)
        user_visible = data.get("user_visible")
        if not isinstance(user_visible, bool):
            raise FragmentError(f"{identifier}: user_visible must be a boolean")
        app = _audience(data.get("app"), identifier=identifier, audience="app", allowed=APP_CATEGORIES)
        packages = {
            audience: entries
            for audience in PACKAGE_AUDIENCES
            if (
                entries := _audience(
                    data.get(audience), identifier=identifier, audience=audience, allowed=CATEGORIES
                )
            )
        }
        if not app and not packages:
            raise FragmentError(
                f"{identifier}: add an app or {' or '.join(PACKAGE_AUDIENCES)} entry"
            )
        if user_visible and not app:
            raise FragmentError(f"{identifier}: user-visible changes require an app entry")
        if not user_visible and app:
            raise FragmentError(f"{identifier}: non-user-visible changes cannot have an app entry")
        fragments.append(
            Fragment(identifier=identifier, user_visible=user_visible, app=app, packages=packages)
        )
    return fragments


def fragment_paths(directory: Path) -> list[Path]:
    """Return every fragment path, rejecting entries the compiler would ignore."""
    if not directory.is_dir():
        raise FragmentError(f"fragment directory not found: {directory}")
    paths = sorted(directory.iterdir())
    unexpected = [
        path.name
        for path in paths
        if not path.is_file() or (path.name != "README.md" and path.suffix != ".json")
    ]
    if unexpected:
        raise FragmentError(
            f"{directory}: unexpected entries; use only JSON fragments and README.md: "
            + ", ".join(unexpected)
        )
    return [path for path in paths if path.suffix == ".json"]


def _require_managed(changelog: str, path: Path) -> None:
    if not changelog.startswith(MARKER + "\n"):
        raise FragmentError(f"{path}: missing release-managed marker")


def _unreleased_has_content(changelog: str) -> bool:
    start = changelog.find("## [Unreleased]")
    if start < 0:
        raise FragmentError("compiled changelog has no [Unreleased] compatibility section")
    end = changelog.find("\n## ", start + len("## [Unreleased]"))
    section = changelog[start : len(changelog) if end < 0 else end]
    return section.removeprefix("## [Unreleased]").strip() not in {"", "_Nothing yet._"}


def check_pending_state(root: Path) -> None:
    """Reject direct contributor writes to any compiled compatibility section."""
    for relative_path in (APP_PATH, *(package.changelog for package in PACKAGES)):
        path = root / relative_path
        try:
            changelog = path.read_text(encoding="utf-8")
        except OSError as error:
            raise FragmentError(f"could not read {relative_path}: {error}") from error
        _require_managed(changelog, relative_path)
        if _unreleased_has_content(changelog):
            raise FragmentError(
                f"{relative_path}: [Unreleased] is release-managed; add a changelog.d fragment instead"
            )


def _has_entries(fragments: list[Fragment], audience: str) -> bool:
    return any(item for fragment in fragments for item in fragment.package(audience).values())


def _entry_count(fragments: list[Fragment], audience: str) -> int:
    return sum(len(item) for fragment in fragments for item in fragment.package(audience).values())


def check_package_versions_recorded(root: Path, fragments: list[Fragment]) -> None:
    """Refuse a package version that has no changelog section and no entry to make one.

    Each package in ``PACKAGES`` bumps if and only if pending fragments carry
    entries in its audience. The "if" half is enforced when release prep writes
    (``apply_release``); this is the "only if" half: with no pending entry for a
    package, its pubspec version is a record of a release that already
    happened, so its section must already exist. A bump with nothing to record
    fails here, by version. The number itself is the maintainer's choice and is
    never judged.
    """
    for package in PACKAGES:
        if _has_entries(fragments, package.audience):
            continue
        version = _pubspec_version(root / package.pubspec)
        try:
            changelog = (root / package.changelog).read_text(encoding="utf-8")
        except OSError as error:
            raise FragmentError(f"could not read {package.changelog}: {error}") from error
        if _section_bounds(changelog, version) is None:
            suffix_hint = (
                ""
                if VERSION.fullmatch(version)
                else f" ({package.audience}'s pubspec version must be a bare X.Y.Z, with no prerelease suffix or build metadata)"
            )
            raise FragmentError(
                f"{package.pubspec} is {version}{suffix_hint} but {package.changelog} has no "
                f"[{version}] section and no pending fragment has a {package.audience} entry: "
                f"a {package.audience} version bump needs a {package.audience} entry to record. "
                f"Revert the bump, or add the {package.audience} entry that justifies it (the "
                "version number is the maintainer's choice)."
            )


def _section_bounds(changelog: str, version: str) -> tuple[int, int] | None:
    matches = list(SECTION.finditer(changelog))
    selected = [match for match in matches if match.group("version") == version]
    if len(selected) > 1:
        raise FragmentError(f"compiled changelog has duplicate [{version}] sections")
    if not selected:
        return None
    start = selected[0].start()
    following = next((match.start() for match in matches if match.start() > start), len(changelog))
    return start, following


def _render_entries(entries: dict[str, list[str]], categories: tuple[str, ...]) -> str:
    blocks = []
    for category in categories:
        values = entries.get(category, [])
        if values:
            blocks.append(
                f"### {CATEGORY_HEADINGS[category]}\n\n"
                + "".join(f"- {value}\n" for value in values).rstrip()
            )
    return "\n\n".join(blocks)


def _merge_section(existing: str | None, *, version: str, date: str, entries: dict[str, list[str]], categories: tuple[str, ...]) -> str:
    heading = f"## [{version}] - {date}"
    if existing is None:
        body = _render_entries(entries, categories)
        return f"{heading}\n\n{body}\n" if body else f"{heading}\n"

    lines = existing.splitlines()
    if not lines:
        raise FragmentError(f"compiled changelog has empty [{version}] section")
    body = "\n".join(lines[1:]).strip()
    existing_categories = [match.group("category") for match in CATEGORY.finditer(body)]
    if len(existing_categories) != len(set(existing_categories)):
        raise FragmentError(f"compiled changelog has repeated category in [{version}]")
    merged = body
    matches = list(CATEGORY.finditer(merged))
    locations = {match.group("category"): index for index, match in enumerate(matches)}
    missing: dict[str, list[str]] = {}
    # Work backwards so inserting after a category does not invalidate the
    # offsets of an earlier category.
    for category in reversed(categories):
        values = entries.get(category, [])
        category_heading = CATEGORY_HEADINGS[category]
        if not values:
            continue
        index = locations.get(category_heading)
        if index is None:
            missing[category] = values
            continue
        start = matches[index].end()
        end = matches[index + 1].start() if index + 1 < len(matches) else len(merged)
        addition = "".join(f"- {value}\n" for value in values).rstrip()
        existing_block = merged[start:end].rstrip()
        merged = f"{merged[:start]}{existing_block}\n{addition}\n\n{merged[end:]}".rstrip()
    appended = _render_entries(missing, categories)
    if appended:
        merged = f"{merged}\n\n{appended}".strip()
    return f"{heading}\n\n{merged}\n" if merged else f"{heading}\n"


def _replace_or_insert(changelog: str, *, version: str, date: str, entries: dict[str, list[str]], categories: tuple[str, ...]) -> str:
    bounds = _section_bounds(changelog, version)
    if bounds is None:
        marker = "## [Unreleased]"
        position = changelog.find(marker)
        if position < 0:
            raise FragmentError("compiled changelog has no [Unreleased] compatibility section")
        next_section = changelog.find("\n## ", position + len(marker))
        insertion = len(changelog) if next_section < 0 else next_section + 1
        section = _merge_section(None, version=version, date=date, entries=entries, categories=categories)
        return changelog[:insertion] + section + "\n" + changelog[insertion:]
    start, end = bounds
    section = _merge_section(
        changelog[start:end], version=version, date=date, entries=entries, categories=categories
    )
    return changelog[:start] + section + "\n" + changelog[end:]


def _pubspec_version(path: Path) -> str:
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as error:
        raise FragmentError(f"could not read pubspec: {error}") from error
    match = re.search(r"^version:\s*([^\s#]+)\s*$", text, re.MULTILINE)
    if match is None:
        raise FragmentError(f"{path}: no version field")
    return match.group(1)


def _collect_app(fragments: list[Fragment]) -> dict[str, list[str]]:
    result: dict[str, list[str]] = {category: [] for category in APP_CATEGORIES}
    for fragment in fragments:
        for category, entries in fragment.app.items():
            result[category].extend(entries)
    return result


def _collect_package(fragments: list[Fragment], audience: str) -> dict[str, list[str]]:
    result: dict[str, list[str]] = {category: [] for category in CATEGORIES}
    for fragment in fragments:
        for category, entries in fragment.package(audience).items():
            result[category].extend(entries)
    return result


def compile_changelogs(
    *,
    app_changelog: str,
    package_changelogs: dict[str, str],
    fragments: list[Fragment],
    app_version: str,
    package_versions: dict[str, str | None],
    release_date: str,
) -> tuple[str, dict[str, str]]:
    """Return every release-managed changelog without changing files.

    ``package_changelogs`` and the returned mapping are keyed by audience
    (``core``, ``rubric``, ``server``); a package with no pending entries is
    returned unchanged.
    """
    if not VERSION.fullmatch(app_version) or not DATE.fullmatch(release_date):
        raise FragmentError("app version must be X.Y.Z and date must be YYYY-MM-DD")
    try:
        date.fromisoformat(release_date)
    except ValueError as error:
        raise FragmentError("release date must be a valid calendar date") from error
    _require_managed(app_changelog, APP_PATH)
    for package in PACKAGES:
        _require_managed(package_changelogs[package.audience], package.changelog)
    app_entries = _collect_app(fragments)
    package_results: dict[str, str] = {}
    for package in PACKAGES:
        changelog = package_changelogs[package.audience]
        entries = _collect_package(fragments, package.audience)
        if not any(entries.values()):
            package_results[package.audience] = changelog
            continue
        version = package_versions.get(package.audience)
        if version is None or not VERSION.fullmatch(version):
            raise FragmentError(
                f"a valid {package.audience} version is required when pending "
                f"{package.audience} entries exist ({package.option})"
            )
        if _section_bounds(changelog, version) is not None:
            raise FragmentError(
                f"{package.audience} version already has a changelog section; choose a new version"
            )
        package_results[package.audience] = _replace_or_insert(
            changelog, version=version, date=release_date, entries=entries, categories=CATEGORIES
        )
    if not any(app_entries.values()) and _section_bounds(app_changelog, app_version) is None:
        raise FragmentError("a new app release section requires app entries")
    app_result = _replace_or_insert(
        app_changelog, version=app_version, date=release_date, entries=app_entries, categories=APP_CATEGORIES
    )
    return app_result, package_results


def apply_release(
    *,
    root: Path,
    fragments: list[Fragment],
    app_version: str,
    package_versions: dict[str, str | None],
    release_date: str,
) -> ApplyResult:
    """Compile after all inputs validate, then consume the fragments."""
    unknown = set(package_versions) - set(PACKAGE_AUDIENCES)
    if unknown:
        raise FragmentError(f"unknown packages: {', '.join(sorted(unknown))}")
    app_path = root / APP_PATH
    package_paths = {package.audience: root / package.changelog for package in PACKAGES}
    check_pending_state(root)
    check_package_versions_recorded(root, fragments)
    if _pubspec_version(root / APP_PUBSPEC_PATH) != app_version:
        raise FragmentError("app version must match app/pubspec.yaml before compilation")
    for package in PACKAGES:
        if _has_entries(fragments, package.audience) and _pubspec_version(
            root / package.pubspec
        ) != package_versions.get(package.audience):
            raise FragmentError(
                f"{package.audience} version must match {package.pubspec} before compilation"
            )
    fragment_paths_to_consume = [
        root / FRAGMENTS_PATH / f"{fragment.identifier}.json" for fragment in fragments
    ]
    changelog_paths = [app_path, *package_paths.values()]
    original_files = {
        **{path: path.read_bytes() for path in changelog_paths},
        **{path: path.read_bytes() for path in fragment_paths_to_consume},
    }
    app, packages = compile_changelogs(
        app_changelog=original_files[app_path].decode("utf-8"),
        package_changelogs={
            audience: original_files[path].decode("utf-8") for audience, path in package_paths.items()
        },
        fragments=fragments,
        app_version=app_version,
        package_versions=package_versions,
        release_date=release_date,
    )
    outputs = {app_path: app, **{package_paths[audience]: text for audience, text in packages.items()}}
    temporaries = {path: path.with_suffix(".md.tmp") for path in outputs}
    try:
        for path, text in outputs.items():
            temporaries[path].write_text(text, encoding="utf-8")
        for path in outputs:
            temporaries[path].replace(path)
        for path in fragment_paths_to_consume:
            path.unlink()
    except OSError as error:
        rollback_errors: list[OSError] = []
        for path, contents in original_files.items():
            try:
                path.write_bytes(contents)
            except OSError as rollback_error:
                rollback_errors.append(rollback_error)
        if rollback_errors:
            details = "; ".join(str(item) for item in rollback_errors)
            raise FragmentError(f"release failed and rollback failed: {details}") from error
        raise FragmentError(f"release failed; all changes rolled back: {error}") from error
    finally:
        for temporary in temporaries.values():
            if temporary.exists():
                temporary.unlink()
    return ApplyResult(
        app_entries=sum(len(item) for fragment in fragments for item in fragment.app.values()),
        package_entries={audience: _entry_count(fragments, audience) for audience in PACKAGE_AUDIENCES},
        consumed_fragments=len(fragments),
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--check", action="store_true", help="validate fragments without writing")
    parser.add_argument("--write", action="store_true", help="compile and consume all pending fragments")
    parser.add_argument("--app-version")
    for package in PACKAGES:
        parser.add_argument(
            package.option,
            dest=f"{package.audience}_version",
            help=f"new {package.pubspec.parent} version; required when {package.audience} entries are pending",
        )
    parser.add_argument("--date", dest="release_date")
    args = parser.parse_args(argv)
    if args.check == args.write:
        parser.error("specify exactly one of --check or --write")
    try:
        fragments = load_fragments(args.root / FRAGMENTS_PATH)
        if args.check:
            check_pending_state(args.root)
            check_package_versions_recorded(args.root, fragments)
            print(f"OK: {len(fragments)} changelog fragment(s) are valid.")
            return 0
        if not args.app_version or not args.release_date:
            raise FragmentError("--write requires --app-version and --date")
        result = apply_release(
            root=args.root,
            fragments=fragments,
            app_version=args.app_version,
            package_versions={
                package.audience: getattr(args, f"{package.audience}_version") for package in PACKAGES
            },
            release_date=args.release_date,
        )
    except (OSError, FragmentError) as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    counts = ", ".join(f"{result.package_entries[audience]} {audience}" for audience in PACKAGE_AUDIENCES)
    print(
        f"OK: compiled {result.app_entries} app, {counts} entries; "
        f"consumed {result.consumed_fragments} fragment(s)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
