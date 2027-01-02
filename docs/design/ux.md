# Design: UX — information architecture & core screens

*Roadmap item 1.11 · v0.1 (2026-07-10). Conforms to
research/accessibility-baseline.md; every screen below ships with semantics
annotations and keyboard/AT acceptance criteria in its implementation issue.
Visual design: Material 3 adaptive (Flutter), light/dark/high-contrast themes.*

## Information architecture

```
┌ Collection (default)   – the dance library
├ Programs               – event set lists
├ Glossary               – built-in figure reference, with the user's notes,
│                          terms, and own figures, combinations and new
│                          figures with their own wording (off by default,
│                          Settings ▸ Glossary & custom figures; #695, #709,
│                          #1023)
├ Perform                – performance mode (entered from a program or dance)
└ Settings               – dialect(s), data sources, custom fields, appearance
```

- **Phones held upright** (window below 720 px; most phones on their side are
  720 px or wider and get the rail, the smallest stay below it): bottom navigation (Collection, Programs,
  Glossary when turned on, Settings, Guide);
  Perform is a mode, not a tab — entered explicitly, exits back to context.
  There is no combined search of dances and programs on the bottom-bar
  layout: the Collection's own search field is its search, and the Programs
  list's app-bar search covers programs only (maintainer, 2026-11-18).
  Ctrl/Cmd-K still searches both.
