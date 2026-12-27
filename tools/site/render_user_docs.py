#!/usr/bin/env python3
"""Render ``docs/user/*.md`` into a browsable section of the Pages site.

``docs/user/`` is the single source of truth for the user guides. It already has
two consumers — GitHub's Markdown renderer, and the **offline in-app reader**
(mirrored into ``app/assets/docs/`` by ``tools/ci/sync_user_docs.py``). This
script adds the third: static HTML under ``guide/`` on the public Pages site
(https://callerscompendium.com/guide/).

**Why pre-rendered.** ``gh-pages`` carries a ``.nojekyll`` marker so the update
manifests (``stable.json`` / ``beta.json``) are served verbatim — which also
means Jekyll will not render Markdown for us. So we render it ourselves, with
``tools/site/markdown_to_html.py`` (stdlib-only; the Pages job has no
``pip install`` step and the site is deliberately dependency-free).

**How it is published.** This script stages a COMPLETE site — the contents of
``site/`` plus the rendered ``guide/`` tree — into an output directory, which is
then handed to the existing ``tools/release/publish_pages_site.sh --site <dir>``.
That publisher already merges non-destructively into ``gh-pages`` (preserving
``*.json``, ``*.json.sig`` and ``.nojekyll`` by pattern) and already retries on a
concurrent manifest push, so hosting the guides needs **no change** to it.

**Consistency with the app and GitHub.** Heading anchors use the same slug rule
as ``UserGuideDocs.slugify``, relative ``*.md`` links are rewritten to their
rendered ``.html`` counterparts, and links that leave ``docs/user/`` (design
docs, ``CONTRIBUTING.md``, the contributor-only style guide) are rewritten to
GitHub URLs — mirroring ``UserGuideDocs.resolveLink``. Images render as real
``<img>`` elements on Pages; the in-app reader shows the same bundled files and
falls back to their alt text only if one cannot load.

**Link integrity is enforced.** A relative link to a guide that doesn't exist,
a ``#fragment`` with no matching heading, two headings in one guide that slug to
the same anchor, or a stale ``guide/…`` link on the landing page all fail the
build, naming the source ``.md`` file. On top of that, every GitHub repo URL in
the **built** site — including the ones the page shell writes directly, which
never pass through the link resolver — is checked against the working tree: the
path must exist, and ``blob/`` must be a file while ``tree/`` must be a
directory. The gate runs on every PR that touches the guides, so a broken
cross-link can't reach ``main``.

**Image alt text is enforced.** Every ``![alt](path)`` image in any
``docs/user/*.md`` (the unpublished style guide included, its fenced examples
excluded) must have alt text, unless it is listed by name in
``DECORATIVE_IMAGES``; the alt text must not be just the file name or a bare
"image"/"screenshot"; and the file must exist under ``docs/user/images/``,
because a missing one otherwise ships as a text caption instead of failing. What
counts as an image is whatever the renderer parses as one, so a raw ``<img>`` or
a reference-style ``![alt][ref]``, which it renders as literal text, is not
checked and should not be used. See ``check_images``.

Usage::

    python3 tools/site/render_user_docs.py                 # -> build/site
    python3 tools/site/render_user_docs.py --out build/x   # explicit output
    python3 tools/site/render_user_docs.py --check         # temp dir, no writes

``--out`` is erased and rewritten, so it must be a new or empty directory, or
sit **below** ``build/`` or a temp directory — never one of those roots itself,
and, when the checkout itself lives under the temp directory, never a path in
the checkout outside ``build/`` or a directory that holds the checkout.

Exit codes: 0 = rendered, 1 = broken links or images, 2 = bad input.
"""

from __future__ import annotations

import argparse
import html as html_module
import importlib.util
import re
import shutil
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

sys.path.insert(0, str(Path(__file__).resolve().parent))

from markdown_to_html import (  # noqa: E402
    escape_attr,
    escape_text,
    render,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
DOCS_ROOT = REPO_ROOT / "docs"
USER_DOCS = DOCS_ROOT / "user"
SITE_DIR = REPO_ROOT / "site"
DEFAULT_OUT = REPO_ROOT / "build" / "site"

# Path prefix the guides' relative links are resolved in, so `./imports.md` and
# `../design/ux.md` behave exactly as they do in the repo.
USER_DOCS_REPO_DIR = "docs/user"

# The guide that becomes the section's landing page.
HUB_DOC = "README.md"

SITE_URL = "https://callerscompendium.com/"
REPO_URL = "https://github.com/ibanner56/CallersCompendium"
REPO_BLOB_BASE = f"{REPO_URL}/blob/main"
REPO_TREE_BASE = f"{REPO_URL}/tree/main"
CONTACT_EMAIL = "compendium@contra.dance"

# Output file names must be plain, single-segment names. Anything else (a slash,
# `..`, a leading dash, a NUL) is refused rather than sanitised — a guide file
# name is fully under our control, so a surprising one is a bug, not input.
_SAFE_STEM = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9._-]*[A-Za-z0-9])?$")


