#!/usr/bin/env python3
"""Gate: a relative link in a Markdown file points at something that exists.

#3189 added a link one ``../`` short to a README under ``packages/``. Nothing in
CI resolved it, so it merged and reached a release line (#3201). This reads every
Markdown file git lists and checks, for each relative link:

1. the target file or directory is in the tree git lists. A file only on disk
   (an ignored build output) does not count, and neither does a path whose case
   differs from the tracked one, so the answer is the same on every machine;
2. a ``#fragment`` on a Markdown target (or on the document itself) names a
   heading there under GitHub's rules, or an ``<a id="...">`` / ``<a name="...">``.
   On a directory it is looked up in that directory's ``README.md``, which is
   what GitHub shows. On any other file (``x.dart#L10``) it is not checked,
   and neither is a line number on a Markdown file's source (``x.md?plain=1#L10``).

**What is a link:** ``[text](target)`` and ``![alt](target)``, with an optional
``<...>`` around the target and an optional title, and a reference definition
(``[label]: target``). A target starting with ``/`` is resolved from the
repository root, as GitHub does. A target that leaves the repository is a finding.

**What is not read:** URLs with a scheme (``https:``, ``mailto:``) or a leading
``//``; anything inside a fenced code block (indented, tilde and block-quoted
fences included), an inline code span or an HTML comment; raw HTML ``href`` and
``src``.

**Where this is not GitHub's parser**, because it does not track list items or raw
HTML blocks: an indented code block with no fence is read, and so is a Markdown
link inside a raw HTML block, which GitHub shows as literal text; an unclosed
fence in a list item runs to the end of the file, not of the item; and an
underlined heading inside a list item is not seen.

**Which files are not read:** a file whose first line is a
``<!-- generated-by: ... -->`` marker (its source is the thing to fix), and
``app/assets/docs/``, the in-app copy of ``docs/user/``. The copy's links are
written for ``docs/user/`` and the app resolves them from there;
``sync_user_docs.py --check`` keeps it identical to the source, which is read.
Both are still valid targets.

**Heading anchors**, as GitHub makes them: the heading's rendered text,
lower-cased, with everything but letters, marks, digits, connector punctuation,
hyphens and spaces dropped, and each space made a hyphen. A repeat gets ``-1``,
then ``-2``. ATX and underlined headings count, block-quoted ones too.

``tools/site/render_user_docs.py --check`` also checks links, but only those of
the ``docs/user/`` guides, in the small Markdown dialect they are held to.

Exit codes: 0 = clean, 1 = at least one finding, 2 = bad input.
"""

from __future__ import annotations

import html
import posixpath
import re
import subprocess
import sys
import unicodedata
from pathlib import Path
from typing import NamedTuple
from urllib.parse import unquote

REPO_ROOT = Path(__file__).resolve().parents[2]

GENERATED_MARKER = "<!-- generated-by:"
# The in-app copy of docs/user/; sync_user_docs.py writes it.
BUNDLED_COPY = "app/assets/docs/"

_FENCE = re.compile(r"^[ \t]*(?:(?:[-*+]|\d{1,9}[.)])[ \t]+)*(`{3,}|~{3,})(.*)$")
_QUOTE = re.compile(r"^(?: {0,3}>[ ]?)+")
_ATX = re.compile(r"^ {0,3}#{1,6}(?:[ \t]+(.*?))??(?:[ \t]+#+)?[ \t]*$")
_SETEXT = re.compile(r"^ {0,3}(?:=+|-+)[ \t]*$")
# A line that starts a block of its own, so that no code span crosses into it.
_BLOCK_START = re.compile(r"^[ \t]*(?:(?:[-*+]|\d{1,9}[.)])[ \t]|\|)")
_COMMENT_START = re.compile(r"^[ \t]*(?:(?:[-*+]|\d{1,9}[.)])[ \t]+)*<!--")
_COMMENT = re.compile(r"<!--.*?-->", re.DOTALL)
# A run of N backticks, then the shortest text up to a run of exactly N.
_SPAN = re.compile(r"(?<![`\\])(`+)(?!`)(.+?)(?<!`)\1(?!`)", re.DOTALL)
_TITLE = r"""(?:\s+(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\((?:\\.|[^()\\])*\)))?"""
_CHAR = r"\\\S|[^\s()<>\\]"
_LINK = re.compile(
    rf"\]\(\s*(?:<(?P<angle>[^<>\n]*)>|(?P<bare>(?:{_CHAR}|\((?:{_CHAR}|\((?:{_CHAR})*\))*\))+))" + _TITLE + r"\s*\)"
)
_DEFINITION = re.compile(
    r"^[ \t]*(?:(?:[-*+]|\d{1,9}[.)])[ \t]+)*\[(?!\^)[^\[\]]+\]:[ \t]*\n?[ \t]*"
    r"(?:<(?P<angle>[^<>\n]*)>|(?P<bare>[^\s<]\S*))" + _TITLE + r"[ \t]*$",
    re.MULTILINE,
)
_ESCAPE = re.compile(r"\\([!-/:-@\[-`{-~])")
_SOURCE_LINE = re.compile(r"L\d+(?:-L\d+)?")
_SCHEME = re.compile(r"^(?:[A-Za-z][A-Za-z0-9+.-]*:|//)")
_NAMED_ANCHOR = re.compile(r"""<a\s[^>]*?\b(?:id|name)\s*=\s*(?:"([^"]*)"|'([^']*)')""", re.IGNORECASE)


