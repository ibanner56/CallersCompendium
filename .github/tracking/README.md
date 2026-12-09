# Repository-backed work tracking

Git is the source of truth for large implementation programmes.

The tooling that validated these files and projected them onto a GitHub Project
(`tools/tracking/`, the `device-sync-tracking.yml` workflow, and its
`_checks.yml` and preflight steps) was removed in #1475. Nothing in CI or
`tools/preflight.py` reads these files any more: the unit JSONs are unvalidated
historical records, and the GitHub Project is no longer synchronised from them.
The rules below describe how the records were kept; nothing enforces them now.

Device Sync is tracked under `adr-004/` (the Rubric compiler's historical
records are under `rubric/`):

- `project.json` defines the Project, phases, checkpoints, expected work units,
  and maintainer decisions that alter scheduling.
- `units/WN.json` defines one implementation work unit from
  `docs/design/sync-implementation.md`.

The normative behavior remains in `docs/design/sync-spec.md`. Tracking metadata
may summarize a unit and its completion conditions but must not override or
duplicate the protocol.

## Lifecycle

`completion.complete` is the only durable lifecycle state stored in a unit.
Everything else is derived:

| Project status | Source |
| --- | --- |
| Planned | At least one start dependency is incomplete |
| Ready | Start dependencies are complete and no owning PR is open |
| In progress | An owning draft PR is open |
| In review | An owning non-draft PR is open |
| Done | Completion and evidence are merged |

Ready means eligible, not authorized. A human must assign or launch the work.
`hold` is independent of lifecycle so a blocked unit does not lose its actual
stage.

`dependsOn` controls when work may start. `completionDependsOn` records a
dependency that permits early or parallel work but must finish before this unit
can be declared complete.

`project.json` defines which units gate each checkpoint. A unit's `checkpoints`
array mirrors that relation for card rendering. (The removed validator rejected
drift in either direction.)

## Pull request identity

An implementation PR owns exactly one work unit. A unit may have several PRs.

```text
Branch: adr-004-w10-short-purpose
Title:  [ADR-004/W10] Concise outcome
Body:   <!-- tracking-unit: ADR-004/W10 -->
```

Open the draft PR early, then add its number to the unit's `pullRequests` array.
Intermediate PRs leave `completion.complete` false. The last PR records evidence
and sets it true; merging that change is the human completion decision.

Administrative tracking changes use `<!-- tracking-admin -->` and do not claim
delivery of a work unit.

The Athenaeum topic merge is a separate owner-authorized path:

```text
Body:   <!-- tracking-topic-merge: athenaeum -->
Source: athenaeum
Target: main
```

The marker is valid only for an owner-authored pull request whose head and base
repositories are both `ibanner56/CallersCompendium`. It may update multiple
`adr-004/units/W*.json` files alongside implementation files, but it may not
change tracking control files such as workflows, instructions, `project.json`,
or other non-unit tracking files. It cannot be combined with `tracking-unit` or
`tracking-admin`. This path existed so the Athenaeum implementation could be
merged as one topic while CI ran the validator from the trusted base commit; CI
no longer runs that validator (#1475).

Do not create GitHub Issues for Device Sync implementation tracking. Historical
issue and PR numbers may remain as evidence of work completed before this system.

## Unit template

```json
{
  "schemaVersion": 1,
  "id": "ADR-004/W10",
  "title": "Exact implementation-plan title",
  "phase": 2,
  "sequence": 50,
  "summary": "One plain-language outcome.",
  "specReferences": [
    {
      "path": "docs/design/sync-implementation.md",
      "heading": "W10 · Exact implementation-plan title"
    }
  ],
  "dependsOn": ["ADR-004/W3"],
  "completionDependsOn": [],
  "checkpoints": ["C2"],
  "produces": ["Concrete artifact"],
  "pullRequests": [],
  "hold": null,
  "completion": {
    "complete": false,
    "conditions": ["Observable completion condition"],
    "summary": null,
    "evidence": []
  }
}
```