def _fail(msg: str, code: int = 2) -> None:
    # ``::error::`` renders as an annotation in the GitHub Actions UI.
    print(f"::error::{msg}")
    sys.exit(code)


def _load_sync_user_docs():
    """``tools/ci/sync_user_docs.py``, which owns two facts this file needs.

    ``EXCLUDED_GUIDES`` is single-sourced rather than re-listed here:
    ``style-guide.md`` is contributor documentation, and the in-app bundle, the
    app's link resolver (``kBundleExcludedGuides``) and this site must agree on
    that. ``phone_text`` is a guide as the app shows it on a phone, for
    ``check_phone_links``.
    """
    module_path = REPO_ROOT / "tools" / "ci" / "sync_user_docs.py"
    spec = importlib.util.spec_from_file_location("sync_user_docs", module_path)
    if spec is None or spec.loader is None:  # pragma: no cover - defensive
        _fail(f"cannot load {module_path}")
        raise AssertionError  # unreachable; keeps type checkers happy
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


_SYNC = _load_sync_user_docs()
EXCLUDED_GUIDES = frozenset(_SYNC.EXCLUDED_GUIDES)


# ---------------------------------------------------------------------------
# Discovery
# ---------------------------------------------------------------------------


def discover_guides(user_docs: Path = USER_DOCS) -> list[str]:
    """User-facing guide file names under ``user_docs`` (sorted).

    Guides are **discovered**, never enumerated, so a new ``docs/user/*.md``
    is published automatically — the same contract the in-app bundle has.
    """
    if not user_docs.is_dir():
        _fail(f"missing source docs directory: {user_docs}")
    # Sort the file-name *strings* (codepoint order on every platform), not the
    # Path objects: `sorted(Path...)` compares case-insensitively on Windows, so
    # `README.md` would land after lowercase guides there but before them on
    # POSIX. Then pin the hub (README.md) first — it is the section landing page
    # and must lead navigation regardless of any future uppercase guide name.
    names = sorted(
        path.name
        for path in user_docs.glob("*.md")
        if path.name not in EXCLUDED_GUIDES
    )
    if not names:
        _fail(f"no user guides found under {user_docs}")
    if HUB_DOC in names:
        names = [HUB_DOC] + [name for name in names if name != HUB_DOC]
    return names


def output_name(doc: str) -> str:
    """Map a guide file name to its page name under ``guide/``.

    The hub becomes the section index; every other guide keeps its stem. Raises
    on anything that isn't a plain file name, so a crafted path can never escape
    the output directory.
    """
    if "/" in doc or "\\" in doc or "\x00" in doc:
        _fail(f"unsafe guide name: {doc!r}")
    if doc == HUB_DOC:
        return "index.html"
    if not doc.endswith(".md"):
        _fail(f"not a markdown guide: {doc!r}")
    stem = doc[: -len(".md")]
    if stem in {".", ".."} or not _SAFE_STEM.match(stem):
        _fail(f"unsafe guide name: {doc!r}")
    return f"{stem}.html"


# ---------------------------------------------------------------------------
# Link resolution (mirrors UserGuideDocs.resolveLink)
# ---------------------------------------------------------------------------


def _normalize_repo_path(path: str) -> str:
    """Collapse ``.``/``..`` segments in a posix-style path."""
    segments: list[str] = []
    for segment in path.split("/"):
        if not segment or segment == ".":
            continue
        if segment == "..":
            if segments and segments[-1] != "..":
                segments.pop()
            else:
                segments.append(segment)
            continue
        segments.append(segment)
    return "/".join(segments)


def _split_fragment(href: str) -> tuple[str, Optional[str]]:
    path, sep, fragment = href.partition("#")
    if not sep or not fragment:
        return path, None
    return path, fragment


@dataclass
class LinkRef:
    """A link emitted by a page, kept so integrity can be checked afterwards."""

    source: str
    href: str
    target_page: Optional[str] = None
    fragment: Optional[str] = None
    # Set when the link is already known to be broken at resolve time — the
    # phrase completes "link <href> …" in the reported error.
    problem: Optional[str] = None


