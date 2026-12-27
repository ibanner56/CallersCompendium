#!/usr/bin/env python3
"""Offline tests for ``render_user_docs.py`` — the hosted user-guide builder.

Pure-stdlib and assert-based (no pytest, matching every other ``test_*.py`` in
``tools/``). Run directly::

    python3 tools/site/test_render_user_docs.py

What it proves:

* **Link classification matches the app.** A relative link to a published guide
  becomes its rendered page; a link that leaves ``docs/user/`` (or points at a
  deliberately unpublished guide like ``style-guide.md``) becomes a GitHub URL —
  ``tree/`` for a directory, ``blob/`` for a file — mirroring
  ``UserGuideDocs.resolveLink``.
* **Every repo-relative target is verified on disk.** A typo'd off-site path
  (``../design/serch.md``) fails the build rather than shipping as a live 404,
  and a link that escapes the repository is refused outright. Absolute URLs and
  ``mailto:`` are passed through untouched and never stat'ed.
* **Repo URLs are re-checked over the built HTML**, so the page shell's own
  links — which bypass the resolver entirely — are covered by the same
  existence and ``blob``-vs-``tree`` rule.
* **The real corpus builds clean.** Every guide under ``docs/user/`` renders,
  and every on-site link *and* ``#fragment`` resolves — this is the gate that
  keeps a cross-link from silently 404-ing on the site.
* **Nothing escapes the output directory**, and no external JS/CSS/CDN
  reference is ever emitted.
* **The hand-written pages say what the app says.** The home page and both
  privacy-policy copies name the licence by the app's SPDX id and Perform mode
  by its in-app name.
"""

from __future__ import annotations

import contextlib
import html
import io
import re
import shutil
import sys
import tempfile
import urllib.parse
from html.parser import HTMLParser
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import render_user_docs as rud  # noqa: E402
import markdown_to_html as mth  # noqa: E402
from markdown_to_html import render  # noqa: E402

REPO_ROOT = rud.REPO_ROOT

_VOID = {"area", "base", "br", "col", "hr", "img", "input", "link", "meta", "source"}


