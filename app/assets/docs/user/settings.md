# Settings

**Settings** is where you tune Caller's Compendium to the way you work. This
page is a reference: it follows the Settings screen from top to bottom, with one
short entry for each setting. Each entry says what the setting does, what it
starts as, and where to read more. The task guides explain how to use each
feature; this page tells you where its switch is.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold**, like **Settings**, **Appearance** and **Defaults**. The
> first time a dance term appears it links to [App terms](./glossary.md), so
> you can get a plain-language definition without losing your place.

*The Settings screen with the section list beside the controls for the Dialect
section.*
![The Settings screen with the section list on the left and the Dialect section open, showing the dialect presets and wording switches](images/settings-dialect.png)

## Finding Settings

**Settings** is one of the app's main destinations, marked with a gear icon and
labeled **Settings**. On a phone held upright it is a tab in the bottom
navigation; on a wider screen it is in the side navigation rail, or a tab in
the bar across the top if you turned **Horizontal navigation bar** on.<!-- keyboard --> With a
keyboard you can also press **Ctrl-,** (**Cmd-,** on a Mac), or choose
**Settings…** in the **Caller's Compendium** menu on a Mac (see
[Using the keyboard](./accessibility.md#using-the-keyboard)).<!-- /keyboard -->

On a wide screen, the list of sections sits beside the controls of the section
you choose, and Settings opens on **General**. On a narrower screen, or with
very large text, you choose a section and it opens as its own page; go back to
choose another. The sections are always in this order:

1. [General](#general)
2. [Collection](#collection)
3. [Program](#program)
4. [Glossary & custom figures](#glossary--custom-figures)
5. [Appearance](#appearance)
6. [Dialect](#dialect)
7. [Defaults](#defaults)
8. [Device Sync](#device-sync)
9. [Updates](#updates)
10. [Experimental](#experimental)
11. [Diagnostics](#diagnostics)
12. [About](#about)

With [Device Sync](./device-sync.md) on, most settings travel to your other
devices. An entry below says when a setting belongs to this device only.

The search bar above the sections finds a setting by name wherever it lives,
including in a section you haven't opened. Type what the setting is called —
**Reduce motion**, **Backup reminder** — and choose a result to go straight to
it: its section opens, so does any closed group the setting sits in, and the
setting scrolls into view. Only settings your copy shows at that moment are
listed, so a row that appears in some states, such as **Download & install
update** once an update is found, is offered while it is there. The search also
matches a section's name, so **Diagnostics** lists that section's settings, and
a few everyday words the app doesn't show, so **dark mode** finds the theme
gallery. In English, **row**, **dance row**, **dance rows** or **list details**
finds **Collection card fields**, where you choose which
details appear on each dance row. Setting names remain searchable in your app
language; these English aliases are not translated search terms.
Where two settings in a section share a name, as **Authors** does for the
library, the dance row and the shared fields, each result also names the group
it sits in, as in **Collection ▸ Collection card fields**; a screen reader reads
the same words with a comma in place of the arrow. Of the two **Custom Figures**
settings under Glossary & custom figures, the one that opens the figure manager
also shows a line describing what it does.
A longer form of a word works too, so **performance** finds the Perform
settings. The role names you call find the dialect list, where you choose
them: **larks**, **robins**, **leads**, **follows** or **role names**, in your
app language as well as in English, go to
[Dialects](#dialect). **Text size** finds the settings that size text in
Perform and on calling cards, and **spreadsheet**, **CSV** or the name of an
archive or program you're moving from finds **Import dances**.<!-- keyboard -->
On a computer, **Ctrl-F** (**Cmd-F** on a Mac) puts the cursor in the search bar
from Settings or from one of its sections (see
[Using the keyboard](./accessibility.md#using-the-keyboard)). If you choose a
result with the keyboard (**Tab** to it, then **Enter**), the keyboard focus
moves to that setting, so you can change it straight away; choosing it with a
tap or click leaves the focus where it was.<!-- /keyboard -->

## General

Everyday behavior, in six groups: Language, Formats, Accessibility, Recently
deleted, Import, and Backup & restore.

### Language

- **App language** (**System default**) — **System default** or one of the
  bundled languages: English, German, French, Japanese, Danish and Dutch. With
  **System default**, the app uses your device's language if it is one of
  those, and English otherwise. It belongs to this device. Figure and call
  wording follow your [dialect](./dialects.md), not the app language.
- **Correct a translation** — the German, French, Japanese, Danish and Dutch
  translations are machine-generated, so some wording may be wrong. This opens
  a feedback form on GitHub in your browser. If you'd rather not use GitHub,
  choose **Email compendium@contra.dance** below it.

### Formats

- **Date format** (**System default**) — **System default**, **Year-month-day**,
  **Day/month/year**, **Month/day/year** or **Custom…**, with an example of the
  result. It sets how program event dates look in the Programs list and editor,
  in a dance's calling history, in printed and emailed set lists, and in dates
  the app stamps itself (such as when Device Sync last ran). **System default**
  always shows the year, in all-number form, in the order of your device's
  region rather than the app language: a phone in Denmark shows `15.7.2026` in
  any language. A few multilingual regions, such as Belgium, have no single
  order and use your device language's. The time of day after a date uses the 24-hour clock when your
  device does.

  A **Custom…** pattern is built from these tokens:

  | Token | Meaning |
  |---|---|
  | `yyyy` or `yy` | Year |
  | `MM` | Month as digits |
  | `MMM` | Month as a short name |
  | `MMMM` | Month as a full name |
  | `d` or `dd` | Day |

  Separate them with a hyphen, slash, dot, comma or space. If the app doesn't
  recognize a pattern, it says so and uses the system default until you fix it.
- **First day of week** (**System default**) — **System default**, **Sunday**,
  **Monday** or **Saturday**. It sets which day starts the week in the date
  views the app draws itself, such as the this-week strip at the top of the
  Programs list. Date pickers follow the app language.

### Accessibility

- **Reduce motion** (follows your device) — turns off the app's own animations
  and the fade between themes. Until you set it, the app follows your device's
  own reduce-motion setting. It belongs to this device. See
  [Motion, deleting, and other comforts](./accessibility.md#motion-deleting-and-other-comforts).
- **Always show verbose figure text** (off) — shows the full spoken-style
  [figure](./glossary.md#figure) wording on screen in the dance view, not only
  to screen readers. See [Using a screen reader](./accessibility.md#using-a-screen-reader).
- **Show turns as decimals** (off) — shows turn and rotation amounts as
  decimals (0.75) instead of fractions (¾) on screen. Screen-reader wording,
  PDFs, shared text and set-list cards always use fractions.
- **Confirm before delete** (off) — asks before a delete you can undo: a dance
  or program from its **⋮** menu, its own screen or Collection's selection
  mode, and a venue, custom field, tag, author, source, shorthand, dialect,
  custom theme, walkthrough snippet, learned figure, matrix column, program template, saved
  search or event rule. Difficulty levels delete immediately with **Undo**,
  even with this setting on; a level used by a live dance cannot be deleted.
  Swiping a row reveals **Delete**; tapping it deletes without another prompt.
  A delete that can't be undone always asks, whatever this says, and so does
  deleting a learned figure that changes how other lines are read. When you
  delete a program, the question also says how many dances lose
  it from their calling history. See
  [Motion, deleting, and other comforts](./accessibility.md#motion-deleting-and-other-comforts).
- **Undo prompt** (**10 seconds**) — how long the **Undo** message stays on
  screen after you delete or change something: **2**, **5**, **10** or **15
  seconds**, or **Until I close it**. It also stays while you point at it<!-- keyboard --> or
  move to it with the keyboard<!-- /keyboard -->, and with a screen reader running it stays until
  you act on it.<!-- keyboard --> While it shows, **Ctrl-Z** (**Cmd-Z** on a Mac) presses its
  **Undo**.<!-- /keyboard --> A change nothing else can reverse (deleting a venue or tag, or
  renaming or merging a tag, author or source, for example) keeps its **Undo**
  when a new message replaces its own: the new message says "Undo also reverses
  1 earlier change." See
  [Motion, deleting, and other comforts](./accessibility.md#motion-deleting-and-other-comforts).

### Recently deleted

- **Keep recently deleted items for** (**30 days**) — **30 days**, **90 days**
  or **Never**. Deleted dances and programs wait in **Recently deleted** this
  long, then are removed for good the next time the app starts. With Device
  Sync on, the setting applies on all your devices: when a shared item's time
  is up, its content is erased everywhere and only a small deletion record is
  kept (with a dance's title, while a program or another dance still includes
  it). **Permanently delete** on one item in Recently deleted removes just
  that item. The line above the list in Recently deleted shows the time you
  chose, and its **Change how long** button brings you here. See
  [Restore a deleted dance](./collection.md#restore-a-deleted-dance).

### Import

- **Import dances** — **Import…** brings in dances from The Caller's Box or
  ContraDB, a spreadsheet or text file, a Caller's Compendium file, or a Caller's
  Companion or Dance Organiser library; you review every dance before anything
  is added. See
  [Imports & migration](./imports.md).
- **Published collections** — browse and import signed dance collections from
  the trusted catalog. See
  [Import a published collection](./imports.md#import-a-published-collection).
- **Re-check unrecognized figures** — **Re-check…** reads again the imported
  dances whose figures were kept as plain text because the app couldn't
  recognize them, and offers to make headings of the lines that read as one. You
  preview and confirm first. See
  [Fix figures an import could not read](./authoring.md#fix-figures-an-import-could-not-read).

### Backup & restore

- **Export a backup** — **Export** saves your whole library to one file.
- **Restore from a backup** — **Restore** replaces everything in the app with a
  backup's contents. It asks first, and it can't be undone.
- **Backup reminder** (**Off**) — **Off**, **Weekly** or **Monthly**. The row
  shows the date of your last backup, and a hint appears when one is overdue.
- **Export dances as a spreadsheet** — every dance in your collection as a CSV
  file for Excel, Numbers or Google Sheets. It is not a backup: the app can't
  restore from it. See
  [Export dances as a spreadsheet](./sharing.md#export-dances-as-a-spreadsheet-csv).

See [Backup & portability](./backup-portability.md) for the whole workflow.

## Collection

Settings for your dances, your saved searches, and the fields and filters
the Collection shows.

### Dances

- **Ignore leading articles when sorting** (on) — sorts titles by their first
  meaningful word, so "The Nice Combination" files under **N**. It applies to
  the Collection, the program dance picker, the Programs list and
  [Quick search](./collection.md#jump-straight-to-a-dance-or-program) results.
- **Capitalize figures** (off) — starts each figure with a capital letter in
  the dance view, [Perform mode](./perform.md) and the figure editor. Off,
  figures show as written (built-in figures start in lower case). Exports,
  search, sync comparisons and screen-reader wording are unchanged.
- **Show numbered headings one way** (off) — a heading that only numbers a part
  of a dance, such as "Second Figure", "Fig. 2" or "II", reads "Part 2" on the
  dance's page, in [Perform mode](./perform.md) and in print. A heading that
  says more ("Part 2: slower", "Chorus") keeps its words, and so do all of a
  dance's headings when the numbers don't run 1, 2, 3 through it, or when it has
  parts with letters ("Part A"). The numbers may start at 2 when there are
  figures above the first numbered heading. Only English headings are read. The
  dance itself keeps the words you wrote, and so do the editor, text and file
  exports, and sync comparisons.
- **Tags** — opens the Tags manager: rename, merge, color and delete your
  tags. **Show dances** in a tag's menu closes Settings and adds that tag to
  your collection's filter. See
  [Group by category](./collection.md#group-by-category-a-dances-vibe).
- **Authors** and **Sources** — open the Authors and Sources managers. Each
  works like the Tags manager, with search, a **Not used** filter, sorting by
  name or by number of dances, and a **⋮** menu on each row. A row shows how
  many dances use it (a dance in Recently deleted doesn't count); a source's
  row also shows its author and year.
  - **Rename** changes the name everywhere it is credited. Renaming an author
    to a name another author has offers to merge the two instead.
  - **Merge into…** combines two entries into the one you pick. Details the
    kept entry leaves empty are filled from the other; where both hold
    different values, the kept entry's value stays, and the app lists what it
    will drop and asks first. An author marked deceased on either copy stays
    marked. For a source, a dance that cited both keeps one citation, with the
    page and number of the source you merged into; an empty one is filled
    from the other citation.
  - **Edit details…** opens the same details you edit from the dance editor.
  - **Delete** appears only for an entry no dance uses. An entry still in use
    can only be merged, so no dance loses its author or source.

  Rename, merge and delete happen at once and offer **Undo**; once the message
  has gone, the change stays. An author's email, location and deceased marker
  stay on the device you typed them on and are never synced, so merging two
  authors can't recover the ones another device holds for the author you
  merged away.

### Figure counts

Search Settings for **Figure counts** to go to the first count control, or
search for **Contra**, **Square** or **English (ECD)** and choose the
**Collection** result to go to that form's control. Search uses the heading and
form names shown in your app language.

How each figure's count is written before its words in the dance view, the
figure editor and [Perform mode](./perform.md), one choice for each dance form:

- **Contra** — **Beats: 8 beats** (the default), **Number: 8** or **In
  brackets: (8)**.
- **Square** — **In brackets: (8)** (the default), **Beats: 8 beats** or
  **Number: 8**.
- **English (ECD)** — **Bars: 4 bars** (the default), **Beats: 8 beats** or
  **Bar numbers: 5–8**. Bar numbers count from 1 at the start of the phrase the
  figure starts in, and keep counting past its end: a 4-bar figure from bar 7
  of an 8-bar phrase reads **7–10**. A figure that doesn't start on a bar line
  or isn't a whole number of bars shows its count instead, in bars where it
  can (**½ bar**) and otherwise in beats (**3 beats**).

Screen readers still say the count in words ("8 beats", "bars 5 to 8"), and
exports, printouts and the figure editor's messages are unchanged.

### Saved searches

Every search you saved from the Collection is listed here by name. See
[Save a search and use it again](./collection.md#save-a-search-and-use-it-again).

- **Rename** (the pencil) changes its name. To change what it searches for,
  load it in the Collection, change the search, and choose **Update** in the ⋮
  menu.
- **Delete** (the bin) deletes it and offers **Undo**. A saved search that a
  template's [slot rule](#program-defaults) or one of your
  [event rules](#event-rules) uses can't be deleted: the message names what uses
  it, so you can change or remove that first (a rule you deleted doesn't
  count). For rules it offers **Manage rules**, even while **Check programs
  against your rules** is off, and then also says to turn that switch back on
  under Settings ▸ Experimental ▸ Event rules.
- A saved search this version of the app can't read (saved by a newer version,
  or damaged) is listed last under **Needs attention** and never used. Select it
  to read why, or to delete it.

### Collection card fields

Which details show on each dance row in the Collection and the program dance
picker: **Authors**, **Times called**, **Formation**, **Status**, **Level**,
**Rating**, **Tags** and **Custom fields**. All are on. **Status** shows on the
title line; **Authors**, **Formation**, **Level** (which includes *Mixed level*
and *Mixer*) and **Rating** on the details line; **Times called**, **Tags** and
**Custom fields** as chips on the line below, which folds what doesn't fit into
**+N more**. See [Browse and sort your dances](./collection.md#browse-and-sort-your-dances).

Above the switches, an example row shows what they change. It is labelled
**Example only · not in your collection**: a made-up dance, *Sample reel*,
with a value for every detail, drawn as the Collection draws a row. Turning a
switch off or on changes it straight away, as it changes your own rows. It is
never saved, and you can't open, select or filter it. A formation color you
chose for **Improper** shows on it, as on your dances. The **Can't be read**
warning on a dance whose figures or tunes can't be read isn't one of these
details: it always shows, as the note under the example says.

To come here from the Collection, choose **Row display…** from its **More
actions** (**⋮**) menu. Settings opens at this group. Going back returns you
to the Collection with your search and the dance you had selected as they
were: on a phone, press **Back** twice, once to the list of Settings sections
and once to the Collection.

### Shared dance fields

Which details appear when you share, copy or export a program or dance:
**Authors**, **Formation**, **Level**, **Mixer**, **Status**, **Phrase**,
**Calling notes**, **Walkthrough**, **Tunes**, **Hook**, **Sources** and
**Meter, key, tempo and Barnes**, which also gives the beats an English dance
is **Counted in** where they differ from its meter. All are on except
**Tunes**, **Hook** and **Sources**. See
[Choose which dance fields appear](./sharing.md#choose-which-dance-fields-appear).

### Collection filters

Which filters appear in the **Filters** panel of the Collection and of the
program dance picker, including one for each searchable custom field. All are
shown. Hiding a filter removes it from the panel only: Advanced search can
still use it, and nothing is deleted. Hiding a filter that is narrowing the
list clears its selection; a hidden filter that narrows the list because you
opened a tag from a dance's detail page shows until you clear it. A custom
field's own **Searchable** setting is
different; see [Make your own fields](./collection.md#make-your-own-fields).

## Program

Settings that shape how you build, share, perform and track your
[programs](./glossary.md#program), and how the app reads your calendar.

### Venues

- **Use reusable venue records** (off) — makes a program's
  [venue](./glossary.md#venue) a saved record, with address, contacts and
  schedule, that many programs can share. Off, the venue is a free-text field.
  Switching keeps both your typed text and any linked record. When you turn it
  on, or add a venue record, the app offers to **link earlier programs** whose
  typed venue matches the record's name (ignoring capitals and extra spaces),
  so calling history counts them as one hall instead of two. Linking keeps the
  typed text, and a program in Recently deleted is not linked. **Not now**
  skips it until next time. A program linked to a saved venue
  always shows and exports that venue's details. See
  [Event details](./programs.md#event-details) and
  [What stays private](./sharing.md#what-stays-private).
- **Manage venues** — browse, edit and delete your venue records. A venue can't
  be deleted while a program is linked to it (a program in Recently deleted
  doesn't count, and restoring it brings the venue back). A deleted venue doesn't go to Recently deleted: once its
  **Undo** has gone, it can't be restored.

### Programs

- **Flag exact beat overlap only** (on) — how the
  [programming matrix](./programs.md#check-your-evening-with-the-matrix)
  decides a move repeated in two back-to-back dances needs a second look. On,
  only a move whose beats overlap is flagged. Off, any move in the same named
  phrase (A1, A2, B1, B2…) is flagged. The matrix legend and the printed legend
  always match.
- **Auto-save program changes** (off) — saves valid changes as you work, so
  leaving the program editor doesn't ask whether to discard them. A change
  that can't be saved yet — a blank title, or a pay amount the app can't
  read — is held: a line at the top of the editor says **Auto-save is
  paused** and why, the field shows what to fix, and leaving still asks.
- **Repeated dances** — what the program builder does when you add a dance the
  program already has. **Ask first** asks before adding it again. **Mark in the
  list** adds it and shows *Also in slot 7* on each slot that holds a repeated
  dance. **Just add it** does neither. A new installation starts on **Ask
  first**; one that had the app before this setting starts on **Just add it**,
  which is what it did before.
- **Show pay** (on) — shows the [Pay](./programs.md#event-details) field in the
  program editor and the pay line on the program's summary. Off, both are
  hidden, and so is pay in the
  [programs spreadsheet](./sharing.md#export-programs-as-a-spreadsheet-csv).
  On, the spreadsheet's export dialog still lets you leave pay out of one
  file without changing this switch.
  Hiding never clears pay you entered: saving a program while pay is hidden
  keeps its amount and currency, and they show again when you turn this on. An
  amount that isn't a valid number stays visible so you can fix it. A sync
  conflict still compares pay. This switch does not control pay in a shared
  program file: `.ccshare` and JSON share files always omit the program's pay.
  Your own [backup](./backup-portability.md) keeps stored pay.
- **Matrix columns** — opens an editor for the matrix's columns. Changes apply
  to every program, on screen and in the printed PDF (the eye icon in a
  matrix's header hides a column for that session only; while one is hidden,
  **Change columns for all programs** above the matrix opens this editor too).
  In the editor you can:
  - reorder columns by dragging the handle, or with **Move up** and **Move
    down**;
  - rename a column (leave it empty to use the built-in name);
  - remove a column, or restore one you removed: removed columns stay listed,
    struck through;
  - arrange your own figures as columns before any program uses them, while
    [Custom Figures](#glossary--custom-figures) is on (a new one is listed
    after the built-in moves and before **Custom**, and columns you placed
    keep their place while Custom Figures is off);
  - choose **Restore removed columns** to bring back every removed column and
    the built-in order, keeping your renames and custom columns, or **Restore
    all defaults** (it asks first) to clear every change.

  See [Parameterized columns](./programs.md#parameterized-columns) and
  [Compound columns](./programs.md#compound-columns).
- **Manage rules** — shown only while [Event rules](#event-rules) is on. It opens
  the same rule manager as Settings ▸ Experimental ▸ Event rules.

### Sharing

Three switches choose what a set list you share or copy as text includes. All
three are on. They don't change a program shared as a `.ccshare` or JSON file.
Those files omit pay and the program's **Perform dialect**, regardless of
**Show pay**. The [programs spreadsheet](./sharing.md#export-programs-as-a-spreadsheet-csv)
can include pay when **Show pay** is on; your own
[backup](./backup-portability.md) keeps stored pay and the Perform dialect.
See [Share a program with its dances](./sharing.md#share-a-program-with-its-dances)
for what a share file carries.

- **Include program title when sharing a set list** (on) — the title, which is
  also the share's subject line.
- **Include caller and band when sharing a set list** (on) — the **Band** and
  **Caller** lines.
- **Include date, times and venue when sharing a set list** (on) — the date,
  start and end times, venue and beginner lesson time. **Arrive by** never
  appears in the set list, but a program file you share carries it.

### Perform mode

- **Auto-size Perform cards** (on) — scales each card to fit the screen in
  [Perform mode](./glossary.md#perform-mode), never below your usual text size.
  Off, you size the text yourself with **A−** and **A+**. It belongs to this
  device. See [Set the stage](./perform.md#set-the-stage).
- **Show timer when performing one dance** (on) — shows an elapsed timer, which
  you can pause, while you perform a single dance.
- **Show caller notes when performing a program** (on) — shows each slot's
  caller note above the dance title.
- **Confirm before leaving Perform mode** (on) — the close button and Back ask
  **Exit Perform?** first. Off, you leave in one tap; a program keeps your place
  either way. See [Leaving Perform](./perform.md#leaving-perform).
- **Swap a dance** — which **Keep** choices start on when you
  [swap a dance](./perform.md#swap-a-dance), named and ordered as the swap
  sheet shows them: **Same type** (offered only in a program that mixes
  types), **Same level or easier**, **Same formation** and **No repeats** (not
  already in tonight's program). All four start on; figures to keep
  always start off. It syncs once every device in the store has a version of
  the app that knows it. If a newer version of the app saved these choices,
  this version uses all four and can't change them until you update (your
  saved choices are kept). If the choices can't be read at all, it says so and
  changes nothing.

### Calling history

The calling history settings are in three groups. **Calling history: what
counts** decides which [slots](./glossary.md#slot) count as called; the
settings under **Calling history: how to date and sort** only date, order and
summarize what already counts, and can't bring back a slot the first group
leaves out; **Calling history: controls on a program** changes what you can do
on a program's own view. See
[Track what you have called](./programs.md#track-what-you-have-called).

From a dance's detail view, or by selecting the **×N** chip on a dance's row,
**About calling history** explains its count and
date evidence; **Calling history settings** in that explanation opens these
controls. **Require "mark performed" for calling history** limits inclusion
to marked slots without adding or removing marks. Date-source and mark-state
labels do not change the count, filters or saved history.

#### What counts

- **Require "mark performed" for calling history** (off) — counts only the
  slots you marked performed, rather than every program the dance is in. An
  [alternate](./glossary.md#alt-alternate) counts only once marked either way.
- **Require an event date for calling history** (off) — a program with no event
  date counts nowhere calling history is read until you give it a date.
  Duplicated programs and programs someone sends you arrive without one. It
  applies on top of the other calling-history settings: all must pass.
- **Track calling history for all callers** (off) — while this is off and you
  have a [Default caller](#program-defaults), calling history and the ×N call
  count only programs led by that caller, plus programs with no caller (treated
  as yours). Matching ignores spaces at either end and letter case, and applies
  on top of **Require "mark performed" for calling history**. Turn it on, or
  leave the default caller empty, to count every program. The Collection's
  counts and **Last called** sort follow a change of default caller at once.

#### How to date and sort

These settings never change what counts as called, so they never change
the ×N count or whether the **Called** filter matches a dance. They only change
how calls are dated, ordered and summarized.

- **Recency only counts dated programs** (on) — the **Called** filter's
  **Within** windows skip a program with no event date; its dances still count
  as called. Off, an undated program is dated by when you marked the slot
  performed, or else by when the program was last changed.
- **Recency only counts slots marked performed** (follows *Require "mark
  performed"*) — the **Within** windows skip a slot you have not marked
  performed. Until you set it, it matches **Require "mark performed" for
  calling history**; once you set it, your choice stays.
- **History order and Last called ignore undated programs** (off) — in a
  dance's history and the **Last called** sort, a program with no event date
  gives no date: it is listed after the dated ones, and a dance called only in
  undated programs sorts with the dances you have never called. Off, such a
  program is dated by when its slot was marked performed, or else by its last
  change.
- **History order and Last called ignore slots not marked performed** (off) —
  the same, for a slot you have not marked performed.
- **Repeated venues in calling history** (**3 venues**) — how many of the venues
  where a dance was called more than once its history shows, up to 10, or
  **Don't show**.

#### Controls on a program

- **Show mark-performed toggles** (on) — adds a circle to each dance row on a
  saved program's summary, so you can mark it performed without opening the
  editor. Off, rows only show a check on dances already marked.
- **Mark all performed sets the status** (on) — **Mark all performed** also
  sets the program's status to **Performed**, and its **Undo** puts both back.
  Off, it only marks the dances.

### Calendar

Settings for [importing gigs from your online calendar](./programs.md#import-programs-from-your-calendar)
as draft programs.

- **Calendar address** (**Not set**) — your calendar's iCal address
  (`https://…` or `webcal://…`), one per device. The row shows only whether an
  address is set, because a private calendar's address holds a secret. It is never
  synced, never put in a backup file (enter it again after a restore), and kept
  out of [diagnostics](#diagnostics). Your device's own backup can still copy
  it; see
  [Your device's own backup](./backup-portability.md#your-devices-own-backup).
- **Which events** (**6 months**) — how far ahead to look: **3 months**, **6
  months** or **12 months**. Repeating events are read only 30 days ahead.
- **Only events whose title contains** (**Every event**) — offers only events
  whose title contains this text, ignoring capitals. This dialog and the
  address dialog stay open once you change their text, so use **Cancel** to
  close one on purpose.
- **Import calendar when the app starts** (off) — reads your calendar once each
  time the app starts, and never at any other time. With
  [Device Sync](./device-sync.md) on, it first waits up to 30 seconds for the sync
  the app runs when it starts, so events another device has already imported
  and synced aren't added again. A device that hasn't synced yet, or can't sync
  at startup (offline, or on mobile data with **Sync only on Wi-Fi**), can
  still add a draft for the same event.
- **At startup** (**Report new events**) — shown while the switch above is on.
  - **Report new events** adds nothing. A message says how many new events
    there are, with **Review** to open the import review.
  - **Add them as drafts** adds a draft program for each new event and says
    so, with **Undo** and **Show**. **Undo** moves the drafts you haven't
    touched to Recently deleted, and the next start skips their events until
    those programs leave Recently deleted for good. A draft you have started
    filling in is kept.

  Either way, a changed or canceled event is only counted ("1 change needs
  you") for you to review, and no program you have is changed. The message
  waits while another message is showing, and while you are in
  [Perform mode](./perform.md). If the app closes while you are still
  performing, the message isn't shown, but **Add them as drafts** has added the
  drafts all the same.
- After a run, a line here says what it did ("Checked at startup 11/22/2026:
  2 new events", or that it couldn't reach the calendar). If the app can't reach the
  calendar at startup it says nothing at the time; after 3 failures in a row a
  notice appears here, with a hint to check the address or your connection. A
  successful run, or changing the address, clears it. A run that reached the
  calendar but couldn't read it, such as a Wi-Fi sign-in page, says so on that
  line, and neither counts toward the notice nor clears it.
- **Pull now** — opens the calendar import.

**Which events** and the title filter travel to your other devices. The startup
switch and **At startup** stay on this device, but a backup keeps them.

## Glossary & custom figures

Marked with the same book icon as the Glossary in the navigation.

- **Show glossary** (off) — adds **Glossary**, a reference of the built-in
  figures, to the navigation between Programs and Settings.
- **Custom Figures** (off) — lets you add and edit your own figures and offers
  them in the dance editor. It doesn't need the Glossary. Turning it off hides
  your figures; it doesn't delete them.
- **Custom Figures** (the row below the switch, grayed out while it is off) — opens
  your figures to add, edit and delete.

See [Glossary & Custom Figures](./custom-figures.md).

## Appearance

How the app looks.

### Theme

The **Theme** row shows the theme you're using (**System** to start); select it
to open the **Theme** screen. Built-in themes are grouped under **System**
(follows your device), **Default** (Light, Dark, Soft dark, High contrast),
**Light** and **Dark**, with your own themes under **Custom themes**. On a phone
the built-in themes sit in two columns (one at larger text sizes) and your own
in one. Selecting a theme
applies it at once. See
[Themes, contrast, and the dark stage](./accessibility.md#themes-contrast-and-the-dark-stage)
for which themes help most on stage.

**Search themes…** finds a theme by its name, or by a color or character word
such as *purple*, *warm*, *pastel* or *retro*. Every word has to match, and
accents are optional: *frappe* finds *Catppuccin Frappé*. On a computer the box
is ready to type in when the screen opens.

### Custom themes

- **+ Custom theme** (the floating button on the Theme screen) opens an editor
  that starts from your current theme. Saving makes the new theme yours and
  scrolls to its card.
- A custom theme's card can be selected, edited, duplicated or deleted.
  Deleting offers **Undo**, which also makes it your theme again if it was.
  Custom themes sync to your other devices, and
  deleting one deletes it there too.

### Navigation

On a computer (Linux, macOS or Windows) only:

- **Horizontal navigation bar** (off) — put the main sections in a bar across
  the top of the window instead of down the left. It applies to windows wide
  enough for the side rail; a narrow window keeps its bottom bar.
- **Navigation bar size** (**Full size**) — how large that bar draws its tabs:
  **Full size** matches the side rail, with each icon above its label;
  **Medium** puts the same icon beside its label; **Compact** uses a smaller
  icon and label, for the densest bar. You can choose it once the bar is on.

Both sync to your other devices with [Device Sync](./device-sync.md), so every
computer you use has the same choice. A phone or tablet keeps its own
navigation.

### Dance pages

- **Dance details beside the figures** (off) — on a wide window, a dance's
  page shows its header, tags and figures in one column, and its calling
  notes, walkthrough, tunes, Barnes books, links, sources, custom fields and
  calling history in a column beside them, each scrolling on its own. The
  dance editor does the same: **Title** and the **Figures** in one column, and
  beside them **Details** (the credits, formation and music panel),
  **Notes** and **More details**. The dance
  needs about 1,000 pixels of its own to split, so in the Collection, where the
  list takes part of the window, that means a wider window than a dance opened
  on its own. Narrow windows and phones are unchanged.

It syncs to your other devices with [Device Sync](./device-sync.md), so every
device you use has the same choice.

### Easter eggs

- **Color-named dances tint the theme** (off) — opening a dance whose title
  names a color, like *Baby Rose* or *Blue Boy*, tints its view that color. It
  steps aside in High contrast.

### Set lists

- **Color-code set-list rows** (on) — tints each dance row in a program's
  summary and builder by its [formation](./glossary.md#formation) family:
  contras, triplets, mixers, circles and squares. A dance marked as a
  [mixer](./glossary.md#mixer) always gets the mixer accent. The formation is
  always written on the row too, so nothing depends on color, and the tints
  are brighter on dark themes and High contrast. Off, rows show no
  color at all, your own formation colors included.

### Formation colors

- **Formation label colors** — give a formation a color of your own, such as
  Becket clockwise in yellow. On Collection and dance picker rows it fills
  the round icon at the start of the row, whose symbol turns black or white,
  whichever reads on your color; while you select several dances that icon is
  a checkbox, so a small dot before the formation shows it instead. A row
  that hides the formation (see
  [Collection card fields](#collection-card-fields)) shows no color, so the
  color is never all that tells you the formation. It also shows behind the
  formation's label in dance detail and the Perform header, and on set-list
  rows, where it replaces the family tint (a mixer keeps the mixer accent). On
  a row your color is used as you chose it in every theme, because there it
  paints only the icon, the dot or the row's edge, never behind text. In the
  list of formations, each one shows both: the round icon filled as on its
  rows, and its name on the label color of dance detail and the Perform header.
  A formation you haven't colored shows neither, and says whether set-list
  rows still give it its family's tint (they do while **Color-code set-list
  rows** is on).

### Tag colors

- **Tag colors** — opens the Tags manager, where **Color…** in a tag's menu
  gives the tag a color on dance cards and in dance detail, and **Remove
  color** takes it away. The tag's name always shows, on a black or white label
  the app picks to stay readable.

## Dialect

Your library of [dialects](./glossary.md#dialect): the role names and wording
the app uses for dances. See [Dialect](./dialects.md) for choosing and
customizing them.

### Dialects

- Choose the type of dance at the top: **Contra**, **English (ECD)** or
  **Square**. Each type has its own dialects and its own active dialect, and
  each dance reads in the active dialect of its type, except a figure a dance
  borrows from another type, such as an English figure in a contra dance or
  a contra figure in a square dance, which reads in its own type's active
  dialect with the dance's role terms (see
  [A dialect for each type of dance](./dialects.md#a-dialect-for-each-type-of-dance)).
  English and square dances start in Larks/Robins.
- Select a dialect to make it active for that type.
- **New dialect** starts one of your own; **Duplicate from…** copies an
  existing one; **Duplicate from another type…** copies one of your own from
  another type of dance, with its name and words.
- A preset dialect (marked **Preset**) is read-only: **Duplicate to customize**
  makes your own copy. Your own dialects can be edited (**Edit terms**),
  renamed or deleted; deleting offers **Undo**, which also makes it active
  again if it was.

### Dance details & shorthands

- **Canonical figure text** (off) — lets dance details show canonical role and
  move names, and offers the **Canonical** switch on a dance's details.
- **Open dance details in canonical terms** (off) — while **Canonical figure
  text** is on, dance details open in canonical wording. Grayed out while
  **Canonical figure text** is off.
- **Auto-convert all discouraged terms** (on) — shows supported discouraged
  terms in canonical wording in read-only dance details, shorthands, notes,
  Perform mode and exports. Saved text and entry fields are unchanged, and so
  are a dance's titles and Barnes reference.
- **Figure shorthands** — short tokens that insert one or more figures when you
  type them in a figure's **Move** box. See
  [Figure shorthands](./authoring.md#figure-shorthands).
- **Learned figures** — the lines you have created a rule for, to change or delete,
  and the abbreviations the app worked out from them. **Keep words in brackets as a
  note** is here too. See
  [Review your learned figures](./authoring.md#review-your-learned-figures).
- **Walkthrough snippets** — your saved per-figure walkthrough wording.
  Review and edit the defaults reused by matching figures here. The first
  nonblank instruction for a recognized figure is saved when you leave its
  walkthrough-step field, even without saving the dance; discarding the dance
  does not undo that library edit. Later changes ask whether to update the
  default or stay with the dance. See [Walkthrough](./authoring.md#walkthrough).
  Deleting a snippet offers **Undo**.

## Defaults

Starting points: how lists open, and what new programs and dances begin with.
You can still change each item on its own later.

### Display defaults

- **Collection sort order** and **Programs sort order** — how the Collection
  and the Programs list are sorted when you open them: a fixed order, or **Last
  used** to open with the sort and direction you last used. The program dance
  picker opens in the Collection sort order; a sort you choose in the picker
  isn't remembered as the last used.
- **Ascending** / **Descending** — shown under a fixed sort order, to set which
  way the list opens. Each sort starts in its natural direction (Title and
  Event date ascending, Recently updated descending), and choosing another sort
  order puts the direction back to that sort's natural one.

### Program defaults

Select **Program defaults** to open this group.

- **Default caller** and **Default band** (empty) — filled in on each new
  program; you can change them per program.
- **Program templates** — your templates, each a named list of dances, caller
  notes, breaks and free-text entries that a new program starts with. Use **New
  template** to add one, select one to edit its name and **Slots**, and use its
  ⋮ menu to **Rename**, **Duplicate** or **Delete** it (with **Undo**). Drag a
  template, or use its move buttons, to set the order **New program** lists
  them in. A dance no longer in your collection is skipped when a program is
  made. The template name and slot rule dialogs stay open once you type in
  them, so use **Cancel** to close one on purpose. See
  [Create and manage programs](./programs.md#create-and-manage-programs).
- **Slot rules** — in a template, **Add slot rule** adds a slot that names a
  kind of dance instead of one dance: a **Label**, such as "Easy family
  opener", and one of your [saved
  searches](./collection.md#save-a-search-and-use-it-again). A program made from
  the template gets a placeholder there, which you fill later (see [Fill a
  placeholder](./programs.md#fill-a-placeholder)). A label can't be "Break",
  which marks a break.
  - The pencil edits a rule's label or saved search.
  - While a rule uses a saved search, that search can't be deleted.
  - If the saved search is deleted elsewhere, or can't be opened, the rule's
    row and **Edit** say so; the rule keeps it until you choose another, and
    its placeholder still offers **Fill**. While your saved searches can't be
    read at all, the rule shows just **Slot rule**.
  - If the saved search you chose is deleted before you save the rule, the
    template says so and undoes just that rule: a new rule is removed, and an
    edited one goes back to how it was.
  - **Duplicate** won't copy a template whose slot rule uses a deleted saved
    search; the message names the rule.
- **Rules** — shown on a template while [Event rules](#event-rules) is on. It
  lists the [rules](./programs.md#check-your-program-against-your-rules) each
  program made from the template starts with; select it to tick or untick
  rules, or **New rule…**. Changing them doesn't change programs already made.
  A rule whose saved search was deleted or can't be read, or that a newer
  version of the app made, is marked **Needs attention** and isn't checked
  (while your saved searches can't be read at all, none is marked for its
  search). A rule you deleted stays on the template marked **Removed** and
  isn't added to new programs; **Undo** of the delete brings it back. A rule
  this device doesn't have shows as **A rule that isn't on this device**, and
  **Remove** takes those off. A template holds up to 64 rules; once it is full,
  only rules you deleted make room for another.
- **Default template** — what a new program starts from when you aren't asked:
  a template, or **Blank program**. The first template you add becomes the
  default unless you chose Blank program. With two or more templates, **New
  program** asks which to use. The default template also fills the drafts a
  [calendar import](./programs.md#import-programs-from-your-calendar) creates;
  other imports, duplicates and shared programs keep their own slots.

Each template syncs to your other devices as its own setting, so edits to two
different templates on two devices are both kept. Templates wait to sync until
every device in the store has a version of the app that knows them, and a
template that carries rules waits until every device knows event rules too.

### Import defaults

Select **Import defaults** to open this group.

- **Tags for imported dances** (none) — tags added to each new dance an import
  creates: from the import screen (including a pasted list of titles), an
  online search, a shared dance link, or a file someone shared with you. You
  can choose up to 50.
  - Dances an import updates in place, dances created for a program's slots
    while importing a program, and dances you create in the editor are not
    tagged. A program in a Caller's Companion file, a shared file or a
    published collection is still imported, but only its dances get the tags.
  - The choice is kept by tag name, so it survives a sync or a restore.
    Renaming or merging a tag in the [Tags manager](#dances) updates it, and
    deleting one there removes it. A tag deleted some other way is skipped.
  - Choosing tags doesn't change dances you already have. **Undo** on an
    import removes the dances it created; the tags themselves stay.

### Dance-authoring defaults

Select **Dance-authoring defaults** to open this group. You can change any of
these per dance; [Write & edit dances](./authoring.md) covers them in context.

- **Level** — the difficulty levels used by the dance editor, filters and batch
  actions. Add, rename or reorder them (drag, or **Move up** and **Move down**);
  renaming keeps dances attached. A level can't be removed while a dance uses
  it (a dance in Recently deleted doesn't count, and restoring it brings the
  level back; until then that dance is backed up without a level, and shared
  without one unless the level ships with the app). Once no dance uses it, any
  level can be removed, built-in ones included. Removing a level doesn't ask
  first, and offers **Undo**.
- **Type** (**Contra**), **Formation** and **Progression** — what a new dance
  starts as. **Type** can also be **Last used**: the type of the last new dance
  you saved.
- **Default phrase structure** (blank) — blank means the standard 4×16
  (A1 A2 B1 B2). Set your own as rows of phrases, bars and beats, or type it in
  the field below them. English phrase names (`A:2*8*2 + B:1*8*2`) go in the
  field; the rows are hidden for a default that has them, and dimmed while you
  type them.
- **Starting figures** (eight stand stills of 8 beats) — the figures a new dance
  begins with. Clear the list for a blank dance. Figures you add to a new dance
  [take the place of its stand stills](./authoring.md#fill-a-new-dance).
- **Meanwhile defaults** and **Modifier defaults** (two stand stills of 8
  beats) — the figures used when you choose **Add meanwhile** or **Add
  modifier** while writing a dance. Clear the list to start with two blank
  figures instead; you can set up to six. One set figure
  gets a blank companion. Saved defaults the app can't use become two stand
  stills.
- While [Custom Figures](#glossary--custom-figures) is on, these three lists
  also offer your own figures for the **Type** above.
- **Move defaults** — preferred values for a [move](./glossary.md#move)'s
  parameters, used when you insert it, whether you pick it or type it. They
  override the move's built-in defaults, but not a value you type in the line.
  A few parameters have no default here, because a plain line already says
  them: a figure 8 is single, a Rory O'More slides one place and a contra
  corners is full unless the line says otherwise. A default you saved for a
  double figure 8 or a Rory O'More's two places before they were removed is
  no longer applied.
  While Custom Figures is on, **Custom Figures defaults** lists your own
  figures: each keeps its own starting values and beats, and you choose one to
  change them.
- **Aggressively recompute figure beats** (off) — changing a figure's move, or
  a parameter that affects timing, recalculates its beats at once, even over a
  beat count you typed. Off, a typed beat count changes only when you switch a
  balance on or off.

## Device Sync

[Device Sync](./device-sync.md) is experimental: it can change before it
becomes a regular feature.

- **Turn on Device Sync** (off) — keeps your library in step across your own
  devices. Nothing is sent until you connect a store.
- **Sync only on Wi-Fi** (on) — on a mobile-data connection, sync waits for
  Wi-Fi.
- **Skip unused imported dances** (off) — uploads less from a large imported
  collection; a dance used in a program, or linked from another dance, is
  always included.

All three belong to this device only: they don't sync, and a backup doesn't
keep them.

Under **Status**, once Device Sync is on:

- **Your sync phrase** — once this device is connected; hidden until you choose
  **Show sync phrase**. Anyone who has it can open your shared library, so
  enter it only on your own devices.
- **The status line** — when this device last synced, and any notice that needs
  you, with **Connect** until this device is connected and **Copy details** for
  a problem. Once connected, the server this device syncs with is named below
  it.
- **Sync now** — once this device is connected; syncs at once, without
  waiting.
- **Choose which version to keep** — shown while a change made on two devices
  needs your choice. See
  [choosing which version to keep](./device-sync.md#choosing-which-version-to-keep).
- **Sync decisions** — how conflicts sync can't settle on its own are
  resolved. See [Sync decisions](./device-sync.md#sync-decisions).
- **Disconnect this device** — stops syncing here; your library stays as it is,
  here and on your other devices.
- **Other devices** — what else is connected to the store, and removing a
  device you no longer use.
- **Disconnect all devices and delete the store** — removes everything the
  store holds, for every device. This can't be undone.

Sync is not a backup: a store unused for 30 days is removed. See the
[Device Sync](./device-sync.md) guide for setting up, connecting a device and
[choosing which version to keep](./device-sync.md#choosing-which-version-to-keep).

## Updates

The **Updates** section tells you when a newer version is out and, on a
computer, helps you install it. The app never updates itself, and nothing is
downloaded or installed until you choose.

- **Check for updates** — checks now. The row shows your version (with its beta
  suffix, if any) and the result. If it can't check, for example offline, it
  says so on the same line, never in an error dialog. If the update service has
  a release in a form this version can't read, the line says a newer version is
  available from the Releases page.
- **Beta channel** (off) — also offers beta versions, which come out before a
  stable release for testing. Off, you're offered stable releases only.
- **Check automatically** (off) — checks quietly each time the app starts, and
  stays quiet if it can't.

**Beta channel** and **Check automatically** belong to this device: they don't
sync, but a backup keeps them.

When an update is found, a banner lets you read what's new before you decide.

What Updates offers depends on how you installed the app:

- **From an app store** (iOS, or Android through Google Play): the store
  updates the app. Updates says so and has no **Check for updates** or **Beta
  channel**. **Check automatically** still looks for an end-of-support date,
  and **Get update** opens the store, or TestFlight for an iPhone or iPad beta.
- **A portable copy** (the Windows .zip or the Linux .tar.gz): the app tells you
  to download the new archive from the release and unpack it yourself.
- **Everything else** (the Windows installer, the Linux AppImage, macOS, and the
  Android APK from the Releases page) works as below.

**Download & install update** (on a computer) downloads the update, checks it
hasn't been changed, and hands it to your system. It never replaces itself in
place.

- **macOS:** you choose where to save the disk image. Choosing an existing file
  and confirming **Replace** overwrites it; if a folder or a symbolic link has
  that name, the app asks for another name or folder. Then **Update now** opens
  it and closes the app so you can replace the app in **Applications**; **Not
  now** keeps working, and **Update and restart** in the banner or here does it
  later.
- **Windows:** the verified installer runs and replaces the installed app.
- **Linux:** the verified download is shown in your file manager for you to run.
  It stays in your temporary folder; move an AppImage you want to keep somewhere
  permanent.
- On **Windows** and **Linux**, the app deletes update downloads in your
  temporary folder once they are a week old.
- **Android** (APK): the banner links to the release to download.

If a download fails, the message says why (your connection, the update server,
a full disk, or a folder the app can't write to). Free some space (on macOS
you can also choose another location) and try again; **View release** is
always there. A failure is also recorded in [Diagnostics](#diagnostics),
without file paths.

**End of support.** If an update check finds an end-of-support date for your
version, a banner says when to update by, and later that support has ended.
**Get update** opens the newer release; **Dismiss** hides the banner until you
next open the app. The notice also shows at the top of Updates, even offline,
and goes away once you update.

An update check downloads a small version file over a secure connection and
nothing else. Nothing about you, your device or how you use the app is sent.

## Experimental

Features still in development, each in its own section: select a section's
heading to open or close it. A section starts open while its feature is on.
Anything here can change before it becomes a regular setting.

### Repertoire

- **Repertoire** (off) — adds **Repertoire** to the Collection's **More
  actions** (⋮) menu: a read-only page of your most and least called dances,
  what you've never called, figure frequency, the authors you call, your
  formation mix and dances repeated at a venue. It stores nothing; it counts
  under your [Calling history](#calling-history) settings. See
  [See your repertoire at a glance](./collection.md#see-your-repertoire-at-a-glance).

### Dance validation

- **Check choreography** (off) — shows, on a contra dance's details and in
  the editor, whether its figures can be danced in order from where the
  dancers stand and whether the set progresses. It stores nothing: the check
  runs each time you open the dance, and in the editor again when you change
  the choreography. See [Check a dance's choreography](./collection.md#check-a-dances-choreography).

### Suggestions

- **Suggest the next dance** (off) — adds **Suggested** to the **Sort** menu of
  the program builder's dance lists, ordering dances by how well each fits
  where the new one will go, with reasons.
- **Use in Perform's Swap this dance** (off) — shown while suggestions are on.
  Perform's swap sheet lists dances below **Your alternates** in the order
  that best fits the place being swapped.
- **What suggestions look for** — how much each thing counts (**Off**, **A
  little** or **A lot**): variety on the matrix, formation balance, the
  difficulty curve and its **Shape**, and recent calls at the venue. **Reset to
  defaults** puts them back, with **Undo**.

See [Let the app suggest the next dance](./programs.md#let-the-app-suggest-the-next-dance).

### Event rules

- **Check programs against your rules** (off) — lets you add rules to a
  program, such as no two Becket dances in a row, and the builder warns you when
  the program breaks one. Warnings never stop you saving or calling.
- **Check Perform's Swap this dance** (on) — shown while rules are on. The swap
  sheet marks each dance that would break one of the program's rules and lists
  it last.
- **Manage rules** — shown while rules are on. View, add, edit, reorder and delete your rules.
- **Rule order** (**My order**) — shown while rules are on. **My order** lists rules in a program's rule
  picker in the order you gave them; **Most used** lists first the rules your
  programs use most.

See [Check your program against your rules](./programs.md#check-your-program-against-your-rules).

### Weekends and series

- **Check several programs together** (off) — adds **Select programs** to the
  Programs list's **More actions** menu: select two or more programs and see one
  matrix across them, and the dances they repeat.

See [Check a weekend or series](./programs.md#check-a-weekend-or-series).

### Calling cards

- **Print calling cards** (off) — adds **Print calling card** to a dance's
  **Export** menu and **Print calling cards** to a program's: one small card per
  dance.
- **Card size** (3 × 5 inches) — a preset card size, or **Custom size** in
  **Inches** or **Millimeters** (each side from 1 to 14 inches, 26 to 355 mm).
- **Several cards to a page** (off) — prints on ordinary paper, as many cards to
  a page as fit, with marks to cut along.
- **Landscape** (on for the 3 × 5 card) — prints with the long side across the
  top.
- **Card layout** — choose what goes on each card, and where.

See [Print calling cards](./sharing.md#print-calling-cards).

### Developer options

This section starts closed. It holds one action.

- **Reset database** — deletes everything on this device and restarts the app as
  if newly installed: every dance, program, setting and note. It can't be
  undone, so take a [backup](#backup--restore) first if you want to keep
  anything. The dialog's **Reset database** button stays disabled until you
  tick the box saying you understand.

If this device is connected to a Device Sync store, it first removes itself
from the store. Unlike **Disconnect this device**, this doesn't wait until your
other devices have everything: anything this device had not yet synced is lost.
If the store can't be reached, nothing is reset; connect and try again, or, if
the store is gone for good, choose **Disconnect this device** first. If leaving
the store works but the reset then fails, your data is unchanged but the device
has left the store. Your other devices and the store are not touched.

## Diagnostics

When something goes wrong, the app writes a short technical note to a log on
this device, for crashes and for errors it shows you, such as a failed import.
**The app never sends it anywhere: there is no telemetry.** Your device's own
backup can copy it; see
[Your device's own backup](./backup-portability.md#your-devices-own-backup).

### Recent entries

The latest entries, newest first. **No errors recorded** means nothing has been
captured. If the log can't be read, the app says so and still lets you export
or clear it.

### Export

- **Include full detail (may contain your content)** (off) — off, the export
  removes error text, your content, file paths, email addresses and phone
  numbers. It keeps the short fixed description the app writes for a failed
  download (such as a timeout or an HTTP status code), which holds none of
  those. Turn it on only to share the full log on purpose.
- **Export / share log** — opens your system's share or save dialog. The row
  says whether you are about to send a scrubbed copy or the full log. If the
  app can't make a safe scrubbed copy, it saves nothing and says so.

If Device Sync is on or has done anything since the app opened, the export ends
with a short **Device Sync** part: how the last sync went (the short code
**Copy details** gives, with the step and HTTP status), how full the store is
if the app knows, and which kinds of notice are showing, how many of each and
for which kinds of record. It never includes your sync phrase,
the server's address, titles, or anything that identifies a device or a record.
The export is always in English. With nothing to report, the app says **No
diagnostics to export**.

### Clear log

- **Clear log** — deletes the log from this device. It asks first, and it
  can't be undone. If the log can't be cleared, the app says so and the entries
  stay.

Filing a bug? A scrubbed log attached to a
[GitHub issue](https://github.com/ibanner56/CallersCompendium/issues) is the
most useful thing you can send.

## About

What you're running, and where it comes from.

- The app's name, its version and release name (such as *Version 0.11.0,
  "Name"*, with a beta suffix on a beta build), and its tagline, "Your caller's
  box, in the palm of your hand".
- **User guide** — opens these guides, built in and readable offline. They are
  in English only; in another app language, each page starts with a notice
  saying so.
- **License** — the app is free software under **AGPL-3.0-only**, with **View
  source on GitHub**.
- **Fonts** — Fraunces, Atkinson Hyperlegible and Roboto, under the SIL Open
  Font License 1.1, and DejaVu Sans Mono, which draws a dance's diagrams, under
  the Bitstream Vera license.
- **Themes** and **Dance data** — credits for the editor-inspired theme palettes
  and for The Caller's Box (CC BY-NC).
- **View licenses** — the full license texts: the bundled fonts, `fmptools`
  (MIT), which the Caller's Companion importer is ported from, `mdb-reader` and
  `iconv-lite` (both MIT), whose code the Dance Organiser importer builds on,
  the EFF long wordlist (CC BY 3.0 US) that sync phrases are drawn from,
  ContraDB (AGPL-3.0), whose figure wording the app follows, CALLERLAB's notice
  for the square-dance timing the default beats follow, and, on Linux and
  Windows, PDFium (BSD-3-Clause), which prints and previews PDFs there.

## Where to go next

- [Accessibility](./accessibility.md) — reduce motion, verbose figure text
  and high-contrast themes<!-- keyboard -->, and the keyboard<!-- /keyboard -->.
- [Programs & matrix](./programs.md) — templates, calling history, the calendar
  import, suggestions and event rules in context.
- [Dialect](./dialects.md) — customize the role names and wording your dances
  use.
- [Write & edit dances](./authoring.md) — authoring defaults, free-text entry
  and shorthands in context.
- [Backup & portability](./backup-portability.md) — export, restore and backup
  reminders.
- [Device Sync](./device-sync.md) — keep your library in step across your
  devices.
