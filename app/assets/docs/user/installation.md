# Installation

This guide helps you download Caller's Compendium and get it running on your
computer, tablet or phone. It covers any one-time security prompt your system
shows the first time you open the app, and how to keep the app up to date.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold**, like **Settings**, **Assets** and **Open**. File names
> and anything you type appear in `monospace`. The first time a dance term
> appears it links to [App terms](./glossary.md), so you can get a
> plain-language definition without losing your place.

## Before you start

Caller's Compendium is **local-first**: there's no account to create and nothing
to sign in to. Installing means downloading the right file for your device and
opening it, the same as any other app.

New versions come out regularly;
[Keeping the app up to date](#keeping-the-app-up-to-date) covers how you get them.

| Your device | Where to get it | What you download |
| --- | --- | --- |
| Linux (x64) | The Releases page | An AppImage or a `.tar.gz` archive |
| macOS (Intel and Apple silicon) | The Releases page | A `.dmg` disk image or a `.zip` archive |
| Windows (x64) | The Releases page | An installer (`.exe`) or a portable `.zip` |
| Android | Google Play (closed test), or the Releases page | Play installs it for you, or a `.apk` you install yourself |
| iPhone and iPad | The App Store, or TestFlight (open beta) | The store installs it for you |

Two things are worth knowing before you begin:

- **Each platform handles app signing differently.** The **macOS** build is
  signed with an Apple Developer ID and notarized, and the **Windows** build is
  code-signed, so both open like any other app. **Linux** builds are not signed,
  but Linux doesn't show a signing prompt. If your system does show a prompt,
  [The first-time security warning](#the-first-time-security-warning-explained)
  explains what to do.
- **Keep a backup habit.** Your work lives on your own device, so export a
  backup from time to time, and before you install a new version. You can do
  this any time from **Settings ▸ General ▸ Export a backup**; see
  [Backup & portability](./backup-portability.md).

### Find the download

The downloads for Linux, macOS, Windows and Android live on the project's
**Releases** page:
<https://github.com/ibanner56/CallersCompendium/releases>

1. Open the [Releases page](https://github.com/ibanner56/CallersCompendium/releases).
2. Choose the release marked **Latest**. A beta is marked **Pre-release** and
   may be listed above it.
3. Expand its **Assets** list to see the files you can download.

Each file is named `CallersCompendium-<version>-<platform>-<arch>`, so you can
tell at a glance which one is for you. For example, a name ending in
`-windows-x64.exe` is the Windows installer. The sections below say which file
to pick for your device.

You'll also see a few other files beside the app downloads:

- `SHA256SUMS` is optional. Use it if you'd like to double-check a download;
  see [Verify your download](#verify-your-download-optional).
- `beta.json`, `stable.json` and their `.sig` files are what the app reads when
  it checks for updates. You can ignore them.
- `sbom-<version>.cdx.json` is a technical list of what's inside the app. You
  can ignore it too.

## Install on Linux

There are two downloads for Linux (x64). Either one works.

**What you need:** a 64-bit Linux with glibc 2.35 or newer and the GTK 3
desktop libraries. Ubuntu 22.04, Debian 12, Fedora 36 and later releases of
each meet this, as do distributions based on them (such as Linux Mint 21). If
the app won't start and a terminal shows a message that a `GLIBC_` version was
"not found", your system is older than this.

- **AppImage** (`...-linux-x64.AppImage`): a single file. It uses the system
  libraries above rather than carrying its own.
  1. Download the AppImage.
  2. Mark it as runnable. In your file manager, open the file's
     **Properties**, find the permissions, and allow it to run as a program. If
     you're comfortable with a terminal, `chmod +x` on the file does the same
     thing.
  3. Open the AppImage to start the app.
- **Archive** (`...-linux-x64.tar.gz`): no setup needed.
  1. Extract the archive to a folder you like.
  2. Open `compendium_app` inside that folder.
  3. Optional: to add the app to your applications menu, copy
     `org.callerscompendium.compendiumApp.desktop` from that folder into
     `~/.local/share/applications/`, and `compendium_app.png` into
     `~/.local/share/icons/hicolor/512x512/apps/`. Then edit the copied
     `.desktop` file so its `Exec=` line gives the full path to
     `compendium_app` in the folder where you extracted it, keeping the `%f`
     at the end.
  4. Optional: so that double-clicking a `.ccshare` share file opens it in the
     app, do step 3, then copy `org.callerscompendium.compendiumApp.xml` from
     the folder into `~/.local/share/mime/packages/` and run
     `update-mime-database ~/.local/share/mime` and
     `update-desktop-database ~/.local/share/applications`.

Neither Linux download sets up the `.ccshare` file type by itself, because
neither has an installer. The AppImage carries the file type inside it, so an
AppImage integration tool such as AppImageLauncher may register it when it adds
the app to your menu, but that depends on the tool. Without it, open share
files from **Settings ▸ General ▸ Import…**, or run the AppImage with the
file's path (see [Open a shared program someone sent you](./imports.md#open-a-shared-program-someone-sent-you)).

> **AppImage won't open?** The AppImage needs a `fusermount` (or `fusermount3`)
> program, which some recent distributions don't install by default. If you see
> "No suitable fusermount binary found on the $PATH", install your
> distribution's `fuse3` package (`fuse3` on Debian, Ubuntu and Fedora). You can
> also run it without FUSE by typing
> `./CallersCompendium-*.AppImage --appimage-extract-and-run` in a terminal, or
> use the archive instead.

## Install on macOS

macOS has one universal download that runs on both Intel and Apple silicon
Macs, on macOS 10.15 or later.

- **Disk image** (`...-macos-universal.dmg`): the usual way.
  1. Open the downloaded `.dmg`. A window opens with the app on the left and
     your **Applications** folder on the right.
  2. Drag the Caller's Compendium app onto the **Applications** folder,
     following the arrow.
  3. Open the app from **Applications**. Because the macOS build is signed and
     notarized, it opens normally. You may see a single confirmation the first
     time.
- **Archive** (`...-macos-universal.zip`): unzip it, move the app into your
  **Applications** folder, then open it the same way.

### If the app says it may not be installed

If you open the app straight from the disk image window, it shows a notice that
it may not be installed. The disk image can't be ejected while the app is open,
and the app is gone once it is. Quit the app, drag it to **Applications**, and
open it from there; the notice stops appearing.

The notice means the app is running from a read-only location. That is usually
the disk image, but macOS may also run a freshly downloaded app from a
temporary read-only location of its own, even when the app is already in
**Applications**. If you see the notice and the app is already there, you can
dismiss it: it hides until the next time you open the app. Quitting and
opening the app again is fine. Moving or copying it into **Applications** in
Finder may help, but may not make the notice go away.

## Install on Windows

There are two downloads for Windows (x64).

- **Installer** (`...-windows-x64.exe`): a normal setup program.
  1. Open the downloaded `.exe`.
  2. If you see a blue **Windows protected your PC** prompt, follow
     [The first-time security warning](#the-first-time-security-warning-explained)
     below.
  3. Follow the installer, then open Caller's Compendium from your Start menu.

  The installer also registers `.ccshare` share files, so double-clicking one
  opens it in the app's import review. Uninstalling removes that again.
- **Portable copy** (`...-windows-x64.zip`): no installer needed.
  1. Unzip the folder somewhere convenient.
  2. Open `compendium_app.exe` inside that folder to run it.

  The portable copy doesn't register `.ccshare` files. Open them from
  **Settings ▸ General ▸ Import…** instead.

## Install on Android

There are two ways to get Caller's Compendium on Android. You only need one.

- **Google Play (closed testing).** The app is in a **closed test** on the
  Google Play Store. It installs and updates like any Play app, so it's the
  most convenient option, and each tester helps prepare the app for wider
  release on Google Play. Anyone can take part by joining our public Google
  Group. **Your membership is tied to your Google account, so the group's owner
  and managers can see the email address you join with** (see below). If you'd
  rather not share it, the direct download works just as well.
- **Direct download** (`...-android-universal.apk`). One file works on all
  supported phones and tablets. You install it yourself (sometimes called
  *sideloading*), and you don't need a Google account or a place in the
  testing group.

### Join the Google Play closed test

Use the same Google account for every step: the one you use for the Play Store
on your Android device.

1. **Join the testing group.** Open the
   [Caller's Compendium Google Group](https://groups.google.com/g/callers-compendium),
   sign in, and choose **Join group**. The list of members is visible only to
   the group's owner and managers.
2. **Become a tester.** Open the
   [testing page](https://play.google.com/apps/testing/org.callerscompendium.compendiumApp)
   and accept the invitation. This works only after you've joined the group.
3. **Install the app.** Follow the download link on the testing page, or open the
   [Play Store page](https://play.google.com/store/apps/details?id=org.callerscompendium.compendiumApp)
   on your device. From then on, Play keeps the app up to date for you.

If a page says the app isn't found or isn't available, check that you're signed
in with the account you used to join the group, and that you've done steps 1 and
2 in order. If you've only just joined, wait a little and try again. Searching
the Play Store won't find the app while it's in closed testing, so use the links
above.

### Install the .apk directly

1. Download the `.apk` to your device.
2. Open it. Android may say it needs permission to **install unknown apps** for
   whatever you opened it with, such as your browser or file manager. This is
   expected for an app installed outside the Play Store.
3. Allow installing from that app, then continue.
4. Finish the install and open Caller's Compendium.

> **Pick one route and stay with it.** The Play Store build and the direct
> `.apk` are signed with **different keys**, so you can't have both at once, and
> you can't upgrade from one to the other in place: installing
> the Play version won't replace a sideloaded `.apk` (or the other way round),
> and your data doesn't carry across on its own. If you ever need to switch, do
> it deliberately:
>
> 1. In the app you have, export a backup (**Settings ▸ General ▸ Export a
>    backup**).
> 2. Uninstall that app.
> 3. Install the other one.
> 4. Restore from the backup (**Settings ▸ General ▸ Restore from a backup**).
>
> Choosing one route from the start avoids all of this.

> **Have a copy of version `0.1.0-beta.1` on Android?** That build uses a
> different internal app identifier, so a newer build installs *beside* it
> rather than replacing it, and your data does **not** carry over on its own.
> Move across the same way: export a backup from the old app, uninstall it,
> install the current `.apk`, then restore from that backup.

## Install on iPhone and iPad

The iPhone and iPad app is on the **App Store**, rather than the Releases page,
and it's free. It runs on iOS or iPadOS 15 or later.

1. Open [Caller's Compendium on the App Store](https://apps.apple.com/app/callers-compendium/id6792240018)
   on your device.
2. Download it as you would any other app.

### Try betas through TestFlight

To try new versions early, join the **open beta** in **TestFlight**, Apple's app
for beta testing. Anyone can join, no invitation needed.

1. Install **TestFlight** from the App Store if you don't have it.
2. Open the public join link on your device:
   <https://testflight.apple.com/join/REgW311w>
3. Accept in TestFlight and install Caller's Compendium from there.

A device holds one copy of the app, from either the App Store or TestFlight.
Export a backup before you switch from one to the other. If you're leaving the
beta, wait until the App Store has the version you're using or a newer one: an
older version may not be able to open your library.

## The first-time security warning, explained

Most people won't see a warning at all: the **macOS** build is signed and
notarized, the **Windows** build is code-signed, and iPhone and iPad copies
come from the App Store or TestFlight. If a prompt does appear, nothing is
wrong with the download.

- **Windows.** Windows SmartScreen can still show a blue **Windows protected
  your PC** prompt, most often for a newly released version it hasn't seen
  widely yet. Choose **More info**, then choose **Run anyway**.
- **Linux.** Linux builds are not code-signed, but Linux doesn't show a signing
  prompt. Make sure the AppImage is marked as runnable (see
  [Install on Linux](#install-on-linux)), or use the `.tar.gz` archive instead.

## Verify your download (optional)

This step is for readers who like to double-check a download. It's entirely
optional, and most callers can skip it.

The `SHA256SUMS` file in the release **Assets** lists an expected *checksum* (a
long fingerprint, unique to each file) for each download. Work out the checksum
of the file you downloaded and compare it with the matching line in
`SHA256SUMS`. If they match, your download arrived intact.

| System | Command to type in a terminal |
| --- | --- |
| Linux | `sha256sum` followed by the file name |
| macOS | `shasum -a 256` followed by the file name |
| Windows (PowerShell) | `Get-FileHash` followed by the file name |

## Keeping the app up to date

Caller's Compendium can tell you when a newer version is out, and it never
updates behind your back: you always choose. The controls are in **Settings ▸
Updates**, and the [Settings guide](./settings.md#updates) lists each one.

How you installed the app decides how it updates:

| How you installed it | How it updates |
| --- | --- |
| Google Play, or the App Store or TestFlight on iPhone and iPad | The store updates it for you |
| Windows installer, Linux AppImage, or macOS `.dmg` or `.zip` | The app can download and verify the update, then open it (on Linux, show it in your file manager) for you to finish |
| Android `.apk` from the Releases page | The app tells you about the update and links to the release |
| Windows `.zip` or Linux `.tar.gz` (a portable copy) | The app tells you about the update and links to the new archive |

### Check for a new version

1. Open **Settings ▸ Updates**.
2. **Beta channel** is off by default, so you hear about stable releases only.
   Turn it on if you also want to try betas. If you turned it on earlier, it
   stays on until you turn it off.
3. Choose **Check for updates**. The line under it shows the version you're on
   and whether a newer one is available. If the app can't check, for example
   because you're offline, it says so in that line.
4. Optional: turn on **Check automatically** to have the app check each time it
   starts. It is off by default.

You can also watch the
[Releases page](https://github.com/ibanner56/CallersCompendium/releases) and
download a new version the same way you did the first time.

An update check downloads a small version file over a secure connection and
nothing else. No information about you, your device or how you use the app is
sent.

### Install an update on a computer

When the app finds an update, a banner tells you, with **View release** to read
what's new. On a computer installed with the Windows installer, the Linux
AppImage or either macOS download, choose **Download & install** on the banner,
or **Download & install update** in **Settings ▸ Updates**. The app downloads
the new version, checks that it is complete and unchanged, and then:

- **macOS:** asks where to save the disk image first. Once it is verified, the
  app asks **Ready to update?** Choose **Update now** to open the disk image and
  close the app, then drag the new app into **Applications** to replace the old
  one. Choose **Not now** to keep working, and use **Update and restart** on the
  banner or in **Settings ▸ Updates** when you're ready.
- **Windows:** starts the installer, which closes and replaces the copy you
  have.
- **Linux:** shows the verified AppImage in your file manager for you to run
  yourself. The app never runs it for you. The download sits in your system's
  temporary folder, and the app clears update downloads there once they are a
  week old, so move the AppImage somewhere permanent, such as your home folder,
  before then.

The app never replaces itself in place. If the download fails, the message
says why, such as your connection or a full disk; fix that and try again.
**View release** is always there if you'd rather download the update yourself.

### Update a phone, tablet or portable copy

- **App Store, TestFlight, Google Play:** the store updates the app, so
  **Settings ▸ Updates** says **Updates come from your app store** and has no
  **Check for updates** or **Beta channel**.
- **Android `.apk`:** the banner's **View release** opens the release. Download
  the new `.apk` and open it, as when you first installed it; it replaces the
  copy you have and keeps your data.
- **Portable copy** (the Windows `.zip` or the Linux `.tar.gz`): **Settings ▸
  Updates** shows **Portable copy: download the new archive**. Choose it to open
  the release, then download and unpack the new archive in place of the old
  one. The app doesn't run an installer for a portable copy, because that would
  put a second copy on your computer and leave this one as it was.

### When a version reaches its end of support

Now and then a version of the app reaches the end of its support. If an update
check finds an end-of-support date for your version, a banner tells you the
date to update by, and **Settings ▸ Updates** shows it under **End of support**.
**Get update** opens the newer release, or the store for a store copy
(TestFlight for an iPhone or iPad beta).
**Dismiss** hides the banner until you next open the app. A store copy looks for
this date only when **Check automatically** is on.

## Where to go next

You're ready to open the app and start calling.

- **New here?** The [Getting started guide](./getting-started.md) walks you
  through your first launch, a tour of the app, and adding your first
  [dance](./glossary.md#dance).
- **Bringing your dances along?** [Imports & migration](./imports.md) covers
  bringing dances in from archives, spreadsheets and Caller's Companion, and
  [Backup & portability](./backup-portability.md) covers moving your whole
  library onto this device.
- **Hit a snag?** The [FAQ & troubleshooting guide](./faq.md) has fixes for the
  most common bumps.
- **Not sure what a word means?** [App terms](./glossary.md) has plain
  definitions for every term used across these guides.