class _Balance(HTMLParser):
    """Minimal well-formedness check: every non-void tag must be closed."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.stack: list[str] = []
        self.errors: list[str] = []

    def handle_starttag(self, tag: str, attrs) -> None:
        if tag not in _VOID:
            self.stack.append(tag)

    def handle_endtag(self, tag: str) -> None:
        if tag in _VOID:
            return
        if not self.stack:
            self.errors.append(f"stray </{tag}>")
            return
        if self.stack[-1] != tag:
            self.errors.append(f"</{tag}> closes <{self.stack[-1]}>")
            return
        self.stack.pop()


def _assert_balanced(html: str, label: str) -> None:
    parser = _Balance()
    parser.feed(html)
    parser.close()
    assert not parser.errors, f"{label}: {parser.errors}"
    assert not parser.stack, f"{label}: unclosed {parser.stack}"


def _make_docs(root: Path) -> Path:
    """A miniature repo tree exercising every link classification."""
    user = root / "docs" / "user"
    user.mkdir(parents=True)
    design = root / "docs" / "design"
    design.mkdir(parents=True)
    # Off-site link targets are now verified against the working tree, so the
    # fixture has to contain the files (and directories) its guides point at.
    (design / "ux.md").write_text("# UX\n", encoding="utf-8")
    (root / "CONTRIBUTING.md").write_text("# Contributing\n", encoding="utf-8")
    (user / "README.md").write_text(
        "# User Guide\n\n"
        "Welcome to the guides.\n\n"
        "1. [Installation](installation.md)\n"
        "2. [Imports](imports.md)\n\n"
        "Contributors: read the [style guide](style-guide.md).\n"
        "Designers: see the [design docs](../design/ux.md) and "
        "[contributing](../../CONTRIBUTING.md).\n",
        encoding="utf-8",
    )
    (user / "installation.md").write_text(
        "# Installation\n\n"
        "Install it.\n\n"
        "## Install on Linux\n\n"
        "See [imports](./imports.md#bring-dances-in) and "
        "[back to the top](#installation).\n"
        "Also the [hub](./README.md) and [the web](https://example.com/x).\n",
        encoding="utf-8",
    )
    (user / "imports.md").write_text(
        "# Imports\n\n"
        "Bring dances in.\n\n"
        "## Bring dances in\n\n"
        "Back to [installation](installation.md#install-on-linux).\n",
        encoding="utf-8",
    )
    (user / "style-guide.md").write_text("# Style guide\n\nContributors only.\n", encoding="utf-8")
    return user


# ---------------------------------------------------------------------------
# Discovery and output naming
# ---------------------------------------------------------------------------


def test_style_guide_exclusion_is_single_sourced() -> None:
    assert "style-guide.md" in rud.EXCLUDED_GUIDES


def test_discovery_skips_excluded_guides() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        assert rud.discover_guides(user) == ["README.md", "imports.md", "installation.md"]


def test_output_name_maps_the_hub_to_the_index() -> None:
    assert rud.output_name("README.md") == "index.html"
    assert rud.output_name("perform.md") == "perform.html"
    assert rud.output_name("backup-portability.md") == "backup-portability.html"


def test_output_name_rejects_path_traversal() -> None:
    for name in (
        "../evil.md",
        "../../etc/passwd.md",
        "nested/guide.md",
        "..\\evil.md",
        "a\x00b.md",
        "-rf.md",
        "..md",
    ):
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                rud.output_name(name)
        except SystemExit as exc:
            assert exc.code == 2, name
        else:  # pragma: no cover - only on a regression
            raise AssertionError(f"unsafe name accepted: {name!r}")


def test_build_refuses_protected_output_directories() -> None:
    """The guard is an allow-list: only a new, empty, build/ or temp path."""
    refused = [
        REPO_ROOT,
        rud.SITE_DIR,
        rud.DOCS_ROOT,
        rud.SITE_DIR / "guide",
        REPO_ROOT / "app",
        REPO_ROOT / "tools",
        REPO_ROOT / ".github",
        REPO_ROOT / "app" / "lib",
        Path.home(),
    ]
    for target in refused:
        if not target.exists():
            continue
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                rud._guard_out_dir(target)
        except SystemExit as exc:
            assert exc.code == 2, target
        else:  # pragma: no cover - only on a regression
            raise AssertionError(f"protected path accepted as --out: {target}")


def test_build_refuses_the_build_and_temp_roots_themselves() -> None:
    """`--out build` or `--out "$TMPDIR"` would wipe a whole container dir.

    `build_site` rmtree's `--out`, so accepting the roots means erasing every
    other build product, or — on Linux CI, where `tempfile.gettempdir()` is
    literally `/tmp` — other processes' state.

    The roots MUST be computed the way the guard computes them. Hardcoding
    `/tmp` passes vacuously on macOS, where `/tmp` resolves to `/private/tmp`
    and is *not* `tempfile.gettempdir()` (`/var/folders/.../T`), so the path
    falls through to the "not empty" refusal and the real defect stays hidden.
    """
    for target in (REPO_ROOT / "build", Path(tempfile.gettempdir())):
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                rud._guard_out_dir(target)
        except SystemExit as exc:
            assert exc.code == 2, target
        else:  # pragma: no cover - only on a regression
            raise AssertionError(f"container root accepted as --out: {target}")


@contextlib.contextmanager
def _probe_below_build():
    """A non-empty directory strictly below the checkout's `build/`.

    Under a name of its own each time. With one fixed name, two runs of these
    tests in one checkout shared the directory, and whichever finished first
    removed it under the other.
    """
    build = REPO_ROOT / "build"
    build.mkdir(exist_ok=True)
    probe = Path(tempfile.mkdtemp(prefix="_guard_probe_", dir=build))
    try:
        (probe / "index.html").write_text("x", encoding="utf-8")
        yield probe
    finally:
        shutil.rmtree(probe, ignore_errors=True)


def test_guard_still_protects_a_checkout_that_lives_under_the_temp_dir() -> None:
    """Regression: with the checkout itself below the system temp directory
    (a CI runner's or an agent's scratch clone), every path in the repository
    sat "strictly below" a safe root, so `--out app` was accepted and
    `build_site` would have erased it; so was a directory that holds the
    clone. The temp allowance must not reach into the checkout or above it;
    build/ inside it stays allowed."""
    real = tempfile.gettempdir
    tempfile.gettempdir = lambda: str(REPO_ROOT.resolve().parent.parent)
    try:
        for target in (REPO_ROOT / "app", REPO_ROOT / "tools", REPO_ROOT.parent):
            try:
                with contextlib.redirect_stdout(io.StringIO()):
                    rud._guard_out_dir(target)
            except SystemExit as exc:
                assert exc.code == 2, target
            else:  # pragma: no cover - only on a regression
                raise AssertionError(f"checkout path accepted as --out: {target}")
        with _probe_below_build() as below_build:
            rud._guard_out_dir(below_build)
    finally:
        tempfile.gettempdir = real


def test_build_allows_directories_strictly_below_build_and_temp() -> None:
    """Non-empty is fine *below* a root — that is the whole allowance."""
    with tempfile.TemporaryDirectory() as tmp:
        below_temp = Path(tmp) / "staged"
        below_temp.mkdir()
        (below_temp / "index.html").write_text("x", encoding="utf-8")
        rud._guard_out_dir(below_temp)

    with _probe_below_build() as below_build:
        rud._guard_out_dir(below_build)


def test_build_allows_new_empty_build_and_temp_directories() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        rud._guard_out_dir(root / "does-not-exist-yet")  # new
        (root / "empty").mkdir()
        rud._guard_out_dir(root / "empty")  # empty
        (root / "full").mkdir()
        (root / "full" / "x.txt").write_text("x", encoding="utf-8")
        rud._guard_out_dir(root / "full")  # under the temp dir
        rud._guard_out_dir(REPO_ROOT / "build" / "site")  # under build/


def test_guides_cannot_collide_on_one_output_page() -> None:
    """`index.md` would silently overwrite the README.md hub — refuse instead."""
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "index.md").write_text("# Impostor\n\nHello.\n", encoding="utf-8")
        try:
            with contextlib.redirect_stdout(io.StringIO()) as captured:
                rud.render_guides(user)
        except SystemExit as exc:
            assert exc.code == 2
            assert "guide/index.html" in captured.getvalue()
        else:  # pragma: no cover - only on a regression
            raise AssertionError("index.md was allowed to overwrite the hub")


# ---------------------------------------------------------------------------
# Link classification (mirrors UserGuideDocs.resolveLink)
# ---------------------------------------------------------------------------


def _rendered(user: Path) -> dict[str, rud.Guide]:
    return {guide.doc: guide for guide in rud.render_guides(user)}


def test_relative_guide_links_become_pages() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        guides = _rendered(_make_docs(Path(tmp)))
        body = guides["installation.md"].body
        assert 'href="imports.html#bring-dances-in"' in body
        assert 'href="index.html"' in body, "a link to README.md must reach the hub"
        assert 'href="#installation"' in body, "same-page anchors stay on the page"
        assert ".md" not in re.sub(r"<code>.*?</code>", "", body)


def test_links_that_leave_the_guides_go_to_github() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        guides = _rendered(_make_docs(Path(tmp)))
        body = guides["README.md"].body
        assert f'href="{rud.REPO_BLOB_BASE}/docs/design/ux.md"' in body
        assert f'href="{rud.REPO_BLOB_BASE}/CONTRIBUTING.md"' in body


def test_repo_directories_get_tree_urls_and_files_get_blob_urls() -> None:
    """`blob/<ref>/<dir>` only 301-redirects to `tree/`; point straight at it."""
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        user = _make_docs(root)
        (user / "imports.md").write_text(
            "# Imports\n\n## Bring dances in\n\n"
            "The [design docs](../design/) and the [UX doc](../design/ux.md).\n",
            encoding="utf-8",
        )
        body = _rendered(user)["imports.md"].body
        assert f'href="{rud.REPO_TREE_BASE}/docs/design"' in body
        assert f'href="{rud.REPO_BLOB_BASE}/docs/design/ux.md"' in body
        assert f'href="{rud.REPO_BLOB_BASE}/docs/design"' not in body


def test_real_corpus_directory_links_use_tree_urls() -> None:
    """Markdown-authored directory links. The site-wide rule is asserted by
    `test_every_repo_url_in_the_staged_site_matches_the_working_tree`; this
    pins the resolver's half of it."""
    bodies = "".join(guide.body for guide in rud.render_guides())
    assert f'href="{rud.REPO_TREE_BASE}/docs/design"' in bodies
    assert f'href="{rud.REPO_BLOB_BASE}/docs/design"' not in bodies
    # ...and a real file link still uses blob/.
    assert f'href="{rud.REPO_BLOB_BASE}/docs/design/ux.md"' in bodies


def test_every_repo_url_in_the_staged_site_matches_the_working_tree() -> None:
    """Property over the *built* site, not the resolver's return values.

    The page shell writes repo links directly (the footer's `docs/user/`), so
    they never pass through `GuideLinkResolver` and an example-shaped assertion
    like "blob/main/docs/design is absent" happily passes while a different
    directory sits on `blob/` a few lines away. Assert the rule instead: for
    every blob/tree URL anywhere in the staged site — guide pages *and* the
    copied landing and privacy pages — the path exists, `blob` means file and
    `tree` means directory.
    """
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        assert rud.check_repo_urls(out) == []
        # Guard against the property passing vacuously on an empty match set.
        urls = set()
        for page in sorted(out.rglob("*.html")):
            urls |= set(rud._REPO_URL_RE.findall(page.read_text(encoding="utf-8")))
        kinds = {kind for kind, _ in urls}
        assert len(urls) >= 12, urls
        assert kinds == {"blob", "tree"}, kinds


