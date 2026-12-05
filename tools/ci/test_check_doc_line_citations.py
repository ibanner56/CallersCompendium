#!/usr/bin/env python3
"""Offline tests for ``check_doc_line_citations.py`` -- the doc line-citation ceiling.

Pure-stdlib, assert-based (no pytest, matching the rest of ``tools/ci/test_*.py``).
Run directly::

    python3 tools/ci/test_check_doc_line_citations.py

Each test builds a throwaway tree. All but ``test_git_listing_includes_markdown``
are non-git trees, so they use the directory-walk path.
"""

from __future__ import annotations

import contextlib
import io
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import check_doc_line_citations as checker  # noqa: E402

# Line 1 comment, 2 blank, 3 code, 4 block-comment open, 5 block-comment star, 6 code.
DART = "// header\n\nvoid a() {}\n/* c\n * d\nvoid b() {}\n"


# Every tree the tests make goes under this one, which is removed when the
# tests end, however they end short of the process being killed.
SCRATCH = tempfile.TemporaryDirectory(prefix="doc_cites_")


def make_tree(files: dict[str, str]) -> Path:
    root = Path(tempfile.mkdtemp(dir=SCRATCH.name))
    for rel, text in files.items():
        path = root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
    return root


def stale(doc: str, extra: dict[str, str] | None = None) -> list[str]:
    files = {"app/lib/a.dart": DART, "docs/x.md": doc}
    files.update(extra or {})
    findings, _, _ = checker.scan(make_tree(files))
    return [f.citation for f in findings]


def run_main(root: Path, *args: str) -> tuple[int, str]:
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        code = checker.main(["--root", str(root), *args])
    return code, buf.getvalue()


def test_a_citation_that_lands_on_code_still_counts() -> None:
    """Regression (audit H-05): a citation that slid onto a *different* line of
    code passed, because only blank, comment and missing lines were stale. A
    line number cannot be checked for meaning, so every one counts."""
    assert stale("See `a.dart:3` and `app/lib/a.dart:6`.\n") == ["a.dart:3", "app/lib/a.dart:6"]


def test_symbol_and_file_citations_are_clean() -> None:
    assert stale("See `a` in `a.dart` and `app/lib/a.dart`.\n") == []


def test_reason_names_the_fix_for_a_resolvable_citation() -> None:
    findings, _, _ = checker.scan(make_tree({"app/lib/a.dart": DART, "docs/x.md": "`a.dart:3`\n"}))
    (finding,) = findings
    assert "cite a symbol" in finding.reason, finding.reason


def test_positive_control_known_stale_citations_are_counted() -> None:
    doc = "`a.dart:1` `a.dart:2` `a.dart:4` `a.dart:5` `a.dart:99` `a.dart:2-6`\n"
    assert stale(doc) == [
        "a.dart:1", "a.dart:2", "a.dart:4", "a.dart:5", "a.dart:99", "a.dart:2-6"
    ]


def test_a_range_counts_once() -> None:
    assert stale("`a.dart:3-99`\n") == ["a.dart:3-99"]


def test_unbackticked_and_other_extension_citations_are_ignored() -> None:
    assert stale("a.dart:99 and `a.txt:99`\n") == []


def test_missing_file_is_stale() -> None:
    assert stale("`nope.dart:1`\n") == ["nope.dart:1"]


def test_ambiguous_basename_is_stale_but_repo_path_resolves() -> None:
    extra = {"app/test/a.dart": DART}
    assert stale("`a.dart:3`\n", extra) == ["a.dart:3"]
    assert stale("`app/lib/a.dart:3`\n", extra) == ["app/lib/a.dart:3"]


def test_unresolvable_path_says_why() -> None:
    def reasons(doc: str, extra: dict[str, str]) -> list[str]:
        files = {"app/lib/a.dart": DART, "docs/x.md": doc, **extra}
        return [f.reason for f in checker.scan(make_tree(files))[0]]

    # A second file with the same name but different text: identical copies
    # resolve to one (see test_identical_copies_resolve_to_the_docs_original).
    (ambiguous,) = reasons("`lib/a.dart:3`\n", {"packages/x/lib/a.dart": DART + "void c() {}\n"})
    assert "ambiguous" in ambiguous, ambiguous
    (missing,) = reasons("`b/a.dart:3`\n", {})
    assert "not found" in missing, missing


def test_audits_are_excluded() -> None:
    extra = {"docs/dev/audits/old.md": "`a.dart:99`\n"}
    assert stale("clean\n", extra) == []