class GuideLinkResolver:
    """Rewrites a guide's Markdown hrefs for the hosted site.

    Mirrors ``UserGuideDocs.resolveLink``: a relative link that lands on another
    **published** guide becomes its rendered page; a link to a repo file outside
    the published set (design docs, ``CONTRIBUTING.md``, the deliberately
    unpublished style guide) becomes a GitHub URL so it still works; and a link
    to a ``docs/user/*.md`` that doesn't exist is recorded as broken — the app
    surfaces that case as ``GuideMissingLink`` rather than pretending it is an
    external link, and here it fails the build.

    Every link that resolves to a **path inside the repository** is verified
    against the working tree: the target must exist, and a directory gets a
    ``tree/`` URL while a file gets ``blob/``. GitHub 301-redirects
    ``blob/<ref>/<dir>`` to ``tree/``, so the old blanket ``blob/`` was not
    broken — but pointing straight at the right form skips the redirect, and
    stat'ing the target is what catches a typo like ``../design/serch.md``
    before it ships as a live 404.

    Absolute URLs (``https://…/issues``, ``mailto:``) are not repo paths: they
    are passed through untouched for ``sanitize_href`` to vet, never stat'ed.
    """

    def __init__(
        self, source_doc: str, published: dict[str, str], repo_root: Path
    ) -> None:
        self.source_doc = source_doc
        self.published = published
        self.repo_root = repo_root
        self.refs: list[LinkRef] = []

    def _repo_url(
        self, repo_path: str, fragment: Optional[str], *, directory: bool
    ) -> str:
        if not repo_path:
            url = REPO_URL
        else:
            base = REPO_TREE_BASE if directory else REPO_BLOB_BASE
            url = f"{base}/{repo_path}"
        return f"{url}#{fragment}" if fragment else url

    def _note(self, href: str, problem: str) -> None:
        self.refs.append(LinkRef(self.source_doc, href, problem=problem))

    def __call__(self, href: str) -> Optional[str]:
        trimmed = href.strip()
        if not trimmed:
            return None

        if re.match(r"^[A-Za-z][A-Za-z0-9+.\-]*:", trimmed):
            return trimmed  # absolute URL; sanitize_href decides if it may ship

        path, fragment = _split_fragment(trimmed)

        if not path:
            # A pure `#anchor` stays on this page.
            self.refs.append(
                LinkRef(self.source_doc, trimmed, self.published[self.source_doc], fragment)
            )
            return f"#{fragment}" if fragment else None

        base_dir = f"{USER_DOCS_REPO_DIR}/{self.source_doc}".rsplit("/", 1)[0]
        resolved = _normalize_repo_path(f"{base_dir}/{path}")

        prefix = f"{USER_DOCS_REPO_DIR}/"
        if resolved.startswith(prefix) and resolved.endswith(".md"):
            doc = resolved[len(prefix) :]
            page = self.published.get(doc)
            if page is not None:
                self.refs.append(LinkRef(self.source_doc, trimmed, page, fragment))
                return f"{page}#{fragment}" if fragment else page
            if doc not in EXCLUDED_GUIDES:
                # A guide that simply isn't there — almost always a typo or a
                # rename. Report it once here (rather than again as a missing
                # repo path below) and still emit a URL so the page renders.
                self._note(
                    trimmed,
                    f"points at docs/user/{doc}, which is not a published guide",
                )
                return self._repo_url(resolved, fragment, directory=False)
            # An excluded guide (style-guide.md) still has to exist; fall
            # through so a rename is caught like any other repo path.

        if not resolved:
            return REPO_URL  # a link to the repository root

        if resolved == ".." or resolved.startswith("../"):
            self._note(trimmed, "resolves outside the repository")
            return None

        target = self.repo_root / resolved
        try:
            inside = target.resolve().is_relative_to(self.repo_root.resolve())
        except (OSError, ValueError):
            inside = False
        if not inside:
            # A symlink or an odd path that leaves the tree: never stat further.
            self._note(trimmed, "resolves outside the repository")
            return None

        if target.is_dir():
            return self._repo_url(resolved, fragment, directory=True)
        if not target.exists():
            self._note(
                trimmed, f"points at {resolved}, which does not exist in the repository"
            )
        return self._repo_url(resolved, fragment, directory=False)


# ---------------------------------------------------------------------------
# Page shell
# ---------------------------------------------------------------------------


@dataclass
class Guide:
    doc: str
    page: str
    title: str
    summary: str
    body: str
    anchors: set[str] = field(default_factory=set)
    refs: list[LinkRef] = field(default_factory=list)
    duplicate_anchors: list[tuple[str, str]] = field(default_factory=list)

    @property
    def nav_label(self) -> str:
        """A short label for the sidebar.

        Some guides carry a subtitle in their H1 ("Dialect: put the app in your
        own words"); the sidebar wants the noun the hub uses for it.
        """
        head = self.title.split(":", 1)[0].strip()
        return head if head else self.title


_TAG_RE = re.compile(r"<[^>]+>")


def _summarize(body_html: str, limit: int = 155) -> str:
    """A plain-text meta description from the first rendered paragraph."""
    match = re.search(r"<p>(.*?)</p>", body_html, re.S)
    if not match:
        return "Caller's Compendium user guide."
    text = html_module.unescape(_TAG_RE.sub("", match.group(1)))
    text = " ".join(text.split())
    if len(text) <= limit:
        return text
    clipped = text[:limit].rsplit(" ", 1)[0]
    return f"{clipped}…"