def test_chrome_links_are_covered_by_the_repo_url_gate() -> None:
    """The footer's repo links are shell, not Markdown — they must be checked."""
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        page = (out / "guide" / "perform.html").read_text(encoding="utf-8")
        footer = page.split('<footer class="site-footer">')[1]
        assert f'{rud.REPO_TREE_BASE}/docs/user"' in footer
        assert f'{rud.REPO_BLOB_BASE}/docs/user' not in footer
        assert f'{rud.REPO_BLOB_BASE}/LICENSE' in footer


# The site's hand-written pages: the home page, and both copies of the privacy
# policy. Unlike the guide pages, nothing renders them, so nothing else keeps
# their wording in step with the app.
_HAND_WRITTEN_SITE_PAGES = (
    REPO_ROOT / "site" / "index.html",
    REPO_ROOT / "site" / "privacy" / "index.html",
    REPO_ROOT / "docs" / "dev" / "store-submission" / "privacy-policy.md",
)


def _app_licence_spdx() -> str:
    source = (REPO_ROOT / "app" / "lib" / "src" / "app_metadata.dart").read_text(encoding="utf-8")
    match = re.search(r"const String kAppLicenseSpdx = '([^']+)';", source)
    assert match, "app_metadata.dart no longer declares kAppLicenseSpdx"
    return match.group(1)


def test_hand_written_site_pages_name_the_licence_as_the_app_does() -> None:
    """Every AGPL licence name on these pages is the app's own SPDX id.

    The renderer's source is checked too, because it writes the guide pages'
    footer. None of these files credits ContraDB, whose licence is spelled
    differently, so any other spelling here names this project's licence
    wrongly.
    """
    spdx = _app_licence_spdx()
    assert spdx.startswith("AGPL-"), spdx
    for page in (*_HAND_WRITTEN_SITE_PAGES, Path(rud.__file__)):
        names = re.findall(r"AGPL-[0-9A-Za-z.+-]*[0-9A-Za-z+]", page.read_text(encoding="utf-8"))
        assert names, f"{page.relative_to(REPO_ROOT)} names no licence"
        wrong = sorted(set(names) - {spdx})
        assert not wrong, (
            f"{page.relative_to(REPO_ROOT)} names the licence {wrong}; the app says {spdx}"
        )


def test_the_home_page_names_perform_mode_as_the_app_does() -> None:
    """The home page and the site's README use the app's name for Perform mode."""
    arb = (REPO_ROOT / "app" / "lib" / "l10n" / "app_en.arb").read_text(encoding="utf-8")
    match = re.search(r'"settingsGeneralPerformanceHeader": "([^"]+)"', arb)
    assert match, "app_en.arb no longer has settingsGeneralPerformanceHeader"
    name = match.group(1)
    home = (REPO_ROOT / "site" / "index.html").read_text(encoding="utf-8")
    assert name in home, f"site/index.html never says {name!r}"
    for page in (REPO_ROOT / "site" / "index.html", REPO_ROOT / "site" / "README.md"):
        old_name = re.search(r"performance\s+mode", page.read_text(encoding="utf-8"), re.IGNORECASE)
        assert not old_name, (
            f"{page.relative_to(REPO_ROOT)} says {old_name.group(0)!r}; the app calls it {name!r}"
        )


def test_repo_url_gate_flags_a_wrong_kind_or_missing_path() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        (out / "index.html").write_text(
            f'<a href="{rud.REPO_BLOB_BASE}/docs/design">dir as blob</a>'
            f'<a href="{rud.REPO_TREE_BASE}/docs/ROADMAP.md">file as tree</a>'
            f'<a href="{rud.REPO_BLOB_BASE}/docs/nope.md">missing</a>'
            f'<a href="{rud.REPO_BLOB_BASE}/../outside.md">escaping</a>',
            encoding="utf-8",
        )
        errors = rud.check_repo_urls(out)
        assert len(errors) == 4, errors
        joined = "\n".join(errors)
        assert "must use tree/, not blob/" in joined
        assert "must use blob/, not tree/" in joined
        assert "does not exist in the repository" in joined
        assert "does not resolve inside the repository" in joined


def test_missing_repo_link_target_fails_the_build() -> None:
    """A typo'd off-site path must fail, not ship as a live 404 on GitHub."""
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "imports.md").write_text(
            "# Imports\n\n## Bring dances in\n\nSee the [search doc](../design/serch.md).\n",
            encoding="utf-8",
        )
        errors = rud.check_guides(rud.render_guides(user))
        assert len(errors) == 1, errors
        assert errors[0].startswith("docs/user/imports.md:")
        assert "../design/serch.md" in errors[0]
        assert "docs/design/serch.md" in errors[0]
        assert "does not exist" in errors[0]


def test_link_escaping_the_repository_is_rejected_not_stated() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "imports.md").write_text(
            "# Imports\n\n## Bring dances in\n\n"
            "[secrets](../../../../etc/passwd) and [up](../../..).\n",
            encoding="utf-8",
        )
        guides = rud.render_guides(user)
        errors = rud.check_guides(guides)
        assert len(errors) == 2, errors
        assert all("resolves outside the repository" in e for e in errors), errors
        # Nothing outside the tree may be linked at all.
        body = {g.doc: g for g in guides}["imports.md"].body
        assert "etc/passwd" not in body
        assert "<a " not in body


def test_absolute_urls_are_passed_through_and_never_treated_as_repo_paths() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "imports.md").write_text(
            "# Imports\n\n## Bring dances in\n\n"
            "[issues](https://github.com/ibanner56/CallersCompendium/issues), "
            "[new](https://github.com/ibanner56/CallersCompendium/issues/new/choose), "
            "[releases](https://github.com/ibanner56/CallersCompendium/releases), "
            "[web](https://example.com/x) and [mail](mailto:compendium@contra.dance).\n",
            encoding="utf-8",
        )
        guides = rud.render_guides(user)
        body = {g.doc: g for g in guides}["imports.md"].body
        for url in (
            "https://github.com/ibanner56/CallersCompendium/issues",
            "https://github.com/ibanner56/CallersCompendium/issues/new/choose",
            "https://github.com/ibanner56/CallersCompendium/releases",
            "https://example.com/x",
            "mailto:compendium@contra.dance",
        ):
            assert f'href="{url}"' in body, url
        assert rud.check_guides(guides) == []


def test_an_unpublished_but_existing_guide_still_resolves() -> None:
    """`style-guide.md` is excluded from the site but must exist in the repo."""
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        assert rud.check_guides(rud.render_guides(user)) == []
        (user / "style-guide.md").unlink()
        errors = rud.check_guides(rud.render_guides(user))
        assert len(errors) == 1, errors
        assert "docs/user/style-guide.md" in errors[0]
        assert "does not exist" in errors[0]


def test_unpublished_guide_links_go_to_github_not_a_dead_page() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        guides = _rendered(_make_docs(Path(tmp)))
        body = guides["README.md"].body
        assert f'href="{rud.REPO_BLOB_BASE}/docs/user/style-guide.md"' in body
        assert 'href="style-guide.html"' not in body


def test_external_links_are_left_alone() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        guides = _rendered(_make_docs(Path(tmp)))
        assert 'href="https://example.com/x"' in guides["installation.md"].body