def test_ceiling_is_exact() -> None:
    root = make_tree({"app/lib/a.dart": DART, "docs/x.md": "`a.dart:1` `a.dart:2`\n"})
    assert run_main(root, "--ceiling", "2")[0] == 0
    code, out = run_main(root, "--ceiling", "1")
    assert code == 1 and "exceeds" in out, out
    code, out = run_main(root, "--ceiling", "3")
    assert code == 1 and "below" in out, out


# Line 1 heading, 2 blank, 3 prose.
MD = "# Title\n\nSome prose.\n"


def test_a_markdown_line_citation_counts() -> None:
    """A ``doc.md:N`` citation drifts the same way a Dart one does: when lines
    are added above it. It counts whether the cited doc is under ``docs/`` or
    elsewhere in the tree."""
    extra = {"docs/design/b.md": MD, "README.md": MD}
    assert stale("See `b.md:3`, `docs/design/b.md:1-3` and `README.md:3`.\n", extra) == [
        "b.md:3", "docs/design/b.md:1-3", "README.md:3"
    ]


def test_markdown_reason_names_the_fix() -> None:
    files = {"app/lib/a.dart": DART, "docs/b.md": MD, "docs/x.md": "`b.md:3` `b.md:2` `b.md:9`\n"}
    reasons = [f.reason for f in checker.scan(make_tree(files))[0]]
    assert len(reasons) == 3, reasons
    assert "cite" in reasons[0] and "heading" in reasons[0], reasons[0]
    assert "blank" in reasons[1], reasons[1]
    assert "past the end" in reasons[2], reasons[2]


def test_a_markdown_list_item_is_not_a_comment() -> None:
    """``*`` opens a list item in Markdown, not a Dart block comment: the Dart
    comment rule must not describe a Markdown line."""
    files = {"app/lib/a.dart": DART, "docs/b.md": "* item\n", "docs/x.md": "`b.md:1`\n"}
    findings = checker.scan(make_tree(files))[0]
    assert len(findings) == 1, findings
    assert "comment" not in findings[0].reason, findings[0].reason


def test_markdown_section_and_file_citations_are_clean() -> None:
    extra = {"docs/b.md": MD}
    assert stale('See `b.md`, "Title", and `docs/b.md`.\n', extra) == []


def test_missing_markdown_file_is_counted() -> None:
    files = {"app/lib/a.dart": DART, "docs/x.md": "`nope.md:4`\n"}
    findings = checker.scan(make_tree(files))[0]
    assert [f.citation for f in findings] == ["nope.md:4"], findings
    assert "not found" in findings[0].reason, findings[0]


def test_markdown_citations_in_audits_are_excluded() -> None:
    extra = {"docs/b.md": MD, "docs/dev/audits/old.md": "`b.md:3`\n"}
    assert stale("clean\n", extra) == []


def test_other_extensions_are_still_ignored() -> None:
    assert stale("`a.mdx:3` `a.md5:3` `notes.txt:3`\n") == []


def test_identical_copies_resolve_to_the_docs_original() -> None:
    """A generated mirror (``app/assets/docs/user/``) is byte-identical to its
    ``docs/`` source, so a citation of the shared basename is not ambiguous:
    it resolves to the source, and the reason says what the line hits."""
    files = {
        "app/lib/a.dart": DART,
        "docs/user/b.md": MD,
        "app/assets/docs/user/b.md": MD,
        "docs/x.md": "`b.md:9`\n",
    }
    findings = checker.scan(make_tree(files))[0]
    assert len(findings) == 1, findings
    assert "past the end of docs/user/b.md" in findings[0].reason, findings[0].reason


def test_different_files_with_one_name_stay_ambiguous() -> None:
    files = {
        "app/lib/a.dart": DART,
        "docs/user/b.md": MD,
        "docs/design/b.md": MD + "More.\n",
        "docs/x.md": "`b.md:3`\n",
    }
    findings = checker.scan(make_tree(files))[0]
    assert len(findings) == 1, findings
    assert "ambiguous" in findings[0].reason, findings[0].reason


def test_git_listing_includes_markdown() -> None:
    """In a git checkout the cited files come from ``git ls-files``, not the
    directory walk the other tests use."""
    root = make_tree({"app/lib/a.dart": DART, "docs/b.md": MD})
    for cmd in (["init", "-q"], ["add", "-A"]):
        subprocess.run(["git", "-C", str(root), *cmd], check=True, capture_output=True)
    (root / "docs/untracked.md").write_text(MD, encoding="utf-8")
    assert checker.cited_files(root) == ["app/lib/a.dart", "docs/b.md"], checker.cited_files(root)


