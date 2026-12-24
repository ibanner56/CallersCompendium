# Privacy Policy (mirror of the published page)

> **Published.** The live, authoritative version of this policy is the page at
> <https://callerscompendium.com/privacy/>, served from
> `site/privacy/index.html` (part of the existing GitHub Pages site) — that is
> the copy the stores link to. Use that URL in both App Store Connect and the
> Play Console; both stores require a working privacy-policy link before you can
> distribute, even for beta/testing tracks. This markdown is a human-readable
> mirror of that page for review and history. There is no build step that
> generates one from the other, so **any policy change must be made to both
> `site/privacy/index.html` and this file, keeping their wording, the effective
> date and the last-updated date in sync.** This is not legal advice.

---

## Privacy Policy for Caller's Compendium

**Effective date:** December 24, 2026 · **Last updated:** December 24, 2026

Caller's Compendium ("the app") is a free, open-source, local-first application
for dance callers, developed by Isaac Banner ("we," "us"). This policy explains
what data the app does and does not handle. The short version: **the app has no
accounts or tracking and keeps your collection on your device.** Optional Device
Sync can also store selected shareable content on a configured sync service for
app functionality; it is not linked to your identity.

### 1. Data we collect

Device Sync is optional. When you enable it, the app transfers selected
shareable content — including choreography, programs, tags, and shareable
settings — to a configured sync service for app functionality. This is
**Other User Content** and is not linked to your identity.

**Names of other people in your collection.** Your collection records the people
credited in the dances and programs you call: choreographers, the authors of
published sources, and the callers and bands billed on a program. Those names
are personal data about people who do not use the app. We carry them because
attribution is the reason the field exists — a dance without its choreographer
is not usable, and the credit is already published wherever the dance or event
is published.