def test_dangerous_links_are_dropped_even_from_a_guide() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "installation.md").write_text(
            "# Installation\n\n[boom](javascript:alert(1))\n", encoding="utf-8"
        )
        body = _rendered(user)["installation.md"].body
        assert "<a " not in body
        assert "javascript" not in body


# ---------------------------------------------------------------------------
# Link integrity
# ---------------------------------------------------------------------------


def test_check_links_flags_a_missing_fragment() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "installation.md").write_text(
            "# Installation\n\n## Install on Linux\n\n"
            "See [imports](./imports.md#no-such-heading).\n",
            encoding="utf-8",
        )
        errors = rud.check_links(rud.render_guides(user))
        assert len(errors) == 1, errors
        assert "no-such-heading" in errors[0]


def test_check_links_flags_a_link_to_a_guide_that_does_not_exist() -> None:
    """A typo'd or renamed cross-link must fail, not quietly become a 404.

    ``UserGuideDocs.resolveLink`` distinguishes this case (``GuideMissingLink``)
    from a genuine off-site link, and so must the build.
    """
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "installation.md").write_text(
            "# Installation\n\n## Install on Linux\n\n"
            "See [typo](./importz.md) and [ghost](./does-not-exist.md#nope).\n",
            encoding="utf-8",
        )
        errors = rud.check_guides(rud.render_guides(user))
        assert len(errors) == 2, errors
        joined = "\n".join(errors)
        assert "docs/user/installation.md" in joined
        assert "./importz.md" in joined and "docs/user/importz.md" in joined
        assert "./does-not-exist.md#nope" in joined


def test_a_missing_guide_link_is_flagged_even_though_it_renders() -> None:
    """The page still renders (with a GitHub URL); the build fails anyway."""
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "installation.md").write_text(
            "# Installation\n\n## Install on Linux\n\nSee [x](./gone.md).\n",
            encoding="utf-8",
        )
        guides = rud.render_guides(user)
        body = {g.doc: g for g in guides}["installation.md"].body
        assert f'href="{rud.REPO_BLOB_BASE}/docs/user/gone.md"' in body
        assert rud.check_guides(guides), "a link to a missing guide must fail"


def test_excluded_style_guide_link_is_not_treated_as_broken() -> None:
    """`style-guide.md` is deliberately unpublished — it is not a broken link."""
    with tempfile.TemporaryDirectory() as tmp:
        # The hub already links to style-guide.md; it must not raise an error.
        assert rud.check_guides(rud.render_guides(_make_docs(Path(tmp)))) == []


def test_check_links_accepts_a_clean_corpus() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        assert rud.check_guides(rud.render_guides(_make_docs(Path(tmp)))) == []


def test_check_anchors_flags_a_duplicate_heading_anchor() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "imports.md").write_text(
            "# Imports\n\n## Bring dances in\n\nOne way.\n\n"
            "## Bring dances in\n\nAnother way.\n",
            encoding="utf-8",
        )
        errors = rud.check_anchors(rud.render_guides(user))
        assert len(errors) == 1, errors
        assert "docs/user/imports.md" in errors[0]
        assert "#bring-dances-in" in errors[0]
        assert "Bring dances in" in errors[0]
        assert errors[0] in rud.check_guides(rud.render_guides(user))


def test_errors_name_the_markdown_source_not_the_html() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "installation.md").write_text(
            "# Installation\n\n## Install on Linux\n\n"
            "See [imports](./imports.md#gone).\n",
            encoding="utf-8",
        )
        errors = rud.check_guides(rud.render_guides(user))
        assert errors and errors[0].startswith("docs/user/installation.md:"), errors
        assert "./imports.md#gone" in errors[0]


def test_links_that_leave_the_site_are_checked_on_disk_not_over_the_network() -> None:
    """An off-site *repo* path is verified; a `#fragment` on it is not.

    We can stat a repo-relative target, so a typo fails the build. We cannot
    resolve an anchor inside a file we don't render, so those are left alone.
    """
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "imports.md").write_text(
            "# Imports\n\n## Bring dances in\n\n"
            "See [ux](../design/ux.md#any-anchor-at-all) and "
            "[style](style-guide.md#nope).\n",
            encoding="utf-8",
        )
        guides = rud.render_guides(user)
        assert rud.check_guides(guides) == []
        body = {g.doc: g for g in guides}["imports.md"].body
        assert f'{rud.REPO_BLOB_BASE}/docs/design/ux.md#any-anchor-at-all' in body
        assert f'{rud.REPO_BLOB_BASE}/docs/user/style-guide.md#nope' in body


# ---------------------------------------------------------------------------
# The real corpus
# ---------------------------------------------------------------------------


def test_every_real_guide_renders_with_a_title_and_headings() -> None:
    guides = rud.render_guides()
    assert len(guides) >= 10, "the guide set shrank unexpectedly"
    for guide in guides:
        assert guide.title, guide.doc
        assert guide.anchors, f"{guide.doc} has no headings"
        assert guide.summary, guide.doc
        assert guide.body.strip(), guide.doc


def test_the_real_corpus_has_no_broken_on_site_links() -> None:
    errors = rud.check_guides(rud.render_guides())
    assert errors == [], errors


def test_the_real_corpus_has_no_duplicate_heading_anchors() -> None:
    assert rud.check_anchors(rud.render_guides()) == []


def test_real_pages_are_well_formed_html() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        for page in sorted((out / "guide").glob("*.html")):
            _assert_balanced(page.read_text(encoding="utf-8"), page.name)


# ---------------------------------------------------------------------------
# Image alt text (docs/user/style-guide.md, "Alt-text policy")
# ---------------------------------------------------------------------------


def _pics(root: Path, body: str, *, images: tuple[str, ...] = ("a.png", "new.png")) -> Path:
    """A docs tree whose ``pics.md`` is ``body``, with real files for ``images``."""
    user = _make_docs(root)
    (user / "pics.md").write_text(body, encoding="utf-8")
    pictures = user / "images"
    pictures.mkdir()
    for name in images:
        (pictures / name).write_bytes(b"\x89PNG\r\n\x1a\n")
    return user


def _image_errors(body: str, **kwargs) -> list[str]:
    decorative = kwargs.pop("decorative", frozenset())
    with tempfile.TemporaryDirectory() as tmp:
        user = _pics(Path(tmp), body, **kwargs)
        return rud.check_images(user, decorative=decorative)


def test_the_real_corpus_has_alt_text_on_every_image_and_every_file_exists() -> None:
    assert rud.check_images() == []


def test_the_style_guides_fenced_example_images_are_not_images() -> None:
    # The style guide's two example images sit inside fenced code and point at
    # files that do not exist; a checker that did not skip fences fails on them.
    source = (rud.USER_DOCS / "style-guide.md").read_text(encoding="utf-8")
    assert "```markdown" in source and "![" in source
    assert render(source).images == []


