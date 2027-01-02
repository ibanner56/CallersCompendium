# Write & edit dances

Sooner or later you will want to put a dance in yourself: a dance you wrote, one
a friend taught you at a festival, or one that came in from an
[import](./imports.md) with a [figure](./glossary.md#figure) the app couldn't
quite read. This guide covers the dance editor: how figures go in, where the
notes and credits live, and how the app keeps your work safe while you type.

The guide starts with the everyday path: open the editor, add figures, fill in
the details and save. Faster ways to enter figures, groups of figures, timing
for English and square dances, and your own figures come after.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold**, like **New dance**, **Save** and **Figures**. The first
> time a dance term appears it links to [App terms](./glossary.md), so you can
> get a plain-language definition without losing your place.

If you have not entered a dance before, the
[Getting started guide](./getting-started.md#add-your-first-dance) walks through
one end to end. This guide is the fuller reference.

## Open the editor

There are three ways in:

- **New dance**, from your [collection](./glossary.md#collection) — starts a new
  dance with your
  [starting figures](#start-new-dances-the-way-you-work): eight stand stills of
  eight beats unless you change them. Each holds a place for a figure, and
  [the figures you add take those places](#fill-a-new-dance). The screen is titled
  **New dance**.
- **Edit**, from a dance's detail view — opens that dance. The screen is titled
  **Edit dance**.
- **Import and edit**, on a row in the [import review](./imports.md) list — brings
  that one dance in straight away and opens it, so you can fix a stubborn figure
  while the rest of the import waits for you. A dance brought in this way is not
  covered by the import's **Undo**.

The editor is a full screen with **Save** at the end of the top bar, after
**Undo** and **Redo**; on a phone it shows as a check mark. The **Title** is the
only required field; everything else can stay empty until you know it.

On a wide window, with
[Settings ▸ Appearance ▸ Dance details beside the figures](./settings.md#dance-pages)
on, **Title** sits above the **Figures** in a column of their own, and
**Details** (the credits, formation and music panel), **Notes** and **More
details** sit beside them. **Title** still comes first, and **Next** on it
still takes you to the first figure.<!-- keyboard --> **Tab** goes on through the figures
before it reaches the other column.<!-- /keyboard -->

## Enter the figures

**Figures** is the heart of the editor. Each figure is one row, in the order the
dance is called, and the app tracks how many [beats](./glossary.md#beats) they add
up to as you go.

### Type and press Enter

You put a figure in by typing it. Choose **Add figure** (or **Add first figure** on
an empty dance). The button opens a small menu, which also adds a
[group](#group-figures), several figures from text, and
[a heading, a comment or a diagram](#headings-comments-and-diagrams).<!-- keyboard --> From the
keyboard, press Space or Enter on the button and focus
lands on **Add figure**. Press Enter to choose it, use the up and down arrow keys
to reach the other choices, and press Escape to close the menu.<!-- /keyboard -->

**Add figure** opens an empty figure with its **Move** box focused. In a new dance
that is the first [stand still](#fill-a-new-dance) still holding a place. As you type, the app
offers matching [moves](./glossary.md#move). Choose one, and it is added with that
move's default settings.<!-- keyboard --> From the keyboard, press the down arrow
until the one you want is marked, then Enter: typing `sw` and pressing **↓** and
Enter gives you a swing.<!-- /keyboard --> You can also type a whole line there,
such as `neighbor balance & swing`, and press Enter; see
[Free-text entry](#free-text-entry).

The moves offered are those of the dance's **Type**:

- a contra dance offers contra figures
- an English dance offers English figures, such as set, turn single, siding and
  the heys
- a square dance offers square calls, such as promenade, allemande left, circle,
  chain and separate

Contra, English and square dances borrow each other's figures. After the
dance's own figures, the box also offers a figure of another type when the
dance's own type has no figure like it, and either you have typed its name exactly or
nothing of the dance's own type matches what you typed, your own figures
included. Each is named with its type: typing "siding" in a contra dance
offers "siding · English (ECD)", and typing "give and take" in an English
dance offers "give & take · Contra". Typing "turn" in a contra dance offers
contra's turns and no English ones, and an English circle is never offered in
a contra dance, which has a circle of its own. Another name for a figure
counts as that figure: "pass by", contra's other name for its pass through,
is not offered in an English dance, which has a pass through of its own,
and nor is the square's pass by.
Choosing one adds it with its
own type's settings. A square dance is offered contra figures, then
English ones, such as "California twirl · Contra" or "siding · English
(ECD)", but not a contra swing or circle, as it has a swing and a circle of
its own. A contra or English dance is offered square calls after the other
type's figures, such as "grand square · Square", but not a square
promenade, as contra and English have a promenade of their own.

A contra figure in an English dance that has an English twin meaning the
same, such as a circle, a star, an allemande (a hand turn) or a do si do (a
back to back), becomes that English figure on its own, keeping its beats and
note. A contra figure with no count of its own keeps its usual length in bars
of the dance (its Counted in, else its meter, else its phrases'): a pass
through, one bar, becomes 3 beats in 3/4. In a dance whose phrases change
meter it keeps its count as it was, and one too long for a count to hold in
the dance's bars stays a contra figure. A step
of a sequence with no count of its own still has none, as it shares the
sequence's beats with the other steps. This
happens when you save the dance, import it or restore it from a backup, when
Device Sync brings it from another device, and once over your collection when
an update adds a twin or changes how a figure becomes one. The
change is an ordinary edit, so it syncs. Only what the figure already says is
carried across, and a figure that says something its twin can't is left as
it is. A dance's **Type** is never changed, so a contra dance keeps its contra
figures. When you change a dance's Type from Contra to English yourself, the
contra figures with a twin first take their counts in the dance's bars, the
first time only (see
[When you change the Meter](#when-you-change-the-meter)).

Any other figure the dance already holds from another type stays as it is.
You open and change it as you would in a dance of its own type, with that
type's choices: an English siding in a contra dance has the siding's
choices, and so does one in a square dance. When the dance's own type has
no figure like it, its row names its type, as in "siding · English (ECD)"
in a contra dance, "give & take · Contra" in an English one, or "mad robin ·
Contra" in a square dance. Square calls don't change into contra or English
figures, or the other way round, when you save: nothing yet says which
figure of another type means the same as a square call.

*The dance editor while entering figures, with recognized rows and the running
beat total visible below the list.*

![The dance editor showing figure entry in progress, recognized figure rows, and the running beat total](images/dance-editor-figure-entry.png)

To go on to the next figure, choose **Add figure** again.<!-- keyboard --> On a computer you can
press **Ctrl-Enter** (**Cmd-Enter** on a Mac) in an open figure instead: from the
last one, it does what **Add figure** does. So you can type a whole dance line after line, with
Ctrl-Enter after each.<!-- /keyboard -->

Anything you add that the app can't recognize is still kept: it becomes an
[unrecognized figure](#unrecognized-figure) holding your text. Nothing you add
is thrown away because the app didn't understand it.

#### How the Move box chooses

Pressing Enter in a figure's **Move** box takes what you typed. The app never picks
a suggestion for you from part of a name: `N swing` is a swing with your neighbor,
not a meltdown swing, and `gnat` alone is an unrecognized figure until you choose
**box the gnat** from the suggestions.<!-- keyboard --> To choose one from the
keyboard, press the up or down arrow until it is marked, then Enter.<!-- /keyboard -->

Your text is taken as the first of these that fits:

1. your [shorthand](#figure-shorthands) with that token
2. the move, or [your own figure](#your-own-figures), whose name is exactly what you
   typed, so `star` is a star and not a star through
3. your own figure that has it as one of its other names
4. the figure or figures it reads as, when the app can read all of it as a
   [whole line](#free-text-entry), by itself or from
   [what you have taught it](#teach-the-app-your-own-wording)
5. another dance type's figure with exactly that name, or a move that is also known
   by it, so `ocean wave` is a pass the ocean
6. an unrecognized figure holding your text, whose row
   [asks which figure you meant](#teach-the-app-your-own-wording), or as much of
   the line as the app can read

In a figure of a [group](#group-figures) lines aren't read, and neither are
shorthands, so any text that isn't a name is kept as an unrecognized figure.

If you leave a figure's **Move** box without pressing Enter (by moving to another
box, saving, or closing the figure or opening another one), what you typed is
used only when it is exactly a move's name, one of your own figures' names, or
one of your shorthands. Anything else, such as part of a name, goes back to the
move the figure had.

A figure that is still empty, or a stand still, keeps whatever you typed in it:
leaving the box, or pressing **Save**, does what Enter would. A figure left empty
isn't saved. A figure of a [group](#group-figures), or of a shorthand, keeps
what you typed only when you press Enter.

On a phone the same goes for closing the list of moves without choosing one.
Going back while the box holds something that leaving it would use asks before
discarding it.<!-- keyboard --> Switching to another window on a computer isn't
leaving the box: what you typed is still there when you come back.<!-- /keyboard -->

### Fill a new dance

A new dance starts with eight stand stills, which add up to 64 beats. Each one only
holds a place until you put a figure there:

- **Add figure** opens the first one that is left, for you to type over. Once none
  are left, it adds an empty figure at the end.
- [Add figures from text](#add-several-figures-at-once) puts your figures where the
  first one is, and takes away as many as your figures' beats fill. A 16-beat swing
  takes two. An 8-beat swing takes one, and seven stay. A whole dance takes all
  eight. Any beats left over from one stay, as a shorter stand still.
- A [group](#group-figures) you add takes their place the same way.

Typing a figure over a stand still changes that one only, so after a 16-beat figure
you may have one to delete. A heading, a comment or a diagram that you add from
the **Add figure** menu still goes at the end.

A stand still you change is a figure of yours, and so is one you type or duplicate.
Nothing you add takes its place. The same goes for every stand still in a dance you
have saved and opened again.

### Adjust a figure

Select a figure to open it. What you can change depends on the move:

- **Parameters** — most moves have a few (which role, how far, which way round).
  Common ones show straight away; choose **More options** to see the rest, and
  **Fewer options** to fold them back.
- **Who** — on an English figure, the dancers it names, any number of them:
  tap the field to open the list, check each group (on a computer, type to
  narrow the list),
  and the field reads them in the order you checked them, as in "twos,
  threes". **Everyone** stands alone, so checking it clears the others.
  Unchecking them all leaves it *not stated*.
- **Beats** — every figure has a beat count you can raise or lower.
- **Progression** — mark the figure the dance
  [progresses](./glossary.md#progression) on.
- **Add note** — a short note attached to that figure alone.

In a contra dance, a figure 8 or a poussette can go a quarter, half, three
quarter or full way, or **other amount…**: picking that shows an amount,
starting at one and a half, that you can step from 1¼ to 2½. The figure then
reads with it, as in `ones 1½ figure 8 up between twos`, and a figure 8 counts
16 beats for each full amount. A figure 8 marked "other" with no amount, as an
older version of the app could save it, reads `an unstated amount of figure 8`
and asks you to choose the amount; nothing is filled in for you. Your own
figures and the per-figure defaults in Settings don't offer "other", because
they have no amount to go with it.

In a contra dance, a **forward and back** names its formation: long lines, lines
of three to six, squares, couples, head or side couples, a ring, or lines at the
heads or sides. For any other, choose **custom** and type it in the **formation
or dancers** field that appears: the formation (`lines of eight`, `two rings`)
or the dancers who go (`ones`, `robins`). The figure then reads with your words
in the formation's place, as in `lines of eight forward & back`. Typing a line
such as `ones forward and back` fills this in for you. The per-figure defaults
in Settings don't offer "custom", because they have no words to go with it.

In a contra dance, **pass by** and **pass through** are one figure under two
names, and both are in the move list. Each says who passes, in which direction,
by which shoulder, and its beats; **Pass type** under **More options** switches
between the two. When you add one to a dance, choose who passes and the
direction before you save: until you do, the figure says so under its fields and
the dance doesn't save. A pass already saved, or imported, with either one
unstated saves as it is.

A **balance** can say the shape it is danced in, under **formation**. In a
contra dance that is a ring, star, diamond, facing star, cloverleaf or long
lines; in an English dance, a ring, line of four, square, diamond or Becket
formation. Choose **custom** to write a shape of your own in **formation
text**, as in `everyone balance wave of six`. A contra balance offers a shape
only when everyone balances, and then offers no hand, except in a star:
`everyone balance in a star` can say which hand. Choosing a subject clears the
shape; typed with a subject and the shape's bare name, as in `partners
balance diamond`, the shape becomes the figure's note. A shape or hand the figure already states, from an import or an
earlier version of the app, is always shown, so you can change or clear it.
The same applies to a balance's defaults in Settings, which don't offer
"custom", as for a forward and back. A custom shape needs its words before the
dance saves. **Balance the ring** is
the same figure as a balance of everyone in a ring with no hand, and stays
in the move list under its own name.

A figure 8 also has a **Double** switch. Turned on, the first pair leads the
figure 8 and the other pair casts the mirror way round the outside, as in
`ones lead a double half figure 8 up between twos, twos cast down the outside`
(`down between ones, ones cast up the outside` for down, and `twos cast to
follow` for across). With no direction chosen there is nothing to mirror, so no
cast is written. It changes the wording only, not the beat count.

A figure whose move this version of the app does not know — one added by a newer
version, for example — is shown read-only, with a plain explanation. Its data is
kept untouched, it edits normally again once the app knows the move, and you can
still reorder and delete it in the meantime.

### Reorder, cut, and duplicate

Each figure row has a drag handle and a **⋮** button, which opens its actions
menu.<!-- keyboard --> From the keyboard, Tab to
the button and press Space or Enter to open the menu; the arrow keys move
between actions, Enter runs one, and Escape closes the menu.<!-- /keyboard --> The actions are:

| Action | What it does |
|---|---|
| **Move up** / **Move down** | Shifts the figure one place |
| **Cut** | Lifts the figure out, ready to place elsewhere |
| **Duplicate** | Adds an identical figure, without [a phrase label of its own](#a-phrase-label-of-your-own) |
| **Group with next as meanwhile** | Joins it to the next figure as simultaneous action |
| **Group with next as modifier** | Makes the first figure the core and the next figure a modifier |
| **Group with next as sequence** | Joins it to the next figure as one line, danced in order |
| **Leave this figure out of the count** / **Count this figure again** | For [a figure that isn't counted](#figures-that-arent-counted) |
| **Mark progression** / **Clear progression** | Sets or clears the progression |
| **Delete** | Removes the figure |

After **Cut**, the figure keeps its normal colors but gets a dashed outline and a
**Cut** label, so it is clear which figure is waiting, and a banner names it and **Paste here**
points appear between the rows — before the first figure, after any figure, and
at the end of the list — so you can drop it exactly where you want. Every move,
duplication, and deletion is announced for screen readers, and deletions can be
undone.

### Headings, comments and diagrams

Some lines of a dance aren't steps. The **Add figure** menu adds three kinds, in
a dance of any type:

| Choose | For | It shows as |
|---|---|---|
| **Add heading** | The name of a part, such as "Part 2" or "Break" | A heading over the figures that follow |
| **Add comment** | A remark that belongs between two figures, such as "All home" or "Three times in all" | A line of its own, in italics |
| **Add diagram** | A picture of where the dancers stand, typed in characters | A picture in which every character is equally wide, with its caption above it |

They take no time. The dance's **Total** and its phrase labels (A1, A2, B1, B2)
leave them out, and so do the program matrix, figure search and the numbers
that **Warnings** gives figures. A phrase's label is shown again on the first
figure after a heading.

Type a heading or a comment in its one field, which takes line breaks and the
same **bold** and underline marks as an
[unrecognized figure](#unrecognized-figure). The words stay as you write them,
capitals included, except that role words are saved and shown in your dialect
as they are there. To say something about one figure, use its **Add note**
instead: the note moves and is deleted with the figure.

A diagram has two fields:

- **Caption (optional)**: what the picture shows, such as "Facing down in lines
  of four". A screen reader reads the caption out, or the picture's characters
  when there is no caption.
- **Picture**: line the dancers up with spaces. Its spacing is kept as you type
  it, up to 4,000 characters, and its letters don't follow your dialect. A
  picture wider than the screen scrolls sideways; a printed one is made smaller
  to fit the page.

You move, cut, duplicate and delete these lines as you do figures. They can't be
put in a group, or marked as the progression. One left empty isn't saved.

To turn a line of text you already have, such as an imported "Part 2" or "All
home", into one of these, choose **Make this a heading** or **Make this a
comment** in its menu (**⋮**). It keeps its words and its note, and loses its
count, progression mark and phrase label. A walkthrough step written for it goes
into its note. **Undo** brings it back as it was. To find imported headings in the
whole collection, use [Re-check](#fix-figures-an-import-could-not-read).

A version of the app without this feature shows a heading or a comment as an
unrecognized figure, and a diagram as its caption, without the picture. If you
edit the dance there, all three are kept, unless you choose a move for one.

### Figures that aren't counted

Some figures don't make the dance longer: a livelier ending to swap in, what to
do the second and fourth times, or a tag after the last time through. Write them
in the list like any other figures, under a
[heading or a comment](#headings-comments-and-diagrams) that says when they are
danced. Then open the menu (**⋮**) of that heading or comment and choose **Leave
the figures below out of the count**. That marks:

- under a comment, the figures up to the next heading or comment;
- under a heading, the figures up to the next heading, past any comments.

For one figure, choose **Leave this figure out of the count** in its own menu.
**Undo** takes the mark back, and so does **Count the figures below again** or
**Count this figure again**, in the same place in the menu.

Each marked figure says **not counted** here, on the dance's page, in Perform and
in print. A [calling card](./sharing.md#print-calling-cards) says so only where it
shows the figure's count, so not when its layout leaves the counts out. The
[Total](#keep-an-eye-on-the-beats) says how much was left out, such as **64 bars,
twice through the tune; 8 not counted**. The number is in bars or beats,
whichever the Total is in. Beside a Total in bars, a number that
doesn't come to whole or half bars says that it is in beats. The dance's page has
the same line under the figures, except for a free-form square, whose page has no
total. The mark is on the figures and not on the heading, so moving or deleting
the heading changes nothing.

They take the phrase labels of the music they replace. They start with the phrase
that the last counted figure is in, so another ending written under the end of
B2 is labeled B2 again, and the counted figures after them go on as if they
weren't there. If the app picks the wrong label, type
[your own](#a-phrase-label-of-your-own).

They are in every other way part of the dance: Perform, print and every export
show them in place, and [figure search](./collection.md#search-by-the-moves-a-dance-contains) finds
them. Two figures can be
[grouped](#group-figures) only when both are counted or neither is, and
the group is then counted or left out as they were.

### A phrase label of your own

The app works out each figure's phrase label (A1, A2, B1, B2) from the beats. If
a dance's author wrote another, such as "A3" or "Tag", open the figure and type
it in **Phrase label**. It can have up to 50 characters. Empty the field to go
back to the label the app works out.

- A label that is one of the tune's phrases, such as "B2", moves the figure to
  the start of that phrase, and the figures after it are labeled from there.
- Any other label changes nothing after it. It holds for the figures that follow
  until the next phrase starts, or until one has a label of its own.

A free-form square has no phrase labels, so its figures don't have the field.
When you group two figures, the group takes the first one's label. The second
can't have one of its own.

### Keep an eye on the beats

Under the figure list the app shows a running **Total** against what the dance's
[phrase structure](./glossary.md#phrase-structure) expects, and says **Over by**
or **Under by** when the two disagree. An English dance's Total and its
difference are in bars, as its figures are, wherever both the figures and the
phrase structure come to whole or half bars from the top; otherwise they are in
beats. They are in beats too where the phrases differ in beats to the bar and
the phrase label of a figure that counts has moved it out of its turn. It is a
nudge, not a rule — you can save a dance whose beats do not add up, and sometimes
that is the honest transcription.
A saved dance whose beats do not add up shows the same warning above its figures
on the dance's page, because the section labels (A1, A2, B1, B2) are then worked
out from the wrong total. Perform and printing do not show it.

A dance with a [heading](#headings-comments-and-diagrams) has no such warning.
Its parts may each go through the tune, so the editor says how many times
through the figures come to, and what is left over, such as **64 bars, twice
through the tune** or **72 bars, 8 bars more than twice through the tune**. The
dance's page says the same under the figures. In a contra or a square dance it
says **through the phrase structure**, which can hold a tune played twice.

In a square dance, **Warnings**, in the editor and on the dance's page, also
names a figure that starts in one phrase and runs past its end, such as a
16-beat promenade starting halfway through A1: the calls of each phrase should
fill it exactly. A figure that starts at the top of a phrase and fills whole
phrases, such as a 32-beat promenade across A1 and A2, is fine.

The Total counts only rows that will be saved. A group that is not complete yet,
such as a meanwhile group with one side filled in, is left out, and so is a row
with no move. A row with no move but a note is saved as an unrecognized figure holding
the note, so the note is not lost.

A row that Save would leave out says so, **Not complete, so Save leaves it
out**, and is listed under **Warnings** by its figure number. That is a group
(meanwhile, modifier or sequence) with fewer than two of its figures filled in,
such as a sequence just added with two blank steps; a modifier group with no
**Core**; a group holding such a group; or a row with no move that still holds
something other than a note, such as a walkthrough step. Fill it in, or remove it, and the
warning goes. A blank row, with nothing chosen or typed, is not listed: there is
nothing in it to lose.

If a dance holds figures of another type that its own type has a figure of
its own for (an English circle in a contra dance, a contra mad robin in an
English one, a contra swing in a square dance, or a square promenade in a
contra dance), **Warnings** names the type most of them are from and says
how many are of that type. They are kept and shown as they are. A figure of
another type that the dance's own type has nothing like, whose row names its
type, isn't counted, nor a contra figure in an English dance that saving
turns into its English twin, nor a **stand still** row, which holds a place in
a dance of any type. A square dance you have just changed from contra, or
one imported before squares could borrow figures, can show this warning
for the contra swings, circles and promenades it holds.

#### An English dance in several parts

Enter the phrase structure of **one time through the music**, not of the whole
dance. For three parts to an AABB tune, give the four phrases A1 A2 B1 B2 alone,
and add a heading above each part. The labels then start again at A1 in each part, as
English sources write them, as long as each part's figures fill the tune.

Use `+` only for the phrases of the one tune that differ in length or in beats
per bar. A dance you entered earlier with one structure for all its parts still
works, and nothing changes it.

### Check the choreography as you go

*Experimental.* With **Check choreography** on in
[Settings](./settings.md#dance-validation), a contra dance shows the check's
result as a button under its figure list, below **Warnings** (its page shows
the same result in a strip at the bottom of its card): what the check found
when it danced the figures in order, for the dance as Save would
store it now. See [Check a dance's choreography](./collection.md#check-a-dances-choreography)
for what each result means. It checks again when you change the figures
(their notes included), the formation or the progression, not when you
change the title or the calling notes, and it stores nothing. Select the
button to see which figure it found. Rows Save would leave out are not
checked, and a title or phrase structure you haven't finished yet doesn't
stop the check.

### Unrecognized figure

An [unrecognized figure](./glossary.md#unrecognized-figure) is a line the app
couldn't read as a known figure, kept exactly as written. It has two fields:

- **Unrecognized figure text**: your words.
- **Beats**: how many beats it takes, as for any other figure.

The text field accepts two formatting marks, with buttons for both, and so
does a figure's note:

- `*text*` for **bold**
- `_text_` for underline

The dance page and Perform show the marks as bold and underline; the editor
keeps them as you typed them. Exports keep your text as written, marks and
all, and so does copying a selection on the dance page. (A note on a figure
inside another figure shows in brackets after it, without its marks.)

As you type, the app styles what it recognizes: move names get a dotted
underline, role terms are underlined, and
[discouraged terms](./dialects.md#discouraged-terms) are struck through. The styling is only a
hint: it does not change your text while you type. Role words are rewritten
when you save, as described next.

Role words you type here (such as "Larks" or "Leads") are saved in a neutral
form, shown in your own [dialect](./dialects.md), and found by role searches.
They come back in lower case: "Larks chain wide" shows as "larks chain wide",
and "LADIES chain" shows as "robins chain" under Larks and Robins.
(If you turn on **Capitalize figures** in [Settings](./settings.md), the first
letter is shown capitalized.) The same rewriting applies to the everyday and older role words
"man", "men", "woman", "women", "lady", "ladies", "gent", "gents", "gentleman" and
"gentlemen" inside unrecognized
figure text (for example, "the man and lady swing"), and to the role names of
the built-in dialects ("lark", "robin", "gentlespoon", "ladle" and their
plurals). They are saved as role terms and shown in your dialect's words.
Words that are also move words are not turned into role terms, here and in
figure notes. The move name "mad robin" is kept as the move name and saved in
lower case, so "Mad Robin twice" comes back as "mad robin twice". If your
dialect uses Leads and Follows, "lead" and "follow" used as verbs ("Ones lead
down the hall", "follow your partner up the hall") are kept exactly as you
typed them. "Leads chain" and "the lead on the left" still use the role.

Unrecognized figure text saved by an older version of the app is rewritten this
way the next time you save the dance with the same dialect active; text typed in
a different dialect may need editing by hand. Text an older version already
rewrote differently is not repaired for you.

## Details, notes, and credits

### Details

Under the **Title**, everything else in Details is in one panel, **Credits,
formation and music**, so the figures are not pushed down the page by fields
you set once. Folded, it shows a short summary instead, such as *Pat Shaw ·
English (ECD) · Duple minor · Starts improper · 3/2 · G minor*; tap it to open
it, and tap its header again to fold it. It starts folded when you edit a
dance, and when you start one on a phone; it starts open when you start one on
a wider screen. If **Save** finds a mistake in one of its fields, it opens to
show you. Inside, fields sit side by side where there is room and one under
another where there is not. The phrase structure and the tune's meter fold
into a panel of their own inside it, **Phrase structure**, which works the
same way (see **Phrase structure** below).

- **Title** — required. On a new dance, the keyboard's **Next** (or Enter)
  takes you straight to the figures: it opens the first figure still to
  fill, ready for you to type its move, or starts the first one. On a dance
  you're editing, or a new one whose figures are all set, the key is
  **Done**. Saving with no title, even from the bottom of the figures, goes
  back to the top and says **Title is required**, as it says of a phrase
  structure that doesn't read. The title is a plain field: it names the
  dance, so the editor does not strike a discouraged word in it (such as
  *Gypsy* in *Gypsy Hill*), and every view shows it as you typed it. The
  same goes for **Other titles**.
- **Authors** — the [author](./glossary.md#author) or authors of the dance.
  Tap the field to open the list of people: check each author, type in the
  search box to narrow the list, or choose **Create** to add someone new. The
  pencil beside a name edits that person's details. **Interpreted by** works
  the same way, and so does **Tags**, without the pencil. The closed field
  lists the names you chose, set apart with commas, or with semicolons when a
  name has a comma of its own, such as *Sharp, Cecil; Shaw, Pat*; the
  collection list, the dance page, Perform and printed cards join authors and
  interpreters the same way.
- For an **English (ECD)** dance, the credits for its original and its
  interpretation come next, each as names with a year beside them: **Authors**
  with **Composed**, then **Interpreted by** with **Interpreted in**. Many
  English dances were published long ago and reconstructed later, as in
  "Walsh, 1731, Pat Shaw version": put the original's author or publisher in
  **Authors** and its year in **Composed**, and the person who reconstructed
  it, and the year, in the other two. On a wide screen the two lines sit side
  by side; on a narrow screen, or with large text, they stack, and each year
  goes under its names. **Interpreted by** draws on the same list of
  people as **Authors**. For other types the dates and **Interpreted by** are in **More
  details**, where a date can also have a month and day. The dance's detail
  view and its Perform card show each year beside its names, such as
  *Pat Shaw (1951)* and *Interpreted by Cecil Sharp (1916)*; they show only
  the year of a date that has a month and day.
- **Type** — **Contra**, **English (ECD)**, or **Square**. It sets the icon on
  the dance's row in your collection and in Quick search, and what the **Type**
  filter finds. A new
  dance starts with your default type (see
  [Start new dances the way you work](#start-new-dances-the-way-you-work)); change
  it here for any one dance.
- **Formation** and **Formation detail** — the shape the dance is danced in, plus
  anything worth adding in words. An English dance offers English formations,
  such as duple minor, triple minor, three-couple longways and longways (a
  longways set of no set number of couples), with a
  **Starts improper** chip under them: tap it on for a dance that starts
  improper, and leave it off for one that starts proper. A square offers **Square**, **Circle** for a big-circle dance such
  as a running set, and **Other**. Changing a saved dance's type between
  contra and English keeps what its formation says: contra's **Improper** becomes **Duple minor** with **Starts
  improper** on, **Proper** becomes **Duple minor** with it off, a triplet or
  quadruplet becomes a three- or four-couple longways set, and a Becket
  becomes **Longways** with *Becket* at the start of its detail. Changing it
  back to contra maps those the other way. Any other formation is kept as it
  is, even one the new type's list doesn't have. For a new dance, and for a
  change to or from a square, a type whose list doesn't have the dance's
  formation starts the formation over: on **Duple minor** for English,
  **Improper** for contra, and **Square** for a square. A formation both lists
  have, such as triple minor or longways between contra and English or circle
  between English and square, is kept. Undo brings the old formation back.
- **More about the set** — on an English dance, a folded panel for what the
  formation's name doesn't say. Most dances need nothing here.
  - **Set size**: a number, or **As many as will**.
  - **Danced in**: **Couples**, **Trios** or **Single dancers**.
  - **Couples in a minor set**: 2, 3, 4, or **No minor sets** (not offered for
    a set of as many as will).
  - **Becket**, and which way it progresses. Choosing one starts **Formation
    detail** with the word *Becket*, and makes any set of couples in lines,
    such as a duple minor or a four-couple set, **Longways**. On a **Longways** set you can type the word there
    instead; on any other formation, typing it only adds a note.
  - **Couples that start improper**: tap **1s**, **2s** and so on. Choosing one
    turns **Starts improper** on. If the source says only "improper", choose
    none and leave the chip on.
  - **Finishing order**: the couples' numbers from the top after one time
    through, such as `3142`.

  If the set is too small for a couple you named, such as the 5s in a set of 4,
  the panel says so. You can still save the dance.

  **Formation** follows what you choose: a longways set of four is **Four-couple
  longways**, and one of eight is **Longways**. Wherever the app shows the
  formation it adds what the name leaves out, as in *Longways, 8 couples, 1s and
  3s improper*. Picking another **Formation** starts the panel over; Undo brings
  it back. To find dances by these, use the **More about the set**
  [filter](./collection.md#narrow-things-down-with-filters); the **Formation**
  filter finds a longways set of eight couples under **Longways**, and any set
  of trios or single dancers under **Other**.
- **Progression** — how the dance progresses, such as **Single**. It sits
  beside **Type** and **Formation** where there is room.
- **Rating** — your own star rating, with **Clear rating** to unset it. It
  sits beside the **Starts improper** and **Mixer** chips where there is room.
- **Mixer** — tap this chip on when the dance is a
  [mixer](./glossary.md#mixer): one where you change partners each time through.
  It's kept separate from the formation, because a mixer can be danced in many
  shapes and not every circle is a mixer.
- **Square fields** — a square dance shows more fields here:
  - **Kind of square**: **Main part** (the figure danced several times
    through), **Break**, or **Patter**.
  - **Free form**: turn this on for patter that follows no phrasing. The
    figures then get no phrase labels (A1, A2 and so on), nothing checks
    that they fill each phrase, the phrase structure is hidden, and the
    figure list shows only the total beats. Patter starts with it on and
    the other kinds with it off; you can change either. The phrase
    structure you had is kept for when you turn it off.
  - **Repeat order**: **Heads twice, then sides twice**, **Heads and sides
    alternating**, **Four times, everyone active**, or **Other**, which
    opens a field to describe it.
  - **New partner**: who each dancer ends with each time through, such as
    **Corner** or **Partners stay the same**. **Other** opens a field here
    too. **Mixer** still says whether partners change; this says to whom.
  - **Singing call**, for a **Main part** only: put the song under **Tunes**.

  The dance's page shows each one you've set. Another type of dance doesn't
  show them, but keeps the ones it has, so changing the type and back loses
  nothing.
- **Phrase structure** — a panel that folds to a summary of the structure:
  the labels its phrases get and the beats in all, such as *A1 A2 B1 B2 · 64
  beats*, or *Free form* for free-form patter. It starts folded; tap it to
  open it. If **Save** finds a mistake in one of its fields, it opens to show
  you. Every type of dance has the same fields in it: the rows, the **Meter**,
  and the phrase structure's own field under them; an English dance adds
  **Counted in** beside the **Meter**, and **Name the phrases**. Free-form
  patter shows only the **Meter**.
  Leave the field blank for the standard A1 A2 B1 B2, or write
  your own (the field suggests `6*8*2` as an example). The app checks that what you
  write is a valid structure, and uses it for the beat count above.
  The rows above the field show it too, one for each
  run of equal phrases: **Phrases** (how many), **Bars per phrase** and **Beats
  per bar**. `8*8*2` is one row, 8 phrases of 8 bars with 2 beats in a bar;
  `3*8*2 + 1*4*2` is two, three 8-bar phrases and then one of 4 bars; a slip
  jig has 3 beats in a bar. **Add row** adds another run, and **×** removes a
  row. A line under the rows lists the labels the phrases get and the beats in
  all: 8 phrases are labeled A1 A2 B1 B2 C1 C2 D1 D2, so a tune played twice
  carries on to C and D. For an English dance in several parts, write the tune
  once instead: see
  [An English dance in several parts](#an-english-dance-in-several-parts).
  Each number is 1 to 1000; while one is left empty or
  past that, the dance keeps its last valid structure, and **Save** saves that.
  The rows and the field show the same structure, so you can use either; a
  row with a number missing waits for it, and the structure stays as it was.
  While what you type in the field can't be read as a structure, or has phrase
  names (which only an English dance keeps), the rows stay as they were and are
  dimmed until it can. A dance that opens with a structure that can't be read
  shows no rows until it can.
- **Phrases** (English dances) — choose **Name the phrases**, under the rows,
  to give the tune's parts their own names instead; the named phrases then
  take the place of the rows and of the **Phrase structure** field: one row
  each for A, B and C, with its **Bars**, its **Beats per bar** and whether it plays **Once** or
  **Twice**, the repeat straight after it. A=4 played twice and B=8 played once
  labels the figures A1, A2 and B; A=4, B=4 and C=8 each once labels them A, B
  and C. A phrase's beats to the bar start as the dance's **Meter** gives them
  (a meter naming several meters gives each new phrase the first phrase's), and
  you can set each phrase's own, such as 3 for an A in 3/4 and 2 for a B in
  6/8: the dance is then counted in bars phrase by phrase, and each figure
  keeps its bars (see
  [English dances are timed in bars](#english-dances-are-timed-in-bars)).
  Changing the **Meter** to one that now states other beats to the bar sets
  every phrase to them, keeping each one's bars, but only while the phrases
  all have the same beats to the bar: phrases that differ are never rewritten
  from the Meter. A Meter that still states the same beats (a word added after
  `3/4`), or names two meters (`3/4 and 6/8`), leaves them as they are too.
  **Name the phrases** on a structure that differs keeps each part's own beats
  where its parts group into named phrases.
  Each phrase has 1 to 1000 bars and 1
  to 12 beats to the bar (12 is the most a meter can name); while one is left
  empty or past that, the dance keeps its last valid phrases, and **Save**
  saves those. That includes a phrase typed earlier with more than 12 beats to
  the bar: it shows the error and its text is kept until you set that phrase's
  beats (or change the **Meter** so that it states other beats, which sets
  every phrase's, as above).
  Remove every phrase to go back to unnamed phrases: the standard A1 A2 B1
  B2, counted in the dance's meter. While the
  phrases are unnamed, you can also type names into the **Phrase structure** field (`A:2*4*2 + B:1*8*2`);
  only an English dance can be saved with them.
  Printed cards, PDFs and copied text show named phrases the way English
  callers write them: A=4 played twice and B=8 once prints as
  `AAB (A 4 bars, B 8 bars)`, with your language's punctuation (in
  Japanese, `AAB（A 4小節、B 8小節）`).
- **Meter** and **Key** — the tune's written meter, such as `3/2`, and its key,
  such as `G minor`, in your own words. The **Meter** is in the **Phrase
  structure** panel, for every type of dance. The **Key** is for an English
  dance only, above the **Phrase structure** panel with **Tempo**; another
  type of dance doesn't show it, but keeps a key it already has (one it was
  imported with, or entered while it was an English dance), and saving
  doesn't clear it. The dance's detail view and its Perform card show them on
  one line, such as *Meter: 6/8 · Key: G minor*.
- **Barnes reference** — for an English dance only: where the tune is printed
  in the Barnes books, book and page in one line, such as `BIII p. 92`, or `NiB`
  when it is not in them. It sits right under the credits, across the whole
  panel. Changing a
  dance to another type clears it when you save. The dance's detail view shows it under
  **Barnes books**, and its Perform card as *Barnes: BIII p. 92*. It shows as you
  typed it, as the title does, everywhere, printed and shared cards included:
  **Auto-convert all discouraged terms** leaves it alone, so a tune named in
  it, such as *Ladies of London*, keeps its name. Like the title, it is a
  plain field: the editor does not strike discouraged words in it as you
  type.
- **Tempo** — for an English dance only: how fast the tune is played, in
  beats per minute, as a whole number from 30 to 300, such as `112`. The
  field takes digits only, and leaving it empty means the tempo is not
  stated. It sits beside **Key**, above the **Phrase structure** panel.
  Changing a dance to another type clears it when you save. The dance's detail view and its Perform card
  show it after the meter and key, such as *Meter: 3/2 · Key: G minor ·
  Tempo: 112 BPM*. It does not set the Perform metronome.
- **Counted in** — for an English dance only: how many beats a bar is counted
  in, when that differs from what the meter says, as a whole number from 1 to
  12. A dance written in 4/4 is often counted in 2: type `2`, and its bars hold
  two beats each. Leave it empty to count by the **Meter**. It sits beside
  **Meter**, in the **Phrase structure** panel, and works the same way: changing it sets the phrases and the
  figures' counts as a Meter edit does (see
  [When you change the Meter](#when-you-change-the-meter)). Where the phrases
  differ in beats to the bar (an A in 3/4 and a B in 6/8), each phrase counts
  its own bars, so the count has no effect there and is not shown. Changing a dance to
  another type clears it when you save. The dance's detail view and its Perform
  card show it after the meter where the two differ, such as
  *Meter: 4/4 · Counted in 2*.

### Notes

- **Calling notes** — how you call it, what to watch for.
- **Hook** — one line on why you would call this dance. Printed and shared
  dance cards can show it, and the dance's published sources, once you turn on
  **Hook** and **Sources** under
  [Settings ▸ Collection ▸ Shared dance fields](./settings.md#shared-dance-fields).
- **Walkthrough** — the step-by-step teach.

### Walkthrough

You can write the [walkthrough](./glossary.md#walkthrough) as free prose, or
build it from your figures.

Each figure can carry an **Add walkthrough step** description. For a recognized
figure with no reusable default, entering nonblank text and **leaving the field**
saves that first instruction to your snippet library, independently of saving
the dance. Once that write finishes, matching figures can reuse it even if you
discard the unsaved dance. Matching includes the figure's distinguishing
options: a partner swing and a neighbor swing have different defaults; changing
only the beat count does not make a different default. Custom text and unknown
figures keep their steps with the dance instead.

Two things follow from that:

- **Fill from snippets** assembles a walkthrough from the saved
  [snippets](./glossary.md#snippet) of the dance's figures. If it would
  overwrite something, the app asks first. If none of the figures has a snippet
  yet, it says so rather than emptying the field.
- If you edit a step so it no longer matches your saved snippet, leaving the
  field asks
  **Update your saved snippet?** — choose **Use everywhere** to update the default,
  or **Just this dance** to keep the change local. Dismissing the question also
  keeps it local. Unchanged text does not prompt; clearing the field removes
  the dance-specific wording, not the reusable default.

Your whole library of snippets lives at **Settings** ▸ **Dialect** ▸ **Dance
details & shorthands** ▸ **Walkthrough snippets**, where you can review and edit
them. Each snippet is shown in the dialect of its figure's dance form, so an
English figure's snippet reads in your English dialect. Editing one there
updates the default used everywhere.

### More details

**More details** expands to everything else a dance can carry:

| Field | Notes |
|---|---|
| **Other titles** | Other names the dance goes by, one per line; the dance page shows them under the title, and searching by **Title** finds them |
| **Level** and **Status** | How hard it is, and where it is in your workflow |
| **Mixed level** | For dances that span the difficulty scale |
| **Composed** / **Revised** | A year, optionally with a month and day; for an English dance, Composed is a year, up front beside the authors |
| **Interpreted by** / **Interpreted in** | Who reconstructed the dance from its original, and when; for an English dance, up front, with Interpreted in as a year beside the names |
| **Tags** | Your own labels |
| **Tunes** | Tunes you like with this dance |
| **Links** | A URL with an optional label, marked **Source**, **Video**, or **Other** |
| **Published sources** | Citations, with optional page and number |
| **Related dances** | Cross-references to other dances, each with an optional note. Pick the dance from the suggestions as you type (Enter picks the first). A row with text, a note or **Include in related-dance group** but no dance picked stops **Save** until you pick one or remove the row; a blank row is dropped |
| **Custom fields** | Any [custom fields](./glossary.md#custom-field) you have defined — see [Collection & search](./collection.md#make-your-own-fields) |

To tie a whole family of dances together — several variations of one dance, say —
turn on **Include in related-dance group** for the link. Every dance in the group
is then linked to every other one. Removing a group link breaks up that whole
group, while ordinary related-dance links are left alone.

If the editor spots wording it considers discouraged, it collects it under
**Warnings** with the term named. Nothing is blocked; it is there so you can
decide.

### Author and source details are shared

Choose to edit an author's details and you get **Author details** — name,
website, email, location, notes, and whether they are deceased. The dialog is
explicit about two things, and both matter:

- These details are **shared across every dance credited to that author**, so
  correcting a spelling here corrects it everywhere.
- If you rename an author to a name another author already has, the app offers
  to **merge** them into one, listing any details it would drop because the two
  disagree. **Keep editing** takes you back to what you typed. After a merge,
  every dance that credited either author credits the one that's left, this
  dance included, and **Undo** in the message at the bottom of the screen puts
  both back. The same merge is in **Settings ▸ Collection ▸ Dances ▸ Authors**;
  see [Settings](./settings.md#dances).
- **Email and location are private, and so is the deceased mark.** They are
  not included in anything you share or in [Device Sync](./device-sync.md).
  Your own [backup](./backup-portability.md) includes them. See
  [Share, print & export](./sharing.md#what-stays-private) for exactly what
  leaves the app.

**Source details** works the same way: a source's details are shared across every
dance that cites it, and editing them here updates the source everywhere it is
referenced. To combine two copies of the same source, use **Merge into…** in
**Settings ▸ Collection ▸ Dances ▸ Sources**; see
[Settings](./settings.md#dances).

## Undo, drafts, and saving

### Undo and redo

**Undo** and **Redo** sit in the editor's top bar.

<!-- keyboard -->

Each has a keyboard shortcut:

| Action | Linux / Windows | macOS |
|---|---|---|
| Undo | Ctrl-Z | Cmd-Z |
| Redo | Ctrl-Shift-Z or Ctrl-Y | Cmd-Shift-Z |

The tooltips on the Undo and Redo buttons show the shortcut for your platform.

<!-- /keyboard -->

Undoing every change back to the dance as you last saved it leaves nothing
unsaved: leaving the editor does not ask **Discard changes?**, and the
[draft](#your-work-is-kept-while-you-type) is cleared. Redo makes the change
unsaved again.

<!-- keyboard -->

### Figure keyboard shortcuts

With a keyboard attached, these work on the figure list in the dance editor:

| Action | Linux / Windows | macOS |
|---|---|---|
| Move the focused figure up or down | Alt-↑ / Alt-↓ | Option-↑ / Option-↓ |
| Commit the figure you are editing and open the next (or, from the last, do what **Add figure** does) | Ctrl-Enter | Cmd-Enter |

On a computer, Ctrl-S (Cmd-S on a Mac) saves the dance, as **Save** does, and
Ctrl-N (Cmd-N) starts a new dance. The
[Accessibility guide](./accessibility.md#using-the-keyboard) lists every
shortcut.

<!-- /keyboard -->

### Your work is kept while you type

The editor keeps a draft as you work. If the app closes before you save —
a crash, a flat battery, a phone that decides to reboot — the next time you open
that dance the app offers you the draft back:

> **Unsaved draft** — You have an unsaved draft for this dance. Would you like to
> restore it?

The prompt also says when the draft was saved. If the dance has changed since
then — a tag or rating set on several dances at once, a change from Device
Sync, or **Re-check unrecognized figures** — it says so:
restoring the draft puts back the dance as the draft has it, so those later
changes are replaced.

Choose **Restore** to pick up where you left off, or **Discard** to start from the
last saved version.

Some older drafts cannot distinguish an ordinary **roll away with a half
sashay** from a roll away where the **guiding dancer stays put**. For those
drafts, choose the intended movement for each numbered roll away before
**Restore** becomes available. A number such as **2.1** means the first figure
inside figure 2. No choice is preselected. **Cancel** leaves the editor and
keeps the original draft for later; **Discard** deletes it. New drafts record
the distinction, so they do not need this extra confirmation.

The draft is written about half a second after you stop typing, and at once
when you switch away from the app on a phone or tablet, or close it on a
computer. It holds your changes, but not text still in a figure's **Move** box
that you haven't pressed Enter on. Drafts stay on your device:
the app never uploads or shares them or puts them in an export, though your
[device's own backup](./backup-portability.md#your-devices-own-backup) can copy
them with the rest of the app's data.

If the app cannot write the draft — the device is out of storage space, for
example — a small cloud-with-a-slash icon appears in the top bar of the dance
editor and the program editor, and its tooltip says **Draft not saved — your
latest changes are not being kept yet**. Your
edits stay on screen and you can keep working, but nothing is being kept in
case the app closes. Free up space, or save the dance or program now. The icon
disappears by itself the next time a draft is written. The app also notes the
first such failure each time it runs in **Diagnostics** (by error type only,
never your text).

Each new dance keeps its own draft. If a new dance you never saved left one
behind, the next new dance you start offers it back by its title — *You have an
unsaved draft of another new dance* — so you can **Restore** it and carry on
with that dance, or **Discard** it and start fresh. A new dance you start from a
program slot is that slot's dance, so it does not offer one; the draft waits for
the next new dance you start from the collection.

A restored draft keeps the beat counts you typed by hand as typed, the same as
undo and redo do, and figure notes come back in the dialect you use now, even if
you changed dialects since the draft was saved.

### Leaving without saving

If you try to leave with unsaved changes, the app asks **Discard changes?** —
**Keep editing** (the highlighted button) returns you to the dance, and
**Discard** (in red) leaves it as it was last saved.

The editors for [figure shorthands](#figure-shorthands), custom themes,
[venues](./settings.md#venues) and [custom fields](./collection.md#make-your-own-fields)
ask the same question when you leave one with changes: by Back, the back arrow,
or a tap outside the venue or custom-field sheet. So does the
[Add figures from text](#add-several-figures-at-once) sheet while its box holds text,
and the import screen's [photo sheet](./imports.md#bring-in-a-dance-from-a-photo) once
its text has changed.
Those sheets do not close when swiped down, and their **Cancel** button closes
them without asking.

### Save and delete

**Save** writes the dance and returns you to where you came from; the change shows
in your collection straight away. If a save fails, the app says so and leaves your
work in the editor so you can try again.

**Delete dance** (in the top bar, on an existing dance; on a narrow screen, such as a
phone, it is under **More actions** ⋮, away from **Save**) removes the dance. As
everywhere else in the app, deletion is a soft delete with an **Undo** offered
right away (if you turned on **Confirm before delete** in
[Settings](./settings.md#accessibility), the app asks first) — see
[Delete a dance](./collection.md#delete-a-dance).

## Faster ways to enter figures

Once you are comfortable with the editor, these save typing: paste or photograph a
whole dance, let the app read more from each line you type, and teach it your own
shortcuts.

### Add several figures at once

To bring in a dance you have as text, from an email, a web page or a typed
document, open **Add figure** ▸ **Add figures from text…** under the figure
list. Type or paste the figures into the box, one figure per line:

```
A1 (8) Neighbor balance & swing
   (8) Long lines forward and back
A2 (8) Ladies chain
```

Each line is read as the **Move** box reads a whole line (see
[Free-text entry](#free-text-entry)), with your
[shorthands](#figure-shorthands), your dialect and what you have
[taught the app](#teach-the-app-your-own-wording). Blank lines are skipped, and so is a line that is only a phrase
label, such as an `A1` heading.
[Headings, comments and diagrams](./sharing.md#headings-comments-and-diagrams-in-text)
written as this app's text exports write them come in as what they are, and so
do a step's own phrase label in brackets, `[A3]`, and "not counted" beside its
count. In a
contra or square dance a phrase label such
as `A1` or `B2` at the start of a line is left out, so `A1 (8) Ladies chain`
reads as `(8) Ladies chain`. A `C1` or `C2` followed by "corner", as The
Caller's Box writes a corner dancer (`C2 corner allemande left 1`), is kept, so
the line reads as a corner dancer's figure.

In an English dance, a figure takes the label its line starts with, or the one
above it, where the app would show another: see
[A phrase label of your own](#a-phrase-label-of-your-own). A figure with no label
goes on under the last one, up to the next heading. A combination of your own
takes a label for its first figure only. `C1` or `C2` with only a
space after it may be a couple (`C1 cast off`), so unless your other labels show a
C part it stays in the figure's words. Write `C1:` for the phrase.

A contra dance copied from this app's own dance card in English,
whose lines read `A1  partner swing; cast down (8 beats)`, comes in as the
card meant it: the count is the line's, so two figures written on one line
share it, and a progression mark `¶` at the end is kept. That reading applies
to a line written the card's way (a phrase label, two spaces, and a count in
beats at the end) when it gives one figure for each part between the `;`s, or
one English figure for them all (`A1  fall back; face down (4 beats)`).
Any other line keeps the Move box's reading, where a count at the end of a `;`
line is the last figure's own. A line written the card's way, or a note under one,
is never [split at its counts](#several-figures-on-one-line): one with a count
inside a figure is a line the app couldn't read when it made the card, and it comes
back as that line.

In a contra dance, a line that only says which way the dancers face, such as
`Face partner`, is part of the figure on the line above it: how that figure ends,
or its note. The sheet marks it **Added to the figure above**. Where it can't join
that figure, it is kept as text, with the count it states or none: when nothing is
above it, when the line above is one the app doesn't recognize or has two things
happening at once, when it has a count of its own after anything but a walk up or
down the hall, or when it names two groups together (`Ones and threes face down`).
(Typed on its own in the Move box, `Face partner` is a figure, English's face.)

As you type, the sheet shows how many figures each line gives, or that it is a
heading, a comment or a diagram, and marks the lines it does not recognize. Those are still added, each as an
[unrecognized figure](#unrecognized-figure) that keeps its text, for you to
fix. **Add figures** adds them all as one step, so a single Undo takes them out
again. In a new dance they take [the places the stand stills hold](#fill-a-new-dance),
and otherwise they go at the end of the figure list. **Cancel** adds nothing. Nothing is
saved until you save the dance.

If some lines aren't recognized, the app then asks whether you want to
[choose their figures](#go-through-the-lines-that-werent-recognized).

While the box holds text, **Back** or a tap outside the sheet<!-- keyboard --> (or **Esc**)<!-- /keyboard --> asks
**Discard changes?** first, so a stray tap doesn't lose what you typed or
pasted. The sheet doesn't close when swiped down.

The sheet reads up to 200 lines and 20,000 characters at a time, and up to
2,000 characters on one line. Longer text is refused, and nothing from it is
added: add it in parts.

#### Read the figures from a picture

On iPhone, iPad, Mac and Windows, **From an image…** in the same sheet reads
the text of a picture you choose, such as a photo of an index card or a page
of a book, and puts it in the box in place of what is there. Check it and
correct it there: the lines are then read exactly as typed text is.

On iPhone and iPad, **From an image…** opens your photos, the same picker
other apps use to choose a photo: the app doesn't ask for access to your
photo library and receives only the picture you choose. A picture kept in the
Files app isn't offered there; open it in Files and save it to Photos first
(**Share** ▸ **Save Image**). A photo kept only in iCloud is downloaded by
iOS when you choose it, so it needs a connection; without one, the sheet says
the picture couldn't be read. On a Mac or Windows it opens the file picker.

- The picture is read **on your device**, by the text recognition built into
  iOS, macOS and Windows. Nothing is sent anywhere, and nothing is downloaded
  to read it.
- **The picture is not kept.** It is read once and let go; only the text
  reaches the sheet. Nothing about the picture is saved with the dance, synced
  or backed up. A copy the picker makes for the app is deleted once read.
- It reads the app's language and English. Where the device can't read the
  app's language (some languages, such as Japanese, need a newer iOS or
  macOS, and some aren't offered at all), the sheet says so and reads
  English. Windows reads one language at a time: the app's language when its
  language pack is installed in Windows Settings, otherwise English. The app
  never installs one. If neither is installed, **From an image…** stays off
  and the sheet says why.
- On Windows, HEIC photos (the format iPhones save in) can be read only once
  the HEIF and HEVC extensions from the Microsoft Store are installed;
  otherwise the sheet says the device can't open it. A JPEG or PNG always
  works.
- A picture over 25 MB, or over 10,000 pixels on a side or 50 million pixels
  in all, is refused before anything is read. Crop it or choose a smaller one.
  On iPhone and iPad a photo from your library is first scaled down to at most
  4,096 pixels on its longer side, as a photo taken with **Take a photo** is,
  so it is not refused for its size in pixels.
- Typed text reads best. Handwriting may come out wrong, so check each line.

On iPhone and iPad, **Take a photo** beside it opens the camera instead, so
you can photograph the card without leaving the app. The first time, the
system asks whether the app may use the camera; it uses it only when you tap
**Take a photo**. The photo is read the same way and is **not kept**: it is
deleted as soon as its text has been read, or straight away if reading fails,
and it is never added to your photo library. If you said no to the camera, you
can turn it on again in the Settings app, under **Caller's Compendium**.

**From an image…** isn't offered on Android or Linux, and **Take a photo** is
only on iPhone and iPad: you can still type or paste the figures.

To bring in a whole new dance from a photo, with its title and details, see
[Bring in a dance from a photo](./imports.md#bring-in-a-dance-from-a-photo).

### Free-text entry

Free-text entry lets you type a whole figure line the way you would write it on
a card, instead of picking one move at a time. Type `neighbor balance & swing`
and you get one figure, a swing with a balance; type `16 circle left 3/4` and you
get a sixteen-beat circle left three-quarters.

Type the line into a figure's **Move** box, whether you have just added the figure
or it is [already in the dance](#change-a-figure-by-typing-over-it), and press
Enter:

- Text that is exactly a move's name is taken as that move. Any other text is read
  as a line.
  [How the Move box chooses](#how-the-move-box-chooses) has the details.
- The figure becomes what the line reads as. A line can read as several figures,
  which all go in that figure's place. (A screen reader announces how many.)
- Your [figure shorthands](#figure-shorthands) work.

A line that states no count starts with the figure's usual beats, and they
follow the figure if you change its options. Your
[Move defaults](#start-new-dances-the-way-you-work) apply as they do when you
pick the move, but only to what the line leaves out: with a Move default of a
full hey, `hey` gives a full hey and `half hey` still a half hey.

A line the dance's own type can't read is tried as another type's figures:
`siding` or `set and turn single` typed in a contra dance gives the English
figures, and the row says so, as in "siding · English (ECD)"; `star
through` in an English dance gives the contra one; `California twirl` in a
square dance gives the contra one. A contra dance tries English and then
square calls, an English dance contra and then square calls (`grand
square` in either gives the square call), and a square dance contra and
then English. That happens only when the whole line reads as that type's
figures and the dance's own type has no figure like any of them. In a
contra or square dance, a line where two things happen at once (`||` or
`while`) has each side tried on its own the same way: `Men allemande left 1/2 || Women turn single right` in a contra
dance gives contra's allemande beside the English turn single. A line
neither side of which the app can read stays one line of text. In a contra dance, a
side that only says which way its dancers face (`Men face down`) stays as you
wrote it. A line the dance's own
type reads keeps that reading: `lead up` in a contra dance is contra's up the
hall, not the English lead.

Anything the app can't read is kept as an
[unrecognized figure](#unrecognized-figure) rather than dropped, and its row
[asks which figure you meant](#teach-the-app-your-own-wording). In a square
dance, a line that is just a square call's name gives that call: `swing`,
`grand square`, `allemande left`, or your dialect's name for one, with or
without a count (`allemande left (8)`). The app reads two lines that say
more as a square call, in a dance of any type. `Sweep a quarter` followed by
the explanation The Caller's Box gives it (`Sweep a quarter: With partner,
shift clockwise 1/4 around group of four`) gives sweep a quarter with the
explanation as its note. So does its broken circle a quarter round (`Broken
circle left 1/4 (women draw neighbor clockwise 1/4)`), with the direction and
the words in brackets as the note. Any other line that says more than the name
is tried as contra and then English figures, as above, and kept as you
typed it when neither reads it or what they read is a figure squares have
one of their own for. So `ones swing` and `heads promenade halfway` stay as you typed
them, as squares have a swing and a promenade, and `neighbors cross` gives
the English cross.

#### What a line can say

In a contra or square dance, any move's own name typed on its own works,
whatever your dialect: in a contra dance, `hey`, `mad robin`, `contra corners`,
`give & take` (or `give and take`, `give-and-take`), in capitals or not, with or
without a full stop, comma or exclamation mark after it (`hey.`). Most English
figures' names work the same way in an English dance; a hand turn needs its hand
(`right hand turn`) and a face its direction (`face up`). Your dialect's own
name for a move works too. A name on its own gives the figure with its usual
options, which you can then change.

**Who dances.** Put `ones`, `twos`, `threes`, `fours`, `partners`, `neighbors`,
`everyone`, `role1s`, `role2s` (or the singular `partner` or `neighbor`), or any
other dancers the way the figure list names them, in front of a move that takes
dancers: `neighbor pass by`, `ones arch and dive`, `third corners gate`. Dancers
can be named as `prev neighbor swing`, `second neighbor swing` (your next
neighbors; `next neighbor` reads too), `third partner allemande left once`,
`second shadow balance`, `same roles dosido once`, `centers two hand turn once`,
or in your dialect's role words, `first lark two hand turn once` and
`next larks swing` (the larks among your next neighbors). A move that doesn't
take dancers that way (`hey`, `slice`), or a word the app doesn't know in the
dancer's place, keeps the line as an unrecognized figure.

**Common phrasings.** The app reads `N swing`, `neighbors balance and swing`,
`half hey, ladies start by the right`, `1/4 hey, partner start right shoulder`,
`allemande left 1 1/2 with neighbor`, `hey for four`, `half hey`, `full hey`,
`turn as a couple`, and turn amounts in words (`allemande right once and a
half`) or in brackets (`do si do (1 1/2)`). `hey for four` (or `hey for 4`) is a
full hey, 16 beats, unless you give it a count of 8, as in `(8) hey for four`,
which makes it a half hey. `hey for 3` is the hey for three, as `hey for three`
is.

**Ricochets.** A ricochet that names the dancers becomes part of the hey, as in
`half hey, ladies start by the right, gents ricochet`. In a full hey those dancers
meet twice, so say when: `gents ricochet second time`, or `both times`. Without that,
or without the dancers (`with a ricochet`), the app can't tell what you mean.

**Older role words** such as `ravens` are read by what they mean (`ravens chain`
is the same as `robins chain`), unless your own role terms use that word, in
which case it means your role.

**Caller's Companion wording.** Lines written the way Caller's Companion writes
them are read as one figure each: `Circle L`, `Neighbor alle R 1.5` and `R&L` (a
right and left through); `New Neighbor swing` (your next neighbors) and `Corner
allemande left` (your first corners); `Ring balance, spin to the right` (a
petronella with its balance); `Balance wave and slide to the right` (a Rory
O'More with its balance); `Wave balance, circulate (Larks cross)` (a box
circulate with its balance, the Larks crossing); `Partner R-hand balance,
square through 2`; and `make short waves`.

**A note after the figure.** When the app reads the start of a line as a
figure, the rest of the line becomes that figure's note (`neighbors swing
slowly` is a swing with the note "slowly"). That happens only when the rest
can't change what the figure is. If the rest is `and back`, a bare number
(`neighbors swing 16`), a turn amount in figures or words (`petronella twice`,
`petronella two times`, `circle left 3/4 and pass through`, `allemande left
three quarters`), or another move after a comma, `and` or `then` (`partners
balance and swing, end facing down`), the whole line is kept as an unrecognized
figure, marked unparsed. Otherwise you would get a figure with the wrong beats
or turn, with the rest hidden in its note. Use the leading `16 neighbors swing`
form to set the beats. Words or codes in brackets that the app doesn't
read are kept as the note too: `cross trails (PR, NL)` has the note "PR, NL".

#### English figures on a line

In an English country dance, the line is read as English figures first (`1st
corners set and turn single`, `Partner R shoulder round`, `circle left half
way`). Only a line English can't read is tried as another type's figures, as
[above](#free-text-entry); anything still not read exactly is kept as you typed
it. It reads callers' shorthand too:

- The words the app writes before a figure are read: `a circular hey`,
  `ones dance a slow circular hey`, `ones dance 3 changes of rights and lefts`,
  `ones dance a right and left through`. An "a" is read before a circular
  hey, mad robin, grand chain, right and left through and the other named
  figures (`a mad robin`), but not before a movement such as a set or a cross
  (`a set` stays as you typed it). The words the app writes after a figure,
  such as who a circular hey starts with or `, with hands` after a right and
  left through, are not all read yet; a line with one stays as you typed it.
- `P` and `N` are partner and neighbor.
- `trade` is change places: `First corners trade by right`, or `trade by right
  shoulder` (either way the dancers pass by the right).
- `Pass P by L` passes partner by the left shoulder, and `Ones pass P by R` is
  the ones changing places by the right.
- `All Partner Set` and `Ones Partner Set` are partners and the ones setting;
  `Partner Set R & L` sets right first.
- `1s cross and go below` is a change of places by the right (or by the side an
  aside such as `(take left hands)` names) and a cast down one place. In `cross
  and go outside below the twos who move up`, the words after "go" are kept as
  its note.
- In rights and lefts or a circular hey that says how many changes, a matching
  list of passes in brackets, as in `4 changes of rights and lefts (PR, NL, PR,
  NL)` (partner right, neighbor left), names who it starts with and its first
  side. Without the count, or when the two differ, the passes are kept as its
  note. `lefts and rights` starts by the left.
- `M` and `W` are men and women, and `M1`, `W2` or `1M` one couple's man or
  woman. `RHT` and `LHT` are right- and left-hand turns, `RHA` and `LHA` right-
  and left-hand stars, `Rsh` and `Lsh` (or `R-sh`) the right and left shoulder,
  `ptr` and `nbr` partner and neighbor, and `R-file` and `L-file` the right and
  left file.
- `Heads` are the head couples (`Heads forward and back`), and `Head men`,
  `Head man` or `Side larks` the head or side dancers by role (`Head men
  cross`). `Head man and lady` is the head man and the head lady.
- `End men` and `Middle ladies` are the end or middle dancers by role (`End
  men cross`, `Set to the middle ladies`).
- The plural `leads` and `follows` are the roles wherever dancers are named
  (`Leads cross`, `Head leads cross`, `Set to the follows`), whatever role
  words you use. `Side lady` on its own is still the ladies siding.
- `the` before dancers changes nothing: `3s gate the 2s`.
- `Everyone siding with neighbor` is neighbors siding.
- `circle 6-hands to the right once round` and `hands six halfway` say the
  size of the circle.
- `slip down and back` is slipping down the set and back; `slipping circle
  left` is a circle in slipping step.
- `lead down the middle and back` is a lead down and a lead back, `ladies
  chain and back` a chain and a chain back to place, and `corners balance
  forward and back` one balance forward.
- Mirror figures: `mirror gypsy` and `partners mirror shoulder round` are a
  shoulder round by opposite shoulders, and `mirror siding`, `mirror back to
  back`, `mirror arm` and `neighbors mirror turn` (a hand turn) work the same
  way. `partners shoulder round, men by the right, women by the left` is one
  too, as is the same for a siding or back to back, and which role takes
  which shoulder is kept as its note, in your role words. `turn single away from partner`
  and `turn single toward partner` turn relative to your partner, and so does
  `partners turn single away from each other`.
- Where a figure ends can follow it: `turn single, ending in original
  places`, `cross and end in progressed places`.

Several sentences on a line are one figure made of those figures in order,
under the line's count: `Partners set. Turn single right.` is a set and a turn
single. A sentence takes no dancers from the one before it. (Parts split by `;`
are still a figure each, except a part that is only a facing, below.) A line with a `:` is kept as
you typed it, because a `:` usually follows a name or a heading.
`1s cross as 2s cast up as 3s set` is three groups dancing at once, and so is
`As 1s cast down, 2s lead up` for two.

A detail a figure has no option for is kept as its note: `turn single right
forward` is a turn single with the note "forward", and `Second corners cast
partner follow` a cast with the note "partner follow".

In English country dances, the way dancers face at the end of a movement can
follow it: `and face up`, `and face partner`, `end facing first corners` or
`ending facing out` (`turn single right face P` ends facing partners). A
movement with no end facing of its own, such as a set, takes `and face ...`
as a step of its own, so `Partners set and face partner` is a set, then a
face. `All face up` and `Turn to face partner` are a face step too. After a
`;`, a facing on its own belongs to the figure before it: `Fall back; face
down` is a fall back that ends facing down, and `Go forward; face partner` has
the note "face partner". It is a face step if it says who faces (`Ones lead up;
all face up`) or has its own count (`Fall back; face down (4)`). Words the
app can't name (`and face the music`) leave the line as you typed it; you
can pick "custom" in the figure's editor and type them there. A turn single
saved by an earlier version with the note "end facing partners" or "end
facing neighbors" is given that end facing instead, once, when the app
opens. A circle or star "half way"
counts places from the dance's formation: two in a duple minor and three in a
triple minor.

#### Counts, beats and bars on a line

A count can go at the start or the end, bare or in brackets: `16 circle left`,
`(16) circle left`, `[16] circle left`, `circle left (16)` or `circle left
[16]`. Any of these can say `beats`: `neighbor swing (16 beats)`, `neighbor swing
16 beats` or `16 beats neighbor swing`.

- **A count in bars** (`circle left 4 bars`, `circle left (4 bars)`, `4 bars
  circle left`) is kept as a note on the figure ("4 bars"), and the rest of the
  line is read as usual, because how many beats a bar holds depends on the
  dance's music. The figure keeps the beats it has when you pick it from the
  list. (An English line that starts with a bar range is different; see below.)
- **A count is never dropped.** The same count given twice is read once. If the
  line states one the app can't use (a second count for the same figure that
  differs), the line is kept whole as an unrecognized figure, and the count you
  gave is also its beats. A line with a count for each of
  [several figures](#several-figures-on-one-line) is read as those figures.
- **Too long to be beats.** A count of five digits or more (`circle left 10000
  beats`, `(10000) circle left`) is not used as one. The figure takes the beats
  it has when you pick it from the list, and the number is kept in its note
  (`10000 beats`). A shorter count that is more than the 64 beats a figure can
  take (`circle left (100)`) keeps the whole line as an unrecognized figure.

If the rest of the line isn't read as a figure, the whole line is kept as an
unrecognized figure, as you typed it, count included.

**Bar ranges in English dances.** A line that starts with a bar range (`1-4
partners set and turn single`, `(5-8) circle left`, `A1 1-8 lead up`) counts
those bars by the dance's **Meter**: `1-4` is 8 beats in 2/2 and 12 in 3/2 or
3/4. A dance **Counted in** a number of beats counts that many instead (`1-4`
is 8 beats in a 4/4 dance counted in 2). With neither, a bar counts the beats
of the phrase structure, as the **Bars** field does.

- Where the phrase structure's phrases differ in beats per bar (`A:2*4*3 +
  B:1*8*2`, an A in 3/4 and a B in 6/8), the Meter doesn't decide it: each bar
  is as long as the phrase it falls in, and the bars count from where the line
  is placed in the dance. The numbers you type give how many bars, not where
  they sit. In that example `1-4` placed first is 12 beats, and `9-12` placed
  after the two A phrases is 8. A line that runs across the change counts each
  bar by its own phrase.
- The bars are the count. A line that also states a count in beats (`1-4 (6)
  circle left`) is kept as you typed it, with the bars' count, so you can see
  the two disagree and fix whichever is wrong.
- A line with several bar ranges (`(5-8) circle left (9-12) circle right`) is
  kept as you typed it too, counted across all of them (or by its first range,
  past 64 beats). Type each figure on its own line to have them read.

#### Several figures on one line

A `;` between figures makes a list, and each part is read as its own figure:
`circle left 3/4; turn alone` gives two figures, in order. (A part that is only
a facing, such as `; face down`, belongs to the figure before it.) A count stays
with the part it follows: `circle left (8); turn alone` gives the circle 8 beats, and
`circle left; turn alone (4)` gives the turn 4. In a contra dance, when a line
has two parts and only the second isn't a figure, it can become the first
figure's note, as words after a figure do (see
[What a line can say](#what-a-line-can-say)): `circle left; smile` is a circle
with the note "smile". Otherwise, if any part can't be read as a figure, or a
count can't be matched to a figure (a part that became a note on the one before
it), the whole line is kept as one unrecognized figure instead.

A `||` makes its two sides a [meanwhile](./glossary.md#meanwhile) when the app
can read at least one of them:
`circle left || neighbor swing` gives one meanwhile group whose sides are the
circle and the swing. A count in brackets after a side is that side's own, and
the group's leads the line: `(16) circle left (4) || neighbor swing (8)` is 4
beats beside 8, in a group of 16. With none in front, the line's last count is
the group's.

A count for each figure separates them too, with every count before its figure
or every one after it: `partner do si do (8) partner swing (8)` and `(8) partner
do si do (8) partner swing` are both two figures. In a contra dance, a balance
joins the move after it, with both counts: `neighbor balance (4) neighbor swing
(12)` is a balance and swing in 16 beats. The line isn't split when:

- one of them can't be read as a figure in full, such as `partner swing (face
  across) (8) circle left (8)`: the words left over may matter to the next one;
- one of them has no count of its own, even with a `;` beside it: `neighbor swing
  (8), circle left, partner swing (8)`, `circle left; partner do si do (8) partner
  swing (8)`, `(8) circle left; star left (8) partner swing`;
- a word or sign beside a count may say that they aren't danced one after the
  other: `ones swing (8) while twos circle left (8)`, `partner swing (8) / neighbor
  swing (8)`;
- a number may be something else, such as the 3 in `circle left (3) partner swing
  (8)`, which may be places, or the 4 in `half hey (4) partner swing (12)`, which
  may be how many dance it;
- the first or last count may be for the whole line: `(16) partner promenade (8)
  ladies chain`;
- three or more counts only rise and don't add up to 16, as if you counted on
  through the line: `circle left (8) star left (16) partner swing (24)`;
- only the last count says `beats`: `partner do si do (12) partner swing (8 beats)`.
  The app's own dance card writes a line it couldn't read so, with the count of
  its first figure at the end;
- a figure may be danced by, or with, dancers you name with another one: `women
  set (4), turn single (4)`, `neighbor do si do (8) swing (8)`, `men chain (8),
  chain (8)`, `men roll away (4) neighbor swing (12)`, `women balance (4) swing
  (12)`. Say who dances each figure, and with whom: `women star right (8) everyone
  star left (8)`;
- a balance after another figure doesn't say whose it is: `pass the ocean (4) balance
  (4) neighbor swing (8)`;
- one of them is a shorthand for a compound or for a figure you made. Put a `;`
  between the figures instead.

Lines in a square dance aren't split this way.

Pasting several lines into the box keeps them as one line, with a space where
each line break was. To add several lines at once, one figure each, use
[Add several figures at once](#add-several-figures-at-once).

#### Change a figure by typing over it

The same reading works on a figure already in the dance. Open it, type a line
into its **Move** box over what is there, and press Enter. If the line is
more than the name of a move, it is read the same way and the figure is replaced
by what you typed, in its place. A line that reads as several figures replaces
the one figure with all of them.

The figure's note, its walkthrough step and its progression mark are kept, as they
are when you pick a new move: the note and the step go on the first of the new
figures (after any note you typed with the line), and the progression mark on the
last. If the figure came from a line you typed since you opened or last saved the
dance, and the app kept some of that line's words as a note, those words go and
the rest of the note stays. Typing a move's name and choosing it works as usual.

Inside a [group](#group-figures), text typed into a figure's **Move** box that
isn't a move's name is kept as an unrecognized figure holding your text.

#### Teach the app your own wording

When you type a line the app can't read, its row says **This line wasn't
recognized** and has two buttons:

- **Create a rule** opens a screen with the same name. Define the figure or
  figures the line describes, choosing each by the name of its move, and select
  **Save**. They take the line's place, and the app saves the rule. A count in
  the line, such as `(12)`, goes to the figure.
- **Keep as text** leaves the line as it is, an
  [unrecognized figure](#unrecognized-figure) with your text.

The app then reads that line without asking, and lines like it. Once you have
said what `robins half hey right` means, it also reads `larks full hey left`, and
`robins half hey right, larks ricochet`.
Before you save, the screen says which words of the line can change. Turn on
**Match this exact line only** if lines like it shouldn't be read the same way.

If other lines in the dance still wait for an answer and yours lets the app read
them, they are read too. **Undo** takes that back first, and then your answer.
A line whose answer you undo asks again.

Sometimes a line is close to one you have explained but leaves something open:
`half hey left` doesn't say who starts. The row then says **This line has a
possible match**. **Review match** opens the same screen with the match filled in,
and names what the line doesn't state. Saving it creates a rule for that line too,
whether you changed the match or not.

- A line the app reads by itself keeps its reading, unless you
  [correct it](#see-why-a-line-was-read-that-way) or one like it. If your
  correction leaves something open for the similar line, the app's own reading
  stays there. One of your
  [shorthands](#figure-shorthands) always keeps the meaning you gave it, as a line
  or as one figure of it. Only a rule for the whole line comes before a shorthand
  in it.
- When a line in a contra dance is for figures danced at the same time, such as
  `larks zork while robins swing`, and the app reads only some of its sides, the row
  asks about each of the others by itself: **"larks zork" wasn't recognized**. The
  rule you create is for that side, and is used when you type it as a line too. If
  you choose several figures, they become a [sequence](#group-figures) on that side;
  a meanwhile group can't be one. When the app reads no side, it asks about the
  whole line.
- [Your own figures](#your-own-figures) can't be chosen as an answer. To type one
  of them, [give it a shorthand](#shorthands-for-your-own-figures).
- The figures of a rule are read back as you chose them. Your
  [Move defaults](#start-new-dances-the-way-you-work) don't fill in what you left
  out. Mark a progression in the dance itself; a rule doesn't keep one.
- What you explain in a contra dance is used for contra dances only, and the same
  goes for the other types.
- In an English dance, a line that starts with its bars, such as `1-4`, is asked
  about again when the bars differ. Its figures last those bars, so they have more
  beats in a dance with more beats to the bar. A count at the end, such as `(8)`,
  can differ.
- Lines already in your dances don't change. To read them with your rules,
  [re-check them](#fix-figures-an-import-could-not-read).
- Dances you [import](./imports.md#read-an-import-with-your-rules) from your own files
  are read with your rules too. Dances from ContraDB and The Caller's Box aren't.
- The app keeps up to 1,000 learned figures. Each line you explain counts as one,
  even if it stands for several figures, but one that only adds a few words to
  another [counts with it](#review-your-learned-figures), up to 2,000 lines in all.
  After that the app still puts your answer
  in the dance, and says that it couldn't save the line. You can
  [delete some](#review-your-learned-figures) to make room. A correction of a line
  that was read is always remembered.
- What you have taught the app is in your
  [backups](./backup-portability.md) and syncs with
  [Device Sync](./device-sync.md). It is never in a dance or program you share.

#### Go through the lines that weren't recognized

When you [add several figures at once](#add-several-figures-at-once), or
[import your own files](./imports.md#read-an-import-with-your-rules), and some of the
lines aren't recognized, the app asks whether you want to choose figures for them:

- **Not now** keeps them as text.
- **Review lines** opens **Unrecognized figures**, which lists each different line
  once, the most frequent first.

Select a line to choose its figure, as for a line you type. The app saves a rule for
it, and any other line it can now read leaves the list too. You don't have to do
them all: select **Done** when you have had enough, and the rest stay as text.

The figures you choose take the place of their lines when you close the list. In the
dance editor that is a step of its own, so one **Undo** brings the text back. The rules
you saved stay.

#### See why a line was read that way

A figure the app read from a line you typed or
[added from text](#add-several-figures-at-once) has a **Why this figure was chosen**
button (an *i* in a circle) on its row, next to its ⋮ menu. Rest the pointer on it
to see whether the line matched the app's built-in rules or a rule you saved. Select
it to see what each word was taken for, where the app can tell, and which words it
can't match with anything in the figure. If you change the figure on its row, the button says so.

If the figure is wrong, select **Correct…**. The **Create a rule** screen opens with
the figure as it is now. (It is called **Edit rule** when you have explained this
line before.) Change the figure and select **Save**. The new figure takes the old
one's place, and the app reads that line, and lines like it, your way from then on.
If the line became several figures, you correct them together. One that you have deleted
or put in a group since isn't among them: add it again before you save, or the rule
leaves it out. What you had added
to a figure's note stays in the dance, and isn't part of what you teach the app. The
same goes for its walkthrough step, and for wording you wrote for it unless you
choose another move.

The button is there until you save the dance or leave the editor. A line that uses
one of your [shorthands](#figure-shorthands) has none, unless a rule for the whole
line comes before the shorthand. Nor has a figure added from text that the next line
added a facing to (`face partner`).

#### Review your learned figures

**Settings ▸ Dialect ▸ Dance details & shorthands ▸ Learned figures** lists every
line you have created a rule for, the latest first, with the figures it stands for.

- A line that is another with up to six words added in one place, and means the same
  kind of figure, is shown under it with just those words, as in **+ with a
  ricochet**. You can change or delete each by itself.
- To change a rule, or whether **Match this exact line only** is on, select it. The
  **Edit rule** screen opens.
- To delete a rule, open its ⋮ menu and select **Delete**. The app no longer reads
  that line, or lines like it, the way you said. If that changes how other lines are
  read, or the app would then read the line as another figure, it says so and asks
  first. **Undo** brings the rule back.
- **Learned abbreviations** lists the short words the app has worked out from your
  rules, such as `swg` for `swing`, and which lines each came from. To correct one,
  edit or delete those rules.

Dances you already have stay as they are when you change or delete a rule here.

The app keeps up to 1,000 rules. A line shown under another doesn't count, so you can
still add those, until there are 2,000 lines in all. At the limit of 1,000 it can't save a rule for another line
until you delete one here, with any shown under it: deleting only a line shown under
another makes no room, and if you delete only the line at the top, those under it
count by themselves. At 2,000 lines it can't save any other line until there are
fewer, but there every line you delete counts. If you correct how a line was read, it still remembers
that.

From 900 rules or 1,800 lines on, the screen offers to **Review unused**: the rules that no line has
used since you created them, or for over a year, the longest unused first. When you are
nearer to the limit of lines than to the limit of rules, it also lists unused lines of rules
whose other lines are in use. Select the
ones you no longer need, then **Delete**. The app never deletes a rule by itself. A rule
counts as used when it reads a line you type, paste, import or re-check.

#### Keep words in brackets as a note

Lines often end in a remark, as in `neighbor zork (to a new neighbor)`. When the app
knows a line only without its remark, it asks, since a remark can change the figure,
as `(no balance)` does. If yours seldom do, you can have such words kept as the
figure's note without being asked:

- When you create a rule for a line that ends in words in brackets, select **Always
  keep words in brackets as a note**. The app does so from then on.
- Or turn on **Keep words in brackets as a note** in **Learned figures**. Turn it off
  there to be asked again.

While this is on, a figure you choose for such a line gets the words as its note. If
you leave them there, the rule also covers the line without them, and with others in
their place, where the app can't read it by itself. If a remark does change the
figure, choose the figure it makes and remove the note.

Words in brackets that have a count or an amount, such as `(12 beats)` or
`(left 1 1/2)`, aren't covered: that is part of the figure, so the app still asks about
a line that it can't read with them.

### Figure shorthands

If you type the same run of figures over and over, teach it to the app once as
a [shorthand](./glossary.md#shorthand): a short token, such as `pbs`, that adds
the figures it stands for.

1. Open **Settings ▸ Dialect ▸ Dance details & shorthands ▸ Figure shorthands**.
2. Choose **New shorthand**.
3. In **Shorthand**, type the exact line (or the exact part of a `;` list) you
   will type. It is matched without regard to capitals, so `NBS` and `nbs` are
   the same shorthand, and punctuation after it (`nbs,`) makes no difference. It
   can be up to 64 characters long.
4. Under **Expands to**, add the figure or figures it inserts, in order, up to
   64 figures. You build them as you build a figure in a dance, with
   the same options and the same checks, except that a whole figure line typed
   here is not read: it is kept as an unrecognized figure.
5. Save the shorthand.

Now type the token on its own in a figure's **Move** box, a new figure's or one
already in the dance, and press Enter: the figures it stands for take that
figure's place.

Each shorthand has to be unique, and the app tells you if you reuse a token that
is already taken. Shorthands are matched before the app tries to read a line as
a figure, so a shorthand named for something the app already understands, such
as `swing`, replaces that reading when you type it. (Typing `swing` over a figure
that is a swing already changes nothing.) The editor warns you when your shorthand
is such a word, but still lets you save it.

The app keeps up to 500 of these shorthands; once you have that many, **New
shorthand** tells you so, and you can add another after deleting one. Deleting a
shorthand offers **Undo**, which puts it back where it was unless you have given
its token to another shorthand since.

#### Counts and lists with shorthands

- `16 pbs` and `pbs (16)` add the shorthand with 16 beats. The count is applied
  when the shorthand is a single figure. A shorthand for several figures is
  added exactly as saved and the count is ignored, since there is no one figure
  to give it to.
- A token that includes a number, such as `3 swings`, is matched as typed,
  before any count is looked for.
- A count follows the same rules as on any figure line: more than the 64 beats a
  figure can take (`pbs (100)`) keeps the whole line as an unrecognized figure,
  and a count of five digits or more (`pbs (10000)`) is kept in the figure's
  note, with the beats the shorthand was saved with.
- `pbs; ladies chain` adds the shorthand's figures, then the next figure. Each
  part can have its own count, and shorthands of any kind can be mixed with
  ordinary figures. A list can have at most 64 parts.
- It is all or nothing: if one part is neither a shorthand that can be used nor
  a figure the app understands, the whole line is added as one unrecognized
  figure instead.

#### Shorthands for your own figures

With [Custom Figures](./custom-figures.md) on, the **Figure shorthands** screen
also lists **Shorthands for your own figures**.

1. Choose **New shorthand for one of your figures**.
2. Type the shorthand.
3. Pick one of [your own figures](#your-own-figures): a combination or a new
   figure.
4. Choose the value for each of its parameters, and for a new figure its beats
   too (left as they are, they follow the figure's own default beats).

Typing that shorthand adds a row for your figure with those values, as if you
had picked it. Its token is unique among all your shorthands, of every kind.

- `16 zm` and `zm (16)` add a new figure with 16 beats, in place of the beats
  the shorthand was saved with; a count over 64 keeps the line as an
  unrecognized figure. A count typed with a combination is ignored: it is added
  with the beats it was saved with.
- A shorthand for a plain figure with the same token as the one left after the
  count is taken off wins.
- In a `;` list (`zm; ladies chain`, `16 zm; ladies chain`) a combination is one
  row and counts as one part, however many figures it holds.

If its figure has been deleted, or changed so that it no longer accepts the
values, the shorthand says so, and typing it is read as an ordinary line.
Turning Custom Figures off hides these shorthands and stops them working; it
doesn't delete them. Shorthands for combinations and shorthands for new figures
each keep up to 500 of their own, separate from the 500 figure shorthands.

## Group figures

Some lines in a dance are more than one figure: two things at once, a figure and
how it is danced, or a run of figures called as one line. Groups hold them.

### Meanwhile figures

Some dances have two things happening at once — the ones on the ends do one
thing while the middles do another. Choose **Group with next as meanwhile** and
the two figures become a [meanwhile](./glossary.md#meanwhile) group, labeled
with how many sides it has and sharing one set of beats. Until you type a count
for the group, its beats follow its sides: the longest side's, since the sides
are danced at the same time. A modifier group follows its **Core**, and a
sequence adds up its figures (see
[Sequence figures](#sequence-figures)), unless an English sequence states its
own **Bars for all** (see
[English dances are timed in bars](#english-dances-are-timed-in-bars)) or a
square's states its own **Beats for all** (see
[One count for a square's calls](#one-count-for-a-squares-calls)). This holds however the group was made:
grouped, added from the **Add** menu, typed with `||` or `while`, or in a
shorthand.

You can also choose **Add meanwhile** from the list's **Add** menu to create the
group first. It starts with your **Meanwhile defaults** (see
[Start new dances the way you work](#start-new-dances-the-way-you-work)), or two
stand-still sides if you have not set any. If you have cleared those defaults
you get two blank sides, and a single default side is paired with one blank
one. The group is saved with the dance once at least two of its sides are
filled in; until then it is not counted in the **Total** (see
[Keep an eye on the beats](#keep-an-eye-on-the-beats)).

Inside the group, each side is labeled **Side 1**, **Side 2**, and so on, and has
its own controls to move up, move down, or **Remove this side**. **Add side** adds
another side, up to six.

A note you add to one side, or to one figure of a modifier or sequence group, is
shown in brackets after that figure wherever the dance is shown: in the list, on
the dance's page, in Perform and when printed. For example,
`robins allemande right once (1 1/2) while larks orbit`. If you choose
**Customize wording for this dance** on the group itself, your wording replaces
the whole line, its sides' notes included.

Any group, a meanwhile, a modifier or a sequence, can also have a name. Type it
in **Group title (optional)** at the top of the group, and the group's line
starts with it, followed by a dash: a sequence titled **Flutterwheel** reads
**Flutterwheel - robins allemande right ½ and neighbor star promenade ½**. Use
it for a figure you call by one name but write as its parts. The name is shown
wherever the line is, comes before your own wording if you customize it, and is
found by search. Role words in it, such as larks or gents, follow each reader's
dialect, as they do in a note. A group inside another group has a title field
of its own. Leave the field empty for no name.

In an English dance, a group can also say where the whole group ends, in
**destination** under its title: everyone ending improper or proper, a line of
four, a square, a diamond or Becket formation, a numbered place, the place of
the dancers you name in **destination of**, or a place in your own words in
**destination text**. It is shown after the group's whole line, as in
`ones cast down while twos lead up, ending improper`, and is found by search. A
figure inside the group keeps its own destination, which says where that
figure ends. When the app reads an English line whose last figure ends with
everyone improper or proper or in one of those shapes, such as "1s cast down as
2s lead up, ending improper", the whole group takes it. Contra and square
dances don't offer a group destination. When you ungroup a group, or remove
sides until one is left, its destination goes to the figure that ends it (a
modifier's first figure), if that figure has none of its own and can say
the same thing; otherwise it is dropped with the group.

### Modifier figures

Use **Group with next as modifier** when one figure describes the main action
and the next describes how it is performed. The first figure is labeled
**Core** and the figures after it **Modifier**, in order. **Add modifier**
creates a modifier group from your **Modifier defaults**.

### Sequence figures

A sequence is two to four figures danced one after another and written as one
line: **ones balance and swing**, or **twos box the gnat, pull by right, and
orbit clockwise ½**. On its own a sequence reads just like the same figures in
separate rows. It is for a run of figures that has to stand in one place, most
often one side of a meanwhile group:
**ones balance and swing while twos box the gnat, pull by right, and orbit
clockwise ½**. When a figure repeats the dancers of the one before it, the line
names them once.

Choose **Group with next as sequence**, **Add sequence** from the **Add** menu,
or type *sequence* in a figure's **Move** box to make it the first figure of a
new sequence. Each figure in the group is labeled **Figure 1**, **Figure 2**,
and so on, and keeps its own **Beats**: the group's beats are their total, shown
at the top (an English sequence can instead state its own **Bars for all**; see
[English dances are timed in bars](#english-dances-are-timed-in-bars), and a
square's its own **Beats for all**; see
[One count for a square's calls](#one-count-for-a-squares-calls)). A
sequence must fit in the phrase it starts in: 16 beats in the usual
structure, and where phrases differ in length, such as an A of 4 bars and a B
of 8, the length of the one it starts in. It may start partway through that
phrase and run over its end, as long as it is no longer than the phrase. So
**Group with next as sequence** is only offered when the two figures fit, and
**Add next figure** goes away once the figures fill that phrase or there are
four of them (with **Bars for all** or **Beats for all**, only figures with a
count of their own count toward the phrase). Changing a figure already in the sequence, its move or its
beats, is not stopped, and neither is a change to the phrase structure or to
the figures before it, which can move it into a shorter phrase: if the
sequence ends up longer than the phrase it starts in, the group and the
dance's warnings say so, and you can still save it.

**Convert to sequence**, **Convert to meanwhile** and **Convert to modifier**
change a group from one kind to another when its figures fit the new kind. A
sequence turned into a meanwhile or modifier group then follows its figures'
beats as that kind of group does.

You can put a group inside a group of another kind — a sequence inside a
meanwhile, or a meanwhile inside a modifier, for example — one level deep. The
app does not allow a group inside another of the same kind, or nesting any
deeper.

## Timing for English and square dances

### English dances are timed in bars

An **English (ECD)** dance is timed in bars, as English callers time it. Each
figure's length is entered and shown in **Bars**: `2`, or `1.5` (or `1½`) for a
bar and a half. Half a bar is taken only where it is a whole number of beats, so
not in triple time: in a tune with three beats to the bar, the field asks for
whole bars instead. The app works in beats underneath.

**How long a bar is.** A bar holds the beats the dance is **Counted in**, when
it says. Otherwise it holds the beats of the dance's **Meter**: 2/2, 2/4, 6/8
and 6/4 have two; 3/2, 3/4, 9/8 and 9/4 three; 4/4, 12/8 and 12/4 four. So in
3/2 two bars are 6 beats, and in a 4/4 dance counted in 2 they are 4. With
neither the phrase structure says, so `4*8*3` (four 8-bar phrases of three
beats) makes 2 bars 6 beats too. Where the phrases differ in beats to the bar,
each bar counts its own phrase's.

**Where bars show.** The dance's page and Perform show bars too, and so do the
dance's warnings, the running **Total** under the figures (see
[Keep an eye on the beats](#keep-an-eye-on-the-beats)), a screen reader reading
a figure, its calling card, and its figures when you share, copy or print it,
alone or with a program. A count that is not a whole number of half bars where
it falls shows in beats. A printed or shared card gives an English dance's
phrase structure in words: named phrases as *AAB (A 4 bars, B 8 bars)*, with
the beats to the bar where the phrases differ in meter (*A 4 bars of 3 beats*),
and phrases with no names as *4 phrases of 8 bars*. A calling card prints bare
numbers, so if any count on it is not a whole number of half bars, the whole
card stays in beats.

#### When you change the Meter

Typing a **Meter** that states other beats to the bar than before (or a
**Counted in** number, which outranks the Meter) sets them in
the phrase structure as well, keeping its phrases and their bars, so the
phrases stay whole bars long: the standard four 8-bar phrases become `4*8*3` in
3/2, as an import of the dance writes them, and the standard structure again in
2/2.

The figures keep their bars too, so you can enter them before the Meter or
correct a mistyped one. When a Meter edit changes the beats in a bar the figures
are counted in, every figure's count changes with it: 4 bars of two beats (8)
become 4 bars of three (12) in 3/2. A message says so, and until you make
another change its **Undo** takes back the Meter, the phrases and the counts
together.

When a count can't keep its bars exactly (a bar and a half of two beats would be
4½ beats in 3/2, or a count would pass the 64 beats a figure can hold), or a
figure is one of your combinations, no count changes: the message says the
figures now read in the new bars, so check them. Counts left like that still
mean the bars you entered them in, so typing the Meter back leaves them as they
were, until you change one of them.

A Meter given while the dance was another type is applied to the phrases the
same way when you make it English, unless it states the same beats to the bar
as it did when you changed the dance from English since opening it (an **Undo**
or **Redo**, or a draft you restore, remembers that too); the figures keep their
counts in beats, as that type counted them, with one exception. Changing a
dance from **Contra** to **English (ECD)** gives each contra figure that has an
English twin its count in the new dance's bars, as if it had been picked
there: a pass through picked while the dance was contra, 2 beats (one bar of
two), becomes 3 beats in 3/4, and becomes an English pass through of 3 beats
when you save. Sequences' steps change the same way, and so does the
sequence's length, and a meanwhile's or modifier's count with the figures in
it. Contra figures with no English twin, figures the English twin can't
fully stand for, and your own combinations keep their counts. So does a count
that would be no whole number of beats in the new bars, or more than the
English figure can hold, and every count when the new bars are two beats, or
when the phrases differ in beats to the bar. A converted count stays as it is
when you later change one of the figure's settings, as a count you typed
does. One **Undo** takes back the Type and the counts together. The counts
are converted only the first time you make the dance English while you edit
it: changing it back to **Contra** leaves them in English bars, and making it
English again converts none. **Undo** that first change and the next change to
English converts them again. A dance that was already English when you opened
it converts none of its counts this way while you edit it, even a figure you
pick while it is briefly Contra. The app remembers this only while you
edit: if you leave a converted dance as **Contra** and open it again (or the
app closes and you restore its draft), its next change to English converts the
counts again, so a circle that became 12 beats in 3/4 becomes 18. Change it
back to English before you leave it, or check the counts after. Changing a
**Square** dance to English changes no count.

#### When you change the phrases

A phrase's beats to the bar work the same way as the Meter: changing a named
phrase's **Beats per bar**, or typing a structure such as `4*8*3` with no Meter,
keeps each figure's bars, counted in the bars of the phrase it falls in. So does
any other phrase edit that changes how the figures are counted in bars:

- where the phrases differ in beats to the bar, a phrase's **Bars**, or whether
  it plays **Once** or **Twice**, moves the bars the later figures fall in
- removing the last named phrase of a dance with no **Meter** falls back to two
  beats a bar
- **Name the phrases** on a structure whose parts don't group gives every phrase
  the first part's beats

Each keeps the figures' bars, or says it couldn't, with the same message and
**Undo**. Changing a phrase's bars or plays when every phrase has the same beats
to the bar changes no count.

#### Tunes that change meter

A structure whose parts have different beats to the bar is never rewritten from
the Meter, and neither are its figures' counts. A tune whose phrases have
different numbers of beats to the bar (`A:2*4*3 + B:1*8*2`, an A in 3/4 and a B
in 6/8) counts each bar by the phrase it starts in, whatever the Meter says, and
from where its figure starts: the two bars at the end of an A and the first two
of a B are 3 + 3 + 2 + 2 beats, and the field shows them as 4 bars (see
**Phrases** under [Details](#details)).

The count is stored in beats when you enter it, so a figure that ends up in
another phrase, because a figure before it was lengthened or removed, is read
there: in the bars of that phrase, or in beats where it no longer comes to whole
or half bars.

#### Bars for a whole sequence

An English sequence can also take its bars as a whole, as in "A, B and C in
bars 1–4". Fill in **Bars for all** at the top of the sequence, and leave the
**Bars** of any figure in it empty to give that figure no timing of its own.
Leave **Bars for all** empty and the sequence adds up its figures' bars, as a
contra sequence does; emptying it gives each figure with no bars its move's
usual length. **Bars for all** takes at least half a bar, or a whole bar where
half a bar is refused, as in triple time; 0 would leave its figures no time. A
figure that leaves the sequence, by ungrouping it or turning it into another
kind of group, takes its usual length too. If every figure has bars of its own
and they don't add up to **Bars for all**, or the figures with bars already fill it, the sequence
and the dance's warnings say so. Changing the dance to a contra puts its
sequences back to adding up their figures, and a figure with no bars takes its
move's usual length; **Undo** puts them back. Changing it to a square keeps
each span, counted in beats there (see
[One count for a square's calls](#one-count-for-a-squares-calls)).

### One count for a square's calls

A square's caller often gives one count for two calls, as in "forward again
and swing the opposite (8)". Group the calls as a sequence, fill in **Beats
for all** at the top of it, and leave the **Beats** of any call in it empty
to give that call no timing of its own. It works as an English sequence's
**Bars for all** does, in beats: left empty, the sequence adds up its calls'
beats; if every call has beats of its own and they don't add up to **Beats
for all**, or the calls with beats already fill it, the sequence and the
dance's warnings say so. Changing the dance to a contra puts its sequences
back to adding up their calls, and **Undo** puts them back.

The "forward again" in such a line is a **forward and back** with **Go back**
turned off: it reads "forward", and on its own it counts 4 beats rather than
8. A **promenade** goes counter-clockwise unless you set its **Direction**
to clockwise, which is the only way it then says. A wrong-way promenade is
a clockwise one.

## Your own figures

With [Custom Figures](./custom-figures.md) on, figures you made yourself are
offered when you choose a figure's move, alongside the ones that come with the
app. How to turn Custom Figures on, and how to make, edit and delete your
figures, is in [Glossary and Custom Figures](./custom-figures.md). This section
covers using them in a dance.

Your figures for the dance's type are listed first and marked with a person icon
(announced as **Custom** by screen readers). They are found by their name or by
any of their other names. Glossary terms are never offered in a dance. Each of
the two kinds of figure works differently.

### A combination

A combination is a run of the app's figures under one name of yours. It is
offered for a figure in the list itself, not inside a meanwhile, modifier or
sequence group, and a row that holds one can't be grouped.

While you edit, a combination stays one row: it shows its name and the value
you chose for each of its parameters. Open it to change those values (only
values the combination accepts are offered), mark the progression, or add a
note. It says how many figures, and how many beats (or bars, in an English
dance), it becomes.

When you save the dance, the row is replaced by the figures it stands for,
filled in with your values, as the combination is defined at that moment. Your
note goes on the first of them and the progression mark on the last. After that
they are ordinary figures: the saved dance doesn't remember that they came from
one of yours, and changing or deleting your combination later doesn't change
it.

If your combination has been deleted, has changed so that it can no longer be
expanded, or no longer accepts the values on the row, the row says so. Saving
then keeps it as an [unrecognized figure](#unrecognized-figure) with its name,
its beats, and the row's note and progression mark; the values you chose are
not kept. Turning Custom Figures off stops combinations being offered, but a
row you already picked is still expanded when you save.

### A new figure

A new figure is a figure of your own with its own wording. It is offered for a
figure in the list and inside a meanwhile, modifier or sequence group.

A new figure stays one figure, in the dance and once it is saved. It starts with
its defaults and its default beats. Open it to choose the value of each of its
parameters and its beats (inside a meanwhile or modifier group, the group's
beats count; inside a sequence, its own do), mark the progression, or add a
note. It reads in the dance with its own wording, filled in with your values.

The dance keeps following your figure: when you change its wording, every dance
that uses it reads the new way, on this device. Saving the dance also stores how
it reads at that moment, which is what a device without your figure, or with an
older version of the app, shows. If you change that line on such a device, it
becomes an ordinary [unrecognized figure](#unrecognized-figure) there and stops
following your figure.

If your figure has been deleted, the row says so and keeps the line it had.
Deleting a figure changes each dance that uses it to that line, as an
unrecognized figure. Turning Custom Figures off stops new figures being offered,
but a dance that already uses one still reads with its wording.

## Start new dances the way you work

If most of your dances share a shape, set that shape once. **Settings** ▸
**Defaults** ▸ **Dance-authoring defaults** decides what a **New dance** starts
as:

- **Type**, **Formation**, and **Progression** — what a new dance begins with.
- **Default phrase structure** — seeded into new dances; blank means the standard
  4×16 (A1 A2 B1 B2). It is set as the same rows as a dance's
  **Phrase structure**, with the field under them. Phrase names
  (`A:2*8*2 + B:1*8*2`, for English dances) go in the field; the rows don't
  show for a default that has them, and are dimmed if you type them.
- **Starting figures** — the figures a new dance starts with. It defaults to
  eight stand stills of eight beats each, which
  [the figures you add take the place of](#fill-a-new-dance). Clear it for a blank
  dance.
- **Meanwhile defaults** and **Modifier defaults** — the figures a new
  [meanwhile](#meanwhile-figures) or [modifier](#modifier-figures) group starts
  with.
- **Move defaults** — your preferred parameter values, applied whenever you insert
  that move, whether you pick it or type it. These override the move's built-in
  defaults, but not a value you type in the line, and you can still change any
  parameter on the figure afterwards.
- **Aggressively recompute figure beats** — off by default, so a beat count you
  typed yourself is left alone, except that switching a balance option on or off
  adds or removes 4 beats. Turn it on and changing a figure's
  move, or an option that affects its timing, recalculates its beats straight
  away, even over a count you typed.

Every one of these is only a starting point; you can change any of them on any
dance.

## Fix figures an import could not read

Imported dances sometimes arrive with figures kept as plain text because
the app could not recognize them at the time. As the app's figure
recognition improves, those can often be upgraded.

In **Settings ▸ General ▸ Import** (see [Settings](./settings.md#import)), find
**Re-check unrecognized figures** and choose **Re-check…**. The app scans your collection and
shows you what it *could* upgrade before anything changes: how many figures, in
how many dances, and which ones. You confirm, and only then does anything
happen.

Your tags, ratings, notes, and everything else on each dance are kept exactly as
they are — only figures that now recognize a known move, and the lines you make
headings, are replaced. If there is nothing to upgrade, the app tells you that and leaves your collection alone.

Re-check also uses the [rules you have created](#review-your-learned-figures).
A line kept as plain text becomes the figure or figures that the rule for it has, or
the rule for a line like it. It keeps its beats: a line that would come out longer or
shorter than it is now stays as it is. So does a line in a [group](#group-figures).
In a dance from The Caller's Box, ContraDB or a published collection the wording is
someone else's, so your rules aren't used there.

The scan also lists **Lines that read as headings**: imported lines that say
only the name of a part, such as `Part 2`, `First figure` or `Chorus`, in
English. Each checked line becomes a
[heading](#headings-comments-and-diagrams) when you confirm, and a walkthrough
step written for it goes into its note. Uncheck any that is
something to dance; it stays as it is, and is offered again next time. **Uncheck
all** leaves them all. A line that counts 8 beats starts unchecked, with its count
shown: the dance editor fills that count in for an imported line without one, but
the line may really take that long. A line that has any other count, that you
typed yourself or that goes on to say what to do (`Part 2: lead up`) isn't
offered. You can make it a heading in the dance editor.

A figure is upgraded to one of its own dance's type: an English dance's lines
to English figures, and a contra dance's to contra figures. A line its own
type can't read is tried as another type's figures, as a typed line is (see
[Free-text entry](#free-text-entry)): a contra dance imported from The Caller's
Box with an English `siding` in it gets the English siding. A contra dance's
line that only says which way the dancers face, such as `Face partner`, stays
as it is. In a square
dance, a line that is just a square call's name, such as `grand square`, is
upgraded to that call, and so are the two longer lines
[Free-text entry](#free-text-entry) names; its other lines are tried as contra and then
English figures, as a typed line is, and stay as they are when what they
read is a figure squares have one of their own for. Re-check upgrades lines only to
figures that come with the app, never to [your own figures](#your-own-figures).

Each type's figures are tried in the words the line is stored in, and then in the
role words of your active [dialect](./dialects.md) for the dance's type, before
another type's are. `follows allemande left 1½`, kept as text from a Caller's
Companion file, becomes the allemande while Leads/Follows is your contra dialect,
and in a square dance your dialect's own name for a call is that call.

A star promenade line is upgraded only in a dance imported from ContraDB, The
Caller's Box or a Caller's Companion file, because their words differ:
ContraDB's "ladles star promenade right ½" names the dancers in the center,
while The Caller's Box's "neighbor star promenade ½" names whom you pick up.
Re-check reads each line the way the dance's source writes it. A line in a dance
from The Caller's Box is read with that import's own reader, so Re-check finds
nothing in a dance you have only just imported, and in an older one finds what
the app has learned to read since. If you
re-imported a dance's figures from a different site on its page, the app still
goes by where the dance first came from. In a ContraDB dance it
upgrades only a line that is a star promenade and nothing else; a line with
more in it, or a part of a "while" figure, stays as it is until you import the
dance again. In a dance from any other source, or one you made in the app, a
star promenade line stays as it is.

A "trail buddy" line is upgraded only in a dance imported from The Caller's
Box, by the dance's formation as it is now: in a four-facing-four or
three-facing-three dance it becomes the trail buddies, and in any other
formation the shadows. In a dance whose formation is "other", or from anywhere
else, it stays as it is.

A dance whose stored figures the app cannot read at all is left out of the scan
rather than upgraded, and its stored text is not touched. The dance's own page
tells you when its figures cannot be read.

## Where to go next

- **Find and organize what you have entered:**
  [Collection & search](./collection.md)
- **Bring dances in rather than typing them:**
  [Imports & migration](./imports.md)
- **Put figures into your own words:** [Dialect](./dialects.md)
- **Make figures of your own:** [Glossary and Custom Figures](./custom-figures.md)
- **Build an evening from your dances:** [Programs & matrix](./programs.md)
- **Hand a dance to someone else:** [Share, print & export](./sharing.md)
- **Using assistive technology or large text?** The
  [Accessibility guide](./accessibility.md) covers screen readers, text size
  and high contrast<!-- keyboard -->, and keyboard use<!-- /keyboard -->.

Not sure what a word means? [App terms](./glossary.md) has plain definitions
for every term used across these guides.
