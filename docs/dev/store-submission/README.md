# Getting into the app stores — start here

This folder is the operator guide for putting **Caller's Compendium** on the
**Apple App Store** (via **TestFlight** open beta) and **Google Play** (via its
**testing tracks**, then production). It is written for people who have **never
shipped an app to a store before** — so it defines the jargon, spells out every
account and form, and calls out the surprises that trip up first-time
publishers.

If you just want the release *mechanics* (tagging, CI, signing), that lives in
[`../releasing.md`](../releasing.md) and the per-tag
[`../release-checklist.md`](../release-checklist.md). This folder is about the
**store side**: accounts, listings, review, and the policy forms.

## The documents

| Document | What it's for |
|----------|---------------|
| [`app-store.md`](app-store.md) | Apple: Developer Program, App Store Connect, TestFlight **external (open) beta**, and the public App Store release. |
| [`google-play.md`](google-play.md) | Google Play: Play Console account, identity verification, the **closed → open testing** gate, Data safety, content rating, and production. |
| [`listing-copy.md`](listing-copy.md) | Ready-to-paste **store listing text** for both stores, plus the exact answers to the App Privacy / Data safety / content-rating forms and the reviewer notes. |
| [`privacy-policy.md`](privacy-policy.md) | A drafted **privacy policy** to publish and link — both stores require a working privacy-policy URL. |

Work top-to-bottom: read this page, then do the store-specific checklist, using
`listing-copy.md` and `privacy-policy.md` as the source for anything you have to
paste into a form.

> **Not legal advice.** The licensing, export-compliance, and privacy notes here
> flag things to *decide*, not settled legal conclusions. Where money, data, or
> licensing is involved, confirm against the official docs linked inline and, if
> in doubt, a professional.

## What we're actually shipping to stores