def test_the_renderers_image_list_is_the_images_it_resolves() -> None:
    # check_images() trusts RenderResult.images. Pin it to the other thing the
    # renderer does with an image, calling the resolver, over every real guide.
    for path in sorted(rud.USER_DOCS.glob("*.md")):
        calls: list[str] = []
        result = render(
            path.read_text(encoding="utf-8"),
            image_resolver=lambda href, calls=calls: calls.append(href),
        )
        assert [image.dest for image in result.images] == calls, path.name


def test_decorative_images_start_empty() -> None:
    assert rud.DECORATIVE_IMAGES == frozenset()


def test_an_image_with_no_alt_text_names_the_guide_and_line() -> None:
    errors = _image_errors("# Pics\n\nIntro.\n\n![](images/new.png)\n")
    assert len(errors) == 1, errors
    assert errors[0].startswith("docs/user/pics.md:5: "), errors
    assert "has no alt text" in errors[0] and "images/new.png" in errors[0]


def test_the_same_image_inside_a_fence_is_not_an_image() -> None:
    for fence in ("```", "~~~", "````"):
        body = f"# Pics\n\n{fence}markdown\n![](images/new.png)\n{fence}\n"
        assert _image_errors(body) == [], fence


def test_images_in_code_spans_comments_and_escapes_are_not_images() -> None:
    body = (
        "# Pics\n\n"
        "A code span: `![](images/new.png)` here.\n\n"
        "<!-- ![](images/new.png) -->\n\n"
        "An escape: \\![x](images/new.png)\n"
    )
    assert _image_errors(body) == []


def test_a_fence_closes_so_an_image_after_it_is_checked() -> None:
    body = "# Pics\n\n```\n![](images/new.png)\n```\n\n![](images/a.png)\n"
    errors = _image_errors(body)
    assert len(errors) == 1 and ":7: " in errors[0], errors


def test_images_in_lists_quotes_tables_and_links_are_found_on_their_own_line() -> None:
    body = (
        "# Pics\n\n"
        "- item ![](images/a.png)\n"
        "> quoted ![](images/a.png)\n\n"
        "| h |\n| --- |\n| ![](images/a.png) |\n\n"
        "[![](images/a.png)](https://example.com)\n"
    )
    lines = sorted(int(e.split(":")[1]) for e in _image_errors(body))
    assert lines == [3, 4, 8, 10], lines


def test_alt_text_that_is_a_file_name_or_a_placeholder_is_flagged() -> None:
    for alt in ("image", "Image", "screenshot", "Screenshot.", "new.png", "new", "images/new.png", "NEW.PNG"):
        errors = _image_errors(f"# Pics\n\n![{alt}](images/new.png)\n")
        assert len(errors) == 1 and "file name or a bare placeholder" in errors[0], (alt, errors)


def test_real_alt_text_passes_even_if_it_mentions_the_word_screenshot() -> None:
    body = "# Pics\n\n![A screenshot of the Collection screen with three dances](images/new.png)\n"
    assert _image_errors(body) == []


def test_alt_text_is_what_the_renderer_would_emit() -> None:
    # Emphasis and code in the label are reduced to plain text, as in the HTML.
    refs = render("![**bold** and `code` alt](x.png \"a title\")").images
    assert [(r.line, r.alt, r.dest) for r in refs] == [(1, "bold and code alt", "x.png")]


def test_an_image_with_two_problems_is_one_error_naming_both() -> None:
    errors = _image_errors("# Pics\n\n![](images/nope.png)\n")
    assert len(errors) == 1, errors
    assert errors[0].startswith("docs/user/pics.md:3: ")
    assert "has no alt text" in errors[0] and "does not resolve" in errors[0], errors


def test_a_missing_image_file_is_flagged_not_silently_a_caption() -> None:
    errors = _image_errors("# Pics\n\n![A real description](images/nope.png)\n")
    assert len(errors) == 1 and ":3: " in errors[0], errors
    assert "does not resolve" in errors[0] and "images/nope.png" in errors[0]


def test_an_external_or_out_of_tree_image_is_flagged() -> None:
    for dest in ("https://example.com/x.png", "../design/ux.md", "/abs/x.png"):
        errors = _image_errors(f"# Pics\n\n![A description]({dest})\n")
        assert any("does not resolve" in e for e in errors), (dest, errors)


def test_a_decorative_image_is_allowed_only_by_name() -> None:
    body = "# Pics\n\n![](images/new.png)\n"
    assert _image_errors(body, decorative=frozenset({("pics.md", "images/new.png")})) == []
    other_doc = _image_errors(body, decorative=frozenset({("other.md", "images/new.png")}))
    assert any("has no alt text" in e for e in other_doc), other_doc
    other_image = _image_errors(body, decorative=frozenset({("pics.md", "images/a.png")}))
    assert any("has no alt text" in e for e in other_image), other_image


def test_the_no_alt_text_message_tells_you_how_to_mark_one_decorative() -> None:
    (message,) = _image_errors("# Pics\n\n![](images/new.png)\n")
    assert "DECORATIVE_IMAGES" in message and "'pics.md'" in message


def test_a_stale_decorative_entry_is_flagged() -> None:
    errors = _image_errors(
        "# Pics\n\nNo images.\n",
        decorative=frozenset({("pics.md", "images/gone.png")}),
    )
    assert len(errors) == 1 and "stale exemption" in errors[0], errors


def test_a_decorative_entry_for_an_image_that_now_has_alt_text_is_flagged() -> None:
    errors = _image_errors(
        "# Pics\n\n![Now described in words](images/new.png)\n",
        decorative=frozenset({("pics.md", "images/new.png")}),
    )
    assert len(errors) == 1 and "now has alt text" in errors[0], errors


def test_an_image_spanning_lines_is_still_checked() -> None:
    # The renderer joins a paragraph, so it sees this image; a line-by-line scan
    # would not. The line reported is the one holding the closing paren.
    body = "# Pics\n\n![a description\nacross lines](images/nope.png)\n"
    errors = _image_errors(body)
    assert len(errors) == 1 and ":4: " in errors[0] and "does not resolve" in errors[0], errors
    assert _image_errors("# Pics\n\n![a description\nacross lines](images/new.png)\n") == []


def test_fenced_code_inside_a_quote_or_a_deep_list_item_is_still_code() -> None:
    quote = "# Pics\n\n> ```md\n> ![](images/missing.png)\n> ```\n"
    nested_quote = "# Pics\n\n> > ```md\n> > ![](images/missing.png)\n> > ```\n"
    deep_item = "# Pics\n\n10. one\n\n    ```md\n    ![](images/missing.png)\n    ```\n"
    bullet = "# Pics\n\n- one\n\n  ```md\n  ![](images/missing.png)\n  ```\n"
    for name, body in (("quote", quote), ("nested quote", nested_quote), ("10. item", deep_item), ("bullet", bullet)):
        assert _image_errors(body) == [], name


def test_a_real_image_after_a_quoted_fence_is_still_checked() -> None:
    body = "# Pics\n\n> ```md\n> ![](images/missing.png)\n> ```\n\n![](images/new.png)\n"
    errors = _image_errors(body)
    assert len(errors) == 1 and ":7: " in errors[0], errors


