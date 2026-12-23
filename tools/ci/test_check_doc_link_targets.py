#!/usr/bin/env python3
"""Offline tests for ``check_doc_link_targets.py``.

Run directly: ``python3 tools/ci/test_check_doc_link_targets.py``.

``slug`` and ``parse`` are pure and table-driven. ``check`` runs over documents
held in memory. The last group runs the real script against a throwaway git
repository, and against this repository as a positive control: a scan that read
nothing would also be "clean", so the real run must find many links.
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "check_doc_link_targets.py"
REPO = HERE.parents[1]
sys.path.insert(0, str(HERE))

import check_doc_link_targets as gate  # noqa: E402

FAILURES: list[str] = []


def check(name: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  ok   {name}")
        return
    FAILURES.append(name)
    print(f"  FAIL {name}{': ' + detail if detail else ''}")


SLUG_TABLE = [
    ("Collection & search", "collection--search", "punctuation goes, its spaces stay"),
    ("What's new?", "whats-new", "apostrophe and question mark"),
    ("Schema vN — history", "schema-vn--history", "em dash"),
    ("`main` and *this* **one**", "main-and-this-one", "code and emphasis marks"),
    ("The `a_b*c` key", "the-a_bc-key", "underscore in code is kept"),
    ("snake_case name", "snake_case-name", "underscore inside a word is kept"),
    ("_Really_ so", "really-so", "underscore emphasis goes"),
    ("[Merging](merging.md) now", "merging-now", "a link leaves its text"),
    ("R&amp;D", "rd", "an entity is decoded before punctuation is dropped"),
    ('<a id="x"></a>Title', "title", "a tag leaves nothing"),
    ("Élan Größe 日本語", "élan-größe-日本語", "letters of any script"),
    ("हिन्दी", "हिन्दी", "combining marks are kept"),
    ("Step 2: x²", "step-2-x", "a digit is kept, a superscript is not"),
]

LINK_TABLE = [
    ("see [a](x.md)", [(1, "x.md")], "inline link"),
    ("![a](x.png)", [(1, "x.png")], "image"),
    ("[a](<my file.md>)", [(1, "my file.md")], "angle brackets"),
    ('[a](x.md "T") [b](y.md \'T\') [c](<z.md> (T))', [(1, "x.md"), (1, "y.md"), (1, "z.md")], "titles"),
    ("[a](x_(1).md)", [(1, "x_(1).md")], "balanced parentheses in a target"),
    ("[![i](i.png)](x.md)", [(1, "i.png"), (1, "x.md")], "image inside a link"),
    ("[`code`](x.md)", [(1, "x.md")], "code span as link text"),
    ("one\ntwo [a\nb](x.md)", [(3, "x.md")], "a wrapped link reports its target's line"),
    ("[a]: x.md\n[b]: <y z.md> \"T\"", [(1, "x.md"), (2, "y z.md")], "reference definitions"),
    ("[^1]: note.md", [], "a footnote is not a definition"),
    ("`[a](x.md)` ``[b](`y.md)``", [], "inline code"),
    ("`a\n[b](x.md)` [c](y.md)", [(2, "y.md")], "inline code wrapped across lines"),
    ("- a ` tick\n- [b](x.md) ` tick", [(2, "x.md")], "a stray backtick does not reach the next list item"),
    ("| a ` | b |\n| [b](x.md) ` | c |", [(2, "x.md")], "nor the next table row"),
    ("\\`[a](x.md)\\`", [(1, "x.md")], "escaped backticks are not code"),
    ("[a\\](x.md)", [], "an escaped bracket is not a link"),
    ("```\n[a](x.md)\n```\n[b](y.md)", [(4, "y.md")], "fence"),
    ("~~~\n[a](x.md)\n```\n[b](x.md)\n~~~\n[c](y.md)", [(6, "y.md")], "tilde fence, which backticks do not close"),
    ("- item\n\n    ```md\n    [a](x.md)\n    ```\n    [b](y.md)", [(6, "y.md")], "indented fence"),
    ("- ```md\n  [a](x.md)\n  ```\n- [b](y.md)", [(4, "y.md")], "fence opened on a list item's own line"),
    ("> ```\n> [a](x.md)\n> ```\n> [b](y.md)", [(4, "y.md")], "block-quoted fence"),
    ("> ```\n> [a](x.md)\n\n[b](y.md)", [(4, "y.md")], "a block-quoted fence ends with its quote"),
    ("```\n> ```\n[a](x.md)\n```\n[b](y.md)", [(5, "y.md")], "a quoted fence line does not close a plain fence"),
    ("````\n```\n[a](x.md)\n````\n[b](y.md)", [(5, "y.md")], "a shorter fence does not close a longer one"),
    ("<!-- [a](x.md) --> [b](y.md)", [(1, "y.md")], "one-line comment"),
    ("<!--\n[a](x.md)\n\n[b](x.md)\n-->\n[c](y.md)", [(6, "y.md")], "comment with a blank line in it"),
    ("t <!-- [a](x.md)\n[b](x.md) --> [c](y.md)", [(2, "y.md")], "comment opened inside a paragraph"),
    ("para\n<!--\nold\n\n[a](x.md)\n-->\n[b](y.md)", [(7, "y.md")], "comment that interrupts a paragraph"),
    ("- item\n    <!-- x\n\n    [a](x.md) -->\n- <!-- y\n\n  [a](x.md) -->\n- [b](y.md)", [(8, "y.md")], "comment in a list item"),
    ("\\[a](x.md) a](x.md)", [], "a link needs an unescaped opening bracket"),
    ("\\[a] [b [c]](x.md) [d\\\\](y.md)", [(1, "x.md"), (1, "y.md")], "nested brackets, and an escaped backslash"),
    ('[a](x.md "say \\"hi\\"") [b](a(b(c)).md)', [(1, "a(b(c)).md"), (1, "x.md")], "escaped quote in a title, nested parentheses"),
    ("- [a]: x.md\n\n[b]:\n  y.md", [(1, "x.md"), (4, "y.md")], "definition in a list item, and one that wraps"),
    ("## See [a](x.md)", [(1, "x.md")], "link in a heading"),
    ("---\nk: '[a](x.md)'\n---\n[b](y.md)", [(4, "y.md")], "front matter"),
]

ANCHOR_TABLE = [
    ("# A b\n## A b\n### A b", {"a-b", "a-b-1", "a-b-2"}, "repeats are numbered"),
    ("## A b ##", {"a-b"}, "closing hashes"),
    ("## C#", {"c"}, "a hash inside a word is punctuation"),
    ("#nope\n\n####### nope", set(), "not headings"),
    ("Title\n===\n\nTwo\nlines\n---", {"title", "two-lines"}, "underlined headings"),
    ("- item\n---\n\ntext\n\n---", set(), "thematic breaks are not underlines"),
    ("> Note\n---", set(), "a rule after a quote does not underline it"),
    ("> Note\n> ---", {"note"}, "underlined heading in a quote"),
    ("> ## Quoted", {"quoted"}, "block-quoted heading"),
    ("```\n# no\n```\n<!--\n# no\n\n# no\n-->\n# yes", {"yes"}, "headings in code and comments"),
    ("---\nname: x\n---\n# T", {"t"}, "front matter is not an underlined heading"),
    ('<a id="X-y"></a>\n\n<a class="c" name=\'z\'></a> `<a id="no">`', {"X-y", "z"}, "explicit anchors, not in code"),
    ('## <a id="old"></a>New', {"old", "new"}, "explicit anchor in a heading"),
]

TREE = {
    "README.md": "# Root\n",
    "docs/a.md": "# A\n\n## Part one\n\n## Part one\n\n<a id=\"Kept\"></a>\n",
    "docs/README.md": "# Docs index\n",
    "docs/sub/b c.md": "# B\n",
    "docs/gen.md": "<!-- generated-by: tool -->\n# Gen\n[bad](gone.md)\n",
    "app/assets/docs/user/g.md": "# Guide\n[bad](../design/gone.md)\n",
    "src/x.dart": "",
    "empty/none.txt": "",
}

# (link target, expected end of the finding or None), all from docs/m.md.
CHECK_TABLE = [
    ("a.md", None),
    ("./a.md", None),
    ("../README.md#root", None),
    ("sub/b%20c.md#b", None),
    ("a.md?plain=1", None),
    ("a.md?plain=1#L3-L5", None),
    ("sub\\/b c.md", None),
    ("sub", None),
    ("sub/", None),
    ("/docs/a.md#part-one", None),
    ("a.md#part-one-1", None),
    ("a.md#Kept", None),
    ("#here", None),
    ("#", None),
    (".#docs-index", None),
    ("gen.md#gen", None),
    ("../app/assets/docs/user/g.md#guide", None),
    ("../src/x.dart#L10", None),
    ("https://example.com/gone.md#x", None),
    ("//example.com/gone.md", None),
    ("mailto:a@example.com", None),
    ("gone.md", "points at docs/gone.md, which does not exist"),
    ("A.md", "points at docs/A.md, which does not exist"),
    ("a.md/", "points at docs/a.md, which does not exist"),
    ("/a.md", "points at a.md, which does not exist"),
    ("../src/gone.dart", "points at src/gone.dart, which does not exist"),
    ("../../README.md", "points outside the repository"),
    ("a.md#L3", ": docs/a.md has no heading or anchor `#L3`"),
    ("a.md#part-two", ": docs/a.md has no heading or anchor `#part-two`"),
    ("a.md#part-one-2", ": docs/a.md has no heading or anchor `#part-one-2`"),
    ("a.md#Part-one", ": docs/a.md has no heading or anchor `#Part-one`"),
    ("#gone", ": docs/m.md has no heading or anchor `#gone`"),
    (".#gone", ": docs/README.md has no heading or anchor `#gone`"),
]


def run(root: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, str(SCRIPT), str(root)], capture_output=True, text=True, check=False)


def main() -> int:
    for source, expected, why in SLUG_TABLE:
        check(f"slug: {why}", gate.slug(source) == expected, repr(gate.slug(source)))
    for text, expected, why in LINK_TABLE:
        got = gate.parse(text).links
        check(f"links: {why}", got == expected, repr(got))
    for text, expected_anchors, why in ANCHOR_TABLE:
        anchors = gate.parse(text).anchors
        check(f"anchors: {why}", anchors == expected_anchors, repr(anchors))

    for target, expected_end in CHECK_TABLE:
        tree = {**TREE, "docs/m.md": f"# Here\n\n[x](<{target}>)\n"}
        findings, _count = gate.check({p: t for p, t in tree.items() if p.endswith(".md")}, set(tree))
        if expected_end is None:
            check(f"check: {target} passes", findings == [], repr(findings))
        else:
            check(
                f"check: {target} fails with file, line and link",
                len(findings) == 1
                and findings[0].startswith(f"docs/m.md:3: link `{target}`")
                and findings[0].endswith(expected_end),
                repr(findings),
            )

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)

        def write(path: str, text: str) -> None:
            (root / path).parent.mkdir(parents=True, exist_ok=True)
            (root / path).write_text(text, encoding="utf-8")

        subprocess.run(["git", "init", "-q", "."], cwd=root, check=True)
        res = run(root)
        check("e2e: a tree with no Markdown is exit 2, not a pass", res.returncode == 2, res.stdout + res.stderr)
        write(".gitignore", "build/\n")
        write("build/out.md", "# Out\n")
        write("packages/p/README.md", "[ok](../../docs/a.md#a)\n")
        write("docs/a.md", "\ufeff# A\n")  # a byte order mark does not hide the heading
        res = run(root)
        check("e2e: a clean tree is exit 0", res.returncode == 0 and "1 relative links in 2 files" in res.stdout, res.stdout + res.stderr)
        write("packages/p/README.md", "[ok](../../docs/a.md#a)\n[out](../../build/out.md)\n[short](../docs/a.md)\n")
        res = run(root)
        check(
            "e2e: an ignored file and a path one ../ short are both findings",
            res.returncode == 1
            and "::error::packages/p/README.md:2: link `../../build/out.md`" in res.stdout
            and "::error::packages/p/README.md:3: link `../docs/a.md` points at packages/docs/a.md" in res.stdout
            and "2 finding(s)" in res.stdout,
            res.stdout,
        )

    res = run(REPO)
    check("control: the repository passes", res.returncode == 0, res.stdout + res.stderr)
    files = gate.listed_files(REPO)
    documents = {n: (REPO / n).read_text(encoding="utf-8-sig") for n in files if n.endswith(".md")}
    _findings, count = gate.check(documents, files)
    check("control: the repository has many links (a scan that reads nothing would pass too)", count >= 1000, str(count))

    if FAILURES:
        print(f"\n{len(FAILURES)} check(s) failed")
        return 1
    print("\nall checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