This follows established practice for published authorship. Library catalogues
treat an author's name as personal data about that author and justify publishing
it, rather than treating publication as making the data non-personal. See, for
example, the [National Library of Scotland's privacy notice for catalogue
records](https://www.nls.uk/privacy/catalogue-records/), which records
name-authority data as personal data processed in the public interest, with a
right of objection and a disclosed international transfer to the Library of
Congress.

We do not collect account or identity information, sell information, or use
content for advertising or tracking. The app has:

- **No user accounts and no sign-in.**
- **No analytics, tracking, or telemetry.**
- **No advertising and no advertising identifiers.**
- **No third-party tracking SDKs.**

### 2. Where your data lives

Everything you create in the app — your dance collection, programs, custom fields,
dialects, themes, and settings — is stored **locally on your device**. It is under
your control. If you enable Device Sync, selected shareable content is also
stored by the sync service you configure so it can be synchronized.

The sync service also stores a random identifier for each connected device,
which the device makes up itself and replaces with a new one each time it
connects to a store, together with when that device last shared changes. They
are kept until that device is removed from the store or the store is deleted or
expires. The identifier names a connection, not a person: it contains nothing
about you or your device.

The service operator can read the plaintext synchronized store if they choose to.
A break-glass access path exists for abuse investigations, and every use is
logged before anything is read, including what it reads: which device's index
of synced items, or which synced item by a hash of its content, but never the
content itself. The derived sync storage path, the store version, the device
identifier and the content hash in that log become eligible for nulling after 30
days of access and are nulled by the next hourly sweep; after that each use
becomes a timestamp-only aggregate row, and each item requested keeps only its
time and whether it was an index or an item. Ordinary diagnostic events that contain
store-derived metadata become eligible for removal after 30 days and are
removed by the next hourly sweep. They never include request bodies, record
content, or sync phrases.

Device Sync does not transfer structured venue street address, city, region,
country, postal or ZIP code, or contact name, phone, or email fields. **Freeform
venue notes** are shareable, however, and can contain names or phone numbers;
avoid putting private contact information there.

Some fields are never sent to a sync service and are left out of shared
content. A choreographer's email address, location, and deceased flag, and a
venue's street address, city, state or region, postal code and country are
excluded, except that a calendar (.ics) export includes the venue's address when
you tick that option for that export. Venue contact names, phone numbers and
email addresses are also excluded from shared content unless you explicitly
choose to include them. All of these fields
are still included in a complete backup file, which stays under your control.
Notes fields are shared, so a contact detail typed into a note travels with the
note.

You can export a complete backup to a single file (a plain, human-readable JSON
file carrying a built-in SHA-256 integrity checksum that catches accidental
corruption — not encryption, and, because the checksum travels inside the file,
not a safeguard against deliberate tampering) and restore it on another device. Those backup files
are created and kept by you; we never receive them.

**Your device's own backup.** Separately from the app's backup file, your phone,
tablet or computer can back up the app's data along with your other apps. The
app does not opt out of Android's backup: if backup to your Google account is
turned on in your phone's settings, Android can copy the app's data there, and
moving to a new phone with Android's transfer can copy it to the new phone. Nor
does it exclude its data from Apple's backup: on iPhone and iPad, an iCloud or
computer backup of the device, and moving to a new iPhone or iPad from the old
one, can copy it too.
These copies hold the app's stored data, including what the app's own backup
file leaves out: your calendar address, your Device Sync settings (whether sync
is on, and which store and server it uses), edits you have not saved yet, and
the app's diagnostics log. Restoring one, or setting up a new phone from one,
puts all of it back. On a phone or tablet, when the app can tell the copy was
restored, it forgets the identifier of the device the copy came from and turns
Device Sync off. It can't tell for a backup made before the app had been opened
on a version later than 0.10.0; from such a backup, and on a Windows, macOS or
Linux computer, the restored copy keeps that identifier. These copies are
made and kept by your device's system and your Google or Apple account, under
their settings, not by us; we never receive them.

### 3. Network connections the app makes

The app works fully offline when Device Sync is disabled. When it contacts the
internet, it does so only in the cases and for the purposes described below:

- **Published collections you choose to browse or import.** The app fetches the
  catalog and archives of developer-published dance collections so you can review
  and import them locally. It does not upload your collection to obtain them.
- **Imports you initiate.** When you choose to import dances or programs from an
  online source — such as The Caller's Box, ContraDB, or a link/ID you provide —
  the app requests that content directly from that third-party service so it can
  be added to your local collection. Your use of those services is subject to
  their own terms and privacy practices. The app requests only the resource you
  ask for; it does not send them your collection or personal data.
- **Optional update check.** The app can check whether a newer version is
  available by requesting a small, public update-information file. It runs when
  you choose **Check for updates** in Settings (an app installed from an app
  store has no such button); automatic checks are **off by default** and run
  only if you turn them on. It downloads
  version information only; it does not send us any information about you or your
  data.
- **Optional calendar import at startup.** If you give the app the address of
  your own online calendar, it reads that calendar when you ask it to. It can
  also read it once each time the app starts, but this is **off by default** and
  only runs if you turn it on in Settings. Either way the app requests only that
  calendar from the service that hosts it, sends it nothing about you or your
  data, and does not send the address to us. A program imported from your
  calendar keeps a scrambled stamp of the calendar's address, never the address
  itself, so the app can tell which calendar it came from; the stamp travels
  with the program to your other devices through Device Sync and is kept in your
  backups.
- **Optional Device Sync.** When you enable it, the app contacts the configured
  sync service to synchronize selected shareable content for app functionality.

As with any internet request, a service the app contacts can see your device's IP
address and standard request information, as is technically necessary to deliver
a response. We do not use that information to identify or track you.

### 4. Permissions

The app requests network (internet) access, used for the purposes in Section 3.
On iPhone and iPad it can also ask to use your **camera**, and on Android it
can open your phone's own camera app, which needs no permission. Either is used
only when you choose to take a photo in the app, such as of a dance card to read
its figures or of a dance's QR code to import it. The photo is read on your
device and deleted as soon as it has been read. It is never sent to us or anyone
else, and the app does not save it to your photo library. On Android, some
camera apps also keep their own copy of the photo in your gallery; check that
app's settings if you don't want one. You can also choose a picture you already
have with **From an image…** or **Dance code from a picture…**; it too is read on
your device and never uploaded, and on iPhone and iPad the system photo picker
passes the app only the picture you choose, without access to your photo
library. The app does **not** request access to your microphone, location,
contacts, photos, or similar sensitive device data.

### 5. Sharing between your own devices

If you share a program or dances with another person or device (for example via
AirDrop, "Open with," or a share sheet), that transfer happens directly through
the sharing mechanism you chose on your device or platform. It does not pass
through us, and there is no public feed, messaging, or social component in the
app.

### 6. Children's privacy

The app is a utility for dance callers and is not directed to children. We do not
knowingly collect personal information from children.

### 7. Your control over your data

Your local data remains under your control:

- Delete individual items in the app, or uninstall the app to remove its local
  data from your device. Uninstalling does not delete a copy your device's own
  backup has already made (Section 2); your device's backup settings manage
  that.
- Export a backup at any time to keep or move your data yourself.
- Disable Device Sync when you no longer want the app to synchronize selected
  content.

When Device Sync is enabled, the configured sync service holds the selected
content for as long as the store keeps receiving requests addressed to it, then
reaps it after 30 days of disuse. Unreferenced uploads are protected for 24 hours while
they can still be published, but deleting the store requests immediate removal.
If physical removal fails, a durable cleanup record retries it on later requests
and hourly sweeps.
The access log's derived sync storage path, and the identifiers of what was
requested, become eligible for nulling 30 days after access and are nulled by the
next hourly sweep; it retains a timestamp-only aggregate row after that, and
for each item requested only its time and kind. Ordinary diagnostic events
become eligible for removal after 30 days and are removed by the next hourly
sweep. They contain no content or sync phrases.

If we have reason to believe that content in a store is illegal or abusive, we
may suspend that store. While it is suspended, no device can read, change or
delete it, and we keep its content past the 30 days above, until we lift the
suspension or delete the store. We may report the content to the authorities, or
to an organization that receives such reports, and give them a copy where the
law requires or allows it. After we delete a suspended store, we keep only its
derived sync storage path and the date of the suspension, so that its sync
phrase cannot be used again, until we lift the suspension.

### 8. Open source

Caller's Compendium is open source under the AGPL-3.0-only license. You can inspect
exactly what the app does — including every network request — in the source code
at <https://github.com/ibanner56/CallersCompendium>.

### 9. Changes to this policy

If this policy changes, we will update the effective date above and post the new
version at this URL. Material changes will also be noted in the app's release
notes.

### 10. Contact

Questions about this policy or the app's privacy practices:
**compendium@contra.dance** — or open an issue at
<https://github.com/ibanner56/CallersCompendium/issues>.

Questions or objections about names in a collection should be directed to the
person or organization controlling that collection. Questions about handling by
a configured sync service should be directed to that service's operator.
