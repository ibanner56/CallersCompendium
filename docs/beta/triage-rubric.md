# Feedback Triage Rubric

This document is for maintainers and anyone curious about what happens to a report
after it is filed. It describes how incoming feedback, on stable releases and
betas alike, is sorted, labeled, and tracked so nothing gets lost and reporters
can see where their reports stand.

Every label named here comes from the project's single source of truth,
[`.github/labels.yml`](../../.github/labels.yml) — the triage taxonomy, plus the
`review: claude` label (which asks Claude to review a PR, or to propose an issue's
triage) and the four `claude: *` review-status labels (set by
`claude-review-status.yml`, never by hand), none of which is a triage label. Use labels
by their **exact names** (for example `severity: critical`, not "critical"); do not
invent ad-hoc labels in the GitHub UI.

> **How this connects to callers:** the
> [beta guide](./beta-guide.md#how-to-give-feedback) says which form to use; this rubric is the other side of that — how a maintainer turns
> a report into a labeled, tracked issue and moves it to resolution.

## The triage flow at a glance

1. A report arrives as a GitHub issue (usually via a
   [feedback form](./beta-guide.md#how-to-give-feedback)) and starts at
   `status: triage`.
2. A maintainer reads it and applies **one label from each dimension** that
   applies: a **type**, a **severity**, one or more **area** labels, a **platform**
   label if you know which systems it affects, and the `beta` marker when it came from a beta tester.
3. If the report cannot be acted on yet, it moves to `status: needs-info` and the
   maintainer asks the reporter a specific question.
4. Once understood and reproduced, it advances through the **status lifecycle**
   below, gaining a **priority** when it is scheduled.

The goal is that at any moment, an issue's labels answer four questions: *what kind
of thing is this, how bad is it, what part of the app and platform does it touch,
and where is it in its life?*

## Severity: how bad is the impact?

Severity is about **impact on a caller**, not effort to fix. Apply exactly one,
mapping to the severity labels in `labels.yml`:

| Label | Use it when… |
|---|---|
| `severity: critical` | Data loss, a crash, or something that stops you calling at a gig. Anything that loses a caller's collection or breaks **Perform mode** live is critical. Handle these first. |
| `severity: major` | A significant broken workflow with no easy workaround — an import that mangles dances, a program you cannot save — but you can still use the rest of the app. |
| `severity: minor` | Limited impact with a reasonable workaround. Annoying, not blocking. |
| `severity: trivial` | Cosmetic or very low impact — a typo, slight misalignment, an off-by-a-hair color. |

When in doubt between two levels, ask: *would this ruin someone's night at a
dance?* If yes, lean higher.

## Type: what kind of report is this?

Apply one **type** label so reports route to the right mindset:

- `type: bug` — a defect; something is not working as intended.
- `type: enhancement` — a new feature or an improvement to existing behavior.
- `type: feedback` — general impressions from callers and testers (usually from the
  **General feedback** form).
- `type: experimental` — experimental behavior under evaluation, which may change
  or be removed.
- `type: usability` — a confusing, awkward, or inefficient experience, even if
  nothing is technically "broken."
- `type: import` — anything about importing dances or notation from external
  sources.
- `type: docs` — documentation, help text, or in-app guidance.
- `type: question` — a question or request for clarification.
- `type: chore` — upkeep a caller would not notice: tests, refactors, dependency
  upgrades.

## Area: which part of the app?

Apply one or more **area** labels so reports reach the right part of the codebase.
All but the last three mirror the parts of the app testers use:

- `area: collection` — the dance collection / library.
- `area: programs` — building and managing programs.
- `area: perform` — Perform / calling mode.
- `area: dance_entry` — the dance editor and figure entry.
- `area: dialect` — figure notation and dialects.
- `area: taxonomy` — figure definitions, parameters, parameter options, and new
  figure support.
- `area: import` — the import pipeline and parsers.
- `area: search` — search and filtering.
- `area: settings` — settings and preferences (including backup/restore).
- `area: packaging` — packaging, installers, and distribution.
- `area: a11y` — accessibility.
- `area: docs` — documentation and help content.
- `area: sync` — Device Sync (pairing, merge, sync settings) and the Athenaeum
  sync server.
- `area: export` — exporting and sharing: PDF, CSV, JSON, and share files. Backups
  are `area: settings`.
- `area: l10n` — translations and locale-specific text.
- `area: core` — shared model, storage and logic in `compendium_core` that no other
  area covers.
- `area: tests` — automated tests and test harnesses. Repository checks are
  `area: ci`.
- `area: ci` — CI workflows, repository checks, and developer tooling.

Multiple areas are fine — a search-in-Perform-mode problem might get both
`area: perform` and `area: search`.

## Platform: which systems does it affect?

If a report only happens on one operating system, add the matching **platform**
label. Use `platform: all` once you know it affects every platform, for example
because the cause is in shared code. Leave the label off when you do not know, or
when the question does not apply:

- `platform: linux`
- `platform: macos`
- `platform: windows`
- `platform: android`
- `platform: ios` (iOS / iPadOS)
- `platform: all`

## Status: the lifecycle

Every issue carries exactly one **status** label showing where it is. This is the
backbone testers watch to see their report move:

1. `status: triage` — just arrived, awaiting initial triage. Every new issue starts
   here.
2. `status: needs-info` — waiting on more information from the reporter. Pair it
   with a specific question so the reporter knows what would unblock it.
3. `status: confirmed` — reproduced and accepted as valid.
4. `status: in-progress` — actively being worked on.
5. `status: fixed-pending-release` — fixed on `main`, waiting for a release to ship
   it. (This is common, since fixes queue up between releases.) When a
   merged pull request explicitly closes an issue, automation assigns this status and
   removes its prior non-terminal status.
6. `status: wont-fix` — valid, but a decision was made not to address it. Explain
   why in a comment before closing.

Off to the side of the happy path:

- `status: backlog` — accepted, but not currently scheduled.
- `status: blocked` — cannot proceed because of a dependency or a pending decision.
  Note what it is blocked on.
- `status: duplicate` — already tracked by another issue or pull request.

A typical bug travels `triage → confirmed → in-progress → fixed-pending-release`. A
report that needs clarification detours through `needs-info` and back. Not every
issue reaches every stage — a duplicate or a `wont-fix` exits early.

These labels are separate from GitHub's own issue status, the dropdown under an
issue's title. Maintainers and automation set the labels; whoever is working on
an issue keeps its GitHub status up to date. See
[Issue status](../../CONTRIBUTING.md#issue-status).

## Priority: when will it be scheduled?

Severity says *how bad*; **priority** says *how soon we plan to act*, weighing
severity against how many callers it affects and how close it is to a release. Add
one when an issue is scheduled:

- `priority: high` — schedule soon.
- `priority: medium` — normal queue.
- `priority: low` — nice to have when there is room.

Severity and priority are related but not identical: a `severity: trivial` typo on
the first-run screen might still be `priority: high` because everyone sees it, while
a `severity: major` edge case that hits almost no one could sit at `priority: low`.

## Cross-cutting markers

- `beta` — apply to anything from a beta tester, and to beta signups, so we can see
  the whole beta picture at a glance regardless of type or area.
- `stable` — retired on 22 December 2026, after `v1.0.0` shipped; don't apply it.
  It meant "delivered after the beta, maybe not before `v1.0.0`", and stays on
  closed issues as history. Use a priority label instead.
- `good first issue` — a well-scoped, low-context task suitable for a first-time
  contributor. Adding this to confirmed, small issues invites help.

## A worked example

A tester files a **Bug report**: on their iPad, **Perform mode** goes blank when
they move to the next dance of a program mid-gig.

A maintainer labels it:

- `type: bug` — it is a defect.
- `severity: critical` — it stopped them calling at a gig.
- `area: perform` — that is where it happens.
- `platform: ios` — only reported on iPadOS so far.
- `beta` — it came from a beta tester.
- `status: triage` → after reproducing on a simulator, `status: confirmed`, then
  `status: in-progress`, and `priority: high`.

When the fix merges, it becomes `status: fixed-pending-release` until a build
carrying it ships: the next minor's beta, or sooner if the maintainer
cherry-picks the fix onto a release that is already soaking or out — and the
tester, watching the issue, sees exactly that.

## Where to go next

- [Beta guide](./beta-guide.md) — the caller-facing side, including which form to
  file.
- [Test charter](./test-charter.md) — the sessions that generate this feedback.
- [`.github/labels.yml`](../../.github/labels.yml) — the authoritative label list.
