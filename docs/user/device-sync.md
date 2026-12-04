# Device Sync

<!-- EXTRACTED VERBATIM from settings.md; to be rewritten. -->

## Device Sync

**Device Sync** keeps your library in step across your own devices. It is **off
until you turn it on** with **Turn on Device Sync**, and while it is off the app
sends nothing anywhere. Turning it on does not send anything by itself; nothing
is exchanged until you connect a store. The section starts closed while Device
Sync is off and open while it is on.

**A phone or tablet set up from a device backup.** If you set up a phone or
tablet from your device's own backup of another one (Android's backup or its
phone-to-phone transfer, an iCloud or computer backup, or moving to a new
iPhone or iPad), the app notices the first time it opens there. If Device
Sync was on, it turns it off, with a message saying why. Either way it forgets
the old device's identity, so when you turn Device Sync on, this device
connects to the same store as a device of its own, and the old one is listed
under **Other devices**. The same happens if Android puts the app's data back
when you reinstall it, or you restore a phone from its own backup: there the
old entry under **Other devices** is no longer in use, and you can remove it.
This works only for a backup made after the app had been opened on a version
later than 0.10.0; the app can't tell an earlier backup was restored, and
Device Sync stays as it was in the copy.

- **Sync only on Wi-Fi** is on by default. On a mobile-data connection automatic
  sync waits, and pressing **Sync now** tells you why. In this section it points
  at this setting; from the sync icon on **Collection** or **Programs** it tells
  you to turn the setting off here in Settings.
  A pass that was skipped runs the next time sync is triggered — when you
  change something, open the app, or come back to it — and you do not need
  to do anything.
- **Closing the app during a sync.** The app says **Closing…**, saves any
  open editor's draft first, and then gives a sync that is still running up to
  ten seconds to finish before it closes anyway. Your changes are already saved
  on this device; a sync cut short this way runs again the next time you open
  the app.
- **Skip unused imported dances** is off by default. If you have a large
  imported collection, turning it on cuts what this device uploads — but a
  dance that's actually used in one of your programs, or linked from another
  dance, is always included, so nothing that's still in use loses anything.
  Turning it on removes nothing already on your other devices; this device
  stops advertising the rest. Turning it back off republishes them.
- **Status** opens with **Your sync phrase** — the phrase this device is
  connected with — so you can add another device later even if you didn't write
  it down when you first connected. It stays hidden behind bullets until you
  choose the eye button, and **Copy** puts it on the clipboard without showing it,
  which is all you need to type or paste it into the other device. Keep it to
  yourself: the phrase is where your shared library lives, so anyone who has it
  can open that library — read everything you sync, change or delete any of it
  on every connected device, and delete the whole store from the server.
  Changing the phrase means moving every device to a new one.
- **Status** names the server this device is syncing with, written out in full
  as an address. That's the Caller's Compendium server unless you set your own
  when you connected; a server that isn't the default one is flagged, because
  whoever runs it can read and change everything you sync.
- **Status** also tells you when a first connection merged duplicate dances —
  "Found and merged 3 duplicate dances", say. Connecting a device that already
  holds some of the same dances joins them up silently, and this is what tells
  you it happened. It shows after any first connection to a store: when you
  pair, when you reconnect a store that went missing, and when this device
  rejoins a store that was replaced. It stays put for the rest of the time the
  app is open, rather than flashing past while you're not looking, but it is
  **not** kept once you close the app — so if the number matters to you, write
  it down. The dances are already merged either way; the count is a report, not
  something waiting to be dealt with.
- **Status** also shows when this device last synced. **Sync is not a backup:**
  a store that goes unused for 30 days is removed, so keep making file backups.
  From three weeks of disuse the status also warns that the store is close to
  expiring.
