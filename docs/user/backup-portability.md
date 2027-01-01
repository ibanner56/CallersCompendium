# Backup & portability

Caller's Compendium keeps everything on your own device. There's no cloud
account, and nothing leaves your device unless you send it, turn on
[Device Sync](./device-sync.md), or your device's
[own backup](#your-devices-own-backup) copies it. That's good for privacy and
for working offline at a hall with spotty signal, but it also means you keep
your own safety copy. A backup is a single file that holds your whole library,
ready to bring back if a device is lost, replaced, or wiped.

> **Finding your way around these words.** On-screen buttons and screens
> are written in **bold** — like **Settings**, **Export**, and
> **Restore**. The first time a dance term appears it links to
> [App terms](./glossary.md), so you can get a plain-language
> definition without losing your place.

## Why back up

Because your work lives on your device, a backup is your insurance. One
exported file captures your entire [collection](./glossary.md#collection) of
[dances](./glossary.md#dance), your [programs](./glossary.md#program),
and all your personal settings. Keep a recent copy somewhere safe — a
cloud drive, a USB stick, or your email — and you can recover from
almost anything.

A few good moments to export a backup:

- Before a big cleanup or reorganizing your collection.
- After an evening of building or editing programs for upcoming gigs.
- Whenever you're about to switch to a new phone, tablet, or computer.

## Export a backup

1. Open **Settings**, then choose **General**.
2. Find the **Backup & restore** section.
3. Choose **Export** beside **Export a backup**.

While the backup is prepared, a progress bar shows that the app is
working. It closes once you have finished with the save or share sheet.

The app creates a single dated file — something like
`callers-compendium-backup-2026-07-15.json`, dated by your device's clock — and hands it to your
device's normal share or save sheet. From there you decide where it
goes: a cloud drive, your Files area, an email to yourself, or a folder
of your choosing. When it's done, you'll see a **Backup exported.**
confirmation. If you close the sheet without choosing a destination, nothing is
saved, no confirmation appears, and the overdue-backup reminder stays.

The app won't write a backup larger than it can restore. If your library is
too large to export as a single backup, it says so, shows the size and the
limit, and saves nothing — your data is unchanged.

### Saving over an older backup

On Windows and Linux, the app writes a new backup beside the file you chose
and swaps it in only once it is complete, so a save that fails part way
leaves your earlier backup as it was.

On a Mac, macOS lets the app write only to the exact file you chose, so saving
over an older backup replaces that file in place. Before it does, the app
checks that the disk has room for the new backup. If it doesn't, the app says
how much space the backup needs and how much is free, saves nothing, and
leaves your earlier backup unchanged. Free up some space and export again, or
save under a new name. The check can't foresee another app filling the disk
during the save, so it's worth keeping more than one backup.

### An integrity check, not a lock

A backup is plain, readable text — open it in any text editor and you'll
see your library. It is **not** encrypted or password-protected, so treat
the file the way you'd treat any personal document and store it somewhere
you trust.

Every backup carries a built-in **integrity checksum**. It isn't a lock: it
doesn't hide anything, and it can't stop someone who deliberately edits the
file (they could recalculate it). What it does is let the app notice if the
file was accidentally corrupted or changed after you exported it. If a
restore detects a mismatch, it stops before touching your data (see
[Restore from a backup](#restore-from-a-backup) below) instead of importing
something damaged.

### What's inside a backup

A backup holds **everything** you've built, including:

- Your whole collection of dances — figures, notes, tunes, links, your star
  ratings, and any [custom field](./glossary.md#custom-field) values you've filled in,
  including fields marked **Include in sharing** off, along with where each
  dance was imported from.
- All your programs, with their [slots](./glossary.md#slot),
  [alternates](./glossary.md#alt-alternate), event details, pay, Perform dialect,
  which dances you've marked as performed, and which programs you've
  [archived](./programs.md#create-and-manage-programs).
- The dances and programs in **Recently deleted**, so you can still restore
  them after bringing the backup back.
- Your custom fields, tags, authors, published sources, difficulty levels,
  and saved [venues](./glossary.md#venue). An author's private email,
  location and deceased marker, and a venue's address and contact people, are
  in your backup too. Files you share leave them out, except a venue's contact
  people when you choose to include them, and a venue's address in a
  [calendar file](./sharing.md#put-programs-in-your-calendar) when you tick it
  there. A sharing
  opt-out keeps a custom field out of files you send to other people; it does
  not remove the field from your own backup.
- Your custom [dialects](./dialects.md) and which one is active.
- Your custom themes and which one is active.
- Your settings and preferences, including your figure shorthands and
  walkthrough snippets — but not your
  [calendar address](./settings.md#calendar), which can contain a secret. Enter
  it again after a restore.
- Your own figures from the Glossary and your notes on built-in figures (see
  [Glossary & Custom Figures](./custom-figures.md)).
  Restoring a backup replaces them, but a backup made while you had none
  leaves the ones on this device as they are. Your Glossary has a size limit
  for what you add yourself. A backup that holds more than the limit still
  restores whole, and you can then shorten or delete figures and notes, but
  not add more until it is under.
- Your [saved searches](./collection.md#save-a-search-and-use-it-again), and
  your [event rules](./programs.md#check-your-program-against-your-rules)
  (*Experimental*) with the
  rules each program uses. Restoring a backup replaces your saved searches. A
  backup made while you had no rules, or by a version without event rules,
  leaves the rules on this device as they are, except a rule whose saved
  search was on this device and isn't in the backup (or is there in a form
  this version can't read): the restore removes that search, so it deletes
  that rule too, and the message at the end says how many. A rule whose
  saved search was already gone is kept.
- The figures you have [taught the app to
  read](./authoring.md#teach-the-app-your-own-wording), and the date each was last
  used. Restoring a backup
  replaces them.

A few device-specific things are left out on purpose, so a restored device
doesn't inherit the old one's quirks: window size and position, any
half-finished edits you hadn't saved yet, your last-backup date, your
[calendar address](./settings.md#calendar), and everything about
[Device Sync](./device-sync.md): whether it's on, your sync phrase and server,
and its other settings. So restoring a backup never turns sync on or connects a
device to a store. All your real content comes
along, and so does your reminder cadence (off / weekly / monthly) — but the
last-backup date does not travel, so restoring leaves this device's own
last-backup date as it was.

## Restore from a backup

Restoring loads a backup file back into the app. Use it when you're
setting up a new device or recovering after a problem.

1. Open **Settings**, then choose **General**.
2. Find the **Backup & restore** section.
3. Choose **Restore** beside **Restore from a backup**.
4. Either choose **Choose file…** (a picker that shows `.json` backups)
   or paste the backup text into **Or paste backup JSON**. A chosen file is
   shown as a short summary (its date, how many dances and programs it
   holds, and its size) rather than as text in the box; the box is for
   pasted text only. **Replace all data** waits until the file has been
   read. A file the app can't read as a backup, or one that fails its safety
   check (it may be damaged, or was changed after it was exported), is refused
   there and then: its summary says so and why, and **Replace all data** stays
   off, so choose another file. Choose **Clear** to forget the file. Once the box
   holds text or a file is chosen, a tap outside the dialog or
   **Back**<!-- keyboard --> (or **Esc**)<!-- /keyboard --> will not close it, so a stray tap can't lose what you pasted;
   choose **Cancel** to close it on purpose.
5. Confirm with **Replace all data**. A progress bar counts the restore
   from start to finish; it can't be dismissed, so wait for it to close.

On success, you'll see a **Backup restored.** confirmation. If any
dance, program or other core item in the file can't be read, the restore
stops *before* anything changes and tells you; only optional extras (custom
dialects and themes, and any of your own figures, terms, notes or event rules
the app can't store) can be skipped, and the app tells you how many problems it
skipped. If the file is invalid or corrupt, comes from a newer version of the
app that this one can't read, or has no app-settings section (an older,
hand-edited or incomplete file that couldn't say what your settings, themes and
dialects should become), the restore stops *before* any of your current data is
touched — so you never lose what you already have by trying. A file too large to
be a backup is refused the same way, with its size and the limit.

> **Restoring on an older version of the app.** A backup that holds your own
> Glossary figures, terms or notes, or pay or a Perform dialect on any program, needs
> version 0.8.0 or later. Versions 0.5.2 to 0.7.0 refuse it as coming from a
> newer version. That includes 0.6.0 and 0.7.0, which could read pay and Perform
> dialects: a backup can't tell them apart from 0.5.2 to 0.5.4, which would
> restore it without them. Versions before 0.5.2 don't check, and may restore it
> without those details. Install the current version before you restore.
>
> The same goes for a backup that holds an English country dance or square
> formation (such as duple minor or a square set), a dance marked improper, a dance's meter or key,
> who interpreted a dance and when, a dance's other titles or Barnes
> reference, an English dance's tempo or the beats it is counted in, a square's kind, repeat order, new partner, singing call or
> free-form setting, a program with a start, end, beginner lesson or **Arrive
> by** time, or a program with event rules applied to it:
> versions without them refuse it as coming
> from a newer version. A backup that holds an archived program, a program
> imported from your calendar, an event rule, or a program slot that keeps a
> saved search (a placeholder) needs version 0.11.0 or later to replace your
> library: versions 0.5.2 to 0.10.0 refuse that, rather than restore it
> without them.

### Restoring while Device Sync is connected

If this device is connected to [Device Sync](./device-sync.md), the
restore dialog says so. A restore puts this device back the way it was when the
backup was made, but it doesn't turn back the clock on your other devices:

- Anything Device Sync carries that was changed on a device you sync with
  **since the backup was made** comes back from that device at the next sync.
  That covers edits, new items and deletions — a tag renamed on your phone
  last week, a glossary term added on your tablet, a venue deleted on your
  laptop, a shared setting such as decimal turns changed anywhere. It includes
  changes you made on this device and had already synced, because your other
  devices hold them too.
- Everything else takes the backup's version: what hasn't changed since the
  backup (on this device and, after the next sync, on your other devices),
  changes made on this device that never reached your other devices, and
  settings kept per device, such as the app language, which Device Sync
  never carries.

So with sync on, a restore can't undo a change your other devices already
have. To undo one everywhere, make the change again after the restore — for a
dance or program, that includes restoring it from **Recently deleted**.

If you use Device Sync with another device that
runs a newer version of the app, a restore keeps the details that version added
to your records, so the next sync doesn't remove them from your other devices.

> **If your settings don't come back, your dances still did.** Occasionally a
> restore succeeds for your content but fails while re-applying your saved
> settings. The app says so plainly — *your dances and programs were restored,
> but applying your saved settings failed* — and offers **Try again**.
> Choose it and the app tries again, confirming with **Settings applied.** If
> the restore also skipped one of your own figures or notes it couldn't use,
> such as a figure whose name is too long, it tells you how many problems it
> skipped instead: trying again won't change those. Your restored content is safe either way.

> **A failed integrity check never harms your data.** If a backup was
> corrupted or altered after it was exported, its integrity check won't
> match, so the app tells you it can't safely restore the file and stops.
> Nothing is imported and your current library is left exactly as it was.
> Export a fresh backup and restore from that instead.

> **Have a `.ccbackup` file?** Some early versions of the app could save a
> passphrase-protected backup as `.ccbackup`. This version can't open those
> files. If you still have data only in a `.ccbackup`, restore it with the
> version that made it, then export a fresh `.json` backup.

> **Restoring replaces everything.** A restore swaps out *all* of your
> current dances, programs, settings, and customizations for the
> contents of the backup file on this device, and it **cannot be undone**
> (with Device Sync on, see
> [Restoring while Device Sync is connected](#restoring-while-device-sync-is-connected)
> for what comes back from your other devices). The app
> shows a confirmation dialog to make sure this is what you want. If
> there's anything on your device you haven't backed up yet, export a
> fresh backup first.

Because restore replaces rather than combines, it is **not** the way to
merge two libraries together. If you want to add dances from another
source *alongside* what you already have, use the
[import](./imports.md) feature instead — imports add, restore replaces.

## Move to a new device

Moving your whole library to a new phone, tablet, or computer is a clean
round trip — what you save is what you get back:

1. On your **old** device, export a backup (see above).
2. Transfer the file to the new device — through a cloud drive, a USB
   stick, or email to yourself.
3. On your **new** device, restore from that backup.

Your collection, programs, dialects, themes, and settings all arrive
intact. Enter your calendar address again if you use one, and turn on Device
Sync on the new device if you want it: a backup carries neither.

If you'll keep using both devices, [Device Sync](./device-sync.md) can keep
them in step instead, so you don't have to move a file each time.

If you set up the new phone or tablet by copying everything across from the
old one, your device may already have brought the app's data with it, calendar
address and Device Sync settings included: see
[Your device's own backup](#your-devices-own-backup).

## Backup reminders

If you'd like a nudge to stay current, the **Backup & restore** section
includes a **Backup reminder** setting. You can choose:

- **Off** (the default)
- **Weekly**
- **Monthly**

The setting also shows **Last backup: never** or the date of your most
recent backup, so you always know where you stand. When a backup is
overdue, a note under the setting suggests exporting one now. The app also
shows a reminder bar on the main screen, once each time you open the app,
with **Export backup** and **Not now** buttons. **Not now** hides it until
the next time you open the app.

## Backups happen automatically too

Before an app update changes how your data is stored, or runs a one-time
repair over your saved dances, the app saves its own recovery snapshot on
your device. There's nothing to press and
nothing to manage — it's an extra safety net across updates.

This snapshot is a bonus, not a replacement. Your own exported backups are
the copies you can move between devices and store wherever you like.

## Your device's own backup

Your phone, tablet or computer can also back up the app along with your other
apps. That copy is made by your device's system, not by Caller's Compendium,
and it is not the same as a backup file you export here.

- **Android.** The app does not opt out of Android's backup. If backup to your
  Google account is turned on in your phone's settings, Android can copy the
  app's data to your Google account, and puts it back when you reinstall the
  app or set up a new phone from that backup. Moving to a new phone with
  Android's transfer from the old one can copy it too.
- **iPhone and iPad.** The app doesn't exclude its data from Apple's backup, so
  an iCloud or computer backup of the device can copy it, and so can moving to
  a new iPhone or iPad from the old one. Restoring the device from that backup
  puts the data back.

That copy is the app's stored data, so it includes what an
exported backup leaves out: your [calendar address](./settings.md#calendar),
everything about [Device Sync](./device-sync.md), half-finished edits
you hadn't saved, and the [diagnostics log](./settings.md#diagnostics). A phone
set up from it already has your calendar address. When the app can tell the
copy was restored, it forgets the old device's identity the first time it opens
there and, if Device Sync was on, turns it off with a message; when you turn it
back on, the phone connects as a device of its own (see
[Device backups and restores](./device-sync.md#device-backups-and-restores)).
It can tell only for a backup made with version 0.11.0 or later. From an
earlier backup, Device Sync stays as it was in the copy, under the old device's
identity. Device Sync isn't built for two devices sharing one identity.

Whether your device makes these copies is set in your device's own backup
settings; the app has no setting for it. Uninstalling the app doesn't delete a
copy already made. We never receive these copies; see the
[privacy policy](https://callerscompendium.com/privacy/).

## Backups vs. sharing vs. importing

Five related features are easy to mix up:

- **Backup & restore** (this guide) works with your *entire* library at
  once — one file in, one file out.
- **Sharing a single dance or program** — as text, a PDF, or a file
  another caller can import — happens from that dance or program, not here,
  and leaves out private details a backup keeps. See
  [Share, print & export](./sharing.md).
- **A spreadsheet of your dances or programs** (CSV) opens in Excel, Numbers
  or Google Sheets, but it follows the sharing rules (plus your star ratings
  for dances, and your pay for programs) and can't be restored, so it is no
  substitute for a backup. See
  [Export dances as a spreadsheet](./sharing.md#export-dances-as-a-spreadsheet-csv)
  and [Export programs as a spreadsheet](./sharing.md#export-programs-as-a-spreadsheet-csv).
- **Device Sync** keeps your library in step across your own devices while
  they are connected. It is not a backup: a change or deletion reaches every
  device, and a store unused for 30 days is removed. See
  [Device Sync](./device-sync.md).
- **Importing** brings dances in from other apps and sources — such as
  The Caller's Box, ContraDB, or another Caller's Compendium file — and
  *merges* them alongside what you already have. See
  [Imports & migration](./imports.md). Remember: imports add, restore
  replaces.

## Where to go next

- [Getting started](./getting-started.md) — the basics of finding your
  way around the app.
- [Collection & search](./collection.md) — build, edit, and share
  individual dances.
- [Programs & matrix](./programs.md) — plan a night's dances and share a
  program.
- [Imports & migration](./imports.md) — merge in dances from other apps
  and sources.
- [Device Sync](./device-sync.md) — keep your library in step across your
  own devices.
- [FAQ & troubleshooting](./faq.md) — quick
  answers to common questions.
