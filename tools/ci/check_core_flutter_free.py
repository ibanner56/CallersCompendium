#!/usr/bin/env python3
"""Guard the pure-Dart packages' resolved graphs and source directives against Flutter.

compendium_core is Flutter-free by ADR-001. compendium_rubric is pure Dart by
ADR-008 §1.5, and the app depends on it, so the same guard covers it: a
Flutter dependency there would reach the domain layer by the back door.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
CORE = "compendium_core"
RUBRIC = "compendium_rubric"
# Each guarded package, with its directory from the repository root.
GUARDED = {
    CORE: Path("packages") / "compendium_core",
    RUBRIC: Path("packages") / "compendium_rubric",
}
FORBIDDEN = {
    "flutter",
    "flutter_test",
    "flutter_localizations",
    "flutter_web_plugins",
    "flutter_driver",
    "sky_engine",
}
_BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.DOTALL)
_LINE_COMMENT = re.compile(r"//.*")
_DIRECTIVE = re.compile(
    r"""^[ \t]*(?:import|export)[ \t]+(['"])package:(flutter[\w]*)/"""
    r"""[^'"\n]*\1[^;\n]*;""",
    re.MULTILINE,
)


def comment_free(source: str) -> str:
    """Remove comments before recognizing actual Dart import/export directives."""
    return _LINE_COMMENT.sub("", _BLOCK_COMMENT.sub("", source))


def reachable_packages(graph: dict[str, object], root_package: str = CORE) -> set[str]:
    raw_packages = graph.get("packages")
    if not isinstance(raw_packages, list):
        raise ValueError("guard could not find a 'packages' list in the package graph")

    packages = {
        package["name"]: package
        for package in raw_packages
        if isinstance(package, dict) and isinstance(package.get("name"), str)
    }
    if root_package not in packages:
        raise ValueError(f"guard could not find '{root_package}' in the package graph")
    seen: set[str] = set()
    stack = [root_package]
    while stack:
        name = stack.pop()
        if name in seen:
            continue
        seen.add(name)
        dependencies = packages.get(name, {}).get("dependencies", [])
        if isinstance(dependencies, list):
            stack.extend(dep for dep in dependencies if isinstance(dep, str))
    seen.discard(root_package)
    return seen


def source_failures(package_dir: Path) -> tuple[list[str], int]:
    failures: list[str] = []
    scanned = 0
    for subdirectory in ("lib", "bin", "tool", "test", "benchmark"):
        directory = package_dir / subdirectory
        if not directory.is_dir():
            continue
        for dart in directory.rglob("*.dart"):
            scanned += 1
            source = comment_free(dart.read_text(encoding="utf-8"))
            for match in _DIRECTIVE.finditer(source):
                failures.append(
                    f"{dart}: imports package:{match.group(2)} (ADR-001, ADR-008)"
                )
    return failures, scanned


def run(root: Path = REPO_ROOT) -> int:
    result = subprocess.run(
        # which() applies PATHEXT, so Windows resolves the dart.bat shim.
        [shutil.which("dart") or "dart", "pub", "deps", "--json"],
        cwd=root,
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode:
        return result.returncode
    try:
        graph = json.loads(result.stdout)
        reachable = {
            package: reachable_packages(graph, package) for package in GUARDED
        }
    except (json.JSONDecodeError, TypeError, ValueError) as error:
        print(f"::error::{error}")
        return 2

    failures: list[str] = []
    scanned = 0
    for package, directory in GUARDED.items():
        forbidden = sorted(reachable[package] & FORBIDDEN)
        if forbidden:
            failures.append(
                f"transitive Flutter dependency reachable from {package}: "
                + ", ".join(forbidden)
            )
        directives, count = source_failures(root / directory)
        failures.extend(directives)
        scanned += count
    if failures:
        for failure in failures:
            print(f"::error::{failure}")
        return 1
    print(
        f"OK: {', '.join(GUARDED)} are Flutter-free (checked "
        + ", ".join(f"{len(reachable[package])} resolved deps of {package}" for package in GUARDED)
        + f", and {scanned} Dart files)."
    )
    return 0

if __name__ == "__main__":
    sys.exit(run())