- **When a sync can't finish for a reason that sorts itself out** — the sync
  server couldn't be reached or took too long, the server had a problem of its
  own, or it asked this device to slow down — the status calmly says **Waiting
  to sync. Your changes are saved here.** Nothing is wrong with your library,
  and you don't need to do anything: the app tries again by itself, waiting a
  little longer each time (from a minute up to half an hour, and never sooner
  than the server asked), and also tries when you come back to the app. The
  server limits how quickly one device can send and fetch. The app fetches
  records from your other devices and sends its own in batches, so connecting
  a device to a large library usually finishes in one try, or a few for a very
  large one. With a self-hosted server that hasn't been updated for batches,
  fetching or sending goes one record at a time and can take several of these
  tries: roughly a minute for every few hundred records, or for every sixty
  against an older server still. Each try keeps what it got through, so while it is
  still getting further the app tries again every minute rather than waiting
  longer, and nothing it hasn't fetched yet is reported as skipped. If the
  server has a problem sending another device's latest list, changes to
  records your devices already share wait until it can, so the status says
  **Waiting to sync** even though anything new still arrived. A small
  **Details** line still names the step that stopped and the HTTP status, if
  you're curious. If this goes on for weeks, the expiry warning below is what
  tells you.
- **When a sync fails for a reason you need to deal with**, the status shows a
  warning and says why: the sync server can't store more right now (for
  example, your store is over the space it allows), something was too large to
  upload, the server refused what was sent or didn't accept the sync phrase, it
  sent a reply the app couldn't use, another device's latest list was missing
  or unreadable during a first connection (a problem on the server's side
  while fetching it is the calm kind above), or something went wrong inside
  the app. Each
  comes with what you can do about it, and — where it's known — a **Details**
  line naming the step that stopped and the HTTP status the server answered
  with. If the server refused what was sent, the advice depends on the server:
  on the Caller's Compendium server it means this version of the app is newer
  than the server, your changes are saved here, and they'll sync once the
  server is updated; on a server you run yourself, it asks you to update that
  server. These are not retried by themselves: waiting alone usually won't
  fix them, and when the sync server is full it is up to you to try again
  later. The **Sync now** button on the Collection, Programs and Glossary pages reports a
  failed sync the same way — calmly or with the reason — so you don't need to
  come here to find out.
- **Copy details** sits beside every warning. It puts a short code on the
  clipboard — something like `SYNC-STORE-FULL upload 507` — that you can paste
  into a message to whoever helps you. The code names the problem and nothing
  else: no phrase, no titles, nothing about your devices. Nothing is sent
  anywhere; you choose where to paste it.
- **When your store is almost full** — 80% or more of the space or the number
  of items the server allows — the status warns **Your sync store is almost
  full.** If **Skip unused imported dances** is still off, the warning offers
  a **Skip unused imported dances** button that turns it on, since imported
  dances are usually most of what a store holds.