def test_a_phantom_and_a_missed_image_cannot_cancel_out() -> None:
    # The shape that fooled a count-based cross-check: a fenced (non-)image the
    # scanner counted, plus a real multi-line image it did not. Judging by the
    # renderer alone, the real one is checked and its missing file is reported.
    body = (
        "# Pics\n\n> ```md\n> ![Real alt](images/new.png)\n> ```\n\n"
        "![across\nlines](images/missing.png)\n"
    )
    errors = _image_errors(body)
    assert len(errors) == 1 and "images/missing.png" in errors[0], errors


def test_the_same_destination_used_twice_is_attributed_to_both_lines() -> None:
    body = "# Pics\n\n![](images/new.png)\n\n![A real description](images/new.png)\n\n![](images/new.png)\n"
    lines = sorted(int(e.split(":")[1]) for e in _image_errors(body))
    assert lines == [3, 7], lines
    # Two uses on one line are both found.
    two = "# Pics\n\n![](images/new.png) and ![](images/new.png)\n"
    assert len(_image_errors(two)) == 2


def _lines(markdown: str) -> list[int]:
    return [image.line for image in render(markdown).images]


def test_the_error_line_is_the_image_not_a_fenced_example_of_it() -> None:
    # The same destination inside a fence, then the real image (the reviewer's repro).
    assert _lines("# P\n\n```\n![](images/new.png)\n```\n\n![](images/new.png)\n") == [7]
    quoted = "# P\n\n> ```\n> ![](images/new.png)\n> ```\n\n![](images/new.png)\n"
    assert _lines(quoted) == [7]
    deep = "# P\n\n10. one\n\n    ```md\n    ![](images/new.png)\n    ```\n\n![](images/new.png)\n"
    assert _lines(deep) == [9]
    errors = _image_errors("# Pics\n\n```\n![](images/new.png)\n```\n\n![](images/new.png)\n")
    assert len(errors) == 1 and errors[0].startswith("docs/user/pics.md:7: "), errors


def test_a_fence_with_a_blank_line_or_tildes_still_hides_its_example() -> None:
    # A triple-backtick fence without blank lines also reads as one code span, so
    # these are the shapes that only the explicit fence tracking handles.
    blank_inside = "# P\n\n```\nfirst\n\n![](images/new.png)\n```\n\n![](images/new.png)\n"
    assert _lines(blank_inside) == [9]
    tilde = "# P\n\n~~~\n![](images/new.png)\n~~~\n\n![](images/new.png)\n"
    assert _lines(tilde) == [7]
    quoted_blank = "# P\n\n> ```\n> a\n>\n> ![](images/new.png)\n> ```\n\n![](images/new.png)\n"
    assert _lines(quoted_blank) == [9]
    # A fence inside a list item can hold a truly empty line, which ends the run
    # the source scan reads, so only the container-aware fence tracking hides it.
    in_item = (
        "# P\n\n10. one\n\n    ```md\n    first\n\n    ![](images/new.png)\n    ```\n\n"
        "![](images/new.png)\n"
    )
    assert _lines(in_item) == [11]


def test_a_mention_of_the_file_is_not_mistaken_for_the_image() -> None:
    assert _lines("# P\n\nSee `images/new.png` and images/new.png.\n\n![](images/new.png)\n") == [5]
    assert _lines("# P\n\nx data.png y\n\n![](a.png)\n") == [5]
    assert _lines("# P\n\n[the file](images/new.png)\n\n![](images/new.png)\n") == [5]
    assert _lines("# P\n\nA `![](images/new.png)` span.\n\n![](images/new.png)\n") == [5]


def test_two_uses_on_one_line_and_on_different_lines_each_get_their_own_line() -> None:
    assert _lines("# P\n\n![a](x.png) and ![b](x.png)\n") == [3, 3]
    assert _lines("# P\n\n![a](x.png)\n\n![b](x.png)\n") == [3, 5]


def test_an_image_spanning_lines_is_reported_on_its_last_line() -> None:
    # The line holding its closing paren, which is the destination's line here.
    assert _lines("# P\n\n![across\nlines](images/new.png)\n") == [4]
    # With a title wrapped onto the next line it is the title's line: pinned so the
    # documented rule ("the closing paren's line") is the tested one.
    assert _lines('# P\n\n![Search](images/new.png\n"Collection search")\n') == [4]


def test_a_wrapped_image_does_not_take_the_line_of_a_later_use_of_its_destination() -> None:
    # The reviewer's repro: the wrapped image has no one-line form of its own.
    assert _lines("# P\n\n![across\nlines](x.png)\n\n![b](x.png)\n") == [4, 6]


def test_lines_are_exact_inside_lists_quotes_tables_and_links() -> None:
    assert _lines("# P\n\n- one ![](x.png)\n- two ![](y.png)\n") == [3, 4]
    assert _lines("# P\n\n| h |\n| --- |\n| ![](x.png) |\n") == [5]
    assert _lines("# P\n\n> q ![](x.png)\n") == [3]
    assert _lines("# P\n\n[![](x.png)](https://example.com)\n") == [3]


def test_the_real_corpus_pairs_images_exactly_and_never_falls_back() -> None:
    # check_images() reports a line for each image; the fallback is a heuristic,
    # so pin that every real guide takes the exact path: the images read from the
    # source are precisely the ones the renderer parsed, in the same order.
    for path in sorted(rud.USER_DOCS.glob("*.md")):
        source = path.read_text(encoding="utf-8").replace("\r\n", "\n")
        lines = mth._strip_html_comments(source.split("\n"))
        written = [dest for _, dest in mth._written_images(lines, mth._fenced_lines(lines))]
        assert written == [image.dest for image in render(source).images], path.name


def test_the_fallback_still_reports_a_sensible_line_when_the_two_readings_disagree() -> None:
    # A destination the renderer reports but the source scan did not find (here
    # forced): placed on the first unfenced line that mentions it, else the cursor.
    lines = ["```", "ghost.png", "```", "mentions ghost.png here"]
    refs = mth._attribute_lines(lines, [("", "ghost.png"), ("", "nowhere.png")])
    # The fenced mention on line 2 is skipped; the second image has no mention at
    # all and stays on the previous image's line.
    assert [(r.dest, r.line) for r in refs] == [("ghost.png", 4), ("nowhere.png", 4)]


def test_punctuation_alone_is_not_alt_text() -> None:
    for alt in (".", "-", "...", " "):
        errors = _image_errors(f"# Pics\n\n![{alt}](images/new.png)\n")
        assert len(errors) == 1 and "has no alt text" in errors[0], (alt, errors)


def test_one_decorative_use_does_not_make_the_exemption_stale() -> None:
    body = "# Pics\n\n![](images/new.png)\n\n![A described use](images/new.png)\n"
    decorative = frozenset({("pics.md", "images/new.png")})
    # The empty-alt use is exempt, the described one is fine, and the entry is
    # still needed: no error either way.
    assert _image_errors(body, decorative=decorative) == []


