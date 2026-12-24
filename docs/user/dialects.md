# Dialect: put the app in your own words

Every caller has their own words. This guide shows you how to make Caller's
Compendium speak yours — choosing the role names and phrasing you use, switching
them in a moment, and doing it all without ever changing the dances you have
saved.

A [dialect](./glossary.md#dialect) is your personal choice of role names and
wording — for example **Larks/Robins** or **Leads/Follows** — applied everywhere
the app shows text. It is *your words, your way*. Dialects are the heart of
Caller's Compendium, so it is worth a few minutes to set yours up the way you
like it.

If you are brand new here, start with the [getting-started guide](./getting-started.md)
first, then come back to make the app sound like you.

## Why callers need dialects

Contra has no single vocabulary. One community calls the roles **Larks** and
**Robins**; another says **Leads** and **Follows**; older cards and some regions
use other words again. The same is true of moves — one caller's "shoulder round"
is another's older term for the very same figure.

That variety is wonderful, but it makes a shared library of dances awkward: if a
[dance](./glossary.md#dance) is written down in one caller's words, everyone
else has to translate it in their head. Dialects solve this. You keep every dance
once, and the app shows it to *you* in *your* words — and to the next caller in
theirs — without anyone rewriting anything.

## The big idea: one library underneath, your words on top

This is the single most important thing to understand, and it makes everything
else safe to experiment with.

Under the hood, every dance in your [collection](./glossary.md#collection) is stored
in one shared, neutral form. Your dialect is a layer of wording laid *on top* of
that stored dance when the app draws it on screen. Choosing or switching a
dialect changes only what you see — it never rewrites the dance itself.

That leads to a distinction worth keeping clear:

- **Changing your dialect changes your *view*.** The role names and wording you
  read on the dance card, in a program, and while calling all update to match. No
  saved dance is touched.
- **Editing a dance changes the *dance*.** That happens only in the dance editor,
  when you deliberately change a [figure](./glossary.md#figure), the notes, or the
  title.

Because the stored form never changes when you switch dialects, three good things
follow on their own:

- **Search always works**, whatever words you prefer. If you search using your
  own role names, your own names for the built-in figures, or an older term, the
  app matches it against the shared form for you, so you find the dance either
  way. (Search finds a figure of your own by its own name; see
  [Your own figures](#your-own-figures).)
- **Your data stays portable.** A dance you saved in one dialect opens correctly
  for someone using another, and your [backups](./backup-portability.md) never bake in one set
  of words.
- **Nothing is ever lost in translation.** Switching between dialects — even
  repeatedly, even mid-evening — can't corrupt or reword your saved dances.

![A dance detail view in the Larks/Robins dialect with figures grouped into A1, A2, B1, and B2 sections and the Canonical switch above them](images/dance-detail-dialect.png)

*The dance card in the active dialect, with the **Canonical** switch that shows
shared canonical wording without changing the saved dance. The switch appears
when **Canonical figure text** is on in Settings ▸ Dialect.*

## The dialects that come built in

Caller's Compendium ships with three ready-to-use dialects. You choose one as
your active dialect, and you can add as many of your own as you like.

- **Larks/Robins** — the modern, role-neutral names, and the app's default. If
  you do nothing, this is what you see.
- **Leads/Follows** — another role-neutral choice, ready to pick.
- **Canonical** — the plain, shared wording the app stores underneath (see
  [canonical wording](./glossary.md#canonical-wording)). Handy when you want to
  see a dance in its neutral form (more on this below).

The built-in dialects are deliberately role-neutral. If your community uses other
role-neutral names, you are not stuck: you enter whatever wording you want
yourself, in a custom dialect. The next sections show how.

## A dialect for each type of dance

Contra, English country dance, and square dance each have their own dialects.
Each type has its own active dialect and its own custom dialects, and every dance
reads in the dialect of its own type. So you can call contra in Larks/Robins and
English country dances in Leads/Follows, and a mixed program shows each dance in
the right words. The three built-in dialects are offered for every type.

A figure a dance borrows from another type, such as an English figure in a
contra dance, a contra figure in an English or square dance, or a square call
in a contra dance (see [Type and press Enter](./authoring.md#type-and-press-enter)),
is the exception: its name and wording come from the active dialect of its own type,
and its role terms from the dance's. So if your English dialect calls a mad
robin a "crazy robin", a contra dance that uses one shows "crazy robin", in your
contra role terms. The built-in dialects rename no figures, so this shows only
with a dialect of your own that does. This is how the dance is shown: in its
details, the dance editor's figure rows and their wording override preview,
Perform, programs, prints and exports. The Move box, where you choose or change
a figure, does not use the other type's names.

A square dialect offers only the square calls to name; a name it already
holds for a contra move still shows there, marked as contra's. A square
dance that holds contra figures, such as one made before the app had
square calls, shows them in your contra dialect's names and wording, with
your square role terms. A name or wording your square dialect gives a contra
move is not used for them.

At the top of **Settings ▸ Dialect**, choose **Contra**, **English (ECD)**, or
**Square** to see and change that type's dialects. Everything else in this guide
works the same way for each type.

Until you choose a dialect for a type, its dances read in **Larks/Robins**. To
use a dialect you made for one type with another, copy it across with
**Duplicate from another type…** (see [Make your own dialect](#make-your-own-dialect)).

## Choose your dialect

1. Open **Settings** and choose the **Dialect** section.
2. Choose the type of dance at the top.
3. In the **Dialects** list, select the one you want to use. The app switches to
   it right away, for every dance of that type.

The built-in dialects carry a **Preset** badge and are read-only, so you can't
change their wording by accident. Your own dialects appear in the same list and
can be edited freely.

![The Settings Dialect section with the Contra tab chosen, listing the Canonical, Larks/Robins, and Leads/Follows presets with Larks/Robins selected, above switches for canonical figure text and discouraged terms](images/settings-dialect.png)

*The Dialect section lists the built-in presets and your own dialects, with the
active one selected.*

## Make your own dialect

When none of the built-in dialects match your community, make your own. From
**Settings ▸ Dialect**:

- Choose **New dialect** to start from a clean slate. The app asks for a name,
  then opens the dialect's editor.
- Choose **Duplicate from…** to copy an existing dialect (a preset or one of your
  own). The copy is named after the original with "(copy)" added; open its
  **Dialect actions** menu and choose **Edit terms** to change its wording, or
  **Rename** to give it a name of its own.
- Choose **Duplicate from another type…** to copy one of your own dialects from
  another type of dance, such as your contra dialect into English. The copy
  keeps the original's name (unless this type already has a dialect of that
  name) and every word you set in it; a program that uses that dialect then
  uses it for dances of this type too. Changing one copy later doesn't change
  the other. The copy is not made active: select it in the list to use it.
- To tweak a built-in dialect in one step, choose **Duplicate to customize** from
  its **Dialect actions** menu. This makes an editable copy, opens it in the
  editor, and leaves the original preset untouched.

The editor has a section for each of the following. The **Preview** section shows
sample figures reworded with your dialect and updates as you type, so you can see
the effect immediately. Choose **Save** when you are done.

### Role names

In the **Role terms** section, set the words for the two roles — for example
**Larks** and **Robins**, or your community's own terms. You can enter both the
singular and plural forms; leave the plural blank and the app works it out for
you.

The built-in dialects use role-neutral names. Your own dialect is yours: the app
keeps the words you choose for it as you wrote them, and never changes them for
you.

### Reworded moves

In the **Move substitutions** section, give individual moves the wording you
say out loud. If you always call a move by a particular name, set it here and the
app uses your wording on every dance that contains that move. For moves that come
in left- and right-handed versions, type `%S` where the side belongs — for
example `%S shoulder round` — and the app fills in "left" or "right" for you, so
you don't have to write two versions. When your name already says the side, the
line doesn't say it again: with `%S hand balance`, a balance reads "neighbor
right hand balance". A move wording of your own still shows `{hand}` or
`{shoulder}` wherever you put it. Where a move's side can go unsaid, as a
balance's hand can, and the dance doesn't say it, `%S` is left empty; a move
with a usual side, such as an allemande's right hand, fills in that side. The Collection search bar understands your
names too: searching your name for a move finds every dance with that move.
A name with `%S` in it is the exception; search for the move by its usual
name instead.

An English (ECD) dialect offers only the built-in English country dance moves,
here and under **Move wording templates**. If one of your English dialects
already names or rewords a contra move, that entry still shows, with
**· Contra** after the move's name, so you can tell it from the English move of
the same name. An English dance that still holds contra figures, such as a
contra move with no English twin (see
[Type and press Enter](./authoring.md#type-and-press-enter)),
shows each one in your contra dialect's words, as a borrowed figure (see
[A dialect for each type of dance](#a-dialect-for-each-type-of-dance)), so
such an entry no longer changes how the dance reads.

### Move wording templates

To reword the whole sentence around a move, not just its name, add a
**Display template** in the **Move wording templates** section. Type your
sentence and put slots such as `{who}` and `{move}` where the app should fill in
the details; the editor lists the **Available slots** for each move and shows a
preview. A template can be up to 512 characters, and can word a move
differently in some cases (see
[Word it differently in some cases](#word-it-differently-in-some-cases)).

- A new template starts with the app's own text for the move. Until you
  change it, it does nothing: the move reads as it normally does, and the
  template isn't kept when you save.
- If a template leaves out one of its available slots, the editor asks you to
  confirm before saving, because that detail won't appear on the dance. Two
  slots are optional and the editor only points them out: `{move}`, and a
  mirror figure's `{center}` (below).
- An allemande, dosido, pass through, shoulder round, mad robin or pull by can
  be a mirror figure, where one pair splits the other. Its template's
  `{center}` slot holds who splits whom ("ones split twos"). Leave it out and
  the split shows after a comma at the end of the line; it's empty when the
  figure isn't mirrored or doesn't say who splits whom, so write
  `[ ({center})]` to leave its brackets out too. A template that doesn't show
  `{move}` for a mirror figure (it leaves it out, or puts it in a case that
  doesn't apply) isn't used for one, since it would lose the word "mirror";
  the app's own wording shows instead.
- Some slots hide themselves when they add nothing. For example, a chain's
  `{hand}` is left out when the role already implies it (a robins chain is
  right-hand). Put a `!` in front of the slot, as in `{!hand}`, and it always
  shows. A `!` slot can't show a detail the figure doesn't have, and a few
  move-specific slots (such as `{subject}` or `{balance}`) ignore the `!`.
- If a template can't be read — a slot left unclosed, for example — the editor
  says so, and you need to fix it before you can save the dialect.

#### Word it differently in some cases

A template can choose its words from the figure's details. Put the choice in
square brackets that start with `if`:

```text
[if who is neighbors then neighbor swing else {who} swing]
```

reads "neighbor swing" when neighbors swing, and "partner swing" (or whoever
swings) otherwise. The parts are:

- `if` and a **condition**, then `then` and the wording to show when it holds.
- Any number of `else if` … `then` … for other cases, checked in order.
- At most one `else` and the wording for every other case. Leave it out and
  nothing shows when no condition holds:
  `[if prefix is balance then balance and ]{who} swing`.

A condition tests one of the things listed under **A condition can test**
below the field: the move's details, its other slots, and for your own figures
each opposite, such as `otherWho`. You can write:

| To test | Write |
| --- | --- |
| A switch is on, or a detail is filled in | `balance` |
| The opposite | `not balance` |
| A value | `who is robins` |
| Not a value | `who is not robins` |
| One of several values | `who is in (robins, larks)` |
| None of several values | `who is not in (ones, twos)` |
| No value | `hand is empty`, or `hand is not empty` |
| A number | `beats is more than 8`, `is less than`, `is at least`, `is at most` |

Join conditions with `and` or `or`. When one condition uses both, add
parentheses to say which goes first:
`(who is robins or who is larks) and beats is more than 8`.

Write values the way they read on your dances: your role names in this
dialect, dancer words such as "second neighbors", the labels of your own
figures' options, and numbers as digits (a turn can be `1.5`, `1½`, `once` or
`twice`). The app keeps what a condition means, not the words, so renaming a
role or an option later never changes what it tests, and the editor shows it
in the new words.

Only `is not` says "not": `isn't` isn't read. If the app can't read a
condition, the message under the field says what is wrong and how to fix it,
often with the words to write instead, and you need to fix it before you can
save. A few things it explains:

- `who isn't robins`: write `who is not robins`.
- `who is robbins`: there's no such value; did you mean `robins`? The message
  lists every value `who` can have.
- `who is one of robins, larks`: write `who is in (robins, larks)`.
- `who = robins`, `beats > 8`, `&&`: write the words, such as `is`,
  `is more than` and `and`.
- `style is rock and roll`, when a figure has the options "rock" and "rock and
  roll" and a switch called `roll`: it can be read two ways, and the message
  shows both so you can write the one you mean.

The word `else` ends the wording before it. To say "everyone else" inside a
condition's wording, put those words in their own square brackets:
`[if who is ones then [everyone else] swing]`. The editor warns you when it
looks like you meant that.

Square brackets that start with "if" always hold a condition. To start
square brackets with the word "if" as ordinary text, begin them with an empty
`[]`, as in `[[]if needed, ]`. The `[]` shows nothing. An older template whose
brackets start with "if" as a word is shown this way in the editor and keeps
reading as it did; leave the `[]` in place when you change it.

Older versions of the app can't read conditions: on a device that hasn't been
updated, a move with a conditional template keeps its normal wording, and one
of your own figures using one is marked **Needs repair** there.

A few moves are worded differently depending on how they are danced, so the
editor gives them a separate template for each version:

- **Form a long wave** has one template each for **In only**, **Out only**,
  **In and out**, and **Neither**.
- **Promenade** has one for **Ordinary** and one for **Single file**.

Fill in only the versions you want to reword; any you leave blank keep the
normal wording. A version you do fill in must use every slot the editor lists
for it before you can save, so a dancer's in or out instruction, or a
single-file promenade, never quietly disappears. A **circle** uses one template
for both forms, and the app adds "single file" for you when a circle is danced
that way.

A single long-wave or promenade template saved by an older version of the
app applies only to the ordinary version: **In only** for a long wave,
**Ordinary** for a promenade.

### Word a figure that describes another one

In a [modifier](./authoring.md#modifier-figures), a figure can say how another one is
danced: "ones lead up, neighbor turning single". The app words the second figure
to fit. To choose those words yourself, open the move under **Move wording
templates**. The line **After another figure** shows how the move reads there
now. Choose **Word it yourself** and type your wording, such as "spinning".

- It uses the same slots and conditions as the move's other template, and
  replaces everything the move would say there, so write any words you want
  before or after it too.
- Leave it empty, or choose **Use the app's wording**, to go back to the app's
  words.
- The app's own words still show where yours would leave out what the figure is:
  a mirror figure if your wording has no `{move}` (an English mirror arm turn
  always shows the app's words), a cast of 0 places, a zig zag
  with only one slide (a veer), and a roll away without a half sashay if your wording has no
  `{stayPut}`.
- A move with more than one version, such as **Promenade**, has one wording here
  for all of them.
- It doesn't change how the move reads on a line of its own.
- Removing the move's template removes this wording too.
- A device on an older version of the app keeps this wording but never uses it in
  a dance. Its dialect editor lists it as a template of its own, under a name
  such as `gerund:do_si_do`; leave that one alone there, since changing or
  removing it changes your wording on your other devices too.

### Your own figures

While [Custom Figures](./custom-figures.md) is on, both sections also offer
your own [new figures](./custom-figures.md#make-your-own-figure) for the dialect's
dance form, listed by name after the moves that come with the app: an English
dialect offers your English figures, and a contra one your contra figures. Give one a name of its own under **Move
substitutions**, or reword it under **Move wording templates**: a new template
starts from the figure's own wording, uses the figure's own parameters as its
slots, and previews with the figure's defaults; leave it as the figure's own
wording and it isn't kept, so a later change to the figure reaches this dialect
too. A name of your own can't fill a `%S`: a figure has no side for it. A
dialect's name for a figure counts as a name taken: none of your other figures
or terms can be given it, and one that already has it is marked **Rename
needed**.

Your dances store each figure in its own wording, and search finds it by its
own name, not by a dialect's name for it: a dialect only changes how the figure
reads. If
a template uses a slot the figure doesn't have, such as after you removed a
parameter, the editor says so and the figure reads with its own wording until
you fix the template. Deleting a figure removes its name and wording from every
dialect.

A figure of yours can also be worded for
[describing another one](#word-a-figure-that-describes-another-one). If the
figure has such a wording of its own, a dialect that gives the figure a new
template no longer uses it there; give the dialect one too.

### Dancer wording

In the **Dancer substitutions** section, reword the way the app refers to *who*
is dancing — for example the words for "neighbors" or "the next couple" — to
match how you phrase things from the stage.

### Discouraged terms

Each dialect keeps a list of [discouraged terms](./glossary.md#discouraged-term)
— words you would rather not use. When you type one of these while writing a
dance, the editor flags it (it shows the word struck through) so you can
reconsider, but it never blocks you or changes your text. Names are left
alone: the **Title**, **Other titles** and **Barnes reference** fields don't
flag them. The list starts with
some common examples and is yours to edit, add to, or clear; **Restore defaults**
brings back the starting list.

Separately, the app updates a fixed set of common older terms whenever it shows
you a dance: "gypsy" and "gyre" read as "shoulder round", and older role words
such as "gents", "ladies", and "ravens" read as your dialect's role names. This
applies to dance details (including formation notes, tunes, and custom-field
values), shorthands, Perform mode, and text and PDF exports. Titles always show
exactly as written. Editing your discouraged-terms list doesn't change which
words are converted.

This conversion is on by default. To see the words exactly as they were saved,
turn off **Auto-convert all discouraged terms** in **Settings ▸ Dialect ▸ Dance
details & shorthands**. Either way, it only changes what you see: your saved
dances, notes, search, shared files, and backups are never altered.

Text you write in the [Glossary](./custom-figures.md) — your
own figures and your notes on built-in figures — is the exception: those older
terms are saved in today's wording as you save it, so "ladies chain" is kept as
your dialect's role, and a later dialect change shows it in the new one. A word
your own dialect uses as a role name, such as "ravens" in a Ravens and Crows
dialect, is kept as that role.

> **The app watches for clashes.** If two different things would end up with the
> exact same wording, the editor warns you right away, because that would make it
> impossible to tell them apart later. Adjust one of the words and the warning
> clears. You can't save a dialect with an unresolved clash.

## Switch dialect on the fly

You don't have to visit Settings every time. On the dance card and in
[Perform mode](./glossary.md#perform-mode) there is a way to change your displayed
dialect instantly. In Perform mode it is the **Switch dialect** control (a
group-of-people icon); on the dance card your dialects are listed at the top of
its **More actions** (**⋮**) menu.

The list offers the dialects of the dance's own type. On the dance card,
choosing one changes that type's active dialect across the app, as the heading
over the list says. **Manage dialects…**, under the list, opens
**Settings ▸ Dialect** at that type's dialects.

In Perform, choosing one changes **this performance only**, for a single dance
or a whole program. The menu names the type and shows that scope before you
choose, with the current dialect checked. In a program, each type remembers its
own choice until you leave Perform; switching on an English dance does not
replace your contra choice. Text and break slots use contra's choice. Your
active dialects and the program's saved dialect never change. Opening Perform
again starts fresh, using the program's named dialect where available, otherwise
the active dialect for each type. If a chosen dialect is renamed or deleted
while Perform is open, it falls back the same way rather than keeping stale
wording.

Remember the distinction: **Switch dialect** changes *how dances read for you*, not
the dances themselves. Switch as often as you like.

## Give a program its own dialect

If you already know tonight's hall uses a particular dialect, you can set it on
the program ahead of time instead of switching on the night. Open the program's
details and choose a dialect under **Perform dialect**; choose **Use app
dialect** to clear it again. The list only offers the dialects you have, so there
is nothing to type.

In Perform mode, each dance uses the dialect of that name from its own type. If a
type has no dialect of that name, dances of that type use that type's active
dialect. The built-in dialects have the same names in every type, so choosing
**Leads/Follows** works for a mixed program. A figure a dance borrows from
another type still reads in that type's active dialect, with the role terms of
the program's dialect.

- The program's dialect applies only in that program's
  [Perform mode](./glossary.md#perform-mode). The program editor, the summary,
  and every export keep reading in your active dialect, and your active dialect
  itself never changes. Other programs are unaffected.
- You can still use **Switch dialect** in Perform. Each type's choice affects
  only this time in Perform, whether or not the program's name matches a
  dialect for that type. The program's saved dialect is back the next time you
  open it, with the active dialect used wherever that name is unavailable.
- A program remembers the dialect by its **name**. If you rename that dialect,
  every program that uses it, including ones in Recently deleted, follows the
  new name, unless another type of dance still has a dialect of the old name;
  then programs keep the old name, for that type. If you delete it, the program quietly goes back to using your active
  dialect in Perform, and the editor shows the old name as **unavailable** so you
  can see what happened. Pick a dialect again to reconnect it.
- A program's dialect is yours alone. When you share the program as a file, its
  **Perform dialect** is left out; it stays in your
  [backup](./backup-portability.md) and moves with Device Sync. See
  [Share, print & export](./sharing.md#share-a-program-with-its-dances).
- If a dialect is renamed or deleted (for example on another device) while you
  have it open in the editor, saving doesn't add it back or create a second
  copy. You see a message that your changes weren't saved.

## Peek at the canonical wording

Sometimes you want to see a dance in the plain, shared wording — to compare notes
with another caller, or to double-check what a figure really is underneath your
own phrasing.

On the dance card, the **Canonical** switch (read out by screen readers as
**Show canonical terms**) flips the current view between your dialect and the
shared canonical wording. It appears only after you turn on **Canonical figure
text** in **Settings ▸ Dialect ▸ Dance details & shorthands**; while that setting
is off, dance details stay in your active dialect. The switch changes only what
is on screen right then — it doesn't change your active dialect or touch the
saved dance. When your active dialect for the dance's type is already
**Canonical**, the switch isn't shown, unless the dance borrows a figure from
another type whose active dialect has its own name or wording for that figure.
Then the switch shows, and turning it on shows that figure in canonical wording
too. (If that dialect's words happen to read the same as the canonical ones,
the switch shows but changes nothing.)

In Perform mode, choose **Canonical** under **Switch dialect** instead. It
doesn't depend on the **Canonical figure text** setting, and you keep your place
in the dance or program. This changes only the current performance, not your
active dialect or the program's saved dialect. A figure the dance borrows from another type keeps that
type's active dialect, so it reads in canonical wording only if that dialect
does. See the [Perform mode guide](./perform.md) for the full
calling view.

## Set your defaults

These settings decide what you see before you touch anything:

- **Your active dialect** for each type of dance (in **Settings ▸ Dialect**) is
  the wording every screen uses by default for dances of that type — except [Perform mode](./glossary.md#perform-mode) for a
  program that has its own dialect, or after a temporary choice inside Perform
  (see [Give a program its own dialect](#give-a-program-its-own-dialect)).

The rest are in **Settings ▸ Dialect ▸ Dance details & shorthands**:

- **Canonical figure text** controls whether dance details can show canonical
  wording at all. It is off by default.
- **Open dance details in canonical terms** decides whether a dance opens showing
  your dialect or the canonical wording. It takes effect only while **Canonical
  figure text** is on; while that is off, dances open in your active dialect and
  the app remembers this choice for later.
- **Auto-convert all discouraged terms** controls whether common older terms are
  shown in current wording, as described under
  [Discouraged terms](#discouraged-terms). It is on by default.
- **Walkthrough snippets** manages your reusable teaching instructions for
  matching figures. A recognized figure's first nonblank step is saved when you
  leave its field, separately from saving the dance. Discarding the dance does
  not undo that library edit. Later changes offer **Use everywhere** or **Just
  this dance**; dismissing keeps the change local. See
  [Walkthrough](./authoring.md#walkthrough) for matching rules and dance-only steps.

For a full tour of everything under Settings, see the
[Settings guide](./settings.md).

## Practical scenarios

**Guest-calling for another community.** You usually call Larks/Robins, but
tonight's crowd says Leads/Follows. Before you start, open **Switch dialect** on the
dance card and choose **Leads/Follows** to change your active dialect, or choose
it in Perform for this performance only. In a mixed program, make a separate
choice for each type of dance. Afterwards, only a change made outside Perform
needs switching back — none of your saved dances changed.

**Your community's own words.** Your dancers use role names that aren't built in.
Make a custom dialect once (**Settings ▸ Dialect ▸ New dialect**), enter your role
names and any moves you say differently, and set it active. From then on the whole
app speaks your language.

**Bringing in dances written in older words.** When you [import](./imports.md)
dances, they may use terms that have since fallen out of use. The app
understands the common older words and matches them to the shared form, so those
dances still appear in your dialect and still turn up in search — no clean-up
required.

**Comparing a figure with another caller.** Mid-conversation, flip the
**Canonical** switch on the dance card to read the dance in neutral wording you
both recognize, then flip back to your own.

## Good to know

- **Printing and sharing.** Text you copy or share, and a PDF you print, are
  written in your **active** dialect for each dance's type, so what you hand
  someone matches how you speak. Program-wide text, such as program notes and a
  set list, uses your contra dialect. The on-screen **Canonical** switch changes only what you are looking at
  — it doesn't change what an export contains. To export in different words,
  switch your active dialect first. A share file you send to another Caller's
  Compendium user carries the dance itself, so it opens in *their* dialect. See
  [Share, print & export](./sharing.md#which-words-a-dance-export-uses).
- **Some dances always use larks and robins.** Rachel ("Rae") Fifer has asked
  the dance community that her dances only ever be called with the role terms
  **larks** and **robins**, so the app honors that: her dances show, perform,
  print and share with larks and robins whatever your dialect calls the roles.
  The rest of your dialect (your move names and wordings) still applies,
  except a move name or wording that uses a gendered role word such as
  "ladies" or "gents" (but not "man" or "men", which are everyday words in
  German, Danish and Dutch): on her dances that move reads in the app's own wording
  instead (a "ladies chain" reads as the app's chain). Your dialect itself is
  not changed, and her dances are the only ones affected. When
  this sets your role terms aside, the dance's page says so under the
  author's name.
- **Screen readers.** The app reads dances aloud in your dialect too — your own
  words are the clearest ones for you — so the spoken view and the visible view
  stay in step. See the [accessibility guide](./accessibility.md) for more.
- **It stays on your device.** Your dialects are stored on your device, and
  there is no account. Like the rest of the app's data, they can be copied by
  [your device's own backup](./backup-portability.md#your-devices-own-backup).
  If you turn on the experimental
  [Device Sync](./device-sync.md), your own dialects and your choice of
  active dialect sync to your other connected devices along with your library.

## Where to go next

- [Getting started](./getting-started.md) — find your way around the app.
- [Perform mode](./perform.md) — call live, with the dialect switch (Canonical
  included) close at hand.
- [Settings](./settings.md) — where the dialect manager and display defaults live.
- [Collection & search](./collection.md) — searching works whatever dialect you
  use.
- [Imports & migration](./imports.md) — bring in dances written in other words.
- [Share, print & export](./sharing.md) — which words leave the app with a dance.
- [App terms](./glossary.md) — plain definitions of the terms used here.
