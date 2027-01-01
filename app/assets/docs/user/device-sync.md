# Device Sync

[Device Sync](./glossary.md#device-sync) keeps your library in step across your
own devices, so the program you build on your laptop is waiting on your phone at
the hall. This guide explains what it sends and where, how to connect your
devices, and what to do when two devices disagree.

Device Sync is an *experimental* feature. It is off until you turn it on, and
while it is off the app sends nothing anywhere.

## What Device Sync does and doesn't do

When Device Sync is on and connected, each of your devices shares its changes
through a *store* on a sync server, and picks up the changes your other devices
shared. Your [collection](./glossary.md#collection),
[programs](./glossary.md#program) and most of your settings stay the same
everywhere, without you moving files around.

Three things are worth knowing before you start:

- **Sync is not a backup.** A store that goes unused for 30 days is removed
  from the server. A change or a deletion on one device reaches all of them.
  Keep making [backup files](./backup-portability.md#export-a-backup).
- **Sharing a phrase is not working together.** Your devices connect with a
  *sync phrase*. Someone else can use the same phrase, but if you both edit the
  same dance or program at the same time, one edit replaces the other. There is
  no merge and no warning.
- **The phrase is the library's address, not a password.** Anyone who has the
  phrase can read everything you sync, change or delete any of it on every
  connected device, and delete the whole store from the server. There is
  nothing to sign in to, and a phrase you have told someone can't be taken back.

## What travels, and what stays on each device

### What syncs

- Your dances: figures, notes, tunes, links, tags, authors, sources, star
  ratings, custom field values and where each dance was imported from.
- Your programs: slots, alternates, event details and times, pay, Perform
  dialect, which dances you've marked as performed, and which programs are
  archived.
- Deleting a dance or program, and restoring it from **Recently deleted**.
- Authors' names, notes and websites; tags; published sources; custom fields;
  and difficulty levels.
- Part of each [venue](./glossary.md#venue): its name, event name, website,
  time, schedule, sponsor, price and notes.
- Your own figures and terms, and your notes on built-in figures
  ([Glossary & Custom Figures](./custom-figures.md)).
- Your saved searches, event rules and program templates.
- The figures you have [taught the app to
  read](./authoring.md#teach-the-app-your-own-wording), and the date each was last
  used.
- Most of your settings, including your dialects, your theme and custom themes,
  your shorthands and walkthrough snippets.

### What stays on each device

- An author's email address, location and deceased marker.
- A venue's street address and both contact blocks. While Device Sync is on,
  the venue editor says so on a venue whose address and contact fields are all
  blank, which is how they look on a device that didn't enter them. The venue's
  **Notes** field does sync, so anything you type there travels.
- Settings that depend on the screen: **App language**, **Reduce motion**,
  **Auto-size Perform cards**, and Perform's stage theme and text size.
- Your [calendar address](./settings.md#calendar) and whether the calendar is
  read when the app starts.
- The **Repeated dances** choice in the program settings.
- Your update settings, such as **Check automatically** and **Beta channel**.
- Device Sync's own settings, your sync phrase and the server address.
- Unsaved edits, the window's size and position, and the
  [diagnostics log](./settings.md#diagnostics).

### Who can see what you sync

What you sync travels over a secure connection to the server and is stored
there as it is: it is not locked with your phrase. Whoever runs the server can
read it. The phrase goes to the server with every request, so keep personal
details out of it.

By default your devices use the Caller's Compendium sync server,
`https://athenaeum.callerscompendium.com/`. You can use a server you run
yourself instead; the app warns you that whoever runs a server can read,
change and delete everything you sync. See the
[privacy policy](https://callerscompendium.com/privacy/) for
what the project's server keeps.

## Turn on Device Sync

1. Open **Settings**, then choose **Device Sync**.
2. Turn on **Turn on Device Sync**.

The rest of the section appears. Turning Device Sync on sends nothing by
itself: nothing is exchanged until you connect a store.

Two settings appear under the switch. Both belong to this device only.

- **Sync only on Wi-Fi** is on by default. On a mobile-data connection,
  automatic sync waits until you are on Wi-Fi. If your device can't tell what
  kind of connection it's on, sync goes ahead.
- **Skip unused imported dances** is off by default. See
  [Keep a large imported collection small](#keep-a-large-imported-collection-small).

## Connect your first device

The first device you connect creates the store that your other devices join.

1. In **Device Sync**, choose **Connect**. The **Connect Device Sync** screen
   asks **Is this the first device, or are you adding another?**
2. Choose **Create a new store**.
3. The app offers a sync phrase of four words separated by hyphens. Keep it, or
   choose **Generate a different phrase** for another one. You can also type
   your own four words. If you do, keep names, addresses, birthdays and anything
   else about you out of it. If your phrase looks easy to guess, the screen says
   so; you can still use it.
4. Leave **Server** as it is unless you run your own sync server. A server
   address must start with `https://` (plain `http://` works only for
   `localhost` or `127.0.0.1`).
5. Read the notes on the screen. They explain that every device needs an
   up-to-date app, that sharing is not collaboration, and that anyone with the
   phrase can open your library.
6. Answer **Back up your library first?** Choose **Back up now** to save a
   backup file, or **Not now** to skip it. Either way, connecting works the same.
7. Choose **Continue**.

Write the phrase down somewhere safe, along with the server address if you
changed it. Nothing else anywhere records the phrase: if you lose it, no one can
reach that library again. You can see it later on any connected device, under
**Your sync phrase**.

If you choose **Back** after typing a phrase, changing the offered phrase or
changing the server address, the screen asks **Discard changes?** first.

## Add another device

Update the app on every device before you connect it. Some things the app syncs
can't be read by earlier versions, and a device on an earlier version may not be
able to connect.

1. On a device that is already connected, find **Your sync phrase** under
   **Status** in **Device Sync**. Choose **Show sync phrase** (the eye button)
   to see it, or **Copy sync phrase** to copy it without showing it.
2. On the new device, turn on Device Sync and choose **Connect**.
3. Choose **Connect to an existing store**.
4. Enter the phrase in **Sync phrase**. If the first device uses a server of
   your own, enter its address in **Server** too.
5. Answer the backup offer, then choose **Continue**.

If no store has that phrase, the screen says **No store has that phrase** so
you can check it against the other device.

If the new device already holds some of the same dances, connecting joins them
up. The app tells you how many it merged, for example **Found and merged 3
duplicate dances.** Two dances with the same title but different figures are
not merged: you choose what to do with them under
[Sync decisions](#sync-decisions).

## What you see when you connect

When connecting finishes, a **Connected** message says what happened to the
first sync:

- it finished;
- it didn't finish and will try again on its own, with the reason;
- it is waiting for Wi-Fi, because **Sync only on Wi-Fi** is on and you are on
  mobile data; or
- it will run once you're back online.

The message also reminds you that sync is not a backup, and reports any
duplicate dances the first connection merged.

## When your devices sync

Once a device is connected, it syncs on its own:

- about 30 seconds after you change something;
- when the app opens; and
- when you come back to the app, at most once every five minutes.

To sync straight away, choose the **Sync now** button. It is the sync icon at
the top of **Collection**, **Programs** and the **Glossary**, and the **Sync
now** row in **Device Sync**. If you are on mobile data with **Sync only on
Wi-Fi** on, **Sync now** tells you so. From the icon, **Sync settings** in that
message takes you to the setting, which is for this device only. A sync
that waited for Wi-Fi or a connection runs the next time sync is triggered, so
you don't need to do anything.

If you close the app while a sync is running, the app shows **Closing…**,
saves any open editor's draft, and gives the sync up to ten seconds to finish.
Your changes are already saved on this device. A sync cut short this way runs
again the next time you open the app.

### Keep a large imported collection small

**Skip unused imported dances** cuts what this device uploads when you have a
large imported collection. It is off by default. With it on, this device leaves
out imported dances that no program uses and no other dance links to. A dance
that is in use is always included.

Turning it on removes nothing from your other devices; this device stops
offering the rest. Turning it off uploads the skipped dances again.

## Check how sync is going

The **Status** part of **Device Sync** shows:

- **Your sync phrase**, hidden until you choose **Show sync phrase** (the eye
  button). **Copy sync phrase** copies it without showing it.
- When this device last synced, or **Syncing…** while a sync runs.
- The server this device syncs with, as **Syncing with** and its address. A
  server that isn't the default one is marked as a custom server.
- How many duplicate dances a first connection merged, if any. The count stays
  until you close the app, then goes; write it down if you need it. The dances
  are merged either way.
- A reminder that sync is not a backup. After three weeks without a sync, a
  warning says the store will be removed after 30 days without use. Open the
  app on any connected device and sync to keep it.

### Notices

A sync can finish and still leave a notice under the status. A notice names
something the app won't guess its way out of. Each one lists the records it is
about: the first few by title or name, the rest as a count. Settings and some
other kinds of record are listed by kind only.

You might see a notice when:

- the same item was changed on two devices at the same moment and the two
  versions still differ;
- something created here was kept, because another device that had never seen it
  would have removed it;
- something on this device has a date the app can't trust, so it isn't being
  sent (check this device's date and time, then edit the item);
- some dances here have figures or tunes the app can't read, so they aren't being
  sent (open one and enter its figures or tunes again; nothing is deleted);
- something on this device is too large to sync, so it is held back until you
  shorten it (see [Notices that need you](#notices-that-need-you));
- something on this device has text that's too long to sync, or that looks like a
  picture or file saved as text, so it is held back until you change it (see
  [Notices that need you](#notices-that-need-you));
- another device uses a newer version of the app, and this device can't read
  some of what it shared;
- records here carry details a newer version of the app added, which this
  version keeps and shares back unchanged;
- records from another device couldn't be used and were skipped;
- another device's clock looks far off;
- an update arrived while you were editing the same record, so it waits for the
  next sync;
- another device is syncing but isn't taking changes from this one; or
- this device is holding back a new kind of data until another device is updated
  (see [New kinds of data wait for every device](#new-kinds-of-data-wait-for-every-device)).

A notice is only a message. It never blocks an edit or holds up a sync, and
there is nothing to dismiss. It goes away on its own once a sync no longer finds
the problem. Notices are not kept when you close the app; anything still true
comes back with the next sync. A notice about records refused from another
device stays until you close the app.

### Notices that need you

Four notices are marked **Needs you**, and each has **Copy details** beside it.

- **Another device is using a newer version of the app.** Update the app on
  this device. Until you do, avoid editing the records the notice lists: this
  device still has its older copy, and an edit here can replace the other
  device's changes everywhere.
- **Some items on this device hold too much to sync.** Each is over the 1 MB the
  sync server accepts for one item, which usually means very long notes.
  Everything else keeps syncing. Until you shorten the item's notes or other
  long text:
  - your other devices keep the last version they agreed on with this one, or
    don't get the item at all;
  - this device keeps your version, and doesn't take changes made to the item on
    another device, which may say this device isn't taking its changes. Once you
    shorten the item, the most recent edit wins. If another device deleted the
    item, sync this device before you shorten it. Your version is then kept, and
    usually comes back there. If you shorten it first, the deletion wins;
  - anything that uses the item, such as a program with that dance, may wait too.

  If you deleted the dance or program, your other devices still have it. Open
  [Recently deleted](./settings.md#recently-deleted) and delete it permanently,
  and the deletion syncs.
- **Some items on this device have text that's too long to sync, or that looks
  like a picture or file saved as text.** Everything else keeps syncing, and
  nothing is removed from this device. To sync the items the notice lists, keep
  within these limits:
  - names, titles and other short text: 500 characters;
  - notes, walkthroughs and other long text: 20,000 characters;
  - web links: 2,048 characters;
  - any other run of letters and numbers with no space in it: 200 characters.
    Japanese text, which has no spaces, is fine.

  Text boxes stop at these lengths, so longer text usually comes from an import
  or from an earlier version of the app. If your other devices already have the
  same long text, shortening it on one of them usually shortens it on all of
  them; if the notice stays on another device, shorten it there too. After sync
  has been set up afresh, shorten or delete such an item on every device: one
  that still has the long text may otherwise bring a deleted item back. If this
  device has changes the others don't, the item waits just as one that holds too
  much does, above. If you deleted the dance or program, delete it permanently in
  [Recently deleted](./settings.md#recently-deleted).
- **Device … is syncing but isn't taking changes from this device.** The notice
  names the device by its tag and says how many changes it isn't taking. Your
  changes are safe here. Usually the other device needs an app update, or this
  device's date and time are wrong. Choose **See other devices** to find it. A
  device that hasn't been opened doesn't raise this notice; it shows
  changes waiting for it under **Other devices** instead.

### New kinds of data wait for every device

Some things the app syncs can't be read by earlier versions of the app: your own
figures and terms and your notes on built-in figures
([Glossary & Custom Figures](./custom-figures.md)), the Custom Figures setting,
your shorthands for your own figures, your
[saved searches](./collection.md#save-a-search-and-use-it-again), your
[event rules](./programs.md#check-your-program-against-your-rules), your
[program templates](./settings.md#program-defaults), the lines you have
[taught the app to read](./authoring.md#teach-the-app-your-own-wording), the
[Suggestions](./programs.md#let-the-app-suggest-the-next-dance) settings, your
[Swap a dance](./perform.md#swap-a-dance) choices, and the
[Weekends and series](./programs.md#check-a-weekend-or-series) switch.

These start syncing only once every device connected to your store has an
up-to-date app. Until then, changes to them stay on the device where you made
them. Nothing already on a device is removed, and you can keep using and editing
them on each device.

While something is held back, **Device Sync** shows a notice naming the device
that is holding it back, by its tag under **Other devices**. Update the app on
that device, or remove it from **Other devices** if you no longer use it, and
they sync on the next pass. Holding data back never stops this device receiving
what other devices send.

## When the same thing changes on two devices

For dances, programs, venues and almost everything else, the newer change wins
when the same item changed on two devices before they synced. The whole item
takes the newer version on every device, without asking, and the other device's
change to it is gone.

The app asks you to choose in a few cases where it can't tell which change you
meant to keep. You'll find those in two places.

### Choosing which version to keep

The app asks you to choose between two versions when:

- **both changes have the same time**, such as the same setting changed in the
  same second on two devices; or
- **a whole set kept in one setting** changed on both devices: your dialects,
  custom themes, walkthrough snippets, or one of your sets of shorthands. Taking
  the newer one would throw away the other device's whole set, so the app asks
  however far apart the two changes were.

It only asks when the versions differ in something you can see. When they look
the same, the app keeps one of them, the same one on every device.

When something is waiting for your choice:

- the **Sync now** button on **Collection**, **Programs** and the **Glossary**
  shows a number badge, and when a sync you started finds something new to
  choose, the choice opens straight away;
- **Device Sync** shows **Choose which version to keep**, with how many items
  need your choice.

To choose:

1. Open **Choose which version to keep**. Each item shows **This device** and
   **Another device**, with a short description of each version, when each was
   changed, and a line that sums up what differs, such as "Differs in: Figures,
   Calling notes".
2. To see the details, look at the comparison. With one item it shows straight
   away; with several, choose **Show differences** on an item. For a dance,
   figures are compared line by line under the part of the dance they start in
   (A1, A2, B1, B2). For a program, you see the dances only one version has and
   whether the order, timings or alternates differ. For a set such as your
   dialects, you see what is only on this device, only on the other device, and
   different on each.
3. Pick the version you want for each item. With several items, **Keep all from
   this device** or **Keep all from the other device** fills in every choice at
   once.
4. Choose **Keep selected**. **Cancel** closes the list and changes nothing.

Nothing is selected for you. The version you keep becomes the newest edit, so
your other devices take it at their next sync and stop asking. If you choose on
two devices before either has synced, the later choice wins; if you made
different choices in the same second, you're asked again.

**Combining two sets.** For your dialects, custom themes, shorthands and
walkthrough snippets, you can also choose **Combine both** to keep everything
from both devices. If both devices changed the same entry differently, such as
the same dialect, the app asks which version of that entry to keep. **Combine
both** isn't offered when the result would be longer than the app keeps: 128
dialects, 500 in any one set of shorthands, or 2,000 snippets.

Walkthrough snippets can also lose some older wordings. When an update changed
how the app names figures, two of your snippets could end up belonging to the
same figure. The app uses one of them and keeps the older wordings as well, but
it doesn't show them or let you remove them. If your two devices hold more of
these older wordings than the app can keep, **Combine both** warns you that some
will be lost. You can still choose it: every figure keeps its snippet, with the
version you pick where the two devices differ.

When **Combine both** isn't offered, you can only keep one device's set, and the
other one is dropped. For snippets, that means all of the other device's
snippets, along with any older wordings kept with them.

The other device may ask about that set once more at its next sync, because it
can't tell your choice from an ordinary change. Keep the version you chose on the
first device and neither asks again. This doesn't happen if you kept that
device's own set.

**If something changes while you choose.** When another device's version
that you picked, or either of the two you're combining, has changed since the
list was made, the app saves nothing. Check your choices and save again. If that
fails, sync first.

**Changing your mind.** After you save, a message offers **Undo** for a few
seconds. It reopens the items you decided, and nothing changes until you
choose again and save. If something newer has arrived from another device in the
meantime, Undo says so and leaves things as they are.

### Sync decisions

**Sync decisions** lists changes from another device that can't be applied until
you decide. Open it from **Device Sync** while this device is connected. Each
item offers **Merge** or **Keep both**:

- **A device deleted something another device still has.** One device deleted
  an author, tag, custom field or difficulty level that this device had created
  on its own under the same name. **Merge** accepts the deletion, so this
  device's copy goes too. **Keep both** gives this device's copy a new name, so it
  stays.
- **Another device renamed a record onto a name this device already uses.** The
  two may be different people or different tags, so nothing is merged without
  you. **Merge** keeps one record and points everything that used the other one
  at it. **Keep both** asks for a new name for the record that holds the name
  here, then applies the other device's rename. Until you choose, the rename is
  not applied. If the clash goes away first, for example because you renamed one
  of them, the item leaves the list after the next sync.
- **Two devices created dances with the same title but different
  choreography.** This turns up when a device first connects to a store that
  already has dances. **Merge** combines the two dances into one. **Keep both**
  renames one of them so both are kept.

Merging two authors loses something: an author's email address, location and
deceased marker stay on each device and never sync, so the ones on the record you
don't keep can't be recovered. The app asks you to confirm first.

Any other kind of conflict is listed with no action to take. It stays until a
later sync or app update can handle it.

## Manage your devices

### See your other devices

**Other devices**, in **Device Sync**, lists everything else connected to this
store. Each device makes up its own random identifier, and a new one every time
it connects, so the list shows a short tag such as "Device 7c02Lm" instead of a
name. This device's own tag is shown above the list ("This device: k7mQ2x"), so
you can find it on your other devices.

Under each device you see when it last shared changes, rounded to the day, and
how many changes from this device are waiting for it. These lines come from this
device's last sync.

A device that disconnected and connected again can appear twice: once for its
earlier connection, which never shares anything new, and once for its current
one.

### Remove a device you no longer use

Remove a phone you've replaced or lost, so it stops taking up room. A store holds
32 devices.

1. In **Other devices**, choose **Remove this device** beside it.
2. Confirm with **Remove**.

The store drops that device's list of what it shared and frees its place. The
items it shared are cleared up later, in the server's own time. Nothing is
deleted from that device or from yours.

Removing isn't a way to stop a device that is still in use. A device that is
still running publishes its list again the next time it syncs. To stop a device
syncing, disconnect it on that device.

### Disconnect this device

Disconnecting stops this device syncing without turning Device Sync off.

1. If the phrase isn't written down anywhere else, copy it from **Your sync
   phrase** first.
2. Choose **Disconnect this device**, then **Disconnect**.

The device forgets its phrase and server and stops syncing. Your library here
stays as it is, and your other devices carry on with everything they have. If
your other devices already have everything from this one, disconnecting removes
it from the store. If they don't, it stays under **Other devices** until you
remove it there.

To reconnect, to the same store or another one, choose **Connect** again. The
device connects with a new identifier, so an entry from its earlier connection
stays under **Other devices** until you remove it.

Turning **Turn on Device Sync** off and on again doesn't disconnect: the device
stays connected to its store.

### Delete the store

**Disconnect all devices and delete the store** removes everything the store
holds from the server, for every device at once. This can't be undone.

1. Choose **Disconnect all devices and delete the store**.
2. Confirm with **Delete the store**.

Your library stays on this device and on each of your other devices, but
anything that had only ever reached another device through syncing won't arrive
here. This device disconnects and forgets its phrase. Your other devices find the
store gone at their next sync, and offer to set up a new phrase when you open
**Settings ▸ Device Sync** on them.

Use this when you want to stop using a phrase, for example because someone you
didn't mean to have it does. Deleting the store is the only thing that removes
what it holds straight away. Then set up a new phrase on each device you want to
keep syncing: reconnecting with the old phrase puts a new store back at the same
address. Deleting the store doesn't help when it is full; remove a device you
don't use instead.

If the store is deleted but this device can't disconnect, a message says so.
Choose **Disconnect this device** to finish.

## When the store is no longer there

If the store this device syncs with has gone, syncing stops. The app asks what to
do only in **Settings ▸ Device Sync**, with the message **This store is no longer
there**. Anywhere else, automatic syncing stops without a message, and the **Sync
now** button on a toolbar says only that the store may have expired or been
removed. If changes have stopped arriving, open **Settings ▸ Device Sync**.

The store may have gone unused for 30 days, or it may have been deleted; the app
can't tell which. You have three choices:

- **Set up with a new phrase** disconnects this device and opens **Connect**,
  where you create a new store or connect to one you set up on another device. Do
  this on each of your devices to stop using the old address. If you back out of
  **Connect**, this device stays disconnected.
- **Reconnect** creates a new store at the same address, with the same phrase,
  and sends your whole library to it. If another device with the phrase got
  there first, this device joins that store. On mobile data with **Sync only on
  Wi-Fi** on, nothing is sent and the question waits until you're on Wi-Fi.
- **Not now** sends nothing and leaves the choice for later. Sync pauses, and the
  status says so. Choose **Sync now** in **Device Sync** when you're ready to
  decide.

## Device backups and restores

**Restoring a backup file.** A backup file holds nothing about Device Sync, so
restoring one never turns sync on or connects a device. Restoring on a connected
device has a few effects of its own; see
[Restoring while Device Sync is connected](./backup-portability.md#restoring-while-device-sync-is-connected).

**A phone or tablet set up from your device's own backup.** If you set up a
phone or tablet from your device's own backup of another one (Android's backup
or phone-to-phone transfer, an iCloud or computer backup, or moving to a new
iPhone or iPad), the app notices the first time it opens there. If Device Sync
was on, it turns it off, with a message saying why. It also forgets the old
device's identity, so when you turn Device Sync back on, this device connects to
the same store as a device of its own. The old device stays under **Other
devices**.

The same happens when Android puts the app's data back after you reinstall it,
or you restore a phone from its own backup. There, the old entry under **Other
devices** is no longer in use, and you can remove it.

The app can tell only for a backup made with version 0.11.0 or later. From an
earlier backup, and on a Windows, macOS or Linux computer, Device Sync stays as
it was in the copy. See
[Your device's own backup](./backup-portability.md#your-devices-own-backup).

## Troubleshooting

### Waiting to sync

**Waiting to sync. Your changes are saved here.** means a sync couldn't finish
for a reason that usually sorts itself out: the server couldn't be reached, took
too long, had a problem of its own, or asked this device to slow down. You don't
need to do anything. The app tries again by itself, waiting a little longer each
time (from a minute up to half an hour), and also when you come back to the app.

Connecting to a large library can take a few tries, because the server limits how
quickly one device can send and fetch. Each try keeps what it got through, and
while it keeps getting further the app tries again every minute. A small
**Details** line names the step that stopped, if you're curious.

### A sync failed and needs you

When a sync fails for a reason that won't fix itself, the status shows a warning,
says why and what to do, and isn't retried on its own. **Sync now** reports the
same problem. The reasons are:

- **The sync server can't store more right now.** Turning on **Skip unused
  imported dances** can cut what this device uploads.
- **Something this device tried to upload is larger than the sync server
  accepts.** A single item that is too long doesn't stop a sync (see
  [Notices that need you](#notices-that-need-you)), so this usually means the
  library as a whole, or a server of your own with lower limits. **Skip unused
  imported dances** may help here too.
- **The sync server refused what this device sent.** On the Caller's Compendium
  server, this version of the app is newer than the server; your changes are
  saved here and sync once the server is updated. On your own server, update the
  server.
- **The sync server didn't accept this device's sync phrase.** Check the phrase
  and the server address against your other device. If both are right, whoever
  runs the server may have suspended the phrase; your library on this device is
  not affected.
- **The sync server sent a reply this app couldn't use.** If you run your own
  server, check its address and version; otherwise update the app and try later.
- **Couldn't read what one of your other devices last shared.** Open the app on
  your other devices and let them sync, then try again. If a device is gone for
  good, remove it under **Other devices**.
- **Syncing stopped because of a problem inside the app.** Try again. If it keeps
  happening, export the log from
  [Settings ▸ Diagnostics](./settings.md#diagnostics) and include it when you
  report the problem.

**Copy details** beside a warning copies a short code, such as
`SYNC-STORE-FULL upload 507`, to paste into a message to whoever helps you. The
code names the problem and nothing else: no phrase, no titles, nothing about your
devices.

### Your sync store is almost full

When the store reaches 80% of the space or the number of items the server
allows, **Device Sync** warns **Your sync store is almost full.** If **Skip
unused imported dances** is off, the warning has a button that turns it on, since
imported dances are usually most of what a store holds. Removing a device you no
longer use frees its place at once, and the space its items took in time.

### Devices on different versions of the app

Keep every device up to date. If you run your own sync server, update it before
you update any device: an older server refuses things a newer app sends.

While one device is on an older version:

- it can't read some of what newer devices share, and a **Needs you** notice
  says so;
- new kinds of data wait on the newer devices (see
  [New kinds of data wait for every device](#new-kinds-of-data-wait-for-every-device));
- it may say a newer device isn't taking its changes if it has set **App
  language**, **Reduce motion**, **Auto-size Perform cards** or the stage theme,
  because those stay on each device. Update the older device to clear it.

The first time a device opens after the update to version 1.0, it tidies some
figures in your dances once: some roll aways, a star promenade whose center was
written in its note, every English set, and an English turn single whose note
said how it ends facing. It shares the dances it tidied with your other devices,
so a device still on version 0.11 may ask you to **Choose which version to
keep** for each of them, even where the two versions look the same there. Keep
the other device's version: choose **Keep all from the other device**, or, when
only one item is waiting, **Another device**, then **Keep selected**. **Keep all
from the other device** fills in every item waiting, so check any other item
before you choose **Keep selected**. If you keep the older device's version
instead, a star promenade's center and a turn single's end facing go back into
their notes, and a roll away from The Caller's Box in which one dancer stays put
reads as a half sashay again; the update doesn't tidy them a second time.
Updating every device first avoids the question.

A dance in an English country dance or square formation (such as duple minor, a
three-couple longways set or a square), or one whose phrases are named, reaches a
device on an older version as a record it can't use. That device skips the
dance, and any program or related-dance link that names it, until you update it.
If it already held an older copy of the dance, editing that copy there, even
only its notes or rating, replaces the newer version on all your devices, and the
details the newer version added are gone. Update every device before you convert
or edit English or square dances, and don't edit a program that names such a
dance on the older device either. A dance's meter, key or improper mark on its
own doesn't hold it back: an older device keeps those and passes them on
unchanged.

### The settings couldn't be read

If **Device Sync** says its settings couldn't be read, the settings shown may be
out of date, and Device Sync may be off even if you turned it on. Restart the
app to try again.

## Where to go next

- [Backup & portability](./backup-portability.md): keep your own safety copies,
  and restore them.
- [Settings](./settings.md#device-sync): every setting, section by section.
- [FAQ & troubleshooting](./faq.md): quick answers to common questions.
- [App terms](./glossary.md): plain definitions of the terms used here.