def _nav_order(guides: list[str], hub_source: str) -> list[str]:
    """Guide order for the sidebar, taken from the hub's own link order.

    The hub (``docs/user/README.md``) is the curated front door, so it — not
    this script — decides the reading order. Anything the hub doesn't link is
    appended alphabetically so a new guide still shows up.
    """
    ordered: list[str] = []
    for match in re.finditer(r"\]\(([^)\s]+)\)", hub_source):
        target = _split_fragment(match.group(1).strip())[0]
        if "/" in target or not target.endswith(".md"):
            continue
        if target in guides and target != HUB_DOC and target not in ordered:
            ordered.append(target)
    ordered += [
        doc for doc in guides if doc != HUB_DOC and doc not in ordered
    ]
    return ordered


def _head(title: str, description: str, page: str) -> str:
    full_title = (
        "User guide — Caller's Compendium"
        if page == "index.html"
        else f"{title} — Caller's Compendium user guide"
    )
    canonical = f"{SITE_URL}guide/{'' if page == 'index.html' else page}"
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>{escape_text(full_title)}</title>
  <meta name="description" content="{escape_attr(description)}" />
  <link rel="canonical" href="{escape_attr(canonical)}" />
  <link rel="icon" href="../assets/favicon.svg" type="image/svg+xml" />
  <link rel="stylesheet" href="../styles.css" />

  <!-- Open Graph / social preview -->
  <meta property="og:type" content="article" />
  <meta property="og:title" content="{escape_attr(full_title)}" />
  <meta property="og:description" content="{escape_attr(description)}" />
  <meta property="og:url" content="{escape_attr(canonical)}" />
  <meta property="og:image" content="../assets/social-card.svg" />
  <meta name="twitter:card" content="summary_large_image" />