- **Tablets and desktop** (720 px and wider): left nav rail, whose Search and
  Guide buttons take the destinations' pill (filled only while selected; Search
  never is). The rail scrolls when its contents are taller than the window,
  with Guide pinned below the scrolling part (#1919); on Android and iOS in a
  short window (under 480 px tall, a phone on its side) Guide is instead the
  last item in the scrolling content, so it no longer takes room from the
  destinations (#3159; no scrollbar or fade is added). Desktops, tablets and
  taller windows are unchanged. Search's ⌘K / Ctrl K hint shows only when a
  hardware keyboard is likely present: always on macOS, Windows and Linux, and on iOS and Android
  from the first letter, Tab, Control, Command or Alt key until the app is
  next hidden (sent to the background or the screen locked), then again from
  the next such key (keys an on-screen keyboard or Android's volume and Back
  buttons also send do not count). The in-app guide leaves out its passages about a
  hardware keyboard on a phone (maintainer): Android or iOS on a display with a
  shortest side under 600 px, whether or not a keyboard is attached. A tablet keeps
  them, in split screen too, as many have a keyboard (Claude's call). The page, Find and links all use the shortened text; the docs/user style
  guide ("Passages about a keyboard") says how to mark one. On a desktop, the "Horizontal navigation
  bar" setting in Settings ▸ Appearance (off by default) moves the
  destinations, then Guide, into a bar across the top, with the brand at its
  leading edge and Search at the far right; its "Navigation bar size" setting
  draws the tabs at the rail's scale (Full size, the default: icon pill, label
  underneath), or with the icon beside the label (Medium), or smaller
  (Compact). Both sync, so every desktop has the same choice; a phone or
  tablet ignores them. From
  900 px, list/detail split panes, where the row open in
  the detail pane carries a `primary` bar down its left edge (plus a `primary`
  title; `selectedRowShape`, issue #2156 — a bar and not a fill, because the
  gallery palettes leave text no contrast to spare for a fill under it). In
  Collection batch selection mode the bar marks the checked rows instead, on
  every width;
  global search shortcut
  (Ctrl/Cmd-K); and a desktop keyboard map (PLAT-7), bound to Control and
  Command alike (in a macOS text field Ctrl-F and Ctrl-N keep moving the
  cursor): Ctrl/Cmd-S saves the open dance or program editor,
  Ctrl/Cmd-N opens a new dance, Ctrl/Cmd-F focuses the current tab's search box
  (the Collection, the Glossary or Settings; on a narrow-layout Settings
  section page it goes back to the Settings search), opens Find in the open
  guide on the Guide (#3086; global search if no guide has loaded); a Settings
  opened as a page of its own (a link from another page, see Settings links)
  focuses its own search box, and in the guide its About opens it opens Find
  (`PageSearchScope`); and it opens global search on Programs and over other
  pushed pages, Manage venues and the other pages a Settings section opens
  included; Ctrl/Cmd-A selects every dance in the
  Collection's current results (only while focus is in the list, never in a
  text field, and it never deselects), Ctrl/Cmd-, opens Settings, and Esc or
  Ctrl/Cmd-W goes back. A mouse's Back button goes back too, and a right-click
  on a Collection or Programs row opens that row's ⋮ menu. "Back" closes
  whatever a tap outside would close first (a menu, a sheet, a text field's
  toolbar or an autocomplete's options), then leaves the page as system back
  does, so an editor with unsaved changes asks first. New dance, Settings and
  the macOS menu bar's Import and Guide leave pushed pages first through each
  page's own back guard, stop at one that would ask (and ask it), and do
  nothing while a dialog is open or while performing. On macOS a small menu bar (PLAT-8) runs the same commands:
  Settings…, File (New Dance, Import Dances…, Close), View (the system's full
  screen item), Window and Help (User Guide). It replaces the template menu
  whole, so there is no Edit menu; text editing keys and the selection
  right-click menu still work. The binding table is
  `app/lib/src/widgets/app_shortcuts.dart`.
- Responsive breakpoints, one set for every screen (maintainer, 2026-11-18;
  `app/lib/src/theme/app_breakpoints.dart`), measured on the window: below
  720 px, bottom bar and one pane; 720–899 px, rail and one pane (an 11-inch
  iPad in portrait, at 820 pt, is here), Settings included; from 900 px, rail
  and list beside detail, Settings' section list beside the open section, and
  the program builder's picker beside its slots. From 720 px a desktop with
  the horizontal navigation bar on shows that bar instead of the rail; the
  bands are unchanged. Same screens, adaptive
  layout, no separate "mobile app". Below 600 px (Material 3's compact width)
  app bars fold secondary actions into "⋮" and dense widgets take their phone
  form. Settings opens on General; its section list is as wide as its
  longest label (180–280 px), and when even one word of a label would not fit
  at 280 px (very large text) Settings keeps its one-pane layout rather than
  break the word. A window under 480 px tall (a phone in landscape) is short:
  there each screen's labelled floating button ("New dance", "Edit") folds to
  its icon, with the label as its tooltip and screen-reader name. It folds the
  same way wherever the extended button, measured at the current text size and
  language, would be wider than the space it floats in less the side insets
  and its 16 px margin on each side (large text, a long translation, a narrow
  pane; #3153). With Settings ▸ Appearance ▸ "Dance details beside the
  figures" on (off by default), a dance's page and
  its editor split once the dance's own pane, not the window, is 1,000 px
  wide (#2231; `AppBreakpoints.sidePanel`). It syncs, so every device has
  the same choice; a pane under 1,000 px stays one column.

## Screens

### 1. Collection (browse + search)
- Virtualized list. Each row (`DanceListTile`, shared with the dance
  picker; #3095, option A, maintainer decision) has a title line (title,
  Status chip, the "can't be read" warning), one detail line of plain text
  joined by " · " (authors, formation, level, mixed level, mixer, ★ rating;
  it wraps, never ellipsizes), and one chip line of what you act on: ×N first
  (it opens "About calling history"), then tags (filters), then
  list-enabled custom fields. In a row, a tap on a chip that is a button does
  that chip's job, and a tap anywhere else does what the row does: opens the
  dance, or adds it in the picker. ×N is a button in both, tags only in the
  Collection; in batch selection
  it and the tags are plain chips and the tap ticks the row. In the Collection
  a long press on ×N or on the dance-form circle starts multi-select; on a
  tag, "+N more" or
  the ⋮ button it shows that part's tooltip (maintainer decisions, #3101; a
  screen reader hears only the count and "About calling history", the rule
  itself being in the dialog and the hover tooltip). During Perform the dialog
  has no **Calling history settings** button, so Settings never opens over a
  performance (the implementing session's call). The chip line folds by measured width onto one
  line at default text size into "+N more", which says what it hides, opens
  in place and folds back with "Show less"; each screen keeps which rows are
  open by dance ID, in memory only. Every value follows its card-field group;
  no row has a fixed height. Option A did not settle the rest, which agents
  decided for #3095, not the maintainer. The orchestrating agent decided:
  "Show less"; the "+N more" wording; the detail, title and chip lines wrap
  rather than cut short; the picker's preview and add buttons stay as they
  were; "+N more" and "Show less" still work in batch selection; and the
  formation is written in words with no glyph, so Becket rows lost their
  quarter-turned icon. The implementing session decided: "+N more" and "Show
  less" take compact chip padding, so a phone's picker row fits; focus moves
  to the chip that replaces the one pressed; and the detail line takes the
  primary text colour wherever the secondary one would read below 4.5:1 on a
  focused row or in a sheet. A user's formation colour fills the leading
  dance-form circle, its glyph black or white by `readableForegroundOn`, with
  a thin ring; in batch selection, where that circle is a checkbox, it is a
  small dot before the formation instead (maintainer decision, #3095). The
  ring and the dot's edge are `onSurfaceVariant`, not `outline`, because
  `outline` misses 3:1 against focused or sheet rows in most gallery palettes;
  and a row whose card fields hide the formation shows no colour, so colour is
  never the only cue (both the implementing session's calls).
  Sort by title/author/recently-added/last-called; opens in the saved
  default sort (Settings ▸ Defaults) and direction (ascending or descending,
  the sort's natural direction unless changed there, issue #1841), or in
  whatever sort and direction were last used if "Last used" is selected there
  (issue #895). Sort survives crossing the
  list/detail split-pane breakpoint (e.g. a tablet rotation), which used to
  discard the list's state.
- Search bar = unified FTS; **filter panel** for structured search: formation,
  progression, author, tunes, tags (with an "Untagged" chip, and an "All tags
  / Any tag" choice once two are picked, FIND-14), calling history
  (Called / Not called, narrowed by venue and time window;
  `history-filters.md`), custom fields, and figure queries ("contains
  petronella in B1", "chain **then** swing") built with a friendly query
  builder (ContraDB ez-query lesson: common cases one-tap, advanced tree
  behind "advanced").
- Under the row of search tools, a row of active criteria (#3087) names each
  Filters selection as a removable chip ("Tag: Workshop"), built from the
  search state itself; the whole chip removes only that one, and screen
  readers hear symbols spelled out and a "removed" announcement. It stays on
  one line at default text size, filled edge to edge, folding what doesn't
  fit into "+N more" (which opens Filters); By phrase and Advanced each show
  as one chip that opens its panel, never split and never folded (maintainer
  decision). It takes no space with no filter on, and the dance picker
  shows the same row (a host's event-rule marks and its dances left out by
  id are not criteria). The search box's ✕ is labelled for all it clears:
  text, Filters, By phrase and Advanced.
- The search tools' toggles keep their ⌄/⌃ chevrons only while the row,
  measured from the labels at the current text size, fits with them; when it
  wouldn't, the chevrons go (maintainer decision, #3087), and if it still
  doesn't fit the row wraps. The open tool has a 2dp primary-colour border
  in both modes, since its fill alone is under 3:1 against the bar.
- The row of search tools (with the online source selector and the row of
  active criteria) and the result count are pinned headers in the
  Collection's scroll view; the open tool's panel scrolls between them. Each stays pinned only while the pinned headers
  together cover at most half the list's viewport, so large text on a short
  screen falls back to scrolling (`PinnedWhileRoomSliver`).
- Search input is dialect-canonicalized; result counts announced politely to AT.
  The calling-history facet follows the active caller and performed-only scope;
  it is omitted when that scope has no qualifying calls.
- Which filter sections appear is a per-user display preference (Settings ▸
  Collection ▸ Collection filters, issue #1419), applied to the Collection page
  and the dance picker alike. It is a deny-list of section ids
  (`collection_hidden_facets`), so every filter — including a custom field
  created later — is shown until hidden. Hiding is display-only: it clears the
  facet's current selection, but a hidden section that holds a selection (the
  detail page's tag chip selects one) stays visible until it is cleared, so no
  control-less filter can narrow the list. When every available section is
  hidden the panel says so rather than reporting an empty collection.
- Actions: new dance, import, duplicate, batch tag, level, rating, status, tunes, custom field and delete (with Select all over the
  current results; picks a search hides stay selected and are counted as "not
  shown", N4). Group by category stays on while selecting; each section
  header carries a tri-state checkbox for its shown rows, as one semantics node
  with checked/mixed state and a tap action (N4-S2). Each row's ⋮ menu also
  offers Duplicate, Add to program, Add tags (one dance, same picker and Undo
  as batch tag) and Delete (#1416). Add to program opens a sheet whose pinned
  first row creates a new program with the dance. Its list shows open programs
  first (soonest event, then last edit), a status on each row, Performed ones
  collapsed under "Performed (N)", and a search over title and venue above eight
  programs (N3-A2). A program already holding the
  dance, as a main slot or an alternate, is marked "In this program" and asks
  before adding it again (N3-A1; `docs/design/add-to-program-sheet.md`).

### 2. Dance detail / card
- Header: title, authors with the composed year ("Pat Shaw (1951)"),
  interpreters with the interpreted year on their own line ("Interpreted by
  Cecil Sharp (1916)"; either line shows a year alone, labelled, when there
  are no names), formation, meter, key and an English dance's tempo (one
  labelled line, only when any is set; "Counted in 2" follows the meter
  where the dance states a beats per bar the meter does not and its phrases
  agree in beats per bar, #2970), hook, tags, status banner (any status but Active),
  provenance line ("via The Caller's Box · CC-BY-NC").
- Figure table grouped by derived section (A1…), a progression icon (exports print ¶), then
  each figure's count in a column just before its words, at every width (#2231),
  written as Settings ▸ Collection ▸ Figure counts says for the dance's form
  ("8 beats", "8", "(8)"; an English dance "4 bars", "8 beats" or its bars
  "5–8"); dialect applied. The editor's summary rows and Perform use the same
  leading column, and a screen reader hears the count in words. With
  Settings ▸ Dialect ▸ Canonical figure text on (off by default), a switch flips
  between the canonical and dialect views where they differ: under a dialect other
  than Canonical, or when the dance borrows a figure that another form's dialect
  rewords. A `meanwhile` container (#590/#594) renders its
  concurrent sides joined by "while" on one row with a single shared beat
  count — never split, never double-counted.
- Sections after the figures include tunes and, when set, the Barnes
  reference ("Barnes books").
- Below the figures, or in a pane beside them (Settings ▸ Appearance ▸ Dance
  details beside the figures, on a wide page, #2231): calling notes, links (source/video/related), calling
  history (from every program the dance is in by default; only from programs
  with the slot marked performed when *Require "mark performed"* is on, and an
  alternate counts only once marked performed either way), custom fields.
- Actions: edit, duplicate, add-to-program (same sheet and marker as the
  Collection row menu), print/share, Perform this dance.
- Text selection (desktop only, N5-S1; `docs/design/selectable-text.md`): on
  Windows, macOS and Linux the body is one `SelectableContent` region, so a drag
  selects across the title, hook, figures, notes and links, and a secondary tap
  shows Copy / Select all. Tag chips, the figure counts with their "not counted"
  mark and the import-gap badge are `SelectionContainer.disabled`; phones and
  Perform are unchanged.

### 3. Dance editor
- **Keyboard-first figure entry** (the CC "Insert Call" lesson): type-ahead move
  picker — typing "sw" offers swing; Down marks it and Enter accepts it with its
  defaults (who/beats). Without the arrow keys, Enter takes what was typed and
  never completes it: a shorthand with that token, then the option named exactly
  by it ("star" is star, not star through; audit AUTH-8), then a line when all
  of it reads, then an option also known by it ("ocean wave" is pass the ocean).
  Part of a name, its start included, is text like any other, so text the app
  does not recognize is seen to be that, and the app can ask what it means
  ([ADR-015](../adr/015-learning-a-callers-wordings.md)). The maintainer decided
  this on 30 December 2026. Until then Enter took the first option that
  contained the text, so `N swing` was a meltdown swing and `men` a promenade;
  the arrow keys chose an option too, but nothing showed it, and the first press
  passed over the first option. *(Agent's calls: a shorthand named for a move
  comes before the move, as its editor warns and as the box for whole lines read
  it, where a Move box took the move; another name counts as a name, after a
  line, so that `cast off` keeps its direction; the same rule holds in every
  figure's Move box, a combination's included, where text that names nothing is
  put back; and a box that only chooses a move, as in search, still takes the
  first option.)* Any other text is read as a whole line and its figures replace
  the row (free-text entry, #419, #1177). A line the app can't read stays in the
  row as text, and the row asks which figure it is (ADR-015 §5). Escape closes the options, and the
  figure when none are showing. Add figure adds an empty row with its Move box
  open, so a new figure and an old one are typed the same way. The maintainer
  asked for this on 29 December 2026. Before then free-text entry was a switch
  in Settings, off by default, and with it on Add figure opened a separate box
  for whole lines, with no move suggestions; the switch and the box are gone. A
  new dance starts with eight stand stills of 8 beats unless the caller saved other
  starting figures (the maintainer, 2 January 2027, undoing #3394's empty start,
  which had carried #1177's rule for the switch over to everyone). They hold
  places: added figures take the first ones left (the maintainer, the same
  day). Add figure opens the first, and figures added as text, or a group, use up
  as many as their beats fill, going in together where the first was. *(Agent's calls: a
  place filled in part keeps the beats left over; a heading, comment or diagram
  from the menu still goes at the end; a figure typed over a stand still replaces
  that one only; and a stand still that the caller has changed, typed or
  duplicated, or that is in a dance already saved, is a figure like any other, as
  nothing tells it from one they meant.)* In the editors of a shorthand's and a combination's figures, and
  inside a group, a line is not read. There, too, Enter keeps text that is no
  name as typed, but in a combination, which holds no custom figure. Leaving a
  Move box without Enter (another box, Save, Undo, closing the row or the
  phone's sheet, Ctrl-Enter) applies only an exact name or a shorthand and puts
  anything else back (audit AUTH-1). A top-level row whose box opened empty, a
  new row or a stand still, has nothing to put back, so leaving it does what
  Enter would (the maintainer, 30 December 2026). *(Agent's calls: that a stand
  still counts as empty; that the exception stops at rows that read lines, so a
  group's sides and the shorthand and combination editors are as they were; and
  that a computer's window losing focus is not leaving the box, so a half-typed
  line waits in it.)*
  Tab cycles named params with sensible defaults from the taxonomy; a running
  total for the whole dance against its phrase structure under the figures
  (overflow = inline warning, not error; with a heading among the figures, how
  many times through the count comes to, and no warning,
  [ADR-014](../adr/014-lines-that-are-not-steps.md) §4). Full entry of a standard dance must be achievable in <1 min without
  the mouse.
- **From Title to the figures**: on a new dance, the Title field's keyboard
  action is Next, and it opens the first figure still to fill (a blank row
  or a stand-still placeholder from the starting figures) with its Move
  box focused, or adds the first figure. What follows Title on the page takes no typing (the setup
  panel's header, or a picker), so plain focus traversal would close a
  phone's keyboard under a Next key. The figures need not be built yet (the
  form is a lazy list, and the setup panel may be open above them): Next
  scrolls toward them until they are, and an open figure is opened anew so
  its Move box takes the focus. On an existing dance, or a new one whose
  figures are all set, the action is Done, which moves focus on as plain
  traversal does. Tab still walks the page in order. Known limit: a
  keyboard already open keeps the key it opened with if the figures change
  meanwhile (Flutter does not send a changed action to an open keyboard);
  what the key does is still decided when it is pressed.
- Unrecognized figure = just typing free text where no move matches; a beats field
  sets the figure's duration; lingo-line feedback (recognized terms underlined,
  discouraged struck) as you type.
- Figure reordering: drag handle **plus** move-up/down buttons + cut/paste
  (WCAG 2.5.7).
- **Meanwhile (simultaneous figures)**: a figure row's overflow menu can group
  it with the next row into one 2–6-side concurrent group, each side authored
  with the same figure editor and one shared beats field for the whole group;
  removing down to 1 side auto-collapses back to a plain figure (#590/#593).
  Until the author types a count there, the field follows the sides: the
  longest side's, or a modifier group's core's (audit AUTH-11).
- **The user's own compound figures** (#709), while Custom Figures is on: the
  move picker of a top-level row lists matching ones first, marked as the
  user's own in words. Picking one makes the row an editor-only placeholder —
  the figure's name and one editor per parameter, narrowed to the values it
  accepts, with progression and note but no walkthrough or wording override —
  which is never grouped into a container and is expanded into
  ordinary figures when the dance is saved, or kept as an unrecognized figure bearing
  its name when it no longer expands.
  Both lists, compounds and new figures, offer only entries tagged with the
  dance's form (untagged ones count as contra).
- **The user's own new figures** (#1023), while Custom Figures is on: offered
  the same way, and inside meanwhile, modifier and sequence children too.
  Picking one makes
  the row a free-text figure carrying a soft reference to it, seeded with its
  defaults and default beats; the row edits one value per declared parameter
  (choices by their labels) and its beats (not inside a meanwhile side or
  modifier child, whose group owns them; a sequence step keeps its own), with progression and note but no line of its own, walkthrough or
  wording override. The row reads with the figure's current wording, and a save
  stores that line beside it. A row whose figure is gone says so and keeps its
  line.
- Metadata form with author pickers (choreographer table), formation
  picker, custom fields.
- **The setup panel** keeps the figures near the top of the page. Under the
  Title, the rest of Details (credits, Type, Formation and its detail,
  Progression, the improper and mixer flags, Rating, a square's own fields,
  an English dance's Barnes reference (under its credits), Key and Tempo, and
  the More about the set and Phrase structure panels) is one panel,
  *Credits, formation and music*, that folds to a summary of at most two
  lines: the authors, Type, Formation, the improper and mixer flags, the
  phrase structure as typed, the Meter, and an English dance's Key. Inside
  it, the **Phrase structure** panel folds the same way, to the structure's
  labels and beats in all (`A1 A2 B1 B2 · 64 beats`, or *Free form*), and
  holds the same fields for every form: the phrase rows (Phrases, Bars per
  phrase, Beats per bar), the Meter, and the formula field; an English dance
  adds Counted in beside the Meter (its own stored count, not the rows'
  Beats per bar, which are part of the phrase structure's text) and Name the
  phrases, whose named phrases take the rows' place. Key, Tempo and the
  Barnes reference show for an English dance only, and a square's own
  fields for a square only; the dance keeps those it has whatever its form,
  except Tempo and the Barnes reference, which another form clears on save. It starts folded on an existing dance, and on a new dance where the
  form is narrower than 600 px; a new dance on a wider form starts with it
  open. Its fields stay mounted while folded, so a save validates them, and
  a save that finds an error inside opens it (and the Phrase structure
  panel, for an error in there), as it opens More details, and
  without the opening animation, so the field is in its final place when it
  is scrolled into view.
  An English dance's **More about the set** panel folds and opens the same way,
  to the formation in words. It holds what the Formation field's names leave
  out (ADR-009 §8.4): set size, couples, trios or single dancers, minor sets,
  Becket, the couples that start improper and the finishing order.
  The decision is made once per editor: built again after a lazy list let
  it go, the panel keeps the state the caller left it in. Inside, fields
  share rows where they fit (Type, Formation, Formation detail and
  Progression at 200 px each, Meter and Counted in, and Key and Tempo, at
  150 px,
  scaled with the text), an English dance's two credit lines share one row, and the
  improper and mixer flags are filter chips with their explanations as
  tooltips, rather than two-line checkbox rows. Measured in a widget test
  (`app/test/dance_editor_figures_offset_test.dart`, which fails when the
  figures move, so update both together) of an English dance, in the test
  font, so they are layout figures and not what a device's own fonts give: the
  Figures header sits 790 px from the top of a 1000 px wide window for a new
  dance with nothing yet entered (panel open) and 246 px for an existing one
  (panel folded); on a 390 px phone it is 270 px for both (panel folded).
- **Name pickers** (Authors, Interpreted by, Tags) are multi-select
  dropdowns: the closed field reads the chosen names as text, and opens a
  list of every name with a checkbox, a search box that narrows it, a row
  that creates a typed name nobody has, and (for people) an edit button per
  row. They replaced a row of removable chips over a type-ahead, which the
  maintainer found cluttered and hard to use (22 November 2026). The list
  drops down under the field on a wide window and is a bottom sheet on a
  phone or short window, above the keyboard.
- **A figure's Who list** (an English figure's `who`, a `dancerList`) is the
  same dropdown, without the create row or edit buttons (and, on a phone or
  tablet, without the search box, so it never brings up the keyboard): its rows are the
  selectors in the vocabulary's order, and the closed field reads the picked
  ones in the order picked. It replaced a wall of over forty filter chips,
  which the maintainer called "a disaster" (23 November 2026).
- **Field labels**: a text field or dropdown carries a floating label inside
  the field (Title, Type, Formation); a name picker (authors, tags) or a
  repeating group of fields (tunes, links, sources, related dances, custom
  fields) keeps a heading above it, because a floating label belongs to one
  field, not a group.
- **Width**: content is left-aligned and fills the window; it is not capped or
  centred. A 760 px centred column was tried in v0.9.0-beta and reverted
  because it left too much of a wide window empty. A figure's count leads its
  words instead, so it stays beside them however wide the window is
  ([#2231](https://github.com/ibanner56/CallersCompendium/issues/2231)).
- Autosave drafts; explicit save commits; undo history.

### 4. Programs list & builder
- List: the "this week" strip, the type chips, the count line and the rule
  under them are the list's first item and scroll away with it; nothing above
  the rows is pinned, so at large text they never take the list's room
  (#3153). As one item, a screen reader counts the header once, before the
  programs.
- List: sort by title/recently-updated/event date; opens in the saved default
  sort and direction (Settings ▸ Defaults, added by issue #895 — Programs
  previously had none; the direction control by issue #1841, natural unless
  changed), or the last-used sort and direction if that mode is selected.
  Survives crossing the
  list/detail split-pane breakpoint, same as Collection above.
- Archived programs are hidden from the list. The ⋮ menu's **Show archived**
  (just above Recently deleted) lists them too, marked with an "Archived"
  chip, and then reads **Hide archived**. The choice is session-only: it
  survives opening programs and the builder and crossing the breakpoint, and
  resets when another top-level destination is chosen or the app restarts.
  A row's ⋮ menu offers Archive (Unarchive on an archived row) after
  Duplicate; the summary and the builder offer it after Duplicate too, and
  archiving there leaves the program as Delete does. On the wide layout, the
  open program also closes when it stops being listed (archived from its row
  or elsewhere, hidden by Hide archived, or by the Show archived reset when
  Programs is left), including a selection handed over by a rotation. Restoring a program from Recently deleted
  unarchives it; a delete's Undo does not.
- Select programs (#2349, Experimental, off by default): with Settings ▸
  Experimental ▸ Weekends and series on, the list's ⋮ menu starts with
  **Select programs**. Selection mode follows Collection's
  ([bulk-selection.md](bulk-selection.md)): a checkbox leads each row (tapping
  the row toggles it; no swipe, row ⋮ or chevron), New program is hidden, and
  the selection bar has a close button, a live-region "{n} selected" title, one
  action, **Combined view** (an icon with a tooltip, enabled from two programs;
  its tooltip says so while disabled), and a ⋮ holding Show archived, so archived programs can be
  added. The type chips stay. A checked program the chips or Hide archived stop
  listing stays checked, and the count line adds "{n} selected ({m} not shown)"
  with **Deselect those not shown** (N4-1); a deleted program is dropped. The
  selection is session-only: it ends when another top-level destination is
  chosen or the setting is turned off.
- Combined view (#2349): a full-screen page, not a navigation destination,
  with **Matrix** and **Repeats** tabs, worked out from the selected programs
  and re-worked when one changes; nothing is stored and no callers are shown.
  Matrix is the program matrix over every dance, programs in event-date order,
  one day's by start time (untimed after timed; undated last, by title), each program a block under a heading row with its
  title and date in up to two lines, the whole label a long-press away when
  that cuts it (a header to assistive technology; on the phone layout each
  dance chip names its program instead). No row shows the 1st/2nd section badge.
  Program boundaries separate dances as breaks do, so the adjacent-dance alert
  never crosses programs; Introduced here is computed once across the set. The
  hide-column, phrase-label and hide-alternates controls and the PDF export
  are the program Matrix tab's, scoped to this page. Repeats lists every dance
  in two or more selected programs with each program, date and position
  ("dance 3", "alternate for dance 3"), and an "Only an alternate in some" chip
  when the dance is only an alternate in at least one program ("Only an
  alternate" when it is in every one).
- New program (#2337): with two or more program templates, New program first
  opens a short bottom sheet titled "Start from a template", listing the
  templates in the user's order with the Default template first and marked
  "Default", and **Blank program** (first and marked when it is the default,
  otherwise last). Dismissing the sheet cancels. With zero or one template
  there is no sheet: the builder opens on the Default template, so the common
  case costs no extra tap. The templates are managed in Settings ▸ Defaults ▸
  Program defaults ▸ Program templates, a full-screen manager that floats
  **New template** once it has a list (the empty state carries its own
  button), reorders by drag or move up / move down, and offers Rename,
  Duplicate and Delete (with Undo) from each row's ⋮ menu.
- Builder: two-pane — program (ordered slots) | collection picker with the
  same filter panel as Collection, including caller-scoped Called / Not called
  history filtering, and Collection's Search in, sort (session-only, opening in
  the Collection default sort and never written back) and card-field choice;
  online search takes Search in's Title / Author / Figure as Collection does
  (FIND-7, PRES-15; shared controls in `widgets/collection_search_controls.dart`). A sustained primary press is an optional, temporary preview
  shortcut: a picker result replaces the program pane while held and a dance
  slot replaces the picker pane while held. Each eligible result and dance slot
  also exposes a visible, keyboard-operable **View details** action that opens
  an explicitly closable, read-only preview; short taps keep their add/import
  behavior.
- Suggested (#2343, #2344, Experimental, off by default): with Settings ▸
  Experimental ▸ Suggestions on, the builder's pickers' Sort menu ends with
  **Suggested** (never in Collection). It ranks the current results off the UI
  thread for where the dance will go: the end of the program, the place a
  pending add before/after a slot lands, or the slot Replace… fills (that
  slot's dance left out). Until the ranking for the current place arrives the
  plain order shows with the header spinner and rows stay tappable, also after
  the place moves (an insertion started or cancelled), so a ranking is never
  shown for a place it was not made for; if ranking fails, the plain order stays with an inline notice
  (info icon and text) above the list. A dance already in the program sinks
  to the bottom with the reason "Already in this program", never removed. It is never the opening sort, hides the direction arrow (a ranking
  has no direction) and lasts until another sort or the picker closes. Each
  ranked row carries a one-line reason (the top one or two, lightbulb icon,
  text not colour; a neighbour reason names the dance and the side, "…as
  *Chorus Jig*, after it") and a **Why?** icon button whose dialog (AppMotion
  animation) lists every reason with an up or down arrow (a screen reader
  hears "Raises it" / "Lowers it"; a reason that moved nothing has an info
  icon). Settings ▸ Experimental ▸ Suggestions holds the toggle, **Use in
  Perform's Swap this dance** (shown while it is on, off by default; see
  [suggestions.md](suggestions.md)) and **What suggestions look for**: Off / A little / A lot per factor as segmented
  buttons, the curve shape and venue window as dropdowns, and Reset to
  defaults; no numbers. With Event rules on too and rules applied (#2345), a
  dance that would break one at that place carries a marker above its reason
  line, rule icon plus "Would break: *rule title*" (the rule's nickname, else
  its sentence, #2530; screen-reader label "Would break the event rule: …",
  which reads a nicknamed rule as "*nickname* (*sentence*)", #2535),
  and is listed after every unmarked dance;
  **Why?** lists the rule first. The ranking shows unmarked first and the
  marks follow when the check finishes. See [suggestions.md](suggestions.md).
- Event rules (#2340, Experimental, off by default): with Settings ▸
  Experimental ▸ Event rules on, the Build tab's button row (after Add note
  and Insert break) gains **Rules** ("Rules (2)" with two applied). It
  opens a picker sheet titled "Rules for this program": a pinned **New
  rule…** row first (it opens the rule editor and applies the saved rule;
  when the search matches nothing it reads **New rule "*typed*"…** and
  starts the rule with that nickname); above eight rules a **Search rules**
  field under it (#2341; the add-to-program sheet's threshold, no autofocus)
  that keeps the rules whose nickname or sentence holds every typed word,
  folded as the Collection's search folds; then a checkbox per rule in
  **Rule order** (My order or Most used), titled by its nickname with the
  sentence under it, or by its sentence alone. With the keyboard up the
  sheet lays out as the add-to-program sheet does (§4.5 of
  `docs/design/add-to-program-sheet.md`): it drops its
  title and holds New rule… to two lines, so the pinned row, the field and
  the list stay in view. Ticks apply at once (at
  most 64 live rules; a deleted rule's id makes room first, and once full the
  sheet says so above the list). Each program change re-checks the applied
  rules (one query per rule restricted to the program's dance ids), as does a
  write to any table a check reads (rules, saved searches, dances, calling
  history, or what a search resolves against; the search context is kept
  until one of its own tables changes) and, when a rule is broken or
  needs attention, a collapsible **Rules strip** sits under the warnings card:
  "1 rule not met" / "1 rule needs attention" (rule icon plus text, never
  colour alone), its summary a live region, so a screen reader hears it
  arrive and change, as it does the warnings. Expanded, each broken rule shows its sentence, the count or
  the breaking neighboring pairs, the dances involved, and for an alternate
  "If you call *X*"; each rule needing attention names what is missing and is
  not checked. Involved slots carry a marker in the slot row, icon plus
  "Breaks a rule" (or "Breaks a rule if called" on an alternate), with a
  screen-reader label naming the rules ("Breaks the rule if called: …" on an
  alternate; a nicknamed rule read as "*nickname* (*sentence*)", #2535).
  Nothing blocks Save, Perform or
  export. Off, no button, strip or marker is built and nothing is checked.
  The manager (Settings ▸ Experimental ▸ Event rules ▸ Manage rules, also
  linked from Settings ▸ Program while on) is a full-screen list of rules
  (nickname over sentence, or sentence) with a **New rule…** FAB (folding
  in a short window or where its label won't fit; while there is no rule the
  empty state carries the button instead, and a failed read shows Try again, as in the other
  managers), delete with Undo, and reordering by a drag handle and Move up / Move down (#2341); the
  editor picks a saved search (dropdown), At most / At least / None
  (segmented), a count, the scope (radios), and an optional nickname, with
  the sentence previewed live. **Rule order** (a dropdown under the same
  Experimental section) picks My order or Most used for the picker.
- Slots: dance slots + free-text slots (break, waltz, announcements); **ALT
  flag** renders as an indented alternate under its primary (color + icon +
  text, never color alone). A free-text slot's overflow menu offers **create a
  dance from this**, opening the dance editor pre-filled from the note and
  linking the slot to the saved dance (issue #881). A non-break note slot also
  offers **Replace…**, clearing the note while preserving its timing details.
  A dance slot's edit dialog offers **Replace…**, swapping its dance via the
  collection picker while preserving the slot's note/guest caller/planned
  minutes/mark-performed status (issue #964).
- Insert: every slot's overflow menu offers **Add a dance before** and **Add a
  dance after**, after the compact row's move up / move down / View details /
  cut (D-2's order is unchanged) and before Edit slot (#2339). Below the
  two-pane breakpoint it opens the collection picker sheet titled "Add before
  *dance*" / "Add after *dance*", which closes on the first pick; in two-pane
  the inline picker shows an "Adding before *dance*" banner with Cancel and
  the target's alternate group is highlighted. The chosen dance, an online
  import included, is inserted as a primary at a group boundary — before the
  group's primary or after its last alternate, never inside it; an
  alternate's menu targets its primary's group, and a break or note is a group
  of one (`Program.insertSlotAtGroupBoundary`). The insertion is one-shot: the
  next add goes to the end. The banner, sheet title and announcements name
  the group's primary as it is at that moment; cutting that primary ends the
  insertion, as does dropping below the two-pane breakpoint while the banner
  is up, and either is announced. It is announced ("Added *X* before *Y*");
  Cancel and the menu items meet the 24 px target minimum and are
  keyboard-operable.
- Reorder: drag + non-drag alternative; slot notes inline. A primary and its
  alternates reorder as one stack: the primary's handle (or its move up / move
  down) moves the whole stack past the next one, and nothing drops between a
  primary and its alternates. An alternate reorders within its stack; dropped
  outside it, or moved past either end, it opens a dialog: make it a primary
  there, or an alternate of the dance just above (offered when that is another
  stack not led by the break), or cancel. Below the 600dp
  compact breakpoint (or in a program pane narrower than the full row), a slot
  row keeps only its drag handle and overflow menu; move up / move down lead
  that menu, followed by View details and cut. This is maintainer decision
  D-2 of the October 2026 UX audit: "(a) Drag handle and ⋮ only. View, Up,
  Down and Cut move into ⋮, with Up and Down first." It is recorded in
  [maintainer-decisions-2026-10-29.md](../dev/audits/2026-10-behavior/maintainer-decisions-2026-10-29.md).
- **Matrix view** tab: figures × dances grid computed from structured data
  (moves as columns, per-dance presence + program-debut and dance-first-figure
  highlights) — CC's
  programming matrix without the manual checklist. Horizontally scrollable,
  row/column headers pinned, AT-navigable as a table. When columns overflow,
  the pinned header strip shows a gradient-plus-chevron edge cue on whichever
  side(s) have more content, so off-screen columns are discoverable without
  relying on colour alone. A pinned **Formation** column (icon + text, plain —
  no colour tint) sits next to the dance-title column so each dance's
  formation stays visible while scrolling through moves; the compact
  (phone-width) view surfaces it on each dance chip instead, visually only for
  non-default formations to avoid clutter, always via semantics for screen
  readers. The programming-matrix PDF export mirrors the same pinned
  formation column. A transient **Show phrase labels** control shows ordered
  phrase labels (A1, A2, B1, B2…) alongside the highest-priority alert, star or
  flag, replacing only ordinary presence checks in both layouts;
  custom and compound columns retain their markers. Each figure of your own
  whose uses render live has a column of its own while Custom Figures is on,
  labelled by its name, which takes phrase labels and flags repeats like a
  built-in move (#1023); otherwise its uses are in the custom column. The control is editor-owned,
  survives Matrix/Build switches and window resizing, resets when the editor
  closes, and does not affect PDF output or the legend. The legend is not
  pinned: it heads the matrix's scroll in both layouts (a `NestedScrollView`
  header), so a drag scrolls it away before the matrix moves. Pinned, at
  3.12x text it was taller than a 375x667 phone's Matrix tab with a
  notes-only dance in the program, and left the compact view no room (#3152
  F-18).
- Build and Matrix tabs: icon above label while the label's line fits under
  the icon in Material's fixed 72 dp tab (to about 2.3x text); beyond that,
  label only, each tab grown to its label with 13 dp above and below. Where a
  label is wider than its half of the bar, the bar scrolls (`isScrollable`,
  start-aligned) rather than fading the label. Keys, order and screen-reader
  names are the same either way (#3152 F-19).
- Header: event date/venue/notes; duplicate program; print/export (PDF, text);
  the event date and its Set date/Change button share a line when they fit,
  and the button drops below the date when they don't (#3152 F-17);
  "mark performed" stamps performedAt on called slots (feeds calling history).

### 5. Performance mode
- Full-screen card: current dance, huge type (user-set size, no upper bound;
  bold follows the device setting, and font and line spacing are fixed, as
  [accessibility-baseline.md](../research/accessibility-baseline.md) allows), 7:1 contrast themes (dark-stage default), wake-lock on.
  The header adds the composed year to the authors line, the interpreters and
  interpreted year on their own line, the dance's meter (with "Counted in N"
  where it states a beats per bar the meter does not and its phrases agree
  in beats per bar), key and tempo on one
  labelled row when any is set, and its Barnes reference on a labelled row
  of its own ("Barnes: BIII p. 92") when set. A `meanwhile` container
  (#590/#594) shows both concurrent sides on one card row joined by "while",
  on their single shared beat span; the screen-reader announcement reads the
  pair as one continuous "A while B" phrase.
- Full screen (PLAT-9): phones and tablets go immersive for the whole view.
  Desktop offers a toolbar toggle plus F11 (Ctrl-Cmd-F on macOS). Esc has
  one order in program and single-dance Perform (#3130): the topmost sheet or
  dialog, then the walkthrough, then full screen, and never Perform itself.
  Ctrl/Cmd-W and mouse Back reach Perform's exit confirmation, as system
  back does, while **Confirm before leaving Perform** is on (the default); with it off, all three leave at once. The app-wide shortcuts
  (Ctrl/Cmd-K, -N, -F, -,) do nothing while performing. Exit restores the window's entry state, and no
  window frame is persisted while the window is full screen.
- Navigation: giant next/prev hit zones at screen edges (44pt+), on-screen
  prev/next buttons, arrow keys/page keys, jump-to-slot overview. There is no
  swipe (horizontal drag) navigation: a swipe does not change slot. ALT dances
  one tap to swap.
  ↓/Page Down scroll an overflowing card to its end before advancing, and
  ↑/Page Up scroll to its top before going back; ←/→ always change slot, and a
  new slot opens at its top (PLAT-10). A single dance's Perform view has no
  slot to advance to, so those four keys only scroll its card (or its
  walkthrough while that is open), stopping at the ends.
- Zero destructive actions reachable; exit via deliberate gesture/button with
  confirm by default (Settings ▸ Program ▸ Perform mode, **Confirm before
  leaving Perform mode**). Optional: per-slot timer/clock display.
- On-the-fly: reorder remaining slots, insert from quick-search, add ad-hoc
  note, swap the current or an upcoming dance — all in an "adjust" sheet,
  never disturbing the reading view.
- **Switch dialect**: choices in either Perform view last only until that view
  closes, never changing app defaults or the program's saved dialect. A program
  remembers one choice per dance form (Contra for text and breaks). The checked
  menu names the form and says "This performance only" before selection; the
  accessible trigger also names the selected dialect. Without a valid session
  pick, use the program's named dialect for that form if available, otherwise
  its active app dialect. Borrowed-figure wording keeps its active home-form
  source (see [dialect.md](dialect.md)).
- Swap a dance (#2346): the swap sheet opens already searched, with Keep chips
  seeded from the dance (same type in a mixed program, same level or easier,
  same formation, no repeats, and figures with same-phrase and
  with-what-comes-before refinements). The first four have short labels and fill
  the sheet's width, on one row when they fit and two rows of two otherwise
  (maintainer decision), with More filters on a row of its own; their
  semantics name the value each keeps (#3087). Defaults are a setting; the slot's
  alternates are listed first; two taps with the defaults; the swapped-in
  dance takes the group's primary (an alternate being called is promoted)
  and the swapped-out dance an unmarked alternate, so calling history counts
  only the dance called; Undo restores the program exactly.
- Swap ordered by suggestions (#2348, Experimental): with Suggestions and its
  **Use in Perform's Swap this dance** both on, the swap sheet opens in
  **Suggested** for the swapped slot's place, with no extra step: Your
  alternates first and unranked, the results below with the builder's reason
  line and **Why?**. Same dances either way; the plain order shows, tappable,
  until the ranking arrives. With either off, as #2346.
- Swap checked against event rules (#2347, Experimental): with Event rules and
  its **Check Perform's Swap this dance** both on (the second on by default)
  and rules applied, each listed dance, Your alternates included, that would
  break a rule in the swapped slot carries the builder's marker (rule icon
  plus "Would break: *rule title*", screen-reader label "Would break the
  event rule: …" with a nicknamed rule's sentence too, #2535) and is listed
  after the unmarked ones, in any order and
  within Your alternates. The results show at once, unmarked and tappable;
  the marks follow. Nothing is hidden; rows keep their 44 pt targets. With
  either off, or no rules applied, as #2346.

### 6. Settings
- **Dialect manager**: named dialects, preset picker, role/move term editor
  with live preview + collision validation; discouraged-terms list editor;
  quick-switch also exposed on dance card / perform screens.
- Data sources: import from file (CC .USR, JSON) and published collections
  (Settings ▸ General ▸ Import). The snapshot URL(s) and update check planned
  here were cut with the hosted snapshot (storage.md, "Tables (abridged)").
- Appearance (theme gallery — System / Light / Dark / High-contrast plus
  IDE-inspired palettes; see ux-modernization.md §4A); backup/export. Custom
  field definitions are managed from the Collection's ⋮ menu, and text size
  follows the system (Perform has its own size controls, §5).

## Cross-cutting UX rules

- **Rows ending in a labelled button** use `TextActionTile`, which moves the
  button below the text when a long label, a narrow row or large text would
  squeeze the title, or `SettingsActionRow`, which decides by the row's width
  and the text size. A bare `ListTile.trailing` never wraps.
- **Settings links** (#3128): beside a control whose behaviour a setting
  governs, one route to that setting, with words that say how far it reaches: a
  line with a button where the page has room, a menu item where the control is in
  a menu, and no new "About" dialogs (maintainer decision). The routes are the
  matrix's hidden-columns line (straight to the Matrix columns editor), the dance
  page's Manage dialects…, Recently deleted's Change how long, the Sync now
  message's Sync settings, the Collection's Row display…, and "About calling
  history". A link only navigates; it never changes a setting. Those that open
  Settings share `openSettingsAt`, and none opens it over Perform.
- Undo/soft-delete everywhere (a deleted dance or program waits in Recently deleted, for
  30 days unless Settings ▸ General ▸ Keep recently deleted items for says
  otherwise), destructive confirms only where undo is impossible. One named exception, by maintainer decision
  (N3-4): the add-to-program sheet asks "Add it again?" before adding a dance
  the program already holds, though the add is undoable. Cancel keeps the sheet
  open. The program builder's picker asks the same question while Settings ▸
  Program ▸ Repeated dances is Ask first, by a later maintainer decision
  (2026-12-27). Other flows do not cite the exception.
- **One rule for delete**, in `utils/confirm_delete.dart`: Undo wherever the
  data can be restored, one shared permanent-delete confirmation for
  everything else, swipe-to-delete left as it is, and a setting for how long
  the Undo prompt stays, which also stays while hovered or focused:
  - A delete whose data can be restored deletes at once and offers Undo:
    dances, programs, tags, authors, sources, venues and custom fields
    (database rows), and shorthands, dialects, custom themes, walkthrough
    snippets, learned figures and matrix columns (settings values; Undo writes the removed
    entry back). It asks first only through `confirmDeleteIfEnabled`, when
    *Confirm before delete* is on, or when the delete changes something the
    caller can't see there (`effects`), as deleting a learned figure can change
    how other lines are read (ADR-015 §8, question 22).
  - A delete nothing can bring back confirms every time through
    `confirmPermanentDelete`, which adds "This can't be undone." and is not
    switched off by *Confirm before delete*.
  - Swipe-to-delete never asks: the swipe reveals a Delete button that takes a
    second tap, and that tap is the confirmation.
  - Deleting a saved difficulty level also skips the optional confirmation:
    an unused level deletes immediately with Undo, which restores its ID,
    label and list position. A live dance reference blocks deletion; a
    Recently deleted dance keeps its reference to the tombstoned level.
    Removing a row from an unsaved draft is not a saved-item delete.
  - Every confirmation that removes, resets, overwrites or discards uses
    `destructiveFilledButtonStyle` and names its action ("Delete", "Reset",
    "Replace", "Disconnect"), never "Continue" or "OK". "Delete" destroys;
    "Remove" takes something out of a list without destroying it.
  - The Undo prompt (`utils/undo_snack_bar.dart`) stays for the user's *Undo
    prompt* setting (10 s unless changed; `undo_prompt_seconds`), stays while it
    is hovered or keyboard focus is inside it, and never times out with a
    screen reader running or when the user chose "Until I close it".
- Empty states teach: while the sample dance is the only one, the first-run
  Collection shows a **Bring your dances in** card offering **Import dances**,
  **New dance** and **Browse published collections** (the hosted snapshot it
  first proposed was cut; see storage.md).
  - Every screen and pane that can be empty uses `EmptyState` (a glyph, a
    heading that screen readers can jump to, a body, at most one action), not a
    bare line of text; a short list inside a section of a larger screen uses
    its `inline` form. A one-line note remains for a small list inside a
    dialog or a field group, and for read-only and Perform views, where
    nothing can be added. Where there is something to create, the body names the
    button ("Choose New shorthand to add one.") and the action is that button;
    where entries come from elsewhere, the body says where.
  - A screen whose whole body failed to load uses `LoadErrorView`: Retry when
    trying again can succeed, Back when the thing is gone and the screen has
    somewhere to go back to, so a failure is not a message with no button. A
    pane with nowhere to leave (the wide Collection's detail pane) shows the
    plain message, since the list beside it is the way on.
  - The brand mark is a quiet touch on empty states, as the Programs list and
    the "select a dance" and "select a program" panes show it; the other empty
    states lead with a muted glyph.
- All lists virtualize; search-as-you-type debounced; target <50 ms query
  budget (storage design).
- Every interactive element: visible focus, name/role/state semantics, 24px+
  targets (44pt in Perform), traversal order = visual order.
- No color-only meaning anywhere (chips/badges pair icon+text).
- **Where Save, New and the record's name go** (maintainer decision D-11 of the
  October 2026 UX audit, UX6-2, for the record's name; Save and the floating
  button revised in November 2026, as marked):
  - **Save.** Every full-screen editor saves from its top bar (maintainer,
    2026-11-18): dance, program, theme, compound, compound shorthand,
    shorthand mapping and dialect. Save is the bar's last action, a labelled
    button that becomes a check icon when the word does not fit; in the two
    long editors, dance and program, it is always the icon below 600 dp, so
    the title keeps room (an implementation choice of November 2026; the
    alternative, the word, left the dance editor's title about 66 dp at
    320 dp). The autosaving calling-card layout editor shows no "saved"
    marker (maintainer, 2026-11-18). A sheet (venue, custom field) keeps its
    own Cancel and Save row.
  - **Perform** starts from a program's summary, not from the program
    builder, which is for editing (maintainer, 2026-11-19).
  - **The floating button** creates, on a list, or opens a record from its
    read view: Edit on dance detail and the program summary (maintainer,
    2026-11-19), and Import on a dance previewed from an online search,
    which takes the same slot (an implementation choice of November 2026; the
    alternative was a top-bar action). It never saves. While an empty state
    or the Collection's first-run card shows its own New button, nothing
    floats (maintainer, 2026-11-18); sort and direction controls also wait
    until there is something to sort. Content under a floating button leaves
    `AppSpacing.fabClearance` below its last row, and a row that takes
    keyboard focus under the button is scrolled clear of it, with a small
    gap (`FabFocusClearance`; maintainer, 2026-12-18, #3122). At the very
    end of a list that may not be possible, which the maintainer accepted;
    focus from touch, or from a mouse click, does not move the list.
  - **New.** A full-screen manager (Collection, Programs, venues, custom
    fields, your figures, shorthands) floats New once it has a list, and the
    Theme screen floats **Custom theme** above its themes; a list inside a
    settings section (dialects, the compound shorthands section) creates with
    an inline button. The Glossary keeps its
    "+" in the top bar, as a reference screen whose entries a floating button
    would cover (left unchanged in November 2026; not revisited by the
    maintainer).
  - **The record's name.** On a record screen with a top bar, the bar keeps its
    generic title and carries the record's actions; the full name keeps its own
    line in the body. The full-screen program summary does this ("Program";
    Export, Mark all performed, Duplicate, Archive and Delete in the bar,
    Perform as a full-width body button; below 600 dp the last four fold into
    the existing
    "⋮" menu). Dance detail already shows the name in a body card. The wide
    Programs split pane has no top bar and keeps its actions on the name's row
    in the body; whether it should change is a separate maintainer call.

## Deliverables next

Low-fi wireframes per screen (Excalidraw/Figma, committed as SVG/PNG under
docs/design/wireframes/) before Phase 3 implementation of each screen; this
doc is the contract for what they must contain. Delivered as SVG: see
[wireframes/README.md](wireframes/README.md).