def test_raw_html_and_reference_style_images_are_not_images_to_this_renderer() -> None:
    # They come out as literal text on the site, so they are not images here
    # (and the docs tell authors to write ![alt](path)); pinned so a renderer
    # change that starts treating them as images is noticed.
    body = '# Pics\n\n<img src="images/new.png">\n\n![alt][ref]\n\n[ref]: images/new.png\n'
    assert render(body).images == []


def test_every_guide_is_scanned_including_the_unpublished_one() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _pics(Path(tmp), "# Pics\n")
        (user / "style-guide.md").write_text("# Style\n\n![](images/new.png)\n", encoding="utf-8")
        errors = rud.check_images(user)
    assert len(errors) == 1 and errors[0].startswith("docs/user/style-guide.md:3: "), errors


# ---------------------------------------------------------------------------
# Site staging
# ---------------------------------------------------------------------------


def test_build_site_stages_a_complete_publishable_site() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        # The publisher requires an index.html at the root of --site.
        assert (out / "index.html").is_file()
        assert (out / "styles.css").is_file()
        assert (out / "privacy" / "index.html").is_file()
        assert (out / "guide" / "index.html").is_file()
        for guide in guides:
            assert (out / "guide" / guide.page).is_file(), guide.page
        assert not (out / "guide" / "README.html").exists()
        assert not (out / "guide" / "style-guide.html").exists()


def test_build_site_is_idempotent_and_prunes_stale_pages() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        stale = out / "guide" / "removed-guide.html"
        stale.write_text("<!-- stale -->", encoding="utf-8")
        rud.build_site(out)
        assert not stale.exists(), "a rebuild must not carry stale pages forward"


def test_pages_reference_only_first_party_assets() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        # rel values that make the browser FETCH something. `canonical` is
        # metadata and is deliberately the absolute public URL.
        fetching = {"stylesheet", "icon", "preconnect", "preload", "prefetch", "dns-prefetch"}
        for page in sorted((out / "guide").glob("*.html")):
            html = page.read_text(encoding="utf-8")
            assert "<script" not in html, f"{page.name} added JS"
            for tag in re.findall(r"<link[^>]*>", html):
                rel = re.search(r'rel="([^"]+)"', tag)
                href = re.search(r'href="([^"]+)"', tag)
                if rel and href and rel.group(1) in fetching:
                    assert not href.group(1).startswith("http"), (page.name, tag)
            for match in re.finditer(r"<img[^>]*src=\"([^\"]+)\"", html):
                assert match.group(1).startswith(
                    ("../assets/", "images/")
                ), (page.name, match.group(1))


def test_guides_render_images_as_img_tags_and_stage_assets() -> None:
    expected_images = {
        "authoring.html": {"images/dance-editor-figure-entry.png"},
        "collection.html": {
            "images/collection-search-filters.png",
            "images/dance-detail-dialect.png",
        },
        "dialects.html": {
            "images/dance-detail-dialect.png",
            "images/settings-dialect.png",
        },
        "getting-started.html": {
            "images/collection-search-filters.png",
            "images/programs-builder.png",
            "images/perform-mode-dark.png",
        },
        "imports.html": {"images/import-review.png"},
        "perform.html": {"images/perform-mode-dark.png"},
        "programs.html": {
            "images/program-matrix.png",
            "images/programs-builder.png",
        },
        "settings.html": {"images/settings-dialect.png"},
    }
    expected_assets = {path.rsplit("/", 1)[-1] for paths in expected_images.values() for path in paths}
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        assert (out / "guide" / "images").is_dir()
        assert {
            path.name for path in (out / "guide" / "images").glob("*.png")
        } == expected_assets
        for page in sorted((out / "guide").glob("*.html")):
            html = page.read_text(encoding="utf-8")
            body = html.split('<article class="guide-body"')[1].split("</article>")[0]
            actual = {
                match.group(1)
                for match in re.finditer(r"<img[^>]*src=\"([^\"]+)\"", body)
            }
            assert actual == expected_images.get(page.name, set()), page.name


def test_image_staging_rejects_symlinks() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        source = root / "images"
        target = root / "staged"
        source.mkdir()
        (source / "safe.png").write_bytes(b"PNG")
        secret = root / "secret.txt"
        secret.write_text("must not publish", encoding="utf-8")
        (source / "leak.png").symlink_to(secret)

        try:
            with contextlib.redirect_stdout(io.StringIO()):
                rud._stage_image_assets(source, target)
        except SystemExit as error:
            assert error.code == 2
        else:
            raise AssertionError("symlinked image assets must be rejected")


def test_sidebar_lists_every_guide_and_marks_the_current_page() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        page = (out / "guide" / "perform.html").read_text(encoding="utf-8")
        nav = page.split('<nav class="guide-nav"')[1].split("</nav>")[0]
        for guide in guides:
            if guide.page == "index.html":
                continue
            assert f'href="{guide.page}"' in nav, guide.page
        assert 'href="perform.html" aria-current="page"' in nav


def test_sidebar_is_a_labelled_landmark_with_a_js_free_disclosure() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        page = (out / "guide" / "perform.html").read_text(encoding="utf-8")
        assert '<nav class="guide-nav" aria-label="User guides">' in page
        # A <details> disclosure folds the list away on a narrow screen without
        # any JavaScript, and ships `open` so it is never hidden by default.
        assert "<details open><summary>User guide</summary>" in page
        assert "<script" not in page


def test_pages_have_exactly_one_h1_and_it_is_the_guide_title() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        for guide in guides:
            html = (out / "guide" / guide.page).read_text(encoding="utf-8")
            headings = re.findall(r"<h1[ >]", html)
            assert len(headings) == 1, f"{guide.page} has {len(headings)} h1s"


def test_pages_carry_the_same_chrome_as_the_privacy_page() -> None:
    privacy = (rud.SITE_DIR / "privacy" / "index.html").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        for guide in guides:
            html = (out / "guide" / guide.page).read_text(encoding="utf-8")
            assert '<html lang="en">' in html, guide.page
            assert '<link rel="stylesheet" href="../styles.css" />' in html, guide.page
            assert '<link rel="icon" href="../assets/favicon.svg"' in html, guide.page
            assert 'property="og:image" content="../assets/social-card.svg"' in html
            assert '<main id="main">' in html, guide.page
            assert 'class="skip-link"' in html, guide.page
            assert '<footer class="site-footer">' in html, guide.page
        for marker in ('<html lang="en">', 'class="skip-link"', '<main id="main">'):
            assert marker in privacy, marker


def test_skip_link_lands_past_the_guide_switcher() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        rud.build_site(out)
        html = (out / "guide" / "perform.html").read_text(encoding="utf-8")
        assert '<a class="skip-link" href="#guide-content">' in html
        assert 'id="guide-content"' in html
        # ...and the target must come after the nav, or the skip does nothing.
        assert html.index('class="guide-nav"') < html.index('id="guide-content"')


