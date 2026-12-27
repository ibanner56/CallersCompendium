# Share, print & export

A dance or a program is only half useful while it lives on one device. This guide
covers every way to get your work *out* of Caller's Compendium — as text you can
paste into an email, as a PDF you can print, or as a file you can hand to another
caller — and, just as importantly, what the app deliberately leaves behind.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold** — like **Export**, **Copy set list**, and **Continue**. The
> first time a dance term appears it links to [App terms](./glossary.md), so
> you can get a plain-language definition without losing your place.

Looking for a copy of *everything* — your whole collection, your settings, your
dialects — to move to a new device? That is a different job, and
[Backup & portability](./backup-portability.md) covers it.

## Share a dance

Open a dance and choose **Export**. (On a narrow screen, the same actions are in
the dance's **More actions** menu.) There are six actions:

| Action | What happens |
|---|---|
| **Share dance (text)** | Hands a plain-text dance card to your system's share sheet — email, messages, notes, whatever you have |
| **Share dance file** | Packages the dance, with the details that go with it, into a `.ccshare` file for another Caller's Compendium user |
| **Show code** | Shows the same dance file as a full-screen QR code, and keeps the screen awake while it shows — see [Show a dance as a code](#show-a-dance-as-a-code) |
| **Copy dance** | Puts the same text on your clipboard, and confirms with "Dance copied to clipboard." |
| **Export dance as JSON** | Builds the same file as **Share dance file**, named `.json` instead, then offers **Save**, **Copy raw JSON**, **Share**, or **Cancel** |
| **Export / print PDF** | Builds a PDF and opens your system's print dialog |

With calling cards turned on in **Settings ▸ Experimental ▸ Calling cards**,
there is a seventh: **Print calling card**, which prints the dance on a small card — see
[Print calling cards](#print-calling-cards).

**Copying a selection instead.** On Windows, macOS and Linux you can also drag
across part of a dance's page to select it, then copy the selection<!-- keyboard --> with
**Ctrl-C** (**Cmd-C** on macOS)<!-- /keyboard -->. That copy
is what the page shows: it follows your dialect and, once **Canonical figure
text** is on in [Settings](./settings.md#dance-details--shorthands), the dance
page's **Canonical** switch. It also carries **Always show verbose figure text**,
figure capitalization, **Show turns as decimals** and **Show numbered headings
one way** when those are on. (Decimal turns show only while verbose text is off.) Bold and underline in a figure's
note or your own figure text copy as the `*` and `_` marks you typed.
**Copy dance** applies neither the
switch nor any of those preferences: it always uses your active dialect,
whatever the switch says — see
[Which words a dance export uses](#which-words-a-dance-export-uses).

**Export / print PDF** is a real print path, not a save-to-PDF shortcut: your
operating system's own dialog opens, and from there you can send it to a printer,
save it as a PDF, or cancel. This works on every platform the app runs on,
including Linux.

A PDF can print Japanese text (hiragana, katakana and the everyday kanji). Rarer
kanji, Chinese-only characters and Korean may still show as empty boxes.

A PDF is laid out on the paper size you pick in the print dialog — Letter, A4,
or another size — and every page carries "Page 1 of 3" at the bottom. From the
second page on, the dance's or program's title also runs along the top.

**File names.** A dance or program you share as a file (`.ccshare` or `.json`)
is named after its title, keeping its letters in any script ("Contredanse à la
française" stays that way) and replacing characters that can't go in a file name
with `_`, and shortening a very long title. A program's file name and its PDF's suggested name end with the event
date — `Saturday_Contra_2026-10-31` — so a weekly program doesn't export under
the same name every time. Backups are named for the day you took them on your
device's clock.

### Which words a dance export uses

Text you share or copy, and a PDF you print, are written in your **active
[dialect](./glossary.md#dialect)** — the one selected in the app right now. Hand
a card to a caller and it reads the way you speak.

This is the *active* dialect, not the dance detail screen's **Canonical**
switch. Flipping that switch changes what you see on screen; it does not change
what an export contains. To export in different words, switch your active
dialect first — see [Dialect](./dialects.md#switch-dialect-on-the-fly). If
**Auto-convert all discouraged terms** is on (the default), common older terms
are also shown in current wording — see
[Discouraged terms](./dialects.md#discouraged-terms).

One exception: a dance whose author has asked that it only be called with
**larks** and **robins** exports with those role terms whatever your dialect,
and switching dialect does not change them. The rest of your dialect still
applies — see [Good to know](./dialects.md#good-to-know).

The field labels around the content — *Type*, *Formation*, *Level*, *Figures*, *Calling
notes*, and so on — follow the app's language setting, not your dialect, and so
does the punctuation after them (in Japanese, a full-width colon:
`フレーズ：AAB`).

### Headings, comments and diagrams in text

A PDF or a calling card prints a dance's
[headings, comments and diagrams](./authoring.md#headings-comments-and-diagrams)
as a heading, a line in italics and a picture. With **Show numbered headings one
way** on in [Settings](./settings.md#dances), a printed "Second Figure" reads
"Part 2", as on the dance's page; text and files keep the words you wrote. Text you share or copy, and the
[dances spreadsheet](#export-dances-as-a-spreadsheet-csv), mark them, in any
language:

```
— Part 2 —
» All home
┌ Facing down in lines of four
│   ↓ M1 W1 M2 W2 ↓
└
```

The first is a heading and the second a comment, and a `│` line after either is
more of it. `┌` starts a diagram, with its caption if it has one, each `│` line
is a row of its picture, and `└` ends it. Bring the text back in, with
[a text file](./imports.md#bring-in-dances-you-typed-up),
[a spreadsheet](./imports.md#bring-in-your-own-spreadsheet) or
[Add figures from text](./authoring.md#add-several-figures-at-once), and each
comes back as what it was. You can type the same marks in a file of your own.

A step can also have two marks of its own, written beside its phrase and its
count:

```
A2  Circle left 3 places (8 beats)
[A3]  Partner swing (16 beats)
[Tag]  Balance the ring (4 beats, not counted)
```

- A phrase label in brackets is one the dance's author gave the step, kept as it
  is because the app would show another.
- "Not counted" means that the step adds nothing to the dance's length, such as
  a tag after the last time through.

Both come back with the text file or the spreadsheet. **Add figures from text**
reads "not counted" in English only. To set either in the app, see
[Figures that aren't counted](./authoring.md#figures-that-arent-counted) and
[A phrase label of your own](./authoring.md#a-phrase-label-of-your-own).

A dance *file* (**Share dance file** or **Export dance as JSON**) is different: it
carries the dance itself rather than your wording of it, so it opens in the
recipient's own dialect.

### Share a dance file

**Share dance file** and **Export dance as JSON** build the same file: the dance,
its credited authors, its tags and difficulty level, the published
sources it cites, its [custom fields](./glossary.md#custom-field), and any of
[your own new figures](./authoring.md#your-own-figures) it uses, without your
notes on them. The only
difference is the name — `.ccshare` or `.json`. Authors' private details
are removed (see [What stays private](#what-stays-private)), and custom fields
with **Include in sharing** turned off are left out. Your star rating of the
dance is left out too; it stays on your devices and in your backup.

On Linux the system has no file share sheet, so **Share dance file** is
labeled **Save dance file…** and saves the file through the system dialog
instead; choosing **Share** in the JSON dialog does the same.

Opening either file in Caller's Compendium goes through import review before
anything is added. Tags, sources, and custom fields the recipient already has are
reused, and their own edits are never overwritten. A custom field in the file
with the same key as one of theirs is the same field when it has the same type
(and, for a choice field, the same choices): its values go into their field,
which keeps their name, choice order, **Show in list**, **Searchable** and
**Include in sharing** settings. If the type or the choices differ, the values
go into the field with their key plus `_2` instead, so their own field never
changes meaning. That field is added the first time; when the same file comes
again, its values go into the same `_2` field. If `_2` is already taken by a
field that differs, or by another field in the same file, the next number is
used. Import review says so before anything is
added. A link to a video or web page
comes along as it is. A link to a related dance comes along when that dance is
imported from the same file. It also comes along when the recipient already has
the related dance from an earlier file, as long as that dance is in this file
too or the sender added it by hand rather than importing it. Otherwise that one
link is left out, and the rest of the dance still imports. After the import, a
summary says what happened to each dance, lists any dance that could not be
imported and any link that was left out, and offers **Undo** until you choose
**Done**.

### Show a dance as a code

**Show code** opens a full-screen QR code that holds the same dance file
**Share dance file** sends, with the dance's title underneath. The screen stays
awake while the code is up, so you can hold it out for someone to read. It needs
no network, and the app asks for no new permission.

The code carries exactly what [a dance file](#share-a-dance-file) carries, under
the same privacy rules: authors' private details are removed (see
[What stays private](#what-stays-private)), custom fields with **Include in
sharing** turned off are left out, and your star rating and your notes on your
own figures stay on your devices.

The other caller reads the code with their phone's own camera app: the iPhone
Camera, or the Android camera or Google Lens. The camera offers a link; tapping it
opens the dance in Caller's Compendium's import review, where they add it as
they would a file you sent. Their phone needs no network, and Caller's
Compendium doesn't ask them for camera access to do this. On a phone or tablet
they can instead choose **Scan a dance code** in **Import…**, which takes a
photo of the code in the app, and on any device **Dance code from a picture…**
opens a photo or screenshot of it. See
[Open a dance someone shows you as a code](./imports.md#open-a-dance-someone-shows-you-as-a-code).
A computer has no camera app to do this, but someone on a computer can open a
screenshot of the code with **Dance code from a picture…**, or you can send
them the dance with **Share dance file**.

A short dance is drawn with the Caller's Compendium logo in the middle. A longer
one is drawn without it, because the logo would cover too much of a code that
full. A dance too long for any code (a long walkthrough is the usual reason)
says so, and offers **Share dance file** on the same screen. On Linux that
button is labeled **Save dance file…**.

A caller on version 0.11.0 or 0.11.1 can't open these codes: their app usually
says the code was made by a newer version and asks them to update, though for a
very long dance it says only that the code can't be read. You can still open
codes that 0.11.0 and 0.11.1 made.

## Share a program

Open a program and choose **Export**. Five actions, and a sixth for a program
with a date:

| Action | What happens |
|---|---|
| **Share set list (text)** | Hands a plain-text set list to your system's share sheet |
| **Share program and dances** | Packages the program *and* its dances into one file to hand to another caller |
| **Copy set list** | Puts the set list text on your clipboard, and confirms with "Set list copied to clipboard." |
| **Export as JSON file** | Opens a choice to **Save**, **Copy raw JSON**, **Share**, or **Cancel**. The same package is named `.json` for a recipient who doesn't have the app, or when you want to read the file yourself |
| **Export / print PDF** | Builds a PDF set list and opens your system's print dialog |
| **Add to calendar (.ics)** | Only when the program has an event date and, in the builder, once it is saved. Writes a calendar file for your calendar app — see [Put programs in your calendar](#put-programs-in-your-calendar) |

With calling cards turned on in **Settings ▸ Experimental ▸ Calling cards**,
there is one more: **Print calling cards**, one small card for each of the program's dances — see
[Print calling cards](#print-calling-cards).

The set list — text and PDF alike — is titles, event details, and slot notes by
default, with each dance's author shown next to its title if you have authors
turned on, and its meter, key and tempo (with the beats an English dance is
counted in, where they differ from its meter) if you have meter, key, tempo and
Barnes turned on
(see [Choose which dance fields appear](#choose-which-dance-fields-appear)
below).

The program's own **Notes** print at the end of every set list, text and PDF,
whichever choice you make below. Nothing leaves them out, so don't keep anything
private there if you share your set lists.

When you choose **Share set
list (text)**, **Copy set list**, or **Export / print PDF**, the app asks
**Include figures?** with two choices:

- **Set list only** — titles, event details, the program's notes, slot notes, the
  author, and the meter, key and tempo, with the beats an English dance is counted in (the
  default). None of your other selected dance fields appear
  here — formation, level, mixer, status, phrase, calling notes, walkthrough,
  tunes, hook, sources, the composed and interpreted years, the interpreters
  and the Barnes reference only ever show up on the richer per-dance card
  described next.
- **Set list and figures** — appends a full card for each dance after the set
  list, showing every dance field you've selected alongside its figures. The
  cards use your app language for field labels; the figure text uses your
  active dialect. Alternate dances are marked "Alternate". A dance with no
  structured figures still gets its card when it has calling notes, a
  walkthrough, a hook or a published source and you've selected that field; a dance with nothing to show
  beneath its title gets no card.
  In the shared or copied text, the cards list figures without their beats
  (or bars, for an English dance), and each phrase label (such as *A2*) sits
  on a line of its own above the figures that start in that phrase (a figure
  that takes no beats of its own, such as the "cast down" of an imported
  "(8) Partner swing; cast down", is listed under the phrase of the figure
  before it, and on its line, as on the dance's own card). A single
  dance's own **Share dance (text)** or **Copy dance** card still puts the
  phrase label and count beside every line, and writes two figures called
  with one count on one line: `A1  partner swing; cast down (8 beats)`. A
  figure keeps a line of its own after one with a note, a progression mark or
  no count, where it would be a free-form square's only line (its lines have
  no phrase label, so one line on its own would read as two typed figures),
  and where
  the two would not read back as two figures (a hey or a mad robin, whose
  wording has a comma, or an unrecognized figure). A side of a
  [meanwhile](./glossary.md#meanwhile) whose count differs from the group's is
  followed by its own, as a bare number: `robins turn alone (4) while neighbor
  swing (8 beats)`. That number is left out in an English dance, and in a contra
  dance where an import would not take it as that side's count.

In the PDF, each dance's card starts with its number from the set list, such
as "3. Petronella", so you can find it from its line. An alternate's card
says "Alternate" instead, and a dance in two slots is labelled by the first,
as its calling card is.
A card that fits on one page is never split: when it would run past the
bottom of a page, the whole card starts on the next one. A card longer than a
page continues on the next page under its number and title with "(continued)",
such as "3. Petronella (continued)", so you can always tell whose figures
you're reading. When the page begins in the middle of a phrase, the top of the
page also shows the phrase's label, such as "A2 (continued)", in a single
dance's PDF too. It breaks
between two figures, carrying at least two of them over, or after its figures.
A phrase label (such as *B1*) stays on the same page as the figure under it, in
a single dance's PDF too. Only very long text can break elsewhere: figure notes
long enough that two figures no longer fit on one page (a note too long to
fit on a page with its figure, or with the first figure and the dance's title,
continues on the next), and calling notes, a walkthrough or any other text
longer than a page. A custom figure too long for one page puts its count on
the line under it, and the "(continued)" title at the top of a page shortens
a very long title, ending it with "…".

A program's [times](./programs.md#times) appear in the set list too: the
dance's start and end beside the date, such as "7:30 PM–10:30 PM", with
"(next day)" when it ends after midnight, and the **Beginner lesson** on its
own line. **Arrive by** never appears in the set list or the PDF: it is your
own logistics. When the program has a start or end time, the PDF's venue
details leave out the venue's usual **Time**. A program file you share (**Share program and dances**, or
**Export as JSON file**) keeps all four times, so a guest caller you send it
to knows when to arrive.

If none of the program's dances have anything to put on a card — no structured
figures, and no selected calling notes, walkthrough, hook or published source —
the question is skipped and the export proceeds as set-list-only automatically.

Canceling the dialog (or dismissing it) stops the export — nothing is shared or
copied.

If something goes wrong the app says so plainly — "Couldn't share this set list",
"Couldn't export this set list" — and nothing is sent.

### Choose which dance fields appear

**Settings ▸ Collection ▸ Shared dance fields** is a checklist of every dance
field, other than the figures, that a dance card can show: author, formation, level, mixer, status, phrase, calling
notes, walkthrough, suggested tunes, hook, published sources, and meter, key,
tempo and Barnes. Everything except suggested tunes, the hook and published sources
is on by default; those three are off by default. In a dance shared or copied as text, and the dance cards of a set
list shared with figures, **Formation** also brings the dance's type
(`Type: English (ECD)`) on the line before it, so text you import again comes
back as the same type of dance. A PDF or calling card shows the formation
without it.

**Authors** also prints the year the dance was composed beside its authors,
such as *Pat Shaw (1951)*, and who interpreted it and when on a line of its
own, such as *Interpreted by Cecil Sharp (1916)*. **Meter, key, tempo and
Barnes** prints the tune's meter and key, and an English dance's tempo, on one
line, such as *Meter: 6/8 · Key: G minor · Tempo: 112 BPM*, with the beats an
English dance is **Counted in** after the meter where the two differ
(*Meter: 4/4 · Counted in 2*), and the Barnes
reference on the next, such as *Barnes: BIII p. 92*.
It is on by default. If your checklist was saved by a version of the app that
didn't offer it, it is off: tick it to print them.

A published source prints as one line per citation, such as *Give-and-Take —
A. Author, 1990 (p. 12, no. 3)*: its title, author and year, then the page and
number you recorded. The source's web address is not printed. A citation whose
source has since been removed from your library still prints its page and number
under "(unknown source)". A dance's custom fields and its links (video, source,
related dance) never appear on a card. Only a
[shared dance file](#share-a-dance-file) carries them (a custom field only if
you marked it **Include in sharing**).

Turning a field off removes it everywhere it would otherwise appear — but
**the plain numbered set-list line shows only the authors' names and the
meter, key and tempo** (with the beats an English dance is counted in, where
they differ from its meter), such as *1. Lilac Lane — by A. Author (English;
Meter: 6/8 · Key: G minor; 5 min)*, where the form is named only when the
program mixes forms. The rest only appear on the richer per-dance card: the "Set
list and figures" appendix, a single dance's own **Share dance (text)**/**Copy
dance** card, a single dance's PDF, or a printed calling card. Figures are not
part of this list; they stay controlled by the **Include figures?** choice
above.

### Share a program with its dances

**Share program and dances** is the one to reach for when you are handing an
evening to another caller. It builds a single self-contained file — a
`.ccshare` file — containing:

- the program itself;
- every dance the program's slots refer to, except one deleted for good on
  another device, which travels as the words "Deleted dance" (see
  [Programs](./programs.md#when-a-dance-in-a-program-is-deleted));
- the authors credited on those dances;
- the tags, published sources, and [custom fields](./glossary.md#custom-field)
  those dances use, so the recipient can import them completely;
- any of [your own new figures](./authoring.md#your-own-figures) those dances
  use: each one's name, description, parameters and wording, but not your
  notes on it; and
- the program's linked [venue](./glossary.md#venue), if it has one.

The file leaves out the program's **Pay**, its
**Perform dialect**, whether you [archived](./programs.md#create-and-manage-programs)
it, and the star **rating** on each dance. Those stay on your own devices and in
your [backup](./backup-portability.md), and still move with [Device Sync](./device-sync.md). A
program you archived arrives unarchived, so it shows in the other caller's list.
**Show pay** in Settings does not change this: share files omit pay whether it
is on or off. Pay is never part of the shared set-list text or PDF either;
apart from your backup, the only export that carries it is the
[programs spreadsheet](#export-programs-as-a-spreadsheet-csv), when **Show pay**
is on. A share file is not a backup, and free-text fields can still contain
personal details: check what you wrote before sharing.

On Linux the system has no file share sheet, so this action is labeled **Save
program file…** and saves the file through the system dialog instead.

Custom fields with **Include in sharing** turned off are left out, values
included, exactly as they are for a single dance. If a definition one of the
dances depends on cannot be found, the share stops with an error instead of
sending the file.

The file goes to your system's share sheet, so how it travels is up to you —
AirDrop, email, a messaging app, a USB stick.

The recipient gets your program as a plan, not as your calling history. It
arrives as a **Draft**, with your performed marks and its event date cleared,
just as a [duplicated program](./programs.md#create-and-manage-programs) would. With their
default settings it counts toward their calling history like any other program;
their **Require an event date for calling history** setting keeps it out until
they date it.

On the receiving end, opening the file takes the recipient to Caller's
Compendium's [import review](./imports.md#open-a-shared-program-someone-sent-you)
screen, loaded with the program, its dances, and its venue. Nothing is added
until the recipient confirms. Any of your own figures the file carries are
offered to them afterwards, to add to their Glossary or not — see
[Figures in a shared file](./imports.md#figures-in-a-shared-file). Bringing the same file in twice does not pile up
duplicate *dances* — the importer matches what is already there. A dance it
recognizes as one you already have defaults to **Skip**, and the program still
points at your copy of it. Programs are different: each import adds the program
as a new one. If a caller sends you an updated version of a program you already
have, it arrives beside your copy and never overwrites it, so your own date,
marks and edits stay as they were.

Venues are matched more narrowly. Importing the same program again, or another
program from the same sender that uses the same venue, reuses the venue the first
import added. But a shared file carries no address (see
[What stays private](#what-stays-private)), so the app can't tell that a shared
venue is a hall you already have in your own records, or that venues from two
different callers are the same place. In those cases you get a separate,
name-only venue record. Nothing is lost or overwritten, and you can tidy the
extras in [**Settings ▸ Program ▸ Venues ▸ Manage venues**](./settings.md#venues).

### The same thing, as a plain JSON file

**Export as JSON file** builds exactly the same content as **Share program
and dances** — same program, same dances with their full figures, same
authors, same venue, same privacy rules. You then choose **Save**,
**Copy raw JSON**, **Share**, or **Cancel**. The only difference in the file
itself is the name: `.json` instead of `.ccshare`. A
[JSON file](./glossary.md#json-file) is a plain-text format that almost any
device can open.

On Linux there is no file share sheet to open, so the dialog offers one
**Save…** and no **Share**; it saves the file through the system dialog. On desktop, **Save** opens a native
file-save dialog. On Android and iOS it
opens the platform's document-save flow so you can choose a user-accessible
location. If the platform reports the destination, the confirmation names it.
The native save flow handles an existing filename rather than silently
overwriting an earlier export. Dismissing the choice dialog or the save dialog
produces no file, clipboard change, or share.

That matters on the receiving end. A `.ccshare` file is Caller's Compendium's
own file type: on a Mac, iPhone, or iPad with the app installed, opening one goes
straight to import review, on Android it is offered under **Open with** (the app
checks the file and tells you if it isn't a share file), and on Windows the
installer registers it, so double-clicking one opens import review. On Linux it
opens the same way once the file type is set up, which the downloads don't do
for you (see [Installing on Linux](./installation.md#install-on-linux)). On any
device the recipient can bring it in with **Settings ▸ General ▸ Import…**. A device without the app may not know what to
do with it at all. A `.json` file is a plain document anywhere, so reach for this
one when you are:

- emailing the program to someone who hasn't installed the app yet;
- putting it somewhere that rejects unfamiliar file types; or
- wanting to open and read the file yourself.

Either file imports back into the app the same way, so nothing is lost by
choosing one over the other.

## Export dances as a spreadsheet (CSV)

To get your dances into Excel, Numbers, LibreOffice or Google Sheets, export
them as a [CSV file](./glossary.md#csv-file): a plain table with one row per
dance.

- **Some dances:** in the Collection, select them (see
  [Change many dances at once](./collection.md#change-many-dances-at-once)),
  then choose **More batch actions** ▸ **Export as CSV**. It exports exactly
  the dances you selected, including any the current search hides.
- **Every dance:** **Settings ▸ General ▸ Backup & restore ▸ Export dances as
  a spreadsheet**.

A large collection takes a moment to turn into a spreadsheet; while it does,
**Preparing the spreadsheet…** is shown. Then choose **Save** or **Share**, or
**Cancel** to export nothing. On Linux
there is no file share sheet to open, so the dialog offers one **Save…** and no
**Share**; it saves the file through the system dialog.

Each row holds the dance's title, authors and when it was composed, who
interpreted it and when, type, formation, progression, level, whether it is a
mixed-level dance and a mixer, status, your star **rating** (empty when
unrated), tags, tunes, meter, key, its Barnes reference, tempo and beats per
bar (English dances),
a square's kind, repeat order, new partner and whether it is a singing call
(empty for other types), published sources, hook, calling notes, walkthrough and figures, then one
column for each custom field with **Include in sharing** on, headed by the
field's name (a second field with the same name, or one named like a column
above, is headed `Name (2)`, so importing the file maps every column back to its
own field). Authors, interpreters, tags and tunes are each listed in one cell, separated
by a comma and a space; a comma inside a name is written `\,` and a backslash
`\\`, so importing the file keeps a name with a comma whole. (A tune name with
a semicolon or a line break in it is still split in two on import, and so is an
author whose name holds "and", "with", `&`, `/`, `+` or `;`. A square's kind,
repeat order, new partner and singing call, and the published sources, come
back into the calling notes, under their column names, not into their own
fields. What you set under **More about the set** on an English dance goes back
where it was if the file is in the app's language or English. A few things the
formation's words don't say are not in the file: **No minor sets**, a set size
or a Becket's direction left as not stated, a numbered set with **Danced in**
left as not stated, which comes back as couples, and a Becket in a circle or square, which stays as a
word in its **Formation detail**.) Dates are written
as a year, year-month or year-month-day, as precisely as you know them (for
example `1951`, `1951-03` or `1951-03-14`). The figures are in one cell, one
per line with their phrase labels, worded in your active
[dialect](./dialects.md) exactly as the dance's text export words them. Two
figures called with one count, as an imported line such as
`(8) Partner swing; cast down` calls them, share a line: `A1  partner swing;
cast down (8 beats)`, so importing the file again keeps them sharing that
count. An English dance whose phrases differ in meter has its counts in beats
here, not in each phrase's bars, so they read back the same.

The file is the same wherever you are: the columns are always separated by
commas, and the text is UTF-8, so accented and Japanese text shows correctly.
The column headings are in the app's language. A title or note that starts
like a spreadsheet formula (with `=`, `+`, `-` or `@`) gets an apostrophe in
front, so the spreadsheet shows it as text instead of running it; one that
already starts with an apostrophe before one of those gets one more, so
importing the file gives it back as it was.

A CSV is a file you might send to anyone, so it follows the same privacy rules
as a shared dance, with one exception: **it includes your star ratings**. See
[What stays private](#what-stays-private). It is not a backup, and the app
cannot restore from it, but you can bring it back in as new or matching dances
with [Bring in your own spreadsheet](./imports.md#bring-in-your-own-spreadsheet).

## Export programs as a spreadsheet (CSV)

To keep a list of your gigs in a spreadsheet, open the **Programs** list's
**More actions** menu (⋮) and choose **Export programs as CSV**. It exports the
programs the list is showing, in its order: archived programs are included only
while **Show archived** is on.

Before you save it, the export dialog sums up what the file holds: how many
programs, how many of them are archived, and that each program's notes are
included. While **Show pay** is on, it also says how many programs have pay
recorded; it never shows an amount.
Then choose **Save** or **Share** (on Linux, the one **Save…**), or **Cancel**.

Each row is one program: its title, event date, status, the venue's name,
caller, band, dancer level, **pay** (the amount and its currency), notes, the
number of dances, and the dances in order, one per line, with alternates marked
**Alternate**. Event dates are written as year-month-day (for example
`2026-03-01`), so any spreadsheet reads them as dates, and the pay amount uses
a decimal point. Alternates a program hides are left out, as in its set list.
Like the dances spreadsheet, the file always uses commas and UTF-8 whatever
your region, and a title or note that starts like a formula gets an apostrophe
in front so the spreadsheet shows it as text.

The programs spreadsheet follows the same privacy rules as a shared program,
with one exception: **it includes your pay**, because it is your own record of
your gigs. It leaves out the venue's street address and contact people, the
program's **Perform dialect** and whether you archived it.

To send the spreadsheet to someone who shouldn't see your pay, untick
**Include pay in this file** in the export dialog. That file then has no pay
columns at all. The choice is for that one file: **Show pay** stays on, and the
next export has the box ticked again.

If you have turned off **Show pay** in
[Settings ▸ Program ▸ Programs](./settings.md#programs), the spreadsheet has no
pay columns at all, and the export dialog says that pay is hidden in Settings
and so left out, instead of offering the checkbox. Turn **Show pay** back on to
include it.

## Put programs in your calendar

A calendar file (`.ics`) puts your gigs in the calendar app you already use, so
you don't type them in twice. There are two ways to make one:

- **One program:** open it and choose **Export ▸ Add to calendar (.ics)**. It is
  offered for any saved program with an event date, past or upcoming. In the
  builder it appears once the program is saved, and not while it has unsaved
  changes: the file names the program as it is stored.
- **Several programs:** on the Programs list, choose **More actions** (⋮) ▸
  **Export calendar (.ics)**. A checklist shows your upcoming programs — dated
  today or later, not archived — all ticked. Turn on **Show past programs** to
  add earlier ones to the list, unticked, and tick the ones you want. Choose
  **Export** to write them all into one file. A program with no date is not
  listed.

You then choose **Save** or **Share** (on Linux, the one **Save…**), or **Cancel**, as
for a JSON file. Open the file with your calendar app, or import it there.

Each program becomes one calendar event:

- **Title:** the program's title.
- **When:** the program's date, from its [start time](./programs.md#times) to
  its end time when you've set them, or as an all-day event when it has no
  start time. The times are local to the hall, so your calendar shows them at
  that clock time wherever you are. An end earlier than the start ends the next
  day; with a start and no end, the event has no end time. An end with no
  start makes an all-day event, and its notes give the end time.
- **Where:** the venue's name — a linked venue's name, or the venue you typed.
- **Notes:** the program's status (Draft, Finalized or Performed); the
  beginner lesson and **Arrive by** times, if you've set them; and a linked
  venue's time, if it has one and the program has no start time.

**The venue's street address is yours to include.** If a chosen program is
linked to a venue with an address, the app asks first:

> **Include the venue's address?**

with one tick box, **Include the venue's address**, unticked. Leave it unticked
and the event names the venue only. Tick it and the address follows the name in
the event's location. Dismissing the dialog cancels the export, and nothing is
written. The app does not remember your answer: it asks again next time.
Calendars are often synced to an online account or shared with family or
bandmates, so think about who sees yours.

A calendar file never carries the venue's contact people, your pay, program
notes, the band, the caller, or the set list.

**Exporting again.** A program keeps the same event identity in every calendar
file, from any of your devices, and an edited program is marked as the newer
version. Calendar apps differ in what they do with a file they have imported
before. A program you delete in the app is not removed from a calendar you exported it
to; delete it there yourself.

## Print calling cards

*Experimental.* A [calling card](./glossary.md#calling-card) is one dance on a small card, such as a 3 × 5
index card, to hold while you call. It shows the title, with the formation
beside it and the authors under it, then the figures phrase by phrase (A1, A2,
B1, B2) with their counts, then your calling notes. You choose the card's size,
and you can change what goes on it and where. The design comes from
[Contra Card](https://github.com/Yona-Appletree/contra-card), a tool by caller
Yona Appletree.

The counts are beats, or bars for an English dance, each counted from where its
figure starts. If one of an English dance's figures is not a whole number of
half bars, the whole card stays in beats.

### Turn on calling cards

Calling cards are off by default. To turn them on:

1. Open **Settings ▸ Experimental**.
2. Select **Calling cards** to open the section. It starts closed while calling
   cards are off.
3. Turn on **Print calling cards**.

A dance's **Export** menu then has **Print calling card**, a program's
**Export** menu has **Print calling cards**, and so does the Collection's
selection menu.

The same section holds the settings for every card you print:

- **Card size** — an index card (3 × 5, 4 × 6 or 5 × 8 inches), A6 or A7, or
  **Custom size**, where you type a **Width** and **Height** in **Inches** or
  **Millimeters**. Each side can be from 1 to 14 inches (26 to 355 mm); a size
  outside that isn't kept, and the field says so. The starting size is a
  3 × 5 index card.
- **Several cards to a page** (off by default) — print on ordinary paper
  instead of card stock. See
  [Several cards to a page, or one per page](#several-cards-to-a-page-or-one-per-page).
- **Landscape** (on by default) — print with the long side across the top.
  Turn it off for a card that stands upright.
- **Card layout** — opens the layout editor; see
  [Lay out your cards](#lay-out-your-cards).

### Print one dance's card

Open the dance and choose **Export** ▸ **Print calling card**. Your system's
print dialog opens. A single dance prints as the **Several cards to a page**
setting says, without asking.

### Print cards for a program

Open the program and choose **Export** ▸ **Print calling cards**. The action is
unavailable until the program has a dance in it.

- You get one card per dance, in program order, each alternate after the dance
  it stands in for.
- A layout with the `number` block prints the number the dance has in the set
  list, and **Alternate** on an alternate's card. The
  [ready-made layout](#lay-out-your-cards) **Program night** shows it.
- A dance that appears twice prints once, under its first number.
- A slot that is only a note (a waltz, the break) prints no card.
- A program that hides its alternates prints no cards for them.

### Print cards for dances you pick

To print cards for dances that are not in a program, select them in the
Collection (see
[Change many dances at once](./collection.md#change-many-dances-at-once)),
then open **More batch actions** and choose **Print calling cards**, just above
**Export as CSV**.

You get one card per selected dance, including any your search hides. The
cards are in title order and carry no number. Printing changes nothing, so
selection mode stays open afterwards. If every dance you selected has been
deleted in the meantime, nothing prints and the app says so.

### Several cards to a page, or one per page

When you print a program or a selection, the app first asks how to print:

- **Several cards to a page** — on ordinary paper, with marks to cut along.
- **One card per page** — each page is the card's own size, for card stock.

The choice starts on your **Several cards to a page** setting, and answering
doesn't change that setting. Choose **Print** to go on, or **Cancel** to print
nothing.

**One card per page.** Your system's print dialog opens on the card's own paper
size, and each page it prints is one card. The cards aren't laid out again
if you pick other paper in the dialog, so load your printer with cards of that
size, or save the PDF. On an iPhone or iPad, each card prints in the middle of
the area your printer can print on, turned to match the paper, and shrunk if it
is larger than that area.

**Several cards to a page.** Pick the paper you have in the print dialog. The
cards are laid out on it side by side, as many to a page as fit, with short
marks to cut along:

- Cards are turned a quarter turn on the page when that fits more of them, so
  3 × 5 cards fit four to a Letter page, not three.
- Sizes made to divide a sheet fill it: four A6 or eight A7 cards to an A4 page.
  There the paper's own edges are the outer cuts.
- The marks for the cuts between cards run a little way in from the edge your
  printer can reach, along the line between two cards.
- Cards bigger than the paper print one to a page, shrunk to fit (turned, if
  that prints them larger), and the app tells you so after printing.

### Lay out your cards

To change what goes on a card, open **Settings ▸ Experimental ▸ Calling cards
▸ Card layout**. The **Calling card layout** page has a text box where you
write the layout, and beside it:

- **Preview** — a sample dance laid out on a card of your size, redrawn a
  moment after you stop typing. Under it, the editor says when the text had to
  shrink to fit, and when a card is cut off (see
  [When a card is too full](#when-a-card-is-too-full)).
- **Lines that couldn't be read** — each line with a mistake, by number, and
  what's wrong, such as `Line 2: "titel" isn't a block.` Only the mistake is
  left out, and the rest prints. A block name that isn't one is skipped. An
  option a block can't use is skipped too, and the block keeps its usual
  setting. A quotation mark that is never closed skips its whole line.
- **How to write a layout** — every block and option, with what it does. Tap a
  block's name to add it on a line of its own where your cursor is, or an
  option's name to add it after your cursor. Under **Examples** are four
  ready-made layouts: **Classic** (the default), **Big print**, **Program
  night** and **Teaching card**. **Use this layout** puts one in place of
  yours, with **Undo** if you change your mind.

Changes are saved as you type. **Reset to default** (after asking) puts the
default layout back.

#### How a layout is written

Each line of the layout is one row of the card, from top to bottom. A line
starts with the name of a **block**, the thing it prints, and can add
**options** after it. Put `|` between blocks to place them side by side. Start
a line with `#` for a note to yourself; it isn't printed. The default layout
is:

```text
# Each line is one row of the card, from top to bottom.
# Put | between blocks to place them side by side.
title size=16 bold width=3 | formation size=8 right width=2
authors size=8 | level size=8 right
music size=8
rule color=#b64545 thickness=1.5
figures size=10 highlight
space 4
notes size=8 lines=4
```

That reads: the title, large and bold, with the formation to its right; the
authors, with the level to their right; the tune's meter, key, tempo and
Barnes reference, for a dance that has them; a red line; the figures, with the move in
bold dark red, the dancers in bold and amounts such as ½ or 3 places in
blue-gray; a small gap; then up to four lines of calling notes.

The blocks:

- `title`, `formation` and `level`.
- `authors` — with the year the dance was composed, and who interpreted it and
  when.
- `meta` — formation, level, mixer, status and phrase on one line.
- `music` — the meter (with the beats an English dance is counted in, where
  they differ from it), key and tempo, and the Barnes reference, on one line.
- `figures`, `notes` (calling notes), `walkthrough`, `hook`, `tunes` and
  `sources`.
- `program` and `number` — the program's title, and the dance's number in its
  set list (or **Alternate**), when you print a program.
- `text` — your own words in quotes, like `text "Called by me"`.
- `rule` — a line across the card.
- `space 8` — a gap of 8 points. There are 72 points to an inch.
- `card margin=18` — on a line of its own, sets the space around the card's
  edge.

The options:

- `size=12` — text size in points.
- `bold`, `italic`.
- `left`, `center`, `right` — where the text sits in its space.
- `color=#b64545` — text or line color, as a hex code.
- `lines=3` — at most three lines of a long block.
- `label="Notes: "` — words in front of the text; `label=""` for none.
- `width=2` — in a row, twice the room of a `width=1` block.
- For `figures` only: `beats=off` (the counts, and "not counted" after a figure
  [left out of the count](./authoring.md#figures-that-arent-counted)),
  `notes=off` (the figures' own notes), `phrases=off`, `dividers=off` (the lines
  between phrases) and `highlight`.
- For `rule` only: `thickness=2`.

With `highlight`, the move, the dancers and the amounts are set apart as in the
default layout, in your dialect's words. The move is marked wherever a figure's
line names it; a few moves, such as zig zag, are worded without their name. The
highlight colors take the place of a `color=` on that line. A figure whose line
holds your own words prints plain: one written as free text (your own figures
among them), one whose wording you have changed, and a combination with either
inside it, or with a note on one of its parts. A layout you have written
yourself prints its figures plain until you add `highlight`.

Block and option names are always written in English, whatever language the
app is set to. The help, the preview and the cards themselves follow your
language and your [dialect](./dialects.md).

### When a card is too full

When a card is too full, everything on it shrinks evenly until it fits, down to
half size. A dance that still doesn't fit is cut off at the bottom, and a small
gray triangle at the bottom-right corner of the printed area (inside the
margin) marks it. The preview says so, and after printing the app tells you how
many cards were cut off.

To make a dance fit, add `lines=` to a long block, take a block out, or choose a
bigger card.

### What a card shows

Calling cards are written in your **active dialect**, like every other export.
A block prints only what the dance has, and only the fields turned on under
[Shared dance fields](#choose-which-dance-fields-appear): a field you turned
off there never appears on a card. A row with nothing to print takes no space,
so a dance with no level has no level line.

Cards never include anything listed under
[What stays private](#what-stays-private). A program's venue isn't on them at
all, so printing cards never asks about venue contacts.

## Print the programming matrix

The [programming matrix](./programs.md#check-your-evening-with-the-matrix) has its
own PDF — it is not in the **Export** menu. Open a program's **Matrix** tab and use
**Export or print matrix as PDF**. The button is unavailable while the matrix is
empty.

The matrix PDF is laid out in landscape on the paper you choose in the print
dialog, uses your active dialect for the move column headings, and prints a
legend above the grid. When the grid runs onto more than one page, its heading
row repeats at the top of each page. It is saved under its own name — your
program's title followed by "Programming matrix" — so it never overwrites the
set-list PDF:

| Mark | Meaning |
|---|---|
| `‼` | Shares beats with an adjacent dance (or same phrase as adjacent dance, if you've turned off **Flag exact beat overlap only** in **Settings ▸ Program ▸ Programs**) |
| `★` | Introduced here |
| `▸` | Dance's first figure |
| `✓` | Present |
| `–` | No structured figures: a dance you have only notes for, so its empty cells mean "not transcribed", not "move absent". Shown in every move cell of that dance, and explained in the legend only when the matrix has one |

The matrix covers dances only, so if your program includes notes or breaks the
PDF says how many were left out. Hiding a column on screen is a viewing
convenience and does not narrow the export — every move column prints.

A dance title, program heading, formation or column name too long for its cell
(more than about two fifths of a page tall, or less on small paper) prints as much as fits in the grid, and
in full in a **Shortened in the table** list under it, so no word is left out.
So does one in a column too narrow for its letters, which happens when a matrix
has a great many moves. A very long program title or venue line above the grid continues on
the next page.

The [combined view of a weekend or series](./programs.md#check-a-weekend-or-series)
(*Experimental*) prints the same way from its **Matrix** tab. Its PDF is headed
**Combined matrix**, and a row naming each program's title and date goes above
that program's dances. It prints nothing a program's own matrix PDF doesn't,
apart from those titles and dates.

## What stays private

Exports are a privacy boundary, and the app treats them as one. Some things are
left out of everything you share, with the exceptions noted below, and one
thing asks you first.

### Never included

- **An author's email, location, and deceased mark.** These are marked
  private in the editor and are removed from anything you share — see
  [Write & edit dances](./authoring.md#author-and-source-details-are-shared). The
  author's name, website, and notes do travel.

- **Your pay, Perform dialect, archived state and star ratings.** A program
  file leaves out the program's **Pay**, its **Perform dialect** and whether you
  archived it, and every share file or code leaves out your star rating of a
  dance. They stay on your devices, still move with Device Sync, and are kept
  in a [backup](./backup-portability.md). The spreadsheets are the exceptions:
  the [dances spreadsheet (CSV)](#export-dances-as-a-spreadsheet-csv) includes
  your star ratings, and the
  [programs spreadsheet](#export-programs-as-a-spreadsheet-csv) includes your pay,
  unless you have turned off **Show pay** or untick **Include pay in this
  file** when you export it.

- **Your notes on your own figures.** A shared file or code carries each of
  [your own new figures](./authoring.md#your-own-figures) its dances use, but
  not the notes you keep on it. They stay in your Glossary and in a
  [backup](./backup-portability.md).

- **A venue's street address, except in a calendar file you ask for.** The
  address lines, city, state or province, country, and postcode of a saved
  venue record are left out of everything you share, print, or copy — the
  `.ccshare` file, the JSON file, the PDF, the text set list and the programs
  spreadsheet alike. There is
  no tick box for these. The one exception is a
  [calendar file](#put-programs-in-your-calendar), which asks whether to include
  the venue's address and leaves it out unless you tick it. What
  does travel is the venue's **name**, so a recipient still knows which hall you
  mean; the `.ccshare` and JSON files also carry its website, time, schedule,
  price, sponsor, event name, and notes, and the PDF prints all of those except
  the notes (and the venue's time, when the program has a start or end time of
  its own).

  A shared file from an older version of the app can still hold an address; the
  app leaves it out when you import one.

  Your own copy is untouched — the address is still there in the venue record,
  and a [backup](./backup-portability.md) still contains it. This is only about
  what leaves the device. A program's free-text venue label is different: it is
  shared exactly as you typed it, so leave an address out of it if you don't
  want that sent.

### Included only if you say so

If you export a program as a PDF or a JSON file, or share it with **Share program and dances**,
and that program is linked to a venue that has contact people recorded, the app
stops and asks before any delivery choice:

> **Include venue contact details in this export?**
> These are personal contact details for the venue. They're left out of this
> export unless you choose to include them.

You get a tick box for each contact detail the venue actually has — up to two
contacts, each with a name, phone, and email. **Every box starts unticked.**

- Tick only what you mean to send, then choose **Continue**.
- Choose **Continue** with nothing ticked and the export goes ahead with all
  contact details removed.
- Choose **Cancel**, or dismiss the dialog, and the whole export is called off —
  nothing is written, copied, printed, or shared.

Whatever you leave unticked is genuinely absent from the file, not hidden inside
it. The venue's other details — its name, website, time, schedule, price, sponsor,
event name, and notes — are not personal contact details, so they are not part
of this choice: the `.ccshare` and JSON files carry all of them, and the PDF
prints all of them except the notes. Its street address is left out; see
**Never included** above.

You will not see this dialog when there is nothing to ask about: a program with no
linked venue, or a venue with no contact people recorded, exports straight away.
Text set lists, calendar files and dance exports never show it either, because
none of them carries contact people in the first place.

### Files the app hands to the share sheet

To share a dance or program file, a spreadsheet, a calendar file, a backup, a
diagnostics log or a recovery copy of your data, the app first writes it to its own temporary folder and hands it to the share
sheet from there. It isn't deleted the moment the share sheet closes, because
the app you shared to may not have finished reading it yet. Instead it's
deleted the next time you share one of these files, or the next time the app
starts; on Android that includes the copy the share sheet is given. A file you
**Save** on a phone or tablet is deleted from that folder as soon as it has been
saved.

### A note on diagnostics

The app's diagnostics log is separate from exports. It leaves your device only
when you export it yourself, or when your
[device's own backup](./backup-portability.md#your-devices-own-backup) copies
the app's data, and an exported log has your content removed
unless you choose otherwise. [Settings ▸ Diagnostics](./settings.md#diagnostics)
explains what the log contains and what **Include full detail** changes.

## Exports versus backups

They are different tools for different jobs:

| | Share / export | [Backup](./backup-portability.md) |
|---|---|---|
| **Covers** | One dance or one program; as a spreadsheet, the dances you select or the programs the list shows | Everything: dances, programs, venues, authors, dialects, themes, custom fields, and settings |
| **Meant for** | Handing to another person | Keeping safe, or moving to your own new device |
| **Privacy** | Private contact details stripped or opt-in; your pay, dialect and star ratings left out (the dances spreadsheet keeps the ratings, the programs spreadsheet the pay) | Complete — it is your own data, unredacted |
| **Where** | The **Export** menu on a dance or program; **Export as CSV** for selected dances; **Export programs as CSV** in the Programs list | **Settings ▸ General ▸ Export a backup** |

The **Include in sharing** setting on a custom field applies to share/export
files sent to other people. Your own backup remains complete, including fields
whose sharing setting is turned off.

Because a backup is complete and unredacted, treat a backup file as you would
your own address book — it is for you, not for sharing.

## Where to go next

- **Build the program you are about to share:** [Programs & matrix](./programs.md)
- **Bring someone else's file in:** [Imports & migration](./imports.md)
- **Move everything to a new device:**
  [Backup & portability](./backup-portability.md)
- **Change the words an export uses:** [Dialect](./dialects.md)
- **Record the details that travel with a dance:**
  [Write & edit dances](./authoring.md)

Not sure what a word means? [App terms](./glossary.md) has plain definitions
for every term used across these guides.