- **Notices** appear under that last-synced line when a sync had something to
  report. A sync can finish successfully and still leave one of these standing,
  which is the point of them: the conditions they name are ones the app will
  not guess its way out of. You'll see a notice when the same record was
  changed on two devices in the same moment and isn't something you can pick
  a version of here (if it's listed under **Sync decisions**, choose there;
  otherwise edit either one to settle it); when something created here was kept rather
  than removed by a device that had never seen it; when something on *this*
  device has a date the app can't trust, so it isn't being sent anywhere
  (check this device's clock); when some dances here have saved figures or
  tunes the app can't read, so they aren't being sent (nothing is deleted —
  enter those figures or tunes again to send them); when another device is
  using a newer version of the app, so this device can't read some of what it
  shared — in a newer format, with details this version can't keep, such as
  new details inside a dance's figures (those dances are marked as having
  figures only a newer version can read), or as a kind of data this version
  doesn't have yet, in which case everything else from that device still
  arrives. That one is a warning, says
  how many of each kind of record are waiting when it can tell (for example "2
  programs, 1 setting"), lists only those records, and is fixed by updating the
  app on this device. Until you do, avoid editing those records here: this
  device still has its older copy, and an edit makes that the newer one, so for
  most records it replaces the other device's changes everywhere. The notice
  says so too. There is also a notice when records here carry other details a
  newer version of the app added, which this version keeps and shares back unchanged so they
  aren't lost when you edit the record here — that one is information only, the
  records still sync, and updating the app shows the details; when records from
  another device couldn't be used and were skipped; when another device's clock
  looks far off; when an
  update arrived while you were editing the same record, so it waits for the
  next sync; when another device is syncing but isn't taking changes from
  this one; and when this device is holding back a new kind of data because
  another device runs a version of the app that couldn't read it yet. That one
  names the device by its tag from **Other devices**, is information only —
  the data is safe here — and goes away once that device is updated or removed
  from **Other devices**, when the data starts syncing. Choose **See other devices**
  on it to open that list. Each notice lists the records it is
  about, the first few individually and the rest as a count, so you know
  which ones to look at. Dances, programs, authors, tags and venues are
  named by the title or name this device has for them, and one this device
  doesn't have is listed as not on this device; other kinds of record —
  settings, custom fields, difficulty levels, published sources, your own
  figures and your notes on figures — are listed by kind only. A notice about records
  from other devices also says how many devices they came from. A notice is
  only ever a message — it
  never blocks an edit, never holds up a sync, and there is nothing to dismiss.
  It stays until a sync no longer finds the condition, then goes away on its
  own. One kind is deliberately stickier: a record refused from another device
  is only mentioned once per run of the app, so its notice stays for the rest
  of that run rather than disappearing at the next sync and leaving you with
  nothing. Notices are not kept when you close the app; anything still true is
  reported again by the next sync.
- **"Needs you"** marks the notices that ask you to do something, and each
  has **Copy details** beside it. One is the newer-version notice above, which
  you fix by updating the app on this device. The other is a device that is
  syncing — it has shared its own changes at least twice since this device
  shared some — but still hasn't taken them. It names that device
  by its tag from **Other devices**, says how many changes it isn't taking,
  and has a button to open that list. Your changes are safe on this device
  either way. The usual causes are that the other device needs an app update,
  or that this device's date and time are wrong, so the other device refuses
  its changes as coming from the future. A device that simply hasn't been
  opened since doesn't raise this notice: it just shows changes waiting for it
  under **Other devices**. Like every notice, it never blocks anything and goes
  away on its own once the other device catches up.

  This notice can also point the wrong way for a while after an update. A
  device still on an older version of the app may say an *updated* device
  isn't taking some of its changes, and that the updated device may need an
  app update. This happens when the older device has set **App language**,
  **Reduce motion**, **Auto-size Perform cards** or Perform's stage theme. Those
  settings now stay on each device, so the updated device leaves them alone. To
  clear the notice, update the app on the older device.

  A dance in one of the new English country dance or square formations (such
  as duple minor, a three-couple longways set or a square), or one whose phrases
  are named, reaches a device on an older version as a record that couldn't be
  used, not as one waiting for an update. That device skips the dance, and any
  program or related-dance link that names it, until you update it there. If
  it already held an older copy of that dance, it keeps that copy, and editing
  it there, even just its notes or rating, replaces the newer version on all
  your devices: the formation, named phrases, meter, key, English or square
  figures and the other details the newer version added are gone. So update
  every device before you convert or edit English or square dances, and don't
  edit a program that names such a dance on the older device either. A dance's
  meter, key or improper mark alone doesn't hold it back: an older device
  keeps those and passes them on unchanged.
- These settings belong to this device. They are not synced to your other
  devices, and they are not included in a backup file, so restoring a backup
  file never turns sync on. A device set up from your
  [device's own backup](./backup-portability.md#your-devices-own-backup) is
  different: the copy carries them. On a phone or tablet the app turns Device
  Sync off when it can tell the copy was restored, as **A phone or tablet set
  up from a device backup** above describes; on a Windows, macOS or Linux
  computer, and from a backup it can't tell was restored, sync stays as it was
  in the copy.
- A few other settings depend on the screen they are used on, so they stay on
  each device too: **App language**, **Reduce motion**, **Auto-size Perform
  cards**, and Perform's stage theme and text size. Unlike the sync settings
  above, a backup includes them. Your theme and custom themes do sync. A
  device still on an older version of the app keeps syncing the language,
  **Reduce motion**, **Auto-size Perform cards** and stage theme settings with
  other older devices (text size never synced), but this device ignores what it
  sends. Until you update it,
  that older device may wrongly say this one isn't taking its changes; see
  **"Needs you"** above. A choice that was waiting under **Choose which
  version to keep** for one of those four settings from before you updated is
  dropped, since there is nothing left to choose.

**Connecting.** Once Device Sync is on, choose **Connect**, then either:

- **Create a new store** — you get a phrase to read aloud or share with your
  other device. You can replace it with one of your own: four words separated
  by hyphens. If you type your own, the screen asks you to keep personal
  information out of it — no names, addresses or birthdays — because the phrase
  goes to the server with every request and gets read out or typed on each
  device you connect. If your phrase also looks easy to guess, the screen says
  so. Neither warning stops you using it.
- **Connect to an existing store** — enter the phrase shown on the device you
  already set up.

The screen tells you which you're doing; it never guesses.

If you press **Back** after typing a phrase to connect with, changing the phrase
you were offered, or changing the server address, the screen asks **Discard
changes?** first. Pressing **Back** while the screen is connecting leaves
without asking.

The **Server** field is pre-filled with the Caller's Compendium sync server,
`https://athenaeum.callerscompendium.com/`; leave it alone unless you run your
own. If you change it, the screen warns you that whoever runs that server can
read, change, and delete everything you sync. Whichever server you end up on,
the status shows its address once you're connected. The address must start with
`https://` (plain `http://` is accepted only for `localhost` or `127.0.0.1`,
for testing a server on the same machine).

Along the way the screen explains three things worth knowing before you commit
to sharing a phrase. A second device using the same phrase can edit the same
records, and if both of you touch the same dance or program at once, one
edit silently wins — there is no merge and no warning. The phrase is where your
shared library lives rather than a password in front of it — there's nothing to
sign in to — so anyone you give it to, and anyone who simply comes by it, can
open that library: read everything you sync, change or delete any of it on
every device you've connected, and delete the whole store off the server. There
is no version of a phrase that does less. And nothing anywhere else records it:
lose it and the library stays where it is with no way back to it, and telling
someone the phrase can't be untold. Moving every device to a new phrase just
starts a second library elsewhere; the first one is still there for anyone who
kept the old phrase — see **Deleting the store** below.

Before connecting, you're offered an optional one-time backup of your library — accepting or
skipping it doesn't change what connecting does.

When connecting finishes, the app says so and tells you what actually happened
to the first sync: that it has finished, that it didn't finish and will try
again (with the reason, as on the status), or that it's waiting — for Wi-Fi if **Sync only on Wi-Fi** is on and
you're on mobile data, or for a connection if you're offline. It never claims a
sync is running while you read it. It repeats there that sync is not a backup,
and reports any duplicate dances the first connection merged.

**Disconnecting.** To stop syncing on this device without turning Device Sync
off, choose **Disconnect this device** and confirm. The device forgets its phrase
and the server it was using, and stops syncing: your library here stays as it
is, and your other devices carry on syncing with everything they have.
Disconnecting removes this device from the sync store if your other devices
already have everything from it. If they don't, it stays listed under **Other
devices** until you remove it there. That removal is one quick try made just
after the phrase is forgotten, and only on a connection that **Sync only on
Wi-Fi** would allow; it never holds up disconnecting, and if it can't be made it
isn't tried again. To reconnect — to the
same store or a different one — choose **Connect** again; you'll need the phrase,
so keep it somewhere safe, along with the server address if you changed it.
Each time this device connects, it makes up a new identifier for itself
rather than reusing the one from its last connection, so if an entry from an
earlier connection was left under **Other devices**, it stays there until you
remove it.
Disconnecting really does forget the phrase, so copy it from **Your sync phrase**
first if it isn't written down anywhere else. Turning **Device Sync** off and on again, by contrast, keeps this device
connected.

**Your other devices.** **Other devices** lists everything else connected to
this store, and lets you remove one you no longer use — a phone you've replaced,
or one that's been lost. Removing a device frees the place it was taking up
straight away; a store holds 32 devices, so a run of replaced phones can
eventually leave no room for a new one. The store also drops that device's list
of what it shared, though the shared items themselves are cleared up later, in
the server's own time, so the space they use doesn't come back immediately.
Nothing is deleted from the removed device, and nothing is deleted from yours.

Removing is for a device that's genuinely gone. It doesn't disconnect anything
and it isn't a ban: a device that's still running will publish its list again
the next time it syncs and reappear in this list, and any device can connect to
this store again with the phrase. To stop a device syncing you have to
disconnect it on that device.

Each device makes up its own random identifier, and a new one every time it
connects, so the list shows each device as a short tag from that identifier —
"Device 7c02Lm", say — never a name. This device isn't in the list, but its own
tag is shown above it ("This device: k7mQ2x"), so you can look it up in the list
on your other devices. Under each device you'll see when it last shared changes
— today, a number of days ago, or roughly how many weeks — rounded to the day,
never a time; and, if some changes from this device haven't reached it yet, how
many are waiting for it. Those lines come from this device's last sync, so a
device that sync couldn't see, or one that connected since, shows its tag only
until the next one.

A device that disconnected and connected again can appear twice: once for its
earlier connection, which no longer changes and so never shares anything new,
and once for its current one. If you can't tell which is which, it's safe to
leave them, but an extra entry isn't free. It takes one of the 32 places, and
the store keeps the items it shared until it's removed. Because it still has
everything this device had shared before it disconnected, its "waiting" line
counts only what changed since. Removing an entry you know is an old connection
avoids all of that.

**Deleting the store.** **Disconnect all devices and delete the store** removes
everything the store holds from the server, for every device at once, and it
can't be undone. Your library stays on this device and on each of your other
devices, but anything that had only ever reached another device through syncing
won't arrive here. This device disconnects and forgets its phrase; your other
devices find the store gone the next time they sync and ask what to do next,
the same question as any store that's no longer there (see below).

If the store is deleted but this device can't disconnect from it, a message says
so: the store is gone and can't be brought back, and this device still holds its
phrase. Choose **Disconnect this device** to finish.

This is what to use when you want to stop using this store's address. The
phrase is that address, and it can't be changed or taken back, so there are two
steps, and neither does the whole job on its own. Deleting the store is the only thing that removes what
the store holds straight away — moving your devices to a new phrase on its own
leaves the old store where it is, for anyone with the old phrase. And to keep
syncing, set up a new phrase on each device — reconnecting with the old phrase
puts a new store back at the same address. Deleting is not the answer to
running out of room, though: remove a device you don't use instead.

If a store this device used to sync with is no longer there, the app asks what
to do: it may have gone unused past its 30-day limit, or it may have been
removed — the app can't tell which. You have three choices:

- **Set up with a new phrase** — this device disconnects from the old phrase
  and opens **Connect**, where you create a new store or connect to one you've
  already set up on another device. This is the way to stop using the old
  store's address: do it on each of your devices. If you back out of
  **Connect**, this device stays disconnected, as after **Disconnect this
  device**.
- **Reconnect** — creates a new store at the same address, with the same
  phrase, and sends your whole library to it. If another device that has the
  phrase got there first, this device joins that store instead.
- **Not now** — see below.

Reconnecting re-sends your whole library, so it follows **Sync only on Wi-Fi**
like everything else: on mobile data with that setting on, nothing is sent and
the app points you at the setting, with the question still waiting once you're
back on Wi-Fi. If a reconnection doesn't go through, the question comes back
and says so, and you can try again or leave it. Declining makes no network
request and leaves the choice for later. Sync then **pauses**: the status says
so and keeps saying so, and automatic syncs stop running rather
than asking again every time. Nothing is lost while it is paused. When you
want to decide, choose **Sync now** in this section — that reopens the same
question, and the paused line goes once a sync completes.

**Venues sync partially.** A venue's name, website, schedule, and notes sync
like everything else, but its address and both contact blocks stay on each
device — there's no channel for them to travel through. While Device Sync is
on, the [venue](./glossary.md#venue) editor shows a note on a venue whose
address and contact fields are blank, naming exactly those fields. (Notes
does sync — if you've put contact information there, it travels with the
note.)

### New kinds of data wait for every device

Some things this version syncs can't be read by earlier versions of the app:
your [own figures and terms, and your notes on built-in
figures](#glossary-and-custom-figures), the Custom Figures setting, your
shorthands for your own figures, and your [saved
searches](./collection.md#save-a-search-and-use-it-again), your [event
rules](#event-rules), your [program templates](#program-defaults), the
[Suggestions](#suggestions) settings, your [Swap a dance](#perform-mode)
choices, and the [Weekends and series](#weekends-and-series) switch. They start
syncing only once every device
connected to your store has an up-to-date app. Until then changes to them
aren't sent to your other devices, and nothing already on a device is removed;
you can keep using and editing them on each device.

While something is held back, Device Sync shows a note naming the device that
is holding it back, by its tag in **Other devices**. Update the app on that
device, or remove it from **Other devices** if you no longer use it, and they
sync on the next pass. Nothing is lost or deleted while they wait. Holding
data back never stops this device receiving what other devices send.

Because of this, the screen for connecting a device says **Every device needs
an up-to-date app**: update each device before you connect it, since one on an
earlier version may not be able to connect.

### Choosing which version to keep

When the same item is changed on two of your devices before they've synced,
the newer change wins: the whole item, on every device, without asking — the
other device's change to it is gone. That's the rule for dances, programs,
venues and almost everything else, and it's why sharing a phrase isn't the same
as working together on a library.

The app asks you instead in two cases, where it can't tell which change you
meant to keep:

- **Both changes have the same time** — the same setting changed in the same
  second on two devices, say. Neither is newer, so both versions stay as they
  are until you choose.
- **A whole set kept in one setting** — your dialects, custom themes,
  walkthrough snippets, or one of your sets of shorthands, changed on both a
  laptop and a phone. Taking the newer
  one would throw away the other device's whole set, so the app asks however
  far apart the two changes were (see below).

It only asks when the versions differ in something you can see. When they look
exactly the same — the same author added on two devices before they
synced, say — the app keeps one of them for you, the same one on every device,
and doesn't ask.

- On the **Collection**, **Programs** and **Glossary** pages, the **Sync now**
  button shows a number badge while anything is waiting for your choice. When a
  sync you started finds something new to choose, the choice opens straight
  away.
- In **Device Sync**, **Choose which version to keep** lists everything that's
  waiting.

For each item you see **This device** and **Another device**, with a short
description of each version and, when they were changed at different times,
when each was last changed. Under them, a line sums up what differs — for
example "1 only on this device · 1 only on the other device" for a list such
as your shorthands, or "Differs in: Figures, Calling notes" for a dance.

To see exactly what's different, look at the comparison. With one item it's
shown straight away; with several, choose **Show differences** on an item. The
comparison shows:

- for a list such as dialects, themes, shorthands or walkthrough snippets: what
  is only on this device, what is only on the other device, and what both have
  but differently — with the two versions side by side. For a dialect, that
  means the terms that differ in each section; for a theme, whether it's light
  or dark and each color that differs;
- for a dance: each detail that differs, with both versions. Figures are
  compared line by line under the part of the dance they start in (A1, A2, B1,
  B2), and figures that match aren't repeated; when a figure reads the same in
  both, its note, its own walkthrough or wording, or its beats show what
  differs. Links show where they go, what kind they are and whether they join
  the related-dance group; published sources show their page and number; and
  **Origin** shows where the dance came from and its license;
- for a program: each detail that differs, then the dances only one version
  has (a dance is matched by which dance it is, not its title, and repeats are
  counted), whether the dances they share are in a different order, and
  whether their timings, alternates or other details differ;
- for a tag, venue or author: each detail that differs, such as a tag's
  color or a venue's sponsor, schedule or price.

Nothing is selected for you. Pick the version you want for each item, then
choose **Keep selected**; with several items, **Keep all
from this device** or **Keep all from the other device** fills in every choice
at once, and you still confirm. **Cancel** closes the list and changes
nothing.

The version you keep becomes the newest edit, so your other devices take it
the next time they sync and stop asking — with one exception for the sets
described next. If you choose on two devices before
either has synced, the later choice wins — unless you made different choices
in the same second, in which case you're asked again.

Your dialects, custom themes, figure shorthands and walkthrough snippets are
each one whole set. Your shorthands for combinations are one more, with its own
limit. If both devices changed one, you can keep either device's set, or choose
**Combine both** to keep everything from both. If both devices have the same
item — the same dialect, say — but changed it differently, the app asks you
which version of that item to keep before it saves. **Combine both** isn't
offered when the combined list would be longer than the app keeps (128
dialects, 500 in any one shorthand set, or 2,000 snippets); it says so instead.

Once you choose for one of these sets, the device where you chose stops asking
about it, even if the other device hasn't synced yet. The other device, if it
also changed that set, asks you once more the next time it syncs, because it
can't tell your choice apart from an ordinary change. That doesn't happen if you
kept that device's set. When it asks:

- keep the version you chose on the first device, and neither device asks
  again;
- keep that device's own set, and it saves that set as a new version, which
  your first device hasn't chosen against, so the first device asks you again.

**Changing your mind.** After you save your choices, a message offers **Undo**
for a few seconds. It reopens the items you just decided with the versions you
chose between, and nothing changes until you choose again and save — closing it
leaves your earlier choice in place. If something newer has arrived from
another device in the meantime, Undo tells you so and leaves things as they
are.

### Sync decisions

- **Sync decisions**, under **Device Sync** while a store is connected — review
  conflicts that Device Sync couldn't settle on its own, and choose how each one is resolved. Three kinds of
  conflict offer a decision:
  - **A device deleted something another device still has.** One of your
    devices deleted an author, tag, custom field, or difficulty level
    that this device had already created on its own under the same name,
    before either device had seen the other's copy. **Merge** accepts the
    deletion, so this device's copy goes too. **Keep both** gives this
    device's record a new, distinct name so it survives alongside the
    deletion. Dances never enter this decision; they use the dance one below.
  - **Another device renamed a record onto a name this device already uses.**
    Both records already exist here — they may well be two different people or
    two different tags — so nothing is merged behind your back. **Merge** keeps
    one record and points everything that referred to the other at it.
    **Keep both** asks you for a new name for the record that currently holds
    the name, and then applies the other device's rename. Until you choose, the
    other device's change is not applied.

    You aren't asked when the tag or author holding the name has been
    deleted: a deleted one gives the name up, and the rename goes ahead. Nor
    are you asked while the record holding the name is already on its way to
    another name; the rename waits until it has moved, then applies. If the
    clash goes away before you choose, for example because you renamed one of
    the two yourself or the other device renamed its record again, the
    decision leaves the list after the next sync.

    Merging two authors is the one case that loses something: an email
    address, location, and deceased marker are kept only on your own device and
    are never sent to your other devices, so the ones on the record that is not
    kept cannot be recovered. The app asks you to confirm before this happens.
  - **Two devices independently created dances with the same title but
    different choreography.** This turns up when a device first connects to a
    store that already has dances in it. **Merge** combines the two dances into
    one. **Keep both** renames one of the dances so both are kept separately.
  Any other kind of conflict is listed and kept as it is, with no action to
  choose. When the same item was simply changed differently on two devices,
  you choose between the versions instead — see
  [Choosing which version to keep](#choosing-which-version-to-keep).

