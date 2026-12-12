# Pending changelog fragments

Normal pull requests record release notes by adding one JSON fragment here. Do
not edit `app/CHANGELOG.md`, `packages/compendium_core/CHANGELOG.md`,
`packages/compendium_rubric/CHANGELOG.md` or `server/CHANGELOG.md`; those are
release-managed historical records compiled from these fragments during
release preparation.

Name a fragment `<id>.json`, where `<id>` is a stable, unique, lowercase
identifier such as an issue number plus a short slug. Its `"id"` must exactly
match the filename stem. Keep fragments directly in `changelog.d/`: the only
other permitted entry is this `README.md`.

```json
{
  "id": "1165-json-export",
  "user_visible": true,
  "app": {
    "added": [
      "You can save, copy, share, or cancel a JSON export for a dance or program."
    ]
  },
  "core": {
    "added": [
      "Add JSON export serialization helpers."
    ]
  }
}
```

`app` entries are the published release notes: write user-facing prose in the
second person. The other audiences are the version records of the repository's
versioned packages, each with its own CHANGELOG and its own `pubspec.yaml`
version:

| Audience | Package | CHANGELOG |
| --- | --- | --- |
| `core` | `packages/compendium_core` | `packages/compendium_core/CHANGELOG.md` |
| `rubric` | `packages/compendium_rubric` | `packages/compendium_rubric/CHANGELOG.md` |
| `server` | `server` (the Athenaeum server) | `server/CHANGELOG.md` |

Each audience supports `added`, `changed`, `fixed`, and `removed`; `app` also
supports `data_migrations`. A package's version is bumped at release time if and
only if pending fragments carry entries for it, so a package change with no
entry is lost from its history and suppresses its bump.

Every fragment declares whether its change is user-visible. `user_visible:
true` requires an `app` entry. A user-visible outcome caused by a package change
needs both the `app` entry and the package's entry. A package-only internal
change uses `user_visible: false` and may have only package entries (one
fragment may carry several, such as `core` and `rubric` for a taxonomy change
both read). Do not create a fragment for an app-only change users cannot
observe.

Validate pending fragments with:

```sh
python3 tools/release/compile_changelog_fragments.py --check
```

Release preparation runs the compiler with a chosen app version and release
date, and a maintainer-chosen version for each package with pending entries
(`--core-version`, `--rubric-version`, `--server-version`). It prepares every
committed changelog output before writing them and deletes consumed fragments
only after validation succeeds. Git history and the
compiled changelogs retain released entries; fragments are deliberately not
archived.
