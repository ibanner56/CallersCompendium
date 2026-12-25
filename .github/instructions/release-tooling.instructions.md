---
applyTo:
  - "packaging/**"
  - "tools/release/**"
  - ".github/workflows/release*.yml"
  - ".github/workflows/pages-site.yml"
  - ".github/workflows/pages-sig-gate.yml"
  - ".github/ISSUE_TEMPLATE/**"
  - "app/CHANGELOG.md"
  - "changelog.d/**"
  - "packages/compendium_core/pubspec.yaml"
  - "packages/compendium_core/CHANGELOG.md"
  - "packages/compendium_rubric/pubspec.yaml"
  - "packages/compendium_rubric/CHANGELOG.md"
  - "server/pubspec.yaml"
  - "server/CHANGELOG.md"
  - "tools/ci/check_changelog_structure.py"
  - "tools/ci/check_changelog_promoted.py"
  - "tools/release/compile_changelog_fragments.py"
  - "docs/dev/releasing.md"
  - "docs/dev/release-checklist.md"
---

# Release tooling and packaging

These rules load for sessions touching the release path. The step-by-step is
[`docs/dev/releasing.md`](../../docs/dev/releasing.md); the hazards it does not
prevent on its own are in
[`docs/dev/agents/releasing.md`](../../docs/dev/agents/releasing.md).

## Non-negotiables

- **Changelog fragments are the pending source of truth.** Contributors add one
  unique JSON file under `changelog.d/`; only release preparation runs
  `tools/release/compile_changelog_fragments.py --write` to update the committed
  histories and consume those files. Do not hand-edit the compiled changelogs.
- **Release-preparation subjects are normative.** The release-preparation
  commit subject and pull request title must be
  `docs(release): prepare vX.Y.Z` for a stable release or
  `docs(release): prepare vX.Y.Z-beta` for a beta release, using the actual
  version literal, with X.Y.Z equal to `app/pubspec.yaml`'s version (for the
  `v0.10.0-beta` tag: `docs(release): prepare v0.10.0-beta`). When a PR into
  `main` or a `release/X.Y` line changes `app/pubspec.yaml`'s version, the
  title is checked by `tools/ci/check_release_pr_title.py`; commit subjects are
  not, yet a one-commit PR's squash takes its commit's subject. Promoting an existing beta to
  stable keeps the same core version, so that PR changes no version and its
  title is not checked: get it right by hand. Never use
  `chore(release)` unless a maintainer explicitly overrides this convention.
  This remains true when the
  preparation changes version literals, issue-template metadata, or generated
  changelogs.
- **Review the compiler diff and rendered notes.** The compiler prevents shared
  edit conflicts and makes formatting deterministic, but it cannot determine
  whether the prose accurately describes the release.
- **Re-derive schema, taxonomy and dance link versions from source at tag
  time.** They move while a release is being prepared. The Data/Migrations
  section is where users learn what is about to happen to their data.
- **Derive the next tag from the existing tags.** Do not assume the increment.
- **Each versioned package has its own version, and it is not the tag's.**
  `packages/compendium_core`, `packages/compendium_rubric` and `server` each
  bump if and only if pending fragments contain entries in their audience
  (`core`, `rubric`, `server`), and the new number comes from **asking the
  maintainer**, showing them the current one. Nothing resolves the core's or
  the rubric's `version:` at build time (the workspace takes them by `path:`),
  so no build failure will tell you it is wrong. The compiler checks the two
  halves of the rule for each package: a pubspec version with no section in
  the package's CHANGELOG and no pending entry for it fails `--check` (so in
  PR CI) and `--write`, and `--write` (only) refuses pending entries whose
  `--core-version`, `--rubric-version` or `--server-version` is not the
  pubspec's, so with entries pending `--check` cannot tell which number is
  right. It cannot judge the number itself; it is a record, and a bump
  invented to look tidy is a false one. Unlike the app's shared `## [X.Y.Z]`
  section, each package bump gets its own new heading.
- **A package fragment entry never replaces an app one.** The release-notes
  generator reads `app/CHANGELOG.md` only. If a core, rubric or server change
  has a user-visible effect in the app, record that outcome under the same
  fragment's `app` record as well as recording the package change under its
  own audience. The two entries have different audiences: the package entry is
  the package version record; the app entry is the published user-facing
  release note.
- **Issue-form build hints are static.** GitHub cannot substitute the latest
  release tag when a reporter opens a form. On every app version bump, update
  every explicit build-version literal in `.github/ISSUE_TEMPLATE/*.yml` and
  `*.yaml` to the new bare app `X.Y.Z`; `tools/ci/check_app_version.py` rejects
  a stale, suffixed, or tag-prefixed literal. The release workflow makes that
  pubspec version the tag core; GitHub shows reporters `main`'s copy.
- **Tag on the release's line**, and forward-port a line's changelog to `main`:
  [Release lines](../../docs/dev/releasing.md#release-lines).
- **Publish only after the provenance gate is green**, then confirm the channel
  manifest *and* its detached `.sig` are both live and that the signature
  verifies. A manifest without its signature makes the in-app updater fail closed
  and stop offering updates silently.

## Changing the tooling

The supply-chain suites under `tools/release/` (SBOM, release metadata, notes,
Pages publish, signature-file checks) run in `_checks.yml` as a PR gate, because
the release path itself only exercises them after a tag. If you add a tool here,
add its test to that step in the same PR — otherwise it is covered by nothing
until the next release, which is the worst place to find out.

Signature preservation in the Pages publish steps is security-relevant and is
asserted by `tools/release/test_publish_pages_site.py`. Do not weaken it to make
a publish step simpler.

## Concurrency

Guard it mechanically, not by agreement: compare the candidate commit against
the newest tag on its line, check for an in-progress release run, and let the remote
reject a duplicate tag. Deference between two agents fails silently the moment
one stops existing.
