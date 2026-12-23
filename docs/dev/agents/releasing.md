# Cutting a release: the hazards

Load this chapter when cutting a release. The step-by-step lives in
[../releasing.md](../releasing.md); these are the failure modes that
step-by-step does not prevent on its own.

An agent session that cuts a release works from
[release-run.md](release-run.md), which the `/cut-release` skill loads; the
maintainer moves it past each irreversible step with
[release-gates.md](release-gates.md), which `/release-gate` loads. Both skills
read those files from `main`, so a pull request that changes how a release is
cut, tagged, published or forward-ported updates them in the same change.

- **Compiling fragments is the release's highest-risk moment.** Contributors add
  independent JSON records under `changelog.d/`; release preparation validates,
  compiles, and then consumes them. Give the compiler an explicit app
  version, date, and, for each package with pending entries (`core`, `rubric`,
  `server`), the maintainer-chosen package version.
  Review the generated diff before merging the release PR.
- **A passing compiler is not evidence the notes are true.** It proves input and
  structure, not prose accuracy. Render the notes, read them, and confirm they
  describe this release — then read the rendered draft on the release page before
  publishing.
- **A package CHANGELOG is not a second source of published release notes.**
  `tools/release/gen_release_notes.py` reads `app/CHANGELOG.md` only. A
  user-visible outcome of a `packages/compendium_core`,
  `packages/compendium_rubric` or `server` change must therefore be recorded in
  both audience objects of the same fragment: the package entry is the package
  version record, and the app entry is what users receive. The release-prep
  session cannot reliably reconstruct that context, so catch the missing app
  entry in the behavioral-change PR.
- **Release-preparation identity is part of the process.** Use
  `docs(release): prepare vX.Y.Z` for stable releases and
  `docs(release): prepare vX.Y.Z-beta` for beta releases in both the
  preparation commit subject and pull request title, with X.Y.Z equal to
  `app/pubspec.yaml`'s version (`docs(release): prepare v0.10.0-beta` for the
  `v0.10.0-beta` tag). When a PR into `main` or a `release/X.Y` line changes
  the pubspec version, CI checks the PR title only
  (`tools/ci/check_release_pr_title.py`), though a one-commit PR's squash takes
  its commit's subject; a stable promotion of an existing beta changes no
  version and is not checked. That
  check is not a required status and does not stop a merge: do not auto-merge a
  release-preparation PR, and fix a wrong title as
  [releasing.md](../releasing.md) step 3 says. Do not substitute
  `chore(release)` unless a maintainer explicitly overrides the convention,
  including when the preparation changes version literals, issue-template
  metadata, or generated changelogs.
- **Re-derive the schema, taxonomy and dance link versions from source at tag
  time.** They move while a release is being prepared, so a number quoted in a
  status report an hour old may already be wrong. The Data/Migrations section is where users
  learn what is about to happen to their data; a stale range misinforms them.
- **Derive the next tag from the existing tags.** Do not assume the increment.
- **Issue forms cannot read a release tag dynamically.** Their build-version
  defaults and fallback hints are static YAML. Every app version bump must
  update every explicit SemVer literal in `.github/ISSUE_TEMPLATE/*.yml` and
  `*.yaml` to the bare app `X.Y.Z`; `tools/ci/check_app_version.py` catches a
  mismatch. A tag-prefixed or beta-suffixed literal is also wrong: the reporter
  needs the installed app build version, not a release tag.
- **A release whose registry adds anything shareable, or that changes a synced
  field's JSON type, needs the server first.** The server validates settings
  keys, record fields and their types (`SyncWireType`), and record kinds through
  the code it is built from, so a client that publishes a new shareable key,
  key prefix, field, type or record kind to an older server gets `422`, gated
  by a sync capability or not, and a refused upload stops that device sharing
  anything until the server is updated (sync-spec §6.15, "Server"; §7.2). The
  [release checklist](../release-checklist.md) already orders `deploy_server`
  before any client; check that it succeeded on **that tag's** run, not only
  that it ran. A self-hoster's server is not deployed by the workflow.
- **Publish only after the provenance gate is green**, and confirm afterwards
  that the channel manifest *and* its detached signature are both live and that
  the signature verifies. A manifest without its signature makes the in-app
  updater fail closed and stop offering updates silently.
- **Rotating the manifest signing key** is staged through the pinned key set
  (`kUpdateManifestPublicKeys`: current + next). Never switch
  `UPDATE_SIGNING_KEY` to a key that is not already pinned in a widely
  installed release; the procedure is
  [releasing.md → Key rotation](../releasing.md#key-rotation).
- **Rotating the published-collection signing key** works the same way through
  `kPublishedCollectionPublicKeys`, but the signer is Compendium Analect's
  `ANALECT_SIGNING_KEY_B64`; the procedure is
  [releasing.md → Published-collection key rotation](../releasing.md#published-collection-key-rotation).
- **Release identity is deliberately narrow.** Record beta status and `X.Y.Z`;
  only `vX.Y.Z-beta` and `vX.Y.Z` are valid. A beta establishes the shared
  section, and stable refreshes both signed update channels (stable only, while
  a newer beta is published) while beta refreshes beta only; no release lowers
  a channel.
- **Releases move on lines.** A minor's first beta is tagged on `main`; its
  stable, any re-soak beta and its patches are tagged on `release/X.Y`, and
  `meta` refuses a tag on the wrong line or one missing an older line's fix
  ([releasing.md → Release lines](../releasing.md#release-lines)). A release
  tagged on a line owes `main` a changelog forward-port, and a pipeline fix on
  `main` reaches a line only by cherry-pick. A line's
  `claude-code-review.yml` must match `main`'s, or its PRs go unreviewed while
  the check passes.
- **Release codenames live on annotated tags.** Carry the prior codename
  forward or choose a new one by adding one `Release codename: <name>` line to
  the tag message. The workflow uses it as the GitHub Release title and fails a
  tag from v0.4.0 on that lacks the line; only older legacy tags fall back to
  the tag.
- **Guard concurrency mechanically, not by agreement.** Two agents able to tag
  is a real hazard, but deference between them fails silently the moment one
  stops existing. Compare the candidate commit against the newest tag on its line,
  check for an in-progress release run, and let the remote reject a duplicate
  tag. Those hold with no cooperating party at all.
- **A conversational session cannot hold a multi-hour watch.** It ends when the
  conversation does. Work that must outlive it belongs in a scheduled workflow
  whose prompt is self-contained, because each run starts with no memory of the
  one before. When two agents could act, authority belongs to the **durable**
  one — not to whichever engaged first.

For guard tests and CI ratchets added along the way, see
[verification.md](verification.md): a gate that has never been shown to go red is
indistinguishable from one that does nothing.
