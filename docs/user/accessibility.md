# Accessibility

Caller's Compendium is built to be usable at the dance, on stage, and at your
desk — whatever tools you rely on. This guide gathers the accessibility features
in one place: larger text, high-contrast themes, screen-reader support,<!-- keyboard --> full
keyboard control,<!-- /keyboard --> and small comforts like reduced motion and confirmations before
deleting. The app is built to a **WCAG 2.2 AA** commitment, with extra care given
to [Perform mode](./glossary.md#perform-mode), because that's the screen you read
on a dim stage, at arm's length, often one-handed and under pressure.

> **Finding your way around these words.** On-screen buttons and screens are
> written in **bold** — like **Settings**, **Appearance**, and **Reduce motion**.
> The first time a dance term appears it links to
> [App terms](./glossary.md), so you can get a plain-language definition without
> losing your place.

If you're brand new to the app, the [Getting started](./getting-started.md) guide
is a gentle first walkthrough. Everything below can be adjusted at any time, and
most of it lives under **Settings**.

## Bigger, clearer text

Text size matters most when you're reading and moving at the same time. Caller's
Compendium gives you two layers of control.

**System text size, everywhere.** The app respects your device's system text-size
setting throughout. If you've already made text larger in your operating system's
accessibility settings, Caller's Compendium honors that choice automatically — no
separate step needed. This is the simplest way to make every screen more readable
at once.

**Perform mode's own size control.** [Perform mode](./glossary.md#perform-mode)
adds a second layer on top of your system setting, because a stage is a special
case. Perform text starts large — sized to be readable at arm's length — and
there's a very wide range beyond that.

- **Auto-size** fits each card's text to the screen, but never shrinks the
  figure lines or their notes below your system text size; a card too long for
  that scrolls.
  It's on by default. Set how it starts under **Settings ▸ Program ▸ Auto-size
  Perform cards**, and flip it for the night with **Auto-size text to screen**
  in Perform itself.
- The **Decrease text size** and **Increase text size** buttons — **A−** and
  **A+** — step from the size currently on screen. With auto-size active, an
  adjustment stays with that dance only until you leave Perform; other dances
  still auto-fit. Re-enable auto-size for that card to restore its fit. If you
  explicitly switch auto-size off first, these buttons instead adjust the shared
  manual size remembered for next time. Neither path shrinks text below its
  readability limit; overflowing cards scroll.

On a tablet or desktop these sit in Perform's toolbar. On a phone they tuck into
its **More actions** menu, where each keeps its full text label and toggles
announce whether they're on.

For the full walkthrough of calling from the app — including these controls in
context — see the [Perform mode guide](./perform.md#set-the-stage).

**Floating buttons at large text sizes.** When a screen's floating button,
such as **New program**, would be too wide for the screen with its label, it
shows only its icon. Press and hold it, or point at it, to see its name;
screen readers still say it.

**Settings at large text sizes.** With text more than twice the default size, a
Settings row's drop-down moves onto its own line under the row's label (on a
narrow screen it does so sooner, so the label keeps room to read). With
very large text, Settings opens each section as its own page instead of showing
the list of sections beside it.

## Themes, contrast, and the dark stage

Open **Settings ▸ Appearance ▸ Theme** to choose how the app looks. You'll find:

- **System** (the theme the app starts with) — follows your device's light or
  dark setting automatically, and switches when your device does.
- **Light** — a bright theme for well-lit rooms and daytime prep.
- **Dark** — an easy-on-the-eyes theme that suits calling on a dark stage.
- **Soft dark** — **Dark** on a lighter, softer background, for when the deep
  dark background feels too stark in a lit room.
- **High contrast** — a dedicated theme tuned for strong legibility, with bold
  separation between text and background. Cards, dialogs, popup menus, bottom
  sheets, suggestion lists, the date and time pickers and buttons (icon buttons
  included) also get a visible outline, so you can see their edges without
  relying on shading. So do the lists that open from every drop-down, the
  small ones at the end of a row in **Settings** included.

There are additional palettes and custom themes to explore as well, but those
five are the ones most people reach for first — see
[Settings ▸ Appearance ▸ Theme](./settings.md#theme).

For calling on a dim stage, **Dark** and **High contrast** are the natural choices
— they keep the screen from glaring at the room while staying readable for you.<!-- keyboard --> If
you navigate with a keyboard, you'll notice that focus outlines are clearly
visible as you move between controls, and they're especially strong in **High
contrast**.<!-- /keyboard -->

**A stage theme just for calling.** Perform mode opens on its own dark,
high-contrast look — built for a contrast ratio of at least 7 to 1 under stage
lighting — without changing the theme you use everywhere else. The **Stage theme**
toggle stays in Perform's toolbar even on a phone, so it's always one reach away,
and its tooltip says which state you're in: *Stage theme on — tap to use app
theme*, or *Stage theme off — tap for dark stage*. Your choice is remembered, so
once you've set it for the hall you call in, it's there next time.<!-- keyboard --> With the stage
theme on, the keyboard focus outline in Perform, and in its dialogs and sheets, is
the stage's own bright yellow, whichever theme you use elsewhere. On an **Undo**
message, in any theme, the outline takes the message's own accent color, so it
stands out from the message's background.<!-- /keyboard -->

## Using a screen reader

Caller's Compendium works with the screen reader on your platform:

- **VoiceOver** on macOS and iOS/iPadOS
- **TalkBack** on Android
- **Narrator**, **NVDA**, or **JAWS** on Windows
- **Orca** on Linux (best-effort support)

Screens are labeled so a screen reader can describe them meaningfully. As you
work, the app announces changes you'd otherwise have to see:

- Search result counts and selection counts are announced as they change, so you
  know how many matches or selected items you have.
- Moving a [slot](./glossary.md#slot) or a [figure](./glossary.md#figure) is
  announced as it happens.
- With event rules on (**Settings ▸ Experimental ▸ Event rules**), the program
  builder announces its Rules summary, such as "1 rule not met", when it
  appears and whenever the number changes.
- A [dance](./glossary.md#dance)'s figure list, the
  [program](./glossary.md#program) [matrix](./glossary.md#matrix) grid, and dance
  details all read as structured, spoken-friendly text. For example, a figure
  reads as its full spoken wording along with its beat count, whether it is
  [left out of the count](./authoring.md#figures-that-arent-counted) and whether
  it progresses.
- On the [Repertoire](./collection.md#see-your-repertoire-at-a-glance) page,
  each row reads as one sentence with its number, such as "swing: in 212 of
  640 dances, 33 percent; 48 calls in this period". The bars beside the rows
  are only decoration and are not read.

**Verbose figure text.** Turn on **Settings ▸ General ▸ Always show verbose figure
text** (off by default) to display the full spoken-style wording of each figure on screen in the
dance view — not only through a screen reader. This helps screen-reader users
confirm what's shown, and it's just as useful for anyone who prefers plain, spoken
wording over terse notation.

**In Perform, you don't need to turn anything on.** Perform mode always announces
each figure in its expanded, spoken-friendly form, whatever that setting says, so
what you hear on stage is always the fuller wording.

A brief, honest note: screen-reader support is real and actively maintained, but
we don't claim that every corner of every screen is perfectly covered. If you hit
a spot that reads poorly, we'd genuinely like to hear about it — see
[Help us improve](#help-us-improve) below.

<!-- keyboard -->

## Using the keyboard

You can drive Caller's Compendium from the keyboard without reaching for a
pointer.

**Quick search.** Press **Ctrl-K** (or **Cmd-K** on macOS) from anywhere except while performing (Perform mode) to open a
search box over whatever you're doing. Start typing to filter your dances and
programs, use the **up** and **down arrow keys** to move through results, press
**Enter** to open the highlighted item, and press **Esc** to close.

If you open a dance over an unsaved editor and select one of its tags, the
editor asks before leaving, just as **Back** does. **Keep editing** returns to
your editor and leaves the Collection search unchanged. **Discard** continues
to the Collection and adds the tag automatically; you do not need to select
it again.

**Shortcuts.** These work on a computer, and on a phone or tablet with a
keyboard attached. Use **Ctrl** on Linux, Windows and Android, and **Cmd** on a
Mac, iPhone or iPad:

- **Ctrl-S** (**Cmd-S**) saves the dance or program you're editing, as its
  **Save** button does. In the program builder it works on both tabs: on the
  **Matrix** tab it first takes you back to **Build**, as **Save** does.
- **Ctrl-N** (**Cmd-N**) starts a new dance.
- **Ctrl-F** (**Cmd-F**) puts the cursor in the search box of the tab you are
  on, and selects what's already there: the **Collection**'s dance search, the
  **Glossary**'s move search, or **Settings**' search over setting names. Over an
  open page, such as a dance, a figure or **Manage venues**, it opens Quick
  search; on a narrow screen, where a **Settings** section opens as its own
  page, it goes back from that section to the Settings search bar instead. In
  the **Guide**, it opens **Find** in the guide you have open, with the cursor
  in its search box; **Esc** closes Find and puts the keyboard focus back on its
  button (see [Read these guides inside the app](./README.md#read-these-guides-inside-the-app)).
  **Settings** opened as a page of its own, such as from **Row display…** in the
  **Collection**'s ⋮ menu or from a dance's calling history, works as the
  Settings tab does, and in the guide you open from its **About**, it opens
  **Find**.
  On **Programs**, which has no search box of its own, it opens Quick search.
- **Ctrl-A** (**Cmd-A**) selects every dance in the **Collection**'s current
  results and starts selecting if you weren't. It works while the keyboard focus
  is in the list of dances; in the search box it selects the text, as usual.
  Dances your filters hide are not selected. Pressing it again leaves everything
  selected.
- **Ctrl-,** (**Cmd-,**) opens **Settings**.
- **Ctrl-Z** (**Cmd-Z**), while an **Undo** message is showing, presses its
  **Undo**, wherever the keyboard focus is. In a text field it undoes your
  typing instead, and in the dance editor it undoes your last edit (see
  [Undo and redo](./authoring.md#undo-and-redo) for the editor's redo keys).
  It does nothing while a dialog covers the message, or once you've moved to
  another tab.
- **Esc**, or **Ctrl-W** (**Cmd-W**), goes back. If a menu, a list of
  suggestions, or a dialog you could close by clicking outside it is open, it
  closes that first (a dialog holding text you have typed stays open, so that
  text is not lost; use its **Cancel**). Otherwise it leaves
  the page you're on, as the back button does, so an editor with unsaved
  changes asks you first. A mouse's **Back** button does the same.

Ctrl-N and Ctrl-, take you out of whatever page you're on, and so does Ctrl-F
from a Settings section page, which goes back to the Settings search bar. If
that page is an editor with unsaved changes, it asks about them first; answer,
then press the keys again. They do nothing while a dialog is open. While
performing, Ctrl-N, Ctrl-F and Ctrl-, do nothing, and Esc closes an open panel,
then the walkthrough, then leaves full screen, and never leaves Perform
([Leaving Perform](./perform.md#leaving-perform)); Ctrl-W and a mouse's Back button leave Perform as the back button
does, asking first while **Confirm before leaving Perform mode** is on
([Settings ▸ Program ▸ Perform mode](./settings.md#perform-mode)).

**Moving with Tab.** When **Tab** or an arrow key moves the keyboard focus to a
row hidden under a screen's floating button, such as **New dance**, the list
scrolls so the row sits clear of the button. On the very last rows of a list
there may not be room. In **Settings**' search, **Enter** on a result moves the
keyboard focus to that setting
([Finding Settings](./settings.md#finding-settings)).

**The menu bar on a Mac.** The **Caller's Compendium** menu has **Settings…**
(Cmd-,) beside the system's About, Services, Hide and Quit items. **File** has
**New Dance** (Cmd-N), **Import Dances…** and **Close** (Cmd-W, which goes
back). **View** has the system's full-screen item, **Window** has Minimize,
Zoom and Bring All to Front, and **Help** has **User Guide**. **Import
Dances…** and **User Guide** have no shortcut key. There is no **Edit** menu.
Cmd-C, Cmd-X, Cmd-V, Cmd-Z and Cmd-A still work in text, and right-clicking
text offers **Copy**. The system's own items (About, Hide, Quit, full screen,
Minimize and the like) are named by macOS, so the app's language setting
doesn't change them.

**Moving through Perform mode.** In [Perform mode](./glossary.md#perform-mode),
move between [slots](./glossary.md#slot) with the arrow keys, or with **Page Up**
and **Page Down**. When a card is too long to fit, **down** and **Page Down**
scroll it to the end before moving on, and **up** and **Page Up** scroll back to
the top before going back. The **left** and **right** keys always change slot.
When you are performing a single dance there is no slot to move to, so those
keys only scroll a long card.
These work alongside the on-screen next and previous controls and the large edge
zones, so you can use whichever suits you. On a computer, **F11** (**Ctrl-Cmd-F**
on macOS) takes Perform full screen and back, and **Esc** leaves full screen
without leaving Perform, once no panel or walkthrough is open. When you are calling a program and a dance's walkthrough overlay is
open, those keys still change slot, and that closes the walkthrough. **Down**
and **Page Down** scroll a long walkthrough to its end before they move on, as
they do a long card, and **up** and **Page Up** scroll back to its top first.
**Esc** closes the walkthrough without changing slot, wherever the keyboard
focus is in Perform, toolbar included, and so it does when you are performing a
single dance. The walkthrough's text
follows the card's text size, so A− and A+ change both.

**Figure actions menu.** Tab to a figure's **⋮** button and press **Space** or
**Enter** to open its actions menu. Focus lands on the first action you can use,
the **up** and **down** arrow keys move between actions (skipping any that are
unavailable, such as Move up on the first figure), **Enter** runs the highlighted
one, and **Esc** closes the menu and returns focus to the **⋮** button.

**Add figure menu.** Open it with **Space** or **Enter** and focus lands on its
first choice: **Enter** picks **Add figure**, and the arrow keys reach **Add
figures from text…**, **Add meanwhile**, **Add modifier**, **Add sequence**,
**Add heading**, **Add comment** and **Add diagram**.

**A figure's Move box.** As you type, the **down** and **up** arrow keys move
through the suggestions. The one you are on is marked, and a screen reader says
it; **Enter** chooses it. **Esc** closes the list, and pressed again closes the
figure. Until you press an arrow key, **Enter** takes what you typed; see
[How the Move box chooses](./authoring.md#how-the-move-box-chooses).

**Drop-down fields.** Tab to a drop-down field (in an editor, a dialog, the
**Collection**'s search or **Settings**) and press **Enter** to open its list, the **up** and
**down** arrow keys to move through it, **Enter** to choose, and **Esc** to
close it without changing anything. Some also let you type to narrow the list;
see [Choosing, reordering and copying](#choosing-reordering-and-copying).

**Always know where you are.** As you move through controls with the keyboard,
the one with focus gets a solid outline drawn just outside it — in the theme's
accent color, or a thicker yellow ring in **High contrast** — so you can always
see which control has focus. Text fields show the same ring as their border. The
outline appears only while you're using the keyboard, not when you tap or click.

On a highlighted background, such as an information notice or the open insertion row
and banner in a program, the outline and the buttons' borders switch to that
background's own text color, so focus stays visible there. The Online search button
while it's on keeps its usual outline, which sits outside it, and only its own border
changes.

<!-- /keyboard -->

## Choosing, reordering and copying

**Drop-down fields that let you type.** A drop-down field with a long list (a
dozen entries or
more, such as months, days, numbers and currencies), or one that grows with your
own data (your dialects, tags, difficulty levels, custom fields and their
options, every figure in the glossary, the moves a dialect can rename), also
lets you type: start typing and the
list narrows to the entries that match. Only choosing an entry changes the
field; text you typed without choosing is put back when you move on. On a phone
or tablet those fields bring up the on-screen keyboard when you tap them; the
others open their list. The exceptions are the dance editor's level, date
(month and day) and custom-field drop-downs, and a figure's drop-downs (such
as who swings, or which hand) wherever you set them: the dance editor,
defaults in **Settings**, and the **Glossary**. On a phone or tablet these
never bring up the keyboard, however long the list; you scroll it and choose.
On a computer you can still type to narrow them. A few long lists only scroll on
every device: a dance's **Formation**, the dialect editor's **Add a dancer
term…**, and a figure's details in the **Collection**'s **Advanced** panel.

**Reordering without dragging.** Program slots and figures also offer **move-up**
and **move-down** actions, and figures additionally offer cut and paste, so you
never *need* to drag them. The settings lists you can reorder, such as matrix columns,
difficulty levels and program templates, have the same **Move up** and
**Move down** buttons beside each item, as well as drag handles. After you use
one, a screen reader says where the item now is, such as "Intermediate moved to
position 2 of 5".

**Right-click.** On a computer, right-click a dance in the **Collection**, or a
program in **Programs**, to open its **⋮** menu.

**Selecting and copying text (Windows, macOS and Linux).** On a dance's page,
drag across any text to select it, then right-click it and choose **Copy**.
**Select all**, in the same menu, selects everything on the page.<!-- keyboard --> The keys are
**Ctrl-C** (**Cmd-C** on macOS) to copy and **Ctrl-A** (**Cmd-A**) to select
everything.<!-- /keyboard --> A figure's beat count, its **not counted** mark and
the tags are left out of a copy. Screen readers announce each figure as a single
item, so they can't select part of a figure; use **Copy dance** for a figure's
full text. Phones and Perform mode don't offer text selection.

## Motion, deleting, and other comforts

A few smaller settings and behaviors round out the experience:

- **Reduce motion** (**Settings ▸ General**) dampens non-essential animation. If
  you've already turned on *Reduce Motion* (or *Remove animations*) in your
  device's system accessibility settings, the app honors that automatically — you
  don't have to find this switch first. Turn the in-app switch on to
  switch off the app's animations and the fade between themes even when your
  device allows motion: screens, dialogs, date pickers and bottom sheets then
  appear at once instead of sliding or fading in, and expanding sections open
  without animating. On iPhone and iPad you can still swipe in from the edge of
  the screen to go back. Turning it off stops the app removing its own animations, but
  cannot restore animations your device's setting has already shortened.
- **Confirm before delete** (**Settings ▸ General**) adds a prompt before these
  deletes you can undo: a dance or a program from its **⋮** menu, from its own
  screen, or from Collection's selection mode, and a venue, custom field, tag,
  author, source, shorthand, dialect, custom theme, walkthrough snippet,
  learned figure, matrix column, program template or saved search, and an event rule when
  Event rules is on under **Settings ▸ Experimental**. It does not cover
  deleting a difficulty level, which is immediate with **Undo** even with this
  setting on (a level used by a live dance cannot be deleted), or the swipe
  shortcut: swiping a row in the Collection or Programs list reveals a
  **Delete** button, and tapping that
  button deletes straight away. Deleting a learned figure asks even with this
  setting off when it changes how other lines are read. If you want a dance or program delete to ask
  first, use the **⋮** menu rather than the swipe. Regardless of this setting, those deletes
  offer **Undo**, so a slip is recoverable either way. A delete that can't be
  undone (permanently deleting from **Recently deleted**, or deleting one of
  your own Glossary entries or figures) always asks first and says "This can't
  be undone."
- **Undo prompt** (**Settings ▸ General**) sets how long the **Undo** message
  stays on screen: 2, 5, 10 (the default) or 15 seconds, or **Until I close
  it**. Whatever you choose, the message also stays while you point at it with
  a mouse, and its full time starts again when you move away.<!-- keyboard --> The same goes
  for moving to its **Undo** button with the keyboard. Each key you press also
  starts its full time
  again, so it doesn't go while you're tabbing toward it; and you needn't tab
  there at all: **Ctrl-Z** (**Cmd-Z** on a Mac) presses its **Undo**.<!-- /keyboard --> With a
  screen reader running, it stays until you act on it or close it. A change
  nothing else can reverse (deleting a venue, tag, dialect or custom theme,
  or renaming or merging a tag, for example) keeps its **Undo** when another
  **Undo** message replaces its own: the new message says "Undo also
  reverses 1 earlier change.", and its **Undo** reverses both. If the app
  takes its message away itself, or the message is in one of two
  side-by-side panes and the window narrows to one, its **Undo** comes back
  after whatever message shows then. A message without an **Undo** that
  goes away by itself, shown before that **Undo** has finished coming back,
  goes first too, unless it would still have to wait for you to close
  another message, or going first would make an **Undo** that would
  otherwise go by itself wait for you to close one.
- **Meaning is never carried by color alone.** Statuses and special slots — like
  an [alt](./glossary.md#alt-alternate) — always include an icon and a text label as well as
  color, so nothing depends on being able to distinguish hues. That holds for the
  programming matrix with **Show phrase labels** on too: an alert, star or flag
  stays beside the ordered phrases to mark a collision, debut or opening move.
  The screen reader still announces every applicable state. That holds for the
  colors you choose yourself too: a formation or tag you have colored still shows
  its name, and the app picks a black or white label for it automatically so the
  text stays readable whichever color you pick.
- **Scrolling puts the on-screen keyboard away.** On an Android phone or
  tablet, an iPhone or an iPad, drag any list or page with your finger and the
  on-screen keyboard closes, so it
  isn't covering what you want to read. A list of suggestions under a box
  you're typing in scrolls without closing it.
- **Perform mode keeps the screen awake.** The display won't dim or sleep
  mid-dance while you're calling.
- **Comfortable touch targets.** Controls are sized to be easy to hit, and the
  large edge zones in Perform give you generous, forgiving areas for moving
  between slots.

## Help us improve

Accessibility is an ongoing commitment, not a finished checkbox. Everything
above is available today, and real-world use is the best way to find what can
still be better. If a screen reads awkwardly, a control is hard to reach, or
something doesn't work the way it should for you, please
[open an issue](https://github.com/ibanner56/CallersCompendium/issues/new/choose)
or email [compendium@contra.dance](mailto:compendium@contra.dance). Every report
helps make the app better for everyone.

## Where to go next

- [Perform mode](./perform.md) — large-print calling, **A−**/**A+**,
  **Auto-size**, and the stage theme in full context.
- [Settings](./settings.md) — where **Appearance**, **Reduce motion**, verbose
  figure text, and other options live.
- [Dialect](./dialects.md) — how figures are worded and how
  [dialect](./glossary.md#dialect) affects what you read.
- [Programs & matrix](./programs.md) — building and reordering the
  [matrix](./glossary.md#matrix)<!-- keyboard --> by keyboard or pointer<!-- /keyboard -->.
- [Write & edit dances](./authoring.md) — the editor, including entering figures
  by typing, and undo.
- [Getting started](./getting-started.md) — a first tour of the app if you're new
  here.
