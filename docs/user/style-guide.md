# User-docs style guide

This guide is the contract for everything under [`docs/user/`](./). It exists so
that every guide reads as if one friendly person wrote it — a person who calls
dances, not one who writes software. If you are contributing or editing a user
guide, follow the conventions here. This document also tries to *model* the voice
and the accessibility practices it describes.

> **Audience reminder:** these docs are for **callers and dancers** using the
> app, not for developers. Developer- and design-facing material lives under
> [`docs/design/`](../design/), [`docs/adr/`](../adr/), and
> [`docs/research/`](../research/); keep the two worlds separate.

## Voice and tone

Write like a good instructor at a dance event: warm, patient and friendly, and
above all clear. The reader should come away knowing what a feature is for, how
to use it, and what to expect when they do. The maintainer set this voice on
2026-12-04: instructional writing with a warm, patient, friendly tone.

- **Clear first, then warm.** Lead with the information the reader came for.
  Warmth comes from patience and plain words, not from exclamation marks, jokes
  or chatty asides.
- **Explain, then instruct.** Open a topic with a sentence or two on what the
  feature does and why a caller would use it, then give the steps. Close with
  what the reader will see when it worked, or what to do if it didn't.
- **Second person, present tense, active voice.** Address the reader as "you."
  Say "Select **Import** to bring in dances," not "Dances may be imported by the
  user" or "The Import button will open…".
