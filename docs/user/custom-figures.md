# Glossary & Custom Figures

<!-- EXTRACTED VERBATIM from settings.md; to be rewritten. -->

## Glossary and Custom Figures

**Show glossary** adds a **Glossary** destination to the navigation, between
**Programs** and **Settings**. It is **off by default**, and the section starts
closed while both Show glossary and Custom Figures are off.

The Glossary is a reference to the figures built into the app. Search it by a
figure's name, an older name for it, or a word from its definition. Select a
figure to see:

- a one-line definition and a short description of how it's danced
- an **Example** of how the figure is written
- its **Parameters**, the details you can set on it in the dance editor
- other names it is **Also known as**, with discouraged terms struck through
- **Your notes** on it: choose **Add notes** or **Edit notes** to write your
  own, such as how you call it or what to watch for. Clear the text to remove
  them.

Choose **Contra**, **English (ECD)** or **Square** at the top of the
Glossary to see that type's figures. Each time you go to the Glossary, it shows the type a
new dance starts as (the **Type** default for new dances, which can be
**Last used**), until you choose one yourself. English figures and square
calls don't have definitions yet. Your own figures and terms are listed under
the type they were made for. One you add is made for the type shown. Copying an English
figure as one of your own makes it an English figure, and it offers English's
groups of dancers, such as the ends or the top.

Versions of the app from before English figures offered English's groups of
dancers can't read an English figure of yours whose default, or a condition in
whose wording, names a group only English has, such as the ends or the top. On
a device that hasn't been updated, that figure is marked **Needs repair**,
though it is kept as it is, and a dance that uses it shows the wording the line
last had. Repairing it there drops that default or condition, and the change
then syncs to your other devices, so update the device instead.

Names, definitions and examples of the built-in figures follow your active
[dialect](dialects.md) for the type shown, so role words read the way you call
them. Your own figures, combinations and terms read in the dialect of the type
they were made for, and a shorthand reads in the dialect of the type of the
figure it stands for; a shorthand whose figure is gone reads in your contra
dialect. The built-in
figures come with the app, and turning the Glossary off only removes it from
the navigation; your notes are kept, and come back when you turn it on again.
The built-in definitions and descriptions are in English whatever language the
app is set to; only the Glossary's labels and buttons are translated.

