<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->
# Changelog

All notable changes to `compendium_rubric` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Version headings are the `packages/compendium_rubric/pubspec.yaml` version at
the time of the release, written as a bare `major.minor.patch` with no `v` and
no prerelease suffix. Like `compendium_core`'s, this version is not pinned to the
release tag: it bumps only when pending `changelog.d` fragments carry `rubric`
entries, so a release that does not touch the rubric leaves it untouched.

This file is compiled at release time from the `rubric` entries of
`changelog.d/*.json` fragments: do not edit it by hand, and leave the
Unreleased section empty. See [`changelog.d/README.md`](../../changelog.d/README.md).

## [Unreleased]

## [0.1.0] - 2026-12-11

The first version in this repository, as it stood at `v0.11.2-beta`. It was
migrated from the standalone ContraCompiler and written up from git history
when this changelog was added.

### Added

- Add `compendium_rubric`, a stateless compiler for contra-dance choreography: it applies an ordered sequence of figures to an immutable duple formation matrix (two rows by five columns per hands four) and checks the end state against a named success criterion (a single, double, triple or quadruple progression). It reads dances in `compendium_core`'s figure taxonomy, resolving aliases through `contraTaxonomy.aliases` and taking core's stated parameter defaults. Figures it does not model yet are deferred with a reason, listed in `docs/taxonomy.md`.
- Add `runCoreDance`, which reads an import draft, and `runStoredDance`, which reads a stored dance with no import record, sharing one body. `DanceRun.stoppedAt` names the figure a run stopped at.
- Add `verifyDance`, which takes a stored `compendium_core` `Dance` and returns one of ADR-008 §3.1's five states (`Works`, `WorksIfProgressionAssumed`, `DoesNotProgress`, `FigureDidNotFit`, `CannotCheckYet`) with top-level figure indexes and every assumed progression. It carries no text and never throws.
