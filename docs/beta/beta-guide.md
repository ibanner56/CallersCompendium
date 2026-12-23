# Caller's Compendium Beta Guide

**Caller's Compendium is out of beta.** Version 1.0, the first stable release,
came out in December 2026, and most callers should simply
[install the stable version](../user/installation.md). This guide is for callers
who'd like to try each new version *before* its stable release and help make it
better. It explains how to join, what to expect, and how to send feedback that
actually helps. You don't need to know anything about code to take part.

> **The short version:** install a beta, use it for real — catalogue dances,
> build a program, and call from **Perform mode** at an actual gig — then tell us
> what worked and what got in your way. Your feedback is always voluntary, and you
> decide exactly what you share. Feedback on the stable version is just as
> welcome, through [the same channels](#how-to-give-feedback).

## What the beta is

Each new minor version, such as 1.1, has a beta before its stable release. The
beta is how we make sure a new version holds up everywhere callers work — at a
noisy hall, on a tablet propped on a music stand, the night before a gig —
before everyone gets it. Small fixes to a stable version, such as 1.0.1, go
straight out without one. Between betas, the newest version is the stable one.

Taking part doesn't mean extra work. You call dances the way you already do,
with the app in the mix, and tell us how it went.

## What to test

A beta contains the whole app, not only what's new. Try the parts you rely on:

- **Collection** — catalogue dances with structured, searchable figures, and
  search by title, author, formation, level, or even the figures themselves.
- **Programs** — build set lists for an event, with alternates and free-text
  slots, plus a **matrix** that shows the shape and variety of your evening.
- **Perform mode** — a large-print, high-contrast, stage-ready calling view with
  the screen kept awake and edge-reachable navigation.
- **Dialect** — put the app in your own words: role names (it ships
  **Larks/Robins** by default, with **Leads/Follows** ready to pick) and move
  wording, switchable on the fly.
- **Imports** — bring dances in from **The Caller's Box**, **ContraDB**,
  **Caller's Companion**, a **Caller's Compendium** file, a spreadsheet, or a
  text file of dances you typed up, through a review-and-commit queue.
- **Backup & restore** — save your whole collection to a single file and load it
  back (see [Your data is safe](#your-data-is-safe) below).
- **Device Sync** *(experimental)* — keep your library in step across your own
  devices. It is off until you turn it on, under **Settings › Device Sync**; see
  the [Device Sync guide](../user/device-sync.md).

## What to expect

- **Betas reach phones and tablets through test channels.** iPhone and iPad betas
  come through the **TestFlight open beta** — join with a public link, no
  invitation needed — while the released version is on the
  [App Store](https://apps.apple.com/app/callers-compendium/id6792240018).
  Android is in a **Google Play closed test**, which anyone can join through a
  public Google Group, alongside the direct `.apk` download. [How to install](#how-to-install) covers each platform.
- **You may find bugs.** Finding them is what the beta is for — when you do,
  please tell us (see [How to give feedback](#how-to-give-feedback)).

## Your data is safe

Caller's Compendium is **local-first**: your collection lives on your own device,
the app works fully offline, and there is nothing to sign in to. Because of that,
you are in control of your data, and the app gives you a built-in safety net so a
beta build never has to feel risky.

Open **Settings → General** and you will find:

- **Export a backup** — saves your entire collection, programs, custom fields,
  dialects, themes, and settings to a single file you can keep somewhere safe or
  copy to another device.
- **Restore from a backup** — loads a backup file back into the app.
- **Backup reminder** — an optional nudge (weekly or monthly) so you do not forget.

A good habit: **export a backup before you try something new or update
the app**, and keep that file somewhere outside the app (a cloud drive, a USB stick,
an email to yourself). If anything ever goes sideways, you can restore in a few
steps. The [Backup & portability guide](../user/backup-portability.md) covers this
in more depth.

## How to join

1. Read this guide and skim the [test charter](./test-charter.md) so you know the
   kinds of things we are hoping you will try.
2. **On iPhone or iPad?** Skip the form and join straight away with the public
   TestFlight link: <https://testflight.apple.com/join/REgW311w>. No signup, no
   invitation, no personal details needed.
3. **On Android?** Skip the form and join the **Google Play closed test**
   yourself, using the Google account you use for the Play Store. First join the
   [Caller's Compendium Google Group](https://groups.google.com/g/callers-compendium),
   then accept the invitation on the
   [testing page](https://play.google.com/apps/testing/org.callerscompendium.compendiumApp),
   then install the app from its
   [Play Store page](https://play.google.com/store/apps/details?id=org.callerscompendium.compendiumApp).
   The group's owner and managers can see the email address you join with; other
   members can't. The
   [Installation guide](../user/installation.md#join-the-google-play-closed-test)
   has the full steps and what to do if a link doesn't work. Prefer not to share
   an address? Install the `.apk` from a release marked **Pre-release** instead.
4. **On Linux, macOS or Windows?** Install a release marked **Pre-release** from
   the Releases page (below); there is nothing to join.
5. Whatever you use, you're welcome to tell us which platforms you call on with
   the **[Join the beta](https://github.com/ibanner56/CallersCompendium/issues/new?template=beta_signup.yml)**
   form. It's optional and needs a free GitHub account. **The signup issue is
   public,** so please leave personal details out of it. You can also email
   [compendium@contra.dance](mailto:compendium@contra.dance), or just say
   hello in
   [GitHub Discussions](https://github.com/ibanner56/CallersCompendium/discussions)
   if you'd rather start with a conversation.
6. Install the app (below) and start using it for your real dances.

You can step back at any time, and you never have to share anything you would
rather keep private.

## How to install

Builds for Linux, macOS, Windows, and Android are on the
[Releases page](https://github.com/ibanner56/CallersCompendium/releases), where a
beta is marked **Pre-release** and the stable version **Latest**. The
[Installation guide](../user/installation.md) walks through each platform. The
macOS build is signed and notarized and the Windows build is code-signed, so
both open like any other app.

- **Android:** join the **Google Play closed test** (see
  [How to join](#how-to-join)), which installs and updates like any Play app and
  helps prepare the app for wider release on Google Play,
  or install the signed **`.apk`** directly. The two are signed with different
  keys, so [pick one route and stay with it](../user/installation.md#install-on-android).
- **iPhone and iPad:** betas are delivered through **TestFlight**, and it's an
  **open beta** — join straight from the public link, no invitation needed:
  <https://testflight.apple.com/join/REgW311w>. See
  [How to join](#how-to-join).
- **Staying up to date:** **Beta channel** in **Settings › Updates** is off by
  default, so the app tells you about stable releases only. Turn it on to hear
  about betas too; if you turned it on earlier, it stays on until you turn it
  off. See
  [Keeping the app up to date](../user/installation.md#keeping-the-app-up-to-date).

Prefer to run from source, or want to help with the code? The
[Getting started section of CONTRIBUTING.md](../../CONTRIBUTING.md#getting-started)
walks through installing Flutter (via FVM) and running the app on desktop, an
emulator, or a connected phone. If you get stuck, ask in
[Discussions](https://github.com/ibanner56/CallersCompendium/discussions) and we
will help.

## How to give feedback

All feedback is voluntary and goes through GitHub, where it stays public and
searchable so others can benefit. Nothing is collected automatically — **the app
has no telemetry**, and it goes online only for things you start or turn on,
such as an import, an update check or Device Sync. You choose what to send and
when.

Pick the channel that fits:

- **Bug report** — something is broken or wrong? Use the **Bug report** form.
  Include your platform and, for anything notation-related, the dance's source so
  we can reproduce it.
- **General feedback** — after a dance or a session with the app, share what
  worked, what felt awkward, or a "why does it do *that*?" moment. These
  impressions are some of the most valuable feedback we get.
- **Ideas and open-ended talk** belong in
  [Discussions](https://github.com/ibanner56/CallersCompendium/discussions), where
  we can chat before anything becomes a formal request.

All of the issue forms live on the
[new-issue chooser](https://github.com/ibanner56/CallersCompendium/issues/new/choose):
**Bug report**, **Feature request**, **General feedback**, and **Join the beta**. Not sure which to pick? Start a
[Discussion](https://github.com/ibanner56/CallersCompendium/discussions) — we will
sort it out together. Once you file something, a maintainer sorts it using the
[triage rubric](./triage-rubric.md), so you can see how reports move from "just
arrived" to "fixed."

### What makes a report useful

You do not have to write a bug report like an engineer. A good report usually
answers:

- **What were you trying to do?** ("Build a program for a Saturday gig.")
- **What happened, and what did you expect instead?**
- **Where?** Which screen — **Collection**, **Programs**, **Perform**, or
  **Settings** — and on which device and platform.
- **Can you make it happen again?** Even "not sure" is helpful to know.
- For anything about a specific dance, the **source** (book, site, or an ID) so we
  can look at the original.

## A note on respect and privacy

This is a community project. We use role-neutral language by default and welcome
callers of every background and experience level. Your feedback, your dances, and
your details are yours: share what helps, keep back what does not, and know that
the app is not watching over your shoulder.

## Where to go next

- [Beta test charter](./test-charter.md) — concrete things to try, centered on
  calling a real dance.
- [Triage rubric](./triage-rubric.md) — how your feedback is sorted and tracked.
- [User guide home](../user/README.md) — everything about *using* the app.
- [Project README](../../README.md) — what the project is and how to support it.