Caller's Compendium already ships **desktop** builds (Linux/macOS/Windows) from
the [GitHub Releases page](https://github.com/ibanner56/CallersCompendium/releases)
— **those are out of scope here**. The stores only concern the two mobile
targets:

- **iOS / iPadOS** — iPhone **and** iPad. Already built, signed, and
  auto-uploaded to **TestFlight internal testing** by CI on every `v*` tag
  (see [`../releasing.md`](../releasing.md#ios-testflight-via-app-store-connect-api)).
  **Open beta is live:** TestFlight **external testing** passed its one-time
  **Beta App Review** and the **public join link** is up at
  <https://testflight.apple.com/join/REgW311w> — see
  [`app-store.md`](app-store.md#4-open-beta--testflight-external-testing--done).
  **The public App Store listing is live** as of 1.0.0 (2026-12-22):
  <https://apps.apple.com/app/callers-compendium/id6792240018>.
- **Android** — CI builds a **signed universal APK** for sideloading and, for
  Google Play, a **signed `.aab` (Android App Bundle)** on every `v*` tag, which
  it uploads to Play once the Play service-account secret is set (see the Play
  checklist, section 2). The app is in **Google Play closed testing**; open
  testing waits on the closed-testing gate
  ([`google-play.md`](google-play.md#5b-closed-testing-the-mandatory-gate--gate-new-long-pole)).

### App facts you'll be asked for repeatedly

Keep this handy — every form asks some slice of it.

| Field | Value |
|-------|-------|
| App name | **Caller's Compendium** |
| Bundle ID / package name | `org.callerscompendium.compendiumApp` (same on both platforms) |
| Release version | Ask beta status and base `X.Y.Z`; use `vX.Y.Z-beta` for beta or `vX.Y.Z` for stable, with Flutter `X.Y.Z` |
| Price | **Free** |
| In-app purchases / subscriptions | **None** |
| Ads | **None** |
| Developer / seller | Isaac Banner (individual) |
| Support email | compendium@contra.dance |
| Support / marketing site | <https://callerscompendium.com/> |
| Source & issues | <https://github.com/ibanner56/CallersCompendium> |
| Privacy policy URL | <https://callerscompendium.com/privacy/> (published from `site/privacy/index.html`, which is authoritative; [`privacy-policy.md`](privacy-policy.md) is its hand-kept mirror) |
| License | AGPL-3.0-only (source-available) |
| Data collection | Selected Other User Content via optional Device Sync, not linked to you, used for App Functionality when the user opts in. |
| Network use | User-initiated imports (Caller's Box, ContraDB, JSON) over HTTPS; published-collection browsing/imports from a developer-hosted catalog; opt-in update check (off by default); calendar import from an address the user gives, on request or (opt-in, off by default) once at startup; opt-in Device Sync for selected shareable content |
| Age rating | Suitable for everyone (no objectionable content) |
| Primary category | Productivity (secondary: Reference / Tools) |

## Shared prerequisites (do these once, they serve both stores)

These are the things needed **regardless** of store. Knock them out first.

- [x] **A publishable privacy policy at a stable public URL.** Both stores block
  submission without one. **Published** at
  <https://callerscompendium.com/privacy/> (page lives at
  `site/privacy/index.html`; [`privacy-policy.md`](privacy-policy.md) mirrors its content).
  Use that URL in both consoles. The `site/` folder publishes to GitHub Pages, so
  the page ships automatically on the next Pages deploy.
- [ ] **Final store listing text**, localized to at least English. Draft is in
  [`listing-copy.md`](listing-copy.md). If the app's new base-language set is
  ready, plan to add matching **localized listings** later (both stores let you
  add locales incrementally — you do **not** need them for the first beta).
- [ ] **Screenshots on real devices, at the sizes each store demands.** Every
  set for both stores is retaken from v1.0.0, because the app's look changed
  after the earlier sets; tick this once the new sets are uploaded. What to
  capture, in order, is the
  [shot list](listing-copy.md#screenshot-shot-list). Capture on:
  - iPhone (a 6.3" class device; 6.9" is optional) and iPad (13" class) — Apple
    requires at least one set per device family you support
    ([sizes](app-store.md#screenshot-sizes-apple-current)).
  - A phone and a 7"/10" tablet for Play (Play wants phone shots and encourages
    tablet shots since we support tablets).
  Tip: run the app on the OS **Simulator/Emulator** at the exact device size to
  get pixel-perfect frames without owning every device.
- [ ] **A 512×512 (Play) and 1024×1024 (Apple) app icon** with no alpha/rounded
  corners baked in. Confirm the existing `AppIcon.appiconset` / `mipmap` icons
  export cleanly at these sizes.
- [x] **A feature graphic (1024×500 PNG/JPG)** for Google Play — Play requires
  this; Apple does not. Done (the Play checklist, section 3).
- [ ] **Decide the developer/publisher identity shown publicly.** Apple shows the
  legal entity/individual name; Play shows a developer name + (for the account
  type) verified contact details. See the account-type note below.
- [x] **Resolve the AGPL-vs-App-Store licensing question** (below) before the
  first Apple submission. **Done:** the store-distribution exception is in
  [`LICENSE-EXCEPTION.md`](../../../LICENSE-EXCEPTION.md) (#534).

## Two policy landmines to resolve before you submit

First-time publishers rarely see these coming; both apply to us specifically.

### 1. AGPL-3.0-only vs. the Apple App Store terms

Apple's standard licensed-application EULA imposes usage restrictions (e.g.
limiting use to a number of Apple devices you own/control) that are **additional
restrictions** the GPL/AGPL forbid a distributor from adding. This is the same
conflict that led to the well-known VLC / GPL App Store disputes. It does **not**
block us, but the **copyright holder must act**:

- Because Isaac is the project's copyright holder, the cleanest fix is to **add
  an explicit "App Store distribution" exception / additional permission** to the
  project's license grant (a short clause allowing distribution through
  Apple's App Store under Apple's terms, notwithstanding the AGPL's
  anti-additional-restriction clause), **or** dual-license the store builds.
- If any third party holds copyright in bundled code, get their sign-off too.
- Google Play does **not** have the same conflict, but keep the app's source link
  and license visible in the listing regardless.

**Resolved:** the copyright holder took the first route, an additional
permission under AGPL §7 for managed-marketplace distribution, in
[`LICENSE-EXCEPTION.md`](../../../LICENSE-EXCEPTION.md) (#534). (Not legal
advice — confirm the exact wording you're comfortable with.)

### 2. Export compliance

`app/ios/Runner/Info.plist` declares `ITSAppUsesNonExemptEncryption = false`,
because Caller's Compendium is a plain local-first app that uses only
standard/exempt cryptography. Since 23 December 2026 the maintainer is taking
advice on whether HTTPS and RC4, below, change that answer. Until then it stands.

What the app uses:

- **HTTPS:** the update check and downloads, published collections, imports and
  Device Sync. The TLS library is Flutter's own copy of BoringSSL, on iOS too,
  not the operating system's.
- **Signatures, checked only (Ed25519, `cryptography` package):** the update
  manifest and the published-collection catalog.
- **SHA-256 checksums:** exported backups, downloaded updates and published
  collections.
- **SHA-256 to compare or name things:** Device Sync records, events in a
  calendar feed, a dance's wording of the user's own figures, the app's tables
  of matching figures, and a sync ID against the marker older versions stored.
- **HMAC-SHA256:** a salted digest of a calendar feed's address, kept on the
  programs imported from it so that a later import can recognize the feed
  without the address being stored on them.
- **PBKDF2 (HMAC-SHA256):** a one-way verifier of each sync ID a device has used,
  so that it can recognize that ID later.
- **RC4, decrypting only (`mdb_reader` package):** the header of a Dance
  Organiser (Access) file being imported. That format scrambles it with one
  fixed, published key. The app never encrypts with it, and refuses a database
  that is really encrypted.

Apart from HTTPS and RC4, these check signatures, authenticate or hash, and fall
under the EAR's digital-signature/exempt provisions. Only HTTPS keeps data
confidential, while it travels. The app also draws secure random numbers for IDs
and salts, and the package that writes PDFs hashes a document ID.

> **History:** an earlier beta shipped an optional passphrase-encrypted backup
> (Argon2id + XChaCha20-Poly1305/AES-GCM). That confidentiality feature was
> **removed** in favor of the plain-JSON + SHA-256 checksum backup (see
> issue #536), which returns the app to the
> export-compliance-exempt state — no encryption-usage declaration, no annual
> BIS self-classification report, no `Info.plist` change needed.

- **If confidentiality crypto is ever reintroduced,** re-evaluate this
  declaration: the honest answer to "does your app use encryption?" would
  become **yes** (likely still exemption-qualifying, but it must be declared),
  and you may owe an annual self-classification report to the U.S. BIS. Do the
  same review for Google Play (it asks indirectly via the US export-law
  acknowledgement at publish time).

This aligns with our security posture: don't hand-wave a compliance question just
because the app is local-first.

## The realistic timeline / phase order

Because of the account rules, the two stores have **different critical paths**.
Don't assume "open beta" is one click on either.

```mermaid
flowchart TD
    A[Shared prereqs: privacy policy, screenshots, listing copy, licensing + export decisions] --> B[Apple track]
    A --> C[Google Play track]

    B --> B1[Apple Developer Program active - done]
    B1 --> B2[Fill App Store Connect metadata + App Privacy]
    B2 --> B3[Upload build - CI already does this]
    B3 --> B4[TestFlight internal - already live]
    B4 --> B5[Create external group + Beta App Review - done]
    B5 --> B6[Enable public link = OPEN BETA - live]
    B6 --> B7[Full App Review -> public App Store - live]

    C --> C1[Create + verify Play Console account - done]
    C1 --> C2[Build signed .aab - CI does this]
    C2 --> C3[Complete listing + Data safety + content rating + target audience - done]
    C3 --> C4[Closed test: 12+ testers, 14 continuous days - REQUIRED for new personal accounts - in progress]
    C4 --> C5[Apply for production access]
    C5 --> C6[Open testing = OPEN BETA]
    C6 --> C7[Later: promote to production -> public Play Store]
```

**The single biggest surprise:** on a **new personal Google Play account**, you
cannot jump straight to open testing (public beta). Google requires a **closed
test with at least 12 testers who stay opted-in for 14 continuous days** before
it unlocks open testing / production. Our 12 testers are recruited and
their 14 days run from 2026-12-08 to 2026-12-22; the Play checklist has
[the dates and the exact flow](google-play.md#5b-closed-testing-the-mandatory-gate--gate-new-long-pole).

Apple has no equivalent tester-count gate: once your first external build passes
**Beta App Review**, you can flip on the public TestFlight link immediately.

## Glossary (store jargon, plain-language)

- **App Store Connect (ASC)** — Apple's web console for managing your app,
  builds, TestFlight, and the store listing.
- **TestFlight** — Apple's beta-distribution system. **Internal** testing = up to
  100 people on your team, no review. **External** testing = up to 10,000 people,
  needs Beta App Review, can use a **public link** anyone can tap to join. "Open
  beta" on iOS = external testing with a public link.
- **Beta App Review** — a lighter review Apple runs on the *first* external
  TestFlight build (and occasionally later ones). Not the same as full App Review.
- **App Review** — the full review that gates a public App Store release.
- **App Privacy ("nutrition label")** — the data-practices disclosure on your
  App Store listing. The submitted disclosure is **"Data Not Linked to You"**:
  **User Content → Other User Content**, used for **App Functionality**. It
  describes the selected content that the opt-in Device Sync transfers.
- **Play Console** — Google's web console (the counterpart to ASC).
- **Testing tracks (Play)** — **Internal** (≤100 testers, instant), **Closed**
  (named testers/lists), **Open** (anyone can join = public beta), **Production**
  (public store). New personal accounts must clear closed testing first.
- **Data safety (Play)** — Google's data-practices form (counterpart to Apple's
  App Privacy). The answer declares the Device Sync transfer (other
  user-generated content, optional); do not copy Apple's disclosure into Play
  without checking Play's then-current definitions.
- **Content / age rating** — a questionnaire (Apple's own; Google uses **IARC**)
  that yields an age label. Ours comes out "everyone / 4+".
- **`.aab` (Android App Bundle)** — the upload format Play requires (Play generates
  per-device APKs from it). Different from the `.apk` we sideload today.
- **AAB signing / Play App Signing** — Google holds the app signing key; you sign
  the upload with an **upload key**. We already have an upload keystore for the
  APK; the same one works as the Play upload key.
- **SKU** — an internal product code you pick. Apple record already uses
  `CallersCompendiumApp`.
