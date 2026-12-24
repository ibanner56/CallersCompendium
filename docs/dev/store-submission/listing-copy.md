# Store listing copy & form answers (drafts)

Everything you paste into App Store Connect and the Play Console, drafted for
**Caller's Compendium** and ready to review/tweak. Character limits are noted so
you don't overflow a field. Wording is deliberately accurate about what the
app does and does **not** do (no accounts, no analytics; content leaves the
device only through optional, off-by-default Device Sync) so it survives review.
Device Sync ships in every build, so the data-practice sections below declare
its transfer; the live store answers are updated by the maintainer from this
file.

> These are **drafts for your review**, not final marketing. Adjust voice to
> taste; keep the factual claims (offline, no telemetry, free, open-source) intact
> because the store forms and reviewers are checked against them.

---

## Names & short text

| Field | Store | Limit | Draft |
|-------|-------|-------|-------|
| App name | Both | 30 | `Caller's Compendium` |
| Subtitle | Apple | 30 | `Organize & call dances` |
| Short description | Play | 80 | `A local-first organizer for dance callers—catalog, program, and perform.` |
| Promotional text | Apple | 170 | `Bring your dances across from Dance Organiser, share a dance as a QR code, and start from free published collections. Open source, offline, no account.` |

`Caller's Compendium` = 19 chars. `Organize & call dances` = 22. `The caller's notebook` = 21. The short
description above is 72 chars. Verify counts in the console before saving.

## Keywords (Apple only)

