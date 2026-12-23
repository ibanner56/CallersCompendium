# ADR-002: Distribution & update channels

- **Status**: Accepted (29 November 2026), with the errata below recording
  where what shipped differs from the text. The maintainer decided to record
  the differences as errata and accept it (decision sheet question 68,
  `docs/dev/audits/2026-11-pre-release/maintainer-decisions.md`).
- **Erratum (23 December 2026)**: §4 and §6 below and the Rationale name Flathub
  and Snap as Linux channels. Neither was built and neither is planned: the
  maintainer decided not to pursue Flathub
  ([ADR-003](003-linux-native-distribution-channel.md#why-flathub-is-not-pursued-23-december-2026)).
  Linux ships as the AppImage and `tar.gz` only.
- **Erratum (2026-10-29)**: §5 below says the check "fails silently offline —
  a missing network is a no-op, never an error dialog". That stands for the
  **automatic** check. A **manual** "Check for updates" is a user-initiated
  action with an inline status line, not an error dialog, so it now says why it
  found nothing: "Couldn't check for updates right now" when the manifest could
  not be fetched, verified or read, and "A newer version is available from the
  Releases page" when the manifest is authentic but in a format this build
  cannot read. Neither state adds a request or sends anything, so the privacy
  contract is unchanged. The accepted text below is left as written; read
  "fails silently" as applying to the automatic check only. The maintainer
  decided this (`update-check-wording`, option (c), 2026-10-29).
- **Erratum (2026-10-29)**: Stage 1 and Stage 1.5 above describe one channel
  for every build, and say mobile "deep-links to the store/release page". The
  manifest only describes the sideloaded release channel, so the updater now
  detects how the running copy was installed (`install_kind.dart`). A copy
  installed from an app store (iOS, or the Google Play bundle) is updated by its
  store and **never offers an update**: it has no Check for updates action, no
  update banner, and nothing it fetches can produce one. It does still read the
  release information, under the same opt-in **Check automatically** as every
  other copy, for an end-of-support date only; that notice's "Get update" opens
  the store listing, or TestFlight for an iOS beta. A
  portable copy (the Windows zip, the Linux tar.gz) still checks but is told to
  download the new archive from the release instead of being handed an
  installer, which would install a second copy. Detection is local and read-only
  and adds no request, so the privacy contract is unchanged. The accepted text
  is left as written. The maintainer decided this (`updater-install-kind`,
  option (a), 2026-10-29; the end-of-support part, "Notice only, in #2045",
  2026-10-30).
- **Errata (2026-11-29)**: these record where what shipped differs from the
  text below. The text is left as written.
  - **The manifest is signed, and the check makes a second request.** §1 calls
    the check "a plain HTTPS `GET`" of the manifest, and §5 says "and nothing
    more". Once the manifest is fetched, the check also fetches a detached
    signature, `<channel>.json.sig`, from the same
    host, and refuses a manifest that is unsigned or whose Ed25519 signature
    does not verify against the keys the app pins (`checkManifest` in
    `app/lib/src/update/update_service.dart`; `fetchUpdateManifestSignature` in
    `update_fetcher.dart`; `kUpdateManifestPublicKeys` in `update_config.dart`).
    The release signs each manifest and will not publish without the signing
    key (`UPDATE_SIGNING_KEY` in `.github/workflows/release.yml`). The second
    request follows the same §5 rules: no query, no identifier.
  - **No arm64 builds.** §2's asset table lists `x64` and `arm64` for Linux and
    Windows. The release matrix builds `x64` only for both
    (`.github/workflows/release.yml`), and `docs/dev/releasing.md` records
    arm64 as deferred. No shipped Linux or Windows build runs as arm64 code (the
    client reads the running binary's architecture), so on those platforms the
    client's `arm64` handling is reached only by a copy built from source,
    which is shown the release page but no download. (The macOS and Android
    builds are universal: on arm64 hardware they run as arm64 and take the
    `universal` artifact.)
  - **A beta release publishes only `beta.json`.** §1 says each release
    publishes `stable.json` and `beta.json`. A `-beta` tag publishes
    `beta.json` alone; a stable tag publishes both, and its `beta.json`
    describes the stable build, unless a published beta outranks it (a patch
    on an older release line while the next minor soaks), when it publishes
    `stable.json` alone. No publish lowers a channel's version
    (`manifest_channels` in `.github/workflows/release.yml`, from
    `tools/release/release_lines.py channels`; `build_channel_manifests` in
    `tools/release/gen_release_metadata.py`; `publish_pages_manifest.sh`).
  - **A store copy reads its own build's channel.** §3 says only a user who
    opts into beta fetches `beta.json`. A copy installed from an app store
    has no channel choice: it reads `beta.json` when its own build is a beta,
    whatever the setting says (`UpdateController.channel` in
    `app/lib/src/update/update_controller.dart`).
  - **No API fallback.** §1 and the Rationale keep the GitHub API as a
    fallback for when the static manifest is unavailable. The client has no
    such path: a manifest it cannot fetch makes the check fail, reported on a
    manual check and silent on the automatic one.
  - **The download seam is not Flutter-free.** §4 and §8 call the
    download, verify and handoff seams Flutter-free.
    `artifact_downloader.dart` imports `app/lib/src/data/migration_guard.dart`,
    which imports Flutter and the app's database code. The verify and handoff
    seams are Flutter-free.
  - **iOS declares entitlements.** §6 says no entitlements are declared. The
    app and its share extension each declare an App Group,
    `group.org.callerscompendium.compendiumApp`
    (`app/ios/Runner/Runner.entitlements`,
    `app/ios/ShareExtension/ShareExtension.entitlements`), and the share
    extension has its own bundle id,
    `org.callerscompendium.compendiumApp.ShareExtension`.
  - **iOS is a public TestFlight beta.** §6 says iOS goes first to TestFlight's
    internal testers, with no App Review wait. iOS ships as a public TestFlight
    open beta that anyone joins by link (`README.md`,
    `docs/user/installation.md`), which is external testing and so goes
    through Apple's beta review. Since 1.0.0 (2026-12-22) it is also on the
    public App Store: <https://apps.apple.com/app/callers-compendium/id6792240018>.
  - **Store uploads are a separate, approved job.** §6 says the iOS build leg
    uploads to TestFlight. The build leg only exports the signed `.ipa`; a
    separate `publish_mobile` job, behind the `release-publication`
    environment's approval, uploads it with `xcrun altool`, and uploads the
    Android `.aab` to Google Play, by default to the internal track as a
    draft, which §6 does not mention (`.github/workflows/release.yml`).
  - **The schema version has moved on.** "Context" says the schema version is
    "currently **9**" with no downgrade guard, and §7 says migrations are
    forward-only "today (`schemaVersion` 9)" and calls the backup a "logical
    v9-schema" export. Those describe the app when this ADR was written: the
    schema is now version `kCompendiumSchemaVersion` in
    `packages/compendium_core/lib/src/storage/database.dart`, and the
    downgrade guard §7 adds exists. The forward-only rule and the safeguards
    §7 lists still hold.
- **Erratum (2026-11-30)**: §5 promises "no fingerprinting User-Agent".
  Every update-check request (the manifest, its signature and the desktop
  artifact download, redirect hops included) now carries the User-Agent
  `CallersCompendium`: the app's name only, with no version, OS or
  architecture (`kUpdateUserAgent` in `app/lib/src/update/update_config.dart`).
  It is the same for every install and version, so it identifies the app but
  not the version, the device or the person. Earlier releases set no
  User-Agent of their own, so Dart's HTTP client sent its default,
  `Dart/<major>.<minor> (dart:io)`, which names the Dart SDK the app was built
  with. The change itself discloses something once: while users move to the
  release that sends the app name, the host can tell a copy that predates it
  (Dart's default) from one that has it (the app name). The maintainer decided
  to send the app name and accepted that disclosure (decision sheet
  question 78). The exact token was the pre-release audit's lead agent's
  call, not the maintainer's: the display name, "Caller's Compendium", cannot
  be sent as-is because a User-Agent product token cannot contain a space
  (RFC 9110 §10.1.5), and the apostrophe is dropped as well, to keep the token
  plain; adding the version was rejected because §5 promises no app version.
  The rest of §5 is unchanged: no query, no identifier, no app version, no OS
  or architecture. §1's reason for not using the GitHub API (the API needs a
  `User-Agent`) and the Rationale's contrast with "an API call that carries a
  User-Agent" were written when the app set no User-Agent of its own. Read them as being about a User-Agent that
  can tell users apart. This one cannot, because every install sends the same
  value.
- **Roadmap item**: 7.1
- **Deciders**: @ibanner56

## Context

Caller's Compendium ships to six targets (Windows, macOS, Linux desktops plus
Android and iOS). It is local-first, has **no telemetry**, and is maintained by
volunteer developers from the dance community, so we weight low operational
burden and contributor accessibility heavily (see ADR-001). Two forces shape
this decision:

- **The app has essentially zero outbound HTTP today.** The only network egress
  is user-initiated: clicking a link (`launchExternalUrl`,
  `app/lib/src/utils/launch_external_url.dart`) or explicitly importing a dance
  from a URL (`UrlFetcher` in `app/lib/src/data/import_io.dart`). An update check
  introduces a *new* egress path, so it must be introduced deliberately and
  privacy-cleanly, not as an always-on background beacon.
- **Signing is a cost/identity reality that differs per platform.** macOS
  notarization and iOS both require the Apple Developer Program ($99/yr);
  Windows SmartScreen trust needs an Authenticode certificate; Android needs a
  self-managed keystore. We cannot assume any paid signing exists on day one,
  so the baseline update path must work with **no signing at all**, on every
  desktop including Linux.

We also carry two pre-existing facts that a distribution/update design must
respect:

- Drift database `schemaVersion` is currently **9**
  (`packages/compendium_core/lib/src/storage/database.dart`) and migrations are
  **forward-only**: there is an `onUpgrade` chain but **no downgrade guard**
  (`beforeOpen` only enables foreign keys and defensively recreates the FTS
  table). An older build opening a newer database is undefined behavior today.
- A local **BackupService** (with `BackupDocument` / `encodeBackup` /
  `decodeBackup`, `app/lib/src/data/`) already exists (ROADMAP G.5).

This ADR records the Phase 7.1 distribution and update-channel architecture. It
deliberately specifies the **manifest schema and asset-naming as a contract**,
because later Wave-1 PRs will *produce* it (a `release.yml` workflow) and
*consume* it (a pure-Dart update client); the two must not drift.

## Decision

### 1. Spine — GitHub Releases + a static update manifest

GitHub Releases is the **sole artifact host**. Each release publishes a **static
update manifest** — `stable.json` and `beta.json`, one document per channel —
as a **release asset** and mirrors it to **GitHub Pages** for a stable
per-channel URL (`https://callerscompendium.com/<channel>.json`, the Pages custom domain),
which is what the in-app client actually fetches. (The Pages hosting is wired in
A11c — see [releasing.md](../dev/releasing.md#publishing-the-update-manifest-github-pages).)
The in-app update check is a plain HTTPS `GET` of that manifest.

We do **not** query the GitHub REST API (`/releases/latest`) for the check.
Reasons: it couples us to GitHub's API rate limits (shared/unauthenticated
limits are low and IP-based), forces us onto GitHub's response shape rather than
our own, is less cache/CDN-friendly, and — because the client must send an API
`User-Agent` and negotiate JSON — is harder to keep privacy-clean than a bare
`GET` of a static file. It is documented as a **fallback** only (see Rationale).

Bonus alignment: the same per-release artifact metadata that the manifest
captures is exactly what a Sparkle/WinSparkle **appcast** needs, so the static
manifest is the single source of truth from which the later appcast is
generated.

### 2. Manifest schema (the feed contract) and asset naming

**This schema is a contract.** `release.yml` writes it; the update client reads
it. Fields:

```jsonc
{
  "manifestSchemaVersion": 1,          // int, required. Client hard-refuses a value it doesn't recognize.
  "channel": "stable",                 // "stable" | "beta", required. Must equal the file's channel.
  "version": "0.2.0",                  // SemVer string, required. Compared against the release updater identity.
  "releaseNotesUrl": "https://github.com/ibanner56/CallersCompendium/releases/tag/v0.2.0",
  "pubDate": "2026-08-01T00:00:00Z",   // RFC3339 UTC, required. Also feeds appcast <pubDate>.
  "artifacts": [                       // required, >= 1 entry, one per platform+arch.
    {
      "platform": "macos",             // "linux" | "macos" | "windows" | "android" | "ios"
      "arch": "universal",             // "x64" | "arm64" | "universal"
      "url": "https://github.com/ibanner56/CallersCompendium/releases/download/v0.2.0/CallersCompendium-0.2.0-macos-universal.dmg",
      "sha256": "<lowercase 64-hex>",  // required. Integrity check + appcast signature companion.
      "size": 12345678,                // bytes, int, required.
      "minOsVersion": "11.0"           // optional. Per-platform OS floor for this artifact.
    }
  ],
  "retirements": [                     // optional. End-of-life announcements; absent = none.
    {
      "through": "0.7.0",              // SemVer, required. Every build at or below this is covered.
      "endOfLife": "2027-01-31"        // YYYY-MM-DD calendar date, required. First unsupported day.
    }
  ]
}
```

Field rules:

- `manifestSchemaVersion` — integer feed-contract version. The client refuses
  any value it does not recognize rather than guessing; a breaking schema change
  increments this integer and is a Revisit trigger.
- `channel` — must equal the channel implied by the filename (`stable.json` →
  `"stable"`), so a mis-published file is detectable.
- `version` — SemVer; the pure-Dart client compares it against
  `kUpdaterVersion` (`app/lib/src/app_metadata.dart`). Release builds inject the
  tag's SemVer identity there so a beta compares as `X.Y.Z-beta`, while
  `kAppVersion` and `app/pubspec.yaml` remain bare `X.Y.Z`. The app shows
  the injected identity to the user.
- `codename` — optional display-only release name resolved from the annotated
  tag. Release Flutter builds receive the same value through
  `CALLERS_COMPENDIUM_RELEASE_CODENAME`; local and development builds use the
  source fallback. When present, GitHub Pages renders it alongside the version;
  the update client ignores this field.
- `releaseNotesUrl` — opened via the existing `launchExternalUrl` seam from the
  update banner.
- `pubDate` — RFC3339 UTC; also reused verbatim when generating the appcast.
- `artifacts[]` — at least one entry; each is
  `{platform, arch, url, sha256, size, minOsVersion?}`. The client selects the
  entry matching the running platform+arch.
- `retirements[]` — optional, additive (no `manifestSchemaVersion` bump: a
  client that predates it ignores it). Each entry is `{through, endOfLife}` and
  announces that every build whose release identity is **at or below**
  `through` by SemVer precedence — so `0.7.0-beta` is covered by `0.7.0` —
  stops being supported on `endOfLife`. When several entries cover a build the
  earliest date applies. The client applies it to its own `kUpdaterVersion`
  whether or not the manifest's `version` is newer, so a build whose channel
  has nothing newer is still warned. A present-but-malformed list refuses the
  whole manifest, like any other malformed field. The release workflow copies
  it from the checked-in `tools/release/retirements.json` into every manifest
  it refreshes; `gen_release_metadata.py` refuses an entry that would retire the
  build being released. Builds up to and including **0.6.0-beta** predate the
  field and never read it.

**Deterministic asset naming:**

```
CallersCompendium-<version>-<platform>-<arch>.<ext>
```

| platform | arch(s)             | ext(s)                   |
|----------|---------------------|--------------------------|
| linux    | `x64`, `arm64`      | `AppImage`, `tar.gz`     |
| macos    | `universal`         | `dmg`, `zip`             |
| windows  | `x64`, `arm64`      | `exe` (installer), `zip` |
| android  | `universal`         | `apk`                    |
| ios      | (store-delivered)   | — (App Store/TestFlight) |

Example: `CallersCompendium-0.2.0-windows-x64.exe`. `<version>` is the bare
SemVer (no `+build`). Every release additionally publishes a `SHA256SUMS` file
plus the free integrity attestations described in §6.

### 3. Channels — stable and beta

Two channels: **stable** and **beta**.

- A beta build is published as a GitHub **pre-release** and described by a
  separate `beta.json` (its own `channel: "beta"` entry).
- Channel selection is an **opt-in Settings toggle, default OFF** (stable). Only
  when a user opts into beta does the client fetch `beta.json`; otherwise it
  only ever fetches `stable.json`.

### 4. Update mechanism — staged

**Stage 1 (baseline, universal, no signing required).** An in-app
"Check for updates" action fetches the channel manifest, compares versions, and
— if newer — shows a banner whose action **opens the release download page via
`launchExternalUrl`**. The baseline check itself downloads and installs nothing
(the manifest fetch aside); it merely links the user to the release page. This
works on every desktop (including Linux, where no auto-update framework is
assumed) and on mobile (deep-link to the store/release page), and requires no
code signing.

**Stage 1.5 (assisted download, desktop-only, no signing required).** A tier
*between* the Stage-1 link and Stage-2 auto-update that gives desktop users a
first-class download without any of Sparkle/WinSparkle's signing prerequisites.
When a newer version is found on **macOS/Windows/Linux**, the banner and
Settings ▸ Updates additionally offer a **"Download & install"** action that:

1. **Downloads** the manifest-selected `UpdateArtifact` (via the same injected
   `http.Client` seam as the check), with progress reporting and user
   **cancel**. macOS first presents a native Save As panel and writes directly
   to the user-selected path, preserving user-consented download provenance;
   Windows and Linux use a private temp file.

   *Temp-file lifecycle (Windows/Linux).* Each attempt writes into its own
   randomly-named `cc_update_<random>` directory under the system temp
   directory. A failed, cancelled, or checksum-mismatched attempt removes that
   directory; where the OS still holds the partial file open (Windows), the
   removal is retried once the file closes, and a **cancel or failure waits at
   most `kUpdateDiscardCloseTimeout` (3 s)** for the close rather than the 60 s
   network idle timeout, so Cancel re-arms the action promptly. After a
   *successful* download the verified installer is deliberately **left in place**
   (the user can still reach it after "completed"), so nothing removes it at the
   end of the flow. Instead, **on every launch the app deletes `cc_update_*`
   directories older than `kUpdateTempDirMinAge` (7 days)**, judged by the
   newest modification time inside the directory, so with a correct clock a
   download still being written, or an installer handed over within the week,
   is not touched (a modification time in the future counts as recent). Age
   alone is not enough: on Linux the artifact is an AppImage, a portable file
   the user may keep running from the temp directory (the handoff only reveals
   the folder), and its directory's age is the download time. So the sweep also
   **never removes a directory that contains the running executable**
   (`APPIMAGE`, or `Platform.resolvedExecutable`), compared by resolved path and
   whole path segments. It matches only names `Directory.createTemp` produces
   (`cc_update_` plus letters, digits and hyphens) and never follows symlinks. A user who
   wants to keep an AppImage after a later run should move it out of the temp
   directory (the user guide says so). The sweep is best-effort and silent; what
   it cannot remove (a file still in use) is retried at the next launch.
2. **Verifies** the file's **sha256 against `UpdateArtifact.sha256`** — a
   **mandatory** integrity gate. A mismatch **fails loudly**: the downloaded
   artifact is deleted and a clear error is surfaced (never a silent no-op).
3. **Hands the verified file off to the OS.** On macOS, the app asks whether the
   user is ready to update; accepting opens the `.dmg` and then closes the running
   app, so the user can replace it in Applications. Deferring keeps the verified
   image and offers **Update and restart** in the banner and Settings. On Windows,
   the original **Download & install** action authorizes directly starting the
   verified `.exe`; the installer terminates and replaces the old installation.
   Linux reveals the containing folder for the user to run the artifact. The app
   **never replaces the running binary in place** — that self-update behavior is
   Stage 2. (Update: signing is no longer what holds Stage 2 back; as of the
   v0.10.0-beta release macOS and Windows are signed, and Stage 2 has simply not
   been built.)

The download is always **explicit and user-initiated** (there is no automatic
background download), the "View release" link remains available as a fallback,
and A11a's dismiss/`dismissedVersion` behavior is preserved. **Mobile
(Android/iOS) does not get assisted download** — it keeps the Stage-1 link only.
The download/verify/handoff logic lives behind injectable, Flutter-free seams
(per §8 / ADR-001), mirroring the Stage-1 fetch seam.

**Stage 2 (true auto-update; originally gated on code-signing, now simply not built).** Later, desktop gains real
in-app update via the **`auto_updater`** package (leanflutter — the **same
ecosystem** as the app's existing `window_manager` / `screen_retriever`
dependencies), which wraps **Sparkle on macOS** and **WinSparkle on Windows**
and is driven by the **appcast** generated from the manifest data. This stage is
**gated on code-signing being in place** (Sparkle/WinSparkle require signed
updates to be trustworthy), so it did not ship until signing existed. (Update:
signing is configured and in use as of the v0.10.0-beta release, so it no
longer gates this stage; Stage 2 has simply not been built.) Linux
continues to use the Stage-1 path (or distro/Flathub updates). **Sparkle system
profiling stays OFF** — we never set `sendsSystemProfile` — to honor the
no-telemetry stance.

### 5. Privacy contract for the update check

The check is a **plain HTTPS `GET` of the static manifest** and nothing more:

- **No query params, no fingerprinting User-Agent, no unique/install id, no app
  version, and no OS/arch transmitted** to the host. Platform/arch selection is
  done *client-side* after the manifest is fetched — the server never learns it.
- **Manual "Check for updates" is always available.**
- **Automatic background check is opt-in, default OFF.**
- On the baseline (Stage-1) path there is **no download and no install** — only
  a link out. **Stage 1.5** adds an **explicit, user-initiated** download +
  mandatory sha256 verification + OS-handoff on desktop; there is still **no
  *automatic* download and no *auto-install* / self-replacement**, and every
  §5 privacy guarantee above (no query params, no fingerprinting, no ids, no
  telemetry, client-side platform selection) applies unchanged to the artifact
  download.
- A newer version surfaces as a **dismissible, non-modal banner** (never a modal
  interrupt during a gig).
- The client honors a stored **`dismissedVersion`**: once a user dismisses a
  given version it is not shown again (no nagging) until a newer one appears.
- The check uses a **short timeout and fails silently offline** — a missing
  network is a no-op, never an error dialog.
- An **end-of-life notice** (§2 `retirements`) is learned only from a check
  that runs under these rules — manual, or the opt-in automatic check — never
  from an extra request. Once an authenticated manifest names a date for the
  running build, the client stores it on the device and shows a **non-modal
  banner** on every launch, offline included, until a later authenticated
  manifest stops announcing it or the app is updated. Unlike an update, it is
  **not** gated by `dismissedVersion`: "Later" hides it for the current session
  only, because an end of support is not something the user can decline. A
  failed check leaves a stored notice in place. Consequence accepted: an
  install that never checks never learns of its end of life.

### 6. Per-platform distribution + signing dependency table

Per-platform routes, cheapest-first. Where noted, this follows the official
Flutter deployment docs (<https://docs.flutter.dev/deployment>).

| Platform | Distribution route(s) | Trust / signing dependency & cost |
|----------|-----------------------|-----------------------------------|
| Linux    | AppImage + `tar.gz` (baseline); **Snap** (Flutter-documented); Flathub | None — Linux has no OS-trust-warning model (all free) |
| macOS    | Direct notarized `dmg`/`zip` (recommended); Mac App Store | Apple Developer Program **$99/yr** (both paths) |
| Windows  | Azure Trusted Signing for the installer + `zip` when configured; unsigned fallback on GitHub Releases → Microsoft Store MSIX / other certificate routes | Azure service cost when enabled; see below |
| Android  | Direct release APK signed with a self-managed key; Play uses standard Play App Signing; F-Droid | Self-managed direct-APK key (free); Google-managed Play app-signing key; Play $25 one-time |
| iOS      | App Store / TestFlight | Apple Developer Program **$99/yr** |

**Android.** The official Flutter-documented signing mechanism is a `keytool`
**upload-keystore** referenced from `android/key.properties` and wired into
Gradle `signingConfigs` for the release build type. The Flutter docs stress the
keystore **must not be committed to public source control** — so we store it (and
`key.properties`) as **CI secrets**. It directly signs the GitHub Releases APK;
for the Play `.aab`, it is the Play upload key while standard Play App Signing
uses Google's distinct app-signing key on installed devices. The two channels
therefore require an explicit backup/uninstall/install/restore migration to
switch. The [release runbook's custody policy](../dev/releasing.md#android-signing-key-custody-backup-and-rotation)
defines backup, recovery, and rotation. (Flutter: *Build and release an Android
app*.)

**Windows.** Cheapest → priciest *trusted* routes:

- **Azure Trusted Signing** — the release workflow signs the Windows `.exe` and
  `.dll` bundle before creating the portable `zip`, then signs the Inno Setup
  installer. If the repository variables are absent, it preserves the unsigned
  fallback and documents the SmartScreen **"More info → Run anyway"** step.
  Flutter's docs **explicitly state publishing via the Microsoft Store is not
  required**; a self-distributed app is fully supported. (Flutter: *Build and
  release a Windows desktop app*.)
- **(a) Microsoft Store (MSIX)** — ~**$19 one-time** individual developer
  account; **the Store signs the MSIX**, so no standalone Authenticode
  certificate is needed. Built via the `msix` pub package + the `msstore` CLI
  (GitHub-Actions-automatable). This is the **cheapest cert-backed trusted route
  and the recommended first paid step** if/when Windows trust is wanted.
  Trade-off: Store certification and Store-based distribution/updates.
- **(b) Certum Open Source code-signing** — ~**$70–100/yr**.
- **(c) OV certificate** — ~**$100–400/yr** (HSM-backed).
- **(d) EV certificate** — ~**$300–700/yr**; grants instant SmartScreen
  reputation.

A **sideloaded (non-Store) MSIX still needs a trusted certificate**; only a
**Store-distributed MSIX is signed by the Store**. **WinSparkle** (the Stage-2
auto-update path, §4) applies **only to the non-Store, self-hosted route** — the
Store owns updates for the MSIX route.

**macOS.** Flutter's own macOS deployment doc covers **only the Mac App Store**
path (Mac App Distribution + Mac Installer Distribution certificates). Our
recommended **direct-distribution** path — a **Developer ID Application**
certificate + **`notarytool`** + **`stapler`** to notarize a `.dmg` distributed
outside the Store — is valid and common but is an Apple-platform step **beyond**
the Flutter doc. We record **both**; both require the same Apple Developer
Program (**$99/yr**). (Flutter: *Build and release a macOS app*.)

> **Implemented (gated on secrets).** The direct-distribution path is now wired
> into `.github/workflows/release.yml`: on a `v*` tag the macOS leg deep-codesigns
> the `.app` with the hardened runtime, builds + signs the `.dmg`, notarizes via
> `notarytool`, staples the ticket to the `.app` and `.dmg`, and verifies with
> `codesign`/`spctl`. It is **gated exactly like Android** — active only when the
> `APPLE_DEVELOPER_ID_CERT_P12` / `APPLE_CERT_PASSWORD` / `APPLE_TEAM_ID` cert set
> **and** the `APPLE_API_KEY_P8` / `APPLE_API_KEY_ID` / `APPLE_API_ISSUER_ID`
> notarytool credentials are all present; otherwise the leg produces the same
> UNSIGNED artifacts as before. See
> [docs/dev/releasing.md](../dev/releasing.md#macos-developer-id-signed--notarized).

> **Windows Trusted Signing is implemented (gated on repository variables).**
> The release workflow uses GitHub OIDC with the configured federated Entra
> application/service principal,
> signs the Windows bundle and generated installer in WUS2, and retains the
> unsigned fallback when the variables are absent. See
> [docs/dev/releasing.md](../dev/releasing.md#windows-azure-trusted-signing).

**iOS.** Flutter's iOS deployment doc covers App Store / TestFlight distribution
via Xcode; there is **no sideload or unsigned path** — Apple is the only channel.
We distribute **first to TestFlight** (internal testers, no App Review wait), not
the public App Store. The unified Apple bundle id is
`org.callerscompendium.compendiumApp`; no entitlements are declared. (Flutter:
*Build and release an iOS app*.)

> **Implemented (gated on secrets).** The iOS App Store archive + TestFlight
> upload is wired into `.github/workflows/release.yml`: on a `v*` tag the iOS leg
> (GitHub's `xcode-27` image, for the iOS 27 SDK) archives unsigned, then
> manually exports a signed `.ipa` with the configured Apple Distribution certificate and per-target provisioning
> profiles before uploading it via `xcrun altool --upload-app`. It is active only
> when all App Store Connect, certificate, and profile secrets are present (the
> key needs the **App Manager** role); otherwise the leg is a clean skip. Its
> `CFBundleVersion` is the bounded SemVer-derived code for the release tag, shared
> with Android's `versionCode`; `app/pubspec.yaml` remains exactly `X.Y.Z`.
> Upload is gated to **real tag pushes** (a `workflow_dispatch` builds + signs the
> `.ipa` for validation but never uploads), and no Beta App Review / public App
> Store submission is triggered. The signed `.ipa` is store-delivered — it is
> **not** a GitHub Release asset and never enters `SHA256SUMS` / the channel
> manifest / the SLSA subject glob. See
> [docs/dev/releasing.md](../dev/releasing.md#ios-testflight-via-app-store-connect-api).

**Linux.** Alongside the AppImage + `tar.gz` baseline and Flathub, we also list
**Snap** (`snapcraft`), which is the **Flutter-documented** Linux release path.
All three are free, and Linux has no OS-trust-warning model to satisfy. (Flutter:
*Build and release a Linux app*.) The post-beta evaluation of which native Linux
channel to actually pursue — **Flathub-first**, with Snap/PPA secondary — is
recorded in [ADR-003](003-linux-native-distribution-channel.md). (Update,
23 December 2026: that decision is withdrawn; see the erratum at the top.)

Independent of OS-trust signing, a **free integrity layer applies to ALL
platforms**, even where signing is absent: a per-release **`SHA256SUMS`**,
**keyless SLSA build-provenance attestations** (GitHub OIDC, no secret to
manage), and an **SBOM**. The `sha256` in each manifest entry lets the client
verify a downloaded artifact regardless of platform trust.


### 7. Data-safety across updates

Migrations are forward-only today (`schemaVersion` 9). We **add**:

- **Downgrade protection** — refuse to open a database whose `user_version` is
  **greater than** the running `schemaVersion` (an older build must not run new-
  schema data). This is primarily an **app-layer preflight** that reads
  `PRAGMA user_version` *before* drift opens the file and surfaces a clear
  message to the user, backed by an optional **core belt** — an
  `if (from > to) throw` guard in the database open path
  (`packages/compendium_core/lib/src/storage/database.dart`) — rather than
  risking silent corruption.
- **Backup-before-migrate** — take a snapshot of the database *before* an upgrade
  runs. This is a **physical, schema-agnostic byte copy** of the SQLite file
  (after a WAL checkpoint), **distinct from — not folded into — the logical
  `BackupService` export** (`app/lib/src/data/`, ROADMAP G.5). The G.5 backup is
  a *logical v9-schema JSON export* that queries through repositories modeling
  the **current** schema, so it **cannot run against an un-migrated older-schema
  file**; the pre-migration snapshot must therefore be a complementary
  disaster-recovery mechanism (a raw file copy that restores byte-for-byte if a
  migration fails), different in kind from the user-triggered logical backup.
- **CI migration-fixture gate** — CI **requires a migration fixture test on any
  `schemaVersion` bump** (extending the existing rule that every migration ships
  a fixture test in `test/storage/migration_test.dart`).
- **Release rule** — **never bump `schemaVersion` in a PATCH release.** A schema
  change is at least a MINOR version, so users reason about data-format changes
  from the version number.
  - **A re-soak beta may raise it.** Amended by the maintainer on 2026-12-22
    (recorded in #3189): a `vX.Y.Z-beta` with `Z` above zero, while `X.Y` has
    no stable, may bump `schemaVersion`, so a fix that needs a migration can
    soak before its minor goes stable. A stable patch still may not. That a
    stable also keeps its beta's schema is a rule the same PR's tooling added,
    not part of the maintainer's amendment
    ([releasing.md → Release lines](../dev/releasing.md#release-lines)).

### 8. Placement and testability (ADR-001)

Per ADR-001's "pure-Dart core, no Flutter/I-O in business logic" rule:

- Update logic lives in **`app/lib/src/update/`**, **not** in
  `packages/compendium_core/` (updating is an app/desktop concern, and the fetch/
  launch seams are app-layer).
- The model is **pure Dart and unit-testable without I/O**: a manifest model
  (parse + `manifestSchemaVersion` guard), a **SemVer compare**, a **channel
  filter**, and `isNewerThan(kUpdaterVersion)`.
- Network is an **injected fetch seam mirroring the existing `UrlFetcher`
  pattern** in `app/lib/src/data/import_io.dart` (injectable `http.Client`,
  short timeout, message-safe failures). `package:http` is already an app
  dependency, so no new dependency is needed for Stage 1.
- **Stage 1.5's** download, sha256-verify, and OS-handoff steps are each their
  own **injectable, Flutter-free seam** (`artifact_downloader.dart`,
  `artifact_verifier.dart`, `artifact_handoff.dart`) in `app/lib/src/update/`,
  composed by `UpdateController`. This keeps the orchestration unit-testable with
  fakes (no real network, filesystem race, or OS launch) exactly like the
  Stage-1 fetch seam. Verification promotes **`package:crypto`** (sha256) from a
  transitive to a **direct** app dependency — the one dependency Stage 1.5 needs
  — with no `pubspec.lock` version change.

## Rationale

- **Static manifest over GitHub-API polling.** Owning the schema decouples us
  from GitHub's API shape and rate limits, makes responses cache/CDN-friendly,
  keeps the request a privacy-clean bare `GET`, and yields the exact data a
  Sparkle/WinSparkle appcast needs. The API approach is kept as a *fallback* for
  the rare case the static asset URL is unavailable, but it is not the primary
  path. **Package-manager-only distribution** (Flathub/F-Droid/Homebrew) was
  rejected as the *sole* channel: it does not cover Windows, does not give a
  single "check for updates" story, and leaves direct-download users un-served —
  though we still publish to those ecosystems where free.
- **Staged update, launch-first over Sparkle-from-day-one.** The launch-page
  baseline works on all platforms with zero signing and zero background egress,
  which matches our day-one reality (no paid certs, Linux has no first-party
  auto-updater). Bringing up `auto_updater` before signing exists would ship an
  update path users cannot trust (unsigned updates) — worse than a manual link.
- **`auto_updater` (leanflutter) for Stage 2.** It reuses the ecosystem the app
  already depends on (`window_manager`, `screen_retriever`), wraps the mature
  Sparkle/WinSparkle stacks, and is appcast-driven — so the manifest we already
  produce is the input. Rolling our own download/verify/relaunch installer on
  three desktop OSes was rejected as far more surface for a volunteer team.
- **Privacy-clean by construction.** Doing platform/arch selection client-side
  after a static `GET` means the server literally cannot profile users, which is
  a stronger guarantee than a policy promise on an API call that carries a
  User-Agent.

## Consequences

- **A new, deliberately-gated network egress is introduced.** The app goes from
  "only user-clicked links leave the machine" to "an opt-in/manual update check
  can leave the machine." The privacy contract (§5) is what keeps this
  acceptable; it must be honored by the Stage-1 client PR.
- **Escalation flags to resolve before store submission / Stage 2:**
  - **Apple Developer Program ($99/yr) — RESOLVED.** Gated macOS notarization
    and iOS. Apple signing is configured and in use as of the v0.10.0-beta
    release: its macOS job signed and notarized the macOS artifacts.
  - **Windows Trusted Signing configuration — RESOLVED.** Gated
    SmartScreen-clean installers and WinSparkle-signed updates; the workflow was
    wired but stayed unsigned when its repository variables were absent. The
    variables are configured and in use as of the v0.10.0-beta release: its
    Windows job signed the Windows binaries and installer.
  - **Android keystore custody policy — RESOLVED.** Policy: the repository owner is accountable for maintaining encrypted backups of the direct-APK signing key; Google retains the
    distinct Play app-signing key. The channel-specific recovery and rotation
    policy is in the
    [release runbook](../dev/releasing.md#android-signing-key-custody-backup-and-rotation).
  - **Bundle-id mismatch — RESOLVED.** Android/Linux previously used
    `org.callerscompendium.compendium_app` while Apple used
    `org.callerscompendium.compendiumApp`; all platforms now unify on the Apple
    form `org.callerscompendium.compendiumApp` (Apple bundle IDs disallow
    underscores, so the Apple form is the source of truth).
- **Easier:** one artifact host, one deterministic naming scheme, one schema
  shared by producer and consumer, and a free integrity layer everywhere.
- **Harder / debts accepted:** we take on maintaining the manifest/appcast
  generation, the downgrade guard + backup-before-migrate wiring, and the
  per-platform signing pipelines (since built; see the notes under §6).

## Revisit triggers

- Stage 2 auto-update is chosen for the next update stage. (Originally "a signing
  budget (Apple/Windows) is approved"; signing is configured as of the
  v0.10.0-beta release, so that is no longer the gate.)
- A store or ecosystem rejects the naming/distribution scheme.
- The manifest needs a breaking change → bump `manifestSchemaVersion` and
  re-ratify the contract with the producing/consuming PRs.
- GitHub Releases becomes an unsuitable host (policy, quota, or cost) → revisit
  the artifact-host decision.
- Evidence that the update check leaks identifying data despite the contract.
