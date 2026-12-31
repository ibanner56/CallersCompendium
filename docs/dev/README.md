# Developer docs: which document answers which question

Start here. One read of this page routinely replaces several broad greps, and it
names the documents that are **generated** so you read the source instead of the
rendering.

## By question

| Question | Read |
| --- | --- |
| What are the rules for working in this repo as an agent? | [`AGENTS.md`](../../AGENTS.md) (resident) and the chapters in [agents/](agents/) |
| Why is my session so expensive? | [agents/session-cost.md](agents/session-cost.md); `python3 tools/ci/report_comment_weight.py` for per-read comment bytes |
| How do I request/read a review, or merge safely? | [agents/code-review.md](agents/code-review.md), [agents/merging.md](agents/merging.md) |
| What does reviewing a design here keep catching? | [design-review.md](design-review.md) — the habits, and the findings they came from |
| Why does this rule exist? | [agents/incidents.md](agents/incidents.md) |
| Where is a 2026-10 audit finding or maintainer decision recorded? | [`audits/2026-10-behavior/`](audits/2026-10-behavior/README.md) — the October 2026 behaviour audit, kept as a historical record (see [Citing a record](#citing-a-record)) |
| What did the maintainer decide on the November 2026 pre-release audit's decision sheet? | [`audits/2026-11-pre-release/maintainer-decisions.md`](audits/2026-11-pre-release/maintainer-decisions.md) — one heading per question, so "decision sheet question N" resolves there |
| What did the November 2026 pre-release audit find, and what became of each finding? | [`audits/2026-11-pre-release/findings.md`](audits/2026-11-pre-release/findings.md) — one heading per finding, so "pre-release audit finding X" resolves there |
| What did the maintainer decide on the December 2026 pre-stable audit's items, on its sheet and in the chat after it? | [`audits/2026-12-pre-stable/maintainer-decisions.md`](audits/2026-12-pre-stable/maintainer-decisions.md) — one heading per item, F-01 to F-20, so "pre-stable audit item F-10" resolves there, and one per chat round; these IDs are not the November audit's |
| What did the December 2026 pre-stable audit find, and how was each finding checked? | [`audits/2026-12-pre-stable/findings.md`](audits/2026-12-pre-stable/findings.md) — one heading per item, under the same IDs, and the audit's coverage |
| What did the December 2026 documentation audit find, and what became of each finding? | [`audits/2026-12-docs/findings.md`](audits/2026-12-docs/findings.md) — one heading per finding, S01-1 to S35-17, so "documentation audit finding S10-1" resolves there, and the audit's coverage |
| What did the maintainer decide on the December 2026 documentation audit's questions? | [`audits/2026-12-docs/maintainer-decisions.md`](audits/2026-12-docs/maintainer-decisions.md) — one numbered heading per question, so "documentation audit, question 6" resolves there |
| How do I contribute / set up the toolchain? | [`CONTRIBUTING.md`](../../CONTRIBUTING.md) |
| Which Claude Code design plugins does the repo use, and how do they update? | [`CONTRIBUTING.md` § Design skills for Claude Code](../../CONTRIBUTING.md#design-skills-for-claude-code) |
| How do I show I am working on an issue, or that I stopped? | [`CONTRIBUTING.md` § Issue status](../../CONTRIBUTING.md#issue-status) |
| What is planned, and what is done? | [`docs/ROADMAP.md`](../ROADMAP.md) (open work), [`docs/ROADMAP-archive.md`](../ROADMAP-archive.md) (completed phases) |
| Why is the stack what it is? | [`docs/adr/`](../adr/) — 001 stack, 002 distribution/update channels, 003 Linux packaging, 004 Device Sync and the Athenaeum server, 005 difficulty vocabulary, 006 English country dance grammar, 007 square dance grammar, 008 Rubric choreography checking and assistance, 009 English formations aligned with ECDDB, 010 figures borrowed across dance forms, 011 published items and import by phrase (rejected), 012 position diagrams between figures (reading them is proposed; storage is in 014), 013 crib text for a whole dance (proposed), 014 lines that aren't steps, and steps left out of the count, 015 learning a caller's own wordings (built for lines typed in the dance editor; its §9 has the rest) |
| How does Device Sync work? | [`docs/design/sync.md`](../design/sync.md), [`sync-spec.md`](../design/sync-spec.md) (the wire contract), [`sync-implementation.md`](../design/sync-implementation.md); the server is [`server/README.md`](../../server/README.md) |
| What does the data model look like? | [`docs/design/domain-model.md`](../design/domain-model.md), [`docs/design/storage.md`](../design/storage.md) |
| How do imports work? | [`docs/design/imports.md`](../design/imports.md) (large; read the section index at its head) |
| What is a figure, formally? | [`docs/design/figure-taxonomy.md`](../design/figure-taxonomy.md), [`docs/design/dialect.md`](../design/dialect.md) |
| What changed in taxonomy vN / schema vN / wire vN / dance link vN? | the version histories in [`figure-taxonomy.md`](../design/figure-taxonomy.md#taxonomy-version-history) (contra, and ECD and square under it; [dance links](../design/figure-taxonomy.md#dance-link-versions) further on), [`storage.md`](../design/storage.md#schema-version-history) and [`sync-spec.md`](../design/sync-spec.md#wire-version-history) — a bump appends its entry there in the same PR |
| How does search work? | [`docs/design/search.md`](../design/search.md) |
| What may a field do — can it be exported? | the registry: `packages/compendium_core/lib/src/privacy/field_registry.dart` |
| How do I cut a release? | [`releasing.md`](releasing.md) (steps), [agents/releasing.md](agents/releasing.md) (hazards), [`release-checklist.md`](release-checklist.md). An agent session runs it with `/cut-release` ([agents/release-run.md](agents/release-run.md)); the maintainer releases each gate with `/release-gate` ([agents/release-gates.md](agents/release-gates.md)) |
| Which branch does a beta, stable or patch ship from, and what may be cherry-picked onto it? | [`releasing.md` § Release lines](releasing.md#release-lines) |
| How do I record a pending release note? | [`changelog.d/README.md`](../../changelog.d/README.md) — add one JSON fragment, not a shared CHANGELOG edit |
| How does localization work? | [`localization.md`](localization.md) |
| What did users see change? | [`app/CHANGELOG.md`](../../app/CHANGELOG.md) |
| What do users read? | [`docs/user/`](../user/) — mirrored into the app, see below |

## Run the gates

```sh
python3 tools/preflight.py           # the gates CI runs for what the branch changes, one line each
python3 tools/preflight.py --all     # every gate, whatever changed
python3 tools/preflight.py --fast    # Python gates only, no Dart/Flutter
python3 tools/preflight.py --list    # what runs, what is left out, and why
```

Each gate also lives in [`.github/workflows/_checks.yml`](../../.github/workflows/_checks.yml)
with a comment saying which defect it exists to prevent — that file is the
authoritative list. `preflight.py` holds the same gates and, by default, runs
the ones the branch's changes route to, and within a Dart suite the test files
those changes reach:
[what a default run selects](agents/verification.md#what-a-default-run-selects).

## Citing a record

Design documentation on `main` does not point to files or recorded decisions on
another branch (the maintainer's rule, 2026-11-12). A branch is deleted or
rewritten long before the document that cites it is retired, and a decision
whose only record is on a branch loses its provenance with it. So:

- If a document or comment needs to cite a record that lives only on a branch
  (an audit report, a decision log), bring the record onto `main` in the same
  PR and cite its path there. Copy it byte-for-byte if anything cites it by
  `file:line`.
- A `file.dart:N` or `doc.md:N` line citation in `docs/**/*.md` goes stale
  whenever lines are added above it, usually by sliding onto another line,
  which nothing can tell from the right one. Cite a symbol (`` `_tagsForMany`
  in `dance_repository.dart` ``), a section heading (`` `settings.md`,
  "Venues" ``) or the file instead.
  A bare `` `:N` `` or `` `:N-M` `` that leans on a file named earlier drifts
  the same way.
  `python3 tools/ci/check_doc_line_citations.py` counts every backticked
  `file.dart:N`, `doc.md:N` and bare `` `:N` `` citation against
  `tools/ci/doc_line_citations_ceiling.json` (`docs/dev/audits/` is excluded:
  dated records). `` `:80` `` and `` `:443` `` with no backticked `.dart` or
  `.md` path before them on the line are read as web ports and not counted;
  after a path they count. Backticked `file.dart:N` and `doc.md:N` citations are down to 0;
  the bare ones are down to 0 too, so the ceiling is 0 and any new citation fails the check. It runs in
  `_checks.yml` and in its own `.github/workflows/doc-line-citations.yml`
  (`ci.yml` skips `_checks.yml` for a Markdown-only PR); the latter is not a
  required check. Since every citation counts, only a Markdown change can move
  the count.
- To say where work was done, cite the merged PR (`#N`) or a commit SHA that
  is on `main`, not the branch it was built on. A GitHub link pins such a SHA
  or `main`, never a branch. A SHA that exists only on a branch is a branch
  citation in disguise: it stops resolving once the branch is deleted, and
  the check below cannot tell (CI checks out a single commit).
  The one exception is Rubric's own docs under `packages/compendium_rubric/docs/`,
  written on the retired `rubric` branch before it was squash-merged (#2816):
  the commits they cite as "`rubric` at `<sha>`" are kept reachable by the
  `rubric-archive` tag on that branch's last commit. New citations follow the
  rule above.
- Naming the branch a *planned* piece of work will be built on, in a plan
  table, is fine: that names work, not a place where a record lives.
- A decision recorded only on a private page or in a session has no record on
  `main` either. The November 2026 pre-release audit's decision sheet was such
  a page; its answers are recorded in
  [`audits/2026-11-pre-release/maintainer-decisions.md`](audits/2026-11-pre-release/maintainer-decisions.md),
  one heading per question, so "decision sheet question N" can be looked up
  there. Its findings, cited as "pre-release audit finding X", were on another
  private page, the audit's ledger; they are recorded in
  [`audits/2026-11-pre-release/findings.md`](audits/2026-11-pre-release/findings.md),
  one heading per finding. No gate checks finding citations against it: the
  maintainer chose the record without a check (decision sheet question 76).
- The December 2026 pre-stable audit's decision sheet was another such page.
  Its answers, and the chat rounds that followed it, are recorded in
  [`audits/2026-12-pre-stable/maintainer-decisions.md`](audits/2026-12-pre-stable/maintainer-decisions.md),
  and its findings in
  [`audits/2026-12-pre-stable/findings.md`](audits/2026-12-pre-stable/findings.md),
  one heading per item in each. Cite an item as "pre-stable audit item F-10"
  and a chat question as "chat round 3, question 1": the item IDs F-01 to F-20
  are not the November audit's finding IDs of the same shape. No gate checks
  these citations; the decision-sheet check below reads only the November
  record.
- The December 2026 documentation audit's findings are recorded in
  [`audits/2026-12-docs/findings.md`](audits/2026-12-docs/findings.md), one
  heading per finding, and the maintainer's answers in
  [`audits/2026-12-docs/maintainer-decisions.md`](audits/2026-12-docs/maintainer-decisions.md),
  one heading per question. Cite them as "documentation audit finding S10-1" and
  "documentation audit, question 6". No gate checks these citations.

`python3 tools/ci/check_branch_citations.py` enforces the common shapes of this
in every Markdown file, the text files under `docs/`, and the comments of
hand-written Dart. In the same files it checks that a citation of the
pre-release audit's decision sheet, in its two common wordings ("decision sheet
question N", "question N of the … decision sheet"), names a question that has a
heading in that record. Its docstring lists exactly what it flags, what it
knowingly misses, and the exempt paths: the October audit record, whose logs
name the session branches its work was built on and must stay byte-for-byte,
and, for the decision-sheet check only, the November decisions record itself
(`maintainer-decisions.md`).

`python3 tools/ci/check_conflict_markers.py` fails on a leftover merge-conflict
marker (seven `<`, `>` or `|` at the start of a line) in any tracked text file.
It runs on every pull request in its own workflow, Markdown-only ones included,
since a conflict resolved in a hurry most often leaves its markers in a doc
that no compiler reads. Its docstring lists what it knowingly misses.

`python3 tools/ci/check_doc_link_targets.py` fails on a relative Markdown link
whose file does not exist, or whose `#fragment` matches no heading or `<a id>`
in the Markdown file it points at. It reads every Markdown file except
generated ones and the in-app copy of the user guides, and runs on every pull
request in its own workflow, since renaming any file can break a link to it.
Its docstring lists what counts as a link and what is not read.

## Generated files: read the source, not the rendering

Generated Markdown carries a `<!-- generated-by: ... -->` marker on its first
line naming the tool and the source. Generated Dart carries its generator's own
header instead (`// GENERATED CODE - DO NOT MODIFY BY HAND` from drift;
`flutter gen-l10n` emits no marker at all), so `grep -rl 'generated-by:'` finds
only the Markdown — the table below is the authoritative list. Never hand-edit
one: the edit is lost at the next regeneration, and for most committed rows a
gate fails first (the brand PNGs are not checked).

| Generated | From | By |
| --- | --- | --- |
| the field-catalogue block of [`data-classification.md`](data-classification.md) | `packages/compendium_core/lib/src/privacy/field_registry.dart` | `packages/compendium_core/tool/generate_data_classification_doc.dart` |
| `app/assets/docs/user/*.md` and `app/assets/docs/user/images/*.png` (the in-app User Guide bundle) | `docs/user/*.md` and `docs/user/images/*.png` | `tools/ci/sync_user_docs.py` |
| the `/guide/` section of the Pages site | `docs/user/*.md` | `tools/site/render_user_docs.py` |
| `app/lib/l10n/*.dart` | `app/lib/l10n/*.arb` | `flutter gen-l10n` |
| `app/{linux,windows}/flutter/generated_plugin*` and `app/macos/Flutter/GeneratedPluginRegistrant.swift` | the plugins in `app/pubspec.yaml` | `flutter pub get` |
| `packages/compendium_core/lib/src/storage/database.g.dart` | `tables.dart` | `build_runner` (drift) |
| `packages/compendium_core/lib/src/sync/generated_sync_allow_list.dart` | `privacy/field_registry.dart`, `privacy/settings_registry.dart` and `sync/wire_mapping.dart` | `packages/compendium_core/tool/generate_sync_allow_list.dart` (`test/sync/wire_mapping_test.dart` fails when it is stale) |
| `packages/compendium_core/drift_schemas/generated/*.json` and `packages/compendium_core/test/storage/generated/*.dart` | a database written by `tool/write_head_database.dart` at each schema version | `drift_dev` — see [`drift_schemas/README.md`](../../packages/compendium_core/drift_schemas/README.md) |
| launcher icons, launch marks, `app/assets/brand/mark-raised.png` and the macOS DMG background (committed PNGs) | the SVGs in `app/assets/brand/` | the scripts in `tools/brand/` — local only, not run or checked in CI; see [`app/assets/brand/README.md`](../../app/assets/brand/README.md) |

`app/assets/docs/` is a byte-for-byte mirror, gated by
`python3 tools/ci/sync_user_docs.py --check`; it deliberately carries **no**
marker of its own, because the app shows the bundle as written, so a comment
line would be user-visible. The only comments it takes out are the
keyboard-passage markers ([style guide](../user/style-guide.md), "Passages about
a keyboard"). Edit `docs/user/`, then run the tool with `--write`.

`app/CHANGELOG.md`, `packages/compendium_core/CHANGELOG.md`,
`packages/compendium_rubric/CHANGELOG.md` and `server/CHANGELOG.md` are
release-managed historical records. Their pending source is
[`changelog.d/`](../../changelog.d/); the release compiler preserves prior
history while consuming validated JSON fragments, so these are not fully
reproducible generated files.

## Where the code lives

| Area | Path |
| --- | --- |
| Domain core (no Flutter — ADR-001) | `packages/compendium_core/lib/src/` |
| Importers and dialects | `packages/compendium_core/lib/src/imports/`, `.../dialect/` |
| Taxonomy | `packages/compendium_core/lib/src/taxonomy/` |
| Privacy registry | `packages/compendium_core/lib/src/privacy/` |
| Schema and migrations | `packages/compendium_core/lib/src/storage/` |
| Device Sync (client side) | `packages/compendium_core/lib/src/sync/` |
| Athenaeum sync server (pure Dart, a workspace member) | `server/` |
| Rubric choreography compiler (pure Dart, a workspace member — ADR-008) | `packages/compendium_rubric/` |
| UI | `app/lib/src/screens/`, `app/lib/src/widgets/` |
| Android share intake (size cap, staging, cold vs warm) | `app/android/app/src/main/kotlin/.../IncomingFileStager.kt`; JVM tests in `app/android/app/src/test/` |
| CI ratchets | `tools/ci/` (each `check_*.py` / `report_*.py` should have a matching `test_*.py`; `check_l10n_drift.py`, a thin wrapper, has none. `tools/ci/check_doc_gate_references.py` fails when a developer doc cites a `tools/` script that does not exist, or a cited `check_*.py` / `tools/release/*.py` with no sibling test, so renaming a gate means updating the docs that name it. `tools/ci/check_doc_link_targets.py` fails when a relative Markdown link points at no file or heading. `tools/test_preflight.py` asserts every `test_*.py` under `tools/` is run by a workflow and by preflight. `select_dart_tests.py` is not a gate: preflight asks it which test files a change reaches. `failing_tests.py` is not a gate either: every `dart test` / `flutter test` run in CI and preflight goes through it, and a red run ends by naming its failing tests, as a CI annotation and job summary and in preflight's excerpt) |
| Release tooling | `tools/release/` |
| Site rendering | `tools/site/` |
