# Contributing to Caller's Compendium

Thank you for helping build a community-maintained tool for dance callers.
Contributions of every kind are welcome, and many of the most valuable ones
need no code at all.

## Ways to contribute

- **Use it and tell us how it went.** Callers using the app at real gigs are
  the project's most important source of feedback — see
  [Feedback and testing](#feedback-and-testing) below.
- **Report bugs and suggest features** through the
  [issue forms](https://github.com/ibanner56/CallersCompendium/issues/new/choose).
- **Improve the user guides.** The [user docs](docs/user/) are plain Markdown;
  the [style guide](docs/user/style-guide.md) explains the conventions.
- **Share dance-notation expertise.** Interesting or unusual dances that stress
  the figure model make excellent test cases.
- **Translate the interface** — see [docs/dev/localization.md](docs/dev/localization.md).
- **Write code.** Start with the [roadmap](docs/ROADMAP.md) and the design docs
  in [docs/design/](docs/design/). [docs/dev/README.md](docs/dev/README.md) maps
  which document answers which question — including which files are
  **generated** and must not be hand-edited. The rest of this guide covers the
  development workflow.

Working through an agent? [`AGENTS.md`](AGENTS.md) is the resident guide, and
[docs/dev/agents/](docs/dev/agents/) holds the per-phase chapters it points at.

## Ground rules

- Be kind. See our [Code of Conduct](CODE_OF_CONDUCT.md).
- The project is **AGPL-3.0-only**; all contributions are accepted under that
  license, together with the [App Store / managed-marketplace distribution
  exception](LICENSE-EXCEPTION.md) (an AGPL-3.0-only §7 additional permission) — so
  the app can be published on the App Store and Google Play while the source
  stays fully AGPL-3.0-only.
- If you port code from another project, its license notice must ship with the
  port: see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- Significant design changes start as a discussion or an ADR proposal
  (see below) — not as a surprise PR.

## How we work

### Branches & commits
- Branch from `main`; short-lived feature branches named
  `kebab-case-description`.
- Commits: imperative subject ≤ 72 chars, body explaining *why*. Keep commits
  atomic and self-explanatory — reviewers and future maintainers read history.
- PRs must pass CI (build, tests, lint, formatting) before review.

### Issue status

Issues have a GitHub **status**: the dropdown under the title (Backlog, Todo,
In progress, In review; closed as Done, Not planned or Duplicate). Issues filed
before the repository adopted statuses may have none until someone sets one. The
status is how everyone, human or agent, can tell at a glance whether an issue is
free to pick up, so keep it true while you work on one.

Assigning and setting a status need triage access or higher. Without it, GitHub
ignores the change: comment on the issue instead to say you are taking it (or
letting it go), so a maintainer can update it.

1. **Before you start**, read the status. An issue in **In progress** or **In
   review** already has someone on it: look at its assignee and linked pull
   requests, and ask on the issue before starting parallel work.
2. **When you start**, assign yourself and set the status to **In progress**.
   (Assigning alone only moves an issue to **Todo**.)
3. **Open the PR with a closing keyword** (`Closes #123`). GitHub then moves the
   issue to **In progress** while the PR is a draft and **In review** once it is
   ready for review, and back to **In progress** if the last such PR returns to
   draft, closes unmerged or is unlinked. Check that it moved; if your PR does
   not close the issue, set the status yourself.
4. **If you stop before finishing**, unassign yourself, set the status back to
   **Todo** if the work is still planned (**Backlog** if not), and leave a
   comment saying what is done and what is left. GitHub never moves an issue
   back to Todo or Backlog on its own.
5. **Closing** happens when the PR merges into `main`, which closes the issue as
   completed and marks it **Done**. Closing as **Not planned** or **Duplicate**
   is a maintainer decision.

Agents and scripts set the status through the REST API, and must check the
value it returns, because a status the caller may not set is dropped without an
error:

```sh
gh api -X PATCH repos/ibanner56/CallersCompendium/issues/<N> -f status="In progress" --jq .status.name
```

Search by status with the quoted name, for example
`is:issue is:open status:"In progress"`.

The `status: …` *labels* are a separate thing: the triage lifecycle in the
[triage rubric](docs/beta/triage-rubric.md#status-the-lifecycle). Maintainers
and automation set those, including `status: in-progress`; contributors don't
need to. GitHub's issue statuses are in public preview, so the API and the
automatic moves may change;
[GitHub's docs](https://docs.github.com/en/issues/tracking-your-work-with-issues/learning-about-issues/about-issue-statuses)
are the reference.

### Testing expectations
All business logic ships with comprehensive tests covering happy paths,
error paths, and edge cases. UI changes include widget tests where practical
and must satisfy the [accessibility baseline](docs/research/accessibility-baseline.md)
(semantics, keyboard, contrast) — a11y is an acceptance criterion, not polish.

CI holds a line-coverage floor on both packages, generated sources excluded:
`compendium_core` at 80% (`tools/ci/check_core_coverage.py`) and the app at 90%
(`tools/ci/check_app_coverage.py`, which fails when the report is missing or
empty rather than skipping). Locally, `tools/preflight.py` checks them with
`--all`; most default runs leave them to CI. Both gate only what the tests load, so a file no
test imports is not measured. The floors are a backstop, not the target: raise
one when the measured number rises, and do not lower one to land a change.

### Screenshots for UI changes
A PR from an external contributor that changes anything a user can see includes
screenshots of the change in its body. Without them the PR is not ready for
review — a reviewer who cannot see the change cannot tell a fix from a
regression. A PR opened by the maintainer (@ibanner56), or by an agent
session working for them under any account, does not need them.

- **What counts:** every surface whose appearance or wording changes — screens,
  dialogs, navigation, empty and error states, platform chrome. Not just
  layout; a renamed button or a new tooltip is a UI change.
- **Before and after**, of the same surface at the same size, so the reviewer
  can see what moved. A brand-new surface has no "before": the after shot is
  enough.
- **A short recording** instead of stills when the change is motion, timing, or
  a transition (attach a `.gif` or `.mp4` to the body).
- **Attached to the PR body**, not linked from the branch. A link to a file on
  the branch stops resolving when the branch is deleted; an uploaded attachment
  stays with the PR.
- **The build that changed.** State the platform, window size, and build the
  shot is from — a screenshot of a different platform or of a debug banner over
  the area under review demonstrates nothing.

When no device or simulator is available, a golden image is acceptable
evidence if it covers the whole surface that changed. The repository has no
golden tests, so write a temporary one: pump the changed surface at a stated
size, call `loadBundledFonts(tester)` (`app/test/support/real_fonts.dart`) first so
the text is drawn in the app's fonts rather than the test font's boxes, and end
with `matchesGoldenFile`. `fvm flutter test --update-goldens <that test>` writes
the image. Attach it, say in the body that it is a golden and at which surface
size, and do not commit the test or the image.

### Design skills for Claude Code

The repository enables two third-party Claude Code plugins for UI design work:

- `bencium-controlled-ux-designer` — UI/UX guidance for accessible interfaces
  that asks before making design decisions.
- `bencium-innovative-ux-designer` — developing a new visual language through ten
  typography-led design directions. Its own description says not to use it for
  routine UI fixes, small components or applying an existing design system.

They are not copied into this repository. They come from the
[`bencium/bencium-marketplace`](https://github.com/bencium/bencium-marketplace)
plugin marketplace, declared with the two plugins in
[`.claude/settings.json`](.claude/settings.json).

**Setting up.** Claude Code adds a repository's marketplace only after you
[trust the folder](https://code.claude.com/docs/en/permissions#what-runs-before-you-trust-a-folder),
and enabling a plugin in the project file
[doesn't install it](https://code.claude.com/docs/en/plugins/loading#enabled-in-project-settings-but-not-installed).
Once per clone, start `claude` in it, accept the trust prompt, exit, and run:

```sh
claude plugin install bencium-controlled-ux-designer@bencium-marketplace --scope project
claude plugin install bencium-innovative-ux-designer@bencium-marketplace --scope project
```

If that says the marketplace hasn't been added, run
`claude plugin marketplace add bencium/bencium-marketplace` first.

To opt out on your machine, set the plugin to `false` in
`.claude/settings.local.json`.

**Updates.** The marketplace entry sets `autoUpdate`, which is
[off by default for third-party marketplaces](https://code.claude.com/docs/en/settings-reference#extraknownmarketplaces);
[some environment variables](https://code.claude.com/docs/en/plugins/loading#when-auto-update-runs)
turn it off again. An update arrives when the author changes a plugin's
`version`, not on every commit:
[the version is how Claude Code detects an update](https://code.claude.com/docs/en/plugins/loading#versions-and-updates).
Nothing here pins or reviews a new version before it loads, so it is taken on
trust in the author. At marketplace commit `00261c1` both plugins held only
skill and documentation files and a manifest, but a later version could add
more, such as hooks.

**Cloud sessions.** In Anthropic's words,
["An Anthropic-hosted cloud session doesn't add the marketplaces a repository lists under `extraKnownMarketplaces`, because that requires the workspace trust dialog, which the session doesn't show."](https://code.claude.com/docs/en/plugins/loading#plugins-shared-through-a-repository)
To use a plugin there,
[add it to your claude.ai account](https://code.claude.com/docs/en/plugins/install#install-a-plugin)
at [claude.ai/customize/plugins](https://claude.ai/customize/plugins), then start
a new session.

### Versioned formats: bank changes in the unreleased vNext
Six version numbers mark formats other installs depend on:

| Version | Declared in | Process |
| --- | --- | --- |
| `kCompendiumSchemaVersion` | `packages/compendium_core/lib/src/storage/database.dart` | [Database schema migrations](#database-schema-migrations) |
| `contraTaxonomyVersion` | `packages/compendium_core/lib/src/taxonomy/contra_taxonomy.dart` | [Taxonomy version history](docs/design/figure-taxonomy.md#taxonomy-version-history) |
| `syncWireVersion` | `packages/compendium_core/lib/src/sync/sync_codec.dart` | [sync-spec §7.2](docs/design/sync-spec.md#72-allow-list-validation), "An unreleased `v`"; [Wire version history](docs/design/sync-spec.md#wire-version-history) |
| `ecdTaxonomyVersion` | `packages/compendium_core/lib/src/taxonomy/ecd_taxonomy.dart` | [ECD taxonomy versions](docs/design/figure-taxonomy.md#ecd-taxonomy-versions) |
| `squareTaxonomyVersion` | `packages/compendium_core/lib/src/taxonomy/square_taxonomy.dart` | [Square taxonomy versions](docs/design/figure-taxonomy.md#square-taxonomy-versions) |
| `danceLinkVersion` | `app/lib/src/export/dance_code.dart` | [Dance link versions](docs/design/figure-taxonomy.md#dance-link-versions) |

A version is only worth a number once something outside `main` carries it.
If no release tag carries `main`'s value yet, that value is the unreleased
*vNext*. Add your change to vNext rather than bumping again, so that every
unreleased change ships together under one number (the maintainer's direction
of 2026-10-13, recorded in the description of
[#1752](https://github.com/ibanner56/CallersCompendium/pull/1752), which the
authoring session wrote; there is no tracker comment). Bump only once a release
carries `main`'s value. That release need not be on `main`: a re-soak can ship
vNext from a `release/X.Y` branch first
([Release lines](docs/dev/releasing.md#release-lines)). The gates learn of that
only from the line's tag, so an amendment `main` makes after the cherry-pick
gives the shipped number a second form once the line releases. For the schema,
`meta` then refuses `main`'s next release until `main`'s dump for that version
is the line's again, though it cannot see an amendment to the step's data work;
for the other five, no gate notices.
Check all six at once, from a branch up to date with `main` (one behind a bump
on `main` reads as lowering the constant), with:

```sh
git fetch --tags origin
python3 tools/ci/check_version_bump_policy.py origin/main
```

For each constant it compares your branch's value with `main`'s and names the
release carrying the highest value.

The wire version needs one more step. The Athenaeum server is deployed ahead
of app releases and validates manifests with this same codec, so a server
image built after a wire bump already enforces vNext. That doesn't make vNext
shipped: amend it all the same, and redeploy the server before any client
emits the amended form, as for any manifest change. Ask the maintainer what is
deployed if you can't tell.

A second bump is gated: `check_version_bump_policy.py` fails a PR that raises
one of these six constants while `main` already carries a value above every
release tag's, and names the constant. It compares tags only, never what is
deployed. A PR into a `release/X.Y` branch is judged against that line's
releases instead. When you amend vNext rather than bump, none of the CI version
gates (`check_schema_migration.py`, `check_version_history.py`,
`check_version_bump_policy.py`) notices, because the constant does not move.
Amending vNext's ledger entry and tests is on you. Anything run from source at
vNext before your change (a dev database, a dev sync store) does not see it
again. Recreate it rather than bumping.

### Database schema migrations
The local database schema is versioned by `schemaVersion` in
[`packages/compendium_core/lib/src/storage/database.dart`](packages/compendium_core/lib/src/storage/database.dart).
When you change the schema:

- **First check whether head has shipped**, as
  [above](#versioned-formats-bank-changes-in-the-unreleased-vnext). If it has
  not, add your change to vNext instead of bumping: see
  [Adding to an unreleased version](#adding-to-an-unreleased-version) below.
- When you do bump, bump `schemaVersion`, add the matching `MigrationStrategy` step, and ship a
  migration test/fixture (`test/storage/migration_test.dart` and/or a
  `test/storage/fixtures/` fixture). CI **fails** a PR that bumps
  `schemaVersion` without adding or changing such a test/fixture. A test built
  from a drift schema dump seeds its own rows, so it cannot notice a step that
  corrupts existing data; the **floor** version therefore keeps a real
  fixture captured from its release tag (`test/storage/fixtures/v40.sqlite`,
  exercised by `real_release_fixture_test.dart`), and raising the floor
  requires capturing the next one (see "Retiring a schema version" in
  [`docs/design/storage.md`](docs/design/storage.md)).
- Add a drift schema dump for the new version under
  [`packages/compendium_core/drift_schemas/`](packages/compendium_core/drift_schemas/README.md).
  `test/storage/schema_verification_test.dart` asserts that migrating from
  every recorded version reproduces the schema a fresh database gets at head,
  so a missing dump is a failing test rather than a silent coverage hole. The
  README there covers regeneration — note that `drift_dev` cannot run from this
  workspace and is driven from a throwaway project.
- **Never bump `schemaVersion` in a stable PATCH release.** A schema change
  is a data-format change and rides at least a MINOR version bump, or a
  re-soak beta while its minor has no stable (the maintainer's decision of
  2026-12-22, recorded in
  [#3189](https://github.com/ibanner56/CallersCompendium/pull/3189)). The
  release workflow enforces it, and PR CI checks the release-preparation PR
  the same way (`tools/ci/check_changelog_promoted.py`): a release on the same
  `X.Y` line as the previous published tag, with `Z` above zero, fails if the
  schema rose, unless it is a `-beta` whose previous published tag is a beta of
  that `X.Y`. So does a stable whose schema differs from the beta it promotes,
  and a release never lowers it. PR CI tells a re-soak's preparation from a
  stable's by the PR title, `docs(release): prepare vX.Y.Z-beta`. The rule
  that a stable keeps its beta's schema, and the tooling that keeps a re-soak's
  new version the same on `main`, were designed with that change, not decided
  by the maintainer
  ([Release lines](docs/dev/releasing.md#release-lines), "Re-soak").

#### Adding to an unreleased version

When head is vNext, a change joins it rather than following it:

- Put the DDL in the existing `if (from < N)` step for vNext, beside what is
  already there. Guard it on the live schema (`pragma_table_info`,
  `sqlite_master`) as the neighbouring steps do, so the step stays idempotent.
- Extend vNext's group in `migration_test.dart` (upgrading from the last
  *shipped* version), and amend vNext's entry in the
  [schema version history](docs/design/storage.md#schema-version-history)
  rather than adding one.
- Regenerate vNext's dump and schema class as the
  [drift_schemas README](packages/compendium_core/drift_schemas/README.md#amending-the-unreleased-head)
  describes. `schema_verification_test.dart` fails while the committed dump
  is stale.
- Add a `data_migrations` entry to your own `changelog.d/` fragment. The
  release notes give the schema range once, from the version the previous
  release shipped to vNext.

CI checks less here than for a bump. The constant does not move, so neither
`check_schema_migration.py`, `check_version_history.py` nor
`check_version_bump_policy.py` notices the change.
The migration test and the ledger entry are on you.

**Check again after every sync, and before you merge.** The day vNext is
tagged, these steps edit a version users have: their databases are already
stamped `N`, `onUpgrade` never re-runs the step, and the first query on the new
column fails for every upgraded install. A branch started before the tag does
not know. Re-run the check
[above](#versioned-formats-bank-changes-in-the-unreleased-vnext); if a release
tag now carries head's number, bump instead. `check_schema_migration.py`
refuses a change to a released version's dump (unless its JSON is unchanged in
meaning, as a regeneration leaves it) or schema class, and exits 2 when no
release tag is fetched. No gate sees an edit to the released `if (from < N)`
step itself.

Only someone running a build from `main` can have a database already stamped
vNext. `onUpgrade` does not re-run the step for it, so
it lacks what you added, and the app fails on the first query that reads the new
column or table. The default is to accept that: recreate such a database, or
apply the DDL to it by hand. It is never a reason to bump.

Repair it in code only when such files are already in use, as v39 was
([#1760](https://github.com/ibanner56/CallersCompendium/pull/1760): a
development build had stamped v39 before the step was complete, and every sync
pass failed). The precedent is an idempotent `_ensureV<N>Schema` helper that
both the `from < N` step and `beforeOpen` call, so the repair runs on every open
of a file stamped `N` or later (`database.dart`, with
`v42_partial_stamp_repair_test.dart`). Weigh the cost: the helper runs on every
open for as long as it stays. v42 is repaired this way today, because test
builds stamped it before later pieces joined it while it was unreleased, and
reading a dance then failed on a missing column. v39's repair was retired with
v39: the repair (#1760) merged before the v40 step (#1772), so every build that
could stamp a file past v39 repaired it on that same open, and a file still at
v39 is now below the floor.
`_ensureV41Schema` has no `beforeOpen` call, so copying that helper does not
give you the repair.

Old schema versions are **retired** once they fall below the oldest supported
release: `kMinSupportedSchemaVersion` is the floor, a database stamped below it
is refused rather than partially migrated, and CI fails any PR that reintroduces
a fixture, generator or dump for a retired version. Raising the floor is
user-visible — those databases stop opening — so it needs an app changelog
fragment in user-facing terms. See
[Retiring a schema version](docs/design/storage.md#retiring-a-schema-version)
for the full checklist.

### Data classification
Every field the app persists is classified by what kind of data it is, whose
data it is, and whether it may leave the device. The catalogue lives in
[`packages/compendium_core/lib/src/privacy/`](packages/compendium_core/lib/src/privacy/)
and is documented in
[docs/dev/data-classification.md](docs/dev/data-classification.md).

**Any new column, settings key, or data-entry surface must be classified in the
same PR that introduces it.** This is enforced, not aspirational — CI fails on
an unclassified column or settings key. When you add one:

- Add an entry to `fieldClassifications` (database columns, keyed
  `table.column` with the SQL names) or `settingsClassifications` (settings
  keys declared as an exact constant, `const String somethingKey = ...` — any
  name ending in `Key`, with or without the app's `k` prefix).
  A settings key built at runtime from a prefix (`editor_draft:<id>`) is
  declared as `const String somethingKeyPrefix = ...` instead, and classified
  in `settingsPrefixClassifications` — the ratchet matches both declaration
  shapes.
- Say **why** in the entry's `note`. A reviewer should never have to guess why a
  personal-data field is `shareable`, so a test
  (`data_classification_note_test.dart`) fails without a note on every entry
  that is not `shareable`, every `shareable` entry whose subject is not `none`,
  and every third-party entry, in the three `compendium_core` registries. The
  app-user preference settings, which share one note-free classification, are
  the only exemption (`preferenceSettingKeys`).
- Regenerate the catalogue:
  `fvm dart run packages/compendium_core/tool/generate_data_classification_doc.dart`
- If you added a whole new table — including a raw or virtual one drift does not
  type — declare it in `untypedTables` in the coverage test, or its columns
  escape classification silently.

Categories use the [W3C Data Privacy Vocabulary](https://w3c-cg.github.io/dpv/2.3/dpv/)
v2.3, pinned. It is freely readable, so you can check your own classification
against the source.

### Raw SQL reads from the settings table

Every raw `SELECT … FROM settings WHERE key` read must include
`AND deleted_at IS NULL`. This is enforced by
`tools/ci/check_settings_marker_reads.py` and its test
`test_check_settings_marker_reads.py`, wired into `_checks.yml`.

The invariant is load-bearing: `repositories.dart` performs a deliberate hard
`DELETE` to clear the rebuild marker and justifies that design choice in a
comment by asserting that every raw read already filters deleted rows. A future
unfiltered read would silently falsify that justification too — the dependency
exists only in a comment, and the reads it depends on are spread across the
file.

The ratchet handles Dart adjacent-string concatenation, so a read split across
two lines is also checked. The hard `DELETE` (which has no `deleted_at IS NULL`
and is intentionally correct) never matches, because the pattern requires
`SELECT`; the script records it by name in `_NOTED_EXCEPTIONS`.

### Caught errors must reach the diagnostic log (or say why not)

Every `catch (...)`, `on Type { ... }`, `.catchError(...)`, `.onError(...)`,
`.handleError(...)`, `onError:` callback, and `runZonedGuarded` handler in
`app/lib` must either call `logCaughtError`/`logCaughtErrorTypeOnly`
(`app/lib/src/diagnostics/error_log.dart`) or carry a
`// diagnostics: silent — <reason>` comment. This is enforced by
`tools/ci/check_caught_error_logged.py` and its test
`test_check_caught_error_logged.py`, wired into `_checks.yml`.

The invariant exists because the on-device diagnostic log used to have exactly
four writers — three global handlers plus one manual call site — so any error a
screen caught and turned into a snackbar or inline error state was invisible to
it (issue #963). A beta user reporting a failed import found nothing to export,
because the failure was never logged in the first place, not because export was
broken.

Use `logCaughtErrorTypeOnly` instead of `logCaughtError` at a site that already
treats its caught error as unsafe to surface verbatim (look for existing
comments mentioning CWE-209 or "never surface the raw error") — it records only
the error's runtime type, never its message, so a raw network/parse failure or
unredacted pasted content can't reach an export labelled "scrubbed" through a
second, unreviewed path. Most sites should use `logCaughtError`; treat
type-only logging as the exception, not the default.

A catch that wraps a low-level error into a different typed exception and
rethrows is not swallowing anything — annotate it `diagnostics: silent —
converts to <Type> and rethrows; logged at the UI boundary that ultimately
catches it` rather than logging twice for the same user-visible failure.

Like the settings-marker ratchet above, this walks balanced parens/braces over
a masked copy of the source rather than matching on lines, so a multi-line
catch body or a stray brace inside a string can't mis-count. Its `catch`/
`on Type { }` detection is exact, and `.catchError`/`.onError`/`.handleError`
are checked over their whole argument list. Its `onError:` detection walks to
the first unnested comma or closing bracket, and a `runZonedGuarded` handler is
found by splitting the argument list at unnested commas (a marker in the zone's
body, or in a block statement before the call, does not count for the
handler; only the handler and the comment lines directly above or trailing the
call do); both are correct for every shape in this
codebase today but are a narrower guarantee — see the script's own docstring
before assuming it can't be fooled by an unusual call shape. Each
`catch`/`on` clause is checked on its own: a log call in the `try` body, or the
marker of an earlier clause, does not cover a later one.

### Architecture decisions
Non-trivial, hard-to-reverse choices are recorded as ADRs in
[docs/adr/](docs/adr/) using [the template](docs/adr/template.md). Propose one
by opening a PR adding a `Proposed` ADR.

### Dance-domain conventions
- Stored data is always **canonical** (role IDs, canonical move names);
  user-facing terms go through the [dialect system](docs/design/dialect.md).
- The figure taxonomy is versioned data — changes to it follow the process in
  [docs/design/figure-taxonomy.md](docs/design/figure-taxonomy.md). A change
  made while `contraTaxonomyVersion` is unreleased joins that version rather
  than bumping it (see
  [Versioned formats](#versioned-formats-bank-changes-in-the-unreleased-vnext)).

### User documentation
The guides under [docs/user/](docs/user/) are the source of truth **and** ship
inside the app **and** are published as the hosted
[user guide](https://callerscompendium.com/guide/), so they are
code as much as prose. Two rules:

- Follow the [user-docs style guide](docs/user/style-guide.md) — voice,
  terminology, accessibility, and the hub's structure.
- After editing any guide or guide image, run
  `python3 tools/ci/sync_user_docs.py --write` and commit the regenerated
  `app/assets/docs/`. A CI check fails if they drift.

The hosted pages are **generated at publish time** by
`tools/site/render_user_docs.py` and never committed, so there is nothing to
regenerate for them — but a broken cross-link, an `#anchor` with no matching
heading, two headings that collide on one anchor, a link to a repo file that
isn't in the tree, or an image with no alt text (or whose file is missing) all
fail CI. Check your links and images locally with:

```sh
python3 tools/site/render_user_docs.py --check
```

Write only what the app actually does today. If a guide and the app disagree, one
of them is a bug — say which in your PR.

### Changelog

`app/CHANGELOG.md` records what changed from the user's seat, not from the
developer's. It and the CHANGELOGs of the three versioned packages —
`packages/compendium_core/CHANGELOG.md`, `packages/compendium_rubric/CHANGELOG.md`
and `server/CHANGELOG.md` — are release-managed historical records: normal PRs
must not edit any of them. Instead, add one
uniquely named JSON fragment under [`changelog.d/`](changelog.d/), then run:

```sh
python3 tools/release/compile_changelog_fragments.py --check
```

Use the fragment's `app` entry for user-facing prose in second person —
"You can now…", "X no longer…" — in `added`, `changed`, `fixed`, `removed`, or
`data_migrations`. Use `core`, `rubric` and `server` for the version records of
`compendium_core`, `compendium_rubric` and the Athenaeum server.
A fragment must declare `user_visible`; a package change visible to app users
needs both its package entry and an `app` entry, while an internal
package-only change uses `false` and may have only package entries. See
[`changelog.d/README.md`](changelog.d/README.md) for the exact schema and
filename rules.

Only release preparation invokes the compiler to update the committed historical
changelogs and delete consumed fragments. The empty `[Unreleased]` sections are
compatibility anchors, not contributor work queues.

**What does not qualify for an app fragment:**

- Pure refactors or internal restructuring the user cannot observe
- Docs, design docs, CI, tooling, or release infrastructure changes
- Tests, fixtures, or CI ratchets
- Performance improvements the user cannot notice without a benchmark

When in doubt, ask: *"Would a user notice if I shipped this without telling
them?"* If the honest answer is no, no entry is needed.

**A failure mode to watch for:** if a question about the changelog arrives
pre-framed — *"should this entry go in section A or B?"*, *"which of these
lands first?"* — answer the narrower question **and** state the rule it rests
on. If the rule cannot be stated, that is the signal to derive it rather than
answer the narrower question. A convention measured only against recent output
will look like whatever you have been doing; widening the sample can reverse
the answer.

### Localization (i18n)
User-visible strings are internationalized with `flutter_localizations` +
`gen-l10n`, with **English as the source locale**. Add or change strings in
`app/lib/l10n/app_en.arb` (not inline in widgets), then use them via
`AppLocalizations.of(context)`. Translating the app needs **no handwritten
Dart**: copy `app_en.arb` to `app_<locale>.arb`, translate the values with
`arb_translate.py extract`/`apply` so per-key English-source markers are
recorded, then
regenerate the committed localizations (a one-line `gen-l10n` step) and, for
iOS, add the locale to the Runner's `Info.plist`. See
[docs/dev/localization.md](docs/dev/localization.md) for the key-naming
convention, how to add a string, and the full translation steps.

## Getting started

The app is a Flutter [pub workspace](pubspec.yaml): the `app/` Flutter app, a
pure-Dart domain core in `packages/compendium_core/` (which must not import
Flutter — ADR-001, enforced in CI), the pure-Dart Rubric choreography compiler
in [`packages/compendium_rubric/`](packages/compendium_rubric/README.md)
([ADR-008](docs/adr/008-rubric-choreography-assistance.md)), and the pure-Dart Athenaeum server for
Device Sync in [`server/`](server/README.md). Flutter is pinned to the version in
[`.fvmrc`](.fvmrc), which is the **single source of truth** for the Flutter
version: [FVM](https://fvm.app/) reads it to keep everyone on that exact SDK
locally, and CI derives its Flutter version from the very same file (via
`subosito/flutter-action`'s `flutter-version-file`). Bumping `.fvmrc` therefore
updates local development *and* every CI job together — there is no second
version to keep in sync. Install FVM, then from the repo root:

```sh
fvm install                     # fetch the pinned Flutter version (.fvmrc)
fvm flutter pub get             # resolve the whole workspace
```

All commands below use `fvm flutter` / `fvm dart` so they run against the pinned
SDK. (If you'd rather not prefix every command, `fvm use` sets up a `.fvm/`
symlink you can point your editor/PATH at — see the FVM docs.)

## Making a change

1. Branch from `main` (`kebab-case-description`).
2. Make your change. Domain logic (taxonomy, dialect, storage, imports) belongs
   in `packages/compendium_core/` and must stay Flutter-free; the UI lives in
   `app/`.
3. Run the gates locally, from the repo root:

   ```sh
   python3 tools/preflight.py          # the gates CI runs for what you changed, one line each
   python3 tools/preflight.py --all    # every gate, whatever changed
   python3 tools/preflight.py --fast   # Python gates only, no Dart/Flutter
   python3 tools/preflight.py --list   # what it runs, what it leaves out, and why
   ```

   `preflight.py` holds the gates of [`.github/workflows/_checks.yml`](.github/workflows/_checks.yml),
   which remains the authoritative list of what gates a PR. It exists because
   several gates have no obvious local equivalent — the one that most often bites
   is the figure-fixture ratchet: `dart test` does not run it over the real
   suites, so an invalidated fixture passes locally and fails only in CI, where
   it looks like flakiness rather than a missing local step. `preflight.py` runs
   it for every change that is not Markdown-only.

   A default run is scoped to your change. It compares your working tree with
   the point where your branch left `origin/main` and runs the Python ratchets
   plus the Dart and Flutter steps those paths route to, using the same table
   CI uses for your pull request: a change under `app/` runs the app suite and
   not `compendium_core`'s. A suite then runs the test files that import what
   you changed, and the ones that read the source tree, rather than all of
   them; anything other than Dart source among the changes that select it (a
   pubspec, an ARB file, an asset, Markdown inside the package) runs it whole.
   Which suites run is narrower than CI in one case: a change to
   `compendium_core` runs its own tests and leaves the app, server and rubric
   suites, which depend on it, to the pull request's CI, and a change to
   `compendium_rubric` leaves the app suite to it the same way. A step left out
   prints `omit` with the reason, a suite run in part says how many of its test
   files ran, and `--all` runs everything. The details are in
   [docs/dev/agents/verification.md](docs/dev/agents/verification.md#what-a-default-run-selects).

   It reports `skip` (with the reason) for any step whose toolchain is missing —
   a step that silently no-ops would be worse than one that fails — so on a
   checkout without FVM you still get the Python ratchets. The Dart and Flutter
   steps use the pinned SDK through FVM; to run them by hand:

   ```sh
   fvm dart format .                                   # format (CI fails on diffs)
   fvm flutter analyze --fatal-infos                   # lint (CI treats infos as errors)
   (cd packages/compendium_core && TZ=Pacific/Honolulu fvm dart test) # core unit tests
   (cd app && TZ=Pacific/Honolulu fvm flutter test)    # app / widget tests
   (cd server && fvm dart analyze . && TZ=Pacific/Honolulu fvm dart test) # Athenaeum server
   (cd packages/compendium_rubric && fvm dart test)    # Rubric choreography compiler
   ```

   CI and preflight run the core, app and server tests in a zone behind UTC
   (`APP_TEST_TZ` in `tools/ci/run_app_tests_with_coverage.py` says why), so
   the commands above set the same `TZ`. Without it, a test of a local date
   passes on a UTC+0 machine whether or not the code uses the UTC date. On
   Windows, Dart ignores `TZ` and takes the system's zone, so preflight there
   runs in the machine's own zone. Elsewhere, each suite's
   `test/test_zone_test.dart` checks the zone took effect wherever `TZ` names
   it; on Windows it is skipped.

   The native Swift tests (`app/ios/RunnerTests`, `app/macos/RunnerTests`)
   need a macOS host with Xcode and are not part of `preflight.py`. CI's
   `Build (ios)` and `Build (macos)` jobs run both suites when
   `tools/ci/classify_changes.py` sets `apple_native_changed`: the diff it
   classifies changes a path under `app/ios/` or `app/macos/`, or `.fvmrc`,
   **and** is not Markdown-only (it has at least one path that is not `.md`,
   or one of the few Markdown files the classifier treats as code). An
   all-Markdown change under `app/ios/` does not run them. For a PR update
   after a green Merge gate, only the commits pushed since are classified,
   unless they change no file (a merge of a base the branch already holds):
   then the whole PR is.
   They also run on every push to `main`, except a push whose files are all
   Markdown, which `ci.yml`'s `paths-ignore: ['**.md']` filters out. To run
   them locally:

   ```sh
   (cd app && fvm flutter build macos --config-only --debug)
   xcodebuild test -workspace app/macos/Runner.xcworkspace -scheme Runner \
     -destination 'platform=macOS'
   (cd app && fvm flutter build ios --config-only --debug --simulator)
   xcodebuild test -workspace app/ios/Runner.xcworkspace -scheme Runner \
     -destination 'platform=iOS Simulator,name=<an installed iPhone>' \
     CODE_SIGNING_ALLOWED=NO
   ```

   The Kotlin JVM unit tests for the Android share intake
   (`app/android/app/src/test/`) are not run by preflight or `flutter test`:
   they need the Android SDK and run in CI's Android build leg, after the
   build. To run them by hand, build once (which writes the Gradle wrapper),
   then:

   ```sh
   (cd app && fvm flutter build apk --debug)
   (cd app/android && ./gradlew :app:testDebugUnitTest)
   ```

4. Open a PR; it must pass CI (build, tests, lint, formatting) before review.
   Before merging, run the merge-readiness gates:

   ```sh
   python3 tools/ci/check_pr_review_gates.py all <PR> --closes <ISSUE>...
   ```

   which checks review freshness against the reviewer's own latest review
   (Claude by default, the review the `review: claude` label requests, read from
   its latest entry with a `## Review verdict:` line; add
   `--reviewer copilot` if you requested Copilot instead), unresolved threads (with `totalCount`, so a truncated page is visible),
   for a Claude review that its latest `## Review verdict:` is `APPROVE` (a
   `BLOCK` or `APPROVE-WITH-NITS` fails),
   checks on the current head, and that the PR closes exactly the issues you
   named — a branch name or a sentence containing a closing verb can create a
   link on its own. See
   [docs/dev/agents/merging.md](docs/dev/agents/merging.md).

## Running & viewing locally

Run the app with hot reload against a connected device, emulator, or your
desktop. `fvm flutter devices` lists what's available; `-d <id>` picks one.

```sh
cd app
fvm flutter run                 # default device (prompts if several)
fvm flutter run -d macos        # macOS desktop
fvm flutter run -d windows      # Windows desktop
fvm flutter run -d linux        # Linux desktop
fvm flutter run -d <android-id> # Android device/emulator (see `flutter devices`)
fvm flutter run -d <ios-id>     # iOS simulator/device (macOS host only)
```

Desktop targets have host prerequisites: **Linux** needs
`ninja-build` + `libgtk-3-dev` (and `clang`/`cmake`/`pkg-config`); **Windows**
needs Visual Studio with the "Desktop development with C++" workload; **macOS**
and **iOS** need Xcode; **Android** needs the Android SDK/NDK. Run
`fvm flutter doctor` to see what's missing for the platforms you want to build.

### Emulators & simulators

No physical phone required — you can test the mobile targets on emulated
devices. `fvm flutter emulators` lists the ones already configured.

**Android emulator** (any host with the Android SDK):

```sh
fvm flutter emulators                        # list configured emulators
fvm flutter emulators --launch <emulator-id> # boot one (or start it from Android Studio)
cd app && fvm flutter run                    # runs on the booted emulator
```

Create an emulator first with `fvm flutter emulators --create` (or via Android
Studio's Device Manager) if the list is empty.

**iOS simulator** (macOS host with Xcode only — Apple does not permit the iOS
simulator on Linux or Windows):

```sh
open -a Simulator                    # boot the iOS Simulator
cd app
fvm flutter devices                  # find the booted simulator's id/name
fvm flutter run -d "<simulator>"     # target it by name (or paste its device id)
```

`-d` matches a device **id or name**, not a platform — there is no `-d ios`
shortcut, so pick a booted simulator from `fvm flutter devices` and pass its
name (whatever your installed Xcode/SDK offers, e.g. an iPhone model) or its
UDID. If `fvm flutter run` finds only one mobile target it will use it
automatically.

Once a simulator/emulator is booted it shows up in `fvm flutter devices`, so you
can also select it with `-d <id>` when several targets are attached. Hot reload
(`r`) and hot restart (`R`) work the same as on physical devices and desktop.

To build release artifacts locally (the same set CI produces across Linux,
macOS, Windows, Android, and iOS):

```sh
cd app
fvm flutter build linux --release
fvm flutter build macos --release
fvm flutter build windows --release
fvm flutter build apk --release          # or: appbundle
fvm flutter build ios --release --no-codesign
```

## Reporting bugs / requesting features

Use the [issue forms](https://github.com/ibanner56/CallersCompendium/issues/new/choose).
For dance-notation questions, include the dance's source (book, site, or ID) so
we can look at the original. Report security problems privately, as described
in [SECURITY.md](SECURITY.md).

## Feedback and testing

Caller's Compendium is out of beta, and feedback from callers, on a stable
release or a beta, is one of the most valuable ways to help — no code required.
Everything here is **voluntary and goes through GitHub**; the app itself is
local-first and has **no telemetry**, so nothing is ever collected
automatically. You decide what to share.

- **Filing something?** The
  [new-issue chooser](https://github.com/ibanner56/CallersCompendium/issues/new/choose)
  carries **Bug report**, **Feature request**, **General feedback** (including
  how a session with the app went), and **Join the beta** signup forms. For
  open-ended ideas, start a
  [Discussion](https://github.com/ibanner56/CallersCompendium/discussions).
- **Want to try new versions early?** Each new minor version has a beta before
  its stable release. The [Beta guide](docs/beta/beta-guide.md) explains how to
  join, and the [test charter](docs/beta/test-charter.md) suggests concrete
  things to try, centered on calling a real dance from **Perform mode**.
- **Curious what happens next?** Maintainers sort every report using the
  [triage rubric](docs/beta/triage-rubric.md), which maps to the label taxonomy in
  [`.github/labels.yml`](.github/labels.yml) so you can follow an issue from
  `status: triage` to `status: fixed-pending-release`.
- **Protecting your data.** Export a backup from **Settings → General** before
  trying a new version. Backup and restore are built in, so you can always return
  to a known-good copy of your collection.
