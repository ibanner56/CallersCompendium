# Perform mode

[Perform mode](./glossary.md#perform-mode) is the app's stage-ready calling view. This
guide covers calling a single [dance](./glossary.md#dance) or a whole
[program](./glossary.md#program), sizing the text so it is readable from a distance,
moving through your evening, keeping time, and making changes on the fly without
losing your place.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold** — like **Perform this dance** and **Perform this program**.
> The first time a dance term appears it links to
> [App terms](./glossary.md), so you can get a plain-language definition
> without losing your place.

New to the app? Start with the [Getting started guide](./getting-started.md).

## Enter Perform mode

Perform mode is not a navigation tab — you step into it when it is time to call,
and step back out deliberately when you are done. On a phone or tablet it
fills the whole screen: the status bar, and on Android the navigation bar, hide
while you perform and come back when you exit. On Android, swipe in from the
edge to see them for a moment. On a computer, Perform opens in the app window, and **Full screen**
takes it over the whole display (see [Set the stage](#set-the-stage)).

- To call a **single dance**, open it from your
  [collection](./collection.md#what-you-can-do-with-a-dance) and choose
  **Perform this dance**.
- To call a **whole evening**, choose **Perform this program** on the
  program's summary. The program builder is for editing and has no Perform.

When you exit, the app takes you back to wherever you came from.

*Perform mode in the dark-stage theme, with large type and controls for moving
through the program.*

![Perform mode showing a dark high-contrast dance card with large figures, navigation controls, a slot indicator, and stage actions](images/perform-mode-dark.png)

## Read the card

Perform mode shows one dance at a time in very large type, with the
[figures](./glossary.md#figure) grouped by section (A1, A2, B1, B2) and set in a
typeface built to be read from a distance.

Above the figures, the card shows the dance's title, its authors with the year
it was composed, who interpreted it and when (if anyone did), its formation
and level, the tune's meter and key, and an English dance's tempo (such as
*Tempo: 112 BPM*), on one line when the dance has any of them, with the beats
an English dance is counted in after the meter where the two differ (such as
*Meter: 4/4 · Counted in 2*),
and where the tune is in the Barnes books (such as *Barnes: BIII p. 92*) when
you have filled that in. The figure
where the progression happens is marked with an icon labeled *Progression*. Break and
note slots in a program get a card of their own, with the text in the same
large type.

Calling notes come after the figures. Notes that are only spaces or blank
lines count as no notes, and no **Calling notes** heading is shown.

When a dance has calling notes but no figures, the notes take the figures'
place, so a dance you teach from prose is ready to use. A quieter **No figures
yet.** follows them, so you can still see that no figures are written down. A
dance with neither notes nor figures shows only **No figures yet.**

When a dance has no figures but has a [walkthrough](./glossary.md#walkthrough),
whether or not it has notes, the line reads **No figures yet. This dance has a
walkthrough.** with a **Show walkthrough** button below it. The button opens the
same walkthrough as the one in the control band, and is unavailable (dimmed)
while the walkthrough is open.
In a program the button sits inward from the card's sides, clear of the [edge
zones](#move-through-a-program), so tapping anywhere on it opens the
walkthrough instead of changing slot.

If the app cannot read a dance's stored figures, the card says **These figures
can't be read.** instead of **No figures yet.** Your calling notes (below the warning) and
the program slot's note remain available, and you can keep using Perform. The
warning is part of the card's text sizing; scroll if the card is too long to fit.

Your [dialect](./dialects.md) for the dance's type is applied — or the
program's own dialect, if you gave it one (see [Programs](./programs.md)) — so
the card speaks in your words.
To see the shared wording, choose **Canonical** under **Switch dialect** below
(that section says how long the change lasts). Figure
detail you recorded shows here too: when a swing ends facing somewhere other
than the usual "in"/across — up or down the hall, or out of the set — the card
notes that ending so you can cue it.

## Set the stage

A row of controls along the top shapes the calling view itself. On a tablet or a
desktop they all sit there as buttons. On a phone, only **Switch dialect** and
the **Stage theme** toggle stay out — the rest tuck into a **More actions** menu
so the toolbar can't crowd a narrow screen. Wherever a control lives it does the
same thing, and every toggle says which state it is in rather than relying on
how it looks.

**Switch dialect.** Changes the wording for this performance only, whether you
are calling a single dance or a program. The menu names the dance's type
(contra, English, or square) and says **This performance only** before you
choose; the current choice is checked. A program remembers a separate choice
for each type while Perform stays open, so returning to a contra dance restores
your contra choice after calling an English dance. Text and break slots use
your contra choice. Leaving Perform discards these choices: your active
dialects, the program's saved dialect, other screens, prints and exports are
unchanged. A fresh performance starts from the program's named dialect where
available, otherwise each type's active dialect.

**Canonical** is one of the choices, for when a dancer or
another caller asks what a figure is in the shared wording; switch back the same
way when you are done. A figure the dance borrows from another type, such as an
English figure in a contra dance, still reads in that type's active dialect,
whatever you pick here: Canonical shows it in the shared wording only when that
type's active dialect does (see
[A dialect for each type of dance](./dialects.md#a-dialect-for-each-type-of-dance)). See
[Dialect](./dialects.md#switch-dialect-on-the-fly).

**Stage theme.** Perform opens on a **high-contrast dark-stage theme** by default,
built for strong legibility (a contrast ratio of at least 7 to 1) under stage
lighting. Toggle it off to fall back to your usual app theme. Its tooltip reads
*Stage theme on — tap to use app theme* or *Stage theme off — tap for dark stage*,
so there is no guessing, and it stays where you put it — next time too.

**Auto-size text to screen.** Out of the box this is on: the card scales so the
current dance's full text fits the screen. Program Perform prepares sizes in the
background as soon as it opens, including alternate dances and text-only slots.
If you reach a card before it is ready, it appears at its finished size rather
than visibly growing or shrinking. Sizes are recomputed when you rotate the
device, resize the window, or change your device's text size. So the text is as
large as it can be while still fitting. It never shrinks the figure lines, their
notes and **not counted** marks, or the dance's status line below the size of
ordinary text in the rest of the app, which follows your device's text-size
setting: a dance too long to fit at that size scrolls instead of getting smaller.
The count before each figure
(written as you choose in
[Settings ▸ Collection ▸ Figure counts](./settings.md#figure-counts)) has a
fixed largest size, so it doesn't crowd the figure: at a large
device text size it can be smaller than your usual text. It starts however you set **Auto-size Perform cards** in
[Settings ▸ Program ▸ Perform mode](./settings.md#perform-mode), and the in-view
toggle flips it until you leave Perform.

**A− and A+.** The **Decrease text size** and **Increase text size** controls step
the size down and up with no upper limit. While auto-size is active, each step
starts from the size you are reading, not a saved manual size. Your adjustment
belongs to that dance for this open Perform session, including another
appearance of the same dance or navigating away and back. Other dances keep
auto-fitting; text-only slots keep their own adjustments. Turn **Auto-size text
to screen** back on for an adjusted card to restore its automatic fit.

These adjustments are discarded when you leave Perform. If you explicitly turn
auto-size off before using A− or A+, the shared manual size is still remembered
for next time. Auto-size starts from your Settings choice each time you open
Perform.

Break slots show a centered coffee cup and break label instead of filling the
screen. Both use your chosen A−/A+ size, even when auto-size is on.

**Tap tempo** opens a silent, visual metronome: tap out the beat on the large
target to see the tempo in beats per minute and a pulse you can follow or show
the band. **Show walkthrough** — which appears when the dance has a
walkthrough written — lays it over the card until you close it or move to
another card. Its text is the same size as the card's: the size auto-size
fitted, or your A−/A+ size. A− and A+ while it is open change both together.
If the card was auto-sizing when you opened the walkthrough, the card goes back
to its automatic fit when you close the walkthrough, so a size you chose for
teaching lasts only while you teach. That teaching size is never saved; with
auto-size off, A− and A+ change the shared manual size as they always do.

**Full screen.** On a computer, this takes the window over the whole display,
covering the taskbar or Dock, and back again.<!-- keyboard --> The keyboard does the same:
**F11** on Windows and Linux, **Ctrl-Cmd-F** on macOS. **Esc** also leaves full
screen, once nothing is open on top: it closes an open panel or the
walkthrough first. It never leaves Perform, which asks first unless you have
turned that off (see [Leaving Perform](#leaving-perform)).<!-- /keyboard --> When you exit Perform,
the window goes back to how it was when you came in. If you close the app while
it is full screen, it opens in its usual window next time. Phones and tablets
have no button for this, because Perform is always full screen there.

**Caller notes.** When you perform a program, a slot's caller note appears above
the dance title, labeled *Caller note*. To hide these, turn off **Show caller
notes when performing a program** in
[Settings ▸ Program ▸ Perform mode](./settings.md#perform-mode). The note
belongs to the program, not the dance: it does not change the dance's own
calling notes, and search doesn't read it. It travels with the program, so a
[set list](./sharing.md#share-a-program) or program file you share includes
it.

## The screen stays awake

While you are in Perform mode, the app keeps the screen awake, so a propped-up
tablet will not dim or sleep partway through a dance. The moment you exit, the
screen is free to sleep as normal again.

## Move through a program

When you are performing a program, step through your slots with whichever
control suits you and your setup:

- the **Previous slot** and **Next slot** buttons at the bottom of the screen;
- the **giant edge hit zones** — tap the left edge to go back, the right edge
  to go forward — easy to hit without looking; or
- a page-turner pedal that sends the **arrow keys** or **Page Up** /
  **Page Down**<!-- keyboard -->, or those keys on a keyboard<!-- /keyboard -->.

When a card is too long to fit, **down** and **Page Down** scroll it first, and
move to the next slot only once you can see the end of the card. **Up** and
**Page Up** scroll back to the top before they go back a slot. Each press moves
most of a screen, so a pedal reads through a long card in a few presses. The
**left** and **right** keys always change slot straight away. A new slot always
opens at its top. A card that fits needs no scrolling, so every key changes slot
at once.

When you perform a single dance, the same **up**, **down**, **Page Up** and
**Page Down** keys scroll a long card, most of a screen at a time, or the
walkthrough while it is open. There is no next slot to move to, so they stop at
the top and the end.<!-- keyboard --> **Esc** closes the walkthrough, as it does when you are
calling a program.<!-- /keyboard -->

When you are calling a program and the walkthrough overlay is open, the
**Previous slot** and **Next slot** buttons<!-- keyboard -->, the keys<!-- /keyboard --> and a pedal still change
your slot, and moving to another slot closes the walkthrough. It stays closed on
the slot you reach, even if that dance has a walkthrough too. A long walkthrough
reads like a long card: **down** and **Page Down** scroll it first, and move on
only once you can see its end; **up** and **Page Up** scroll back to its top
before going back. **Left** and **right** change slot straight away. Taps are
different: while the walkthrough is open, the card behind it does not react to
a tap. A tap on the card, the edge zones included, only closes the walkthrough
and keeps your slot, as does its close button<!-- keyboard --> (or **Esc**)<!-- /keyboard -->. A tap on the walkthrough itself does
nothing.

Between the two buttons, **Slot N of M** shows where you are. A dance and its
alternates count as one slot, so stepping forward skips past the alternates.
While you are showing an alternate, the line names it, for example **Slot 2 of
9 · alternate 2 of 2**, and a screen reader reads it the same way.

**Jump to slot** lists the whole program so you can go anywhere at once — useful
if plans change mid-evening. Dances are numbered as in your set list, so a
break takes no number. Going back to a slot shows the card you last showed
there. If that was an alternate, its row says so under the planned dance, for
example **Opens alternate 1 of 2: Petronella**. When the current slot has an
[alt](./glossary.md#alt-alternate), **Show alternate** switches the card to it (and on
through any others, then back to the primary). This only changes what you are
looking at; the program itself stays as it is.

If a dance in your program has been deleted, its slot still shows the figures
as long as the dance is in Recently deleted, and both the card title and
**Jump to slot** mark it "(deleted dance)". A dance that no longer exists at all shows "Dance
unavailable" instead; your note for that slot, if you have notes turned on,
appears underneath.

## Keep time through the evening

Perform mode shows timing in a status area so you can pace yourself. For a
single dance, it shows:

- an **elapsed timer** for the dance; and
- a **pause/resume** control for interruptions.

For a program, the status area additionally shows:

- a **running program clock** for the whole evening, labeled **Program**;
- a **per-slot elapsed timer** that resets each time you move to a new slot,
  labeled **Slot**;
- the slot's planned length, when you have set one, shown as **planned N min
  (W + D)** — where W is the walkthrough minutes and D is the dance minutes
  (a length you left empty counts as 0). It is written with a plus sign, not a
  colon, so it is not mistaken for a clock;
- once the slot's walkthrough minutes have passed, the words **walkthrough
  complete**, with a running-figure icon;
- once the walkthrough and dance minutes together have passed, the word
  **over**, with a timer icon; and
- a **Pause timers** button (**Resume timers** while paused) that freezes both
  clocks for interruptions; and
- when the slot has a walkthrough length, a round **dance-start** button (a
  music note) at the end of the readout, captioned **Timing only**.

### Mark when the walkthrough really ended

Walkthroughs rarely run to the clock. When a slot has a walkthrough length, tap
the dance-start button the moment the dancers actually start dancing. Its tooltip
reads "Walkthrough done — start the dance"; once marked it becomes a filled
circle and reads "Dance started — tap to undo". Tap it again to undo a
mis-tap. You can press it early or late, while paused, or after **over** is
already showing. Its caption, **Timing only**, is a reminder that the mark
changes only this slot's timing cues; a screen reader reads it after the
button's name.

While a slot is marked:

- **walkthrough complete** follows your mark instead of the clock;
- **over** is counted from your mark plus the dance minutes, not from the start
  of the slot; and
- the readout adds how long the walkthrough actually took against its plan, for
  example **walkthrough 4:10 (+1:10)** (ran over), **(−0:50)** (finished early)
  or **(on plan)**.

If you never tap the button, nothing changes: the cues follow the clock exactly
as described above. The mark belongs to the slot you are on, so it clears when
you move to another slot, swap in an alternate or jump to a slot (the same
moments the per-slot timer restarts), and it survives reordering or inserting
slots around the one you are reading, and
[swapping the dance](#swap-a-dance) you are calling. It is session-only: it is kept when you
leave and re-enter Perform within the same session, but it is never saved to
your program or your dances.

While Perform is open, the timers keep counting when you switch to another
app, such as your music player, or when the device sleeps: coming back shows
the full time that passed. Only **Pause timers** stops them.

Timing is display-only — it helps you keep an eye on the clock but never changes
your program or your dances. The single-dance timer is on by default; to hide
it, turn off **Show timer when performing one dance** in
[Settings ▸ Program ▸ Perform mode](./settings.md#perform-mode).

## Adjust on the fly

Plans change mid-gig. When you are calling a program, **Adjust program** opens a
sheet that lets you make changes without disturbing the card you are reading.
From it you can:

- **reorder the remaining slots** (with a drag handle or move up / move down
  buttons);
- **insert a dance** with **Insert dance from search**;
- **add an ad-hoc note or break**;
- **swap a dance** for another that keeps what matters (see
  [Swap a dance](#swap-a-dance)); and
- **mark the current slot performed** (choose it again to clear the mark).

An inserted dance and an ad-hoc note both land right after the current slot, so
"play this next" is one action away. Your changes are kept however you close
the sheet — **Done**, swiping it down, tapping outside it, or **Back** — so a
hurried swipe doesn't throw away a reorder or a performed mark. Once you have
changed something, the sheet says so under its title: **Closing keeps these
changes · undo together**. If your changes cancel each other out, for example
a slot marked performed and then cleared, the line goes away again, as there is nothing to
keep. A note you typed
but didn't add yet isn't added, but it isn't lost either: it is back in the note
box the next time you open the sheet, until you add it or clear the box, for as
long as you stay in Perform. Everything you
change between opening the sheet and closing it is one change: it offers
**Undo**, and for a saved program it is saved right away. The
Undo is still offered for a moment after you leave Perform (for as long as you
need with a screen reader). On a wide screen it appears in the program's
summary, above **Edit program**, rather than over it. It is offered only while the program is as the change left
it. So if the program has been changed since, for example edited in the
builder, Undo does nothing except tell you it can no longer undo, and the later
change is kept.

Perform shows the program as it was when you opened it. If the program changes
somewhere else while Perform is open — most often when
[Device Sync](./device-sync.md) brings in an edit from another device
— your next change is usually saved on top of that edit rather than replacing
it. Perform then switches to the newer program and says so: *This program had
changed elsewhere since Perform mode opened. Perform mode now shows the latest
version, with your change.* Undo still takes back only your own change.

Sometimes your change can't be put on top, because it would land on the wrong
dance. That happens when, on the other device, a slot you changed (its note,
its performed mark or, with a swap, its dance, or any of these with an
**Undo**) was given another dance, or a slot you swapped was deleted, moved to another group, made or
unmade an alternate, or marked performed. Then none of that change is saved,
and it no longer offers **Undo**. Perform shows the program as it now is, keeps
on screen any change you made after it that is still being saved, and says
*This program changed on another device, so one of your changes wasn't saved.
Check the program and make it again if you still want it.* If you have already
left Perform, the message appears on the screen you returned to instead. A
change you are making in the adjust sheet when this happens, or when a newer
program arrives, is put on the program as it now is when you close the sheet,
unless it would land on the wrong dance in the same way: then it isn't saved,
and the same message appears.

If you have set calling history to count
only slots marked performed, this is where you mark them — see
[Programs & matrix](./programs.md#track-what-you-have-called).

**Adjust program** is only there when you perform a program. A single dance has
nothing to reorder, so it has no adjust sheet.

### Swap a dance

When the floor isn't ready for the dance you planned, swap it. **Swap this
dance** in the adjust sheet swaps the dance you are calling, and the swap
button on each upcoming dance's row swaps that one. Swap is not offered on a
dance you have marked performed, on a note or break, or on a slot before the
current one, nor on an alternate you are showing whose planned dance is already
marked performed. Swapping an upcoming dance leaves you on the card you are reading.

The swap sheet opens already searched. Its **Keep** choices come from the dance
you are swapping:

- **Same type** (contra, English or square), offered only when the program
  mixes types;
- **Same level or easier**, the dance's level and every easier one;
- **Same formation**, such as Becket;
- **No repeats**: only dances not already in tonight's program; and
- **Figures to keep**: each of the dance's figures, with the phrase it is in.
  Keep one and **In the same phrase** appears for it, and, when a single
  figure comes right before it, **With what comes before it**, which asks for
  that figure right before it too. A figure written as free text is not
  offered, since nothing can search for it.

A filter you have hidden in
[Settings ▸ Collection ▸ Collection filters](./settings.md#collection-filters) is not offered
as a Keep choice: hiding Formation, for example, leaves out Same formation.
The figure names follow the dialect of the swapped dance's own type.

The first four fill one row across the sheet when they fit (on a tablet, or a
phone turned sideways) and two rows of two otherwise, with **More filters** on
a row of its own below them. Each shows a tick while it is on. Their labels leave
out the value they keep, to fit; a screen reader hears it, for example
"Same formation: Becket (CW)".

Every Keep choice but the figures starts on; you can change which ones in
[Settings ▸ Program ▸ Perform mode ▸ Swap a dance](./settings.md#perform-mode).
The results change as you turn choices on and off, with no Search button. The
slot's own [alternates](./glossary.md#alt-alternate) are listed first, under **Your
alternates**, whatever the Keep choices, and the dance you are swapping is never
listed. **More filters** opens the full search panels with the same choices
already set, so you can change them there or add others; the row of chips
under the panel buttons then names them, as it does in the
[Collection](./collection.md#search-across-your-dances), and a chip's **✕** removes
one. From then on the panels hold your search, and **Keep** shows only **No
repeats**, which still changes which dances are left out, but never undoes
what you changed in the panels.

If you have turned on **Suggest the next dance** and **Use in Perform's Swap
this dance** (both in **Settings ▸ Experimental ▸ Suggestions**; see
[Let the app suggest the next dance](./programs.md#let-the-app-suggest-the-next-dance)),
the dances
after **Your alternates** are listed in the **Suggested** order for the place of
the dance you are swapping: compared with the dances before and after it, as if
the dance you are swapping out were not there, with a reason under each, as in
the [program builder](./programs.md#let-the-app-suggest-the-next-dance). Your
alternates stay first. Nothing is left out; the same dances are listed as
without it, only in another order. Until the order is worked out the dances
show in their usual order, and you can tap one at any time. English dances are
not ranked: they come after the others and say so, and a dance already in
tonight's program (with that Keep choice off) comes last. **Sort** offers the
usual orders too, and **Suggested** there brings this order back. With either
setting off, the swap sheet lists the dances in its usual order.

If you have turned on
[Event rules](./programs.md#check-your-program-against-your-rules) and the
program uses rules, the swap sheet also checks each dance it lists against
them, unless you have turned off **Check Perform's Swap this dance** in
**Settings ▸ Experimental ▸ Event rules** (it is on by default; see
[Rules in Perform mode](./programs.md#rules-in-perform-mode)). A dance that would break a rule if it took the place of the
dance you are swapping shows a marker with the rule's nickname if it has
one (a screen reader reads its sentence too), else its sentence, such as
*Would break: At most 1 dance matching "Petronella" in the whole program*,
and is listed after the dances that wouldn't, in any order, **Suggested**
included. The check counts the program as the swap leaves it: the dance you
swap out stays only as an alternate, which a rule does not count as planned,
so a petronella can replace the program's one petronella without a marker. A rule about
neighboring dances checks the dances on either side. **Your alternates** are
checked too: a marked one stays under **Your alternates**, after the ones
that aren't marked. Nothing is hidden, and you can still tap a marked dance
to swap it in. The dances show at once, without markers, and the markers
appear as soon as the check is done.

Tap a dance to swap it in (its **×N** chip explains the count instead). The slot keeps its note, guest caller and planned
times; only the dance changes. Swapping the dance you are calling also keeps
the slot's timers: the per-slot clock keeps counting from when you reached
the slot, and a dance-start mark you made stays on, so tap the dance-start
button twice to mark the new dance's start instead. The dance you swap in is the one being called,
so it takes the planned slot, which counts as called the way any planned dance
does, and the one you swapped out stays in the program as an unmarked
[alternate](./glossary.md#alt-alternate), which does not count (see
[calling history](./programs.md#track-what-you-have-called)):

- Swapping a planned dance, the one you swapped out becomes its first
  alternate, right after it.
- Choosing one of **Your alternates** trades the two dances: the planned slot
  takes the alternate's dance, and that alternate takes the dance you swapped
  out, keeping its place.
- If you were calling one of the slot's alternates (with **Show alternate**),
  the slot you are on becomes the planned dance, moved to the front of its
  group, and the dance that was planned becomes its alternate. The dance you
  swapped out is then the first alternate after it, or, if you chose one of
  **Your alternates**, it takes that alternate's place. You stay on the same
  card. Each slot keeps its own note, guest caller and times. In a group that
  starts with a note or a break rather than a dance, the alternate is swapped
  where it is and stays an alternate.

A swap can be undone like any other change. If another device changed the
slots it touches meanwhile, it is not saved; see
[Adjust on the fly](#adjust-on-the-fly). The swap searches only your
collection, never online.

For an English dance, **Same formation** is not offered, and its figures can be
kept but without the two phrase choices. The swap sheet says so.

## Screen readers and verbose figures

For screen-reader users, Perform mode always announces each figure in an
expanded, spoken-friendly form — clearer to hear than the terse text shown on the
card. You don't need to turn anything on for that; it is how Perform always
behaves.

The **Always show verbose figure text** setting is a different thing: it puts that
fuller wording on screen in the *dance view*, not in Perform. The
[Accessibility guide](./accessibility.md) covers this and the app's other
accessibility options.

## Leaving Perform

Choose **Exit Perform mode** and the app checks first:

> **Exit Perform?** — Leave Perform mode? Your place and the running clock
> are kept, so you can resume where you left off.

<!-- keyboard -->

On a computer, **Ctrl-W** (**Cmd-W** on a Mac) and a mouse's **Back** button
ask the same question. **Esc** never leaves Perform. Each press closes one
thing, in this order, the same whether you are calling a program or a single
dance:

1. the topmost panel or question, such as **Jump to slot**, **Adjust program**
   (and anything it opened), **Tap tempo**, or this **Exit Perform?** question,
   which Esc answers with **Keep performing**;
2. then the walkthrough, keeping your place;
3. then full screen, on a computer.

After that, Esc does nothing. To leave, use **Exit Perform mode** (the **×** at
the start of the toolbar, which you can reach with **Tab**), **Ctrl-W**
(**Cmd-W**), or a mouse's **Back** button.

<!-- /keyboard -->

When the stage theme is on, this question — like the other panels Perform
opens, such as **Tap tempo** and **Adjust program** — appears in the stage theme
too, rather than as a bright panel over the dark stage.

**Keep performing** returns you to the card; **Exit** leaves.

When you are calling a program, your place and the clock are kept for as long
as that program stays open, so you can step out to check something and choose
**Perform this program** again to pick up where you left off. You come back to
the card you were showing: the same alternate if you were showing one, or the
same note or break, with its slot timer, the paused or running clock and any
dance-start mark just as you left them. Nothing is written to your program, so
an alternate you were showing is still only shown, not swapped in.

If you edit the program in between, Perform still finds that card wherever it
now sits, even if you moved it or the same dance is in another slot too. If
the slot now holds a different dance, or a note or break with different text,
or is gone, Perform opens it (or, when it is gone, the nearest slot that is
left) with its **Slot** timer back at zero and no dance-start mark. The
**Program** clock carries on. A note on the card says what happened, for
example *The dance in slot 2 changed since you left, so its timer restarted.
The program clock is kept.* A screen reader announces it once. It
needs no tap, and it goes when you move to another card. At a large text size a
long note scrolls within its own space, so the card keeps most of the screen.

This holds when you rotate a tablet, too; if the Programs screen shows the list when you leave,
open the program again. Closing the program (choosing another one, going back
to the list, or archiving it) or performing a single dance starts the next
session fresh. So the exit check on a single dance says *Performing a single
dance doesn't keep your place, so the next time starts fresh.*

If you would rather leave in one tap, turn off **Confirm before leaving
Perform mode** in [Settings ▸ Program ▸ Perform mode](./settings.md#perform-mode).
**Exit Perform mode** and **Back**<!-- keyboard --> (and **Ctrl-W**)<!-- /keyboard --> then leave straight away. Leaving
that way keeps exactly what the question describes above: a program's place and
clock while the program stays open, and nothing for a single dance.

## Print or share a single dance

You do not have to be on stage to hand someone a dance. From a dance's detail
view you can export or print a single dance card as a PDF or as shareable text,
and the export follows your active dialect (except the role terms of a dance
whose author asked for larks and robins). See
[Share, print & export](./sharing.md#which-words-a-dance-export-uses).

## Where to go next

- **Build the program you will call:** [Programs & matrix](./programs.md)
- **Find and prepare dances:** [Collection & search](./collection.md)
- **Call in your own words:** [Dialect](./dialects.md)
- **Hand a dance or set list to someone:**
  [Share, print & export](./sharing.md)
- **Large text, high contrast, screen readers<!-- keyboard -->, keyboard<!-- /keyboard -->:** the
  [Accessibility guide](./accessibility.md) and
  [Settings](./settings.md)

Not sure what a word means? [App terms](./glossary.md) has plain
definitions for every term used across these guides.
