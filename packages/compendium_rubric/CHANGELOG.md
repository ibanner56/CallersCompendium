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

## [0.2.0] - 2026-12-14

### Changed

- `verifyDance` no longer uses the harness's progression guesses. A dance whose record marks no progression is run once with its last figure marked: it reads `WorksIfProgressionAssumed` (that figure) if it compiles, and `CannotCheckYet` with the new `CannotCheckReason.progressionNotMarked` if it mismatches or a figure refuses. Other reasons, such as a free-text or deferred figure, are unchanged. `marksProgression` says whether a dance marks one where the harness reads it.
- `zig_zag` follows core's taxonomy v41: a weave of more than one place is deferred rather than compiled as a one-place weave, and a one-place weave whose `destination` is the next neighbours, third or fourth neighbours is read as the progression to them, as the note "R;L to N2" was before v41. A weave's `destination` no longer counts as a figure danced with those neighbours.
- `roll_away` follows core's taxonomy v41: `halfSashay` defaults to true, a `halfSashay: false` without `guideStaysPut: true` beside it (written before v41) is read as a half sashay, and a roll away where the guiding dancer stays put is deferred. `RollAway` takes the optional `where` (`across`, `along`, `diagonally`; `RollAway.wheres`), and an unknown `where` is refused.
- `star_promenade` follows core's taxonomy v41: `dance_json` reads the core's `center` and `centerHand` into `centre` and `centreHand` when the centre is `role1s` or `role2s` (any other centre is ignored, as before), and the Caller's Box bridge reads them before the note. A stated `who: unspecified` is read as the `role1s` default at a half or whole turn and is deferred at an odd quarter.
- A `balance` that states a `formation` (core's contra taxonomy v41) is deferred rather than danced as a plain balance. `balance_the_ring`, now an alias of `balance`, still builds its own operation while the figure holds every pin of the alias, and a `balance` that states every pin of `balance_the_ring` (or leaves one at `balance`'s default) is read as one.
- A `contra_corners` whose `fraction` (core's contra taxonomy v41) is anything but `full` is deferred rather than compiled with a full contra corners' landing; a full one compiles as before.
- A hall walk with core's new `face` ender (contra taxonomy v41) is deferred, like the other enders the rubric does not dance yet.
- A `zig_zag` of half a place (a veer) is deferred, as a weave of more than one place is, instead of failing as a malformed number.
- `circle` and `star` defer a `who` other than everyone, rather than turning the whole ring.
- A `petronella` that states a `twoPerson`, `who`, `places` or `direction` (core's contra taxonomy v41) other than a plain petronella's is deferred rather than compiled as one place to the right; a plain one compiles as before.

### Fixed

- A stored dance that marks its progression on a figure inside a `meanwhile` or `modifier` has the mark read as the container's (`dancedFigures`), at any depth; several marks inside one container become its one mark. Before, the parser refused the flagged child and `verifyDance` read `CannotCheckYet`.
- `form_short_waves` (and `pass_the_ocean`, which forms its wave) no longer says a wave along the set, or in another direction that is not across, is built on a diagonal: its refusal now gives the reason for the direction it was given.

### Removed

- `DoesNotProgress.assumed` and `FigureDidNotFit.assumed`: those results now rest only on a marked progression.
- `RollAway.halfSashay`: every roll away the compiler models is a half sashay.

## [0.1.0] - 2026-12-11

The first version in this repository, as it stood at `v0.11.2-beta`. It was
migrated from the standalone ContraCompiler and written up from git history
when this changelog was added.

### Added

- Add `compendium_rubric`, a stateless compiler for contra-dance choreography: it applies an ordered sequence of figures to an immutable duple formation matrix (two rows by five columns per hands four) and checks the end state against a named success criterion (a single, double, triple or quadruple progression). It reads dances in `compendium_core`'s figure taxonomy, resolving aliases through `contraTaxonomy.aliases` and taking core's stated parameter defaults. Figures it does not model yet are deferred with a reason, listed in `docs/taxonomy.md`.
- Add `runCoreDance`, which reads an import draft, and `runStoredDance`, which reads a stored dance with no import record, sharing one body. `DanceRun.stoppedAt` names the figure a run stopped at.
- Add `verifyDance`, which takes a stored `compendium_core` `Dance` and returns one of ADR-008 §3.1's five states (`Works`, `WorksIfProgressionAssumed`, `DoesNotProgress`, `FigureDidNotFit`, `CannotCheckYet`) with top-level figure indexes and every assumed progression. It carries no text and never throws.