class Document(NamedTuple):
    links: list[tuple[int, str]]  # (1-based line, target as written)
    anchors: set[str]


def _blank(match: re.Match[str]) -> str:
    """Spaces for a match, keeping its line breaks so that line numbers hold."""
    return re.sub(r"[^\n]", " ", match.group(0))


def _has_opener(body: str, close: int) -> bool:
    """Whether the ``]`` at ``close`` ends a link's text: neither is escaped."""

    def escaped(at: int) -> bool:
        before = body[:at]
        return (len(before) - len(before.rstrip("\\"))) % 2 == 1

    if escaped(close):
        return False
    depth = 0
    for at in range(close - 1, -1, -1):
        if body[at] in "[]" and not escaped(at):
            if body[at] == "]":
                depth += 1
            elif depth == 0:
                return True
            else:
                depth -= 1
    return False


def _heading_text(source: str) -> str:
    """The text a heading renders to, from its Markdown source."""
    kept: list[str] = []

    def keep(text: str) -> str:
        # Private-use characters stand in for text no later rule may touch.
        kept.append(text)
        return f"\ue000{len(kept) - 1}\ue001"

    text = _SPAN.sub(lambda m: keep(m.group(2)), source)
    text = _ESCAPE.sub(lambda m: keep(m.group(1)), text)
    text = re.sub(r"<!--.*?-->|</?[A-Za-z][^<>]*>", "", text)
    text = re.sub(r"!\[[^\[\]]*\]\([^()]*\)", "", text)
    text = re.sub(r"\[([^\[\]]*)\](?:\([^()]*\)|\[[^\[\]]*\])", r"\1", text)
    # `*` is dropped with the punctuation; `_` is not, so emphasis has to go here.
    text = re.sub(r"(?<!\w)(_{1,3})(?=\S)(.+?)(?<=\S)\1(?!\w)", r"\2", text)
    text = html.unescape(text)
    return re.sub("\ue000(\\d+)\ue001", lambda m: kept[int(m.group(1))], text)


def slug(source: str) -> str:
    """GitHub's anchor for a heading, before any ``-1`` for a repeat."""
    kept = (
        c
        for c in _heading_text(source).strip().lower()
        if c in "- " or unicodedata.category(c)[0] in "LM" or unicodedata.category(c) in ("Nd", "Pc")
    )
    return "".join(kept).replace(" ", "-")


def parse(text: str) -> Document:
    """The links and the anchors of one Markdown document."""
    links: list[tuple[int, str]] = []
    anchors: set[str] = set()
    seen: dict[str, int] = {}
    lines = text.splitlines()
    paragraph: list[str] = []
    start = 0  # 0-based line the paragraph begins on
    paragraph_quoted = False

    def heading(source: str) -> None:
        name = slug(source)
        count = seen.get(name, 0)
        seen[name] = count + 1
        anchors.add(f"{name}-{count}" if count else name)

    def flush() -> None:
        if not paragraph:
            return
        body = _COMMENT.sub(_blank, _SPAN.sub(_blank, "\n".join(paragraph)))
        for pattern in (_LINK, _DEFINITION):
            for match in pattern.finditer(body):
                if pattern is _LINK and not _has_opener(body, match.start()):
                    continue
                group = "bare" if match.group("angle") is None else "angle"
                line = start + 1 + body.count("\n", 0, match.start(group))
                links.append((line, match.group(group)))
        for match in _NAMED_ANCHOR.finditer(body):
            anchors.add(match.group(1) if match.group(1) is not None else match.group(2))
        paragraph.clear()

    index = 0
    if lines and lines[0].strip() == "---":
        closing = next((i for i in range(1, len(lines)) if lines[i].strip() == "---"), None)
        index = 0 if closing is None else closing + 1

    fence: tuple[str, int, bool] | None = None  # character, length, in a block quote
    in_comment = False
    while index < len(lines):
        raw = lines[index]
        line = _QUOTE.sub("", raw)
        quoted = line != raw
        if in_comment:
            in_comment = "-->" not in raw
        elif fence is not None and (quoted or not fence[2]):
            # Inside a fence that no quote opened, a leading `>` is content.
            match = _FENCE.match(line if fence[2] else raw)
            if match and match[1][0] == fence[0] and len(match[1]) >= fence[1] and not match[2].strip():
                fence = None
        else:
            fence = None  # a block-quoted fence ends with its quote
            match = _FENCE.match(line)
            atx = _ATX.match(line)
            if match and not (match[1][0] == "`" and "`" in match[2]):
                flush()
                fence = (match[1][0], len(match[1]), quoted)
            elif atx:
                flush()
                heading(atx[1] or "")
                start = index
                paragraph.append(line)
                flush()
            elif _SETEXT.match(line) and paragraph and quoted == paragraph_quoted and not _BLOCK_START.match(paragraph[0]):
                heading(" ".join(part.strip() for part in paragraph))
                flush()
            elif not line.strip():
                flush()
            elif _COMMENT_START.match(line):  # ends a paragraph, as in CommonMark
                flush()
                in_comment = "-->" not in line
                if not in_comment:
                    start = index
                    paragraph.append(line)
                    flush()
            else:
                if _BLOCK_START.match(line):
                    flush()
                if not paragraph:
                    start = index
                    paragraph_quoted = quoted
                paragraph.append(line)
        index += 1
    flush()
    return Document(sorted(links), anchors)


