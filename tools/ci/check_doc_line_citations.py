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
exception is exactly `` `:80` `` and `` `:443` `` (`` `:080` `` is line 80) with no
backticked ``.dart`` or ``.md`` path before them on the line: in these docs
those are the web ports a proxy listens on, not lines. After a path they
count, and a range is never a port.
A time (`` `12:30` ``), a host and port
(`` `localhost:8080` ``) or a Dart named argument (`` `label: x` ``) is not a
citation, because the span does not start with the colon.

A citation is a CommonMark code span, not any two backticks. In
`` `x`:3` y` `` the span is `` `x` ``, so `:3` is plain text and is not counted.
In ``` ``:3``:4`` ``` the span is ``:3``, and `:4` is outside it, so only `:3`
counts.

Each counted citation is a finding. Its reason says what a reader following it
would hit. A citation with ``at `<sha>` `` after it on the same line, and before the
next citation, is pinned to that commit, so its reason names the commit instead of saying the line drifts:
a reader on another commit cannot follow the line. A bare citation is read against the nearest backticked ``.dart`` or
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
# A CommonMark code span: an opening backtick run, closed by the next run of exactly
# its length; a run with no matching closer is literal text. So in `` `x`:3` y` `` the
# spans are `x` and ` y`, and the `:3` between them is plain text.
_SPAN_RE = re.compile(r"(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)")
# A span's content is a full citation, a bare one, or a path a bare one is read against.
_CITATION_RE = re.compile(r"([A-Za-z0-9_./\-]+\.(?:dart|md)):(\d+)(?:[-–](\d+))?")
# A span that is only `:N` or `:N-M`; the file it means is named elsewhere.
_BARE_RE = re.compile(r":(\d+)(?:[-–](\d+))?")
_PATH_RE = re.compile(r"([A-Za-z0-9_./\-]+\.(?:dart|md))(?::\d+(?:[-–]\d+)?)?")
# ``at `<sha>` `` after a citation on the same line: the lines are pinned to that commit.
_PIN_RE = re.compile(r"\bat `([0-9a-f]{7,40})`")
# Web ports a proxy listens on, spelled exactly: `:080` is line 80, not port 80.
PORTS = frozenset({"80", "443"})
NOT_NAMED = "file not named on this line"
_COMMENT_PREFIXES = ("//", "/*", "*")
DRIFTS = (
    "a line number drifts when lines are added above it; cite a symbol, "
    "a heading or the file"
)
PINNED = "pinned to commit {sha}; cite a symbol or heading so readers don't need that commit"


@dataclass(frozen=True)
class Finding:
    doc: str
    line: int
    citation: str
    reason: str

    def render(self) -> str:
        return f"{self.doc}:{self.line}: line citation `{self.citation}` ({self.reason})"


@dataclass(frozen=True)
class Cite:
    start: int  # the opening backtick of its code span, on its line
    end: int  # just past the closing backtick
    shown: str  # the span's content, e.g. "a.dart:3" or ":3-6"
    path: str | None  # the file a full citation names; None for a bare one
    line: int  # the first line cited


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


def drift_reason(pin: str | None) -> str:
    """[DRIFTS], or the commit a citation is pinned to, which is what [DRIFTS]
    would otherwise have to say."""
    return DRIFTS if pin is None else PINNED.format(sha=pin)


def check_line(
    root: Path, rel: str, line: int, cache: dict[str, list[str]], pin: str | None = None
) -> str:
    """Return why a citation of [line] of [rel] fails: what it now lands on, or
    [drift_reason] when it still lands on code (which may not be the code meant)."""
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
    return drift_reason(pin)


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
            cites = citations(text)
            for i, c in enumerate(cites):
                seen += 1
                # A pin belongs to the citation it follows: it must come before the next one.
                limit = cites[i + 1].start if i + 1 < len(cites) else len(text)
                pin = pin_after(text, c.end, limit)
                if c.path is not None:
                    path, start, named = c.path, c.line, ""
                else:
                    start = c.line
                    path = named = nearest_path(text, c.start)
                    if path is None:
                        findings.append(
                            Finding(rel_doc, n, c.shown, f"{NOT_NAMED}; {drift_reason(pin)}")
                        )
                        continue
                resolved, reason = resolve(path, file_set, by_name, root)
                if resolved is not None:
                    reason = check_line(root, resolved, start, cache, pin)
                if named:
                    reason = f"read as {resolved or path}: {reason}"
                findings.append(Finding(rel_doc, n, c.shown, reason))
    return findings, len(docs), seen


def spans(text: str) -> list[tuple[int, int, str]]:
    """Every code span on [text] as (start, end, content), in order. CommonMark
    drops one space from each end of a span whose ends are both spaces."""
    out = []
    for m in _SPAN_RE.finditer(text):
        raw = m.group(2)
        spaced = len(raw) >= 2 and raw[0] == raw[-1] == " " and raw.strip(" ")
        content = raw[1:-1] if spaced else raw
        # `` `a.dart:3` `` renders as code with its backticks shown; it is still a citation.
        if len(content) >= 2 and content[0] == content[-1] == "`":
            content = content[1:-1]
        out.append((m.start(), m.end(), content))
    return out


def citations(text: str) -> list[Cite]:
    """Every full and bare line citation on [text], in the order they appear.
    Only a code span can be one: a `:N` outside a span is plain text."""
    out = []
    for start, end, content in spans(text):
        full = _CITATION_RE.fullmatch(content)
        if full:
            out.append(Cite(start, end, content, full.group(1), int(full.group(2))))
            continue
        bare = _BARE_RE.fullmatch(content)
        if not bare:
            continue
        # A port is exactly `:80` or `:443`, with no path before it.
        port = bare.group(2) is None and bare.group(1) in PORTS
        if port and nearest_path(text, start) is None:
            continue
        out.append(Cite(start, end, content, None, int(bare.group(1))))
    return out


def nearest_path(text: str, end: int) -> str | None:
    """The last backticked ``.dart`` or ``.md`` path in a code span that ends at
    or before [end], if any."""
    found = None
    for _, span_end, content in spans(text):
        if span_end > end:
            break
        m = _PATH_RE.fullmatch(content)
        if m:
            found = m.group(1)
    return found


def pin_after(text: str, end: int, limit: int) -> str | None:
    """The commit a citation ending at [end] is pinned to: an ``at `<sha>` `` on
    the same line after it and before [limit], the next citation, if any."""
    m = _PIN_RE.search(text, end, limit)
    return m.group(1) if m else None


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
