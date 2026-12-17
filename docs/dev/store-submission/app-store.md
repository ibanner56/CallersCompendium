# Apple App Store & TestFlight — submission checklist

Goal: take **Caller's Compendium** into **open beta on iOS/iPadOS** — which on
Apple means **TestFlight external testing with a public join link** — and lay the
groundwork for a later public App Store release.

Read [`README.md`](README.md) first for the shared prerequisites and the two
policy landmines (AGPL-vs-App-Store, export compliance). Paste-ready listing text
and form answers are in [`listing-copy.md`](listing-copy.md).

> **Where we already are.** The Apple Developer Program membership is active, the
> App Store Connect app record exists (SKU `CallersCompendiumApp`, bundle id
> `org.callerscompendium.compendiumApp`), and CI already archives, signs, and
> uploads a build to **TestFlight internal testing** on every `v*` tag
> (see [`../releasing.md`](../releasing.md#ios-testflight-via-app-store-connect-api)).
> So a lot of Section 0–2 below is **confirm, not do**. **Section 4 (external
> testing + Beta App Review) is also done** — TestFlight external testing passed
> Beta App Review and the public link is live:
> <https://testflight.apple.com/join/REgW311w>. Section 5 (the path to a public
> App Store listing) is the remaining new work.

Legend: **[Gate]** = must pass before you can move on. **[Confirm]** = likely
already true, verify it. **[One-time]** = account/setup step you do once.

---

## 0. Accounts & identity — [mostly One-time, Confirm]

- [x] **[Confirm]** You can sign in to <https://appstoreconnect.apple.com> with the
  Apple ID that owns the membership, and the **Apple Developer Program** is
  active (not expired — it renews yearly at $99).
- [x] **[Confirm]** Your role is **Account Holder**, **Admin**, or **App Manager**.
  Only these roles can enable TestFlight public links and submit for review.
- [x] **[Confirm]** The **App Store Connect API key** used by CI has the **App
  Manager** role (Developer role can build/sign but cannot upload). This is the
  `APPLE_API_KEY_*` secret set already used by the release pipeline.
- [x] **[One-time]** Under **Business** in App Store Connect, confirm the
  **Agreements** are all "Active." The **Free Apps** (Paid Apps not needed) legal
  agreement must be accepted or *nothing* can go to external testing or the store.
  A first-time account often has this pending — check it early.

## 1. The app record & bundle — [Confirm]

- [x] **[Confirm]** App record exists in ASC: name **Caller's Compendium**, bundle
  id `org.callerscompendium.compendiumApp`, SKU `CallersCompendiumApp`.
- [x] **[Confirm]** Bundle id in the record matches `app/ios/Runner.xcodeproj`
  (`PRODUCT_BUNDLE_IDENTIFIER`) and the manifest — all `org.callerscompendium.compendiumApp`.
- [x] **[Confirm]** Primary language set (English). You can add localized listings
  later once the base-language set ships.
- [x] **[Confirm]** Platform availability includes **iPhone and iPad** (we support
  both — the `UISupportedInterfaceOrientations~ipad` keys and iPad screenshots
  matter here).

## 2. Build upload & signing — [Confirm]

- [x] **[Confirm]** A build has landed in **ASC → TestFlight → iOS builds**.
  CI uploads it via `xcrun altool --upload-app` on a real `v*` tag (a
  `workflow_dispatch` builds+signs but does **not** upload). Cut a bare beta tag
  such as `vX.Y.Z-beta`
  and confirm the build appears and finishes **processing**.
- [x] **[Confirm]** CI manually signs the export with the configured Apple
  Distribution certificate and app/Share Extension provisioning profiles.
- [x] **[Confirm]** CI's tag-derived `CFBundleVersion` is unique. It uses the
  bounded SemVer core plus a channel bit (beta below stable for the same core);
  TestFlight rejects duplicates.
- [x] **[Gate]** **Export compliance.** `Info.plist` sets
  `ITSAppUsesNonExemptEncryption = false`, so ASC skips the per-build
  "Missing Compliance" prompt. This is the honest answer: the app uses only
  exempt cryptography (Ed25519 update signatures + SHA-256 backup integrity
  checksum — no confidentiality encryption; see [`README.md`](README.md) →
  export compliance). Only revisit if confidentiality crypto is ever
  reintroduced — then update `Info.plist` and be ready to file the annual
  self-classification, **before** external testing, not after.

## 3. Store listing metadata (needed for review, even for beta) — [Gate]

Even TestFlight external testing pulls from the app record's metadata, and you'll
need all of this for the eventual public release. Fill these in ASC → your app →
**App Information** and the version's **App Store** tab. All text is drafted in
[`listing-copy.md`](listing-copy.md).

- [x] **[Gate]** **App name** (30 chars max): "Caller's Compendium".
- [x] **[Gate]** **Subtitle** (30 chars max): see draft.
- [x] **[Gate]** **Privacy Policy URL** — required. Publish
  [`privacy-policy.md`](privacy-policy.md) first and paste its URL.
- [x] **[Gate]** **Category** — Primary: **Productivity**; Secondary: **Reference**.
- [x] **[Gate]** **Promotional text** + **Description** + **Keywords** — from draft.
- [x] **[Gate]** **Support URL** and **Marketing URL** — from the app-facts table.
- [x] **[Gate]** **Copyright** — "© 2026 Isaac Banner".
- [ ] **[Gate]** **Screenshots** at the required device sizes (see below). Missing
  screenshots block both external testing metadata and App Review.
- [x] **[Gate]** **App Privacy** ("nutrition label") completed as **Data Not
  Linked to You → User Content → Other User Content → Used for App
  Functionality** — answers in
  [`listing-copy.md`](listing-copy.md#app-privacy-apple). This discloses the
  selected content that the opt-in Device Sync transfers; it is not "Data Not
  Collected".
- [x] **[Gate]** **Age rating** questionnaire completed → expected **4+**. Answers
  in [`listing-copy.md`](listing-copy.md#age--content-rating).
- [x] **[Confirm]** **Sign-in not required** to review the app (there is no login).
  Note this in the review notes so a reviewer isn't blocked.

### Screenshot sizes (Apple, current)

You must upload at least one screenshot set for **each device family you ship**.
The 1.0 iPhone 6.9" and iPad 13" sets are captured, flattened to RGB, in
[`tools/store-screenshots/captures/`](../../../tools/store-screenshots/README.md);
the boxes below tick when they are uploaded.

- [ ] **iPhone** — a **6.9-inch** display set (e.g. iPhone 16 Pro Max class); one
  6.9" set now satisfies the iPhone requirement. 1320×2868 or 2868×1320.
- [ ] **iPad** — a **13-inch** display set (iPad Pro 12.9"/13" class):
  2064×2752 or 2752×2064 (or the 2048×2732 legacy size).
- Capture 3–10 shots per set from **Perform mode, Collection (search), Programs
  (matrix), Dialect, and Imports**. Use the Simulator at the exact device to get
  pixel-perfect frames.

## 4. Open beta = TestFlight external testing — [done]

Internal testing (≤100 teammates, instant) is already live. "Open beta" is
**external testing**, which adds Beta App Review and unlocks a **public link**.

- [x] **[Gate]** In **ASC → TestFlight → Test Information**, fill the **beta app
  description**, **feedback email** (compendium@contra.dance), **marketing URL**, and
  **privacy policy URL**. This is required before any external testing.
- [x] **[Gate]** Provide **Beta App Review information**: what to test, how to
  reach every feature without an account, and demo steps. Reuse the review notes
  in [`listing-copy.md`](listing-copy.md#reviewer-notes-both-stores).
- [x] Create an **External Testers** group: TestFlight → Groups → **+**. Name it
  e.g. "Public Beta – Callers".
- [x] Assign the processed **build** to that group.
- [x] **[Gate]** Submit the build for **Beta App Review** (happens automatically
  when you add the first build to an external group). Typical turnaround < 24h.
  A build stays usable for external testing for **90 days** from upload — plan to
  push fresh betas before expiry.
- [x] After approval, in the group's settings **Enable Public Link** and (optionally)
  cap the tester count (max 10,000). Copy the link.
- [x] **[Confirm]** Test the public link on a device that has the **TestFlight**
  app installed — tapping the link should offer to install the beta with no
  UDID/email needed.
- [x] Publish the link where callers will find it — the beta guide, the project
  site, and Discussions. The public link is
  <https://testflight.apple.com/join/REgW311w>.
  [`docs/beta/beta-guide.md`](../../beta/beta-guide.md), the README's iOS
  install note, the beta issue template, and the site now point to it instead of
  "invited testers via TestFlight."
- [ ] **[Optional]** Turn on **automatic distribution** so each new CI-uploaded
  build (after any required review) reaches external testers without manual steps.

### Common Beta App Review rejections to pre-empt

- [x] **Broken/placeholder content** — make sure the seeded "Baby Rose" dance and
  all tabs work on a clean install.
- [ ] **Reviewer can't reach a feature** — spell out that everything works offline and
  login-free; give steps to trigger an import (paste a ContraDB link) so a
  network feature is demonstrable. The others are user-started or off by
  default: published collections, the update check, the calendar import and
  Device Sync.
- [ ] **Privacy string / permission mismatch** — the one runtime permission is
  the **camera** (#2328): **Take a photo** in **Add figures from text**, and
  **Scan a dance code** in **Import…** (#2336), open the system camera through
  `image_picker`, and `NSCameraUsageDescription` in
  `app/ios/Runner/Info.plist` says why. The prompt appears the first time a
  user taps either, never at launch. The photo is read on the device
  and deleted, so the App Privacy answers do not change
  ([`listing-copy.md`](listing-copy.md#app-privacy-apple)).
  `NSPhotoLibraryUsageDescription` is there too, although the app never asks
  for the photo library: **From an image…** and **Dance code from a
  picture…** open the system photo picker (PHPicker, through `image_picker`),
  which runs outside the app, shows no prompt, and hands the app only the
  photo chosen. `image_picker` links the Photos API, and App Store
  review rejects a binary that links it without the string. Confirm no other
  prompt is triggered (no mic/location/contacts/photo library); if a plugin
  adds one, add the matching `Info.plist` purpose string or the build is
  rejected. Both strings are translated for every other language in
  `CFBundleLocalizations`, in `app/ios/Runner/<language>.lproj/InfoPlist.strings`;
  change the wording there too when it changes in `Info.plist`.
  `app/test/photo_capture_test.dart` fails if either string is removed, or if
  a language's translation is missing or still English. On a Mac running the
  iPad app, **Take a photo** or **Scan a dance code** finds no camera and the
  plugin shows its own "Camera not available" alert; keep that in mind
  before offering the iPad app on Apple silicon Macs. A dance's QR code can
  also be read by the system **Camera** app: it opens the app through the
  `ccdance` URL scheme in `Info.plist` (#2335), which needs no permission and no
  review note.
- [x] **Support URL / privacy URL must resolve** — dead links are an easy reject.
- [x] **Missing privacy manifest (ITMS-91053)** — App Store Connect refuses a
  build whose own code uses a *required-reason API* without declaring it. Both
  shipped targets carry one: `app/ios/Runner/PrivacyInfo.xcprivacy` (UserDefaults
  `1C8F.1` for the App Group suite, file timestamps `C617.1` for the share queue
  in the App Group container, and the Device Sync data type below) and
  `app/ios/ShareExtension/PrivacyInfo.xcprivacy` (file timestamps `C617.1`).
  `tools/ci/check_ios_privacy_manifest.py` fails CI when either target's Swift
  starts using a category its manifest does not declare, or when a manifest
  drops out of its target's Resources phase. Plugins declare their own use in
  their own manifests; this one covers only the app's code.

## 5. Path to the public App Store (after beta) — [later]

Open beta does not require full App Review; the public store does. When ready:

- [x] Resolve the **AGPL-vs-App-Store licensing** decision (README landmine #1) —
  done: the store-distribution exception is in
  [`LICENSE-EXCEPTION.md`](../../../LICENSE-EXCEPTION.md) (#534).
- [ ] In the version's **App Store** tab, set **"Version Release"** (manual or
  automatic) and complete any remaining metadata.
- [ ] Answer **"Sign-in required?" = No**, **"Uses IDFA / advertising?" = No**.
- [ ] Complete the **App Review Information** (contact, notes, no demo account
  needed).
- [ ] Click **Add for Review → Submit**. Full App Review typically takes 1–3 days.
- [ ] Watch for review messages in ASC; respond in Resolution Center if asked.
- [ ] On approval, choose your **release** (immediate, scheduled, or manual).

## 6. Post-submission monitoring — [ongoing]

- [ ] Watch **ASC → TestFlight → Feedback** and crash reports (testers can send
  screenshots + notes from within TestFlight).
- [ ] Keep builds fresh (90-day TestFlight expiry).
- [ ] Keep the privacy policy URL and support URL alive.
- [ ] When you bump the app version, re-check the App Privacy answers still hold
  and continue to describe the features actually available in that build. The
  collected-data entry in `app/ios/Runner/PrivacyInfo.xcprivacy`
  (`NSPrivacyCollectedDataTypeOtherUserContent`, not linked, not tracking, App
  Functionality) mirrors those answers; change both together.

---

## Quick reference — Apple facts for this app

| Thing | Value |
|-------|-------|
| Console | App Store Connect — <https://appstoreconnect.apple.com> |
| Bundle id | `org.callerscompendium.compendiumApp` |
| SKU | `CallersCompendiumApp` |
| Program | Apple Developer Program ($99/yr, active) |
| Upload path | CI: unsigned `xcodebuild archive`, manually signed `xcodebuild -exportArchive`, then `xcrun altool --upload-app` on a release tag |
| Signing | Manual export with the Apple Distribution certificate and app/Share Extension provisioning profiles; the App Store Connect API key (App Manager role) is used only by the TestFlight upload |
| Export compliance | `ITSAppUsesNonExemptEncryption=false` — exempt (signatures + SHA-256 checksum only, no confidentiality crypto) |
| Open beta = | TestFlight **external** testing + **public link** — **live**: <https://testflight.apple.com/join/REgW311w> |
| Internal testers | ≤100, no review (already live) |
| External testers | ≤10,000, Beta App Review, public link |
| Build validity | 90 days per build for testing |