def listed_files(root: Path) -> set[str]:
    """Every file git tracks, or would list as untracked, that is on disk."""
    out = subprocess.run(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=root,
        check=True,
        capture_output=True,
    ).stdout.decode("utf-8")
    return {name for name in out.split("\0") if name and (root / name).is_file()}


def is_read(path: str, text: str) -> bool:
    """Whether the links of the Markdown file at ``path`` are checked."""
    return not path.startswith(BUNDLED_COPY) and not text.startswith(GENERATED_MARKER)


def check(documents: dict[str, str], files: set[str]) -> tuple[list[str], int]:
    """The findings, and how many relative links were checked.

    ``documents`` maps the path of every Markdown file to its text; ``files`` is
    every path in the tree.
    """
    directories = {"."}
    for name in files:
        while name := posixpath.dirname(name):
            directories.add(name)
    parsed = {path: parse(text) for path, text in documents.items()}
    findings: list[str] = []
    checked = 0
    for doc in sorted(documents):
        if not is_read(doc, documents[doc]):
            continue
        for line, link in parsed[doc].links:
            target = _ESCAPE.sub(r"\1", html.unescape(link))
            if not target or _SCHEME.match(target):
                continue
            checked += 1
            path, _, fragment = target.partition("#")
            path, _, query = path.partition("?")
            path = unquote(path)
            fragment = unquote(fragment)
            where = f"{doc}:{line}: link `{link}`"
            if path.startswith("/"):
                resolved = posixpath.normpath(path.lstrip("/") or ".")
            elif path:
                resolved = posixpath.normpath(posixpath.join(posixpath.dirname(doc), path))
            else:
                resolved = doc
            if resolved == ".." or resolved.startswith("../"):
                findings.append(f"{where} points outside the repository")
                continue
            if resolved not in directories and (resolved not in files or path.endswith("/")):
                findings.append(f"{where} points at {resolved}, which does not exist")
                continue
            if resolved in directories:
                resolved = posixpath.normpath(posixpath.join(resolved, "README.md"))
            if not fragment or resolved not in parsed:
                continue
            if "plain=1" in query and _SOURCE_LINE.fullmatch(fragment):
                continue
            if fragment not in parsed[resolved].anchors:
                findings.append(f"{where}: {resolved} has no heading or anchor `#{fragment}`")
    return findings, checked


def main(argv: list[str]) -> int:
    if len(argv) > 2:
        print("usage: check_doc_link_targets.py [root]", file=sys.stderr)
        return 2
    root = Path(argv[1]).resolve() if len(argv) > 1 else REPO_ROOT
    try:
        files = listed_files(root)
        documents = {n: (root / n).read_text(encoding="utf-8-sig") for n in files if n.endswith(".md")}
    except (OSError, subprocess.CalledProcessError, UnicodeDecodeError) as error:
        print(f"::error::cannot read the Markdown files: {error}")
        return 2
    read = sum(is_read(path, text) for path, text in documents.items())
    if not read:
        print("::error::no Markdown files were found; the check read nothing")
        return 2
    findings, checked = check(documents, files)
    for finding in findings:
        print(f"::error::{finding}")
    if findings:
        print(f"{len(findings)} finding(s) across {checked} relative link(s) in {read} file(s)")
        return 1
    print(f"doc link targets: ok ({checked} relative links in {read} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
