#!/usr/bin/env python3
"""Regression tests for the in-app user-documentation sync checker."""

from __future__ import annotations

import importlib.util
import re
import tempfile
from pathlib import Path

MODULE_PATH = Path(__file__).with_name("sync_user_docs.py")
SPEC = importlib.util.spec_from_file_location("sync_user_docs", MODULE_PATH)
assert SPEC is not None and SPEC.loader is not None
sync_user_docs = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(sync_user_docs)


def _cases() -> None:
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        (root / "user").mkdir()
        (root / "user" / "settings.md").write_text(
            "# Settings\n", encoding="utf-8"
        )
        (root / "user" / ".DS_Store").write_bytes(b"finder metadata")

        assert sync_user_docs._relative_files(root) == {"user/settings.md"}


def _image_cases() -> None:
    original = (
        sync_user_docs.DOCS_ROOT,
        sync_user_docs.USER_DOCS,
        sync_user_docs.IMAGES_DIR,
    )
    try:
        with tempfile.TemporaryDirectory() as temp:
            docs = Path(temp) / "docs"
            images = docs / "user" / "images"
            images.mkdir(parents=True)
            (docs / "user" / "settings.md").write_text("# S\n", encoding="utf-8")
            (images / "shot.png").write_bytes(b"png")
            (images / "Upper.PNG").write_bytes(b"png")
            (images / "README.md").write_text("contributor doc", encoding="utf-8")
            (images / ".DS_Store").write_bytes(b"finder metadata")
            (images / "diagram.svg").write_text("<svg/>", encoding="utf-8")
            (images / "shot.jpg").write_bytes(b"jpg")
            sync_user_docs.DOCS_ROOT = docs
            sync_user_docs.USER_DOCS = docs / "user"
            sync_user_docs.IMAGES_DIR = images

            assert set(sync_user_docs._collect_sources()) == {
                "user/settings.md",
                "user/images/shot.png",
                "user/images/Upper.PNG",
            }

            def write_guide(body: str) -> dict:
                (docs / "user" / "settings.md").write_text(body, encoding="utf-8")
                return sync_user_docs._collect_sources()

            # A present PNG (incl. an uppercase suffix, matched exactly), an
            # SVG, and a remote image are fine.
            assert not sync_user_docs.missing_image_references(
                write_guide(
                    "![a](images/shot.png) ![b](images/Upper.PNG) "
                    "![c](images/diagram.svg) ![d](https://x.test/y.png)\n"
                )
            )
            # A name differing only in case is reported: the app's asset
            # lookup is exact, so it would show the caption, not the image.
            assert sync_user_docs.missing_image_references(
                write_guide("![a](images/SHOT.PNG)\n")
            ) == ["user/settings.md -> images/SHOT.PNG"]
            # A PNG reference with no file is reported with its guide.
            assert sync_user_docs.missing_image_references(
                write_guide("![a](images/shot.png)\n![b](images/gone.png)\n")
            ) == ["user/settings.md -> images/gone.png"]
    finally:
        (
            sync_user_docs.DOCS_ROOT,
            sync_user_docs.USER_DOCS,
            sync_user_docs.IMAGES_DIR,
        ) = original


def _keyboard_cases() -> None:
    problems = sync_user_docs.keyboard_passage_problems
    phone = sync_user_docs.phone_text

    good = (
        "# T\n\nChoose Find<!-- keyboard -->, or press Ctrl-F<!-- /keyboard -->.\n\n"
        "<!-- keyboard -->\n\n## Keys\n\nPress Esc.\n\n<!-- /keyboard -->\n\nTail.\n"
    )
    assert problems(good) == []
    assert phone(good) == "# T\n\nChoose Find.\n\n\nTail.\n", repr(phone(good))

    def one(text: str, expected: str) -> None:
        found = problems(text)
        assert any(expected in p for p in found), (text, found)

    one("a<!-- keyboard --> b\n", "never closed")
    one("a b<!-- /keyboard -->\n", "never opened")
    one(
        "a<!-- keyboard --> b<!-- keyboard --> c<!-- /keyboard --><!-- /keyboard -->\n",
        "opened inside",
    )
    # GitHub would show the Markdown after a line-opening comment as typed.
    for opening in ("", "- ", "1. ", "> ", "| "):
        one(f"{opening}<!-- keyboard -->**x**<!-- /keyboard -->\n", "can't come first")
    one("a\n<!-- keyboard -->\nb\n\n<!-- /keyboard -->\n", "blank line above")
    one("a <!-- keybord --> b\n", "not a keyboard marker")
    # A passage that opens in a line and closes on one of its own, or the other
    # way round, would run two paragraphs together on a phone.
    one(
        "First.<!-- keyboard --> Press Ctrl-K.\n\nMore.\n\n<!-- /keyboard -->\n\nNext.\n",
        "opens inside line 1",
    )
    one(
        "First.\n\n<!-- keyboard -->\n\nPress Ctrl-K.<!-- /keyboard --> Next.\n",
        "opens alone on line 3",
    )
    one(
        "First.<!-- keyboard --> Press Ctrl-K.\n\nMore.<!-- /keyboard --> Next.\n",
        "spans a blank line",
    )
    for key in (
        "Ctrl-K", "Ctrl+F", "Control-K", "Cmd-,", "Command-K", "Shift-F3", "\u2318K",
        "F11", "Esc", "Escape", "Tab", "Alt-\u2191", "Option-\u2191", "Ctrl-Page Up",
        "Ctrl-Shift-Z", "Ctrl-Enter",
    ):
        one(f"One.\n\nUse **{key}** now.\n", "3: a phone shows")
    for words in ("Press Esc.", "press\nEscape.", "Pressing Tab moves.", "with Tab."):
        one(f"One.\n\n{words}\n", "3: a phone shows")
    # The line is the guide's own, with the passages before it still counted.
    one(
        "a<!-- keyboard -->\n\n- b\n<!-- /keyboard -->\n".replace("\n<!--", "<!--")
        + "\nPress F11.\n",
        "5: a phone shows 'F11'",
    )
    one("a\n\nb <!-- keybord --> c\n", "3: a comment that")
    for words in (
        "Alt-text is needed.",
        "Play The Great Escape next.",
        "An Alt-ernate; the Option-al one; Shift-ing.",
        "On the **Matrix** tab, or with tabs.",
        "Contra is in F, F# or Bb.",
        "Hold Shift.",
    ):
        assert problems(words + "\n") == [], (words, problems(words + "\n"))
    # Keys a phone does have, or a pedal sends to one.
    assert problems("Press **Enter**, or **Page Down** on a pedal.\n") == []


def _dart_key_pattern_case() -> None:
    """The app's bundled-guide test looks for the same keys as this checker."""
    root = Path(__file__).resolve().parents[2]
    dart = (
        root / "app/test/screens/user_guide/user_guide_keyboard_passages_test.dart"
    ).read_text(encoding="utf-8")
    start = dart.index("final _keyboardOnlyKey = RegExp(")
    declaration = dart[start : dart.index("\n);", start)]
    pattern = "".join(re.findall(r"r'([^']*)'", declaration))
    assert pattern == sync_user_docs._KEYBOARD_ONLY_KEY.pattern, pattern


def main() -> int:
    _cases()
    _dart_key_pattern_case()
    _keyboard_cases()
    _image_cases()
    print("OK: all user-doc sync checker tests passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