def test_each_page_has_a_unique_title_description_and_canonical_url() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        titles, descriptions, canonicals = set(), set(), set()
        for guide in guides:
            html = (out / "guide" / guide.page).read_text(encoding="utf-8")
            titles.add(re.search(r"<title>(.*?)</title>", html).group(1))
            descriptions.add(
                re.search(r'<meta name="description" content="(.*?)"', html).group(1)
            )
            canonical = re.search(r'<link rel="canonical" href="(.*?)"', html).group(1)
            canonicals.add(canonical)
            expected = "" if guide.page == "index.html" else guide.page
            assert canonical == f"{rud.SITE_URL}guide/{expected}", guide.page
        assert len(titles) == len(guides)
        assert len(descriptions) == len(guides)
        assert len(canonicals) == len(guides)


def test_nav_order_follows_the_hub() -> None:
    hub = "[Installation](installation.md) then [Imports](imports.md)"
    order = rud._nav_order(["README.md", "imports.md", "installation.md", "zzz.md"], hub)
    assert order == ["installation.md", "imports.md", "zzz.md"]


def test_landing_page_guide_links_all_resolve() -> None:
    """site/index.html hard-codes guide/*.html; a renamed guide must fail CI."""
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        landing = (out / "index.html").read_text(encoding="utf-8")
        targets = re.findall(r'href="(guide/[^"#]*)', landing)
        assert len(targets) >= 10, targets
        assert rud.check_site_links(out, guides) == []


def test_check_site_links_flags_a_stale_landing_page_link() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        guides = rud.build_site(out)
        (out / "index.html").write_text(
            '<a href="guide/retired-guide.html">gone</a>'
            '<a href="guide/perform.html#no-such-heading">bad anchor</a>',
            encoding="utf-8",
        )
        errors = rud.check_site_links(out, guides)
        assert len(errors) == 2, errors
        assert "retired-guide.html" in errors[0]
        assert "no matching heading" in errors[1]


def _main_with_image_errors(argv: list[str]) -> tuple[int, str]:
    """Run ``rud.main(argv)`` with check_images stubbed to report one problem."""
    original = rud.check_images
    rud.check_images = lambda *args, **kwargs: [
        "docs/user/x.md:1: image y.png has no alt text."
    ]
    try:
        with contextlib.redirect_stdout(io.StringIO()) as captured:
            code = rud.main(argv)
    finally:
        rud.check_images = original
    return code, captured.getvalue()


def test_main_check_mode_runs_the_image_check() -> None:
    code, output = _main_with_image_errors(["--check"])
    assert code == 1, output
    assert "has no alt text" in output, output


def test_main_build_mode_runs_the_image_check() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        code, output = _main_with_image_errors(["--out", str(Path(tmp) / "build" / "site")])
    assert code == 1, output
    assert "has no alt text" in output, output


def test_main_check_mode_passes_on_the_real_corpus() -> None:
    with contextlib.redirect_stdout(io.StringIO()):
        assert rud.main(["--check"]) == 0


def test_translation_feedback_link_matches_the_app_and_its_form() -> None:
    """The landing page and the app link to one prefilled form, which exists.

    Not about rendering guides. It is here because this file runs for a change
    to only `site/` or only the issue forms, and the app's own suite does not.
    """
    root = Path(__file__).resolve().parents[2]
    dart = (root / "app/lib/src/app_metadata.dart").read_text(encoding="utf-8")
    match = re.search(r"kTranslationFeedbackFormUrl =((?:\s*'[^']*')+);", dart)
    assert match, "app_metadata.dart has no kTranslationFeedbackFormUrl"
    url = "".join(re.findall(r"'([^']*)'", match.group(1))).replace(
        "$kSourceRepoUrl", "https://github.com/ibanner56/CallersCompendium"
    )
    page = (root / "site/index.html").read_text(encoding="utf-8")
    assert f'href="{html.escape(url)}"' in page, url

    query = urllib.parse.parse_qs(urllib.parse.urlsplit(url).query)
    form = root / ".github/ISSUE_TEMPLATE" / query.pop("template")[0]
    assert form.is_file(), form
    query.pop("title")
    ids = re.findall(r"^    id: (\S+)$", form.read_text(encoding="utf-8"), re.MULTILINE)
    assert query and set(query) <= set(ids), (query, ids)


# ---------------------------------------------------------------------------
# Passages about a keyboard (docs/user/style-guide.md)
# ---------------------------------------------------------------------------


def test_keyboard_passages_show_in_full_with_no_marker() -> None:
    """The site shows what the app leaves out on a phone, and no marker."""
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        (user / "imports.md").write_text(
            "# Imports\n\n"
            "Choose Find<!-- keyboard -->, or press Ctrl-F<!-- /keyboard -->.\n\n"
            "- one<!-- keyboard -->\n- two<!-- /keyboard -->\n- three\n\n"
            "| A | B |\n|---|---|\n| a | b <!-- keyboard -->|\n"
            "| c | d <!-- /keyboard -->|\n| e | f |\n\n"
            "<!-- keyboard -->\n\n## Keys\n\nPress Esc.\n\n<!-- /keyboard -->\n\n"
            "## Bring dances in\n\nTail.\n",
            encoding="utf-8",
        )
        guides = {guide.doc: guide for guide in rud.render_guides(user)}
        body = guides["imports.md"].body
        assert "<p>Choose Find, or press Ctrl-F.</p>" in body, body
        assert body.count("<ul>") == 1 and body.count("<li>") == 3, body
        assert body.count("<table>") == 1 and body.count("<tr>") == 4, body
        assert "keys" in guides["imports.md"].anchors
        assert "Press Esc." in body
        assert "<!--" not in body and "keyboard" not in body, body


def test_real_guides_show_no_keyboard_marker() -> None:
    guides = rud.render_guides()
    assert "Ctrl-F" in {g.doc: g for g in guides}["accessibility.md"].body
    for guide in guides:
        assert "keyboard --" not in guide.body, guide.doc


def test_a_phone_link_to_a_hidden_heading_fails() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        user = _make_docs(Path(tmp))
        imports = user / "imports.md"
        original = imports.read_text(encoding="utf-8")
        imports.write_text(
            original.replace("## Bring dances in", "<!-- keyboard -->\n\n## Bring dances in")
            + "\n<!-- /keyboard -->\n",
            encoding="utf-8",
        )
        assert rud.check_guides(rud.render_guides(user)) == []
        errors = rud.check_phone_links(user)
        assert len(errors) == 1, errors
        assert "installation.md" in errors[0] and "on a phone" in errors[0], errors
        # The same link, hidden with its target, is fine.
        install = user / "installation.md"
        install.write_text(
            install.read_text(encoding="utf-8").replace(
                "See [imports](./imports.md#bring-dances-in) and",
                "See<!-- keyboard --> [imports](./imports.md#bring-dances-in) and<!-- /keyboard -->",
            ),
            encoding="utf-8",
        )
        assert rud.check_phone_links(user) == []


def main() -> int:
    tests = [
        value
        for name, value in sorted(globals().items())
        if name.startswith("test_") and callable(value)
    ]
    for test in tests:
        test()
    print(f"OK: all {len(tests)} render_user_docs tests passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
