# Programs & matrix

A [program](./glossary.md#program) is your set list for one event: Saturday's
dance, a weekend, a one-off gig. This guide follows a program from start to
finish. You create it, build it from your [dances](./glossary.md#dance), check
the shape of the evening with the [matrix](./glossary.md#matrix), call it,
share it, and keep track of what you called.

New to the app? The [Getting started guide](./getting-started.md) gives you the
lay of the land first. To fill your collection before you build a program, see
[Collection & search](./collection.md).

## Create and manage programs

Open **Programs** to see the programs you have built. Until you make your first
one, the screen shows a short prompt and a **New program** button. After that,
**New program** floats at the bottom of the list.

On a wide screen, the list sits beside a **Program summary** pane. Until you
open a program, that pane explains where its summary will appear.

To start a program, choose **New program**. The builder opens, ready for you to
give the program a title and add dances (see [Build a program](#build-a-program)).
If you have set up program templates, the new program starts from one of them
(see [Start from a template](#start-from-a-template)).

You can also bring a program in from somewhere else. The **Import program**
button (the import icon in the **Programs** toolbar) offers three sources:

- **From title list**: paste a set list you already have. See
  [Build from a list of titles](#build-from-a-list-of-titles).
- **From ContraDB**: pull an event from the online archive. See
  [Import a program from ContraDB](#import-a-program-from-contradb).
- **From calendar**: turn the gigs in your online calendar into draft
  programs. See [Import programs from your calendar](#import-programs-from-your-calendar).

On a narrow screen, the same three choices are in the **More actions** (⋮)
menu, as **Import from title list**, **Import from ContraDB** and **Import from
calendar**.

To add a dance you are looking at to a program, choose **Add to program** on
the dance's page. **Create a new program with this dance** is always the first
choice. Programs you can still plan are listed before those already
**Performed**, and a program that already holds the dance says **In this
program** and asks before adding it again. See
[What you can do with a dance](./collection.md#what-you-can-do-with-a-dance).

### Read the Programs list

Each program in the list shows its title, the types of its dances (such as
*Contra*, *English (ECD)*, or *Contra + English (ECD)* for a program with
both), its event date, venue, dance count, and its status: **Draft**,
**Finalized** or **Performed**. Every dance counts toward the types, alternates
included, but a dance you have deleted does not.

The dance count is the number of dances the evening is planned for. Alternates
and breaks are not counted. A free-text slot such as a waltz is numbered in the
set list, because it stands in for a dance, so it is counted on its own as a
note: a program of six dances and a waltz reads **6 dances · 1 note**. The same
count appears beside **Slots** in the builder, in the summary's set-list
heading, and on the **Add to program** sheet.

Across the top, a strip shows the current week, with a dot on each day that has
a program's event date. To choose which day the week starts on, see
[Settings ▸ General ▸ Formats](./settings.md#formats). The strip, the type
chips and the program count scroll up with the list, so at large text sizes
they don't take the room your programs need.

To find a program:

- **Sort** the list by **Title**, **Recently updated** or **Event date**, and
  use the arrow beside the sort button to flip the direction. To choose how the
  list opens, see [Settings ▸ Defaults](./settings.md#display-defaults).
- **Search** finds programs by title and by their dance types, so `english`
  lists every program with an English dance.
- **Filter by type.** When your programs have more than one mix of types, chips
  above the list filter it. With **Only** (the default), there is a chip for
  each mix, and it shows programs of exactly that mix: **Contra** leaves out a
  program that also has English dances. With **Includes**, there is a chip for
  each type, and it shows every program that has that type. Select the chip
  again to show every program. The program you have open stays in the list
  whatever its types.

While [Device Sync](./device-sync.md) is on and connected, a **Sync now** icon
in the **Programs** toolbar syncs with your other devices, and shows a spinner
while it runs.

### Start from a template

A [program template](./glossary.md#program-template) is the shape of an evening
you call often: a family dance, a regular Saturday contra. You set templates up
in [Settings ▸ Defaults ▸ Program defaults](./settings.md#program-defaults).

- With **one template or none**, **New program** opens the builder straight
  away, using your **Default template** if you have one.
- With **two or more**, **New program** first asks which to start from. Your
  **Default template** is listed first and marked, and **Blank program** starts
  empty.

The new program starts with the template's dances, notes and breaks in order. A
dance you have since deleted is left out. A template's slot rules become
[placeholders](#fill-a-placeholder) for you to fill, and with
[Event rules](#check-your-program-against-your-rules) on, the template's rules
come with it too.

Your Default template also fills the drafts a
[calendar import](#import-programs-from-your-calendar) creates. Templates don't
apply to other imports, duplicates, programs someone shared with you, or
**Create a new program with this dance**.

If you often play the same role, set a **Default caller** or **Default band** in
the same settings group, and new programs fill them in for you. You can always
change them per program.

### Build from a list of titles

Already have your set list written out somewhere, in a text file, an email or a
note on your phone? You can paste it in and turn it into a program in one go.

1. Choose **Import program** ▸ **From title list**.
2. Give the program a title.
3. Paste your dance titles, **one per line**. A live preview shows what each
   line becomes before anything is saved.
4. Choose **Import**.

Here is how the preview reads each line:

- **A line that matches a dance in your [collection](./glossary.md#collection)**
  (ignoring capitalization) becomes a dance slot linked to that dance.
- **A line that matches nothing**, or matches more than one dance so the app
  can't tell which you meant, is kept as a free-text note slot. Nothing is
  dropped, and your order is kept exactly.
- **A line that is only the word for a break**, the one the app prints in a set
  list ("Break", "Pause", "Pauze", "ブレイク", in any capitalization), becomes a
  break, unless a dance in your collection has that title. So a set list you
  shared from the app pastes back with its break. A line with anything else on
  it, such as "Pause (15 Min.)", "ALT: Break" or "Tea break", is read like any
  other line.
- **Blank lines are skipped**, so you can space your list out however you like.

After **Import**, an **Undo** option appears. Undo removes the program and any
dances the app imported online for it. Dances that were already in your
collection stay, and so does an imported dance you have since added to another
program.

**Fill the gaps online.** If some lines didn't match, the preview shows a
**Resolve unmatched online** button. It looks each unmatched title up in
[The Caller's Box](./glossary.md#the-callers-box), then tries
[ContraDB](./glossary.md#contradb) for any title the Box couldn't settle. Where
a source has exactly one dance with that title, the app imports it and links the
slot. When several dances share the title, a review screen lets you pick the one
you meant. As with
[bringing in a list of titles](./imports.md#bring-in-a-list-of-dance-titles), it
only takes a dance whose figures the archive will share.

This needs an internet connection. It shows how far it has got, and you can
**Cancel** at any point; titles it has already linked stay linked. If it can't
reach the archives, it stops after the first failure and says so, rather than
reporting every title as not found. Dances it imports join your collection
straight away so the preview can link them. If you leave without choosing
**Import**, they are removed again. If you go back with a title or a list
pasted in, the app asks before discarding it.

Anything still unmatched stays a note. Open the program afterwards to tidy up:
search your collection to link the right dance, or use the note's **…** menu ▸
**Create a dance from this** (see [Edit a slot](#edit-a-slot)).

### Import a program from ContraDB

You can build a program from an event on [ContraDB](./glossary.md#contradb).
Choose **Import program** ▸ **From ContraDB**. There are two ways to find
the event:

- **Paste URL**: paste a `contradb.com/programs/N` link (or only its number) and
  choose **Fetch program**.
- **Search by name**: type part of the program's name and pick it from the
  results.

Search results mark programs you have probably brought in before, each with an
icon and a label:

- **Imported**: you have imported this exact ContraDB program. Hover or
  long-press to see when.
- **Possibly imported**: one of your programs has the same title, but nothing
  ties it to this ContraDB event.

The same hint appears at the top of the preview. It is only a hint: you can
always import again for a fresh copy.

The app lays out the event's running order as a program. Each dance is matched
to your collection or imported for you, and anything it can't place is kept as
a note, in the event's order. A dance you already have with the same figures
is used as it is, not copied. One whose figures differ from yours is imported
as a variation of yours, linked back to it.

Review the preview, then choose **Import**. Undo works as for a title list: it
removes the program and the dances it imported, and leaves the ones you already
had. Importing needs an internet connection, shows its progress dance by dance,
and can be canceled. If the app can't reach the archives, or you cancel or
leave before it finishes, no program is created and any dances it brought in
are removed again. If you go back with a link, a search or a fetched program on
screen, the app asks before discarding it.

### Import programs from your calendar

If you keep your bookings in an online calendar, the app can read it and turn
each gig into a draft program for you to fill in. It only reads: nothing is
ever written back to your calendar.

1. Find your calendar's **iCal address**, a link ending in `.ics` or starting
   `webcal://`. In Google Calendar it is under the calendar's **Settings and
   sharing ▸ Integrate calendar**: the public address in iCal format, or the
   secret address for a private calendar. The calendar's ordinary link is a web
   page, not a calendar, and the app tells you so.
2. Choose **Import program** ▸ **From calendar**, or **Pull now** in
   [Settings ▸ Program ▸ Calendar](./settings.md#calendar).
3. Paste the address and choose **Fetch events**. The app remembers the address
   on this device.
4. Review the list of events, then choose **Import**.

A message says how many draft programs were added and how many were updated,
with **Undo**. Undo moves the drafts you haven't touched since to
[Recently deleted](./settings.md#recently-deleted), keeps any you have started
filling in, and puts back any program the import updated, unless it has changed
again since. Closing the review without choosing **Import** changes nothing.

The app goes online only when you choose **Fetch events**, or once each time it
starts if you turn on **Import calendar when the app starts** in
[Settings ▸ Program ▸ Calendar](./settings.md#calendar) (off by default). It
never checks in the background or on a timer. **At startup**, in the same
place, chooses whether that run only reports new events or adds them as drafts.

**Which events are offered.**

- Events from today up to 6 months ahead. In
  [Settings ▸ Program ▸ Calendar](./settings.md#calendar) you can choose 3 or 12
  months instead, and offer only events whose title contains a word such as
  "contra". Past and canceled events are never offered.
- **Repeating events** are read only 30 days ahead, so a weekly series never
  floods your list. Each date becomes its own draft, and later imports pick up
  the next dates as they come within 30 days. A series that repeats in a way the
  app can't read is listed under **Repeating events the app can't read** and not
  imported. The app never guesses.
- Events with no identifier can't be recognized next time, so they are skipped,
  and the list says how many.

**What each draft gets.** Each draft gets:

- The event's title (or **Untitled event**) and its date.
- Its [start and end times](#times), when the event has a time of day. An
  all-day event gets none. The **Beginner lesson** and **Arrive by** times are
  never read from an event.
- The first part of its location as the venue: "Glen Echo Park, 7300 MacArthur
  Blvd, …" becomes *Glen Echo Park*. If that matches a saved
  [venue](./glossary.md#venue), the draft is linked to it. A location that starts
  with a numbered street address gives no venue; type the venue in yourself.
- Your **Default template**, **Default caller** and **Default band**, and the
  status **Draft**.

The rest of the location is not kept, and nor are the event's description,
organizer, guests or link: that is where other people's names, emails and
phone numbers live.

**How times are read.** A time your calendar keeps in a time zone is taken as
written, the clock at the hall. A time kept in UTC is turned into your device's
local time, and the list says so. So import while your device is set to your
home time zone. An event that ends after midnight gets an end earlier than its
start, read as the next day. One that lasts a day or more gets only its start.

**No duplicates.** Each imported program remembers which event it came from, so
the next import lists that event as **Already imported** and does not offer it
again. This memory travels with [Device Sync](./device-sync.md), so your other
devices recognize it too once they have synced. If two devices import the same
calendar before either has synced, both create the program; delete one.

- If you deleted the program made from an event, the event is listed under
  **You deleted these programs**, unticked. Tick it to import it again. Once the
  program has left Recently deleted for good, the event counts as new.
- Events you put in your calendar with **Add to calendar (.ics)** from this app
  are listed under **From this app** and not offered, because the program is
  already here.

**When an event changes or is canceled.** The app never changes a program
without asking, and never deletes one because of your calendar.

- **Updated in your calendar**: the event's title, date, location or times
  changed, and you haven't touched the draft since it was imported. The review
  shows old and new values ("Date: 20 Jun → 27 Jun"), ticked, and **Import**
  updates the program.
- **Changed in your calendar**: the same, for a program you have worked on,
  here or on another device. It starts unticked; tick it and **Import** updates
  only what changed in the calendar.
- An offer you leave unticked is not made again unless the event changes again.
- **Canceled or gone from your calendar**: an event marked canceled, or one no
  longer in the calendar. When you choose **Import**, the program is kept as it
  is and labeled **Canceled in your calendar** or **No longer in your
  calendar**, in the Programs list and on its summary. Archive or delete it
  yourself if you no longer need it, or choose **Clear calendar flag** on the
  summary. The label also goes away if the event comes back.

A one-off event that only moved is not gone. If you move a whole repeating
series to another day or time, the programs already imported for the old dates
are labeled **No longer in your calendar**, and the new dates are offered as
new drafts. The app judges "gone" only for programs dated from today up to 30
days ahead, and only when it could read the whole calendar.

**Which calendar.** Each program remembers which calendar it came from, as a
scrambled stamp that only that address matches, never the address itself. An
import looks for changes and cancellations only among programs from the calendar
it is reading. So if your phone and laptop are set to different calendars,
programs from the other calendar are left alone. If you change the address of
the same calendar (for example after resetting a private calendar's secret
address), the programs already imported from it are no longer checked, and any
label they already have stays until you clear it.

### Duplicate, archive and delete programs

Each program's row has a **⋮** menu (on a computer, you can also right-click
the row). The same actions are on the program's summary and in the builder.

- **Duplicate** reuses last month's shape as a starting point. The copy starts
  as a **Draft** with no performed marks, no pay and no event date, so it
  doesn't add a second entry on last month's date to your calling history. It
  keeps the start, end, lesson and arrival [times](#times). Give it the new date
  when you know it.
- **Archive** puts away a program you are done with but want to keep. It leaves
  the list, with an **Undo** option, but is not deleted: it never expires, still
  counts in your [calling history](#track-what-you-have-called), and search
  still finds it, marked **Archived**. It is not offered on the **Add to
  program** sheet. To see archived programs, choose **More actions** (⋮) ▸
  **Show archived** in the **Programs** toolbar; their menu offers
  **Unarchive**. **Hide archived** hides them again, and so does leaving
  Programs. Archiving from the summary or the builder closes the program, and
  the builder saves your unsaved edits first. Archiving syncs and is kept in
  backups, but a program you
  [share](./sharing.md#share-a-program-with-its-dances) arrives unarchived, and
  so does a duplicate of an archived program.
- **Delete** moves the program to **Recently deleted** (in the **More actions**
  menu), with **Undo**. You can restore it from there later, as with
  [dances](./collection.md#restore-a-deleted-dance). You can also swipe a
  row to the left and choose the **Delete** button it reveals.
  Deleting from the builder saves your unsaved edits first, so the program you
  get back is the one you were editing. A program deleted while archived comes
  back from Recently deleted unarchived; **Undo** puts it back exactly as it
  was.

Deleting a program also takes it out of the calling history of every dance in
it, and restoring it puts it back. With **Confirm before delete** on in
[Settings ▸ General ▸ Accessibility](./settings.md#accessibility), the **⋮**
menu's Delete asks first and says how many dances lose the program from their
history. The swipe's **Delete** button does not ask again.

To put your upcoming programs in your calendar app, choose **More actions** (⋮)
▸ **Export calendar (.ics)**; see
[Put programs in your calendar](./sharing.md#put-programs-in-your-calendar).

## Build a program

The builder is where you put the evening together. On a wide screen, such as a
computer or a tablet in landscape, it shows two panes side by side. On a
narrower screen, such as a phone, your program fills the screen and the
collection picker opens as a panel when you choose **Add dance**.

*The Programs builder with ordered program slots beside a searchable collection
picker.*

![The Programs builder showing ordered program slots with a break between the halves, beside a searchable collection picker with filters](images/programs-builder.png)

- **Your program** is the ordered list of [slots](./glossary.md#slot) that
  make up the evening.
- **The collection picker** has the same search tools as
  [Collection & search](./collection.md): **Search in**, the **Filters** panel,
  the **Advanced** figure builder, the **By phrase** panel, and the **Sort** menu
  with its direction arrow at the end of the result count. It opens in your
  [Collection sort order](./settings.md#display-defaults); a sort you choose
  while picking lasts until you close the picker. Rows read as they do in the
  [Collection](./collection.md#browse-and-sort-your-dances), with the details
  you chose under [Collection card fields](./settings.md#collection-card-fields);
  selecting **+N more** on a row shows its folded chips, and selecting **×N**
  explains the count; neither adds the
  dance. The preview and add buttons stay at the end of each row.

To build the evening:

1. Give the program a title. A program needs one before it can be saved.
2. Find a dance in the picker and add it. On a narrow screen, choose **Add
   dance** first to open the picker. New slots go at the end of the program.
3. Choose **Add note** for a free-text slot (a note, a waltz, an announcement),
   or **Insert break** for a break.
4. Fill in the [event details](#event-details).
5. Choose **Save** (see [Save your program](#save-your-program)).

**Put a dance in a particular place.** Choose **Add a dance before** or **Add a
dance after** from a slot's **…** menu. On a narrow screen the picker opens
titled with the slot, such as **Add before Chorus Jig**, and closes once you
choose a dance. On a wide screen the picker shows **Adding before Chorus Jig**
with **Cancel**, and the slot is highlighted. The dance you choose goes there,
and the next dance you add goes at the end again. The new dance is always a
planned dance, never an alternate: **before** puts it ahead of the slot's
alternates, and **after** puts it after the last of them. Screen readers
announce where it went: *Added Rory O'More before Chorus Jig*. To put a note or
break in the middle, add it and then [move it](#reorder-and-remove-slots).

**Add a dance twice.** When you add a dance the program already has, the
builder can ask first, or add it and mark each slot that holds it with *Also in
slot 7*. Choose which under
[Settings ▸ Program ▸ Repeated dances](./settings.md#program).

**Bring in a dance you don't have yet.** Choose the **Online search** icon at
the end of the picker's row of search tools to search The Caller's Box or
ContraDB by title, author or figure, chosen with **Search in**. Selecting a
result imports it and adds it straight away. If the dance is already in your
collection, the app uses your copy. If it matches one of your dances but the
source or figures differ, the app asks how to handle it first; see
[Avoiding duplicates](./imports.md#avoiding-duplicates).

**Look at a dance without adding it.** Choose **View details** on a picker
result or a dance slot. It opens a read-only preview that never changes the
program or the dance. On a wide screen you can also press and hold a result to
show its details in the program pane, or hold a dance slot to show its details
in the picker pane; letting go puts the pane back.

**Mix types of dance.** A program can mix types, such as contra and English.
When it does, each dance names its type at the start of the line under its
title, and each is shown in its own type's [dialect](./dialects.md). The **Type**
section of the picker's **Filters** panel narrows the list to the types you
choose.

### Kinds of slots

A program is made of three kinds of slots:

- **Dance slots**: dances from your [collection](./glossary.md#collection).
- **Free-text slots**: the things between dances, such as a waltz or an
  announcement. A slot that reads **Break** (what **Insert break** adds) divides
  the evening into sections; see the [matrix](#check-your-evening-with-the-matrix).
- **[Alts](./glossary.md#alt-alternate)**: an alternate dance you might call instead of
  the one above it. Choose **Mark as alternate** from a slot's **…** menu, and
  **Make primary** to make it a planned dance again. An alt is indented under
  its planned dance and marked with an icon and text, never color alone. A
  break can't be made an alternate.

### Alternates

An alternate's **…** menu has two ways to make it a planned dance:

- **Make primary** makes it a planned dance of its own, just after its group.
  The dance it was listed under stays, with any other alternates. For example,
  with *1 A · 2 B (alternates C and D) · 3 E*, making C primary gives
  *1 A · 2 B (alternate D) · 3 C · 4 E*.
- **Swap with primary** trades places with the dance it is listed under: C
  becomes the planned dance and B its alternate, giving
  *1 A · 2 C (alternates B and D) · 3 E*.

Unticking **Alternate dance** in **Edit slot** does what **Make primary**
does: C becomes a planned dance of its own just after its group, with the
changes you made in the dialog. An alternate at the very start of the program,
with no planned dance above it, becomes a planned dance where it is. That
alternate, one under a break, and a break saved as an alternate have nothing
to swap with: their menu offers only **Make primary**. Retyping an alternate
as a break makes it a planned slot, as **Make primary** does.

The builder numbers the dances the way the set list does: alternates show
**ALT**, and a break has no number.

Dance rows in the builder and on the summary are tinted by formation family
(contras, triplets, mixers, circles, squares). A formation you have given your
own color shows that color, unless the dance is marked as a mixer. The
formation is always written on the row too. To turn the tints off, see
[Settings ▸ Appearance ▸ Set lists](./settings.md#set-lists); to choose colors,
see [Formation colors](./settings.md#formation-colors).

A dance row on the summary can carry a short, quiet line under its details. It
says **No figures, notes or walkthrough** when the dance has nothing at all to
call from, and **These figures can't be read.** (with a warning icon, in the
error color) when the app cannot read the dance's stored figures. A dance with
only calling notes or only a walkthrough is not flagged, since many callers
teach from prose. The line never blocks anything; the row opens and performs as
usual.

### Fill a placeholder

A program made from a template with a
[slot rule](./settings.md#program-defaults) starts with a placeholder in that
slot. It shows the rule's label, such as "Easy family opener", marked
**Placeholder**, with a **Fill** button. Until you fill it, it counts toward
nothing in your calling history, and the set list and PDF show its label.

**Fill** opens the dance picker titled with the label, with the rule's saved
search already applied, so it lists the dances the rule means. You can still
change the search. The dance you choose fills the slot, which becomes an
ordinary dance slot and keeps its alternate mark, guest caller and lengths. A
placeholder you save unfilled stays one, on all your synced devices.

If the saved search has been deleted, can't be opened, or uses a tag, level,
venue or other thing that has since been deleted, the slot stays a placeholder
and **Fill** shows every dance instead, with a notice naming what is gone. It
never uses the rest of the search alone, because leaving out one part can
change what the whole search means. A placeholder in a program you share, print
or export goes as a plain note with its label.

### Edit a slot

Choose **Edit slot** from a slot's **…** menu to give it a **note**, a **guest
caller**, and optional **walkthrough** and **dance** lengths in minutes. The
lengths help you pace the evening and feed the timing display in
[Perform mode](./perform.md#keep-time-through-the-evening).

The same dialog has a **Replace…** button:

- **On a dance slot**, it swaps in a different dance and keeps the note, guest
  caller, lengths and performed mark. The list leaves out the dance the slot
  shows now.
- **On a note slot** (other than a break), it puts a dance in place of the note,
  keeping the timing details.

A note slot with text in it also offers **Create a dance from this** on its
**…** menu. It opens the dance editor with that text as the title, and saving
links the slot to the new dance. This is handy for a note left behind by an
import that couldn't find a match.

### Reorder and remove slots

To reorder slots, use the **drag handle** or the **Move up** and **Move down**
buttons. Both do the same job, so you never have to drag.

To remove a slot, choose the scissors button on its row (its tooltip reads
**Cut** and the slot's name). The slot is removed at once, the slots after it
move up, and screen readers announce the removal. Removing a slot never deletes
the dance from your collection.

A dance and its alternates move together. Dragging the dance, or using **Move
up** or **Move down** on it, takes its alternates along, and another slot
dragged onto the group moves above or below the whole group rather than landing
between a dance and its alternates.

You can reorder an alternate among the other alternates of its dance. If you drag
one out of its group, or move it up or down past either end of the group, the
builder asks where it goes: **Make primary** makes it a planned dance at
that place, and **Make alternate of** a dance makes it the last alternate
of the dance just above that place. **Cancel** leaves it where it was.

When you cut a dance that has alternates, its first alternate takes its place
as the planned dance, and any other alternates stay with it. Screen readers
announce which alternate took its place.

On a phone, or wherever the program pane is narrow, each row keeps only its
drag handle and its **…** menu, so the title has room. The menu then starts
with **Move up**, **Move down**, **View details** and **Cut**.

### Event details

A program carries the details of its event. All but the event date are under
**More details**, which starts closed:

- **Event date**, **Venue** and **Notes**. Where the date and its **Set date**
  (or **Change**) button don't fit on one line, as at large text sizes, the
  button moves below the date.
- Program-level **Band**, **Caller** and **Dancer level**.
- Four optional times; see [Times](#times).
- **Pay**, an amount and currency. You can type cents after a point or a comma
  (`250.50` or `250,50`). A comma before exactly three digits groups thousands,
  so `1,250` is 1250. It shows on the program's summary but never in the shared
  set list, the PDF, or a program file you share. Apart from your
  [backup](./backup-portability.md), only the [programs
  spreadsheet](./sharing.md#export-programs-as-a-spreadsheet-csv) includes it.
  If you don't track pay, turn off **Show pay** in [Settings ▸ Program ▸
  Programs](./settings.md#programs); pay you already entered is kept.
- A **Status**: **Draft**, **Finalized** or **Performed**. Saving a change to
  **Performed** marks every unmarked planned dance performed, which writes
  [calling history](#track-what-you-have-called). Changing the status back later
  keeps the marks.
- **Hide alternates in set list**, which leaves alternates out of the PDF and
  exported set lists, and out of the summary unless you marked them performed.
  A marked alternate stays on the summary, under its dance, so you can see which
  dance you called; the PDF and exports still leave it out. The builder still
  shows every slot.
- **Perform dialect**, the [dialect](./dialects.md#give-a-program-its-own-dialect)
  [Perform mode](./glossary.md#perform-mode) uses for this program. Leave it on
  **Use app dialect** to follow your active dialect. Each dance uses the dialect
  of that name from its own type, or that type's active dialect if the type has
  none by that name. It affects Perform mode only.

The **venue** can be a free-text label or, when you turn on **Use reusable
venue records** in [Settings ▸ Program ▸ Venues](./settings.md#venues), a saved
[venue](./glossary.md#venue) with its own address, contacts and schedule that
you edit in one place. Switching modes never loses what you typed. When you turn
the setting on or add a venue, the app offers to link earlier programs with a
matching typed venue (**Link earlier programs?**), so calling history counts
them as one hall.

#### Times

A program can record four optional times: **Start time** and **End time** for
the dance, **Beginner lesson** for a lesson before it, and **Arrive by** for
when you need to be at the hall. Choose **Set** beside one to pick a time,
**Change** to pick another, or the clear button to remove it. You can set them
before you know the date.

They are times of day at the hall, with no time zone: a 7:30 PM start stays
7:30 PM wherever your device is. They use the 24-hour clock when your device is
set to it, and otherwise your language's usual form.

- An **End time** earlier than the **Start time** means the dance ends after
  midnight. The editor says **Ends the next day**, and the summary adds
  "(next day)".
- The summary shows the times on one line under the date, such as "Lesson 7:00
  PM · Dance 7:30 PM–10:30 PM · Arrive by 6:30 PM".
- When the program is linked to a saved venue whose **Time** is filled in, the
  editor shows it as a hint ("Venue's usual time: …"). The app never copies it
  into the fields.
- **Duplicate** keeps all four times.
- The shared set list and the PDF show the start and end times beside the date
  and the lesson time below it, but never **Arrive by**, which is your own
  logistics. A program file you share keeps all four, so a guest caller knows
  when to arrive.
- A [calendar file](./sharing.md#put-programs-in-your-calendar) uses the start
  and end times, so the event shows at the right time instead of all day, and
  its notes give the lesson and **Arrive by** times.

### Save your program

Choose **Save** at the end of the top bar. On a phone it shows as a check mark.<!-- keyboard -->
On a computer, **Ctrl-S** (**Cmd-S** on a Mac) does the same.<!-- /keyboard --> **Save** is there
on the **Matrix** tab too: it takes you back to the **Build** tab and saves from
there. If something needs fixing first, such as a missing title, you stay on
**Build** with the cursor in that field, and your dances are all still there.
The switch between tabs never saves by itself, though with auto-save on (below)
a change already waiting to be saved still is. If you leave the builder with
unsaved changes, the app asks **Discard changes?**: **Keep editing** takes you
back, and **Discard** leaves without them.

To have changes saved as you work instead, turn on **Auto-save program
changes** in [Settings ▸ Program ▸ Programs](./settings.md#programs).

### Unsaved drafts

While you build, the app keeps a draft of your changes on this device, so a
program you were building when the app closed isn't lost. The next time you
open that program, the app offers the draft back: **Restore** picks up where
you left off, and **Discard** starts from the last saved version.

Each new program keeps its own draft. If a new program you never saved left one
behind, the next new program you start offers it back by its title (*You have
an unsaved draft of another new program*).

If another of your devices changed the program's [times](#times) or linked
venue after the draft was saved, **Restore** keeps those changes for anything
you hadn't changed in the draft.

Drafts stay on your device: the app never uploads or shares them or puts them
in a backup file, though your
[device's own backup](./backup-portability.md#your-devices-own-backup) can copy
them with the rest of the app's data.

### When a dance in a program is deleted

A deleted dance stays in
[Recently deleted](./collection.md#restore-a-deleted-dance) for a while, and
the program keeps showing it. Its slot shows the title followed by "(deleted
dance)" in the builder, the matrix, the summary and Perform mode, and its
figures stay in the matrix. The set list you print or share shows the plain
title, and **Share program and dances** includes the dance itself.

To use the dance normally again, restore it: choose **Restore from Recently
deleted** in the slot's **…** menu in the builder, choose **Restore** on its row
in the summary, or restore it from Recently deleted. Perform mode has no
Restore, so a stray tap on stage changes nothing.

Once the dance is gone for good, the slot keeps its title as text. With
[Device Sync](./device-sync.md), a slot you added before this device heard that
another device deleted the dance for good shows "Deleted dance" instead, and is
shared as those words.

### Let the app suggest the next dance

When you are looking for the next dance, the app can order the picker's list by
how well each dance would fit at that point in the evening, and tell you why.

**Turn it on.** Suggestions are *Experimental* and off by default. Turn on
**Settings ▸ Experimental ▸ Suggestions ▸ Suggest the next dance**.

**Use it.**

1. In the builder, open the picker the way you usually would: to add at the
   end, with **Add a dance before** or **Add a dance after**, or with
   [**Replace…**](#edit-a-slot).
2. Open the picker's **Sort** menu and choose **Suggested**.
3. Read the short line under each dance, which gives the one or two things that
   moved it most, such as *Never called at the Grange · Same partner swing beats
   as Chorus Jig, after it*. Select the question mark on a row to see every
   reason, each marked as raising or lowering the dance.

Your search and filters still decide which dances are listed; Suggested only
changes their order. It compares each dance with the place it will go:

- **At the end**: after your last dance.
- **Before or after a slot**: between the dances on either side of that place.
- **Replace…**: in that slot's place. The dance you are replacing isn't listed.

The dances on either side count the way the
[matrix](#check-your-evening-with-the-matrix) counts them: a break in between
means they are not next to each other, a note or waltz does not, and every
alternate of a neighboring dance counts, since you might call any of them.

What to expect:

- The picker always opens in your usual order. Suggested lasts until you choose
  another sort, open a saved search or close the picker, and re-orders as you
  search, add dances or change where the dance will go.
- On a large collection, ordering takes a moment. Meanwhile the list shows in
  its plain order with a spinner by the count, and you can add dances as usual.
- Suggestions don't cover English dances. They are listed after the ordered
  dances, in their usual order, and say so.
- A dance already in the program, of any type, goes to the bottom, marked
  *Already in this program*.
- If the dances can't be ordered, the list stays in its usual order and says so.
- Nothing is saved by suggesting.

**Choose what suggestions look for.** **Settings ▸ Experimental ▸ Suggestions ▸
What suggestions look for** has one row for each thing suggestions weigh up.
Each is **Off**, **A little** or **A lot**; there are no numbers to tune.

- **Variety on the matrix** favors dances with moves the program hasn't used
  yet, and keeps away from a move on the same beats as a neighboring dance (or
  in the same phrase, if
  [Flag exact beat overlap only](./settings.md#programs) is off). Default:
  **A lot**.
- **Formation balance** keeps a contra evening near the usual mix: about two
  thirds duple improper and a third Becket, with a dance in any other
  formation once or twice at most. It favors whichever of improper or Becket
  the program is short of, lowers a second dance in a less common formation
  a little and a third or more firmly, and keeps a Becket or less common formation from following one in
  the same formation, and more firmly from making three or more in a row.
  Improper after improper is the usual evening, so it is
  not marked. Squares and English dances are not moved. Default: **A little**.
- **Difficulty curve** fits the difficulty of the evening to a **Shape**:
  **Build up, then ease off** (easy at the start, building to your hardest
  dances about two-thirds of the way through, then easing back), **Even**
  (dances near the program's usual level), or **Off**. It uses each dance's
  **Level**; a dance with none set is not moved by it. Default: **A
  little**, with **Build up, then ease off**.
- **Recent calls at this venue** keeps away from dances called at the program's
  venue **Within** 1, 3 or 6 months, and favors ones not called there for a
  while. A call counts as in the Collection's
  [calling history filter](./collection.md#filter-by-calling-history), with your
  [How to date and sort](./settings.md#how-to-date-and-sort)
  settings, and the program you are building never counts. A program with no
  venue skips this, and says so. Default: **A lot**, within **3 months**.

**Reset to defaults** puts every choice back at once, with **Undo**. It is
grayed out while your choices are already the defaults.

**With your event rules.** If
[Event rules](#check-your-program-against-your-rules) is on too and the program
uses rules, Suggested also checks each dance against them, as if you added it at
that place. A dance that would break a rule is marked with an icon and **Would
break:** and the rule, such as *Would break: At most 1 dance matching
"Petronella" in the whole program*, and is listed after every other dance.
Nothing is hidden: you can still add a marked dance if you mean to break your
own rule. The marks appear once the check is done. English dances are not
checked. There is nothing extra to turn on.

**In Perform mode.** While Suggest the next dance is on, **Use in Perform's Swap
this dance** appears under it (off by default). Turn it on to have Perform's
swap sheet list its dances in the Suggested order; see
[Swap a dance](./perform.md#swap-a-dance).

Your Suggestions settings are in your
[backup](./settings.md#backup--restore), and sync with
[Device Sync](./device-sync.md) once every device connected to your store has a
version of the app that knows them (see
[New kinds of data wait for every device](./device-sync.md#new-kinds-of-data-wait-for-every-device)).
If a newer version of the app saved these choices in a way this version can't
read, the screen shows the defaults with a note and can't be changed until you
update; suggestions use the defaults meanwhile. Turning **Suggest the next
dance** off takes Suggested out of the Sort menu, and an open picker goes back
to its plain order.

## Check your evening with the matrix

The **Matrix** tab turns your program into a grid worked out from the
choreography, so you can see the shape of the evening at a glance: which moves
come up, where they are introduced, and where two dances in a row feel the
same.

*The program matrix with moves as columns, dances as rows, pinned headers, and
markers that explain how figures are introduced and reused.*

![The program matrix showing dances as rows, each marked 1st or 2nd for its half of the evening, and moves as columns, with pinned headers and a legend for introduced-here, dance's-first-figure, present, and adjacent-dance beat-overlap markers](images/program-matrix.png)

Here is how to read it:

- **Dances are rows; moves are columns.** Headers stay pinned as you scroll.
- **Sections.** Breaks divide the grid into numbered sections: dances before
  the first break are **1st**, dances between breaks are **2nd**, **3rd** and
  so on. Calling-history summaries count the 2nd and later sections together as
  the second half.
- **A pinned Formation column** beside each title shows the dance's formation
  (Improper, Becket, triple minor and so on), so you can spot too many
  non-improper formations in a row.
- **Four cell markers**, each an icon with a label, explained in a legend:

  | Marker | Label | Meaning |
  |---|---|---|
  | Star | **Introduced here** | The first dance, top to bottom, whose choreography uses that move |
  | Flag | **Dance's first figure** | The move that dance opens with |
  | Check | **Present** | The move appears in that dance |
  | Alert | **Shares beats with an adjacent dance** (or **Same phrase as adjacent dance**) | See below |

- **The alert marker** replaces the check when a move's beats overlap in two
  dances that run back to back, such as a partner balance and swing on the same
  beats in one dance and the next. Repeats like this can make two dances feel
  samey on the floor. A break separates two dances, so they are never flagged
  across it; a waltz or a note does not. An alternate and its planned dance are
  never compared with each other, but each is checked against the dances on
  either side, even while alternate rows are hidden. To flag any repeat in the
  same named phrase (A1, A2, B1, B2…) even when the beats don't overlap, turn off
  **Flag exact beat overlap only** in
  [Settings ▸ Program ▸ Programs](./settings.md#programs).
- **Dances with no structured figures.** A dance you have only notes for has
  no moves to show, which is not the same as having none of them. Its cells show
  a dash, explained in the legend as **No structured figures**, and screen
  readers say so instead of "not present". A dance with some figures is not
  marked, however few. On a narrow screen these dances are listed under their
  own **No structured figures** heading. The exported matrix PDF marks them
  the same way: a dash in each of the dance's cells, and the same legend
  entry whenever the matrix has such a dance.
- **Large text.** Rows and headers grow with your system text size. A title or
  move name that still doesn't fit ends in an ellipsis; press and hold it to
  read it in full. The legend sits above the matrix and scrolls away with it,
  so at the largest sizes it never leaves the matrix without room: scroll the
  matrix and the legend goes first. From a little over twice the default size,
  the **Build** and **Matrix** tabs show their names without icons, and where a
  name is too wide for its half of the bar the tabs scroll sideways instead of
  fading it.

The matrix shows **presence, not counts**: whether a move is in a dance, not how
many times or in what order. To make the grid meaningful, swings, allemandes and
chains are split out by role (partner, neighbor, larks, robins…), swings by
whether they have a "balance and" or "meltdown" lead-in, and heys by length.
The plain partner swing and neighbor swing columns always show, even when
empty, so an evening without one stands out; other columns appear only when a
dance uses that move. Free-text figures share one **Custom** column. While
**Custom Figures** is on, each of
[your own new figures](./custom-figures.md) that a dance uses gets a column of
its own.

In a program that mixes types of dance, each move's column is named in the
dialect of its type, and each dance's formation details in the dialect of its
own type. A column that several types share is named in its move's own type's
dialect: the contra dialect for a contra move, the English one for an English
move, the square one for a square call. A move that every dance using it
borrows from another type, such as an English figure used only in contra
dances, or a contra figure used only in square dances, is named in its own
type's dialect with the role terms of the dances using it.

### Change what the matrix shows

These controls above the matrix change only your view. They last while you
switch between **Matrix** and **Build** or resize the window, reset when you
close the program, and never change what prints.

- **Show phrase labels** (the shapes button) shows every phrase where that
  move starts, in order (A1, A2, B1…). While the labels show, the button is
  named **Show presence glyphs** and turns them off again. Alert, star and flag
  markers stay visible alongside the phrases, in that priority order; ordinary
  presence needs only the phrase labels, not a check. This works in the grid and
  the compact move-by-move view. Compound columns and the **Custom** column keep
  their markers.
- **Hide a column** with the eye icon in its header. The icon is always there,
  so it works by touch, mouse or keyboard. **Show all columns** brings them all
  back; it is available only while something is hidden. The **Formation**
  column can't be hidden. While a column is hidden, a line above the matrix
  says how many are hidden in this view only, and **Change columns for all
  programs** opens the lasting choice described below.
- **Hide alternate rows** with the alternate-route button. This is separate
  from the program's **Hide alternates in set list** option, which is saved and
  controls set-list output.

**Change columns for good** in **Settings ▸ Program ▸ Programs ▸ Matrix
columns**. Changes there are saved and apply to every program, on screen and in
the PDF: drag a column (or use **Move up** and **Move down**) to a new
position, rename it, or remove one you never use. Removed columns can be
brought back, and two reset controls restore the built-in columns or clear every
change. Deleting a column offers **Undo**. See
[Settings ▸ Program ▸ Programs](./settings.md#programs).

**Take it with you.** **Export or print matrix as PDF** in the **Matrix** tab
builds a landscape PDF with its own legend and opens your print dialog. Where
the screen uses icons, the page uses `★` (introduced here), `▸` (dance's first
figure), `✓` (present) and `‼` (the alert). Hidden columns still print. It is
unavailable while the matrix is empty. See
[Print the programming matrix](./sharing.md#print-the-programming-matrix).

On a narrow phone screen, the matrix uses a compact layout that conveys the
same information, with the same legend at its top that scrolls away with it.
Screen readers read the matrix as a table, row by row and column by column.

### Parameterized columns

The built-in columns split moves in a fixed way. To track a narrower version of
a move, such as only balance and swings, choose **Add parameterized column** in
**Settings ▸ Program ▸ Programs ▸ Matrix columns**. Pick one move and,
optionally, exact values for its details, such as who swings or the lead-in. A
figure matches when its details have those values, counting the move's usual
defaults for anything the dance doesn't spell out.

A matching figure moves into your column instead of also showing in the
built-in one, so every marker refers to your column. The column appears only
when a dance in the program has a matching figure. If two of your parameterized
columns both match, the one with more values set wins; on a tie, the one you
added first. Values must match exactly: there are no ranges or wildcards. If
your columns catch every plain partner (or neighbor) swing in the program, the
empty built-in column is hidden.

### Compound columns

To spot a particular run of figures, such as circle left, then swing, then
circle left, choose **Add compound column** in **Settings ▸ Program ▸ Programs ▸
Matrix columns** and list at least two moves in order, with exact details if
you like. The column is marked for a dance only when those figures come back to
back, in that order, in the dance as written. A run never continues from one
dance into the next.

A compound column adds to the matrix: the figures in the run still show in their
own columns too. It marks presence only and never raises the alert marker.

## Check your program against your rules

[Event rules](./glossary.md#event-rule) are your own rules for a program,
written as sentences, such as *No dance matching "Level above 3" in the whole
program* for a family dance, or *At most 1 dance matching "Becket" in any two
neighboring dances*. The builder checks the program against them as you work
and tells you when one is broken. Warnings never stop you: you can save,
perform, print and export a program that breaks its rules.

**Turn it on.** Event rules are *Experimental* and off by default. Turn on
**Settings ▸ Experimental ▸ Event rules ▸ Check programs against your rules**.

### Write a rule

Each rule says which dances it means with one of your
[saved searches](./collection.md#save-a-search-and-use-it-again), so save a
search in the Collection first, such as "Petronella" or "Becket".

1. Open **Settings ▸ Experimental ▸ Event rules ▸ Manage rules** (also linked
   from [Settings ▸ Program ▸ Programs](./settings.md#programs)), or choose
   **New rule…** in a program's rule list.
2. Fill in the rule:
   - **Which dances**: one of your saved searches.
   - **How many**: **At most** or **At least** a number of dances from 1 to 99,
     or **None**.
   - **Where**: **The whole program**, **Before the first break**, **After the
     first break**, or **Any two neighboring dances**, which checks each pair
     of dances next to each other. A pair holds two dances, so here **How
     many** is **At most** 1 or **At least** 1 or 2.
   - **Nickname (optional)**: a short name of your own, such as *family* or
     *one petronella*, shown in place of the sentence with the sentence under
     it.
3. Choose **Save**.

In **Manage rules**, select a rule to edit it, use the bin to delete it (with
**Undo**), and drag a rule by its handle or use **Move up** and **Move down** to
change the order. If you close the editor with unsaved changes, it asks
**Discard changes?** first. A device can hold up to 500 rules.

### Add rules to a program

1. In the builder, choose **Rules**, beside **Insert break**. It shows how many
   rules the program uses, such as **Rules (2)**.
2. Tick the rules that apply, and untick one to take it off. **New rule…** at
   the top opens the rule editor and adds the new rule to this program.

A rule with a nickname shows it, with its sentence under it. With more than
eight rules, a **Search rules** field sits above the list: type to see the
rules whose nickname or sentence holds every word you typed. Capitals and
accents don't matter. When nothing matches, **New rule…** becomes **New rule
"*what you typed*"…**, which starts a rule with that nickname.

The list follows your **Rule order**, in **Settings ▸ Experimental ▸ Event
rules**: **My order** (the default) is your order in **Manage rules**, and
**Most used** lists first the rules your programs use most (programs in
Recently deleted don't count).

A program can use up to 64 rules. A new program made without a template, a
copy of a program and a program you import start with no rules. A program made
from a [template](#start-from-a-template) that carries rules, including a
calendar import's draft, starts with the template's rules ticked; they are the
program's own from then on. To give a template rules, open it in
[Settings ▸ Defaults ▸ Program defaults](./settings.md#program-defaults) and use
its **Rules** row.

If the program uses rules that aren't on this device yet, the list says how
many, such as **1 rule not on this device**, and **Remove** beside it takes them
off the program.

### Read the warnings

Whenever the program changes, each of its rules is checked again. A broken rule
shows in a **Rules** strip above the program, such as **1 rule not met**. Open
it to read each rule's sentence, how many dances match (or, for neighboring
dances, which pairs break it), and the dances involved. Those dances are marked
**Breaks a rule** with an icon, and a screen reader reads which rules.

How the check counts:

- **Planned dances, not alternates.** An alternate is checked as if you called
  it instead of its planned dance, and is marked **Breaks a rule if called**
  only when that swap would break a rule. Note and break slots never match. A
  dance in Recently deleted still counts, since it is still in the program.
- **Neighboring dances** are next to each other as the
  [matrix](#check-your-evening-with-the-matrix) sees them: a break in between
  means they are not, a note or waltz does not. A
  [placeholder](#fill-a-placeholder) still to be filled stands for a dance, so
  the dances on either side of it are not neighbors, and its own pairs are
  checked once you fill it.
- **Before and after the first break** need a break. In a program without one,
  *At most* is always met and *At least* never is.
- **A rule that can't be checked** is marked **Needs attention** and says why:
  its saved search was deleted or uses a tag or other thing that is gone, or
  the rule was made by a newer version of the app. It is skipped until you fix
  it, never checked with part of its search left out.

The rules a program uses are never in a program you share, print or export.

### Rules in Perform mode

While Event rules is on, **Check Perform's Swap this dance** (on by default, in
**Settings ▸ Experimental ▸ Event rules**) marks each dance in Perform's swap
sheet that would break one of the program's rules, and lists it last. See
[Swap a dance](./perform.md#swap-a-dance).

### Keep, back up and sync your rules

Turning Event rules off hides the **Rules** button, the warnings and markers,
and the templates' **Rules** rows, and new programs get no rules from a
template. Your rules, the rules each program uses and the rules each template
carries are kept for when you turn it on again.

Your rules are in your [backup](./settings.md#backup--restore), with the rules
each program uses, and sync with [Device Sync](./device-sync.md) once every
device connected to your store has a version of the app that knows them (see
[New kinds of data wait for every device](./device-sync.md#new-kinds-of-data-wait-for-every-device)).
Restoring a backup that doesn't hold a rule's saved search removes that search,
so it deletes the rule too, and says how many (see
[What's inside a backup](./backup-portability.md#whats-inside-a-backup)). A rule
made by a newer version of the app can't be edited here, but you can delete it.

## Check a weekend or series

A dance weekend, a festival or a season at one hall is several programs that
the same dancers hear. The combined view checks them together: one matrix
across all of them, and a list of the dances they repeat.

**Turn it on.** This is *Experimental* and off by default. Turn on **Settings ▸
Experimental ▸ Weekends and series ▸ Check several programs together**.

1. On the **Programs** list, choose **More actions** (⋮) ▸ **Select programs**.
   Each program gets a checkbox, and the top bar shows how many are selected.
2. Select the programs. The type chips still filter the list, and **Show
   archived** is in the selection bar's **More actions** (⋮) menu. A selected
   program the list stops showing stays selected, and the count says how many
   are not shown, with **Deselect those not shown**.
3. With two or more selected, choose **Combined view**.

The combined view has two tabs:

- **Matrix**: one [matrix](#check-your-evening-with-the-matrix) over every
  dance of the selected programs. Programs are in date order (two on one day by
  start time, and programs with no date last). Each program's dances are a block
  headed by its title and date; on a phone, each dance names its program
  instead. **Introduced here** marks the first time a move appears across the
  whole set. The adjacent-dance alert works within each program, never between
  the last dance of one program and the first of the next, and dances aren't
  numbered into sections. The view controls and **Export or print matrix as
  PDF** work as on a program's matrix.
- **Repeats**: every dance that is in two or more of the selected programs, with
  each program, its date and the dance's place in it, such as *dance 3* or
  *alternate for dance 3*. A dance that is only an alternate in some programs is
  marked **Only an alternate in some**, and one that is an alternate everywhere
  is marked **Only an alternate**. Only the selected programs count.

A weekend shared by several callers needs nothing extra: repeats count across
every selected program, whoever calls them.

Nothing new is saved. The view is worked out when you open it and follows
changes to the programs while it is open. Leaving it forgets it, and leaving
**Programs**, or turning the setting off, ends the selection. The switch itself
is in your [backup](./settings.md#backup--restore) and syncs with
[Device Sync](./device-sync.md) once every device knows it.

## Call your program

When it is time to call, open the program and choose **Perform this program** on
its summary. [Perform mode](./perform.md) shows one slot at a time in large type,
keeps time for you, and lets you reorder, insert and swap dances without leaving
the stage. The builder is for editing and has no Perform button. While the
program stays open, leaving Perform and choosing **Perform this program** again
returns you to the card you were showing, even after you edit the program in
between (see [Leaving Perform](./perform.md#leaving-perform)).

## Print, export, and email a program

When it is time to hand out or file your set list, open the program's **Export**
menu:

- **Share set list (text)** hands a plain-text set list to your system's share
  sheet, ready for an email or a message.
- **Share program and dances** writes one file holding the program and every
  dance it uses, so another caller gets the dances too. On Linux it is **Save
  program file…**.
- **Copy set list** puts the same text on your clipboard.
- **Export as JSON file** offers **Save**, **Copy raw JSON**, **Share** or
  **Cancel**. The file is the same as **Share program and dances**, named
  `.json` so a device without the app can still open it.
- **Export / print PDF** builds a PDF and opens your system's print dialog.
- **Add to calendar (.ics)**, for a saved program with a date, writes a
  calendar file your calendar app can open. In the builder it appears once the
  program is saved and has no unsaved changes.
- **Print calling cards**, while calling cards are turned on, prints a small
  card for each dance; see
  [Print calling cards](./sharing.md#print-calling-cards).

A set list holds titles, event details, the program's own notes and slot notes, with each dance's author
if you have authors turned on, and its meter, key and tempo (with the beats an
English dance is counted in, where they differ from its meter) if you have
**Meter, key, tempo and Barnes** turned on. When the program mixes types, each line names the
dance's type first in the brackets at its end: "3. Hole in the Wall (English
(ECD); 5 min)".

When you share, copy or print, the app asks **Include figures?**. Choose **Set
list only** for the list, or **Set list and figures** to add a full card for
each dance after it. If none of the dances has anything to put on a card, the
question is skipped. To choose which dance fields appear on the cards, see
[Choose which dance fields appear](./sharing.md#choose-which-dance-fields-appear).

If the program's [venue](./glossary.md#venue) has contact people recorded, the
PDF, JSON and **Share program and dances** exports ask whether to include them,
and leave them out unless you say otherwise. A venue's street address is never
included, except in a calendar file, which asks first.

To put several programs in a spreadsheet at once, use **More actions** (⋮) ▸
**Export programs as CSV** on the **Programs** list; see
[Export programs as a spreadsheet](./sharing.md#export-programs-as-a-spreadsheet-csv).

[Share, print & export](./sharing.md#share-a-program) covers all of this in
detail, including what a shared file contains and what never leaves your device.

## Track what you have called

Every program feeds each dance's [calling history](./glossary.md#calling-history).
Open any dance from your
[collection](./collection.md#read-a-dance-in-detail) and its detail view lists
the programs that count toward its history under your settings, most recent
first. If none counts, it says which is true: the dance is in no program yet,
or it is in programs your settings leave out, such as one where it is only an
alternate you have not marked. **About calling history**, beside the heading,
explains the rules in force.

There are two ways to count a call, and a setting lets you choose:

- **Any program that contains the dance** counts. This is the default.
- **Only slots you marked performed** count. Turn on **Require "mark performed"
  for calling history** in
  [Settings ▸ Program ▸ Calling history: what counts](./settings.md#what-counts).

An [alternate](./glossary.md#alt-alternate) counts only once you mark it performed,
whichever way you choose. Listing a dance as a fallback is not calling it: if
Hull's Victory is the alternate to Chorus Jig and you call Chorus Jig, only
Chorus Jig's count goes up. When you [swap a dance](./perform.md#swap-a-dance) in
Perform mode, the dance you swapped out becomes an unmarked alternate in the
same way.

### Mark dances performed

- **One slot**: on a saved program's summary, select the circle at the end of
  its row (select it again to clear the mark). In the builder, choose **Mark
  performed** from the slot's **…** menu. In
  [Perform mode](./perform.md#adjust-on-the-fly), mark it from **Adjust
  program**. Marking from the summary offers **Undo**.
- **Every unmarked dance**: choose **Mark all performed** in the builder or on
  the summary, with **Undo**. On a narrow screen it is in the **More actions**
  (⋮) menu. It skips alternates: mark the ones you called yourself. If you
  had already marked an alternate, its planned dance is now marked too, and
  both count. The message then says how many positions have both marked, with
  **Review**, which scrolls to the first of them, beside **Undo**. Clear
  whichever mark you didn't call.

**Mark all performed** also sets the program's status to **Performed**, so a
finished gig doesn't stay a Draft. Its **Undo** puts the marks and the status
back together. To keep the status separate, turn off **Mark all performed sets
the status** in
[Settings ▸ Program ▸ Calling history: controls on a program](./settings.md#controls-on-a-program).
Setting
the status to **Performed** yourself also marks every planned dance.

Adding a dance to a program that is already **Performed** doesn't mark the new
slot. By default it still counts as a call; with **Require "mark performed" for
calling history** on, it counts once you mark it.

With **Hide alternates in set list** on, the summary still shows an alternate
you marked performed, since it counts as a call. Alternates you haven't marked
stay hidden.

If you'd rather not see the circles, turn off **Show mark-performed toggles** in
[Settings ▸ Program ▸ Calling history: controls on a program](./settings.md#controls-on-a-program);
rows then
show a check on dances already marked.

### How calls are dated

Calling history dates each call by the program's **event date**, however late
you mark it. Mark Saturday's dances on Monday and the history still says
Saturday. Change the program's date and its dances' history moves with it.

A program with no event date counts too, by default, and is dated by when you
marked the slot performed or, if you didn't, when you last changed the program.
Each history row names its date source: **Event date**, **Marked date**, or
**Program last edited**. A program edit is not a performance date.

Choose **About calling history** beside the history heading for an explanation
of the count and your current inclusion settings. Its **Calling history
settings** button opens the existing controls. To count only marked slots,
turn on **Require "mark performed" for calling history**; this changes what
counts, not the marks themselves. The labels do not rewrite your history.

A duplicated program, or one another caller
[sent you](./sharing.md#share-a-program-with-its-dances), arrives without a
date. To keep undated programs out of calling history until you date them, turn
on **Require an event date for calling history**. The
[How to date and sort](./settings.md#how-to-date-and-sort) settings
choose which slots date the **Called** filter's time windows and the **Last
called** sort; they never change the ×N count. To limit calling history to
programs you called yourself, use **Track calling history for all callers**
under [What counts](./settings.md#what-counts).

A program in **Recently deleted** is in no one's history. To put a program away
without losing its history,
[archive](#duplicate-archive-and-delete-programs) it instead.

## Where to go next

- **Fill your collection first:** [Collection & search](./collection.md)
- **Call your program from the stage:** [Perform mode](./perform.md)
- **Put your programs in your own words:** [Dialect](./dialects.md)
- **Hand a set list to someone else:** [Share, print & export](./sharing.md)
- **Keep your programs safe and in step:**
  [Backup & portability](./backup-portability.md) ·
  [Device Sync](./device-sync.md)
- **Change a default:** [Settings](./settings.md)

Not sure what a word means? [App terms](./glossary.md) has plain definitions
for every term used across these guides.