def reasons_of(doc: str, extra: dict[str, str] | None = None) -> list[tuple[str, str]]:
    files = {"app/lib/a.dart": DART, "docs/x.md": doc, **(extra or {})}
    return [(f.citation, f.reason) for f in checker.scan(make_tree(files))[0]]


def test_a_bare_citation_counts() -> None:
    """A `:N` after a file named earlier drifts like `a.dart:N` does. Catches a
    checker that counts only citations whose span names the file."""
    assert stale("`a` in `a.dart` (`:3`, `:2-6`, `:2–6`)\n") == [":3", ":2-6", ":2–6"]


def test_a_bare_citation_counts_whether_or_not_its_file_resolves() -> None:
    """The count must not depend on finding the file. Catches a checker that
    drops a bare citation it cannot resolve, or one with no file on its line."""
    found = reasons_of("`nope.dart` (`:3`)\nSee `:3`.\n")
    assert [c for c, _ in found] == [":3", ":3"], found
    assert "nope.dart: file not found" in found[0][1], found[0]
    assert found[1][1].startswith("file not named on this line"), found[1]


def test_a_bare_citation_is_read_against_the_nearest_path_before_it() -> None:
    """Catches reading it against the first path on the line, a path after it,
    or a path on an earlier line."""
    extra = {"docs/b.md": MD}
    found = reasons_of("`b.md` and `a.dart` (`:2`); `:9` of `b.md`\n", extra)
    assert len(found) == 2, found
    assert found[0] == (":2", "read as app/lib/a.dart: line 2 of app/lib/a.dart is blank"), found
    assert found[1][1] == (
        "read as app/lib/a.dart: line 9 is past the end of app/lib/a.dart (6 lines)"
    ), found
    later = reasons_of("`a.dart` is cited below.\n\nIts header (`:1`).\n")
    assert len(later) == 1 and later[0][1].startswith("file not named on this line"), later


def test_a_full_citation_names_the_file_for_a_bare_one_after_it() -> None:
    """Catches a path pattern that skips a span carrying its own line number."""
    found = reasons_of("`a.dart:3` and `:4`\n")
    assert [c for c, _ in found] == ["a.dart:3", ":4"], found
    assert found[1][1] == "read as app/lib/a.dart: line 4 of app/lib/a.dart is only a comment", found


def test_times_ports_named_arguments_and_prose_are_not_bare_citations() -> None:
    """Only a span that is a colon and digits counts. Catches a pattern that
    drops the opening backtick (a time, a host and port, a Dart named
    argument), allows space after the colon (`: 3`), or drops the backticks
    altogether (prose `:3`)."""
    doc = (
        "At `12:30` on `localhost:8080`, `label: 3`, `f(x: 3)` and `: 3`"
        " hit line :3 of `a.dart` (`:5`).\n"
    )
    assert stale(doc) == [":5"]


def test_web_ports_are_not_bare_citations_but_other_numbers_are() -> None:
    """`:80` and `:443` with no path before them are the ports a proxy listens
    on. Catches losing that exception; widening it to ranges or other numbers;
    and applying it after a path, where `:80` is a line of that file."""
    assert stale("Apache owns `:80` and `:443`; see `a.dart` (`:5`).\n") == [":5"]
    assert stale("`a.dart` (`:81`, `:80-90`, `:4430`)\n") == [":81", ":80-90", ":4430"]
    assert stale("`a.dart` (`:80`, `:443`)\n") == [":80", ":443"]


def test_bare_citations_in_audits_are_excluded() -> None:
    """Catches dropping the audits exclusion (``EXCLUDED_PREFIXES``) for a doc
    whose only citations are bare."""
    audit = {"docs/dev/audits/old.md": "`a.dart` (`:4`)\n"}
    assert stale("`a.dart` (`:3`)\n", audit) == [":3"]