- **Short sentences, one idea each.** Prefer short paragraphs and lists. Put
  conditions before instructions ("If the dance is already in your collection,
  choose **Replace**").
- **Describe what the app does today.** Never describe history ("now",
  "used to", "since version…"), plans, or how a feature was decided. Release
  notes say what changed; the guides say what is. The one exception is a
  compatibility fact a reader needs to act on, such as which versions can open
  a backup: name the version plainly.
- **Non-technical.** Avoid jargon from the codebase (repositories, ASTs, FTS,
  SQLite, drift, enums, schemas, canonical vocabulary as an implementation
  detail). If a technical idea genuinely helps, translate it into everyday
  terms first.
- **Respectful and inclusive.** This is a community project for a diverse dance
  community. Use role-neutral language by default (see terminology below) and
  never assume a reader's experience level.
- **Encouraging, never condescending.** Assume the reader is capable and busy.
  Skip filler like "simply," "just," "easily" and "obviously": what is obvious
  to one person is a wall to another.
- **Precise about defaults and limits.** Say whether a setting is on or off by
  default, and name the exact on-screen label. A reader on stage should be able
  to trust every sentence.

## How these guides are organized

The hub, [`README.md`](./README.md), is the front door — and, because the guides
are bundled into the app, it is also the only navigation surface a reader has
in-app. Keep it working hard:

- **Group guides by what the reader wants to do**, not by app feature. The
  current groups are *Start here*, *Build your collection*, *Plan and call an
  event*, *Share and safeguard your work*, *Make it yours*, and *Look something
  up*.
- **Keep the "I want to…" table current.** Every row is a task in the reader's
  words and a link that lands on the exact heading that answers it. When you add
  a section that answers a common question, add a row.
- **Every guide belongs to exactly one group.** If a new guide does not fit,
  that is a signal the groups need rethinking — raise it rather than bolting on
  a seventh.
- **Don't add status columns or progress markers.** The hub describes what the
  app does today; anything unfinished is not documented yet.
- **Document a feature where the reader uses it, not where it is switched on.**
  An experimental feature (most sit behind a switch in **Settings ▸
  Experimental**) gets its how-to in the task guide it belongs to (Device Sync
  has a guide of its own; Suggestions, Event rules, and Weekends and series live
  in Programs; Repertoire in Collection; Calling cards in Share, print and
  export). That how-to starts by saying how to turn the feature on. The
  [Settings](./settings.md) guide is a reference: one short entry per setting,
  saying what it does and its default, linking to the how-to.

## Structure of a guide

Keep guides skimmable — a stressed caller may be reading one the night before a
gig.

- Start with a one- or two-sentence summary of what the guide helps you do.
- Use **task-oriented headings** ("Bring in dances from The Caller's Box"), not
  feature-oriented ones ("The import subsystem").
- Prefer numbered steps for procedures and bullet lists for options.
- Bold the names of on-screen controls and screens: **Collection**, **Programs**,
  **Perform**, **Settings**, the **Import** button.
- Put the most common path first; tuck edge cases and power-user details under a
  later "More options" or "Troubleshooting" heading.
- Cross-link generously to other guides and to [App terms](./glossary.md)
  rather than re-explaining the same concept in several places.

## Terminology conventions

Consistent words reduce confusion. Use these, and **link the first use of a term
in each guide to [App terms](./glossary.md)** so newcomers can get a
definition without leaving the page. Link to the term's own anchor — for example
`./glossary.md#program` or `./glossary.md#dialect` — so the reader lands directly
on that definition rather than the top of the page.

- **Caller's Compendium** — the app's full name; "the app" is fine after first use.
- **dance** — a single transcription in your **collection**.
- **library** — everything the app keeps for you: your collection, your
  programs and your settings. Backup, restore, migration and Device Sync copy
  the library, so their copy says "library". The maintainer chose this
  (2026-11-18).
- **collection** — your dances, and only your dances. It is what the
  **Collection** screen lists. Copy that is about dances alone (importing into
  it, searching it, a large imported collection) says "collection". The
  maintainer chose this (2026-11-18).
- **figure** / **move** — a single action in a dance (for example, "neighbors
  balance and swing"). Use "figure" for the entry in a dance; "move" for the
  underlying named action.
- **formation**, **progression** — describe how dancers are arranged and how they
  move on to the next couple; keep these as plain contra terms.
- **program** — an ordered set list for an event; the individual entries are
  **slots**, and an alternate dance is an **alt**.
- **matrix** — the figures-by-dances grid inside a program.
- **Perform mode** — the large-print, stage-ready calling view. This is its
  only name: not "Perform view", "program Perform" or "individual Perform". The
  nav label and the "Exit Perform?" question say **Perform**, "Perform cards"
  are the cards it shows, and everything else says "Perform mode".
- **dialect** — your personal choice of role names and wording (for example,
  **Larks/Robins** or **Leads/Follows**), applied everywhere the app shows text.
  Present it as *your words, your way* — not as a technical mapping.
- **import** — bringing dances in from another source (The Caller's Box, ContraDB,
  Caller's Companion, or a Caller's Compendium file).
- **backup / restore** — saving all your data to a single file and loading it back.

When community usage has moved on from an older term, use the current one (for
example, "shoulder round," not the older gendered term) and let [App terms](./glossary.md) note
the history. Never bake gendered role names into examples; use Larks/Robins as the
default and mention that any wording is configurable in your dialect.

## App strings: spelling and case

This section is the rule for the text inside the app itself, the English
strings in `app/lib/l10n/app_en.arb`. It was decided by the maintainer as D-4
(option c) in the October 2026 behavior audit. The guides in this folder ship
inside the app, so they follow the same US spelling, and where they quote an
on-screen label they match it exactly, case included. Sentence case is a rule
for labels and headings, not for the guides' running prose.

- **US spelling.** *color*, *canceled*, *recognize*, *customize*, *gray*,
  *neighbor*. The app already said "neighbor" and "License"; this makes the
  rest agree.
- **Sentence case.** Capitalize the first word and proper names, and nothing
  else, in titles, headers, buttons, menu items inside the app, settings rows
  and hints: "Developer options", "Back up + reset", "Recently deleted".
  Acronyms keep their capitals (JSON, USR, CCW).
- **Feature and product names stay capitalized** wherever they appear:
  Caller's Compendium, Device Sync, Custom Figures, Perform, Collection,
  Programs, Glossary, The Caller's Box, ContraDB. A label that merely
  *mentions* one ("Turn on Device Sync", "Show glossary") is still sentence
  case.
- **Exception: the macOS menu bar.** Menu-bar items follow the platform's Title
  Case convention ("New Dance", "Import Dances…"). In the ARB these are the
  `menu*` keys. Sentence case there would look out of place beside every other
  Mac app's menus.
- **Text the user types keeps its spelling.** Shorthand tokens, search syntax
  and identifiers (settings keys, ARB keys, code names such as
  `ColourDanceTheme`) are not app strings and are not renamed.
- **English only.** Danish, Dutch, French, German and Japanese keep their own
  conventions.
- **Quotes are straight.** See [App strings: straight quotes](#app-strings-straight-quotes).

`app/test/l10n/us_spelling_sentence_case_test.dart` enforces the spelling and
case rules on the English ARB.

## App strings: names, buttons and errors

More rules for the English strings in `app/lib/l10n/app_en.arb`. Where a rule
names a decision, the maintainer made it; the rest are calls made while writing
this guide, with the alternative they beat noted so a later change can reopen
them. `app/test/l10n/one_name_each_test.dart` keeps the retired wordings out.

**Names**

- **Custom Figures** is the feature, wherever it is named as a feature (the
  setting, its screen, the row that opens it). One of the user's own is "your
  figure". "Combination", "new figure" and "term" name the three kinds of
  Glossary entry, and are used for nothing else. Not "Your figures" as a
  heading, "figures of your own", "your new figures" or "your combinations".
  An earlier maintainer decision (2026-10-29) also keeps the plural "your own
  figures" in running text and "No custom figures yet" in the empty state; those
  stay.
- **Library and collection** are defined in the terminology list above. A
  Settings header must not call a subset the "library": the header over title
  sorting, figure capitalization, tags, authors and sources is **Dances**.
  (Call: "Tags, authors and sources" was rejected because it leaves out the
  display preferences under the same header.)
- **Perform mode**: see the terminology list above.

**Buttons**

- **Cancel** abandons a dialog or sheet. **Not now** defers an offer. **Dismiss**
  hides a banner. "Later", "Decide later" and "Skip" are not used for these.
  **Skip** stays where it is one of several per-item choices in an import review
  (skip this dance, skip all possible matches), and on the three offers made
  once at the end of an import (terms, shorthands, figures to add), where the
  offer does not come back, so "Not now" would promise too much.
- **Try again** is the one name for repeating a failed action, on buttons and in
  sentences. Not "Retry". (Call: "Retry" was rejected because the error
  sentences already say "try again", so one name covers both.)
- **Delete** destroys; **Remove** takes something out of a list.

**Punctuation**

- Irreversibility is always "This can't be undone." as its own sentence.
- Menu paths use one arrow, ▸: "Settings ▸ Diagnostics". This guide's
  prose uses it too.
- Write "and" in running text, not "&" or "+". Kept on purpose, because the
  space is short and they are fixed labels or names: the settings headings
  "Backup & restore", "Glossary & custom figures", "Dance details & shorthands",
  "Surface & text" and "Outline & effects"; the button "Download & install";
  "Back up + reset" on the startup recovery screen; "+" as the name of the add
  icon; and "neighbor balance & swing", an example of text the user types.
- Mark only optional fields, with "(optional)". Required fields have no
  asterisk: the form's validator says "Title is required" when one is left
  empty.

**Errors**

Every error message has one shape: what happened, whether the user's work is
safe, and what to do next. "Couldn't save the program. Your changes are still
here. Try again."

- Say "Couldn't", never "Could not", and never "Please".
- Say the work is safe only where the code guarantees it: a failed load or
  search changed nothing, and a failed save that leaves the editor open keeps
  the edits. Where nothing is guaranteed, leave the claim out and keep the
  other two parts.
- No "Something went wrong". Say what could not be done.
- Keep implementation words out of the main sentence: no HTTP status, ids, byte
  counts, "taxonomy" or "integrity check". A detail a support request needs goes
  in a separate secondary line or behind **Copy details**.
- Never show an exception's own message; map it to a localized string.

**Success feedback**

Returning to the list, or to a screen that shows the result, is confirmation
enough, so saving a program or a venue from a screen that closes shows no
message. A snackbar is for what the user cannot see afterwards: a save that
leaves them on the same screen (the embedded program editor), a bulk action, and
every delete or merge that offers Undo. A message is shown only after the write
is seen to succeed. The autosave editor has no "saved" indicator: the maintainer
ruled it out as too busy. (Call: "every save shows a snackbar" was rejected as
noisier on the screens that already show the result.)

## Writing accessibly

These docs are read by people using screen readers, high-contrast displays, and
text zoom — the same audience the app itself is built for. Model good practice:

- **Use real headings in order.** One `#` H1 per page, then `##`, then `###` — do
  not skip levels or fake a heading with bold text. Screen-reader users navigate
  by heading.
- **Write descriptive link text.** Link the words that describe the destination
  ("see the [import guide](./imports.md)"), never "click here"
  or a bare URL.
- **Don't rely on color or symbols alone.** Wherever a guide describes an icon or
  a colored marker, name it in words too — "a star, labeled *Introduced here*"
  — so the meaning survives for a reader who cannot see it.
- **Spell out abbreviations** on first use.
- **Keep tables simple** with a header row; avoid merged cells and layout tables.
- **Write for zoom and narrow screens** — short paragraphs and lists survive
  reflow better than dense blocks.

## Alt-text policy

Every image in the user docs **must** have alt text. This is not optional.
`python3 tools/site/render_user_docs.py --check` fails on an image written as
`![alt](path)` with no alt text (code examples in fenced blocks are skipped), on
alt text that is just the file name or a bare "image" or "screenshot", and on an
image file that is missing. Always write images that way: a raw `<img>` tag or a
`![alt][ref]` reference is not an image to the guide renderer and shows up as
plain text. A purely decorative image is allowed only by name, in
`DECORATIVE_IMAGES` in that script.

- **Informative images (screenshots, diagrams):** write alt text that conveys the
  same information the image gives a sighted reader — what screen it is and what
  it shows.

  ```markdown
  ![The Collection screen showing a search for "petronella" with three matching dances listed](images/collection-search-petronella.png)
  ```

- **Decorative images** (a divider, a purely aesthetic flourish that adds no
  information): mark them decorative with **empty** alt text so screen readers skip
  them. Add an HTML comment noting it is decorative if it is not obvious.

  ```markdown
  ![](images/divider.png)
  ```

- **Describe, don't transcribe.** Summarize the meaningful content; you do not
  need to read out every label. Aim for one clear sentence.
- **Don't start with "Image of…"** — the screen reader already announces that it
  is an image.
- **Captions vs. alt text:** a caption (visible text under an image) and alt text
  serve different readers; if a caption already fully describes the image, keep the
  alt text short and complementary rather than duplicating it verbatim.
- **Wireframe illustrations** (see [`images/README.md`](images/README.md)) must say
  they are wireframes in both the caption and the alt text, so no one mistakes a
  sketch for the finished screen.

## Screenshots and images

**Screenshots appear in the app, on GitHub and on the hosted Pages guide.** The
in-app reader shows each bundled image and gives screen readers its alt text. If
an image cannot be loaded, the reader falls back to the alt text as a caption.
Screen-reader and low-vision readers get the alt text, not the pixels, so a guide
that *needs* a picture to make sense is still broken for them: every
illustration remains an enhancement rather than a load-bearing step.

Write every explanation so it stands on its own words. Treat an image as an
enhancement, never as a load-bearing part of a procedure, and follow the rules
below.

- **Naming:** lowercase, hyphen-separated, `screen-topic.png` — for example
  `perform-mode-dark.png`, `programs-matrix.png`. Group a series with a shared
  prefix.
- **Format:** PNG for screenshots, SVG for diagrams and wireframes. Only PNGs are
  bundled into the app; an SVG shows as its alt text there.
- **Size and cropping:** crop to the relevant region; keep each file small (aim
  well under 500 KB). Capture at a standard zoom so text is legible.
- **Themes:** show Perform-mode shots on the dark-stage theme to convey its
  high-contrast intent; show general screens on the default light theme unless the
  guide is specifically about appearance.
- **Store images** in [`images/`](images/) and reference them with relative paths.
  The Pages build publishes these assets beside the hosted guides, and
  `tools/ci/sync_user_docs.py` mirrors them into the in-app bundle
  (`app/assets/docs/user/images/`). Run it with `--write` after adding or
  replacing an image, or the drift check fails.

## Describing platform behavior neutrally

Caller's Compendium runs on Linux, macOS, Windows, Android, and iOS/iPadOS. Write
so that a reader on any platform feels the docs are for them.

- **Lead with the neutral action, not the gesture.** Say "open **Settings**" or
  "choose **Import**," then add device-specific detail only if it truly differs.
- **Prefer neutral input words:** "select" or "choose" covers tap, click, and
  keyboard activation. Use "tap" only when talking specifically about touch, and
  "click" only when talking specifically about a mouse.
- **Name platforms in a consistent order** when you must list them: Linux, macOS,
  Windows, Android, iOS/iPadOS.
- **Isolate platform differences.** When a step genuinely differs (file pickers,
  where files are saved, share sheets), use a short per-platform list or a small
  table rather than writing separate versions of the whole guide.
- **Don't assume hardware.** Not every reader has a keyboard, a mouse, or a
  touchscreen; describe at least one non-gesture way to do anything important
  (this mirrors the app's own accessibility commitments).
- **Avoid platform-loaded verbs** like "force-quit" or OS-specific menu names
  unless the guide is specifically about that platform.

## Passages about a keyboard

The app leaves passages about a hardware keyboard out of its guides on a phone,
where they are in the way. Mark such a passage with two comments. GitHub, the
website, and the app on a tablet or computer show the passage and hide the
comments.

```markdown
Choose **Find**<!-- keyboard -->, or press **Ctrl-F**<!-- /keyboard -->.

<!-- keyboard -->

## Using the keyboard

Press **Esc** to close it.

<!-- /keyboard -->
```

- **Mark what is only about pressing keys**: shortcuts, **Esc**, moving with
  **Tab**. Don't mark the on-screen keyboard (Enter included), screen readers,
  a mouse, or a page-turner pedal, which people use with phones.
- **Read it both ways.** What is left must still be whole sentences, with no
  empty list and no link to a heading that has gone. Giving the keyboard a
  sentence of its own usually works best.
- **Around whole blocks**, put each comment alone on its line with a blank line
  above it.
- **Open and close a passage the same way**: both comments alone on their lines,
  or both inside a line. A mixed pair would run the paragraphs on either side
  together on a phone, and so would a passage inside a line that spans a blank
  line and has text after it.
- **Inside a paragraph, list or table**, a comment never comes first on its line:
  GitHub would then show the rest of that line as raw text. To hide a whole
  list item or table row, start at the end of the one before it (inside the last
  cell, for a row).
- **Don't put one passage inside another.** If a guide's comments don't pair up,
  the app shows all of it.

`python3 tools/ci/sync_user_docs.py --check` fails on comments that break these
rules, on any other HTML comment, and on text a phone shows that names one of
these keys:

- a modifier (Ctrl, Control, Cmd, Command, Alt, Option or Shift) joined by `-` or
  `+` to another key, as in Ctrl-K or Shift+F3, or one of the symbols ⌘ ⌥ ⌃ ⎋
- F1 to F24
- Esc, Escape or Tab, but only in bold or right after "press" (in any form) or
  "with", because they are ordinary words too

It does not notice anything else, such as "Tab to the button" or an arrow key, so
read those passages yourself.
`python3 tools/site/render_user_docs.py --check` fails on a link that a phone
shows to a heading it hides.

The maintainer decided that phones leave these passages out. That tablets keep
them, because many are used with a keyboard, is Claude's call. A phone is told
from a tablet by its display, not by the size of the app's window.

## App strings: straight quotes

The English strings in `app/lib/l10n/app_en.arb` use **straight** quotes and
apostrophes: `"` and `'`, never the curly “ ” ‘ ’. The maintainer chose this on
2026-10-31 (conflict 10, option "Straight everywhere") over the typographic
alternative: straight marks are the easiest to type and to search for.

- **Values only.** Keys and the `@key` metadata (developer descriptions) are not
  user-visible and are not checked.
- **English only.** Danish, Dutch, French, German and Japanese keep their own
  quote conventions.
- **Text the user types is exempt from rewriting.** If a curly character is part
  of syntax the user types, list its key under `literal` in
  `tools/ci/arb_quote_allowlist.json` with a reason. None exist today.
- **How it is enforced.** `python3 tools/ci/arb_quote_style.py` rewrites
  `app_en.arb` to the rule and is safe to re-run (it refuses to run if
  `use-escaping` is ever enabled in `l10n.yaml`, because `'` would then stop
  being a plain character). `tools/ci/check_arb_quote_style.py` fails any new or
  edited string that has a curly mark. The allow-list of earlier strings is
  empty, so every curly mark fails. The fix for a failure is
  `python3 tools/ci/arb_quote_style.py --only KEY...` on the reported keys (re-run
  `flutter gen-l10n` after it), not `--regenerate`.

## Markdown conventions

- One H1 (`#`) per file, matching the guide's title. **The in-app reader uses
  this H1 as the panel title**, so it must read well on its own.
- **Keep headings plain text.** No bold, links, or code spans inside a heading —
  the in-app reader renders headings as plain, selectable text and would drop the
  markup.
- Wrap prose at a reasonable width for readable diffs; don't hard-wrap tables.
- Use relative links between docs so they work on GitHub and in a local checkout.
- **Link to headings, not just to pages.** A cross-reference like
  `./settings.md#diagnostics` lands the reader on the answer. Anchors follow
  GitHub's rules — lowercase, spaces become hyphens, anything that is not a
  letter, number, hyphen, or underscore is dropped — so "Collection & search"
  becomes `#collection--search`. The in-app reader and the website use the same
  rules, so a link that works on GitHub works on stage and on the web.
- **Keep every heading in a guide distinct.** Two headings that reduce to the
  same anchor are ambiguous — GitHub and the in-app reader would silently
  number them, and the website build fails outright.
  Reword one of them; a heading that needs its neighbor for context usually
  reads better spelled out anyway.
- End each guide with a **Where to go next** section of onward links.
- Fenced code blocks only for literal input the reader types or file contents —
  not for UI labels (bold those instead).

## Publishing: three readers, one source

`docs/user/` is the source of truth, and it feeds **three** surfaces:

1. **GitHub** renders the Markdown directly.
2. **The app** ships it offline — `tools/ci/sync_user_docs.py` mirrors the
   guides into the app bundle.
3. **The website** serves it at
   [/guide/](https://callerscompendium.com/guide/) —
   `tools/site/render_user_docs.py` pre-renders each guide to static HTML at
   publish time (the pages are generated, never committed).

Four things follow from that:

- **After editing any guide, run the sync and commit the result:**

  ```sh
  python3 tools/ci/sync_user_docs.py --write
  ```

  A CI check fails the build if the bundled copies drift from the source.
- **Links and anchors must resolve.** The website build fails on a relative link
  to a guide that doesn't exist, a `#anchor` with no matching heading, two
  headings in one guide that collide on the same anchor, or a link to a repo
  file or folder that isn't there (`../design/serch.md`) — and the check runs on
  every PR. Links to a URL rather than a repo path are left alone. Verify
  locally with:

  ```sh
  python3 tools/site/render_user_docs.py --check
  ```

- **Write for all three.** Mark
  [passages about a keyboard](#passages-about-a-keyboard), which the app leaves
  out on a phone. A guide must read correctly on GitHub, in the app's
  panel, and on the web. GitHub, Pages and the app all show the image assets (the
  app falls back to the alt text as a caption if one cannot load, and screen
  readers get the alt text), so every image needs useful descriptive alt text
  and every procedure must stand on its own words. Headings stay plain text.
- **New guides need no registration** — every consumer discovers whatever is in
  `docs/user/`. This style guide is deliberately excluded from both the app
  bundle and the website, because it is for contributors rather than callers;
  links to it resolve to the copy on GitHub.
