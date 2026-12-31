# Imports & migration

This guide shows you how to bring dances *into*
[Caller's Compendium](./glossary.md#callers-compendium): one dance at a time
from an online archive, a whole list of titles at once, a curated published
collection, a file or code another caller shares with you, your own
spreadsheet or typed notes, or your whole library from Caller's Companion or
Dance Organiser.
Every import shows you what it found before anything is added, and offers
**Undo** afterwards.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold**, like **Settings**, **Import…** and **Choose file…**. The
> first time a dance term appears it links to [App terms](./glossary.md), so
> you can get a plain-language definition without losing your place.

## Choose your import

Find what you have in the left column, then follow the link.

| What you have | Where to go |
| --- | --- |
| A dance on [The Caller's Box](./glossary.md#the-callers-box) or [ContraDB](./glossary.md#contradb) you want to find | [Search an archive online and import a dance](#search-an-archive-online-and-import-a-dance) |
| A link to a dance on either archive, or its ID number | [Import a dance by link or ID](#import-a-dance-by-link-or-id) |
| A list of dance titles (a set list, a handout) | [Bring in a list of dance titles](#bring-in-a-list-of-dance-titles) |
| A ready-made collection of dances to start from | [Import a published collection](#import-a-published-collection) |
| A `.ccshare` or `.json` file another caller sent you | [Import a Caller's Compendium file](#import-a-callers-compendium-file) |
| A dance code (QR code) on someone's screen or in a picture | [Open a dance someone shows you as a code](#open-a-dance-someone-shows-you-as-a-code) |
| A spreadsheet of your dances | [Bring in your own spreadsheet](#bring-in-your-own-spreadsheet) |
| Dances typed up in a text or Markdown file | [Bring in dances you typed up](#bring-in-dances-you-typed-up) |
| A dance on paper: an index card, a book page | [Bring in a dance from a photo](#bring-in-a-dance-from-a-photo) |
| A Caller's Companion `.USR` library | [Bring your library across from Caller's Companion](#bring-your-library-across-from-callers-companion) |
| A Dance Organiser database (`DanceOrg.mdb`) | [Bring your dances across from Dance Organiser](#bring-your-dances-across-from-dance-organiser) |
| A set list you want as a program, or a ContraDB event | [Importing whole programs](#importing-whole-programs) |
| A newer version of a dance you already have | [Re-import an archive dance to pick up a correction](#re-import-an-archive-dance-to-pick-up-a-correction) |
| A backup of your whole library | [Move your whole library: backup and restore](#move-your-whole-library-backup-and-restore) |

### Where to find Import

Most imports start on one screen, **Import dances**. You can open it three ways:

- In **Collection**, choose the **Import dances** button in the toolbar. (On a
  narrow screen it may be in the **More actions** menu.) While the sample dance
  is your only dance, the **Bring your dances in** card at the top of the list
  has the same button.
- Open **Settings ▸ General**, and under **Import** choose **Import…**.
- On a Mac, choose **File ▸ Import Dances…** in the menu bar.

At the top of the screen, **Source** says what you are importing from. It
starts on **The Caller's Box**. Choose another source from the list:
**a list of titles**, **ContraDB**, **a Caller's Compendium JSON file**,
**a Caller's Companion .USR file**, **a Dance Organiser database**, **your own
spreadsheet (CSV)**, **your own text or Markdown file** or **Published
collections**. If you paste a link the app recognizes before you have chosen a
source, or choose a file of a kind it recognizes, it switches the source for
you.

## What every import promises

**Nothing changes until you say so.** Every import first shows you what it
found on a review screen, and nothing is written to your
[collection](./glossary.md#collection) until you confirm. Afterwards the
summary offers **Undo**. See
[Review before anything changes](#review-before-anything-changes).

**Bringing a dance in never loses the dance.** When the app reads a dance from
another source, it turns the [figures](./glossary.md#figure) it recognizes into
structured moves you can search and rework. Anything it doesn't recognize, such
as an unusual phrasing or a note tucked into a line, is kept word for word as an
[unrecognized figure](./glossary.md#unrecognized-figure) instead of being
dropped. A dance can arrive entirely as plain text and still land safely in your
collection, searchable and ready to tidy up later.

The app shows you where that happened. A figure kept word for word carries a
small warning badge beside it, on a dance card, in the editor and in Perform
mode. Hover over it, or select it on a touchscreen, and it explains itself:
**Couldn't recognize this call — kept exactly as written as an unrecognized
figure.** The badge is a shape, not only a color, and screen readers announce
it.

You don't have to fix these lines. A verbatim figure calls perfectly well; the
badge only tells you the app can't search or count beats for that line the way
it can for a recognized move. Once you rewrite such a figure's text yourself in
the editor, it is your own wording: the badge goes away, and
[Re-check unrecognized figures](./authoring.md#fix-figures-an-import-could-not-read)
leaves it as you wrote it. You can also
[create a rule for it](#read-an-import-with-your-rules).

**Your data stays on your device.** Caller's Compendium is local-first: there
is no account, and nothing you do is sent anywhere for tracking. An online
search or a dance import reaches out to the archive once, when you ask it to.
When you choose a file on iPhone, iPad or Android, the system's file picker
gives the app a copy of it; the app deletes that copy once it has read the
file, and your own file is left as it is.

## Bring in single dances from an online archive

Caller's Compendium can reach two community archives,
The Caller's Box and ContraDB, in two ways: a live **online search**, and
importing a single dance **by its link or ID number**. Both need an internet
connection, and both bring in **one dance at a time** so you can look before
you keep it.

### Search an archive online and import a dance

1. Open **Collection**.
2. Select the **Online search** button at the end of the row of search tools
   above the dance list. While online search is on you are searching the
   archive, not your own collection, so your local filters don't apply.
3. Choose which archive to search, **The Caller's Box** or **ContraDB**.
4. Choose **Title**, **Author** or **Figure** in the **Search in** menu, then
   type in the search box. Results appear as you type. Curly and straight
   quotes and apostrophes, and the different dashes, count as the same, and
   upper or lower case doesn't matter. Accented letters must still be typed
   with their accents (`Déjà vu`, not `Deja vu`).

   With The Caller's Box you can also narrow by the figures a dance contains,
   using the same **By phrase** panel as a local search. With ContraDB you can
   use the **Advanced** panel to find dances by their figures; a dance must
   match both the Advanced query and any text you typed. The
   [Collection & search guide](./collection.md#search-across-your-dances)
   explains how each option matches, and what ContraDB can and can't run.
5. Select a result to open a **preview** of that dance. While it loads you can
   choose **Cancel** (or go back) to return to your results. The preview names
   the dance's author, as the dance will once imported. Leaving **Online
   search**, by turning it off or by following a tag or a Repertoire number to
   your own dances, closes the preview along with the results.
6. If it's the one you want, choose **Import**.

A message confirms the import: **Imported "…"**. It offers **Undo** while it is
showing, which takes the dance back out. A dance you have since added to a
program, or changed, is kept as it is.

If you already have the dance, the app tells you so instead of adding a second
copy. It may say **"…" is already in your collection**, or ask how to bring it
in; see [Avoiding duplicates](#avoiding-duplicates). If you choose **Same dance
(update existing)** there, the message says **Updated "…" with the online
version** rather than **Imported**, and **Undo** puts your own version back.

**Caller's Box results only include dances whose figures it will share.** Not
every dance in The Caller's Box has its choreographer's permission for the
figures to be shown: for some, the Box can search the figures but not display
them. Those dances would come in as a title and a formation with no figures at
all, so a Caller's Box search leaves them out. About three in ten of the dances
matching a typical search are affected, so if a dance you know is in the Box
doesn't appear, this is the likely reason. You can still bring such a dance in
deliberately by [importing it by link or ID](#import-a-dance-by-link-or-id):
you get its title, formation, notes and links, and the review screen tells you
the figures weren't available. ContraDB has no such restriction.

### Import a dance by link or ID

If you already have a dance's web address, or even its number, you can import
it directly:

1. Open **Import dances** (see [Where to find Import](#where-to-find-import)).
2. Under **Source**, choose **The Caller's Box** or **ContraDB**.
3. In **Dance URL or id**, paste the dance's web address (for The Caller's Box,
   a `dance.php?id=…` link; for ContraDB, a `…/dances/N` link) or type its ID
   number, such as `1`. Then choose **Fetch**. If you skipped step 2, pasting an
   address the app recognizes selects the matching source for you; a source you
   chose yourself is kept.
4. Review the dance and commit it, as described in
   [Review before anything changes](#review-before-anything-changes).

The app reads each archive's public dance page, so it depends on how that page
is laid out. If a page changes, or a dance has no figures listed, the dance
still comes in with whatever the app could read (its title, formation and
notes). That is how you can bring in a Caller's Box dance whose figures the Box
won't share, even though online search leaves those out.

Dances from The Caller's Box and ContraDB come in as contra dances. A figure
line contra's figures can't read is tried as English figures and then as a
square call's name, as a line you type is (see
[Free-text entry](./authoring.md#free-text-entry)): `Robins cross right
shoulder` becomes the English cross, and The Caller's Box's `Sweep a
quarter: With partner, shift clockwise 1/4 around group of four` becomes
the square call sweep a quarter with the explanation as its note, as does its
`Broken circle left 1/4 (women draw neighbor clockwise 1/4)`. It is
taken only when the whole line
reads as that type's figures and contra has no figure like any of them. A line
of several steps in a Caller's Box dance that contra's figures can't read, such
as `(8) Ones lead down through twos; separate; cast up to place`, becomes one
[sequence](./glossary.md#sequence) of 8 beats when every step reads. One with a
step that forms a wave stays text. A
line where two things happen at once (`A || B` in a Caller's Box dance, `A
while B` in a ContraDB one) that is not taken whole has each side tried on
its own the same way, and one neither side of which is a figure stays one line of
text. An `A while B` line in a Caller's Box dance is split
only when both sides read: `Neighbor do-si-do while ones arch` is a do si do
and an arch, at the same time. Whatever is not taken is kept as text, as before.

In a contra dance you import from another app or site, a spreadsheet, a text file
or a photo, or from lines you
[paste into the editor](./authoring.md#add-several-figures-at-once), a line that
only says which way the dancers face, such as `Face partner`, is not a figure of
its own. With no beats, it says how the figure above it ends, or becomes that
figure's note. With beats, it ends a walk down or up the hall. Otherwise it is
kept as text: with beats after any other figure, for example, or with nothing
above it.

The Caller's Box writes the order a line of four stands in with letters, as in
`go down the hall (W2-M1-W1-M2)`. That order goes in the walk's note, with your
names for the roles: "second robin, first lark, first robin, second lark".

To have every dance you import tagged automatically, with a "no card" tag for
example, choose the tags under **Settings ▸ Defaults ▸ Import defaults**. See
[Settings](./settings.md#import-defaults).

### What comes with a Caller's Box dance

A dance from The Caller's Box brings more than its figures, however you import
it (a search, a link or ID, or a list of titles):

- **Links.** The dance links to its page on The Caller's Box, to every video
  the Box lists for it, and to each place it was published that the Box gives
  a web address for, such as its ContraDB entry or a mailing-list post. A video
  of the dance danced apart is labeled **Virtual**, and a video of a variant is
  labeled **Variant** with what the variant changes.
- **Status.** A dance the Box marks as deprecated or broken comes in with the
  status **Deprecated** or **Broken**.
- **Other titles.** The dance's other names become its other titles.
- **Interpreters.** The people who interpreted the dance are credited as its
  interpreters, and added to your list of authors when they are not in it
  already.
- **Calling notes.** The Box's calling notes come first, then its music, the
  dances it is based on (under "Based on:"), and every place it appeared (under
  "Appears in:"), each with its volume, issue, page, date and the title the
  dance appeared under there. The Box keeps most book
  and PDF addresses to itself, so many of those places are listed only here.
  The notes end with "Imported from The Caller's Box."

A dance already in your collection keeps its own links, status, notes, other
titles and interpreters when you
[re-import it](#re-import-an-archive-dance-to-pick-up-a-correction), which
brings in only its figures, formation and progression.

### What the app will and won't fetch

Anything you paste is treated with caution, because a link can point anywhere.
When you give the app a web address to fetch:

- **It must be `https`.** A plain `http` address is refused rather than fetched
  over an unencrypted connection, and so is a redirect that drops back to
  `http`.
- **It must be a real place on the internet.** An address that points back at
  your own machine or your local network is turned away with *That URL points
  to a network location the app can't import from.*
- **It must belong to the source you chose.** A Caller's Box import accepts
  links from `ibiblio.org` or `www.ibiblio.org` under that site's
  `/contradance/thecallersbox/` path; an `ibiblio.org` link outside that
  archive is not a Caller's Box link. A ContraDB import accepts links from
  `contradb.com` or `www.contradb.com`. Paste a link from anywhere else and a
  message names what does work, or you can type the dance's ID number instead.
  This holds for the whole fetch: if the archive forwards the app somewhere
  else, that address must belong to the same source too, or the import stops
  with a general message (the address came from the archive, not from you, so
  there is nothing for you to retype).
- **Redirects and size are capped**, so a link can't bounce the app around
  forever or hand it an endless download.

A refusal never repeats the address back to you, so a link that happens to
contain something private doesn't end up on your screen or in a log.

A [calendar address](./programs.md#import-programs-from-your-calendar) follows
the same rules, except that it may be on any host: it is your calendar, not an
archive. A `webcal://` address is fetched as `https://`.

## Bring in a list of dance titles

If you have a list of titles written down, such as an evening's set list, a
workshop handout or dances a friend recommended, you can paste the whole list
at once and let the app find them, **without** building a program.

1. Open **Import dances** (see [Where to find Import](#where-to-find-import)).
2. Under **Source**, choose **a list of titles**.
3. Paste your titles into **Dance titles, one per line**. A count under the box
   shows how many titles it will look up. Then choose **Review import**.
4. The app checks each title against your own collection first, then searches
   The Caller's Box for anything you don't already have. It shows its progress
   (**Searching 3 of 12…**), and you can choose **Cancel** at any point;
   nothing has been added yet.
5. Review what it found and commit, as described in
   [Review before anything changes](#review-before-anything-changes).

**Every title you pasted is listed on the review screen**, grouped by what
happened to it:

- To import: the archive has exactly one dance with exactly that title.
  It gets the usual review row, so you can look before you keep it, change what
  it does, or skip it.
- Needs a choice: several dances in the archive share that exact title.
  Each one is listed under the title ("… — pick one, or leave it
  skipped"), all set to **Skip**, so you can choose the one you meant.
- Already in your collection: you have it, so there is nothing to import.
  The app says which dance it matched and who wrote it, since two different
  dances can share a title.
- Not found, with the reason: the archive has no dance by that name, it
  only found near matches, it couldn't reach the archive just then, or the
  line was too long to be a title. Each calls for different follow-up, so the
  reason is always shown.

A few things to know:

- The app only takes a dance when the title matches exactly. Near matches are
  never imported on a guess.
- The search leaves out Caller's Box dances whose figures the Box won't share,
  so a title held only by one of those comes back as **not found** rather than
  arriving with no figures. You can still bring such a dance in deliberately by
  [importing it by link or ID](#import-a-dance-by-link-or-id).
- Blank lines are ignored, and a title repeated in your list is looked up only
  once.
- If the app can't reach The Caller's Box (you're offline, or the connection
  hangs), it **stops after the first failure** instead of trying every title,
  and says so once at the top of the review. The titles already in your
  collection are still listed; paste the rest again once you're online.
- You can import up to **100 titles** at a time. A longer list is refused
  outright rather than partly imported, so you are never left thinking a list
  came in whole when it didn't.
- Even when nothing turns out to be importable, you still get the answer to
  "which of these do I already have?"

## Import a published collection

A published collection is a curated set of dances delivered through the
Compendium Analect catalog. Each one is signed, and the app checks it before
offering it for import. Each dance's page then says it came **via a published
collection**, with its license if it has one. It is a quick way to start a
collection.

1. Open the catalog in one of these ways:
   - Open **Import dances** and, under **Source**, choose **Published
     collections**.
   - Open **Settings ▸ General** and choose **Published collections**.
   - While the sample dance is your only dance, choose **Browse published
     collections** on the **Bring your dances in** card in **Collection**.
2. Each collection shows its name, number of dances and version; its license
   (or **No license**, when the publisher grants none); who gave permission to
   publish it, who it was granted to when that is someone else, on what basis,
   and which dance fields that permission covers; and whether it is in your
   library: not yet, how many of its dances you have, or that an update to the
   version you have is available.
3. Choose **Import collection** on the one you want.
4. Review what it contains and commit when you're ready, as described in
   [Review before anything changes](#review-before-anything-changes). You can
   skip any dances you don't want.

The catalog shows only the newest version of each collection. A version older
than the one you already imported can't be imported from it.

When you import a newer version of a collection you already have, its dances
that you hold offer **Re-import onto**, which updates only their figures,
formation and progression (see
[Re-import an archive dance to pick up a correction](#re-import-an-archive-dance-to-pick-up-a-correction)).
A corrected title or credit reaches a dance you already have only if you tick
**Also update title and credit** on its row. A corrected note never does.

If the catalog or a collection can't be loaded, the message says which of four
things happened:

- **Couldn't reach the published collections.** Check your connection.
- **These published collections need a newer app version.** Update the app.
- **Couldn't verify the published collections.** Its signature didn't match a
  key this app trusts. If it keeps happening, update the app, because the
  catalog may use a newer signing key.
- **Published collections are temporarily unavailable.** It failed another
  safety check, so nothing was imported.

Choose **Try again** to run it again without leaving the screen. It isn't
offered when the catalog or collection needs a newer app. Failures are recorded
in **Settings ▸ Diagnostics**.

## Import a Caller's Compendium file

A [share file](./glossary.md#share-file) is the app's own format for passing
dances and programs between callers: a `.ccshare` file, or a `.json` file
saved by Caller's Compendium. Importing one **adds to** your collection; it
never replaces what you already have.

1. Open **Import dances** (see [Where to find Import](#where-to-find-import)).
2. Under **Source**, choose **a Caller's Compendium JSON file**. If you choose a
   `.ccshare` file in the next step, the source switches to this one for you.
3. Choose the file with **Choose file…**, paste its contents into the text
   box, or enter its web address in **Import from URL** and choose **Fetch**.
   A file you choose isn't copied into the text box. Instead the screen shows
   its name, what kind of file it is, its size and, if it's a file of dances,
   how many dances and programs it holds. The text box is turned off while
   the file is chosen. To pick another file or paste text instead, choose
   **Clear**.
4. Review and commit, as described in
   [Review before anything changes](#review-before-anything-changes).

To replace everything on a device with a whole-library backup, use **Restore**
instead (see
[Move your whole library](#move-your-whole-library-backup-and-restore)).

A file made by a **newer version** of Caller's Compendium can still be reviewed
and imported, but your version only understands the details it already knows
about. The review then shows one warning, *"This was made by a newer version
of Caller's Compendium. Update the app before importing, or some details may be
left out."* Update the app first if you want everything that file carries.

If the app can't read the file you chose, it says why and nothing is imported:
either the file isn't a share file or text the app can read (another app
saved it as text in a different encoding: save it again as UTF-8), or the file
can't be opened (another app is using it, or it is on a drive that isn't
connected).

### Open a dance someone shows you as a code

Another caller can show you a dance as a QR code on their screen
(**Show code**, described in
[Share, print & export](./sharing.md#show-a-dance-as-a-code)). To add it to your
collection:

1. Point your phone's own camera app at the code: the iPhone **Camera**, or the
   Android camera or **Google Lens**.
2. Tap the link it offers. Caller's Compendium opens on the dance in the same
   review as a file someone sends you (see
   [Review before anything changes](#review-before-anything-changes)).
3. Review and commit. Nothing is added until you do, and **Undo** removes it
   afterwards.

Opening a code this way doesn't use Caller's Compendium's camera access, and it
needs no network.

On a phone or tablet you can also scan the code from inside the app: open
**Import dances**, choose **Scan a dance code**, and photograph the code. On iPhone
and iPad the system asks, the first time, whether the app may use the camera;
on Android your phone's own camera app opens, and the app needs no camera
permission. The code is read on your device and opens the same review; the
photo is deleted as soon as the code has been read, or straight away if no code
is found, and the app never adds it to your photo library. On Android, some
phones' camera apps also keep their own copy in the gallery; the app can't stop
that, so delete it from the gallery, or look in the camera app's settings, if
you don't want it. If you said no to the
camera on iPhone or iPad, turn it on again in the Settings app, under
**Caller's Compendium**. If Android closes the app while the camera is open,
that photo isn't read; the app deletes it the next time you scan a code or
start the app. Scan the code again.

On any device, including a computer, **Dance code from a picture…** opens a
code from a picture you already have: a photo of it, or a screenshot someone
sent you. On iPhone and iPad it opens your photos, the same picker other apps
use to choose a photo: the app doesn't ask for access to your photo library
and receives only the picture you choose. A picture kept in the Files app
isn't offered there; open it in Files and save it to Photos first (**Share** ▸
**Save Image**). A photo kept only in iCloud is downloaded by iOS when you
choose it, so it needs a connection; without one, the app says the picture
couldn't be read. Elsewhere it opens the file picker. On iPhone, iPad and
Android the copy the picker makes for the app is
deleted once read; your own picture is left as it is. On Android, if the app says
the picture couldn't be read and the picture is kept only in the cloud (in a
photo or file app that hasn't downloaded it yet), save it to your device
first, then choose it again.

Any QR code can be scanned or chosen, but only a dance code is opened: a code
holding a web address or anything else is refused, and nothing is fetched. If
no code is found, try again with the whole code in the picture and sharp.

If your camera app shows the link but won't open it, copy the link, open
**Import dances**, and paste it into the URL field (then choose **Fetch**) or into the
text field (then choose **Review import**). That works on a computer too, if
someone sends you the link as text. The link is read on your device; nothing
is fetched. A scanned code corrects its own small errors, but a pasted link
can't. A link the app makes carries a check, so if a character of it was
changed on the way it's almost always refused as damaged. A link made by
Caller's Compendium 0.11.0 or 0.11.1 has no such check: a changed character
usually gets it refused, but sometimes opens it as a slightly different dance.
Either way, look over the review before you import it.

If the app can't read a code, it says why and nothing is imported: a code made
by a **newer version** of Caller's Compendium asks you to update the app, and a
code that is damaged or was read only in part says so. So does a code that
isn't a dance code, or one with no dances or programs in it. Ask for the code
again, or for **Share dance file** instead. A code made by a newer version whose dance
this version can read still opens, with the same newer-version warning as a
file.

### Open a shared program someone sent you

If another caller shares a **program bundle** with you — the
**Share program and dances** file described in
[Share, print & export](./sharing.md#share-a-program-with-its-dances) — you can
often open the file directly:

- **Mac, iPhone, or iPad:** open the `.ccshare` file wherever it arrives, or
  send it by AirDrop.
- **Android:** open a `.ccshare` or `.json` file with **Open with**, or send it
  to the app from another app's **Share** menu. Android doesn't know the
  `.ccshare` type, so the app also appears for other files of unknown type;
  if you open something that isn't a share file, the app says so and imports
  nothing.
- **Windows:** if you installed the app with the installer, double-click the
  `.ccshare` file, or pick Caller's Compendium under **Open with**. The portable
  copy doesn't register the file type.
- **Linux:** open the `.ccshare` file with Caller's Compendium once the file
  type is set up (see [Installing on Linux](./installation.md#install-on-linux));
  you can also run the app with the file's path, for example
  `./CallersCompendium-*.AppImage "Contra Night.ccshare"`.
- On Windows and Linux, if the app is already open, the file opens in the
  window you have. If you open more files while one is in review, the app
  keeps only the last one and shows it when you close that review. Only a
  `.ccshare` file stored on this computer opens this way. For a file on a network share (a `\\server\folder` path), a
  symbolic link to a file or, on Windows, a file inside a folder that is a
  symbolic link or junction, the app says it couldn't read the shared file:
  copy the file itself to a local folder first.
- **Any device:** open **Import dances** and choose the file with **Choose
  file…**. On Android the file picker lists every file of unknown type as well
  as share files, so choose the one you saved.

Opened directly, the app starts and takes you straight to the same review
screen, already loaded with what the file contains: the program, its dances
and its venue.

Nothing is added until you confirm. You review the bundle as you would any
other import, decide what to bring in, and commit. **In this file** counts the
file's dances, authors, programs and other included records, not just
new dances. Its breakdown adds up to the file total; slots belong to their
program and are not counted separately. Beside **Import**, the dance count
reflects your pending choices, including changes to existing dances, with
skipped dances named separately. Programs are counted there too: skipping
every dance still lets you import a program, but a dance-only file with
everything skipped leaves **Import** disabled.

While a shared collection is being saved, **Saving the shared collection…**
stays visible and is announced to screen readers, without a made-up percentage.
The same summary as any
other import follows: what happened to each dance and to the program, anything
that could not be imported, and any note, such as a link to a related dance
that was left out. It offers **Undo** until you choose **Done**. The dances it
adds get your [default import tags](./settings.md#import-defaults), next to
the tags the sender gave them.

A full **backup** opened this way is not imported: the app says it is a
backup, and that **Settings ▸ General ▸ Restore from a backup** is where to
bring it in (see [below](#move-your-whole-library-backup-and-restore)).

The app treats every shared file with caution. It checks the file's size
*before* reading it and checks its contents against the expected format; a
file that fails any check is turned away with a plain message, and nothing is
written. Dances you already have are matched rather than duplicated, new
material is added, and nothing is ever deleted. A
program always arrives as a new one, as a **Draft** with no performed marks or
event date, even when you already have a copy: your own copy is never
overwritten (see
[Share a program with its dances](./sharing.md#share-a-program-with-its-dances)).

#### Figures in a shared file

A shared file also carries any of the sender's
[own figures](./custom-figures.md) its dances use. With **Custom Figures**
turned on (see
[Turn on the Glossary and Custom Figures](./custom-figures.md#turn-on-the-glossary-and-custom-figures)),
once you have imported the dances the app shows **Figures in this file**, so
you can choose what to add to your Glossary:

- **New to you**: figures you don't have. Each is ticked; untick any you don't
  want.
- **Different from yours**: figures you have, which the sender's version
  changes. **Keep mine** is chosen, and the dances you imported then show the
  figure your way; **Use theirs** replaces yours with theirs, keeping your
  notes on it.
- **Added as a copy**: figures whose id this device has used before, for
  another entry or a figure you deleted. Each is added under a new id, and the
  dances you just imported use the copy.
- **Already in your Glossary**: figures you have, unchanged. Nothing to do.

A figure whose name is already taken here is added all the same, and your
Glossary marks it **Rename needed**. A dance whose new figure you don't add
shows the line it was shared with. **Skip** adds nothing. The **Undo** after the
import also takes back what you added or replaced here. With Custom Figures
off, nothing is offered, and the dances show each figure as the line it was
shared with.

## Bring in your own spreadsheet

If you keep your dances in a spreadsheet — a title, an author, a formation, a
column of figures, some notes — you can bring them in without retyping them.

1. In Excel, Numbers, LibreOffice or Google Sheets, save the sheet as a
   [CSV file](./glossary.md#csv-file): choose **File ▸ Save As** (or
   **Download**) and pick **CSV UTF-8**.
2. Open **Import dances** (see [Where to find Import](#where-to-find-import))
   and, under **Source**, choose **your own spreadsheet (CSV)**. Choosing a
   `.csv` file from another source switches to it for you.
3. Choose the file with **Choose a CSV file…**, then **Review import**.
4. **Map the columns.** The app shows each column with its first few values.
   They come from anywhere in the file, so a column that's only filled in
   further down still shows an example; a column with nothing in it shows
   none. Then it asks what each column holds:
   - **Title** (needed: **Continue** waits until one column is the title);
   - Authors, Composed, Interpreted by, Interpreted in, Type, Formation,
     Progression, Level, Mixed level, Status, Mixer, Rating, Tags, Tunes,
     Meter, Key, Barnes reference, Tempo, Beats per bar, Hook, Calling notes or
     Walkthrough;
   - **Figures**, either one column with one figure per line (or several
     separated by `;`), or one column per phrase (**Figures, A1**, **Figures,
     A2** and so on);
   - **Calling notes, with the label**, which keeps each value in the calling
     notes with the column's name in front (`Kind of square: Main part`);
   - one of your [custom fields](./glossary.md#custom-field), or a **new custom
     field** of the type you choose, named after the column;
   - **Ignore**, to leave the column out.

   If no column holds the dances' **Type**, or a row's type is empty or isn't
   one the app reads (`Jig`), the app asks for the **Type of dances that don't
   say**, and **Continue** waits until you choose one.

   A column whose first-row name matches a field, in the app's language or in
   English, is chosen for you; you can change any of them. The app also works
   out what separates the columns (a comma, or the semicolon Excel uses in
   Danish, German, French and Dutch) and whether the first row names the
   columns; change either if it guessed wrong.
5. Review and commit, as for any import (see
   [Review before anything changes](#review-before-anything-changes)).

How the values come in:

- **Figures** are read the way the app reads typed figures. A line it can't
  read comes in as an unrecognized figure with your words, never dropped, and
  so does a line longer than 2,000 characters, which is not read at all. A
  figure's note comes back as the app's own export writes it: on the next line,
  indented further, under a figure line that ends with its count, such as
  `(16 beats)`. Any other indented line is a figure of its own. A heading, a
  comment or a diagram
  [marked as the app's own export marks one](./sharing.md#headings-comments-and-diagrams-in-text)
  comes in as what it is, and so do the export's marks on a step: an author's
  own phrase label, `[A3]`, and "not counted". In a cell with
  several lines, a line that calls two figures with one count, such as
  `(8) Partner swing; cast down`, gives that count to the pair, as a Caller's
  Box line does; give each figure its own count, `Partner swing (4 beats); cast
  down (4 beats)`, and each keeps it. A line of one figure can start with its
  count or end with it: `(8) Circle left`, `Circle left (8)` or `Circle left (8
  beats)`. With two that differ, the line comes in as an unrecognized figure. An
  English dance's count in bars, such as
  `(2 bars)`, is read as that many bars of the beats its row's Beats per bar
  column states, else of the meter its Meter column states, such as `3/4`;
  with neither, or a meter that names several, the
  count is left to the move's usual length, as the sheet does not say how the
  dance's phrases count their bars. A line that starts with a numbered dancer, such as `N2 swing`, keeps the dancer, unless
  it is written as a phrase label is, with two spaces after it, a `:` or a
  `.`. A named phrase's label is one letter, such as `B`, followed by two spaces
  as the app's export writes it. An English dance's figures
  are read as English figures (`partners set`, `turn single`), as the dance
  editor reads them. A line its own type can't read is tried as another
  type's figures, as a typed line is (see
  [Free-text entry](./authoring.md#free-text-entry)): `siding` in a contra
  dance is the English siding. A line that only says which way the dancers face
  is not, in a contra dance: see
  [Import a dance by link or ID](#import-a-dance-by-link-or-id). In a contra
  dance, a line where two things happen at once (`A || B` or `A while B`) that
  is not taken whole has each side tried on its own the same way. One neither
  side of which is a figure stays one line of text. In a square
  dance, a line that is just a square call's name, such as `grand square (16
  beats)` or `allemande left`, is that square call, as a typed line is (and so
  are the two longer lines [Free-text entry](./authoring.md#free-text-entry)
  names); its other lines are tried as contra and then English figures, and
  stay as written when what they read is a figure squares have one of their own
  for (`partner swing`). Figures in your active [dialect](./dialects.md), as
  the app's own export writes them (such as `follows chain` in Leads/Follows),
  are read with that dialect's role words, and so is each side of a contra line
  where two things happen at once.
- **Phrase labels** stay with an English dance's figures. The app works labels
  out from the beats, so it keeps one of yours only where it would show another
  (see [A phrase label of your own](./authoring.md#a-phrase-label-of-your-own)).
  A label can start a figure's line (`A1 lead up`) or the heading above it (`B2
  (last time)`), stand alone on a line above it, or name its column. A figure with
  no label goes on under the last one, up to the next heading. `C1` or `C2` with
  only a space after it may be a couple (`C1 cast off`), so unless your other
  labels show a C part it stays in the figure's words: write `C1:` for the phrase.
  In a contra or square dance, labels are left out. A label alone on a line is
  never a figure.
- **Figures that may not count.** Under a heading or a comment such as `Last
  time`, an English dance may use a phrase of the tune again. Those figures may
  be danced in place of figures above them, as another ending is, or be more of the
  dance. The app can't tell which, so the dance has a checkbox, such as **Leave
  these 3 figures out of the count**. Tick it if they are danced in place of
  others (see
  [Figures that aren't counted](./authoring.md#figures-that-arent-counted)). They
  count unless you do.
- **Type** is read as the app names it (**Contra**, **English (ECD)**,
  **Square**), in your language or in English, or as `English` or `ECD`. A
  row that doesn't say is English when its formation is one only English
  dances use, such as **Duple minor**, **Two-couple set** or one marked
  improper (**Triple minor, improper**); otherwise it is the type you chose for
  dances that don't say, unless that is **Square** and the formation is one no
  square uses (**Becket (CW)**, **Improper**), which comes in as a contra. A
  row you made English that way reads a contra formation as the English one
  it names: **Improper** is a duple minor, improper, and **Becket (CW)** a
  longways set with the detail "Becket". A row whose Type says English keeps
  its formation as written.
- **Formation** can carry a detail after a dash, as the app's own export
  writes one: `Duple minor, improper — first corners cross` comes in as that
  formation with the detail "first corners cross". For an English dance, words
  the app's export adds there for [more about the
  set](./authoring.md#details), such as `8 couples` or `1s and 3s improper`,
  go back to those fields. A dance whose formation the
  app can't read, or that has none, starts on the first formation its type
  offers, as a new dance does: **Improper** for a contra, **Duple minor** for
  an English dance, **Square** for a square. A formation that says just
  **Becket**, with no direction, comes in as **Becket (CW)**, as it does from
  every other import, and the review row says it was read as clockwise.
- **Authors** are matched to the authors you already have, or added.
  Several in one cell can be separated by commas or "and". To keep a comma
  inside one author's name, write `\,` (the app's own export does) and a
  backslash `\\`; a backslash before anything else is read as it is. A name
  that itself holds "and", "with", `&`, `/`, `+` or `;` is still split there.
- **Interpreted by** is read the same way as authors.
- **Composed** and **Interpreted in** are dates written as a year, year-month
  or year-month-day (`1951`, `1951-03` or `1951-03-14`), as the app's own
  export writes them. **Mixed level** is a yes or no, and **Rating** a whole
  number of stars from 1 to 5. A **Barnes reference** is kept on an English
  dance; on another type of dance it goes into the calling notes. A **Tempo**
  is a whole number of beats per minute from 30 to 300, kept on an English
  dance; anything else, or a tempo on another type of dance, goes into the
  calling notes. A column headed **Tempo** is read as this field even if you
  have a custom field named Tempo (a Caller's Companion import may have made
  one). That field's column in an export from an earlier version is read the
  same way: choose your custom field for the column before importing to keep
  its values there. The app now exports such a field as **Tempo (2)**.
- **Beats per bar** is how many beats a bar of an English dance is counted
  in, a whole number from 1 to 12, such as `2` for a 4/4 dance counted in 2
  (the editor's **Counted in**). It is kept on an English dance, and its
  phrases are counted in bars of that many beats too (`3` gives four 8-bar
  phrases of 3 beats). Anything else, or a count on another type of dance,
  goes into the calling notes.
- **Tags** are separated by commas, matched to your tags by name, and added
  when new. Your **Import defaults** tags are added too. To keep a comma inside
  a tag, write `\,` (the app's own export does); a backslash is written `\\`,
  and a backslash before anything else is read as it is.
- **Tunes** are separated by commas, semicolons or line breaks, and read the
  same way: `\,` keeps a comma in a tune's name. There is no way to keep a
  semicolon or a line break inside one tune name.
- **Level** is matched to your difficulty levels by name.
- **Numbers** are read as you would type them, with one exception: in a sheet
  separated by semicolons (what Excel saves in Danish, German, French and Dutch)
  a comma is the decimal mark and a dot or a space groups thousands, so `3,5` is
  3.5 and `1.000` is one thousand. A number the app can't read either way, such
  as `1,234.5` in such a sheet, goes into the calling notes rather than being
  guessed. A number with a dot that doesn't fit that pattern, such as `1.5` or
  `0.500` (a leading 0 is never a thousands group), is read as a decimal.
- A choice field takes the option you already have whatever case, surrounding
  space or accent form the cell uses (`café` typed as `e` plus an accent still
  matches `café`). A new choice field makes one option of values that differ
  only in those ways, spelled as it first appears. A cell with nothing visible
  in it adds no option.
- New fields are shared like any other custom field, so if a column holds
  private notes, turn off **Include in sharing** for that field in the custom
  fields settings before you share. The first time an import creates a custom
  field, the app shows the same notice it shows when you create your first
  custom field yourself.
- A value that doesn't fit its field — a formation or level the app doesn't
  know, or text in a number field — goes into the dance's **calling notes**,
  with a note on the review row that names the column it was in, so nothing is
  lost.
- When two columns are set to the same field, the first value that fits fills
  it and the other goes into the calling notes. A field that holds several
  values (Authors, Interpreted by, Tags, Tunes, Calling notes) takes them from
  every column instead. A new custom field counts as one of yours with the
  same name and type, and two new ones with the same
  name and type are one field. Two columns for the same phrase of **Figures**
  are both kept, one after the other.
- A dance from your own spreadsheet records **no source**, just like one you
  typed in. If you import the same file again, the dances you already have show
  up as possible matches by title and author, and default to **Skip**.

A spreadsheet the app exported (see
[Export dances as a spreadsheet](./sharing.md#export-dances-as-a-spreadsheet-csv))
comes back in with its columns already chosen. Every column goes back into its
own field except a square's kind, repeat order, new partner and singing call,
and the published sources: those come back into the calling notes with their
column names in front (`Kind of square: Main part`).

If the file can't be read, the app says why and nothing is imported: it isn't
saved as UTF-8 (save it again as **CSV UTF-8**), it is larger than 25 MB, it has more
than 20,000 rows or more than 200 columns, a cell is longer than 65,536
characters, or a quoted cell never ends. A file with more than 500 rows is
fine, but the app mentions that reviewing it may take a while.
A full backup saved with a `.csv`, `.txt` or `.md` name is sent to **Restore from a
backup**, as a backup with any other name is, up to 50 MB. A larger one is too large
for Restore.

## Bring in dances you typed up

If you keep your dances as notes in a text file, or in Markdown, you can bring
them in without retyping them. Write each dance like this:

```
## Rory's Reel

by Pat Example
Formation: Improper
Music: Any reel

- A1 (8) Neighbor balance & swing
- (8) Long lines forward and back
- A2 (16) Partner swing

Watch the chain at the top.
```

1. Save the notes as a `.txt` or `.md` file, as UTF-8 text (most editors do
   this already).
2. Open **Import dances** and, under **Source**, choose **your own text or
   Markdown file**. Choosing a `.txt` or `.md` file from another source
   switches to it for you.
3. Choose the file with **Choose a text or Markdown file…**, then **Review
   import**.
4. **Map labels.** If your file has headings, **Each dance starts at** shows
   where the app found each dance: at a heading level (**A # heading**,
   **A ## heading**, …) or at **A title after a blank line**. If the dances
   came out split or merged wrongly, choose another and the file is read again.
   Each label your file uses (`Formation`, `Music`, …) is shown
   with a few of its values, as a spreadsheet's columns are (see
   [Bring in your own spreadsheet](#bring-in-your-own-spreadsheet)). A label
   that names a field, in the app's language or in English, is chosen for you.
   Any other label is set to **Calling notes, with the label**, so `Music: Any
   reel` comes in as that line in the dance's calling notes. Choose **Ignore** to
   leave a label out.
   If a dance gives no **Type** the app reads, the app asks for one, as for a
   spreadsheet, and reads the type and formation the same way.
5. Review and commit, as for any import (see
   [Review before anything changes](#review-before-anything-changes)).

How the file is read:

- **Where a dance starts.** The app guesses, and you can change its guess in
  **Each dance starts at** (step 4). Headings at the chosen level start dances
  and are their titles. A deeper heading (`## Figures`, `## Notes` under a `#`
  dance) is a part of the dance, and its lines come in with it. If it has
  figures under it, it comes in as a
  [heading](./authoring.md#headings-comments-and-diagrams) above them, such as
  `### Part 2`, unless it only names the list (`## Figures`), a phrase
  (`### A1`, which an English dance keeps as the
  [phrase label](./authoring.md#a-phrase-label-of-your-own) of the figures under
  it) or your notes (`## Notes`). After another part, such as
  `## Introduction`, the list and the notes keep their heading too, so that what
  is under them doesn't read as that part. If the parts of one dance come in as
  dances of their own, choose the heading level of its title in **Each dance
  starts at**. A shallower
  heading with no figures under it, such as `# My dances` at the top or
  `# Squares` above a group, is a title for the file and is left out; any
  details or text under it go into the calling notes of the dance after it.
- **A file without headings**, or with **A title after a blank line** chosen:
  the first line, and each line after a blank line, is a dance's title, unless
  it starts like a figure (`-`, `1.`, `A1`, `(8)`) or is a detail line before
  the dance's figures. A heading also starts a new dance, and a line of `---`
  (or `***`, `___`) counts as a blank line. So a note after a blank line
  starts a new dance; keep notes straight under the dance's lines. Two
  exceptions: the notes and other texts of
  [a dance this app exported](#a-dance-this-app-exported-as-text), and, in a
  file with a single `#` heading whose dance has details or figures, a paragraph
  of prose after it (more than one line, or ending with `.`, `!` or `?`) with
  neither, which is that dance's note. A single `#` heading at the top with
  nothing but text under it is the file's title and is left out; its text goes
  into the notes of the dance after it.
- **Details** are `Label: value` lines, with a label of up to three words.
  `**Formation:** Improper` and a full-width colon (`：`) work too; a label
  needs a letter in it, so `10:30 start` is a note.
  `by Pat Example` and `Author: Pat Example` both fill **Authors**; a `by` line
  counts only above the dance's figures and notes. A web address is not a
  label.
- **Figures** are lines that start with a list marker (`-`, `*`, `1.`), a phrase
  (`A1`) or a count (`(8)`, or `8` within a dance), and any line straight after
  one, even with a colon in it. Each line is a figure of its own, so keep a figure
  on one line: the rest of one that wraps comes in as another. A detail written as a list item (`- Formation: Improper`) is a
  figure line too, so write details without a list marker. Lines
  [marked as a heading, a comment or a diagram](./sharing.md#headings-comments-and-diagrams-in-text)
  come in as what they are when they are among the dance's figures. Above the
  first figure, put one straight above it, or under a `Figures:` line: anywhere
  else there, such as `— Pat Example —` above the dance's details, it is a note.
  An author's own phrase label, `[A3]`, and "not counted" on a step's line come
  in too, as the export writes them.
  In a file with no Markdown headings, or a single `#` one, a `— heading —` after a
  blank line is read as the next dance's title, so leave no blank line above it.
  Figures are read
  as a [spreadsheet's](#bring-in-your-own-spreadsheet) are, phrase and count included: in a contra
  or English dance much as the app reads typed figures, and in a square dance
  a line that is just a square call's name as that call (and the one longer
  line [Free-text entry](./authoring.md#free-text-entry) names), its other lines as
  contra and then English figures where squares have no call like them. A line it can't read comes in as an
  unrecognized figure with your words, never dropped.
- **Anything else** goes into the dance's calling notes, as written.
- Markdown is read as plain text apart from headings and list markers, so
  `**bold**` and links come in as you typed them.
- A value that doesn't fit its field, such as a formation the app doesn't know,
  goes into the calling notes with its label, with a note on the review row. A
  formation is matched by its name in the app (**Improper**, **Becket (CW)**).
- As with a spreadsheet, a dance from your own file records **no source**, and
  importing the file again shows the dances you already have as possible
  matches, defaulting to **Skip**.

If the file can't be read, the app says why and nothing is imported: it isn't
saved as UTF-8 text, it is larger than 25 MB, it has more than 19,999 dances or more
than 197 different labels, or a line, or one dance's figures, notes or details,
is longer than 65,536 characters.
A full backup saved with a `.csv`, `.txt` or `.md` name is sent to **Restore from a
backup**, as a backup with any other name is, up to 50 MB. A larger one is too large
for Restore.

### A dance this app exported as text

A dance you [copied or shared as text](./sharing.md#share-a-dance) from this app
comes back with its parts in their places. Its labels and counts are read in the
language the app is in and in English, so for a dance written in another,
switch the app to that language first.

The app knows such a dance by how it is written: every figure under `Figures:` ends
with its count, such as `(8 beats)`, with no `-` or number in front, or `Formation:`
is on the line straight below `Type:`, under a title with no `#`. Neither label is
in bold. A dance you typed the same way is read the same way:

- The lines under `Calling notes:`, `Walkthrough:`, `Tunes:` and `Sources:`,
  each alone on its line after a blank line, belong to the dance above them. The
  calling notes and the walkthrough may have blank lines. The notes go into the
  calling notes. The others are labels you can map: **Walkthrough** and **Tunes**
  are chosen for you, and the sources go into the calling notes with their label.
- A line indented under a figure is that figure's note. One that ends with a
  count of its own is a figure.
- The figures of a square with **Free form** on have no phrase, and are read as
  figures when they have their counts.

In any dance, `Meter: 9/8 · Counted in 2 · Key: G` fills the meter and the key,
and in an English dance the beats per bar.

Some of it needs a hand:

- The authors' line under the title has no label, so it goes into the calling
  notes, as do the interpreters' line and `Mixer`. Type `by` in front of the
  author's name, and take out any year, to fill **Authors**.
- The tempo goes into the calling notes with its label, since `112 BPM` isn't only
  a number, and so do the phrase structure and the Barnes reference.
- The dances in a [set list](./sharing.md#share-a-program) are written without
  counts, so a figure's note there comes in as a figure, and the figures of a
  square with **Free form** on go into the calling notes.
- If you left **Formation** out of the text, and the dance has no figures or is in
  a set list, its notes and other texts may come in as dances of their own.
  **Type** is left out with it, and the counts in bars of an English dance are not
  read without that.
- A line of the notes that starts with `#` is a heading, as in any file, and may
  start a dance. Take out the `#`.
- To put several dances in one file, leave a line of `---` between them. With only
  a blank line, a dance below another's notes or walkthrough starts a new one when
  the app sees `Type:`, `Formation:`, `Author:` or `Figures:` under its title,
  `by` on the next line, or a figure with a phrase (`A1`) or a count (`(8)`). Any
  other, such as a title with a plain list, is taken for more of the notes.
- The other way round, a paragraph of the notes with one of those in it may start a
  dance. End its first line with `.` or `:` to keep a figure or `by` in the notes.
- In a file with headings, type a dance's details above these texts. One typed
  below the calling notes or the walkthrough is taken for more of them.

The [dances spreadsheet](./sharing.md#export-dances-as-a-spreadsheet-csv) brings
back more, and a share file everything.

### Bring in a dance from a photo

On iPhone, iPad, Mac and Windows you can import a dance from a photo of a
card or a book page:

1. Open **Import dances** and choose **From a photo of text…**. It is there when
   **Source** is **The Caller's Box**, **ContraDB**, **a Caller's Compendium
   JSON file** or **your own text or Markdown file**.
2. Choose **From an image…** for a picture you already have or, on iPhone and
   iPad, **Take a photo**. The text is read on your device and put in the box.
   A second picture's text, such as the back of the card, goes after what is
   there.
3. Correct the text. The box is read as a text file is (above), so put the title
   on the first line, details such as `by Pat Example` and `Formation: Improper`
   under it, and then one figure per line. Start each figure's line with its
   phrase or count (`A1`, `(8)`), and leave a blank line only before the title of
   another dance.
4. Choose **Review import**, then carry on from **Map labels**, step 4 above.

To correct the text again, choose **Back** at the bottom of **Map labels**, then
**From a photo of text…** once more: it opens with your text still in it. If you
go back out of the import screen or close it instead, or tap outside the sheet,
while it holds text you could lose, the app asks **Discard changes?** first.

The picture is read once and not kept. Which pictures and languages can be read,
and how the camera and your photos are used, is the same as for
[reading figures from a picture](./authoring.md#read-the-figures-from-a-picture)
in the dance editor. Use that instead to add figures to a dance you already have.
Neither is offered on Android or Linux.

## Bring your library across from Caller's Companion

Moving from [Caller's Companion](./glossary.md#callers-companion)? Caller's
Compendium can read its exported `.USR` library file and bring your dances,
your sets and much more across in one pass.

1. Open **Import dances** (see [Where to find Import](#where-to-find-import)).
2. Under **Source**, choose **a Caller's Companion .USR file**.
3. Choose **Choose .USR file…** and pick your file. Files over **256 MiB** are
   refused; a typical Caller's Companion library is around 20 MB.
4. The app asks once: **Are these English country dances?** Choose **No, read
   their types** for a mixed or contra library, or **Yes, English dances** if
   the file holds English dances. See
   [English country dances from Caller's Companion](#english-country-dances-from-callers-companion).
5. Review and commit, as described in
   [Review before anything changes](#review-before-anything-changes).
6. If the file has call buttons or glossary terms, the app then offers to add
   them as [shorthands](#bring-your-call-buttons-across-as-shorthands) and
   [terms](#bring-your-glossary-terms-across).

A `.USR` import brings across your **dances** and your **program history**
(Caller's Companion "sets"). Like every other import, you review it before it
commits, and you can undo it right after. Dances and programs you have
imported before are recognized and offered as updates rather than duplicated,
so you can import a fresher export whenever you like. The review says how many
programs the file includes, and they are imported even when you leave every
dance at **Skip**, so importing a fresher export to pick up new sets works when
you already have all its dances. A file with sets and no dances to import, or
whose dances can't be read, brings its sets across the same way. A dance you bring in early with **Import and
edit** still takes its place in your programs and related dances when you then
import the rest of the file (one you re-imported that way gets no new
related-dance links, as with any re-import).

### Your sets become programs

Each program is named the way Caller's Companion names the set, by its date and
location: "2024/04/20 - NEFFA Contra Party". A set with no location is named by
its date alone, and one with no date, or a date the app cannot read, by its
location. With no location and a date the app cannot read, it is named
"Caller's Companion set" and the date as written; with neither, "Caller's
Companion set" and its number. Importing a set again renames its program the
same way. It also takes the set's date, location, band, caller, dancer level,
notes, slots and whether alternates are hidden from the file again, and sets
the program back to Draft, but keeps what you added to the program in the app, which a `.USR`
file cannot say: the venue you linked it to, its times, pay, Perform dialect,
event rules and calendar link, and whether it is archived.

A slot keeps the name of the caller Caller's Companion recorded for it only
when the set's slots name more than one caller, when a slot names someone other
than the set's own caller, or when the set is called by several people
("Michael Smith & Lisa Greenleaf"). On a set you called yourself throughout,
with your name on the set first name first, the repeated name is left out.

Alternates in your sets come across as alternates, and a set that hid its
alternates keeps them hidden. A dance you marked with a break is followed by a
**Break** slot.

Set locations can become [venues](./glossary.md#venue). When **Use reusable
venue records** is on (see [Settings](./settings.md#venues)), each location
becomes a venue: it matches one you already have when it is clearly the same
place, and creates a new one when it isn't (an unclear match always creates a
new venue rather than guessing). With that setting off, which is the default,
the location is kept as the program's venue text.

Dances that pointed at each other in Caller's Companion arrive linked as
**related dances**. A dance you re-import gets no related-dance links from the
file, and the review notes no link left out for it.

### Figures and formations

Your **figures come across too**. The app reads the choreography Caller's
Companion keeps beside each dance, so a migrated dance arrives with real
A1/A2/B1/B2 figures you can search and edit. A line that names several figures
separated by commas, such as "Slide Left, Circle Left 3/4", comes across as
those figures, sharing the line's beats. So does a line of a contra dance with a
count for each figure, such as "(8) Partner do si do (8) Partner swing", each with
its own beats. A line its own type can't read is
tried as another type's figures, as a typed line is (see
[Free-text entry](./authoring.md#free-text-entry)): "Robins cross Right
shoulder" in a contra dance is the English cross, and "Box circulate" in an
English dance is the contra box circulate. A line that only says which way the
dancers face is not, in a contra dance: see
[Import a dance by link or ID](#import-a-dance-by-link-or-id). In a contra
dance, a line where two things happen at once ("A || B" or "A while B") that is
not taken whole has each side tried on its own the same way, but a side that
only says which way its dancers face ("Men face down") stays as written, and a
line neither side of which is a figure stays one line. In a
square dance, a line that is just a square call's name, such as "(16) Grand
square" or "(8) Allemande left", comes across as that square call, as a typed
line does (and so do the two longer lines [Free-text
entry](./authoring.md#free-text-entry) names); the square's other lines are
tried as contra and then English figures, so "(8) California twirl" is the
contra figure, and stay as written when what they read is a figure squares have
one of their own for, such as "(8) Swing partner". Anything the app cannot
represent faithfully is kept word for word as text rather than guessed at.

The app also reads Caller's Companion's abbreviations and wording. "Circle L",
"pass R shoulder" and "alle R 1.5" keep their direction, shoulder and hand;
"R&L" is a right and left through; "New Neighbor" and "Corner" mean your next
neighbors and first corners. "Ring balance, spin to the right", "Balance wave
and slide to the right", "Wave balance, circulate" and "Partner R-hand balance,
square through 2" read as a petronella, a Rory O'More, a box circulate and a
square through, each with its balance. In an English dance, "First corners
trade by right", "Pass P by L", "All Partner Set", "Ones Partner right-hand
turn 1.5", "Partner Set Right and Left advancing" and "Lines of three go
forward and back" are read as English figures too. A line that joins several
figures with a count but does not start with one, as "First corners trade by
right (4) Second corners trade by right" does, is still kept as written; with a
count before each figure, it comes across as one figure for each (see
[English country dances from Caller's Companion](#english-country-dances-from-callers-companion)).
The same wordings work in [Free-text entry](./authoring.md#free-text-entry).
[Re-check unrecognized figures](./authoring.md#fix-figures-an-import-could-not-read)
can upgrade such lines in a dance you already have, but it doesn't split a line
at its commas or counts: re-import the dance for that.

Each dance's **formation** comes across as Caller's Companion recorded it: a
Becket keeps its direction (clockwise or counterclockwise), four facing four,
triplets, triple minors and longways keep their shape, squares come across as
square dances in a square set (one in a big circle keeps the circle, one in
another formation, such as a hexagon, is described as that, and what Caller's
Companion said of the formation past "Square" is kept as its detail),
circle and scatter mixers are marked as mixers, and your own
description of the starting position ("Long Waves, R-hand to Neighbor") is kept
as the formation's detail. A square's repeat order comes across too, when
Caller's Companion gives it as "H H S S" or "H S H S".

### English country dances from Caller's Companion

Many Caller's Companion libraries of English dances type them all "Contra",
so before reading a `.USR` file the app asks once: **Are these English country
dances?** Choose **Yes, English dances** and every dance in the file comes
across as an English country dance. A dance typed Square, or with a Square
formation, becomes an English dance in a square set, as Newcastle is,
keeping what Caller's Companion said of its formation as the formation's
description and the repeat order its SubType names; a square in a big circle
stays a circle. A formation given only in Caller's Companion's own words is a
square set when those words start with "Square", or name no other shape (a
start such as "improper" is not a shape), so "Sicilian circle; square through
to start" stays a Sicilian circle, its words kept as the description. A dance
typed Circle Mixer becomes a circle marked as a mixer,
and one typed Scatter Mixer a formation described as "Scatter mixer", marked
as a mixer. A dance typed Longways becomes a longways set, and a Becket one a
longways set described as "Becket" ("Becket CCW" for counterclockwise), with
its minor set and its direction filled in under
[More about the set](./authoring.md#details); the text export doesn't usually
give a direction, which is then left as not stated. Any other set marked Becket or
Indecent, such as a triplet, keeps the word in its description.
A dance typed Sicilian Circle becomes a Sicilian circle. A formation stated
Improper comes across with **Starts improper** whatever its shape, unless it
is a square set, which keeps the word in its description, or a circle or
scatter mixer, where Improper is Caller's Companion's default, or a Proper,
Becket or Indecent start is stated.
A dance typed English is read the same way whichever you answer, so one with a
Square formation is an English dance in a square set. Choose **No, read their
types** and each dance comes across by its Type: a dance whose Type is
English comes across as an English country dance, its lines read as English
figures, and a "Duple Proper" or "Duple Improper" formation becomes a duple
minor, proper or improper; a formation that doesn't say Improper comes across
proper. Closing the question reads nothing, and choosing the file again asks
again. Re-importing a dance you first brought in with the other
answer takes the form along with the figures, so a contra dance re-imported
as English becomes English, takes the file's meter and key if it had none,
and takes the file's phrase structure if it had the standard one (see
[Re-import an archive dance to pick up a correction](#re-import-an-archive-dance-to-pick-up-a-correction)).

An English dance takes its meter and key from the dance's Music field ("Key:
G, Meter: 3/2" gives the meter 3/2 and the key G). A line that starts with a
bar range, such as `1-4 Partners set and turn single`, `(5-8) circle left` or
`A1 1-8 lead up`, counts that many bars, and the dance's meter says how many
beats a bar holds: two in 2/2, 2/4, 6/8 or 6/4, three in 3/2, 3/4, 9/8 or
9/4, four in 4/4, 12/8 or 12/4. So `1-4` is 8 beats in 2/2 and 12 in 3/2.
When the Music field gives no meter the app counts two beats a bar and says so
in the review. The bars are the count: a line that also gives a count in beats,
such as `1-4 (6) circle left` or `(6) 1-4 circle left`, comes across as
written, with the bars' count. A line that names several figures, each with
its own count in brackets, such as `(4) First corners trade by right  (4)
Second corners trade by right` or `(5-8) circle left (9-12) circle right`,
comes across as one figure for each count, each read on its own, so a piece
the app cannot read is kept as text without holding back the others. Only a
line that starts with a count, or with a section label and a count, is split
this way: a line that writes each count after its figure, such as `Set (4)
Turn single (2)`, does not say where its figures start, so it is read whole,
as written. An opening count that is the total of the counts after it, as in `(16) 1-4
partners set (5-8) turn single`, counts the line rather than its first
figure. A count in brackets that ends a piece of the line, rather than
starting one, stays with it, and so does one followed by what it counts
(`circle (3) hands round`, `slip (8) steps`, `hey for three (3) dancers`). A
line counted in bars splits only at its further
bar ranges, so `1-4 (6) circle left` and a count in beats inside a ranged line
stay as written, and a section label (`A1 (1-4) circle left`) stays with the
figure after it.
A number after a word like Track, CD or Disc ("Track 3/4 of CD") isn't taken
for a meter unless a word like Meter names it, and "A 3/2 hornpipe" gives the
meter 3/2 but no key ("A 3/2 hornpipe in G" gives the key G).
When the dance's sections are labeled A, B and C (`A1 A2 B1`, `A1 B1 C1`)
and every line in them is counted, the dance comes across with those
phrases named, each with the bars its lines add up to: A1 and A2 of 4 bars
and a B1 of 8 become A played twice and B played once (see **Phrases** in
[Writing and editing dances](./authoring.md)). A section that counts no bars,
such as an A2 that only says "Repeat to places", names no phrases. Otherwise
an English dance whose meter gives other than two beats a bar, such as 3/2
or 4/4, gets four 8-bar phrases of that many beats, so its A and B labels
fall in the right places.

### Titles, credits and notes

A **title** that Caller's Companion filed with its article at the end, such as
"Baby Rose, The", comes across with the article back in front: "The Baby Rose".
The articles moved are The, A, An, La, Le, Les and L' ("Amour, L'" becomes
"L'Amour"), and a note in brackets stays at the end ("Baby Rose, The (var)"
becomes "The Baby Rose (var)"). A title that only looks library-style moves
too ("Thanks, Les" becomes "Les Thanks"), so check a dedication title and fix
it in the editor if it moved. A dance you imported before keeps the title it
has, unless you tick **Also update title and credit** on its row when you
import again (see
[Re-import an archive dance to pick up a correction](#re-import-an-archive-dance-to-pick-up-a-correction)).
When the app looks for a dance you already have, "Bastringue, La" and "La
Bastringue" count as the same title, whichever source either came from.

Some libraries pad a **date onto the end of the title**, such as "Jack's
Maggot   1702". When the date follows two or more spaces, the app takes it
off the title. A plain year becomes the dance's composed date, unless
Caller's Companion's own composed date says otherwise. Anything more, such as
"1703/2009", "Circa 1800", "2024?" or a year followed by the tune's key and
meter, is kept as a line in the calling notes ("From the title: 1703/2009"),
and an English dance whose Music gives no meter, or no key, takes the missing
one from that line. A number after a single space stays in the title, because
a title may end in one ("Trip to the Manors 2000"). A dance you imported
before keeps the title it has. If you re-import it with **Also update title
and credit**, it takes the title without the date, but a re-import changes
neither the composed date nor the notes, so the date is not kept anywhere:
note it down from the old title first if you want to keep it. When the app
looks for a dance you already have, a title with such a date counts as the
same title without it, so pasting "Jack's Maggot" finds a dance imported as
"Jack's Maggot   1702".

A dance Caller's Companion credits to a choreographer **"and others"** (such
as "Rick Mohr" and "And Others") is credited to the people it names, and the
credit is kept as a line in its calling notes: "Choreography: Rick Mohr and
others". No author called "Others" is made. "& others", "et al." and a
credit of just "Others" are read the same way, and a dance credited only to
others reads "Choreography: others, not named". A dance you imported before
keeps its credit; if you re-import it with **Also update title and credit**,
it is credited to the named people only, without the note, and an author
called "Others" from the earlier import stays in your list. Fix it in
**Settings ▸ Collection ▸ Dances ▸ Authors** (see
[Settings](./settings.md#dances)): delete it once no dance credits it, or merge
it into another author.

Your **notes and sources** come across with each dance. Your calling notes
come first, then the music, any progression detail, your other notes (under
"Other notes:"), an "and others" credit (under "Choreography:"), and where the
dance came from (under "Source:"). Source and video web addresses become links on the dance, a dance with a Caller's Box
number gets a link to its page there, and a book reference becomes a published
source cited with its page, reusing a source you already have with the same
title. A dance's **level** comes across too. When you checked more than one
level, such as Easy and Intermediate, the dance gets a level of its own named
"Easy/Intermediate", placed between Beginner and Intermediate in your list of
levels; a level you already have with that name is used instead.

### Custom columns

The up to three **custom columns** you defined in Caller's Companion come
across as **custom fields**, one per column name, filled in on each dance, so
you can show, search and sort by them like any field you made yourself. If you
already have a text field whose key is the column name in lower case with
punctuation turned into underscores (a column called "Card color" matches a
field with the key `card_color` or `Card_Color`), it is reused;
if that key is taken by a field of another kind (a number, say), the column
arrives as a new field with `_2` on the end. A column with no name is called
"User field" and its number. New fields are shared like any other custom
field, so if a column holds private notes, turn off **Include in sharing** for
that field in the custom fields settings before you share.

One column is read differently: on an English dance, a column named
**Tempo** (in any mix of capitals) that holds a whole number from 30 to 300
fills the dance's **Tempo**, and does not become a custom field as well. Any
other value, or the same column on another type of dance, comes across as a
custom field as above, so nothing in it is lost.

Re-importing a dance takes only its figures, formation and progression from
the file, with the dance form, meter, key and phrase structure they need (see
[Re-import an archive dance to pick up a correction](#re-import-an-archive-dance-to-pick-up-a-correction)),
so it never changes the dance's custom-field values. A column you changed or
emptied in Caller's Companion since is not applied; change it in the app.

### If the file is incomplete

If the `.USR` file is an **incomplete copy**, cut short by an interrupted
download or copy, the review shows a warning above the list: *"This file looks
incomplete — only part of it could be read."* Dances after the cut are missing,
and the count of dances to import only reflects what could be read, so the
warning is the sign that something is absent. Copy the file again from the
original and import it again; dances you already imported are recognized and
offered as updates rather than duplicated. The same warning area also tells
you when figures, programs, glossary terms or related-dance links in
the file could not be read.

### Bring your call buttons across as shorthands

If your Caller's Companion file has **call buttons**, the import offers to turn
them into [figure shorthands](./authoring.md#figure-shorthands) — short tokens you
type during free-text entry that expand into whole figures.

The **Seed figure shorthands** screen lists the buttons the app could read as
figures and what each one would expand to. Buttons whose text does not read as a
figure are left out, and a note at the top says how many. Every button listed
starts ticked, so untick the ones you don't want and choose the confirm button, which counts what you
kept (**Seed 3 shorthands**), or choose **Skip** to move on. Nothing is added
until you confirm.

Where a button offers two versions, you pick **Primary** or **Alternate**. And if
a shorthand of that name already exists, the button is listed under **Already
defined — skipped** and your existing one is left exactly as it is.

The app keeps up to 500 figure shorthands. When fewer than that many slots are
free, the screen says how many more it can take, and only the first ones you
leave ticked are added. The message afterwards says how many were seeded and how
many were not added; you can seed those after deleting some shorthands.

The message offers **Undo**, which takes back the shorthands this step added.
One you have already changed in the meantime is left as you made it.

### Bring your glossary terms across

If your Caller's Companion file has **terms** of your own, and the Glossary is
shown (see
[Turn on the Glossary and Custom Figures](./custom-figures.md#turn-on-the-glossary-and-custom-figures)), the import then
offers them on **Terms in this file**, after the shorthands. Each comes across as
a term in your Glossary: a word with its explanation, and no figure. Its
**Source**, where Caller's Companion has one (such as a book and its author),
comes with it as it was written, and shows on the term's page. Its notes become
the term's notes.

Every Glossary entry needs a name and a definition. Caller's Companion has no
**More details**, so each term's starts as its definition. Choose **Edit** to
change either one, or the name, before you add it. More details left blank
there becomes the definition.

- A term with no definition starts unticked and says so. Give it one with
  **Edit**, and it is ticked.
- A term whose name is already a figure's, a shorthand's or one of your entries'
  (or an earlier term's in the same file) can't be added under that name. Leave
  it out, or rename it with **Edit**. Names are compared as your Glossary keeps
  them, so *Ladies wait* and *Robins wait* are the same name.
- A term longer than a Glossary entry can be says so, and can be added once
  **Edit** shortens it.
- A term already in your Glossary as the file has it, from an earlier import of
  the same file, isn't offered again. If every term is, the step doesn't
  appear. A term of your own with the same name is a taken name, as above.

The confirm button counts what is ticked (**Add 2 terms**). Afterwards, **Undo**
on the message takes the terms back out. A term that doesn't fit because your
Glossary is full is left out, and the same message says how many. Choose
**Skip** to add none.

## Bring your dances across from Dance Organiser

Moving from Colin Hume's **Dance Organiser**? It keeps everything in one
Microsoft Access database, `DanceOrg.mdb`. Caller's Compendium reads the
dances in it, and your events, which become programs. It only reads the file:
it never changes it.

1. Open **Import dances** (see [Where to find Import](#where-to-find-import)).
2. Under **Source**, choose **a Dance Organiser database**.
3. Choose **Choose DanceOrg.mdb…** and pick the file (see
   [Find DanceOrg.mdb](#find-danceorgmdb) below). Files over **256 MiB** are
   refused.
4. Choose the dances to import, then commit, as described in
   [Choose the dances to bring across](#choose-the-dances-to-bring-across).

### Find DanceOrg.mdb

`DanceOrg.mdb` sits in the folder Dance Organiser is installed in, next to the
program itself. Close Dance Organiser first, or import a copy of the file.

- **On Windows:** right-click the Dance Organiser shortcut and choose **Open
  file location**. `DanceOrg.mdb` is in the folder that opens. Copy it to a
  USB stick or a shared folder if you are moving to another computer.
- **On a Mac with CrossOver:** Dance Organiser lives inside its CrossOver
  bottle. In CrossOver, select the bottle and choose **Open C: Drive**, then
  open the folder Dance Organiser is installed in. In Finder the bottle is
  under your home folder's `Library/Application Support/CrossOver/Bottles/`,
  in the bottle's `drive_c` folder. (Your `Library` folder is hidden: in
  Finder, choose **Go ▸ Go to Folder…** and type
  `~/Library/Application Support/CrossOver/Bottles`.)

If the file is not a Dance Organiser database, or is encrypted, the review
says so and nothing is imported.

### Choose the dances to bring across

Every Dance Organiser database starts with Colin Hume's own repertoire of
about 3,000 dances, and yours sit among them with nothing to tell them apart.
So the review starts with **every dance at Skip**. Above the list, **Choose
dances** offers filters:

- **Only dances with instructions**: dances whose instructions are filled in.
- **Called at least**: dances called at least that many times, as Dance
  Organiser counts them. (A fresh install holds Colin Hume's own counts, so
  this filter finds your dances only if you have kept the counts yourself.)
- **Format** and **Style**: Dance Organiser's own words, such as "Longways
  duple" and "American".

Set any of them and choose **Select matching dances**: the dances that match
are set to **New dance**, and every other new dance goes back to **Skip**.
**Select none** clears the selection. You can still change any row by hand,
and the count beside the buttons says how many are selected.

### What comes across

| In Dance Organiser | In Caller's Compendium |
| --- | --- |
| Title | The title. A title filed as "Phoenix, The" becomes "The Phoenix". |
| Author | The dance's author, matched to one you already have by name or added. |
| Style and Format | The dance type and formation (below). |
| Rhythm | Meter. |
| Key sig. | Key. |
| Music | Tunes, one per line. |
| Lvl | A custom field, **Dance Organiser level** (below). |
| Collection | A published source the dance cites, matched by title to one you already have, or added. |
| Notes | Calling notes. A web link in them (written `Link="…"` or as a plain address) becomes a source link on the dance instead. |
| Instructions | Figures (below). |
| Footer | Calling notes. |
| Barnes | An English dance's Barnes reference; on any other dance, a calling note. |
| Tempo | An English dance's tempo, when it is a whole number from 30 to 300. Otherwise, or on any other dance, a calling note ("Tempo: 120"). |
| Timing | Calling notes ("Timing: 10"). |

**Dance type.** A style of "American" is a contra (or a square dance, when its
format is "Square"); "Playford" is an English country dance. Dance Organiser's
other styles, such as "General" and "Scottish", don't say which, so the app
doesn't guess: such a dance is imported as a contra, with its style and format
kept in its calling notes, and its review row says so. Change its type in the
editor after you import it, or use **Import and edit** on its row.

**Figures.** Dance Organiser keeps instructions as formatted text. The app
reads the text and turns each phrase line (`A1:`, `B2:`…) into figures,
sentence by sentence, as it reads figures you type, except that in a contra
dance a sentence that only says which way the dancers face (`Face partner`)
belongs to the figure before it, as in the other imports. Any sentence it can't
read stays a figure in plain text, so nothing is lost. Lines before the first
phrase, such as the heading of formation and tunes, go to the calling notes.

**Level.** Dance Organiser's levels run from 1 to 9 on a scale you set up
there, so they are not matched to your difficulty levels. Each dance's level
goes into a custom field called **Dance Organiser level**, which the first
import creates; a later import fills the same field. Like any custom field it
travels with your collection when you share it; turn off **Include in
sharing** for it in the custom fields settings if you'd rather it didn't.

**What doesn't come across:**

- **Called counts.** They are bare totals with no dates, and in a fresh install
  they are Colin Hume's own, so they don't become calling history.
- **The OldDances table.** What it holds is not documented.
- **Dance Organiser's tick boxes** (**Call it**, **Printed**, own tune and the
  like) and its one-letter columns (popular, energy, swings), and on events
  the **Prv** (private), **Acknowledged** and **Updated** boxes.

The dances record no link back to the file, like dances you type yourself or
bring in from your own spreadsheet. If you import the same file again, the
dances you already have show as possible matches and start at **Skip**.

### Your events become programs

Each event in Dance Organiser becomes a [program](./programs.md). Unlike dances,
events start selected when present, even if you select no dances. Above the
list, **Events** says how many there are, how many are already past and how
many are still to come. Untick **Bring its events across as programs** to
import dances only; that is also the way to import a file again without its
events coming in a second time, because the app does not recognise events it
imported before. A file with events and no dances, or whose dances can't be
read, shows the **Events** card without a list of dances, and **Import**
brings in its events.

| In Dance Organiser | In the program |
| --- | --- |
| Org and Event | The title, "Org: Event" |
| Date | The event date |
| Venue and Town | The venue's name, and a venue record with the town (below) |
| Time | The start and end times, when it reads as a time or a range such as "7.30-11pm", "8pm-11" or "20:00 to 23:00". Otherwise it goes in the notes ("Time: after tea"). A time with no am or pm, such as "8-11", or a range ending at twelve with no am or pm on its start, such as "9-12pm", is kept as text rather than guessed. |
| Fee | The pay, when it is an amount with a currency symbol or code, such as "£80", "GBP 80" or "€120". A comma is read as a decimal point ("€ 120,50") only when the app's language writes one, as Danish, Dutch, French and German do. Otherwise it goes in the notes ("Fee: £80 + travel"). A `$` is read as your own region's dollar in the United States, Canada, Australia and New Zealand (the region your device is set to, when it speaks the app's language), and kept as text anywhere else. |
| Band | The band |
| The programme's dances | Slots, each linked to the dance you imported with that title, format and style, or with that title alone when only one dance has it. But if the file identifies the dance and it was not imported or matched to a dance you already have, the slot keeps its title as text instead of linking to another dance with the same title. A dance you left at **Skip** because you already have it links to the dance you have when its row shows exactly one match with the same title and, if the Dance Organiser dance names an author, the same author, so importing a file again for its events keeps your calling history. Any other dance is a slot holding its title. |
| The programme's notes | The program's notes, in their order |
| Any other programme line | A slot holding the line as written |

**Past events are performed.** An event before today becomes a performed
program, with its dances marked performed, so it counts in each dance's
[calling history](./programs.md#track-what-you-have-called). An event today or
later becomes a draft.

**Venues.** With **Use reusable venue records** turned on (see
[Venues](./settings.md#venues)), each event's venue becomes a venue record:
its name, town, postcode, website, the organisation as its sponsor, and the
contact's name, phone and email. A venue you already have with the same name
and town is used instead of a new one (and nothing from the file is written
into it); if you have two with that name and town, the app makes a new one
rather than guess. The review lists the venues it will add and the ones you
already have. A venue's contact stays on your devices, as every venue contact
does: it is left out of Device Sync, and out of anything you share unless you
tick it when you share. With venue records off, each program keeps its venue as text
(the venue's name alone), and the town and contacts are not brought
across.

> **Event notes become ordinary program notes.** Your notes on an event in
> Dance Organiser, which may mention people by name, become the program's
> notes, and so does a time or fee the app can't read as one ("Fee: £80 +
> travel"). Program notes sync to your other devices and can appear in set
> lists and files you share, exactly like notes typed in the app. Check them
> before you share a program.

If the file's events can't be read (a damaged file), or there are more than
20,000 of them, the review says so above the list: the dances still import,
with none of the events or only the first 20,000.

**Undo** after the import removes the programs and the venues it added, as
well as the dances. Venues you already had stay.

## Review before anything changes

Importing from a file, a link or a list opens the **import review** screen, and
nothing touches your collection until you commit there. It works the same
whichever source you pick:

1. **Give the app something to read.** Choose a source, then add a file, paste
   text, or enter a link or ID. For your own spreadsheet or text file you then
   say what each column or label holds (see
   [Bring in your own spreadsheet](#bring-in-your-own-spreadsheet)).
2. **See the plan.** The app reads the material without changing anything and
   lists every dance it found, with how many of its figures it could turn into
   structured moves and how many it kept as plain text, plus any notes about a
   particular dance. **No figures** means the dance has a readable, empty
   figure list; it may still have useful notes, which you can read in its
   details after importing. **Unrecognized** means all its figures were kept
   as plain text. Otherwise, a label such as **2/3 structured** tells you how
   many figures were recognized. Warnings about records the app could not read
   are separate; **No figures** does not mean a damaged record was recovered.
3. **Decide dance by dance.** Each row offers the choices that fit it:
   - **New dance** adds it to your collection.
   - **Re-import onto "…"** updates a dance you imported before (see
     [Re-import an archive dance](#re-import-an-archive-dance-to-pick-up-a-correction)).
   - **Same dance — replace "…" with this version** replaces a dance that looks
     like the same one (see [Avoiding duplicates](#avoiding-duplicates)).
   - **Import as a new (duplicate) dance** keeps both.
   - **Skip** leaves it out.

   Anything the app is unsure about starts at **Skip**, so it never guesses its
   way into your collection. A Dance Organiser database starts with **every**
   dance at **Skip**, and offers filters to choose them (see
   [Bring your dances across from Dance Organiser](#bring-your-dances-across-from-dance-organiser)). If something is wrong with the **whole file**,
   such as an incomplete `.USR` or a file from a newer version of the app, a
   warning at the top of the list says so and what to do about it. If some of
   the dances or programs in a shared file, pasted JSON or a dance code
   couldn't be read, the warning says how many, such as *"1 entry couldn't be
   read and won't be imported."* The summary afterwards counts them again as
   **Couldn't read**, separately from the dances you chose to skip.
4. **Commit.** Choose **Import**. Only now are the dances you accepted written
   to your collection.
5. **Undo if you need to.** The summary afterwards says what happened to each
   dance and offers **Undo** until you choose **Done**. Undo removes everything
   the **Import** button added.

Want to look at one dance properly before the rest? **Import and edit** on its
row imports that one dance straight away and opens it in the editor. Not
every row has the button (a shared program's rows don't, for example), and it
waits while a row is set to **Skip**. If the row
is set to re-import or replace, it updates the matching dance as that choice
would, and asks you first. The row then shows **Imported**. A dance brought in
this way stays even if you leave the review, and the summary's **Undo** doesn't
remove it. A note above **Import** keeps count, such as *"2 already imported ·
leaving won't remove them"*.

Want to check what **Import** will bring in before you choose it? When only
some of the rows are set to come in, **Review selected** above the list
narrows it to those rows. A row you change while the list is narrowed stays in
view, so you can change it back. **Show all** brings back the rest of the list
and the tools for choosing rows, such as **Set all matched dances to**.
**Import** always counts the whole list, not just the rows on show.

If you go back or close the screen while you are still deciding, the app asks
**Discard this import?**, because leaving throws away the list and your choices
on it. If you already brought dances in with **Import and edit**, the question
says they stay in your collection. Choose **Keep reviewing** to stay. Where the
list and detail pane are side by side, the app asks the same if you choose a
dance, an online result, **Manage custom fields** or **Recently deleted** in the
list while the import is open.

![The import review screen listing each dance with its structured-figure count; each possible match offers to replace the existing dance with this version, import it as a duplicate, or skip it, and a Skip all possible matches button sits at the top](images/import-review.png)

### Read an import with your rules

The [rules you have created](./authoring.md#teach-the-app-your-own-wording) for lines
you typed are used for imports too. A line that would have stayed an unrecognized
figure becomes the figure its rule has, and so do lines like it. The review's count of
structured figures includes them. This goes for everything you bring in except dances
from ContraDB, The Caller's Box and published collections, whose wording isn't yours.

If you import a spreadsheet, a text file, a Caller's Companion library or a Dance
Organiser database and some lines still aren't recognized, the app asks whether you
want to choose figures for them. It asks after you choose **Done** on the summary:

- **Not now** keeps them as text. You can still change them one at a time in the
  dance editor.
- **Review lines** opens
  [**Unrecognized figures**](./authoring.md#go-through-the-lines-that-werent-recognized),
  with the lines of all the dances you just imported, the most frequent first. You can
  stop at any point. When you leave the list, the app changes the lines you chose
  figures for in those dances, and any others it can now read.

The app doesn't ask about dances you brought in with **Import and edit**, or about a
shared file or a dance code. Older dances don't change: use
[Re-check unrecognized figures](./authoring.md#fix-figures-an-import-could-not-read)
for them.

## Avoiding duplicates

Re-importing the same dances should not clutter your collection, so the app
watches for matches:

- **Same dance, same source.** If you import a dance you have imported before
  from the same source, the app recognizes it and offers to **update** the
  choreography of the one you already have rather than adding a copy (see
  [Re-import an archive dance to pick up a correction](#re-import-an-archive-dance-to-pick-up-a-correction)).
  An online search import says **"…" is already in your collection**.
- **Same dance, from another source or typed in.** If a dance matches one
  already in your collection by title, author, and figures — the same moves in
  the same order, even if the timing or notes differ — and yours came from a
  different archive, or is one you typed in yourself, the app prompts rather
  than adding a second copy. In a single-dance online import, a dialog says
  **You already have this dance** and offers three choices:
  - **Same dance (update existing)** links the import to your copy. It replaces
    your version with the online record's, including its title, figures, notes
    and tags. Your rating (unless the online record carries one), custom
    fields, its place in your programs and its calling history are kept.
  - **Import a second copy** adds it beside your dance and keeps both.
  - **Cancel** leaves your collection unchanged.

  On the review screen, the row is marked for you to decide.
- **Looks like something you already have.** If a dance closely matches one
  already in your collection by title and author but did not come from the same
  source, the review shows **Possible match — choose how to import:** and asks
  you to choose: **Same dance — replace "…" with this version**, **Import as a
  new (duplicate) dance**, or **Skip**. **Same dance — replace** keeps the existing dance's identity (its id,
  created date and history) but replaces its content with the imported version,
  including its title, calling notes, tags, hook, walkthrough, status, links
  and source citations. Custom fields the import carries replace yours; the rest
  of your custom fields are kept. Your star rating is kept unless you import a
  spreadsheet or a Caller's Companion file that carries one, which replaces
  yours; a rating in a shared file is ignored. Also kept, unless the incoming
  version carries its own, are who interpreted the dance and when, its other titles, its meter and key, its
  Barnes reference and tempo (which stay only when the imported dance is an
  English dance), and a square's kind, repeat order, new partner, singing call and
  free-form setting. Before you commit, the review warns how many existing
  dances will be overwritten.
- **Same dance, written another way.** Archives spell and annotate titles
  differently: The Caller's Box has `A-1 Reel {variant}` where your collection
  might have `A1 Reel (Imp Var)`. When a dance's title matches one you already
  have once punctuation and a trailing note in brackets are set aside, **and**
  the two share an author, the review offers a **Same dance under another
  title — replace** choice for each such dance. Nothing is chosen for you. When
  these are a row's only matches, the row is headed **Possibly a dance you
  already have, under another title**, starts at **New dance**, and is left
  alone by **Skip all possible matches**. When the row also has an ordinary
  possible match, the choices are added to that row, which starts at
  **Skip**. A single-dance online import asks the same question in a dialog
  (**Is this a dance you already have?**), where you pick the dance to replace
  or **Import as a new dance**; replacing it keeps your rating, custom fields, its
  place in your programs and its calling history, but takes the incoming title,
  figures, notes and tags. (A rating the incoming record carries would replace
  yours.) A title like `New Dance (Velvet)`, whose
  bracket is the dance's real name, is not treated this way, and nor is a
  bracket holding only a part number, as in `Rickett's Hornpipe {#2}`.
- **Same name, different choreography.** When the title and author match
  confidently but the *figures* differ, the app shows a **Variation of "…"?**
  block that shows exactly which lines changed. It offers **Import as a
  variation of "…"**, which keeps it as its own dance (leave **Also link back
  to "…" as a related dance** checked to link the two), or **Same dance —
  replace**. Two dances that differ only in timing or in which figure carries
  the progression count as the same dance and never raise the prompt. Nor do
  figure notes: a line the incoming dance adds offers **Show note** when its
  figure has a note, so you can read it before you choose. A hey line names its
  second pair when the hey states one (*"… - then partners pass left"*), so a
  change of who passes second shows.

  You may have **several dances with the same title**, such as two editions of
  one dance. Each choice then also shows what tells them apart: the credit, how
  many figures each has, and where it came from. The comparison is against the
  dance you pick, so pick one to see how it differs. **Same dance — replace**
  replaces exactly the dance you picked, and **Undo** puts that dance back. If
  two of your dances still look exactly alike, the review can't say which one a
  choice would change, so it offers neither for replacing or linking: import
  the incoming dance as a new dance or skip it, then sort them out in your
  collection.

  In a **single-dance online import** (the **Import** button in the online
  preview), the same question appears as a dialog with **Import as a
  variation**, **Same dance (update existing)** or **Cancel**. **Same dance**
  replaces the existing dance with the incoming version, including your edits
  and tags (and its rating, if the incoming record carries one), but keeps its
  custom fields, its place in your programs and its calling history.

  If **several of your dances** have the online dance's title and author, the
  online import first asks **Which of your dances is this?** and lists each
  one, with its credit, how many figures it has, and where it came from when
  their titles are the same. Pick one, and the usual question is asked about
  that dance, with a line saying which one you chose (**The one you chose:**
  and the same details as the list): its figures are compared with the
  online version's, and **Same dance** replaces exactly that dance, which
  **Undo** puts back. Or choose
  **Import as a new dance**. Dances that look exactly alike are not listed,
  for the same reason as in the review.
- **A record with no figures.** Some sources send a dance without its figures —
  The Caller's Box does when the choreographer has not allowed them to be
  shared. Replacing one of your dances with such a record would erase its
  figures, so no **Same dance** or **Same dance under another title** choice is
  offered for it, in the review or in a single-dance online import. The record
  can still be imported as a new dance (or, where the figures differ from a
  matching dance, as a variation), and a note says so.

### Re-import an archive dance to pick up a correction

Archives correct their dances from time to time. When the review screen
recognizes a dance you already imported, it offers **Re-import onto "…"**,
naming the dance it would update, so there is no doubt which one it will touch.
Choose it, and the incoming version's **figures, formation and progression**
replace those of the dance you already have instead of adding a second copy.

The figures bring their dance form with them: figures from a contra source make
the dance a contra dance, and English figures make it English. When the dance
has no meter or key yet, the incoming ones fill them, since English figures are
counted in bars of the meter; a meter or key you already set stays. In the same
way, a dance with the standard phrase structure takes the incoming one, so a
dance in 3/2 counts its phrases in 3-beat bars (`4*8*3`) as a fresh import
would; a phrase structure you already set stays. The beats a bar is
**Counted in** travel with the phrase structure: the dance takes the incoming
phrases and count together, only when it has the standard phrases and states
no count of its own. A dance that states a count keeps its own phrases and
count.

Everything else on the dance is yours and stays as it is: its title, authors,
calling notes, walkthrough, status, rating, tags, links, tunes, custom fields and
source citations. One exception: only an English dance has a Barnes reference,
a **Starts improper** mark, a tempo and a **Counted in** number of beats, so an
English dance that the incoming
figures make a contra dance loses them, and setting it back to English does
not bring them back. Your own ratings, tags and notes are never overwritten by a
re-import, whatever the source: a share file or other Caller's Compendium file,
a published collection, a Caller's Companion `.USR` file, ContraDB or The
Caller's Box. Only the dance's record of where it came from is updated, to the
version you re-imported. If the incoming version has no figures the app can
read, your figures are kept.

To pick up a corrected **title or credit** as well, tick **Also update title
and credit** under that row's **Re-import onto** choice. It is off on every row
each time you import, and applies only to the row you tick it on. The dance
then also takes the incoming title and authors; if the incoming version names
no author, yours are kept. Its rating, tags, notes, links and status still
never change.

Before you commit, a note above the **Import** button says how many existing
dances a re-import will update, how many of those will also take the file's
title and credit, and how many will lose their Barnes reference, **Starts
improper** mark, tempo or beats a bar because the incoming figures make an English dance another
form. Each such row says which of them it loses.

A shared file carries the tags, custom fields and published sources its dances
use. Those that only a re-imported or skipped dance needed are not added to
your collection, and one you had deleted stays deleted.

It carries their **difficulty levels** in the same way, and importing never
renames or moves a level you already have. A dance at a level you have, even
one you renamed, arrives at yours. A level you don't have is added after your
own, and one you had deleted comes back with the name you gave it, only when a
dance you import needs it.

Some things in a shared file are never brought in, even if an older version of
the app put them there: a program's **Pay** and **Perform dialect**, the
sender's star **ratings**, and a venue's street address. A venue's contact
people do come in, because the sender chose to include them.

Dances already in your collection offer **Re-import onto "…"** and **Skip** in
the review list, and **Skip** is the default, so choose **Re-import onto** on
the ones you want updated. When many dances match, use **Set all matched dances
to:** at the top of the list to set every one to re-import or skip at once (you
can still change single rows afterwards), and **Skip all possible matches** to
skip every row marked **Possible match** (not a row whose only matches are
under another title). It also skips rows marked **Couldn't check for
duplicates**: a title written entirely in a script the duplicate check can't
compare, such as Japanese, is never matched to your dances, so it starts at
**New dance** with that label. The summary counts re-imports separately, such as
**Re-imported: 4**, so you can see at a glance how much of an import was new
and how much was an update.

**Skip** leaves your copy of a dance exactly as it is, but programs in the same
file still point at it. When a `.USR` file or a shared program uses a dance the
review recognized as one you already have and you left it at **Skip**, or one you
brought in with **Import and edit**, its place in the program links to the dance
in your collection. In a shared program, a dance that is not brought in and
was not recognized — including a **Possible match** you skip — still becomes a
*Dance not imported* note in the program. From a `.USR` file, such a dance's
place in the program shows its title instead, so the program still reads as
you planned it, and you can make the dance from that slot later. If the app
could not write the dance, the slot shows its title and a *Dance not imported*
line, and the import says so; if it could not read the dance from the file at
all, just the *Dance not imported* line. A slot for a dance you deleted in
Caller's Companion is left out of the program, as Caller's Companion has nothing left to
show for it; the import result notes it. Its first alternate, if it had one,
moves up to take its place, as when you remove a dance in the program editor,
and the same happens to an empty slot's alternate.

Re-importing replaces that dance's figures, formation, and progression with the
incoming version's, with the dance form they need (and its title and credit, if
you ticked the box), so if you have edited them in your copy, look before you
commit. The **Undo** on the summary reverses the whole import if it wasn't what
you wanted (but not a dance you brought in with **Import and edit**).

### Refresh choreography on one saved dance

You can also refresh one dance from the dance itself, without opening the
import screen.

1. Open the dance, from **Collection** or anywhere else you can see its
   details, such as a program or search results.
2. Choose **Re-import choreography** (the refresh button, or in the **More
   actions** menu).
3. Choose where to look: **The Caller's Box**, **ContraDB**, **Link or ID**, or
   **Caller's Compendium JSON**.
   - **The Caller's Box** and **ContraDB** search for the dance's title and show
     the results under **Choose the dance to re-import**. The app never picks
     an online match for you.
   - **Caller's Compendium JSON** asks for a file holding exactly one dance and
     no program.
4. Review the preview, then choose **Import**. The message **Choreography
   updated.** confirms it. The preview shows the dance's own authors and
   interpreters, and the years it was composed and interpreted, because a
   re-import keeps them; the source's credit and years are not shown and are
   not applied. Beside the Collection list, if you open an import while the
   dance is still being fetched, the preview shows once you close the import.

If the source spells the title differently from your copy — `A-1 Reel` on The
Caller's Box against your `A1 Reel` — the title search finds nothing. Choose
**Link or ID** instead and paste the dance's Caller's Box or ContraDB address,
or enter its ID number, as for
[importing a dance by link or ID](#import-a-dance-by-link-or-id). A pasted
address selects its own source. A bare ID number is looked up in the source
selected above the field, which starts on the one your dance was imported from
(The Caller's Box when it has none), so check it before you fetch. An address
the app doesn't recognize is reported before anything is fetched, and a dance that does not exist, or a source that cannot be reached,
says so in its own words.

If the source does not provide the dance's figures — The Caller's Box shares
them for only some dances — the app tells you so and leaves your dance
unchanged, rather than replacing your figures with an empty list.

The refresh replaces only the dance's **figures, formation and
progression**, with the dance form they are written in, the
meter and key if the dance has none, and the phrase structure if it has the
standard one. The Caller's Box and ContraDB hold contra
dances, so refreshing an English dance from them makes it a contra dance. When
the refresh changes the dance's form, a notice at the top of the preview says
so, and names the Barnes reference, **Starts improper** mark, tempo and
**Counted in** beats it will remove, since only an English dance has them. Everything else is kept: your title,
notes, rating, tags, links, custom fields, authors, citations, and other saved
metadata. The import review's **Re-import onto** replaces the same parts, and removes the same
fields from an English dance it makes contra: a row set to **Re-import onto** says
when the dance's form changes and names what that removes, and the note above
**Import** counts the dances that lose their Barnes reference, **Starts
improper** mark, tempo or beats a bar. Its **Same dance — replace** choices are different: they replace the dance's content (see
[Avoiding duplicates](#avoiding-duplicates)).

## Importing whole programs

Everything above brings in **dances**. You can also import a whole
[program](./glossary.md#program), such as a night's set list, in one go. The
app matches each dance to your collection, or imports it for you, as it reads
the list. These live in the **Import program** menu on the **Programs** screen,
because they build a program rather than only adding dances:

- **From title list**, for a list you already have written down: see
  [Build from a list of titles](./programs.md#build-from-a-list-of-titles).
- **From ContraDB**, for an event, by pasting its link or searching for it by name:
  see [Import a program from ContraDB](./programs.md#import-a-program-from-contradb).
- **From calendar**, turning your online calendar's bookings into draft programs:
  see [Import programs from your calendar](./programs.md#import-programs-from-your-calendar).

A program someone shares with you as a file comes in through **Import dances**
instead: see
[Open a shared program someone sent you](#open-a-shared-program-someone-sent-you).

If you want the dances but **not** a program, use
[Bring in a list of dance titles](#bring-in-a-list-of-dance-titles) instead.

## Move your whole library: backup and restore

Importing adds dances to the library you have. To move your **whole** library,
with your dances, programs, custom fields, dialects, themes and settings, from
one device to another, or to keep a safety copy, use a backup instead. Both
are in **Settings ▸ General ▸ Backup & restore**:

- **Export a backup** writes your whole library to one file. Keep it somewhere
  safe, or copy it to your other device.
- **Restore from a backup** **replaces everything** in the app with the
  backup's contents. Use it to set up a device or recover, not to combine two
  libraries. The app asks you to confirm first.
- **Backup reminder** reminds you **Weekly** or **Monthly** (or **Off**) and
  shows when you last backed up.

A backup file opened like a share file isn't imported: the app says it is a
backup and points you to **Restore from a backup**. The same goes for a backup
pasted into **Import dances** or fetched there from a URL. For the full steps,
see [Backup & portability](./backup-portability.md).

## Where to go next

- New to the app? Start with [Getting started](./getting-started.md).
- Keeping your library safe and moving it between devices:
  [Backup & portability](./backup-portability.md).
- Want imported dances to read in your own words and role names? See
  [Dialects](./dialects.md).
- Tidying up a dance after it lands: [Write & edit dances](./authoring.md).
- Sending dances the other way: [Share, print & export](./sharing.md).
- Unsure about a term used here? [App terms](./glossary.md) has plain
  definitions.