Apple keywords are a single 100-character comma-separated field. **Do not** repeat
words already in the app name/subtitle (they're indexed automatically). No spaces
between terms (spaces waste characters):

```
contra,dance,caller,calling,square,ecd,program,setlist,choreography,folk,barn,perform,swing
```

(91 characters — trim a term if the console counts it over 100.)

Google Play has **no** keyword field; Play ranks on the descriptions, so the full
description below front-loads the important terms naturally.

## Full description (both stores)

Apple "Description" and Play "Full description" both allow up to 4000 chars. The
text below is about 3.1k chars and works verbatim for both. (Apple doesn't render
Markdown; Play renders minimal formatting — the plain bullets below are fine for
both.)

```
Caller's Compendium is a free, open-source, local-first organizer for contra,
English country and square dance callers. Catalog your dances, build programs for
your gigs, and call from a large-print, stage-ready view — all on your own
device, fully offline, with nothing to sign in to. Your collection stays on your
phone or tablet, apart from optional Device Sync and your device's own backup.

Built by a caller, for callers.

COLLECTION
- Catalog dances with structured, searchable figures.
- Search by title, author, type, formation, level, or even the figures
  themselves ("chain then swing in B2") — plus your own custom fields.

PROGRAMS
- Build set lists for an event, with alternates and free-text slots.
- See the shape of your evening with a programming matrix computed from the
  choreography itself.
- Build a program from a plain title list or straight from a ContraDB event.
- Duplicate a good set to reuse it.

PERFORM MODE
- A large-print, high-contrast, stage-ready calling view.
- Keeps the screen awake, with edge-reachable navigation for a dim hall.
- Tap-tempo visual metronome and screen-reader-friendly figure rendering.

YOUR TERMS (DIALECT)
- Role-neutral by default (Larks/Robins, with Leads/Follows ready to pick).
- Rename roles, substitute moves and dancer terms, flag discouraged terms —
  applied over a standard vocabulary so search always works and data stays
  portable. Create and quick-switch named dialects per gig.

IMPORTS
- Moving from Dance Organiser or Caller's Companion? Bring your library
  across: your dances, plus Dance Organiser's events and Caller's Companion's
  sets as programs.
- Bring dances in from The Caller's Box and ContraDB, or from a Caller's
  Compendium file, a spreadsheet or a text file — through a review-and-commit
  queue you can undo.
- Start from published collections: free, signed sets of dances you can browse
  and import, each dance marked with the collection it came from.
- Import your gigs from your online calendar as draft programs.

SHARE
- Show a dance as a QR code; another caller scans it and the dance opens
  ready to import. The code is read on the phone, and nothing is uploaded.
- Send a dance or a whole program as a file, or print it.

YOUR DATA STAYS YOURS
- Local-first: your collection lives on your device, and cataloging, building
  programs and calling all work offline. Only online searches and imports, the
  update check and Device Sync use the network. No account, no telemetry,
  nothing collected automatically.
- Device Sync is experimental, disabled by default and opt-in only. Once you
  turn it on and connect a store, it syncs automatically; the store is anonymous
  and can be shared across your devices or with other callers using the app.
- Export a full backup to a single human-readable file (with a built-in
  integrity checksum) and restore it anywhere.

Accessibility is a first-class goal: large type, high contrast, low-vision fonts,
and screen-reader support throughout.

Free and open source (AGPL-3.0-only). Source and issues:
https://github.com/ibanner56/CallersCompendium
```

## Categories

| Store | Primary | Secondary |
|-------|---------|-----------|
| Apple App Store | Productivity | Reference |
| Google Play | Productivity | (Play uses one category; "Tools" is an acceptable alt) |

## "What's new" / release notes

For a beta build, reuse this per release; keep it tester-focused. Source of truth is
[`app/CHANGELOG.md`](../../../app/CHANGELOG.md).

```
Thanks for testing Caller's Compendium! This build adds new Perform and analysis
tools, richer ContraDB and browser-share importing, and quality-of-life polish
across browsing, editing, and sharing. Your collection stays on your device,
apart from optional Device Sync and your device's own backup — no account, no
telemetry. Please send feedback from within TestFlight / Play, or on
GitHub. Tell us your device, the version, and what you were doing.
```

For the 1.0 release on Play open testing (Apple shows no "What's new" on an
app's first App Store version):

```
Caller's Compendium 1.0. This release gives English country dances a tempo,
mirror figures and many more figures read from imports, and contra and square
dances more of theirs. Recent betas added Dance Organiser imports, dance codes
you can show and scan, and gigs imported from your calendar. Your collection
stays on your device, apart from optional Device Sync and your device's own
backup — no account, no telemetry.
```

## TestFlight "Test Information" (Apple, external testing)

- **Beta app description:**
  ```
  Caller's Compendium is a free, offline organizer for contra, English country
  and square dance callers: catalog dances, build programs, and call from a
  large-print Perform mode. This
  beta is for real callers to use it at real gigs and tell us what breaks. No
  account or sign-in; the core features work offline. Optional: try an import
  (Collection > Import dances, then paste a ContraDB dance link) to exercise a
  network feature.
  ```
- **Feedback email:** compendium@contra.dance
- **Marketing URL:** https://callerscompendium.com/
- **Privacy Policy URL:** https://callerscompendium.com/privacy/
- **What to test:** Collection search, building a Program and viewing the matrix,
  Perform mode at a real dance, switching Dialect, and importing from a source.

---

## App Privacy (Apple)

Set in App Store Connect → App Privacy. Device Sync can transfer content, so
**"Data Not Collected" is not the right answer** for a Sync-capable build.
Expected result: **Data collected, not linked to you, not used for tracking.**
The same answer is declared in the app's privacy manifest,
`app/ios/Runner/PrivacyInfo.xcprivacy` (`NSPrivacyCollectedDataTypes`); keep the
two in step.

- [ ] **"Do you or your third-party partners collect data from this app?"** →
  **Yes.**
- [ ] **Data type:** **User Content → Other User Content.** This is the
  choreography, programs, tags and shareable settings that optional Device Sync
  transfers to the configured sync service (default endpoint
  `https://athenaeum.callerscompendium.com/`, run by the project). Mirrors
  `site/privacy/index.html` §1.
  - **Purpose:** App Functionality only.
  - **Linked to the user's identity?** **No** (no account; anonymous sync store).
  - **Used for tracking?** **No.**
  - Optional and **off by default**: nothing is sent until the user turns on
    Device Sync and connects a store. Once connected, passes run automatically
    after local changes and at app start (Wi-Fi only by default).
- Rationale to keep on file: the app is local-first. Apart from Device Sync it
  makes only **user-initiated** network requests (imports the user chooses to
  run), an **opt-in, off-by-default** update check, and an **opt-in,
  off-by-default** calendar import at startup (it reads only the calendar
  address the user gave); those are not used to
  collect data about the user. There is no analytics/tracking SDK and no
  advertising identifier is used. A photo taken with **Take a photo** (iOS,
  #2328) or **Scan a dance code** (iOS, #2336) is read on the device and
  deleted; it never leaves the device, so it
  is not collected data and adds no data type.
- Note: a build with Device Sync compiled out would answer "Data Not Collected".
  No such build exists today; do not use that answer for the shipped app.
- [ ] **Tracking:** the app does **not** track users across apps/sites → no
  `NSUserTrackingUsageDescription`, no ATT prompt.

> Honesty check: imports, the update check and the calendar import contact
> third-party or public
> servers, and Device Sync contacts the sync service. Keep the rationale above
> handy in case a reviewer asks; the declared data type is only what Device Sync
> sends.

## Data safety (Google Play)

Set in Play Console → App content → Data safety. Device Sync can transfer
content, so **"No data collected" / "No data shared" is not the right answer**
for a Sync-capable build.

- [ ] **Does your app collect or share any of the required user data types?** →
  **Yes.**
- [ ] **Data type:** **App activity → Other user-generated content** (the
  choreography, programs, tags and shareable settings that optional Device Sync
  transfers; mirrors `site/privacy/index.html` §1).
  - **Collected or shared?** Collected (sent to the project's sync service by
    default). Not shared with third parties.
  - **Optional?** Yes — users can choose whether to enable Device Sync, which is
    **off by default**.
  - **Purpose:** App functionality.
  - **Linked to identity?** No account or identity is involved.
- [ ] **Is all user data encrypted in transit?** → Yes. The default sync
  endpoint and imports use HTTPS; a user-entered sync endpoint must be HTTPS
  except plain-HTTP `localhost`/`127.0.0.1`, which never leaves the device.
- [ ] **Do you provide a way for users to request data deletion?** → Yes:
  disabling Device Sync and deleting the sync store requests removal from the
  service (see `site/privacy/index.html` §7); all local data is under the user's
  control via backup/restore and in-app delete.
- Rationale to keep on file (same as Apple): local-first, no analytics, no ads, no
  accounts; a photo taken with **Scan a dance code** (#2336) is processed only
  on the device and deleted once read, so it is not collected and adds no data
  type; imports, the opt-in update check and the opt-in startup calendar
  import do not send personal user data to
  the developer. A build with Device Sync compiled out would answer "No data
  collected"; none exists today.
- [ ] **Advertising ID:** declare the app does **not** use an advertising ID, and
  confirm no dependency adds the `AD_ID` permission.

## Age & content rating

Answer these truthfully in **both** questionnaires (Apple's own; Google's IARC).
Expected outcome: **Apple 4+ / Google "Everyone."**

### Apple's questionnaire

Apple replaced its questionnaire in 2025 (App Store Connect → App Information →
Age Ratings; [definitions](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/)).
The tiers are now 4+, 9+, 13+, 16+ and 18+. The answers below follow from what
the app does at v1.0.0, in the order Apple's page lists the questions.

| Section | Question | Answer |
|---------|----------|--------|
| In-app controls | Parental Controls | No |
| In-app controls | Age Assurance | No |
| Capabilities | Unrestricted Web Access | **No** — the app only fetches specific import URLs the user explicitly provides (or a chosen source's endpoint), over HTTPS, and does not render arbitrary web pages; it is **not** a general web browser. Requests pass an SSRF guard that requires HTTPS and blocks localhost/LAN/reserved addresses. The Caller's Box and ContraDB import sources are further restricted to a fixed host allowlist (`ibiblio.org`/`www.ibiblio.org` under the `/contradance/thecallersbox/` mirror prefix for Caller's Box; `contradb.com`/`www.contradb.com` for ContraDB — #621, #667, #766); the generic Caller's-Compendium-JSON-file import source and the calendar import still accept any public DNS host the user supplies, through the same guard, by design: a user's own self-hosted JSON export, and the user's own calendar's iCal address. Outside that guard: published collections and the update check fetch fixed, signed files from the project's own hosts (`analect.callerscompendium.com`, `callerscompendium.com`), and Device Sync talks only to the sync server the user connects to (the project's default or their own), over HTTPS, or plain HTTP to exactly `localhost`/`127.0.0.1` |
| Capabilities | User-Generated Content | **No** — Apple means the *broad distribution* of users' content. Sharing here is by file, QR code or print, and a Device Sync store is reachable by whoever has its sync phrase and readable by whoever runs the sync server; there is no public feed or directory |
| Capabilities | Social Media | No |
| Capabilities | Social Media Disabled for Users Under 13 | No — there is no social media to disable |
| Capabilities | Messaging and Chat | No |
| Capabilities | Shared Location | **No** — the app never reads the device's location. A venue a caller types into a program is an event's address, not a person's location |
| Capabilities | Advertising | No |
| Mature themes | Profanity or Crude Humor | None |
| Mature themes | Horror/Fear Themes | None |
| Mature themes | Alcohol, Tobacco, or Drug Use or References | None |
| Mature themes | Dating and Relationships | No |
| Medical or wellness | Medical or Treatment Information | None |
| Medical or wellness | Health or Wellness Topics | No |
| Sexuality or nudity | Mature or Suggestive Themes | None |
| Sexuality or nudity | Sexual Content or Nudity | None |
| Sexuality or nudity | Graphic Sexual Content and Nudity | None |
| Violence | Cartoon or Fantasy Violence | None |
| Violence | Realistic Violence | None |
| Violence | Prolonged Graphic or Sadistic Realistic Violence | None |
| Violence | Guns or Other Weapons | None |
| Chance-based activities | Gambling | No |
| Chance-based activities | Simulated Gambling | None |
| Chance-based activities | Contests | None |
| Chance-based activities | Loot Boxes | No |

**Shared Location** and **Dating and Relationships** were added on
2026-11-16. Apple requires both declarations by **2027-01-12**, and with any app
update before then ([Apple's notice](https://developer.apple.com/news/?id=yxkh08us)).

### Google's IARC questionnaire

| Question theme | Answer |
|----------------|--------|
| Violence, horror or fear | None |
| Sexual content, nudity, mature or suggestive themes | None |
| Profanity / crude humor | None |
| Alcohol, tobacco, drugs | None |
| Gambling / contests | None |
| Unrestricted web access / embedded browser | No — as for Apple, above |
| User-generated content shared publicly / social features | No — as for Apple, above; no messaging |
| Data collection for ads / tracking | None |
| Made primarily for children | No — a utility for adult callers |

## Reviewer notes (both stores)

Paste into Apple's **App Review Information → Notes** / TestFlight **Beta App
Review** notes and Play's **App access** section.

```
Caller's Compendium is an offline organizer/reference for contra, English
country and square dance callers.

- No account or login is required. Everything except online searches and
  imports, published collections, calendar import, the update check and Device
  Sync works offline from first launch; the app seeds one sample dance ("The
  Baby Rose") so the collection is never empty.
- On iPhone and iPad, the camera is requested only when the user taps Take a
  photo in Add figures from text (open a dance, then Add figure > Add figures
  from text...) or in Import (Settings > General > Import... > From a photo
  of text...), or Scan a dance code in Import. The photo is read on the
  device, to fill in the text of a dance or to open the dance a QR code
  holds, then deleted; it is never uploaded or saved
  to the photo library. The user can also choose an existing picture: From an
  image... in either of those two sheets (iPhone, iPad, Mac and Windows), or Dance
  code from a picture... in Import. On iPhone and iPad this opens the system
  photo picker, which passes the app only the picture chosen, without
  photo-library access; the picture is read on the device and never uploaded,
  and the app's copy is deleted once read. No other special device permissions
  are requested (no microphone, location, contacts, or photos). On Android,
  Scan a dance code opens the phone's own camera app, so no camera permission
  is declared (some camera apps may keep their own gallery copy; the app does
  not save one). Permissions are INTERNET and ACCESS_NETWORK_STATE (the latter
  added by the `connectivity_plus` plugin, used to honour the Wi-Fi-only sync
  setting), used for user-initiated imports, browsing or importing published
  collections, an opt-in (off by default) update check, an opt-in (off by
  default) calendar import at startup, and Device Sync when the user enables
  it.
- To exercise an import network feature: open Import (Collection > Import
  dances, or Settings > General > Import...), choose ContraDB as the source
  and paste a dance URL (e.g. https://contradb.com/dances/1), or choose The
  Caller's Box and enter a dance id, then review and commit. Nothing is
  uploaded — imports only fetch.
- Published collections: Settings > General > Published collections lists
  free, signed dance collections from the project's own server; pick one and
  import it. Each is checked against its signature before it is offered.
- Dance codes: open any dance, then its Export menu (the share icon; on a
  phone, under More actions) > Show code to show it as a QR code. On a second
  device, Import > Scan a dance code reads it and opens the dance for review.
  Both work offline.
- The Dance Organiser import reads a DanceOrg.mdb file from Colin Hume's
  Windows program. It needs that file on the device, so a reviewer without one
  can skip it; choosing any other file shows a message that it isn't a Dance
  Organiser database, or has no dances, and imports nothing.
- Device Sync is disabled by default. When a user enables it and connects a
  store, the app then syncs automatically, transferring configured application
  settings, choreography, and programming content to an anonymous sync store
  so the user can share it across devices or with other callers using the app.
  This data is used only for app functionality, is not linked to the user's
  identity, and does not require an account.
- The app has no analytics, advertising, or tracking telemetry.
- Free and open source (AGPL-3.0-only):
  https://github.com/ibanner56/CallersCompendium
```

## Assets checklist (recap)

| Asset | Apple | Google Play |
|-------|-------|-------------|
| App icon | 1024×1024 (no alpha) | 512×512 (32-bit PNG) |
| Feature graphic | — | 1024×500 (required) |
| Phone screenshots | 6.3" iPhone set (required); 6.9" optional | 2–8, 9:16 or 16:9 |
| Tablet screenshots | 13" iPad set (required, we support iPad) | 7" + 10" (recommended) |
| Promo video | Optional (App Preview) | Optional (YouTube URL) |
| Privacy policy URL | Required | Required |
| Support / marketing URL | Required / optional | Required / optional |

### Screenshot shot list

Both stores and every device use the same eight shots, in this order:

1. **Collection view**
2. **Dance search** — results for a search, with a filter chip showing
3. **Dance editor**
4. **Program view**
5. **Program editor** (the builder)
6. **Program matrix**
7. **Perform mode** — landscape on tablets
8. **Dialect editor**

Eight is Play's limit per device type, so a new shot has to replace one. Take
them from the tagged release build being submitted, with the debug banner off,
fictional programs and venues, no real venue contacts, and only dances we have
the right to show.