</head>"""


_HEADER = f"""  <header class="site-header">
    <div class="wrap header-inner">
      <a class="brand" href="../" aria-label="Caller's Compendium home">
        <img src="../assets/logo.svg" alt="" width="34" height="34" />
        <span>Caller's Compendium</span>
      </a>
      <nav class="site-nav" aria-label="Primary">
        <a href="../#features">Features</a>
        <a href="./">User guide</a>
        <a href="../#feedback">Feedback</a>
        <a href="{REPO_URL}" rel="noopener">GitHub</a>
        <a class="nav-cta" href="../#downloads">Download</a>
      </nav>
    </div>
  </header>"""


_FOOTER = f"""  <footer class="site-footer">
    <div class="wrap footer-inner">
      <div class="footer-brand">
        <img src="../assets/logo.svg" alt="" width="28" height="28" />
        <div>
          <p class="footer-name">Caller's Compendium</p>
          <p class="tiny">Open-source, local-first software for dance callers.</p>
        </div>
      </div>
      <nav class="footer-links" aria-label="Footer">
        <a href="../">Home</a>
        <a href="./">User guide</a>
        <a href="{REPO_URL}" rel="noopener">Source code</a>
        <a href="{REPO_URL}/releases" rel="noopener">Releases</a>
        <a href="../privacy/">Privacy</a>
        <a href="{REPO_URL}/blob/main/LICENSE" rel="noopener">License (AGPL-3.0-only)</a>
        <a href="mailto:{CONTACT_EMAIL}">Contact</a>
      </nav>
    </div>
    <div class="wrap footer-fine">
      <p class="tiny">These pages are generated from
        <a href="{REPO_TREE_BASE}/docs/user" rel="noopener">docs/user/</a> — the same
        Markdown the app reads offline. Spotted something wrong?
        <a href="{REPO_URL}/issues/new/choose" rel="noopener">Tell us</a>.</p>
    </div>
  </footer>"""


def _sidebar(current_page: str, entries: list[tuple[str, str]]) -> str:
    """The guide switcher: site chrome, never part of the rendered Markdown.

    A ``<details>`` disclosure so a narrow screen can fold fifteen links away
    without a line of JavaScript (the site ships none, and the guide pages add
    none). It is ``open`` by default, so the list is there for a reader with CSS
    disabled, with JavaScript off, or on a printout.
    """
    items = [
        '<li><a href="./"'
        + (' aria-current="page"' if current_page == "index.html" else "")
        + ">All guides</a></li>"
    ]
    for page, label in entries:
        current = ' aria-current="page"' if page == current_page else ""
        items.append(
            f'<li><a href="{escape_attr(page)}"{current}>{escape_text(label)}</a></li>'
        )
    return (
        '<nav class="guide-nav" aria-label="User guides">'
        "<details open><summary>User guide</summary>"
        f"<ul>{''.join(items)}</ul></details></nav>"
    )


def _breadcrumb(title: str, page: str) -> str:
    if page == "index.html":
        trail = '<a href="../">Home</a> <span aria-hidden="true">›</span> User guide'
    else:
        trail = (
            '<a href="../">Home</a> <span aria-hidden="true">›</span> '
            f'<a href="./">User guide</a> <span aria-hidden="true">›</span> '
            f"{escape_text(title)}"
        )
    return f'<nav class="guide-breadcrumb" aria-label="Breadcrumb">{trail}</nav>'


def build_page(guide: Guide, entries: list[tuple[str, str]]) -> str:
    # The skip link targets the article, not <main>, so it lands past the guide
    # switcher rather than on top of it. <main id="main"> stays as the landmark.
    # The guide's own `# Heading` is the page's only <h1>; the shell adds none.
    return "\n".join(
        [
            _head(guide.title, guide.summary, guide.page),
            "<body>",
            '  <a class="skip-link" href="#guide-content">Skip to content</a>',
            "",
            _HEADER,
            "",
            '  <main id="main">',
            '    <div class="wrap guide-layout">',
            f"      {_sidebar(guide.page, entries)}",
            '      <article class="guide-body" id="guide-content" tabindex="-1">',
            f"        {_breadcrumb(guide.title, guide.page)}",
            f"        {guide.body}",
            "      </article>",
            "    </div>",
            "  </main>",
            "",
            _FOOTER,
            "</body>",
            "</html>",
            "",
        ]
    )


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------


def render_guides(
    user_docs: Path = USER_DOCS, *, phone: bool = False
) -> list[Guide]:
    """Render every published guide to HTML (no files written).

    The site shows every guide in full. ``phone`` leaves out the passages about
    a hardware keyboard, as the app does on a phone, for checking links only.
    """
    docs = discover_guides(user_docs)
    published = {doc: output_name(doc) for doc in docs}
    # `docs/user` sits two levels under the repo root, in the real tree and in
    # the synthetic ones the tests build. Repo-relative link targets are
    # verified against this.
    repo_root = user_docs.resolve().parents[1]

    # Two guides must never map to the same page. The obvious way to trip this
    # is adding `index.md` alongside the `README.md` hub: both want
    # `index.html`, one would silently overwrite the other, and link checking
    # would then validate anchors against the wrong document.
    collisions: dict[str, list[str]] = {}
    for doc, page in published.items():
        collisions.setdefault(page, []).append(doc)
    for page, docs_for_page in sorted(collisions.items()):
        if len(docs_for_page) > 1:
            names = ", ".join(f"docs/user/{doc}" for doc in sorted(docs_for_page))
            _fail(
                f"{names} would all publish as guide/{page}. "
                f"Rename all but one ({HUB_DOC} is the guide hub and owns "
                f"guide/index.html)."
            )

    guides: list[Guide] = []
    for doc in docs:
        source = (user_docs / doc).read_text(encoding="utf-8")
        if phone:
            source = _SYNC.phone_text(source)
        resolver = GuideLinkResolver(doc, published, repo_root)
        image_dir = user_docs / "images"

        def image_resolver(href: str, *, source_doc: str = doc) -> Optional[str]:
            return _resolve_image(user_docs, image_dir, source_doc, href)

        result = render(
            source,
            link_resolver=resolver,
            image_resolver=image_resolver,
        )
        title = result.title or doc[: -len(".md")].replace("-", " ").capitalize()
        guides.append(
            Guide(
                doc=doc,
                page=published[doc],
                title=title,
                summary=_summarize(result.html),
                body=result.html,
                anchors=result.anchors,
                refs=resolver.refs,
                duplicate_anchors=[
                    (heading.anchor, heading.text)
                    for heading in result.duplicate_anchors
                ],
            )
        )
    return guides


def _resolve_image(
    user_docs: Path, image_dir: Path, source_doc: str, href: str
) -> Optional[str]:
    """The published path for an image ``href``, or None if it cannot ship."""
    if not href or href.startswith(("/", "\\", "#")):
        return None
    candidate = (user_docs / source_doc).parent / href
    try:
        relative = candidate.resolve().relative_to(image_dir.resolve())
    except ValueError:
        return None
    if not (image_dir / relative).is_file():
        return None
    return f"images/{relative.as_posix()}"


def check_anchors(guides: list[Guide]) -> list[str]:
    """No two headings in a guide may slug to the same anchor. Returns errors.

    GitHub would dedup with a ``-1`` suffix and the in-app reader lets the last
    heading win, so a collision means one ``#fragment`` points at three
    different places. Fail and let the author retitle the heading instead.
    """
    errors: list[str] = []
    for guide in guides:
        for anchor, text in guide.duplicate_anchors:
            errors.append(
                f"docs/user/{guide.doc}: the heading \"{text}\" repeats the "
                f"anchor #{anchor} — rename one of them so every cross-link "
                f"lands somewhere unambiguous."
            )
    return errors


def check_links(guides: list[Guide]) -> list[str]:
    """Every link a guide emits must resolve. Returns errors.

    Three kinds are checked, all naming the source ``.md`` and the link exactly
    as it was authored:

    * a link to another published guide, and its ``#fragment``;
    * a link to a ``docs/user/*.md`` that isn't published (a typo or a rename);
    * a link to any other path **inside the repository**, which must exist on
      disk — so ``../design/serch.md`` fails here instead of shipping as a live
      404 on GitHub.

    Absolute URLs (``https://…/issues``, ``mailto:``) are not repo paths and are
    deliberately left alone; verifying those would need the network.
    """
    anchors = {guide.page: guide.anchors for guide in guides}
    errors: list[str] = []
    for guide in guides:
        for ref in guide.refs:
            if ref.problem is not None:
                errors.append(
                    f"docs/user/{guide.doc}: link {ref.href} {ref.problem}"
                )
                continue
            if ref.target_page is None:
                continue
            if ref.fragment and ref.fragment not in anchors[ref.target_page]:
                errors.append(
                    f"docs/user/{guide.doc}: link {ref.href} has no matching "
                    f"heading (no #{ref.fragment} in {ref.target_page})"
                )
    return errors


def check_phone_links(user_docs: Path = USER_DOCS) -> list[str]:
    """No link the app shows on a phone may point at a heading it hides there.

    A phone leaves out the passages about a hardware keyboard
    (``docs/user/style-guide.md``, "Passages about a keyboard"), headings
    included. A link broken everywhere is ``check_links``'s to report.
    """
    everywhere = set(check_links(render_guides(user_docs)))
    return [
        f"{error} on a phone, where keyboard passages are left out"
        for error in check_links(render_guides(user_docs, phone=True))
        if error not in everywhere
    ]


# Images that are purely decorative, as ``(guide file, destination as authored)``.
# Only these may have empty alt text (docs/user/style-guide.md, "Alt-text
# policy"). It starts empty on purpose: today every image carries alt text, and an
# exemption is a decision to add by name, with the image in the same change.
DECORATIVE_IMAGES: frozenset[tuple[str, str]] = frozenset()

# Alt text that says nothing a screen-reader user could use.
_GENERIC_ALT = frozenset(
    {"image", "images", "img", "picture", "photo", "graphic", "screenshot", "screen shot"}
)


def _has_text(alt: str) -> bool:
    """Whether alt text says anything: punctuation or whitespace alone does not."""
    return any(char.isalnum() for char in alt)


def _is_generic_alt(alt: str, dest: str) -> bool:
    """Whether ``alt`` is just the file name or a bare placeholder word."""
    text = alt.strip().lower().rstrip(".:!")
    name = dest.replace("\\", "/").rsplit("/", 1)[-1].lower()
    stem = name.rsplit(".", 1)[0]
    return text in _GENERIC_ALT or text in {dest.lower(), name, stem}


def check_images(
    user_docs: Path = USER_DOCS,
    decorative: frozenset[tuple[str, str]] = DECORATIVE_IMAGES,
) -> list[str]:
    """Every image outside fenced code needs real alt text and a real file.

    ``docs/user/style-guide.md`` says every image **must** have alt text; nothing
    enforced it, and a missing image file only turned the picture into a text
    caption instead of failing. This reads every ``docs/user/*.md``, published or
    not (the style guide is the unpublished one), because the policy is about the
    docs, not the site. Examples inside fenced code (the style guide's own) are
    not images and are skipped, at any nesting depth, because the images come
    from the renderer itself. It reports the guide and line of each problem:

    * empty alt text, unless ``(guide, destination)`` is in ``decorative``;
    * alt text that is the file name or a bare "image"/"screenshot";
    * a destination that does not resolve to a file under ``docs/user/images/``;
    * a ``decorative`` entry whose image is gone or whose every use now has alt
      text.

    "An image" is whatever the renderer parses as one (``![alt](path)``); a raw
    HTML ``<img>`` or a reference-style ``![alt][ref]`` is not an image to it and
    renders as literal text, so write images in the first form. Reports the line
    holding the image's closing ``)`` (its last line, if it wraps).
    """
    image_dir = user_docs / "images"
    errors: list[str] = []
    seen: dict[tuple[str, str], list[str]] = {}
    for path in sorted(user_docs.glob("*.md"), key=lambda p: p.name):
        doc = path.name
        # The renderer is the only judge of what an image is; see
        # RenderResult.images.
        for image in render(path.read_text(encoding="utf-8")).images:
            key = (doc, image.dest)
            seen.setdefault(key, []).append(image.alt)
            problems: list[str] = []
            if not _has_text(image.alt):
                if key not in decorative:
                    problems.append(
                        "has no alt text (describe what it shows, or, if it is "
                        f"purely decorative, add ({doc!r}, {image.dest!r}) to "
                        "DECORATIVE_IMAGES in tools/site/render_user_docs.py)"
                    )
            elif _is_generic_alt(image.alt, image.dest):
                problems.append(
                    f"alt text {image.alt!r} is its file name or a bare "
                    "placeholder (describe what the image shows)"
                )
            if _resolve_image(user_docs, image_dir, doc, image.dest) is None:
                problems.append(
                    "does not resolve to a file under docs/user/images/ (a "
                    "missing file ships as a text caption, not an image)"
                )
            if problems:
                errors.append(
                    f"docs/user/{doc}:{image.line}: image {image.dest} "
                    + "; ".join(problems)
                    + "."
                )
    for doc, dest in sorted(decorative):
        if (doc, dest) not in seen:
            errors.append(
                f"DECORATIVE_IMAGES lists ({doc!r}, {dest!r}) but docs/user/{doc} "
                "has no such image; remove the stale exemption."
            )
        elif all(_has_text(alt) for alt in seen[(doc, dest)]):
            errors.append(
                f"DECORATIVE_IMAGES lists ({doc!r}, {dest!r}) but every use of "
                "that image now has alt text; remove the exemption."
            )
    return errors


def check_guides(guides: list[Guide]) -> list[str]:
    """All build-blocking problems in the rendered guide set."""
    return check_anchors(guides) + check_links(guides)


_SITE_GUIDE_HREF = re.compile(r'href="(guide/[^"#]*)(#[^"]*)?"')

# Any GitHub blob/tree URL for this repo, wherever it appears in the built site.
_REPO_URL_RE = re.compile(re.escape(REPO_URL) + r"/(blob|tree)/main/([^\"'#\s>]*)")


def check_repo_urls(out: Path, repo_root: Path = REPO_ROOT) -> list[str]:
    """Every repo URL in the *built site* must match the working tree.

    A corpus-level backstop over the rendered HTML rather than over the
    resolver's return values, because the page shell (header, footer,
    breadcrumb) writes repo links directly and never goes through
    :class:`GuideLinkResolver` — so the ``tree/``-vs-``blob/`` rule and the
    existence check would otherwise not apply to them. The landing and privacy
    pages copied into the site are covered too.

    Asserts the property, not examples: for every ``blob``/``tree`` URL, the
    path exists, and ``blob`` means file while ``tree`` means directory.
    """
    seen: dict[tuple[str, str], str] = {}
    for page in sorted(out.rglob("*.html")):
        rel = page.relative_to(out).as_posix()
        for kind, raw in _REPO_URL_RE.findall(page.read_text(encoding="utf-8")):
            path = html_module.unescape(raw).rstrip("/")
            if path:
                seen.setdefault((kind, path), rel)

    errors: list[str] = []
    for (kind, path), page in sorted(seen.items()):
        url = f"{REPO_URL}/{kind}/main/{path}"
        target = repo_root / path
        try:
            inside = target.resolve().is_relative_to(repo_root.resolve())
        except (OSError, ValueError):
            inside = False
        if path == ".." or path.startswith("../") or not inside:
            errors.append(f"{page}: {url} does not resolve inside the repository")
            continue
        if not target.exists():
            errors.append(
                f"{page}: {url} points at {path}, which does not exist in the repository"
            )
            continue
        if target.is_dir() and kind != "tree":
            errors.append(f"{page}: {url} is a directory and must use tree/, not blob/")
        elif target.is_file() and kind != "blob":
            errors.append(f"{page}: {url} is a file and must use blob/, not tree/")
    return errors


def check_site_links(out: Path, guides: list[Guide]) -> list[str]:
    """Hand-written ``guide/…`` links on the rest of the site must resolve.

    ``site/index.html`` links straight at ten guide pages, so renaming or
    removing a guide would silently 404 the home page. Those links live outside
    ``docs/user/`` and so are invisible to :func:`check_links`; check them here
    against what was actually rendered.
    """
    pages = {guide.page for guide in guides}
    anchors = {guide.page: guide.anchors for guide in guides}
    errors: list[str] = []
    for source in sorted(out.rglob("*.html")):
        if source.parent == out / "guide":
            continue  # already covered by check_links
        rel = source.relative_to(out).as_posix()
        for target, fragment in _SITE_GUIDE_HREF.findall(source.read_text("utf-8")):
            page = target[len("guide/") :] or "index.html"
            if page not in pages:
                errors.append(
                    f"site/{rel}: links to {target}, which is not a rendered guide"
                )
                continue
            anchor = fragment[1:] if fragment else ""
            if anchor and anchor not in anchors[page]:
                errors.append(
                    f"site/{rel}: link {target}{fragment} has no matching heading"
                )
    return errors


def _guard_out_dir(out: Path) -> None:
    """Only ever delete a directory we can prove is disposable.

    ``build_site`` wipes ``out`` before writing, so this is an **allow-list**,
    not a blocklist: the directory must not exist yet, be empty, or sit
    **strictly below** ``build/`` or the system temp directory (but not inside
    this checkout, which may itself live under the temp directory).

    Strictly below matters. Those two roots are *containers* of build outputs,
    never outputs themselves: ``--out build`` would wipe every other build
    product beside the site, and ``--out "$TMPDIR"`` would wipe the whole
    per-user temp directory — on Linux CI ``tempfile.gettempdir()`` is literally
    ``/tmp``, so that would take other processes' state with it. They are
    refused explicitly, before the "empty directory" allowance, so the answer
    doesn't depend on whether they happen to be empty right now.
    """
    resolved = out.resolve()
    safe_roots = (
        (REPO_ROOT / "build").resolve(),
        Path(tempfile.gettempdir()).resolve(),
    )

    if (
        resolved == Path(resolved.anchor)
        or resolved == REPO_ROOT.resolve()
        or resolved in safe_roots
    ):
        _fail(
            f"refusing to use a protected path as --out: {resolved} "
            f"(use a subdirectory, e.g. build/site)"
        )
    if not resolved.exists():
        return  # nothing to destroy
    if not resolved.is_dir():
        _fail(f"--out exists and is not a directory: {resolved}")

    # The temp root's allowance stops at the checkout: a clone that itself
    # lives under the temp directory would otherwise let `--out app`, or a
    # directory holding the clone, through. Inside it only build/ is disposable.
    repo = REPO_ROOT.resolve()
    in_checkout = resolved == repo or repo in resolved.parents or resolved in repo.parents
    for root in safe_roots:
        if root in resolved.parents and (root == safe_roots[0] or not in_checkout):
            return
    if not any(resolved.iterdir()):
        return  # empty: safe to replace
    _fail(
        f"refusing to erase {resolved}: --out must be a new or empty "
        f"directory, or sit below build/ or a temp directory (outside this "
        f"checkout, unless below its build/)."
    )


def _stage_image_assets(source: Path, target: Path) -> None:
    """Copy regular image assets without dereferencing repository symlinks."""
    target.mkdir(parents=True, exist_ok=True)
    for asset in sorted(source.iterdir()):
        if asset.is_symlink():
            _fail(f"refusing to publish symlinked image asset: {asset}")
        if asset.is_file():
            shutil.copy2(asset, target / asset.name)


def build_site(out: Path, site_dir: Path = SITE_DIR, user_docs: Path = USER_DOCS) -> list[Guide]:
    """Stage a complete site (``site/`` + rendered ``guide/``) into ``out``."""
    if not (site_dir / "index.html").is_file():
        _fail(f"missing landing page: {site_dir / 'index.html'}")

    guides = render_guides(user_docs)
    hub_source = (user_docs / HUB_DOC).read_text(encoding="utf-8")
    by_doc = {guide.doc: guide for guide in guides}
    entries = [
        (by_doc[doc].page, by_doc[doc].nav_label)
        for doc in _nav_order([guide.doc for guide in guides], hub_source)
    ]

    _guard_out_dir(out)
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(site_dir, out)

    guide_dir = (out / "guide").resolve()
    guide_dir.mkdir(parents=True, exist_ok=True)
    image_source = user_docs / "images"
    if image_source.is_dir():
        _stage_image_assets(image_source, guide_dir / "images")
    for guide in guides:
        target = (guide_dir / guide.page).resolve()
        if target.parent != guide_dir:
            _fail(f"refusing to write outside {guide_dir}: {target}")
        target.write_text(build_page(guide, entries), encoding="utf-8")
    return guides


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out",
        type=Path,
        default=DEFAULT_OUT,
        help=(
            "directory to stage the complete site into (default: build/site). "
            "It is erased and rewritten, so it must be new, empty, or sit below "
            "build/ or a temp directory — never build/ or $TMPDIR themselves."
        ),
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="render into a temporary directory to validate links; no writes.",
    )
    args = parser.parse_args(argv)

    def report(errors: list[str]) -> None:
        for error in errors:
            print(f"::error::{error}")
        print(
            "::error::the user guides did not pass their integrity check — "
            "fix the sources listed above."
        )

    if args.check:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "site"
            guides = build_site(out)
            errors = (
                check_guides(guides)
                + check_phone_links()
                + check_images()
                + check_site_links(out, guides)
                + check_repo_urls(out)
            )
            if errors:
                report(errors)
                return 1
            print(
                f"OK: {len(guides)} user guides render with all links resolving "
                "and every image has alt text."
            )
            return 0

    guides = build_site(args.out)
    errors = (
        check_guides(guides)
        + check_phone_links()
        + check_images()
        + check_site_links(args.out, guides)
        + check_repo_urls(args.out)
    )
    if errors:
        report(errors)
        return 1

    try:
        shown = args.out.resolve().relative_to(REPO_ROOT)
    except ValueError:
        shown = args.out.resolve()
    print(f"Rendered {len(guides)} user guides into {shown}/guide/ (site staged in {shown}/).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
