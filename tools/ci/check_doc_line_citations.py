#!/usr/bin/env python3
"""CI ratchet: Markdown docs must not cite a line: ``file.dart:N``, ``doc.md:N`` or a bare ``:N``.

A line citation (`` `appearance_section.dart:137` ``, `` `settings.md:42` ``)
goes stale whenever lines are added above it, and nothing moves it. It used to
be counted only when it slid onto a blank line, a comment or past the end of
the file, so one that slid onto a *different* line of code passed, and that is
the ordinary way they drift (audit H-05: at least eight of the 31 the audit
counted were wrong, and the gate read 0; 30 remained when they were
converted). A line number
cannot be checked for meaning, so every one now counts: cite a symbol
(`` `_tagsForMany` in `dance_repository.dart` ``), a section heading
(`` `settings.md`, "Venues" ``) or the file instead. Markdown citations were
added later, when a guide rewrite moved the lines a design doc cited.

This is a **count ceiling**: it fails when the number of line citations differs
from ``doc_line_citations_ceiling.json`` -- above it, a new citation; below it,
a cleanup that did not lower the ceiling and so left slack for the next one.

Scope. ``docs/**/*.md`` except ``docs/dev/audits/`` (dated historical records).

A citation is a backticked ``path.dart:N``, ``path.md:N`` or the same with a
``-M`` range, or a *bare* one: a span that is only `` `:N` `` or `` `:N-M` ``,
which leans on a file named earlier in the sentence, the table row or a
previous line, and drifts the same way. Every bare match counts, whether or
not the file it means can be found, and each span counts once, so
`` `:467`–`:491` `` is two citations where `` `:467-491` `` is one. The one
exception is `` `:80` `` and `` `:443` `` with no backticked ``.dart`` or ``.md``
path before them on the line: in these docs those are the web ports a proxy
listens on, not lines. After a path they count, and a range is never a port.
A time (`` `12:30` ``), a host and port
(`` `localhost:8080` ``) or a Dart named argument (`` `label: x` ``) is not a
citation, because the span does not start with the colon.

Each counted citation is a finding. Its reason says what a reader following it
would hit. A bare citation is read against the nearest backticked ``.dart`` or
``.md`` path before it on the same line; with none, its reason says the file is
not named on this line. A path is resolved as a repo-relative path first,
otherwise as a basename or partial path (``model/x.dart``) that is a path
suffix of exactly one of the tracked ``.dart`` and ``.md`` files, or of several
byte-identical ones (``git ls-files``; a directory walk when the root is not a
git checkout), and the reason names a missing or ambiguous path, a line past
the end of the file, a blank line, a comment-only Dart line, or otherwise that
the number will drift.

``count`` = the number of (doc, line, citation) occurrences.
``--ceiling N`` overrides the checked-in ceiling
(``tools/ci/doc_line_citations_ceiling.json``).

Exit codes: 0 = count equals the ceiling, 1 = over or under it, 2 = bad input.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
CEILING_PATH = Path(__file__).resolve().parent / "doc_line_citations_ceiling.json"
DOCS_DIR = "docs"
EXCLUDED_PREFIXES = ("docs/dev/audits/",)

CITED_EXTENSIONS = (".dart", ".md")
_CITATION_RE = re.compile(r"`([A-Za-z0-9_./\-]+\.(?:dart|md)):(\d+)(?:[-–](\d+))?`")
# A span that is only `:N` or `:N-M`; the file it means is named elsewhere.
_BARE_RE = re.compile(r"`:(\d+)(?:[-–](\d+))?`")
# A backticked path, with or without a line, that a bare citation is read against.
_PATH_RE = re.compile(r"`([A-Za-z0-9_./\-]+\.(?:dart|md))(?::\d+(?:[-–]\d+)?)?`")
# Web ports a proxy listens on (`:80`, `:443`); not read as lines unless a path precedes them.
PORTS = frozenset({80, 443})
NOT_NAMED = "file not named on this line"
_COMMENT_PREFIXES = ("//", "/*", "*")
DRIFTS = (
    "a line number drifts when lines are added above it; cite a symbol, "
    "a heading or the file"
)


@dataclass(frozen=True)
class Finding:
    doc: str
    line: int
    citation: str
    reason: str

    def render(self) -> str:
        return f"{self.doc}:{self.line}: line citation `{self.citation}` ({self.reason})"


def markdown_files(root: Path) -> list[Path]:
    base = root / DOCS_DIR
    if not base.is_dir():
        return []
    return [
        p
        for p in sorted(base.rglob("*.md"))
        if not p.relative_to(root).as_posix().startswith(EXCLUDED_PREFIXES)
    ]


def cited_files(root: Path) -> list[str]:
    """Repo-relative posix paths of tracked ``.dart`` and ``.md`` files."""
    try:
        out = subprocess.run(
            ["git", "-C", str(root), "ls-files", "-z", "--", "*.dart", "*.md"],
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        files = [f for f in out.split("\0") if f]
        if files:
            return sorted(files)
    except (OSError, subprocess.CalledProcessError):
        pass
    return sorted(
        p.relative_to(root).as_posix()
        for ext in CITED_EXTENSIONS
        for p in root.rglob("*" + ext)
    )


def resolve(
    path: str, files: set[str], by_name: dict[str, list[str]], root: Path | None = None
) -> tuple[str | None, str]:
    """Return (resolved repo path, "") or (None, reason).

    An exact repo path wins. Otherwise [path] (a bare basename or a partial
    path such as ``model/x.dart``) must be a path suffix of exactly one tracked
    file -- or of several byte-identical ones, such as a ``docs/`` guide and
    the generated mirror ``tools/ci/sync_user_docs.py`` writes into
    ``app/assets/docs/``. Those resolve to the copy under ``docs/``, if any.
    """
    if path in files:
        return path, ""
    base = path.rsplit("/", 1)[-1]
    matches = [f for f in by_name.get(base, []) if f == path or f.endswith("/" + path)]
    if len(matches) == 1:
        return matches[0], ""
    if len(matches) > 1 and root is not None:
        if len({(root / m).read_bytes() for m in matches}) == 1:
            in_docs = [m for m in matches if m.startswith(DOCS_DIR + "/")]
            return (in_docs or matches)[0], ""
    if len(matches) > 1:
        return None, f"ambiguous path, {len(matches)} files"
    return None, "file not found"


def check_line(root: Path, rel: str, line: int, cache: dict[str, list[str]]) -> str:
    """Return why a citation of [line] of [rel] fails: what it now lands on, or
    [DRIFTS] when it still lands on code (which may not be the code meant)."""
    if rel not in cache:
        text = (root / rel).read_text(encoding="utf-8", errors="replace")
        cache[rel] = text.splitlines()
    lines = cache[rel]
    if line < 1 or line > len(lines):
        return f"line {line} is past the end of {rel} ({len(lines)} lines)"
    stripped = lines[line - 1].strip()
    if not stripped:
        return f"line {line} of {rel} is blank"
    if rel.endswith(".dart") and stripped.startswith(_COMMENT_PREFIXES):
        return f"line {line} of {rel} is only a comment"
    return DRIFTS


def scan(root: Path) -> tuple[list[Finding], int, int]:
    """Return (findings, markdown files scanned, citations seen).

    Every citation is a finding, so ``seen`` equals ``len(findings)``."""
    files = cited_files(root)
    file_set = set(files)
    by_name: dict[str, list[str]] = {}
    for f in files:
        by_name.setdefault(f.rsplit("/", 1)[-1], []).append(f)
    cache: dict[str, list[str]] = {}
    findings: list[Finding] = []
    docs = markdown_files(root)
    seen = 0
    for doc in docs:
        rel_doc = doc.relative_to(root).as_posix()
        for n, text in enumerate(doc.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            for m in citations(text):
                seen += 1
                shown = m.group(0).strip("`")
                if m.re is _CITATION_RE:
                    path, start, named = m.group(1), int(m.group(2)), ""
                else:
                    start = int(m.group(1))
                    path = named = nearest_path(text, m.start())
                    if path is None:
                        findings.append(Finding(rel_doc, n, shown, f"{NOT_NAMED}; {DRIFTS}"))
                        continue
                resolved, reason = resolve(path, file_set, by_name, root)
                if resolved is not None:
                    reason = check_line(root, resolved, start, cache)
                if named:
                    reason = f"read as {resolved or path}: {reason}"
                findings.append(Finding(rel_doc, n, shown, reason))
    return findings, len(docs), seen


def is_port(m: re.Match[str]) -> bool:
    return m.group(2) is None and int(m.group(1)) in PORTS


def citations(text: str) -> list[re.Match[str]]:
    """Every full and bare line citation on [text], in the order they appear."""
    full = list(_CITATION_RE.finditer(text))
    bare = [
        m for m in _BARE_RE.finditer(text)
        if not (is_port(m) and nearest_path(text, m.start()) is None)
    ]
    return sorted(full + bare, key=lambda m: m.start())


def nearest_path(text: str, end: int) -> str | None:
    """The last backticked ``.dart`` or ``.md`` path in ``text[:end]``, if any."""
    paths = list(_PATH_RE.finditer(text, 0, end))
    return paths[-1].group(1) if paths else None


def read_ceiling(path: Path = CEILING_PATH) -> int:
    ceiling = json.loads(path.read_text(encoding="utf-8"))["ceiling"]
    if not isinstance(ceiling, int) or isinstance(ceiling, bool) or ceiling < 0:
        raise ValueError(f"{path}: 'ceiling' must be a non-negative integer")
    return ceiling


def _fail(msg: str, code: int = 2) -> int:
    print(f"::error::{msg}")
    return code


def run(root: Path, ceiling: int | None, quiet: bool = False) -> int:
    if not markdown_files(root):
        return _fail(f"no Markdown files found under {root / DOCS_DIR}")
    if ceiling is None:
        try:
            ceiling = read_ceiling()
        except (OSError, ValueError, KeyError) as e:
            return _fail(f"cannot read the ceiling ({CEILING_PATH.name}): {e}")
    findings, doc_count, _ = scan(root)
    count = len(findings)
    if not quiet:
        for finding in findings:
            print(finding.render())
    if count > ceiling:
        print(
            f"::error::{count} doc line citation(s) exceeds the ceiling of "
            f"{ceiling}. Cite a symbol, a heading or the file instead of a line "
            "number; do not raise the ceiling."
        )
        return 1
    if count < ceiling:
        print(
            f"::error::{count} doc line citation(s) is below the ceiling of "
            f"{ceiling}. Lower {CEILING_PATH.name} to {count} in this change, so "
            "the cleanup sticks and leaves no slack for a new citation."
        )
        return 1
    print(
        f"OK: {count} doc line citation(s) across {doc_count} doc(s), "
        f"ceiling {ceiling}."
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--ceiling", type=int, help="override the checked-in ceiling")
    parser.add_argument("--root", type=Path, default=REPO_ROOT, help=argparse.SUPPRESS)
    parser.add_argument("--quiet", action="store_true", help="print only the summary")
    args = parser.parse_args(argv)
    return run(args.root, args.ceiling, args.quiet)


if __name__ == "__main__":
    sys.exit(main())
