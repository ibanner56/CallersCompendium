---
applyTo:
  - "packages/compendium_core/lib/src/privacy/**"
  - "packages/compendium_core/test/privacy/**"
  - "packages/compendium_core/lib/src/storage/**"
  - "app/lib/src/data/**"
  - "app/test/data/**"
  - "docs/dev/data-classification.md"
---

# Privacy registry: classifying a persisted field

These rules load for sessions touching the privacy registry, the database
schema, the settings layer, or their ratchets. The universal statement of the
rule is in [`AGENTS.md`](../../AGENTS.md); this is the detail.

## The registry is the boundary

`packages/compendium_core/lib/src/privacy/field_registry.dart` is the source of
truth for whether a field may be transmitted. The field catalogue in
`docs/dev/data-classification.md` is **generated** from it by
`packages/compendium_core/tool/generate_data_classification_doc.dart` — never
hand-edit that block, and read the registry rather than the rendering.

Code that decides whether a field may leave the device reads `EgressClass` from
the registry rather than carrying its own allow-list, so there is exactly one
place to change and no second list to drift.

The generated sync allow-list records (for release prep; nothing reads it at
runtime) which settings keys are shareable. After changing that, rerun
`tool/generate_sync_allow_list.dart`, or `wire_mapping_test.dart` fails.

## What must be classified, and when

Any new database column, settings key, or data-entry surface must be classified
**in the same PR that introduces it**. Ratchets across
`packages/compendium_core/test/privacy/` and `app/test/data/` enforce this,
covering:

- database columns,
- settings keys declared as `const String …Key = '…';` — any identifier
  ending in `Key`, `k`-prefixed or not, under `app/lib/src` or any
  `packages/*/lib/src`, at top level or as a `static` member, `const` or
  `final`, typed or untyped (a non-settings constant of that shape is excluded
  by name in the ratchet, never by narrowing the pattern),
- settings keys built at runtime from a declared `…KeyPrefix` constant, and
- the key argument of every `settings.get` / `set` / `remove` / `contains`
  (and the restore and prefix variants) and of every `persistSetting(...)`
  anywhere under `app/lib` or `packages/*/lib`, `app/lib/main.dart` included:
  it must be one of those declarations, an alias of one, a literal built from
  a declared prefix, or a computed key named in the ratchet's
  `computedKeyArguments`. Only receivers named `settings` / `_settings` are
  read, and the ratchet fails on a `SettingsRepository` variable named
  otherwise. A key passed through another helper's parameter
  (`_loadSetting(key: ...)`, the calendar tiles' `_write(key, ...)`,
  `_defaultText(repos, key)`) is not followed to its callers.

The failure mode is a red CI run rather than a silent leak. This exists because
the boundary used to be prose and prose did not hold — see
[incidents.md](../../docs/dev/agents/incidents.md#the-privacy-boundary-that-was-prose).

## Choosing the three axes

- **Category** — a W3C DPV v2.3 term. Freely readable, so check your own work
  against the source rather than guessing at a near-match.
- **Subject** — `none` / `appUser` / `thirdParty`. No published taxonomy supplies
  this axis, and it is the one most often got wrong: venue contacts and
  choreographers never touch this app and cannot consent to a transfer they do
  not know about, so their data is `thirdParty` even though the app user typed it.
- **Egress** — `shareable` / `deviceLocal` / `deviceScoped` / `derived`.
  `deviceLocal` is withheld because of what the value *contains*, and may still
  move by a direct device-to-device transfer. `deviceScoped` is withheld because
  of what the value *means* on another device, and must not travel by any route.
  Conflating the two is how a device-scoped value ends up in a backup.

A field that should reach the owner's own devices and backups but not share
files stays `shareable`: `deviceLocal` data may be in backups but never syncs.
Strip it in the share bundle builders
(`app/lib/src/export/share_sanitization.dart`), not in the archive codec, whose
share mode the import-side re-encodes also use, and say so in the note
(`programs.pay_minor_units`, `dances.rating`). Set `notInShareFiles: true` on
its entry and add a `_ShareFileProbe` for it in
`app/test/privacy/share_bundle_egress_test.dart`: that test checks only flagged
fields, and fails on a flagged field without a probe (decision sheet question
70). A share import must drop it too: core's
`share_import_ingress_test.dart` fails until you add it there.

Record **why** in the entry's `note`, and say who decided it if it was
contested. `data_classification_note_test.dart` requires a non-empty note on
every entry that is not `shareable`, every `shareable` entry whose subject is not
`none`, and every third-party entry, with no exemption for the last, in the three
`compendium_core` registries (the server's own registry is not covered). The one
exemption is the shared note-free `_preference` classification
(`preferenceSettingKeys`, derived with `identical`, so an equal inline entry is
exempt too); give a setting a note rather than widening it.

## Do not narrow a ratchet to silence a false positive

The settings ratchet flagged `kPublishedCollectionPublicKey`, which was the
Ed25519 root of trust for the published-collection feed rather than a
preference. It was excluded **by name, with a reason**, so the next
non-settings `…Key` constant still failed loudly. A cleverer detection pattern
would have dropped both silently. (That key is now the list
`kPublishedCollectionPublicKeys` (#2161), which the pattern does not match;
the same rule applies to the next false positive.)

## Before pushing

```sh
python3 tools/preflight.py --all
```

runs the privacy ratchets of both suites. A default run leaves the app suite,
and so the ratchets in `app/test/`, to the pull request's CI when only
`compendium_core` changed. If you changed the registry, regenerate the document
in the same PR:

```sh
fvm dart run packages/compendium_core/tool/generate_data_classification_doc.dart
```
