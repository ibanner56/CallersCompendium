# Release Checklist — Caller's Compendium

Use one copy of this per release tag, beta or stable (`vX.Y.Z-beta` or
`vX.Y.Z`). Check every box or explicitly mark N/A with a reason. "Gate" = must
pass before tagging.

> **First time submitting to the App Store or Google Play?** This checklist is per
> *tag/build*. The one-time **store-submission** work (accounts, TestFlight
> external beta, Play testing tracks, listings, privacy/data forms) is in
> [`store-submission/`](store-submission/README.md).

## 0. Pre-flight
- [ ] main is green: your target commit's CI passed — Format/analyze/test and the
 5-platform Build matrix (android/ios/linux/macos/windows). (The **Schema
 migration gate** is `pull_request`-only — `ci.yml` runs it with
 `if: github.event_name == 'pull_request'` — so it shows on the merged PR, not
 on the main commit itself.) A `release/X.Y` line gets no CI run on a push:
 `ci.yml` runs on pushes to `main` only. There, the evidence is the checks on the
 release's prep PR, and the tag's own run repeats the reusable checks before it
 builds anything.
- [ ] No open PR is intended for this release but still unmerged (or consciously cut).
- [ ] You are tagging the release's own line
 ([releasing.md → Release lines](releasing.md#release-lines)): `main` for a
 minor's first beta, `release/X.Y` for its stable, a re-soak beta or a patch.
 For those, the line's last commits are only cherry-picks of fixes that meet
 the promotion bar, and the release's prep PR merged into that branch.
- [ ] Every fix a lower-ranked stable shipped from another line is on this
 line, or named on a `Not carried:` line of the tag message (or of a release
 tag ranked between them) with the reason. `meta` refuses the tag otherwise.
- [ ] `release_lines.py check` passes on the local tag before you push it,
 and any commits it warns about are not fixes this release lacks
 ([What `meta` enforces](releasing.md#what-meta-enforces)); after the push, a
 refusal means replacing the tag
 ([The release-tag workflow](releasing.md#the-release-tag-workflow); a recovery's refusal means
 abandoning the version instead).
- [ ] A stable promoting a re-soak (`vX.Y.1` after `vX.Y.1-beta`): the draft's
 notes carry `X.Y.0`'s section too, under "Also in X.Y.1".
- [ ] Working tree clean; you are on the line at the exact commit you intend to tag.

## 1. Version & metadata (Gate)
- [ ] Inputs are decided and recorded: beta status and valid no-leading-zero
 `X.Y.Z`. The only tags are `vX.Y.Z-beta` and `vX.Y.Z`; the selected tag
 determines channel and prerelease status. A release with a schema or
 taxonomy change gets a full beta soak first
 ([releasing.md](releasing.md#release-cadence)), so it is a new `X.Y`'s beta.
 The tooling refuses a stable whose schema differs from the beta it promotes,
 and a stable cut anywhere but its line; it does not check the taxonomy.
- [ ] `app/pubspec.yaml` and `kAppVersion` are both exactly `X.Y.Z`, with no
 build metadata or prerelease suffix. The workflow rejects any other pubspec
 format or a tag whose core differs. (The repo-root `pubspec.yaml` is the
 workspace file and has **no** `version:`.)
- [ ] Every explicit build-version literal in `.github/ISSUE_TEMPLATE/*.yml` and
 `*.yaml` is the same bare `X.Y.Z` as `app/pubspec.yaml`. GitHub issue forms
 are static and cannot read the latest tag dynamically; `check_app_version.py`
 rejects a stale, tag-prefixed, or suffixed literal.
- [ ] Each `X.Y.Z` component is in `0..999`. The workflow derives Android's
 `versionCode` from the tag, with beta lower than stable for the same core; no
 manually maintained store-build suffix exists.
- [ ] The updater uses strict SemVer unchanged: `X.Y.Z-beta` ranks above older
 cores/betas and below `X.Y.Z`; release builds pass that tag-derived value to
 the updater while pubspec stays bare. Do not introduce a custom comparison
 rule.
- [ ] A bare beta core has no pre-existing non-identical prerelease tag. For
 example, after `v0.1.0-beta.1` through `.9`, `v0.1.0-beta` would sort older
 and the workflow rejects it; choose a newer `X.Y.Z` core.
- [ ] Version string is consistent everywhere it appears (about screen, update
 manifest, any hardcoded constant).
- [ ] `kCompendiumSchemaVersion` matches the schema actually shipped; if it moved
 since the last tag, a migration + migration test exists for every step.
 (Never bump schema in a stable patch release; `check_changelog_promoted.py`
 refuses it. A re-soak beta may; its new version must become `main`'s, and
 `meta` refuses `main`'s next release until it has:
 [Release lines](releasing.md#release-lines), "Re-soak".)
- [ ] If `kCompendiumSchemaVersion`, `contraTaxonomyVersion` or
 `danceLinkVersion` moved since the versioned CHANGELOG section was last
 compiled, that section has a **Data / Migrations** entry stating old → new
 and what the migration does. Each moved constant needs its own labelled range
 (`schema … 20 → 25`, `taxonomy … 23 → 27`, `dance links … 2 → 3`); the gate
 checks them separately.
- [ ] Every pending `changelog.d/*.json` fragment validates, has the required
 app/core audience entries, and is included in the reviewed compiler diff.
- [ ] The app notes describe the difference from the **last published tag**
 (for a stable cut, the beta it promotes: a bug fixed since that beta did
 ship), not the cycle's history. Each PR wrote its fragment against `main` as
 it then was, so a **Changed** or **Fixed** entry can describe a change to, or
 a bug in, a feature that is itself new in this release. Read every Changed
 and Fixed entry against that tag (`git show v<tag>:<path>`, or its changelog
 section): fold one about a new feature into the **Added** entry that
 introduces it, reworded as how the feature works, and delete a Fixed entry
 for a bug no release shipped. An entry that extends something the tag
 already had, such as a feature reaching a dance type that already existed,
 stays Changed. Keep an entry whose meaning is unclear, and ask its author.
- [ ] The required shared `## [X.Y.Z]` section exists for **both** beta and stable.
 The compiler establishes it from pending fragments; beta-to-stable fixes are
 added to that same section from later pending fragments.
- [ ] Every user-visible outcome has an `app` fragment entry, including an
 outcome caused by a `packages/compendium_core`, `packages/compendium_rubric`
 or `server` change. A package changelog does **not** feed published release
 notes and never substitutes for the app entry.
- [ ] Pending `core`, `rubric` and `server` fragment entries have been read, and
 if `kCompendiumSchemaVersion` changed since the previous tag, a `server` entry
 records the schema range; if the wire paths or settings sets in
 `generated_sync_allow_list.dart` changed since the previous tag (if the
 previous tag's copy has no `generatedShareableSettingsKeys`, read the
 `settings_registry.dart` diff instead; see `releasing.md` step 2), a `server`
 entry records what the server now admits.
 **A package with no entries → its pubspec and CHANGELOG are untouched by this
 release** (mark its rows N/A with that reason). A package with entries → the
 rows below apply to it. Fragment content, not a diff of the package, is the
 trigger; the server's schema and admission checks end in a fragment too.
- [ ] For each package with entries: its new version came from **asking the
 maintainer**, with the current `version:` of its `pubspec.yaml`
 (`packages/compendium_core`, `packages/compendium_rubric` or `server`)
 presented for context. It is not derived from the tag, from the app version,
 or from the shape of the changes.
- [ ] For each package with entries: its `pubspec.yaml` `version:` is that exact
 bare `X.Y.Z` — no `v`, no prerelease suffix, no build metadata — and the
 compiler creates the dated package section from those entries. Unlike the
 app's shared section, a package section is **always new**: a package version
 is not the tag's core, so a beta and a later stable that both carry changes
 to one package get two sections.
- [ ] The compiler consumed every pending fragment, `changelog.d/` has no
 `*.json` files, and exactly one `## [X.Y.Z]` app section remains for the tag.
- [ ] Every compiled CHANGELOG (app, core, rubric, server) passes the structure
 gate — version sections strictly descending by SemVer precedence and no
 repeated `###` subheading inside one `##` section:

 ```sh
 python3 tools/ci/check_changelog_structure.py
 ```

## 2. Data safety (Gate — local-first app, user data is sacred)
- [ ] Every schema migration since the last release has a v(N-1)→vN migration test
 proving: new tables/columns exist, user_version tracks, pre-existing user
 data survives (no silent loss/backfill surprises).
- [ ] Import/undo round-trips verified for each supported source (a
 `.ccshare`/`.json` file or dance code, Caller's Box, ContraDB, a title list, a
 published collection, a spreadsheet (CSV), a typed-up text or Markdown file,
 CC .USR, a Dance Organiser database (`DanceOrg.mdb`); the list is the user
 guide's `imports.md`, "Choose your import"):
 import → undo restores prior state losslessly.
- [ ] Fresh-install path works (DB created at current schema, no migration).
- [ ] If `kMinSupportedSchemaVersion` rose since the last release: either
 `tools/release/retirements.json` has an entry for the builds below the new
 floor (`docs/dev/releasing.md`, "Announcing an end of life for older builds"),
 committed before the tag, or the choice not to announce it is recorded in the
 release decision.
- [ ] If the floor relies on an announced end of life (the floor's doc comment
 on `kMinSupportedSchemaVersion` says which), the release date is **on or
 after** that entry's `endOfLife`. A release before it refuses those users'
 libraries before the date their app told them. No tool compares the two
 dates.

## 3. Build & signing (Gate)
- [ ] Android release build is SIGNED — on the **actual tag push**, or an explicit
 existing-tag recovery after the tag workflow failed, confirm the signing steps
 (Reconstruct signing config → Build signed APK → Package signed APK) succeeded
 for that immutable tag, not a prior run and not a build-only
 `workflow_dispatch`. (Without the secrets the Android leg is a no-op — it emits
 `::notice::…skipping Android release artifact` and stages no APK.)
- [ ] Desktop artifacts build for the platforms you're shipping. **macOS** is
 Developer ID-signed + notarized when the `APPLE_*` secrets are configured (the
 sign/notarize/staple + `codesign`/`spctl` verify steps ran on **that tag's**
 release run); without the secrets the macOS leg is a clean UNSIGNED build.
 **Windows is signed via Azure Trusted Signing when its five `AZURE_*` repository variables
 are configured; otherwise it remains UNSIGNED. Linux remains UNSIGNED** —
 confirm the actual tag run's Windows signing and installer-signing steps, and
 note any expected SmartScreen warning for an unsigned fallback.
- [ ] iOS build is SIGNED + uploaded to TestFlight — on the **actual tag push**
 (which exports the App Store `.ipa` with manual signing and runs
 `xcrun altool --upload-app` when the App Store Connect API key, Apple
 Distribution certificate, and both provisioning-profile secret sets are
 configured), confirm the `release-publication` protected environment was approved
 and the
 `Prepare iOS signing` → `Build signed iOS .ipa` → `Upload iOS build to
 TestFlight` steps succeeded on **that tag's** release run — **not** a
 `workflow_dispatch` (which builds+signs but never uploads). Then confirm the
 build appears in **App Store Connect → TestFlight** and reaches internal testers.
 An existing-tag recovery deliberately skips the entire iOS leg; use the original
 tag run's successful upload as this evidence rather than sending a duplicate.
 (Without all eight secrets the iOS leg is a clean skip; the API key needs the
 **App Manager** role or the upload fails.)
- [ ] Android `.aab` reached Google Play — if `PLAY_SERVICE_ACCOUNT_JSON` is
 configured, confirm the `Upload Android .aab to Google Play` step succeeded on
 **that tag's** release run (not a `workflow_dispatch`, which never uploads),
 then confirm the build in **Play Console → Test and release → App bundle
 explorer** and, for the default `draft` status, review and roll out the release on
 the chosen track by hand. Without the secret the step is a clean skip; download
 the `android-aab` artifact and upload it manually instead.
- [ ] Athenaeum server deployed **before** any client shipped — the
 `deploy_server` job (`release-server` approval) succeeded on **that tag's**
 run, ahead of `publish_mobile` and `pages`; it builds the tagged commit as
 `callers-compendium-athenaeum:<version>` and waits for `/heartbeat`. For a
 release on an older line while a newer release's server runs, it succeeds
 without deploying, and only if this release changes no server. It
 deploys the hosted server only: if this release's registry adds a shareable
 settings key, key prefix, record field or record kind, the release notes'
 Data / Migrations tells people who run their own sync server to update it
 before any device.
- [ ] Release published and update channel advanced — the `pages` job
 (`release-manifest` approval) verified the manifest signatures, published the
 draft, passed its public-release check, and pushed `gh-pages`; `verify` was
 green first.
- [ ] iOS **export compliance** needs no per-build action — `Info.plist` declares
 `ITSAppUsesNonExemptEncryption = false` (app uses only exempt encryption), so
 App Store Connect skips the "Missing Compliance" prompt automatically.
- [ ] Each platform artifact launches and opens the collection on a clean machine
 — for **iOS**, install the TestFlight build on an **iPhone and an iPad**.

## 4. Update/distribution infrastructure
- [ ] GitHub Pages (gh-pages) is enabled and serving the update manifest at the
 expected URL.
- [ ] The update manifest points at the artifacts this tag will publish
 (URLs + versions + checksums line up).
- [ ] **Update manifests are signed (Gate).** `UPDATE_SIGNING_KEY` (Ed25519
 private-key PEM) MUST be provisioned; its absence fails publication. Confirm
 `Sign refreshed manifests` ran and each published manifest has its matching
 current `.sig` — no changed manifest may retain a stale signature. A stable
 refreshes signed `stable.json` **and** `beta.json`, or `stable.json` alone
 while a published beta outranks it (a patch on an older line); a beta
 refreshes signed `beta.json` only. Then verify a real client accepts the signed update
 end-to-end. See
 [releasing.md → Signing the update manifest](releasing.md#signing-the-update-manifest-ed25519-issue-431).
- [ ] **`pages-sig-gate` is green (Gate — issues #759, #810).**
 The post-publish `Assert gh-pages signature invariant` step in the `pages` job
 reports this synchronously — a red step means the published `<channel>.json.sig` is
 missing **or does not verify** against any pinned key (`kUpdateManifestPublicKeys`);
 either failure causes the updater to report nothing found to all users on this
 channel (silently for the automatic check; a manual check says "Couldn't check"). A stale signature from a previous release alongside an updated manifest also
 fails (issue #810). The `gh-pages signature gate` workflow also runs daily (≤24h
 detection window for out-of-band changes); confirm no pending failures at
 **Actions → gh-pages signature gate**.
- [ ] In-app update check resolves against the manifest (or is knowingly disabled
 for beta — record which).
- [ ] **Landing page aligned:** the `site/` editorial copy (feature
 cards, the planned-listings note, screenshots) reflects what this release ships — version strings are NOT
 editorial and need no bump; leave `site/index.html` alone unless the copy
 actually changed (editing it triggers the full build matrix) — see
 [releasing.md → Keeping the landing page aligned](releasing.md#keeping-the-landing-page-aligned).
 (Downloads self-update from `stable.json`; only the editorial copy needs a look.)
 After publishing a stable release, confirm <https://callerscompendium.com/>
 shows the new version; after a beta, confirm it still shows the latest stable
 one. For editorial copy, `pages-site.yml` redeploys on merge to `main`, or run
 `gh workflow run pages-site.yml`.

## 5. Licensing & attribution (Gate — AGPL-3.0-only)
- [ ] LICENSE present and unchanged (AGPL-3.0-only).
- [ ] Source-offer / repo link is reachable from the app (AGPL network clause).
- [ ] Third-party/source attributions (ContraDB, The Caller's Box, Caller's
 Companion) are present where required; no bundled data violates its terms.

## 6. Smoke test (do on a real build of the tagged commit)
- [ ] Create/edit/delete a Dance; soft-delete + restore.
- [ ] Create/edit/duplicate/soft-delete a Program; Recently deleted restore/purge.
- [ ] Run one import per source; confirm result dialog counts + undo.
- [ ] Search/filter with a non-default dialect; confirm enrichment resolves.
- [ ] Navigate Collection ⇄ Programs; Settings reachable.

## 7. Accessibility (Gate)
> Every release must pass the three checks below before tagging. This is a scoped,
> release-blocking subset of the full baseline in
> [`accessibility-baseline.md`](../research/accessibility-baseline.md) — see
> that doc's "Release-blocking subset vs. full baseline" section for the
> rationale and what's deliberately excluded.

- [ ] **Screen-reader smoke (iOS/VoiceOver + Android/TalkBack) — Gate.** On a
 **real iOS device** with VoiceOver enabled (the iOS Simulator does not give a
 real VoiceOver experience — do not substitute it) and on Android (a real
 device or an emulator with TalkBack enabled is fine there), using only the
 screen reader (no sighted mouse/tap shortcuts), complete on **both**
 platforms: browse/search the Collection, open a Dance's detail/card, build
 or edit a Program, and enter Performance mode for one dance. **Pass**: every
 control the flow touches is reachable in a sensible order, has an
 announced name/role/state (no "button, button" or unlabeled-image style
 gaps), and no step is stuck in a trap or silently fails to announce a
 result (e.g. search count, save confirmation).
- [ ] **Text-scaling / reflow — Gate.** Set the platform's largest supported
 text-scaling setting and repeat: Collection list, Dance detail/card, Program
 builder, Settings, the Dance editor (the Formation and Type dropdowns), Perform
 and its Adjust sheet (Done stays on screen), the Tags manager (sort by
 dance count), and the form dropdowns: a choice custom field with a long name
 and long options (dance editor and the Collection batch edit), the Level,
 Month and Day fields, a Program's Status, and the Settings matrix-column
 dialogs. On **Android**, set font scale to **2.0×**; on **iOS**,
 set Dynamic Type to its **largest accessibility size**. **Pass**: no text is
 clipped, truncated without a way to reveal the rest, or overlapping other
 content; layouts reflow instead of overflowing off-screen.
 (`app/test/a11y_guidelines_test.dart` sweeps the Collection (also in selection
 mode), Advanced search, the Programs list, summary and builder (also with More details open, for its filterable
 drop-downs), Perform and its Adjust sheet, the Dance editor's first
 screenful, Dance detail (a long title, notes, a tag and a rating, scrolled to
 the end), each Settings section page (scrolled to the end), the Theme screen
 that Appearance pushes, the Tags manager, Import review, and the screens added
 since v0.10.0-beta (Repertoire, the combined view of two programs, Calendar
 import, Manage rules and the rule editor, Program templates and the template
 editor, Suggestion settings and Perform swap defaults,
 each pushed directly rather than reached through its row) at 2.0× on 360 and
 412 dp with the real fonts. A test there fails when a section on the Settings
 hub is missing from its list. Settings' Diagnostics
 page is swept by its own case there, with an in-memory crash log, because the
 app's on-disk one never settles in a widget test. The Settings sweep does not
 open the collapsed sections on the Defaults page, and does not reach the
 other screens a Settings page pushes (the calling-card layout and
 matrix-column editors, sync pairing and devices). The sweep reports `RenderFlex` overflows,
 which is what a fixed-height Column or Row around text produces; a fixed-height
 box that only clips one line of text raises none and is not caught. The editor's
 Type/Formation dropdowns are covered only by `dance_editor_narrow_test.dart`.
 `app/test/dropdown_large_text_test.dart` checks those form dropdowns for
 overflow at 360 dp, 1.5× and 2.0× with long values (locale-dependent ones in
 every shipped locale). In these dropdowns (custom-field names and options,
 level names, matrix move names, Status) the closed field ellipsizes but the
 open menu wraps, so the full text is always readable. The Month list only
 ellipsizes (twelve short, ordered names). The floating label of a long
 custom-field name can still be cut off.
 These supplement this gate, not replace it.)
- [ ] **Keyboard-only navigation (desktop) — Gate.** On a desktop build
 (macOS/Linux/Windows), unplug/ignore the mouse and complete the same core
 flows using Tab/Shift+Tab/Enter/Arrow keys only. **Pass**: every interactive
 element is reachable via Tab order, has a visible focus indicator at every
 step, no keyboard trap exists, and fast dance entry (roadmap power-user
 flow) is possible without the mouse.
 (`app/test/keyboard_traversal_test.dart` walks the Collection, Dance detail,
 Dance editor, Programs list, a program's summary and builder, Perform and
 Settings (its sidebar and the General page, which is what a desktop window
 shows, and the Collection page), and the screens added since v0.10.0-beta
 that the 2.0× sweep lists, on a 1100×800 window with real Tab and Shift+Tab presses; the two
 editors are walked both with their "More details" section collapsed (its
 fields must stay out of the focus order) and opened. It fails on a
 keyboard trap (the lazily built screens are walked a second time in a window
 tall enough to build the whole form, where a loop of any size is caught; in the
 ordinary window only a loop of under five controls is; a page with fewer than
 five controls is held to returning to its first stop; the Program builder's
 Matrix tab is not walked),
 on a tappable control Tab never reaches (a radio button is reached with the
 arrow keys from its group's one stop, which the walk presses, and a saved
 search field's rows through the field, which keeps focus while the arrow keys
 choose them), and on a Tab stop that gets no focus
 ring from the app's `FocusRingLayer`; it reads that layer's
 rectangle, not pixels, because Material's focus overlays do not appear in a
 widget test's image. It does not check the ring's contrast
 (`palette_contrast_test.dart` does for each theme, and
 `focus_ring_layer_test.dart` on Perform's stage), Enter/Space activation, text editing,
 dialogs and menus, or fast dance entry. It supplements this gate, not
 replaces it.)
- [ ] **Deferred (advisory, not gating).** NVDA, Narrator, and Orca full
 screen-reader passes remain tracked as aspirational in
 [`accessibility-baseline.md`](../research/accessibility-baseline.md) but are
 **not** part of this release-blocking gate yet; note any known issues found
 informally in the known-issues list (§10) rather than blocking on them.

## 8. Device Sync operational readiness (W16 - Gate)
- [ ] The compatible Athenaeum server was deployed and smoke-tested before any
  beta or public client distribution. Record the image digest and deployment
  timestamp.
- [ ] Follow [`athenaeum-operations.md`](athenaeum-operations.md) and attach
  evidence for the no-redirect plaintext `:80 /v1` refusal, successful HTTPS
  request with HSTS, proxy header/body/address checks, and every documented
  rate-limit budget. Include the labeled output from
  `server/deploy/smoke_test.sh`, which runs these checks through the
  host-network Apache vhost.
- [ ] Attach live staging evidence for quota and sweep alerts reaching a human,
  30-day retention removal with log-content absence, one authorized break-glass
  access with exactly one `break_glass_access` row and one `break_glass_reads`
  row per item read in the separate audit database, and the lost-ID "not recoverable"
  support response.

## 9. Tag & publish
- [ ] Release notes drafted (see the [first-beta](release-notes-first-beta.md) / [recurring &amp; stable](release-notes-recurring.md) guide) and reviewed.
- [ ] The codename choice is recorded: carry forward the prior codename or
  choose a new one. The tag is annotated and contains exactly one
  `Release codename: <name>` line (80 characters or fewer, no control
  characters), and is on the exact reviewed commit: `vX.Y.Z-beta` or `vX.Y.Z`.
  The release workflow refuses a tag from v0.4.0 on without that line; only
  older legacy tags are recovered with the tag as their title.
- [ ] GitHub Release created from the tag (marked "Pre-release" for a `-beta` tag), artifacts attached.
- [ ] GitHub Release title matches the codename carried by the tag.
- [ ] Post-publish: download each artifact FROM the release and re-launch once
 (catches broken uploads).

## 10. Post-release
- [ ] **Stable only:** the maintainer submits the version for App Review by hand in
  **App Store Connect**, with its What's New text, and releases it once approved.
  CI stops at TestFlight, so App Store users get no update without this.
- [ ] A release tagged on a `release/X.Y` line has its changelog carried to
  `main` by a `docs(release): forward-port vX.Y.Z changelog` PR
  ([releasing.md](releasing.md#forward-port-the-changelog-to-main)).
- [ ] When a minor's first stable ships, the previous `release/X.Y` line is
  retired: nothing more is cut from it.
- [ ] A re-soak beta that raised the schema to `N` while `main`'s vNext held
  other work as `N`: `main` makes its `N` exactly the line's and moves its own
  work to `N+1` before its next release (`meta` refuses that release until
  then).
- [ ] Every live `release/X.Y` line's `.github/workflows/claude-code-review.yml`
  matches `main`'s, or PRs into that line go unreviewed while the check passes
  ([releasing.md](releasing.md#pipeline-changes-reach-a-line-only-by-cherry-pick)).
- [ ] Open PRs that amend an unreleased version (vNext of the schema, a
  taxonomy, the wire format or the dance link format) now amend a shipped
  one, if this tag carries that number. Tell each author to rebase into a
  bump instead.
  `check_schema_migration.py` now refuses their change to the released dump
  or schema class, but no gate sees an edit to the released `if (from < N)`
  step itself ([CONTRIBUTING.md](../../CONTRIBUTING.md#adding-to-an-unreleased-version)).
- [ ] Roadmap updated (what shipped, what's still open).
- [ ] Known-issues list published with the release.
- [ ] Feedback channel for testers is stated in the release notes.
