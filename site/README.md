# Landing page (`site/`)

Source for the public site at
<https://callerscompendium.com/> (`site/CNAME`; the
`ibanner56.github.io/CallersCompendium/` address redirects there).

It's a dependency-free static site — plain HTML, CSS, and a little vanilla JS.
The landing page itself has **no build step**: what's in this folder is what
gets served. The **user guides** at `/guide/` are generated (see below).

```
site/
├── index.html      # the page
├── styles.css      # styling for every page (dark, responsive, a11y-minded)
├── app.js          # fetches stable.json and renders the download cards
├── CNAME           # the custom domain
├── privacy/        # the privacy policy page
└── assets/         # logo, favicon, social card, screenshots, fonts/
```

## The look is the app's

The site wears the app's own theme, so a visitor sees the same product on the
web as on their device:

- **Colours** are the app's "Blue Hour" palette, copied from
  [`app/lib/src/theme/color_schemes.dart`](../app/lib/src/theme/color_schemes.dart)
  into the custom properties at the top of `styles.css`. The site uses the
  app's **dark** scheme whatever the visitor's system setting (the maintainer's
  decision, recorded in #2803), and the hero and the Perform mode band sit on the soft-dark petrol
  tile the app icon uses. When the app palette changes, change those tokens to match.
- **Type** is the app's pairing from
  [`app_typography.dart`](../app/lib/src/theme/app_typography.dart): Fraunces
  for headings, Atkinson Hyperlegible for everything else.
- **The mark** in `assets/logo.svg` and `assets/favicon.svg` is the app icon
  from [`app/assets/brand/`](../app/assets/brand/).

The fonts are self-hosted (the site loads nothing from a third party) as Latin
subsets of the app's bundled fonts in `app/assets/fonts/`, with their SIL Open
Font License texts beside them in `assets/fonts/`. Fraunces is cut to the
weights the site uses (400–700), with its other axes pinned where the app draws
them: the app asks for no font variations, so it gets the font's defaults
(`opsz` 9, `SOFT` 0, `WONK` 1). Pinning `opsz` matters: a browser would otherwise
apply optical sizing by font size, which Flutter does not. To rebuild them, with `fonttools` and `brotli` installed in a
throwaway virtualenv (they are not dependencies of this repository):

```sh
U="U+0000-024F,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2190-2193,U+2212,U+25BE"
fonttools varLib.instancer app/assets/fonts/Fraunces-VariableFont.ttf \
  wght=400:700 opsz=9 SOFT=0 WONK=1 -o /tmp/fraunces.ttf
pyftsubset /tmp/fraunces.ttf --unicodes="$U" --flavor=woff2 --layout-features='*' \
  --output-file=site/assets/fonts/Fraunces-VariableFont-Latin.woff2
for w in Regular Bold Italic; do
  pyftsubset app/assets/fonts/AtkinsonHyperlegible-$w.ttf --unicodes="$U" \
    --flavor=woff2 --layout-features='*' \
    --output-file=site/assets/fonts/AtkinsonHyperlegible-$w-Latin.woff2
done
```

## What the landing page says

The page presents the app as a product, not a progress report: hero, the Collect → Program → Perform
workflow, a Perform mode spotlight, "More in the box", privacy principles,
downloads, the user guides, and a call for feedback and testers. There is no
per-feature status list to keep current; a feature that is not finished
carries an *Experimental* chip (`<span class="chip">`), and what is planned
but not shipped (store listings, Flathub) is one sentence under Downloads.

## The user guides are generated

`/guide/` is **not** in this folder — it is rendered from
[`docs/user/*.md`](../docs/user/) by
[`tools/site/render_user_docs.py`](../tools/site/render_user_docs.py) at publish
time, and never committed. The same Markdown feeds three consumers: GitHub,
the offline in-app reader, and this site.

Why pre-rendered? `gh-pages` carries a `.nojekyll` marker so the update
manifests serve verbatim — which also means Jekyll won't render Markdown for us.
The renderer is stdlib-only (no `pip install` in the Pages job, no third-party
JS or CSS on the site), escapes everything, and allow-lists link targets.

The build stages a **complete site** — the contents of `site/` plus the rendered
`guide/` tree — into `build/site`, and that directory is what gets published:

```sh
python3 tools/site/render_user_docs.py --out build/site
```

A broken cross-link, an `#anchor` with no matching heading, two headings that
collide on one anchor, an image with no alt text or a missing image file, a
stale `guide/…` link on the landing page, or any GitHub
repo URL in the built site whose path is missing or has the wrong `blob`/`tree`
form all **fail the build**; the same check runs on every PR that touches
`docs/user/` via `.github/workflows/docs-bundle-check.yml`.

The guide pages reuse `styles.css` (see the *Guide pages* block) and the same
header/footer chrome as `privacy/index.html`, so they read as part of the site.

## How it's deployed

The site is published to the **`gh-pages` branch** (the same branch that hosts
the in-app update manifests `beta.json` / `stable.json`). Two things write to
that branch, and they are designed to coexist without clobbering each other:

| Writer | Trigger | Publishes | Preserves |
| --- | --- | --- | --- |
| `.github/workflows/pages-site.yml` → `tools/site/render_user_docs.py` → `tools/release/publish_pages_site.sh` | push to `main` touching `site/**`, `docs/user/**`, `tools/site/**`, `tools/ci/sync_user_docs.py`, the publish script or the workflow itself, or manual dispatch | everything in `site/` **plus** the rendered `guide/` | the `*.json` manifests and their `*.json.sig` signatures, `CNAME` + `.nojekyll` |
| `release.yml` `pages` job → `tools/release/publish_pages_manifest.sh` | tagged release | each channel manifest the tag refreshes, with its signature: `beta.json` for a `-beta` tag; `stable.json` for a stable one, and `beta.json` too unless a published beta outranks it; never a channel already at a newer version | the landing page, the guides + any channel the tag does not refresh |

Both scripts start from the existing `gh-pages` content and rewrite only their
own files, so a site deploy never erases a manifest and a release never erases
the site. GitHub Pages stays on **Deploy from a branch → `gh-pages` → `/ (root)`**
— do **not** switch the Pages source to "GitHub Actions".

## Why the downloads never go stale

The download cards are populated **at page load** by `app.js`, which fetches
`stable.json` from this same origin — the very manifest the release pipeline
refreshes on every stable release (a beta leaves it alone). So version,
codename, links, sizes, and checksums track each stable release automatically,
with no edits to this page. If the fetch fails, the section falls back to a link
to the Releases page.

What is **not** automatic is the editorial copy (the feature copy, the
*Experimental* chips, the planned-listings note under Downloads, screenshots). Keep that aligned each release — see the
[release runbook](../docs/dev/releasing.md#keeping-the-landing-page-aligned)
and the [release checklist](../docs/dev/release-checklist.md).

## Updating screenshots

The page uses real captures stored in `assets/`:

| File | Where it appears |
|------|---------|
| `assets/laptop-collection-view.png` | Hero showcase — desktop collection browser |
| `assets/phone-program-editor.png` | Hero showcase — the phone resting on the desktop's corner |
| `assets/ipad-performance-view.jpeg` | Perform mode spotlight — tablet |

The desktop and phone captures are the app's dark scheme, and the tablet
capture is Perform mode's high-contrast Stage theme; the dark hero and
spotlight bands are designed around those, so keep replacements in the same
schemes.

To replace one:

1. **Capture** on the target surface (source of truth — a real build of the
   tagged commit):
   - **Desktop (Linux/macOS/Windows):** use the OS screenshot tool
     (macOS `⇧⌘4`, Windows `Win+Shift+S`, GNOME `PrtSc`). Aim for a clean window
     at a generous size.
   - **Android:** device/emulator power+volume-down, or `adb exec-out screencap -p > shot.png`.
   - **iOS/iPadOS:** simulator `⌘S` (saves to Desktop) or device side+volume-up.
2. **Optimize & normalize:** export/downscale to a sensible width (≈1600px max),
   compress (PNG or WebP), and drop the file in `assets/`.
3. **Wire it in:** update the `<img>` in `index.html` (`.showcase-desktop`,
   `.showcase-phone`, or the `.device` figure), including its `width` and
   `height` attributes so the page does not shift while it loads, and a
   **descriptive `alt`** (accessibility matters — it's a value of the app
   itself).

## Local preview

```sh
python3 tools/site/render_user_docs.py --out build/site
cd build/site
python3 -m http.server 8000
# open http://localhost:8000  (guides at http://localhost:8000/guide/)
```

Serving `build/site` rather than `site/` is what makes `/guide/` resolve — it is
the same tree the publisher pushes. The `stable.json` fetch is same-origin, so the
live download cards only render when the page is served from the deployed site
(or if you drop a `stable.json` next to `index.html` locally). Everything else
previews fine offline.
