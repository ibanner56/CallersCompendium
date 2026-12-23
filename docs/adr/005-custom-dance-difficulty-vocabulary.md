# ADR-005: User-defined dance difficulty vocabulary

- **Status**: Accepted (29 November 2026), with the errata below recording
  where what shipped differs from the text. The maintainer decided to record
  the differences as errata and accept it (decision sheet question 68,
  `docs/dev/audits/2026-11-pre-release/maintainer-decisions.md`).
- **Erratum (2026-10-30)**: "Decision" says a level "with any dance reference
  is rejected", and "Consequences" says a level "cannot be deleted while
  assigned". Both were read as counting dances in Recently Deleted. By the
  maintainer's trash-policy decision (2026-10-29, option b; confirmed with
  R2-trash-docs on 2026-10-30, both in
  `docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-29.md` and
  `maintainer-decisions-2026-10-30.md`), only a **live**
  dance's reference blocks deletion. A dance in Recently Deleted keeps its
  reference to the tombstoned level. The text below is left as written; read
  "dance reference" and "assigned" as live dances only. The guard is
  `DifficultyLevelRepository.delete`, and sync-spec §6.8 was amended the same
  day to match.
- **Erratum (2026-11-29)**: "Rationale" says creating levels automatically for
  importer strings was rejected. A Caller's Companion `.USR` import creates one
  in a single case: a dance with levels checked at two or more different steps
  of Caller's Companion's scale, which reads as a combined level named from
  that scale, such as "Easy/Intermediate". The import reuses a live level of
  that name, ignoring case and spacing, or restores a deleted one, and
  otherwise creates it, placed among the receiver's levels by Caller's
  Companion's scale. Undoing the import
  removes the levels it created and deletes again those it restored, unless a
  dance that survives the undo uses one (`_mapLevel` and `ccLevelScale` in
  `callers_companion_mapping.dart`; `_resolveDifficultyLevels` and
  `_placeLevels` in `callers_companion_usr_import.dart`; issue #1973). A label
  that matches no level and is not such a combination still stays unspecified
  with a warning, as "Decision" says. The name matching and the placement are
  maintainer decisions, and restoring a deleted level the author's call, as
  recorded in `docs/design/imports.md` ("Caller's Companion migration"). The
  text below is left as written.
- **Erratum (2026-12-23)**: "Decision" says shares "merge records by ID", which
  the shared-file import did by overwriting the receiver's label and position.
  It no longer does, by the maintainer's decision (issue #3231): the receiver's
  own definition always wins, and a level is added or restored only when an
  imported dance uses it (`_commitDifficultyLevels` in
  `compendium_archive_import.dart`; `docs/design/imports.md`, "Difficulty levels
  in a shared file"). A backup restore is unchanged. The text below is left as
  written.
- **Roadmap item**: Issue #1200
- **Deciders**: Maintainers

## Context

The app currently persists a three-value `DanceLevel` enum. Callers need to use
different difficulty vocabularies, reorder their levels, and rename levels
without rewriting every dance. Difficulty is also a live ordered search
dimension and travels through backups, shares, and device sync.

Changing the enum directly would make labels the identity, break old drafts and
archives, and make independently configured devices unable to reconcile a
dance's assignment safely. Deleting a referenced level would leave an invalid
dance unless the write boundary enforces the relationship.

## Decision

Persist difficulty levels as ordered records with immutable IDs, normalized
unique labels, and sync timestamps. The three shipped levels use fixed IDs so
existing databases and cross-installation archives decode deterministically;
user-created levels receive generated IDs. Dances persist the nullable level ID,
not the label. Renaming and reordering update the level record only.

Archives carry the vocabulary records and old enum-name archives decode through
the fixed shipped IDs. Restores and shares merge records by ID under explicit
conflict and atomicity rules. External importer labels that do not match a
configured level remain unspecified and produce the existing warning.

Deletion is a repository transaction: a level with any dance reference is
rejected, including a shipped level. Unreferenced levels may be soft-deleted
and their tombstones participate in device-sync conflict resolution.

## Rationale

Stable IDs preserve assignments across label edits and avoid treating a rename
as a destructive delete/add. Fixed shipped IDs make migration and common
archives deterministic, while generated IDs avoid collisions for new local
levels. Keeping the vocabulary in the core archive gives whole-app backups one
source of truth rather than duplicating it in settings.

Persisted labels were rejected because renaming would be indistinguishable from
deleting an old level and would make old drafts and archives ambiguous.
Auto-creating levels for arbitrary importer strings was rejected because an
external label has no trustworthy position or relationship to the recipient's
ordered scale.

## Consequences

The schema, archive, draft, sync, privacy, search, and UI contracts all need
versioned compatibility work. A level cannot be deleted while assigned, and
deleted-level tombstones must be retained long enough for sync convergence.
Older readers can warn when they encounter vocabulary-bearing archives rather
than silently dropping assignments.

## Revisit triggers

- A future shared taxonomy requires globally coordinated IDs instead of local
  custom vocabularies.
- Device Sync gains a conflict policy that supersedes ID-keyed record merges.
- Product requirements allow reassignment-on-delete rather than guarded deletion.