While [Device Sync](#device-sync) is on and a store is connected, a **Sync now**
button sits beside **+** in the Glossary toolbar, the same as on Collection and
Programs, so your terms and notes can be pulled from another device.

**Your terms** are words you define yourself, with no figure: a name and a
definition (both required), **More details** (optional), other names they can be found by,
notes, and the **Dance form** they're for. They are listed in the Glossary
alongside the built-in figures, marked **Custom**, and found the same way.
Choose **+** in the Glossary to add one (with Custom Figures on, choose
**Term** under **What it is**); select one to **Edit** or **Delete** it. Terms
need only Show glossary, not Custom Figures. A name already taken can't be
saved, as for your figures below; one of your own figures keeps its name even
while Custom Figures is off and it isn't shown, and saving says so. Terms can
also come from a Caller's Companion file (see [Bring your glossary terms
across](./imports.md#bring-your-glossary-terms-across)); such a term's page shows
its **Source** as the file had it.

**Custom Figures** lets you make your own figures and use them in dances. It
is **off by default**, and it doesn't need Show glossary: with the Glossary
hidden you can still turn it on, and use your figures everywhere. If you turned
it on in version 0.8.0-beta or before and later turned the Glossary off, it was
grayed out but kept its setting. It now takes effect, and your figures
show again everywhere Custom Figures shows them. Turn Custom Figures off here
to hide them. While it is on, the **Custom Figures** row under the switch opens them: see your figures,
choose **Add your figure** to add one (once you have a figure, the same button
sits at the bottom of the screen), or select one to **Edit** or
**Delete** it. The row
is grayed out while Custom Figures is off.
The Glossary lists them too, when it is shown. While it is on:

- Choose **Add your figure** on that screen, or **+** in the Glossary, to add a figure: a name and a
  definition (both required), **More details** (optional), other names it can be found by,
  notes, and the **Dance form** it's for.
- Under **What it is**, choose a **Combination**, which becomes figures that
  come with the app when you save a dance, a **New figure**, which stays
  one figure with your own wording, or, when you add from the Glossary, a
  **Term**. An entry keeps the kind it
  was saved with, except that a term can be given a figure: select it and
  choose **Make it a figure** to give it wording and parameters as a new
  figure. It keeps its name and other fields, and can't be turned back into a
  term.
- To start from a figure that comes with the app, open it in the Glossary and
  choose **Copy to Custom Figures**. The editor opens on a new figure named
  after it with **(copy)** (numbered if you already have one), with its
  definition and More details, its beats, its wording, and the parameters that
  wording uses, with their defaults (a variant, such as *pull by neighbors*,
  starts from its own). The wording is the figure's plain one where the app
  words it in a way of its own, so read it through before you save. Its
  `{move}` is the copy's name, so rename it to what a dance should say.
  Nothing is added until you save. The copy is yours alone: the built-in
  figure doesn't change, and later changes to the app's figure don't reach
  the copy. Its page says what it was copied from.
- Build a combination from figures that come with the app, in order, the same
  way as in the dance editor. Unrecognized figures and meanwhile, modifier and
  sequence groups can't be used as parts.
- Give a new figure its **Wording**, how it reads in a dance: put a parameter
  in braces, such as `{who}`, use `{move}` for the figure's name and `{beats}`
  for its beats, and put a part in square brackets to leave it out when its
  parameters are empty. To word it differently in some cases, start the
  square brackets with `if`, such as `[if who is robins then … else …]` (see
  [Word it differently in some cases](./dialects.md#word-it-differently-in-some-cases)).
  A parameter whose kind has an opposite, such as a hand, also offers it, such
  as `{otherHand}`. **Reads as** shows the wording
  with each parameter's **Default**. A parameter can be an **option** you name
  the choices of, and an on/off parameter has its own **Wording when on**. Set
  its **Default beats**; a dance can change them each time.
- Add **Parameters** for what can differ from one use to the next, such as
  *who* and *which hand*. In a combination, under **Filled in by parameters**,
  choose which of each figure's settings come from them. A setting can also take the **opposite** of
  a parameter — the other hand, the other role, partners for neighbors and
  neighbors for partners, or, in a combination made for English, the top for the
  bottom, the ends for the middles, the left file for the right file and the
  first diagonals for the second — where that has one. A choice
  that can't be used, because the kinds differ or no value would fit every
  setting it fills, is shown grayed out with the reason. In a combination made
  for English, a figure's **Who** can't come from a parameter yet: it is a list
  of dancers, which no parameter can hold, so choose who dances in the
  combination itself.
- If a parameter fills nothing, or a new figure's wording leaves it out, saving
  asks whether to go **Back to editor** or **Save anyway**; a parameter a
  condition tests counts as used. Wording that uses something the figure
  doesn't have can't be saved.
- A parameter can't be named `if`, `then`, `else`, `not`, `and`, `or` or `is`:
  conditions are written with those words. A figure saved with one before
  conditions arrived is marked **Needs repair** until you rename it.
- A name already taken can't be saved: a built-in figure's name or one of its
  other names, a figure's name in one of your dialects, one of your
  shorthands, or another of your figures or terms.
- In the dance editor, your figures for the dance's form are offered when you
  choose a figure's move. A combination becomes the figures it stands for when
  you save the dance; a new figure stays one figure that reads with your
  wording (see [Your own figures](./authoring.md#your-own-figures)). You can
  also give either kind a [shorthand](./authoring.md#figure-shorthands) with
  set values.
- In the Collection's **Advanced** search, a **Has figure** row offers your new
  figures, to find the dances that use one (see
  [Search by the moves a dance contains](./collection.md#search-by-the-moves-a-dance-contains)).
  In a program's [matrix](./programs.md#check-your-evening-with-the-matrix),
  each new figure a dance uses gets a column of its own, which **Matrix
  columns** lists so you can move, rename or remove it.
- Your figures are marked **Custom** in the list. Select one to see what a
  combination **Expands to** (folded until you open it), or a new figure's
  **Wording** and an **Example** with its defaults, and to **Edit** or
  **Delete** it. Deleting a new figure says how many dances use it; each keeps
  the wording it shows now, as plain text. It also says how many dances in
  Recently deleted use it, which keep the line each last stored, and whether your default
  figures use it; they keep its current wording as plain text, like the
  dances. Each dialect's name and wording for it, and its column's place, name
  and hiding in **Matrix columns**, are removed too. Deleting a combination or
  a new figure also says how many of your shorthands are for it: they stay,
  and once the figure is gone, typing one is read as an ordinary line (see
  [Figure shorthands](./authoring.md#figure-shorthands)). A figure that can no longer be used
  is marked **Needs repair**; one whose name is also another figure's is
  marked **Rename needed**. A figure's name is checked against the app's
  figures for its own dance form: an English figure of yours named *Siding*
  needs a new name, a contra one doesn't.
- If a later version of the app comes with a figure that has the name of one
  of your new figures, your figure's page says so, with two choices. (When the
  app has an English figure of that name, such as *Swing* or *Circle* for an
  English figure of yours, yours is marked **Rename needed** instead, even if
  the app has a contra figure of that name too.)
  **Rename mine** opens it to give it another name. **Switch to the app's figure**
  opens a page where you choose which of the app's figure's parameters each of
  yours becomes, and which of its values each of your options becomes; where a
  name matches, it is chosen for you. An option can become any parameter that
  takes words, such as a hand or who; any other parameter, one of the same
  kind that takes all its values. A group of dancers is measured against the
  app's figure's groups, which are contra's, whatever type your figure is made
  for. A places parameter can also become a plain
  number, which takes every count places can; the count then reads without
  the word "places". Two of yours can't become the same one.
  Every one must be chosen, so a parameter the app's figure has nothing for
  stops the switch: remove it from your figure first, or rename yours.
  **Switch** then says how many dances use your figure, as deleting does, and
  once you confirm, each of them uses the app's figure instead, with the same
  beats, and your figure is removed. Your default figures switch the same way,
  and your shorthands for it insert the app's figure (but one whose values
  your figure no longer has, or whose name another shorthand also has, stays
  as it is). A line whose wording was edited in an older version of the app,
  or that holds a value your figure no longer has, keeps its wording as plain
  text, and so does a line of an English figure that holds a group of dancers
  only English has, such as the ends or the top; the confirmation says so.
  Dances in Recently deleted keep the line each last stored. As with
  deleting, each dialect's name and wording for your figure, and its column in
  **Matrix columns**, are removed: the app's figure has its own.

Turning Custom Figures off hides your figures; it doesn't delete them. They are
kept in your backups.

With [Device Sync](#device-sync) on, your own figures and terms, your notes on
built-in figures, the Custom Figures setting and your shorthands for your own
figures sync to your other devices too, once every device connected to your
store has this version of the app or a later one. Until then changes to them
aren't sent to your other devices, and Device Sync shows a note naming the
device that is holding them back (see [New kinds of data wait for every
device](#new-kinds-of-data-wait-for-every-device)). One exception, while the app
is in beta: a figure or term saved with **More details** left blank, or an edit
that clears it, isn't picked up by a device on an older version of the app,
which keeps what it had until it is updated.

Your figures and your notes on built-in figures share a size limit, which
keeps what you add from growing too large to back up. It is far more than most
callers will use (thousands of short figures). If you reach it, saving says that
your Glossary has reached its size limit: delete or shorten some figures or
notes to make room, then try again. Shortening or deleting is always allowed.
Figures and notes that arrive from another device with Device Sync, or from a
backup you restore, are always kept, even if they take you past the limit; you
can then edit them down but not add more.

