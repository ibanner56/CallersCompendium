# FAQ & troubleshooting

Quick answers to the questions that come up most, and fixes for the snags people
hit along the way. If your question isn't here, the guide it belongs to probably
has more — this page links out to each one.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold** — like **Settings**, **General**, and **Collection**. The
> first time a dance term appears it links to [App terms](./glossary.md), so
> you can get a plain-language definition without losing your place.

## The basics

### Do I need an account or an internet connection?

No account, and no connection for everyday use. Caller's Compendium is
*local-first*: your [collection](./glossary.md#collection),
[programs](./glossary.md#program), and settings live on your own device, and the
app works fully offline. It reaches the internet only when you ask it to — to
[import](./glossary.md#import) dances from an online source such as
[The Caller's Box](./glossary.md#the-callers-box) or
[ContraDB](./glossary.md#contradb) or your own calendar, to check for updates,
or to sync if you have turned on [Device Sync](./device-sync.md). The automatic
update check, the calendar import at startup and Device Sync are all off until
you turn them on.

### Where is my data stored?

On your device, in a single database file named `compendium.sqlite`:

- **Windows:** `%LOCALAPPDATA%\org.callerscompendium\Caller's Compendium` (type
  that into the File Explorer address bar). It is deliberately not in
  `Documents`, so OneDrive's folder backup does not sync a live database.
- **Linux:** `$XDG_DATA_HOME/org.callerscompendium.compendiumApp/` (by default
  `~/.local/share/org.callerscompendium.compendiumApp/`).
- **macOS:** `~/Library/Containers/org.callerscompendium.compendiumApp/Data/Documents`,
  inside the app's sandbox container. In Finder, choose **Go ▸ Go to Folder…**
  and paste the folder path.
- **Android and iOS:** the app's own documents folder, which you can't browse.

Earlier versions kept the file in your `Documents` folder on Windows and Linux
(on Linux without a Documents folder configured, that is your home folder). A
few Windows installs instead have it in the Roaming folder,
`%APPDATA%\org.callerscompendium\Caller's Compendium`. The first time you open
the app after updating, it moves your library (and the automatic safety copies
in its `db_backups` folder) to the location above and deletes the old copy only
after the new one is verified.

After the move, the app leaves a *folder* named `compendium.sqlite` where the
old file was, with a `README.txt` inside that says where your library went. An
older version (0.5.4 or earlier on Windows, 0.5.3 or earlier on Linux) does not
look in the new location and cannot open that folder as a library, so going back
to one stops on its startup error screen instead of opening. Your data is not
lost: it is still in the location above. Keep the folder while you might open an
older version. If you delete it, an older version starts a new, empty library in
`Documents`, and when you update again the app reports data in both places; move
the copy in `Documents` out of the way, as described below.

If the app finds data files in the new location *and* in an old one, or in more than
one old location (for example both `Documents` and the Roaming folder), or it
cannot finish the move (the disk is full, the folder is not writable, or another
program is using the file), it stops without changing anything and tells you.
When there is more than one copy, the screen lists each one's size and when it
last changed; the larger, more recently changed copy is usually your library.
Keep the copy you want, move the others out of the way, and reopen the app.

If there is no library in the new location yet and your `Documents` folder
can't be found (for example it is on a network folder or a drive letter that
isn't connected), the app also stops without creating anything, rather than
starting an empty library while yours may still be in `Documents`. Reconnect it
and reopen the app; if you have no `Documents` folder at all, create an empty
one. The app can only tell that the folder is missing: if `Documents` lives on
a drive that is mounted into an empty folder (common on Linux), make sure that
drive is connected before the first launch after updating.

Safety copies the app makes before updating the database go in a `db_backups`
folder beside it.

Nothing is uploaded anywhere unless you choose to turn on
[Device Sync](./device-sync.md) — an optional, experimental feature that
keeps your library in step across your own devices. It is off until you turn it
on. Because your library lives with you, *you* keep the safety copy; see
[Backup & portability](./backup-portability.md) for how.

### What does it cost? Is it really open source?

It's free and open source, licensed under **AGPL-3.0-only**. You'll find the version,
license, and a link to the source under **Settings ▸ About**.

### Which devices does it run on?

Desktop (Linux, macOS, Windows) and mobile (Android, iOS/iPadOS). On Linux it
needs glibc 2.35 or newer (Ubuntu 22.04, Debian 12, Fedora 36 or later). Desktop and
Android builds are on the [Releases page](https://github.com/ibanner56/CallersCompendium/releases),
and Android is also available through a Google Play closed test that
[anyone can join](./installation.md#join-the-google-play-closed-test). iPhone and iPad
users can get the app from the
[App Store](https://apps.apple.com/app/callers-compendium/id6792240018),
or try betas through the
[public TestFlight link](https://testflight.apple.com/join/REgW311w),
no invitation needed. See the
[Installation guide](./installation.md) for step-by-step instructions.

## Everyday tasks

### How do I move everything to a new phone or computer?

Export a backup on the old device, move the file across, and restore it on the
new one. It's a clean round trip — see
[Backup & portability](./backup-portability.md).

### How do I keep my phone and my laptop in step?

Turn on [Device Sync](./device-sync.md) on each device and connect them with
the same sync phrase. Your dances, programs and most settings then follow you
from one device to the other. It's an experimental feature, off until you turn
it on under **Settings ▸ Device Sync**. Sync is not a backup, so
keep exporting backup files too.

To move to a new device once, without keeping the old one in step, a backup file
is simpler: see
[How do I move everything to a new phone or computer?](#how-do-i-move-everything-to-a-new-phone-or-computer)

### Where are the experimental features?

Under **Settings ▸ Experimental**. Each one is off until you turn it on there:

- **Repertoire**: see
  [See your repertoire at a glance](./collection.md#see-your-repertoire-at-a-glance).
- **Dance validation** (**Check choreography**): see
  [Check a dance's choreography](./collection.md#check-a-dances-choreography).
- **Suggestions**: see
  [Let the app suggest the next dance](./programs.md#let-the-app-suggest-the-next-dance).
- **Event rules**: see
  [Check your program against your rules](./programs.md#check-your-program-against-your-rules).
- **Weekends and series**: see
  [Check a weekend or series](./programs.md#check-a-weekend-or-series).
- **Calling cards**: see [Print calling cards](./sharing.md#print-calling-cards).

**Developer options** sits at the end of the same page, with **Reset database**.

[Device Sync](./device-sync.md) is experimental too, but has a section of its
own: turn it on under **Settings ▸ Device Sync**.

### How do I change the role names (Larks/Robins, Leads/Follows, and so on)?

That's what a [dialect](./glossary.md#dialect) is for. Pick or build one under
**Settings ▸ Dialect**, and the app shows your words everywhere. See
[Dialect](./dialects.md).

### How do I fix a misspelled tag, author, or source everywhere at once?

Rename it once and every dance that uses it follows. Tags, authors, and sources
each have a manager under **Settings ▸ Collection ▸ Dances**. If two entries are
really the same — say an import spelled an author two ways — choose **Merge
into…** on one of them, and every dance that used either ends up with the one
you keep. A rename or merge offers **Undo**. See
[Settings](./settings.md#dances) and, for tags,
[Collection & search](./collection.md#group-by-category-a-dances-vibe).

### How do I make the text bigger for calling on stage?

[Perform mode](./glossary.md#perform-mode) sizes text to be read at arm's length.
Leave **Auto-size text to screen** on to fit each card to the screen. The
**Decrease text size** and **Increase text size** buttons step from the fitted
size for just that dance in the open Perform session. To change the shared
manual size remembered for next time, switch auto-size off first.
See [Perform mode](./perform.md#set-the-stage), and
[Accessibility](./accessibility.md) for more ways to adjust text, contrast, and
input.

### How do I share a single dance or a program?

Open the dance or program and use its share/export options — you can share as
text or export a PDF. A program also offers **Share program and dances**
(**Save program file…** on Linux), which
bundles the set list together with every dance it uses into one file — dances and
all, not just a list of titles. On a Mac, iPhone, iPad, Android device, or a Windows
computer where the app was installed with the installer, the recipient can
**open that file directly** (AirDrop, double-click, "Open with", or a share
intent), which takes them to the import review screen already loaded with it. On
Linux that works once the file type is set up (see
[Installing](./installation.md#install-on-linux)). Anywhere, they can import it
from **Settings ▸ General** by choosing **Import…**.
Either way nothing lands in their collection until they confirm. This is separate
from a full backup. See [Share, print & export](./sharing.md).

### Where can I read these guides on my phone at the gig?

They're already in the app. **Guide** sits in the navigation alongside
**Collection**, **Programs**, and **Settings** (and **Glossary**, if you have
turned it on), and it holds this whole set of guides, pictures included —
bundled in, so it works with no signal in a church hall. Links between guides
work there just as they do here, and you can select text to copy. To look
something up, choose **Find** at the top of a guide: it searches that guide's
text, or the headings of every guide (see
[Read these guides inside the app](./README.md#read-these-guides-inside-the-app)).

### How do I get updates?

If you installed from an app store (the App Store or TestFlight on iPhone and
iPad, or Google Play on Android), the store updates the app for you and the app
never offers an update. (With **Check automatically** on, it still warns you if
your version is reaching its end of support.)

Otherwise the app can check for a newer version itself. Open **Settings ▸
Updates** and choose **Check for updates** any time. On a computer it can
download and check the update, then hand it to you to finish installing, except
on a portable copy (the Windows zip or the Linux tar.gz), where it sends you to
the release to download the new archive. On an Android phone or tablet installed
from the Releases page, it links you to the download. The app only checks on its
own if you turn on **Check automatically**. Checks look for stable releases;
turn on the **Beta channel** switch if you also want to try betas. See
[Settings](./settings.md#updates).

## Troubleshooting

### The app shows "Couldn't prepare your library."

The app couldn't open or get your library ready at startup. Try, in order:

1. **Fix the likely cause, then choose Try again.** Try again reopens the database from
   scratch, so it works without relaunching the app once the cause is gone —
   for example, free some disk space, or make sure the folder holding the
   database (see [Where is my data stored?](#where-is-my-data-stored)) exists and
   is writable.
2. **Use Copy details** to copy the error type and its stack trace (the error's message is left out)
   if you want to report the problem. The stack trace can still contain file
   paths, so look it over before you share it. Then choose **Report a bug** to
   open the project's
   [Bug report form](https://github.com/ibanner56/CallersCompendium/issues/new?template=bug_report.yml)
   on GitHub and paste the details there, or, if you'd rather not use GitHub,
   email them to [compendium@contra.dance](mailto:compendium@contra.dance).
3. **Look at the diagnostics log.** The app also writes the failure to a
   `diagnostics/crash.log` file in its support folder, which is available even
   when the database can't be opened. Its location depends on your system:
   - **Windows:** `%APPDATA%\org.callerscompendium\Caller's Compendium\diagnostics\crash.log`.
     This is the *Roaming* folder, not the `%LOCALAPPDATA%` folder that holds
     your library. Type `%APPDATA%` into the File Explorer address bar and
     open the `org.callerscompendium` folder from there.
   - **macOS:** `~/Library/Containers/org.callerscompendium.compendiumApp/Data/Library/Application Support/org.callerscompendium.compendiumApp/diagnostics/crash.log`.
     In Finder, choose **Go ▸ Go to Folder…** and paste the folder path.
   - **Linux:** `~/.local/share/org.callerscompendium.compendiumApp/diagnostics/crash.log`
     (or under `$XDG_DATA_HOME` if you have set it).
   - **Android and iOS:** the log sits in the app's private storage, which you
     can't browse. Once the app opens again, use
     **Settings ▸ Diagnostics** to export it. If the app won't open, **Copy
     details** is what you can send.

   A scrubbed export of this log keeps the short, fixed descriptions of
   failed update downloads, online imports and published-collection downloads (for example,
   "timed out" or "HTTP 404"); the text of any other error message is left
   out.

Four startup screens have no Try again: newer data, data too old to open, a backup
that couldn't be made, and data that couldn't be moved. They offer **Copy
details** and, except on the data-too-old screen, a link to the Releases page.
Every startup error screen, these and "Couldn't prepare your library.", also
offers **Report a bug** and an email link, as above.
On Windows, macOS and Linux the data-too-old screen instead leads with a **Get**
button for the release that can update your data, with the two reset options
below it under **Start fresh instead**. Fix the cause, then close and reopen the
app; there is no button to check again.

On a phone or tablet, the data-too-old screen has no **Get** button, because
installing that release works differently there. It offers **Share a copy of
your data** instead; see
[My data is too old to open on my phone or tablet](#my-data-is-too-old-to-open-on-my-phone-or-tablet).

On Linux the database lives in the app's support folder whether or not your
machine has a `Documents` folder (for example, one without `xdg-user-dirs`); see
[Where is my data stored?](#where-is-my-data-stored).

### My data is too old to open on my phone or tablet

If you last opened your library with version 0.7.0 or earlier, this version
can't update it, and the app opens on a screen saying the data is too old to
open. On a computer you can install the older release that updates it. On a
phone or tablet you usually can't, so you take a copy to a computer instead.

**Don't uninstall or delete the app.** On Android, iPhone and iPad that deletes
your data. Android also won't install an older release over a newer one, nor
the GitHub `.apk` over the Play Store build.

On iPhone and iPad, if you use the TestFlight beta, you may not need a
computer. Open Caller's Compendium in TestFlight and look under **Previous
Builds** for the version the screen names. If it's listed, install it, open the
app once to let it update your data, then install the newest build again.
TestFlight offers earlier builds only for a limited time, so it may not be
there. If it isn't, or you got the app from the App Store, which has no earlier
versions to choose from, follow the steps below.

To update your data on a computer:

1. On the phone or tablet, choose **Share a copy of your data** and save the
   file somewhere you can reach from a computer, such as a cloud drive or an
   email to yourself. It's named `compendium-recovery-copy.sqlite`. It holds
   your whole library, venue contacts included, so keep it private. The app
   deletes its own copy the next time you share a file or open the app. It leaves
   out what has to stay on the device: unsaved edits, Device Sync settings and
   the app's own bookkeeping, and also any setting this version doesn't
   recognize, so you may have to choose a few settings again at the end. If you
   chose **Back up + reset**, its confirmation offers **Share a copy** too.
2. On a Windows, Mac or Linux computer, install the release the screen names
   (for example 0.10.0) from the
   [Releases page](https://github.com/ibanner56/CallersCompendium/releases).
   If that computer already has a Caller's Compendium library you want to
   keep, export a backup of it first.
3. Find the folder where that release keeps its data (see
   [Where is my data stored?](#where-is-my-data-stored)); if it isn't there
   yet, open the release once and close it. Move `compendium.sqlite`, and any
   `compendium.sqlite-wal` and `compendium.sqlite-shm` files beside it, out of
   that folder. Put the file from step 1 in their place and rename it
   `compendium.sqlite`.
4. Open the release. It updates your data. Check that your dances are there,
   then export a backup (**Settings ▸ General ▸ Export a backup**) and get the
   backup file to your phone or tablet.
5. On the phone or tablet, choose **Reset only** under **Start fresh
   instead**. The app opens on a new library with only its sample dance in it.
   Restore the backup from step 4, which replaces that library
   (**Settings ▸ General ▸ Restore from a backup**); see
   [Restore from a backup](./backup-portability.md#restore-from-a-backup).
6. On the computer, put back anything you moved in step 3 and install the
   current version again.

### Why can't I find a dance I imported?

A few things to check:

- **Clear your filters and search.** An active filter or leftover search text in
  [Collection & search](./collection.md) can hide dances that are really there.
  Reset them and look again.
- **Check the wording.** Your active [dialect](./glossary.md#dialect) changes how
  role names and [figures](./glossary.md#figure) read, so a dance may not look
  exactly like the words you searched for.
- **Confirm the import finished.** Imports *add* dances to your collection; if you
  didn't confirm the review step, nothing was added. Run it again from
  **Settings ▸ General ▸ Import…** — see [Imports & migration](./imports.md).
- **Sort by recently added.** Change the [collection](./glossary.md#collection)
  sort order to bring your newest dances to the top.

### I deleted a dance by accident — can I get it back?

Usually, yes. Deleted dances are kept for a while before they're removed
— by default **30 days** (adjustable under **Settings ▸ General ▸ Keep recently
deleted items for**). Within that window, on the **Collection** page open
**⋮ More actions ▸ Recently deleted** and choose **Restore** on the dance; see
[Restore a deleted dance](./collection.md#restore-a-deleted-dance). To avoid
slips in the first place, turn on **Confirm before delete** under
**Settings ▸ General**.

If a dance had already been shared to your other devices, a small record of the
deletion is kept after that window instead of being removed outright. It holds
no dance content, and it is what tells your other devices the dance was deleted
here rather than never received — without it, they would send it back.

### An imported dance reads differently than I expected.

That's almost always your [dialect](./glossary.md#dialect) at work — it rewords
role names and phrasing to match your style. You can switch how a dance reads
while it's open, or change your active dialect under **Settings ▸ Dialect**. See
[Dialect](./dialects.md).

### On-screen movement is distracting or uncomfortable.

Turn on **Reduce motion** under **Settings ▸ General** to dampen non-essential
animation. More comfort options are covered in [Accessibility](./accessibility.md).

### My changes aren't showing up on my other device.

Device Sync shares a change about 30 seconds after you make it, and the other
device picks it up when it next syncs: when it opens, when you come back to it,
or when you choose **Sync now**. If a change still hasn't arrived, check these
on both devices, under **Settings ▸ Device Sync**:

- **Both are connected to the same store.** Compare **Your sync phrase** and
  the server named under **Status**.
- **Sync only on Wi-Fi.** On mobile data with this on, sync waits for Wi-Fi.
- **The status line.** **Waiting to sync** sorts itself out; a warning says what
  to do. See [Troubleshooting](./device-sync.md#troubleshooting).
- **Notices and choices.** A **Needs you** notice, **Choose which version to
  keep** or **Sync decisions** may be holding a change until you act. See
  [When the same thing changes on two devices](./device-sync.md#when-the-same-thing-changes-on-two-devices).
- **The app version.** Some kinds of data wait until every connected device is
  up to date; see
  [New kinds of data wait for every device](./device-sync.md#new-kinds-of-data-wait-for-every-device).

Some things never sync, such as the app language, a venue's address and
contacts, and an author's email address; see
[What travels, and what stays on each device](./device-sync.md#what-travels-and-what-stays-on-each-device).

### I've lost my sync phrase.

If any device is still connected, open **Settings ▸ Device Sync** there and
find **Your sync phrase** under **Status**. Choose **Show sync phrase** to read
it, or **Copy sync phrase** to copy it.

If no connected device is left, the phrase can't be recovered, and nor can the
store it opens. Your library is still on each device. Set up a new store from one
device and connect the others to it; see
[Connect your first device](./device-sync.md#connect-your-first-device).

### Device Sync turned itself off on my new phone.

The app turns Device Sync off when it sees that a phone or tablet was set up
from your device's own backup of another one, so the two don't sync as the same
device. Turn it back on under **Settings ▸ Device Sync**, and
this device connects as a device of its own. See
[Device backups and restores](./device-sync.md#device-backups-and-restores).

### I want to start over, or something looks wrong after an update.

Your data is safe across updates, and the app keeps its own recovery snapshot
before major internal changes. If you want your library back as it was,
restoring a known-good backup replaces everything with that copy; see
[Backup & portability](./backup-portability.md). Restoring can't be undone, so
export a fresh backup first if there's anything you haven't saved.

To wipe the app and start again as if it were newly installed, use **Reset
database** under **Settings ▸ Experimental ▸ Developer options**. It deletes your
whole library on this device and can't be undone. If this device is connected to
Device Sync, it removes itself from the store first, and anything it hasn't yet
synced to your other devices is lost.

## Where to go next

- [Getting started](./getting-started.md) — the first-time tour.
- [Backup & portability](./backup-portability.md) — safety copies and moving
  devices.
- [Device Sync](./device-sync.md) — keep your library in step across your own
  devices.
- [Settings](./settings.md) — every option, section by section.
- [Accessibility](./accessibility.md) — text size, contrast and screen readers<!-- keyboard -->, and
  keyboard use<!-- /keyboard -->.
- [App terms](./glossary.md) — plain definitions of the terms used here.
