# Caller's Compendium

[![Latest release](https://img.shields.io/github/v/release/ibanner56/CallersCompendium?sort=semver)](https://github.com/ibanner56/CallersCompendium/releases)
[![License: AGPL-3.0-only](https://img.shields.io/badge/license-AGPL--3.0--only-blue)](LICENSE)
![Platforms](https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20Windows%20%7C%20Android%20%7C%20iOS-lightgrey)  
[![CI](https://github.com/ibanner56/CallersCompendium/actions/workflows/ci.yml/badge.svg)](https://github.com/ibanner56/CallersCompendium/actions/workflows/ci.yml)
[![Made with Flutter](https://img.shields.io/badge/Made%20with-Flutter-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

**Caller's Compendium** is a free, open-source, local-first dance organizer for
contra, English country and square dance callers. Keep your collection of dances, plan programs for your
events, and call from a large-print, stage-ready view — on your computer,
tablet, or phone, with or without an internet connection.

**[Website](https://callerscompendium.com/)** ·
**[Download](#get-the-app)** ·
**[User Guide](docs/user/README.md)** ·
**[Feedback](#feedback-and-testing)**

## Features

- **Collection** — Contra, English country and square dances with structured
  figures. Search by title, author or the moves themselves: "a chain, then a
  swing, in B2".
- **Programs** — Build, print and share set lists, with a matrix that shows your
  evening's variety at a glance.
- **Perform mode** — Large print, high contrast, and a screen that stays awake
  while you call.
- **Dialect** — Your role names and your wording for the moves, switchable per
  gig.
- **Imports** — The Caller's Box, ContraDB, Caller's Companion, spreadsheets,
  text files and QR codes.
- **Private by design** — Works offline, with no account, analytics or tracking
  ([privacy policy](https://callerscompendium.com/privacy/)).
- **Yours to keep** — Back up everything to one file, or try Device Sync
  *(experimental, opt-in)* across your own devices.
- **Accessible** — Screen-reader and keyboard support, large text and high contrast.
- **Six languages** — English, German, French, Japanese, Danish and Dutch.

The [User Guide](docs/user/README.md) covers all of it, and ships inside the app.

## Get the app

Caller's Compendium is out of beta: version 1.0, the first stable release,
arrived in December 2026, and new versions ship regularly.

| Platform | How to get it |
|---|---|
| iPhone and iPad | [App Store](https://apps.apple.com/app/callers-compendium/id6792240018) |
| Android | Signed `.apk` from the [Releases page](https://github.com/ibanner56/CallersCompendium/releases), or the Google Play closed test ([how to join](docs/user/installation.md#join-the-google-play-closed-test)) |
| macOS (Intel and Apple silicon) | Signed and notarized `.dmg` or `.zip` from the Releases page |
| Windows (x64) | Code-signed installer or portable `.zip` from the Releases page |
| Linux (x64; glibc 2.35 or newer, such as Ubuntu 22.04 or later) | AppImage or `.tar.gz` from the Releases page |

On the Releases page, choose the release marked **Latest** and expand its
**Assets**. The [Installation guide](docs/user/installation.md) covers which file
to choose, the first launch, and staying up to date.

## Documentation

| For | Start here |
|---|---|
| Callers using the app | [User Guide](docs/user/README.md) — also inside the app and on the [website](https://callerscompendium.com/guide/) |
| Callers trying betas early | [Beta guide](docs/beta/beta-guide.md) and [test charter](docs/beta/test-charter.md) |
| Contributors | [CONTRIBUTING.md](CONTRIBUTING.md) and the [developer docs map](docs/dev/README.md) |
| What's planned | [Roadmap](docs/ROADMAP.md) |
| Architecture decisions | [docs/adr/](docs/adr/) — for example, the choice of Flutter in [ADR-001](docs/adr/001-application-stack.md) |
| Designs | [docs/design/](docs/design/) — domain model, figure taxonomy, dialect, storage, imports, sync, and UX |
| Research | [docs/research/](docs/research/) — including the [accessibility baseline](docs/research/accessibility-baseline.md) |
| Security | [SECURITY.md](SECURITY.md) — how to report a vulnerability |

## Feedback and testing

If you call dances, your feedback shapes what comes next. It is always
voluntary: the app collects nothing automatically.

- **Report a problem or suggest an idea** from the
  [issue chooser](https://github.com/ibanner56/CallersCompendium/issues/new/choose),
  which offers **Bug report**, **Feature request**, and **General feedback**
  forms.
- **Ask a question or start a conversation** in
  [Discussions](https://github.com/ibanner56/CallersCompendium/discussions).
- **Prefer email?** Write to
  [compendium@contra.dance](mailto:compendium@contra.dance).
- **Want new versions early?** Each new minor version has a beta before its
  stable release. Join through [TestFlight](https://testflight.apple.com/join/REgW311w)
  on iPhone and iPad, or the public
  [Google Group](https://groups.google.com/g/callers-compendium) on Android
  ([steps](docs/user/installation.md#join-the-google-play-closed-test)). For a
  computer, or an Android `.apk`, download a release marked **Pre-release**. The
  [Beta guide](docs/beta/beta-guide.md) has the details.

## Contributing

Contributions are welcome — from callers and dancers as much as from developers.
Documentation fixes, dance-notation expertise, translations, and bug reports are
all valuable. Start with [CONTRIBUTING.md](CONTRIBUTING.md) and please read the
[Code of Conduct](CODE_OF_CONDUCT.md).

## Supporting

This project is made available free-of-charge (free of a kind, the birds and the frees, Staying Alive by the Free-Gees, etc.) under the GNU Affero General Public License, because the developer does not believe in putting financial barriers between aspiring callers and accessible calling resources[^1] and because Open Source Software has always been the one true path forward in the modern digital era. 

Maybe that means something to you, maybe you're just reading this because you like Isaac Banner rants (I don't understand why, but I'm glad you're here). Either way, if you like what this project is doing and you'd like to support it, you can do so by sharing it with other callers in your local community. As of right now, this project is not accepting donations or sponsorship, but I appreciate the thought and maybe you can buy me a coffee sometime.

## Choreography and Copyright

>“Social dances, simple routines, and other uncopyrightable movements are not ‘choreographic works’ under Section 102(a)(4) of the Copyright Act. As such, they cannot be registered, even if they contain a substantial amount of original, creative expression … Examples of social dance include the following:
>  - Ballroom dances. 
>  - Folk dances. 
>  - Line dances. 
>  - Square dances. 
>  - Swing dances. 
>  - Break dances.
> 
>"Choreographic works are compositions that are intended to be performed by skilled dancers, typically for the enjoyment of an audience. By contrast, social dances are intended to be performed by members of the general public …
>Given the express language in the House and Senate Reports concerning the meaning of the term ‘choreographic works’ and given the absence of any limitation on the public performance right with respect to dance, the Office has concluded that social dances do not constitute copyrightable subject matter under Section 102(a)(4) of the Copyright Act.”  
–	*Chapter 800, section 805.5, Compendium of U.S. Copyright Office Practices, Third Edition*

All dances made available for download and import into Caller's Compendium are offered rights-free and without license. If this ruffles your feathers and you'd prefer that a particular dance or a subset of dances were not available for access to users of this application, feel free to reach out to the developer and we promise to at least have a respectful, nuanced conversation about the issue.[^2]

## Acknowledgements

This project draws on prior work from:  
[Caller's Companion](http://callerscompanion.com/) (Will Loving),  
[ContraDB](https://github.com/contradb/contra) (David Morse, AGPL-3.0), and  
[The Caller's Box](https://www.ibiblio.org/contradance/thecallersbox/)
(Chris Page & Michael Dyck).

## License

[AGPL-3.0-only](LICENSE), with an [additional permission](LICENSE-EXCEPTION.md) that
allows Caller's Compendium to be distributed through managed application
marketplaces (Apple's App Store, Google Play, and comparable stores) under those
stores' required terms — while the source stays fully AGPL-3.0-only and every user
keeps their rights to it.

Code we ported from other projects keeps their licenses; the notices are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

[^1]: Barriers tending to, y'know, get in the way and keep people out of things, rather than welcoming and supporting them.
[^2]: But we don't necessarily promise to do anything about it.