def test_a_citation_pinned_to_a_commit_still_counts_and_says_so() -> None:
    """A citation with `at `<sha>`` after it on the same line is pinned to that
    commit, so its line does not drift: it still counts, and its reason names
    the commit instead of saying the line drifts. Catches dropping a pinned
    citation from the count, keeping the DRIFTS reason for one, and reading a
    pin that comes before the citation or on another line."""
    doc = (
        "`a.dart:3` at `90fe5e8`, and `a.dart` (`:3` at `90fe5e8`)\n"
        "`a.dart:3`\n"
        "at `90fe5e8`\n"
        "at `90fe5e8` `a.dart:3`\n"
    )
    found = reasons_of(doc)
    assert [c for c, _ in found] == ["a.dart:3", ":3", "a.dart:3", "a.dart:3"], found
    assert "pinned to commit 90fe5e8" in found[0][1], found[0]
    assert "pinned to commit 90fe5e8" in found[1][1], found[1]
    assert all("drifts" in r for _, r in found[2:]), found


def test_mis_paired_backticks_do_not_make_a_bare_citation() -> None:
    """`:N` counts only as a code span of its own. In `` `x`:3` y` `` the span
    is `x`, so `:3` is plain text, and in `` `x`:4` y` `` the same holds for
    `:4`. Catches a pattern that pairs any two backticks, so that the closing
    backtick of one span opens the next `:N`."""
    assert stale("`x`:3` y`\n") == []
    assert stale("`a.dart` (`:3`) `x`:4` y`\n") == [":3"]


def test_a_double_backtick_span_is_one_span_with_its_content() -> None:
    """CommonMark reads ``:3``:4`` as the span ``:3``, then the text `:4`, then
    an unclosed ``. So it is one citation, `:3`, and `:4` is not in a code span
    and does not count. Catches a pattern that pairs the closing run of a span
    with the next backtick run, which counts `:4` too. The full citation in a
    double-backtick span still counts once."""
    assert stale("`a.dart` ``:3``:4``\n") == [":3"]
    assert stale("``a.dart:3`` and `a.dart:4`\n") == ["a.dart:3", "a.dart:4"]


def test_only_exactly_80_and_443_are_ports() -> None:
    """A port is `:80` or `:443` exactly. `:080` and `:0443` are line citations
    when no path precedes them, so they count. Catches comparing the number
    rather than its digits (``int("080") == 80``), and any widening of the
    exception."""
    assert stale("`:80` and `:443` (`:080`, `:0443`)\n") == [":080", ":0443"]


def test_a_pin_belongs_to_the_citation_it_follows() -> None:
    """A pin applies only to the citation before it, not to one that comes before
    the pin's citation on the line. Catches a pin search that runs past the next
    citation, so that `a.dart:3` takes the pin written after `app/lib/a.dart:3`."""
    found = reasons_of("`a.dart:3` and `app/lib/a.dart:3` at `90fe5e8`\n")
    assert [c for c, _ in found] == ["a.dart:3", "app/lib/a.dart:3"], found
    assert "drifts" in found[0][1], found[0]
    assert "pinned to commit 90fe5e8" in found[1][1], found[1]


def test_a_closing_run_must_be_exactly_the_opening_length() -> None:
    """In `` `a.dart:3``b` `` the `` `` `` run is not a closer for a single-backtick
    opener, so the span is `a.dart:3``b` and is no citation. Catches a closer
    pattern that accepts a longer run of backticks."""
    assert stale("`a.dart:3``b`\n") == []


def test_one_space_is_stripped_from_each_end_of_a_span() -> None:
    """CommonMark reads `` `` :3 `` `` as the code ``:3``, so it is a bare citation.
    Catches a span pattern that keeps the spaces and so misses it."""
    assert stale("`` :3 ``\n") == [":3"]


def test_a_citation_with_backticks_inside_a_double_backtick_span_still_counts() -> None:
    """`` `` `a.dart:3` `` `` renders as code with its backticks shown. It counted
    before the code-span rules and must still count once. Catches dropping the
    inner backticks, which makes the span no citation."""
    assert stale("`` `a.dart:3` ``\n") == ["a.dart:3"]


def test_no_markdown_is_bad_input() -> None:
    root = make_tree({"app/lib/a.dart": DART})
    assert run_main(root, "--ceiling", "0")[0] == 2


def test_ceiling_file_is_valid() -> None:
    assert checker.read_ceiling() >= 0


def test_real_tree_count_equals_the_ceiling() -> None:
    findings, _, _ = checker.scan(checker.REPO_ROOT)
    assert len(findings) == checker.read_ceiling(), len(findings)


def main() -> int:
    failures = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print(f"  ok   {name}")
            except Exception as e:  # an IndexError is a failure too, not a crash
                failures += 1
                print(f"  FAIL {name}: {e!r}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
