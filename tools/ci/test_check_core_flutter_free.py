#!/usr/bin/env python3
"""Offline tests for the Flutter-free guard on compendium_core and compendium_rubric."""

from __future__ import annotations

import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from check_core_flutter_free import (  # noqa: E402
    GUARDED,
    comment_free,
    reachable_packages,
    source_failures,
)


def test_dependency_closure_reaches_transitive_flutter() -> None:
    graph = {
        "packages": [
            {"name": "compendium_core", "dependencies": ["middle"]},
            {"name": "middle", "dependencies": ["flutter"]},
            {"name": "flutter", "dependencies": []},
        ],
    }
    assert reachable_packages(graph) == {"middle", "flutter"}


def test_closure_is_walked_from_each_guarded_package() -> None:
    graph = {
        "packages": [
            {"name": "compendium_core", "dependencies": ["collection"]},
            {"name": "compendium_rubric", "dependencies": ["compendium_core", "bad"]},
            {"name": "collection", "dependencies": []},
            {"name": "bad", "dependencies": ["flutter"]},
            {"name": "flutter", "dependencies": []},
        ],
    }
    assert reachable_packages(graph, "compendium_core") == {"collection"}
    assert reachable_packages(graph, "compendium_rubric") == {
        "compendium_core",
        "collection",
        "bad",
        "flutter",
    }


def test_rubric_is_guarded_beside_core() -> None:
    assert GUARDED == {
        "compendium_core": Path("packages") / "compendium_core",
        "compendium_rubric": Path("packages") / "compendium_rubric",
    }


def test_bin_and_tool_directives_are_scanned() -> None:
    with tempfile.TemporaryDirectory() as temporary:
        package = Path(temporary)
        for name in ("bin", "tool"):
            (package / name).mkdir()
            (package / name / "main.dart").write_text(
                "import 'package:flutter/foundation.dart';\n", encoding="utf-8"
            )
        failures, scanned = source_failures(package)
    assert scanned == 2
    assert len(failures) == 2


def test_comments_do_not_become_directives() -> None:
    source = (
        "// import 'package:flutter/widgets.dart';\n"
        "/* export 'package:flutter/services.dart'; */\n"
        "import 'package:collection/collection.dart';\n"
    )
    assert "package:flutter" not in comment_free(source)


def test_actual_directive_fails_after_comment_stripping() -> None:
    with tempfile.TemporaryDirectory() as temporary:
        core = Path(temporary)
        library = core / "lib"
        library.mkdir()
        (library / "core.dart").write_text(
            "// import 'package:flutter/widgets.dart';\n"
            "export 'package:flutter/widgets.dart';\n",
            encoding="utf-8",
        )
        failures, scanned = source_failures(core)
    assert scanned == 1
    assert len(failures) == 1
    assert "package:flutter" in failures[0]


def main() -> int:
    tests = [value for name, value in sorted(globals().items()) if name.startswith("test_")]
    for test in tests:
        test()
    print(f"OK: {len(tests)} core-flutter-free tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
