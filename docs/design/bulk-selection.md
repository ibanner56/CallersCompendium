# Design: Bulk selection

*Design note N4 for audit finding FIND-8 · v0.2 (2026-10-30) · **Status: decided;
S1 (Select all, the not-shown count), S2 (grouping kept while selecting, section checkboxes), S3 (Delete) and S4 (Set status, the grouped ⋮ menu) built; S5 (Add to program) and S6 (Add source) not.** The maintainer chose "design note now" for `design-bulk-select` in
`maintainer-decisions-2026-10-29.md`, and answered this note's six questions on
2026-10-29/30 (N4-1 … N4-6 in `maintainer-decisions-2026-10-30.md`). Those are
quoted under [Decisions](#decisions). One answer differs from the
recommendation: N4-5 builds the batch actions together rather than deferring
two, and its note drops two of them ("but not mixer or mixed level"). The text
below follows the answers. Everything still marked as a recommendation is this
note's, not the maintainer's, and says what it rejected. Code is cited by symbol, not line number; a document is cited by its section heading. The audit files cited by bare name (`reports/FIND.md`,
`decided-work-plan.md`, `design-work-plan.md` and the maintainer-decision
files) are in `docs/dev/audits/2026-10-behavior/`. Conforms to
[ux.md](ux.md) §1 and its cross-cutting rules.*

## Scope

This note covers Collection's multi-select ("selection mode") and what it can do
to the selected dances. It answers the four questions the work plan set:

1. Select all, or select visible?
2. What happens to selections a new search hides?
3. Should *Group by category* stay on while selecting?
4. Which batch actions to add: delete, status, mixer, mixed level, add to
   program, source? (Decided: all except mixer and mixed level, N4-5.)

It adds a fifth question the first four force: where do the new actions go on a
phone-width selection bar?

**Out of scope.** Save, New and header placement belonged to D-11, open when this
note was written and settled since ([ux.md](ux.md),
"Where Save, New and the record's name go"). This note changes which controls sit in the *selection* bar. It does not
move the bar's title or close button, the New-dance button (hidden during
selection, `dance_list_screen.dart`) or any editor Save control. The
Add-to-program sheet's own design is note N3, and tag, choreographer and source
management is N2.

## What exists today

All paths are under `app/lib/src/` unless stated.

**Selection state.** `screens/dance_list_screen.dart` keeps `_selectionMode` and
`_selectedIds` (the audit-time name of the set; now `_selection`, a `CollectionSelection` in `search/collection_selection.dart`), a `Set<String>` that remembers tap order. A long-press on a row (`_buildDanceRow`) or *Select dances* in the ⋮ menu (`_buildMoreActions`) enters the mode. `_exitSelectionMode` clears the set.
Every batch handler that changes dances exits selection mode when it succeeds; Export as CSV and Print calling cards leave it open.

**The selection bar** (`_buildSelectionAppBar`). Before S1–S4 it held a close
button, a live-region title `"{count} selected"`, then Add tags, Remove tags and
Set level as icons, and a ⋮ menu holding Set rating, Add tunes, Clear tunes and
Edit custom field; for the bar since, see [Selection bar
layout](#selection-bar-layout). The menu is `enum _BatchMoreAction`. Before S1 (#2069) there was no *Select all* anywhere in `app/lib`: the audit grepped for `selectAll`, and this note
re-ran the grep and also searched `select_all`.

**Batch writes.** Each handler captures the dances' prior values, writes in one
transaction, announces the result to screen readers, then offers Undo through
`showUndoSnackBar` (`utils/undo_snack_bar.dart`).
- Tags: `_applyTags` and `_undoBatchTag`, both inside
  `_repos.transaction`.
- Level, rating, tunes and custom fields call the core `*ForMany` methods.
  `setLevelForMany` is `DanceRepository.setLevelForMany` in `packages/compendium_core/lib/src/storage/repositories/dance_repository.dart`.
  All of them funnel through `_updateMany`, which runs one
  transaction and writes each dance through `_upsert(..., localUserEdit: true)`.
- Undo is a second transaction (`_undoBatchLevel`).
- **F14 has merged** (#1993). Every handler now has the failure path: the
  `catch` calls `_reportBatchFailure` and leaves selection mode open.
  The audit's FIND-11 describes the tree before that PR. This note builds on
  the merged state and does not redesign the Undo or the failure path.

**Search never touches the selection.** The search field stays live in
selection mode. `_runSearch` replaces `_results` and never reads `_selection`. The data-change path (`_onCollectionData`) reads the selection only to drop ids that no longer exist (`_selection.reconcile`, S1 #2069), never to prune hidden ones. A selected dance that a search hides stays selected, and every batch handler reads `_selection`, not the visible rows. (The audit's line citation for this points at `_enterSelectionMode`, `_exitSelectionMode` and `_toggleSelected`. The file has moved since; the selection set is now `_selection`, a `CollectionSelection`.)

**Selection mode used to flatten the list.** Before #2075, `_selectionMode ? null : _buildGroupedItems()`
dropped the *Group by category* sections whenever the mode was on. The code comment said this kept the batch
flow "a single flat, uninterrupted list". The audit cited that check by line. #2075 (N4-S2) removed the
`_selectionMode ? null :`. Grouping state (`_groupTagId`) is session-only and was never cleared, so the
sections came back on exit.

**Online mode used to leave selection on.** Before S1 (#2069), turning online search on (`_onOnlineToggled`) swapped the body to online results but left `_selectionMode` and `_selectedIds` alone (the audit-time name; now `_selection`). The caller could then be looking at online results with a local selection behind them. S1 ends selection mode and clears `_selection` there.

**Delete existed only per row before #2083 (S3).** `_softDeleteFromList` is reached from
the row's ⋮ menu (`_buildDanceRow`, gated by `confirmDeleteIfEnabled`
(`utils/confirm_delete.dart`)) and from the swipe action (the row `Slidable` in `dance_list_screen.dart`). Selection mode turns the swipe off (`_buildDanceRow`). The function has no `try`/`catch`, and
its Undo calls the full `_boot()` reload.

**Line drift in the work plan.** `decided-work-plan.md` cites the undo rule by a
`ux.md` line number that had drifted. This note cites it by heading: `ux.md`, "Cross-cutting UX rules".

**Clear tunes confirms even though Undo exists** (`_batchClearTunes`).
That is the one batch precedent that contradicts `ux.md`, "Cross-cutting UX rules"
("destructive confirms only where undo is impossible"). Question 4 returns to it.

## Q1. Select all, or select visible?

**Finding.** The two only differ if "visible" means the part of the list on
screen. Collection renders `_results` with a lazy `SliverList.builder`
(`_buildResultsSliver`), but `_results` is the whole result set, not a page. So the real
choice is between two scopes:

| Scope | Selects | Cost |
| --- | --- | --- |
| **Results** | Every dance in `_results`: the current search, facets, By phrase and Advanced filter | One scope, always what the caller sees counted in the result line (`_buildResultCount`) |
| **Whole collection** | Every live dance, whatever is filtered | A second control; a one-tap path to a huge, invisible selection |

**Decided: Results only** (N4-2 = (a), 2026-10-30, as recommended). One verb, *Select all*, whose scope is
exactly the list the caller is looking at. To select the whole collection, the
caller clears the filters first, which is the same gesture that lets them see
what they are about to change. We reject a Gmail-style "select all N in the
collection" second step: Collection has no pages to cross, so it would buy a
control and a hidden scope for nothing.

**Rules that follow.**
- *Select all* is a toggle. When every row in `_results` is selected it reads
  *Deselect all*, and it clears only the rows in `_results`. Hidden selections
  are Q2's concern.
- It is disabled while `_searching` is true or the debounce timer
  (`_debounceTimer`) is pending, so it never selects a list that is
  about to be replaced.
- It is disabled in online mode. Entering online mode **ends selection mode**
  (see Q2); selection is a local-collection feature.
- Placement is the selection bar's action row, with `Icons.select_all` and a
  tooltip that includes the count ("Select all 143"). The result-count line
  (`_buildResultCount`) shows the same count, so the number the caller
  sees before tapping is the number they get.
- **Desktop.** Ctrl/Cmd-A selects all, but only while keyboard focus is in the
  list, never in the search field, where it must keep selecting text. The
  binding is in `app/lib/src/widgets/app_shortcuts.dart` (`SelectAllDancesIntent`),
  and the action is registered around the result list in `dance_list_screen.dart`,
  not around the search box, so the key reaches it only from inside the list.
  Two calls of the follow-up session, not the maintainer's: the key only ever
  selects (a second press leaves everything selected, unlike the button, which
  toggles), and it starts selection mode when it is off. Rejected: reusing the
  toggle (a stray second press would clear a large selection) and requiring
  selection mode first (Ctrl-A on a plain list would do nothing).

## Q2. Selections a new search hides

**The conflict.** The audit's two scenarios want opposite behaviour:
- *Scenario A* (hidden selections surprise the caller): wants hidden rows
  dropped.
- *Scenario B* (tag every Roodman dance) wants *Select all*, which only works if
  the selection survives until the caller applies it. A caller who builds a
  selection **across several searches** ("these three from one query, those four
  from another") wants hidden rows **kept**.

A pruning rule that serves A destroys that workflow. Silently, because typing is
what triggers it.

**Options.**

| | Rule | Gains | Loses |
| --- | --- | --- | --- |
| **A. Prune** | Drop selected ids missing from `_results` whenever a search finishes | No hidden state; the title always matches the screen | Accumulating across searches is impossible; one slip of the keyboard loses the selection with no Undo for it |
| **B. Keep and say so** | Keep the selection; show how many are not in the list; offer one tap to drop them | Accumulation works; nothing is silent; one tap restores A | A selection the caller cannot see; a bigger result-line |
| **C. Act on shown only** | Keep the set but let batch actions touch only the shown rows | The action matches the screen | The count in the title lies; the same selection does different things per search; hardest to explain |

**Decided: B** (N4-1 = (b), 2026-10-30, as recommended). The audit already notes the current title is "the right
total", so the gap is that the caller cannot tell the rows are off-screen. B
fixes the information, not the data. In detail:

- The result-count line shows `143 dances · 14 selected (9 not shown)` and a
  *Deselect those not shown* action when the second number is above zero. We put
  it there, not in the bar title, because that line is where the eye is while
  typing, and the live-region title stays a plain count.
- Every batch action's snackbar and screen-reader announcement already say how
  many dances changed (`collectionBatchTagged(count)` etc.). They keep doing
  that, and the count includes hidden dances. Delete (Q4) additionally names the
  hidden share in its confirmation.
- Two cases are pruned regardless, because they are not "hidden", they are
  **gone**:
  1. A selected id that is no longer in `CollectionData.dancesById` (deleted on
     another device and synced, or the caller deleted it from the row menu).
     Drop it in `_onCollectionData`. Without this the title says "14 selected"
     while 13 dances exist, and the batch handlers silently `continue` past the missing one (`_applyTags`; `_batchSetLevel` reads its dances with one `getByIds`, which skips it).
  2. Entering **online mode** ends selection mode, closing the gap above. The toggle's handler is `_onOnlineToggled`.
- When `_searchError != null` the search failed and `_results` was set to empty (in `_runSearch`). The "not shown" count must not read as "all 14 are hidden". The
  batch actions are disabled while the error shows. *Built in S1 (implementer's
  call, not a maintainer decision):* the "not shown" suffix is hidden and the
  count line is kept, not replaced, because the error already renders in the
  list; replacing it was rejected as a second place to show one failure.
- Implementation shape: move the set, the "not shown" arithmetic and the
  reconcile rule into a small `CollectionSelection` class
  (`app/lib/src/search/collection_selection.dart`) so that the policy is a pure
  function with unit tests. This also keeps the diff in `dance_list_screen.dart`
  (3,214 lines, contended by U9, B14, B15 and B16) small.

**Not chosen:** A, prune on every search. The switch would be one line in the
reconcile rule.

## Q3. Keep *Group by category* while selecting?

**Before #2075, selection mode hid the sections.** The caller groups by *Contra Level*, long-presses a
row to select, and the sections vanish. The row under their finger moves, and the list is a different
shape from the one they started in.

**Does grouping need to be suppressed?** The code comment's reason ("a single flat
list") is not a correctness argument. Grouping is a pure partition of
`_results` (`_buildGroupedItems`), and selection changes no tag,
so no row moves between sections while the caller is selecting. The only moves
come from an outside write, such as a sync, which would also move rows in the
flat list when it re-sorts. The exception is the *batch tag* flow itself: if
the caller adds the grouping tag to the selection, the rows move on exit. That
is expected, and it already happens today because exit restores the sections.

**Decided: keep grouping on** (N4-3 = (a), 2026-10-30, as recommended). The recommendation was to remove the `_selectionMode ? null :` from the grouping check; #2075 did that. Give each section header a tri-state checkbox that selects or clears
that section's rows. This answers "batch-tag within a drawer" directly and costs
no extra bar control.

**What the PR has to get right.**
- `_buildSectionHeader` wraps its child in `ExcludeSemantics` under a
  single header node. A checkbox needs its own semantics: one node whose label
  reads "{label}, {count} dances, {n} selected" with a toggle action. A test must
  show that a screen reader can reach it (`ux.md` §1 and `accessibility.md`).
- The checkbox applies to the section's rows in `_results`, not to hidden
  selections, matching Q1.
- The header count (`count`) is the section's total, not the selected number.

*Built in S2:* grouping stays on; the checkbox is one semantics node with checked/mixed state and a tap action, acts on the shown rows only, and waits for a pending search like Select all (implementer's calls, not maintainer decisions: a tap on a mixed header selects the rest; the whole header row is tappable).

**Rejected:** keeping the flat list and adding a "select by tag" action. It
re-creates grouping inside the bar and leaves the reflow bug standing.

## Q4. Which batch actions to add

The audit lists delete, status, mixer, mixed level, add to program and source.
**Decided: build delete, status, add to program and source together; not mixer
or mixed level** (N4-5 = (b), 2026-10-30, with the maintainer's note "but not
mixer or mixed level"). *This differs from the recommendation, which built
delete, status, mixer and mixed level first and deferred the other two until N2
and N3 were decided.* Both notes are now decided, so neither action pre-empts
them. The table keeps the two dropped rows for the record. It gives each
action's repository path, what Undo restores and what is new. "New" means a
core method or a dialog that does not exist yet.

| Action | Fields written | Core call | Undo | Size of new work |
| --- | --- | --- | --- | --- |
| **Delete** | `deleted_at`, `existence_at` | `softDeleteMany` (added by #2083, S3) over the existing `softDelete` | `restoreMany` (added by #2083, S3) over `restore` | Core + dialog + snackbar |
| **Status** | `dances.status` | `setStatusForMany` (added by S4) beside `setLevelForMany` | Per-dance prior status | Core + one dialog |
| ~~Mixer~~ (not built, N4-5) | `dances.mixer` | — | — | — |
| ~~Mixed level~~ (not built, N4-5) | `dances.mixed_level` | — | — | — |
| **Add to program** | `program_slots` | Existing program `update`, as the single-dance sheet does (`_selectProgram` in `widgets/add_to_program_sheet.dart`) | Restore each program's prior slot list | The N3 sheet's list widget, plus a list of dances |
| **Source** | `dance_sources` | New `addSourceForMany` (add only) | Per-dance prior citation list | Core + picker reuse |

The two field writes (status, source) are `_updateMany` calls. That gives them the transaction and the `localUserEdit` stamp the
existing handlers use. **Delete is the exception.** It is an existence
transition (`_stampExistence` in `dance_repository.dart`), not a content
edit, so `softDeleteMany` and `restoreMany` loop over `softDelete` and `restore`
inside one transaction (as built, `restoreMany` runs `restore`'s own body over
all of them at once; see *Built in S3*). They cannot use `_updateMany`, which only selects live
rows (`deletedAt.isNull()` in `_updateMany`) and would skip every dance a restore
has to revive. Add to program writes programs, not dances. `Dance.copyWith`
already carries `status` and `sourceCitations`
(`packages/compendium_core/lib/src/model/dance.dart`).

### Delete

**What it must do.** Soft-delete every selected dance in one transaction, so a
failure leaves the collection untouched, and restore them in one transaction on
Undo (F14's pattern: `_undoBatchLevel`). The trash holds them for the
retention window (30 days by default; `docs/user/collection.md`, "Keep your collection tidy").

**Why a core method, not a loop in the screen.** `restore` also rebuilds the
dance's derived rows and clears a pending sync deletion (`restore`), and since B9 (#2076) it revives the
references the dance uses. `restoreMany` must therefore **call the same
single-dance logic inside one transaction**, never a second SQL path, so that
revival applies to bulk Undo too.

**Interaction with B8 (trash does not protect).**
- Dances have no referential guard to flip: programs may already reference a
  trashed dance. Programs resolve it with `resolveDeletedSlotDances`
  (`screens/perform_program_screen.dart`), and a later purge sets the
  slot's dance to `NULL` (`DanceRepository._rewriteCitationsOf`).
- B8's rule that restore copes with a missing level or custom field applies to
  bulk Undo through B9, as above.
- Bulk delete therefore never refuses and never warns about programs. The
  single-row delete does not either. A "used in N programs" line in the
  confirmation is possible (one query over `program_slots`), but we do not
  recommend it for the first PR: it would make the bulk path stricter than the
  row path for no stated reason. N4-5's answer did not address it; see
  [Decisions](#decisions), item 5 (no warning: the planner's reading,
  accepted by the maintainer 2026-10-30; `design-work-plan.md` ambiguity 6).

**Confirmation.** `ux.md`, "Cross-cutting UX rules" says to confirm only where Undo is impossible,
and bulk delete has Undo and a trash. Options:

| | Rule | Gains | Loses |
| --- | --- | --- | --- |
| **A. Follow the setting** | `confirmDeleteIfEnabled`, as the row menu does (`_buildDanceRow`) | One rule for delete everywhere; `ux.md` stays true | A 200-dance delete with the setting off is one tap; the Undo snackbar is timed |
| **B. Always confirm** | A count-bearing dialog every time | No accidental mass delete | Breaks `ux.md`, "Cross-cutting UX rules"; contradicts the *Confirm before delete* setting, which then means nothing for this path |
| **C. Confirm above a size or when hidden dances are included** | Dialog only for large or partly hidden selections | Protects the case the audit worried about (a bad 200-dance import clean-up goes wrong) | A threshold nobody chose; two rules to document |

**Decided: A** (N4-4 = (a), 2026-10-30, as recommended), **with the count and
the trash named in the snackbar** (this note's detail). The
snackbar reads "Deleted 12 dances" with *Undo*, and its screen-reader text points
at Recently deleted so the recovery path outlasts the snackbar. The
`confirmDeleteIfEnabled` body (`confirmDeleteBody(itemLabel)`) gets a plural
variant for N dances. We recommend A because the app already built the trash for
exactly this and the cost of a mistake is one trip to Recently deleted.
N4-4 does not mention `_batchClearTunes`'s unconditional confirm,
which already bends `ux.md`, "Cross-cutting UX rules". *My reading:* it stays as it is, and bulk
delete does not copy it.

**Other requirements.**
- A failure path from the start: `try`/`catch`, `logCaughtError`,
  `_reportBatchFailure`. `_softDeleteFromList` has none today.
- Delete is **not** an icon on the bar. It goes in the ⋮ menu, last, separated
  and in the error colour, so it never sits beside Set level. The icon, when
  shown (menu leading icon, confirmation button), is the bin that decision D-10
  (part of U12) reserves for "delete"; the minus-circle means "remove from
  this list".
- After the write, drop the rows from `_results` as `_softDeleteFromList` does if the `dances` stream is not fast enough in the widget test; do not call `_boot()` from Undo as `_softDeleteFromList` does. The stream already carries a restore.
  The PR's test settles which.
- Sync. N dances become N tombstones in the next pass. §6.8 only holds back a
  tombstone for an entity that is still *cited*. Program slots cite dances
  and survive the delete, so whether any dance tombstone is held back is **not
  verified here**; S3 checks it against §6.8 before it ships. The cost of a very large delete (every dance in a 5,000-row
  collection) has **not been measured** and is a risk named below.

*Built in S3* (2026-10-30). `softDeleteMany` runs `softDelete` for each live
selected dance in one transaction and returns the ids it deleted; Undo passes
exactly those to `restoreMany`, so a dance that was already in the trash stays
there. `restoreMany` skips a dance that is live again or permanently deleted.
The confirmation is `confirmDeleteDancesIfEnabled`, the row menu's dialog with a
body that gives the count and, as Q1 asks, how many of them a search hides. The rows leave and return through the `dances` stream: the widget
test needs neither `_results` editing nor `_boot()`, which settles the open
point above. Implementer's calls, not maintainer decisions:

- `restore` and `restoreMany` share one private body, `_restoreAll`, with
  `restore` as its one-dance case. Each step runs for every dance before the
  next (revivals, existence stamps, the index rebuild, pending deletions).
  Many dances are rebuilt together by `_reindexDerived`; one dance keeps the
  per-dance rebuild, because `_reindexDerived` reads its lookups from whole
  tables and the archive merge restores one dance at a time.
  Looping `restore` rebuilt the search index one dance at a time, scanning both
  FTS tables each time, so a 5,000-dance Undo took about 25 s. Rejected: a loop
  over `restore`, as this note first said, for that cost; and a separate bulk
  SQL path, which this note rules out. A single restore does what it did
  before.
- The screen-reader announcement is the longer "Deleted 12 dances. Restore them
  from Recently deleted."; the snackbar shows "Deleted 12 dances".

**§6.8, checked.** A peer holds an inbound dance tombstone pending only while a
live program slot or a live dance's link still cites the dance
(`sync_storage.dart`, `_hasCitation`). It keeps that dance live there and
advertises it as deleted until the citation goes. That is per dance, so N bulk
tombstones behave as N single deletes, and this device holds nothing back for
its own deletes. Undo runs `restore`'s own body with its defaults, so a revived
reference behaves exactly as in a single restore, including B9's open question
on a revival under a peer's held tombstone. Nothing here changes the spec.

**Measured** (in-memory database, desktop-class container; no device claim):
on 5,000 dances `softDeleteMany` took 60–104 ms and `restoreMany` 1.3 s (it
was 25 s with a `restore` per dance). A local sync snapshot (`snapshot()`, the
scan that builds the next pass, without network or encryption) took about
4.1–4.8 s before and after the delete, so the 5,000 tombstones cost the scan
nothing extra.

### Status

*(This section first covered status, mixer and mixed level together. N4-5's note
drops mixer and mixed level, so only status remains.)*

**Fit.** `dances.status` is a plain column, classified
(`'dances.status'` in `privacy/field_registry.dart`) and edited today in the dance editor
(the `status` drop-down in `screens/dance_editor/dance_editor_form.dart`). The Collection already
filters on it (`FacetSelections.statuses` in `packages/compendium_core/lib/src/search/collection_search_state.dart`), so the batch action closes
the "find, then fix" loop the audit describes.

**Shape.**
- A single-choice dialog over `DanceStatus.values` (active, deprecated, broken,
  draft, variation), as `showBatchLevelDialog` does for level. The labels reuse
  the editor's.
- It follows `setLevelForMany`: skip dances already at the target, stamp
  `updatedAt` only on those that change, return the count, and let the handler
  report "no changes" when it is zero (`collectionBatchNoChanges`).
- Undo restores each dance's prior value, narrowed to the dances that changed,
  exactly as `_batchSetLevel` does.
- It sits in the menu's *Details* group beside Set rating (see "Selection bar
  layout"). With one field left, the combined *Edit details…* dialog this note
  weighed is moot. *Built in S4* (`setStatusForMany`, `widgets/batch_status_dialog.dart`;
  the menu's Details and Other groups are in; Programs and Delete are added by S5 and S3).
  The handler captures priors with one `getByIds` read instead of a `getById` per
  dance (see "Large selections").

### Source

**What it can mean.** Sources attach as `SourceCitation(sourceId, page, number)`
(`model/source_citation.dart`). A batch can reasonably set *which* source,
but not the page or number, which differ per dance.

**Recommendation: add only** (this note's; N4-5 decided *that* source is built,
not its shape). Not built yet (S6). *Add source* picks (or creates) a
`PublishedSource` and appends a citation with no page or number to every
selected dance that does not already cite it. A dance that already cites the
source, with whatever page, is left alone and not counted. We reject *replace*
and *remove*: a replace discards page numbers the caller typed by hand, and
Undo of a replace is a second multi-field restore. Remove can come later.

**Dependencies.** The create dialog is already shared
(`PublishedSourceDetailsDialog` in `widgets/published_source_details_dialog.dart`).
The picker, `_AddSourceAutocomplete` in
`screens/dance_editor/source_citations_editor.dart`, is private, so it has to be
extracted first.
N2 has decided how sources are renamed and merged (N2-1, N2-4), and an add-only
batch writes plain citations, so it pre-empts none of that. N4-5 builds it with
the others rather than last. T3 (N2's Authors and Sources managers), which also
edited `dance_editor_screen.dart`, has merged (#2084).

### Add to program

Not built yet (S5).

**What exists.** The single-dance sheet appends one slot and offers an Undo that
takes that slot back out, as a compare-and-replace against the program it
read (`_selectProgram` in `widgets/add_to_program_sheet.dart`).
N3 designs that sheet's search, "already contains" and past-program rules. N4
must not redesign any of them.

**What bulk adds.** The sheet takes a *list* of dances. Two questions are real:
- **Order.** `_selectedIds` (the audit-time name; now `_selection`) keeps tap order, but nothing on screen shows it (no
  numbers on rows), and *Select all* has no meaningful tap order.
  **Recommendation: insert in list order** (the order the caller sees, under the
  active sort), because the caller can predict it. The rejected alternative is
  tap order, which is invisible and breaks with accumulate-across-searches.
  The program editor reorders afterwards in either case.
- **Duplicates.** N3 decided that the single-dance sheet asks before adding a
  dance the program already holds (N3-4 = (b)), with alternates counted
  (N3-6). Bulk reuses that answer. *Planner's reading, accepted by the
  maintainer 2026-10-30* (`design-work-plan.md` ambiguity 5): one question per program tapped, not one per dance:
  "4 of 12 dances are already in 'Friday dance'", with **Add all**, **Skip those
  4** and **Cancel**. The marker for a multi-dance selection reads "4 of 12 in
  this program".

**Dependencies.** N3's sheet branches (the list widget N3-A2 extracts, §4.8 of
that note), plus F11 (#2040, the program Undo this reuses) and F10
(#2022). All have merged. Sized at M (~350) now that N3 is decided.

### Order of value

N4-5 builds the actions together, so there is no value order. Select all and
the hidden-selection count (S1) still come first, because every action branch
builds on its `CollectionSelection` class.

## The Programs list (#2349)

The Programs list has a selection mode too, behind Settings ▸ Experimental ▸
Weekends and series: **Select programs** in its ⋮ menu. It follows this note
where it applies: the bar layout (close, live-region count, actions), Q2's
"keep and say so" rule for programs the type chips or Hide archived stop
listing, with **Deselect those not shown**, and the prune of programs that are
deleted. It has one action, **Combined view**, and no Select all. Batch
archive, delete or status on programs are not designed; they would be added
to this bar if they are.

## Selection bar layout

With these additions the bar would carry up to fourteen actions, counting Select
all and the two in the Export group below. At the 48 dp
slot width the file already assumes (`_actionSlotWidth`), a 360 dp
phone fits the close button, a count, and about three icons.

**Decided: the grouped ⋮ menu, with a Select all icon where it fits** (N4-6 =
(a), 2026-10-30, as recommended). Keep the three icons that exist (Add tags, Remove tags, Set
level). Add *Select all* as a fourth icon, only on widths that fit it. The ⋮
menu becomes a grouped menu, with dividers between:
1. *Details*: Set rating, Status.
2. *Other*: Add tunes, Clear tunes, Edit custom field, Add source (S6, not
   built yet).
3. *Programs*: Add to program (S5, not built yet).
4. *Export*: Export as CSV (#2332, which named the menu; the group's place
   before Delete is the implementer's call, since it changes no dance).
   Print calling cards sits above Export as CSV in this group, offered only
   while the experimental calling-cards setting is on.
5. *Delete* (error colour).

If *Select all* does not fit it moves to the top of the ⋮ menu. The width test
follows `_glyphsThatFit`, which already moves bar glyphs into the menu
when the width runs out, so the PR reuses that mechanism instead of inventing
one.

**Alternatives.**
- A **bottom action bar** (Material 3 contextual bar) gives each action a visible
  label but replaces the phone's bottom navigation while selecting, which is an
  app-shell change and a larger blast radius.
- A **bottom sheet** of grouped actions behind one *Actions* button scales
  better than a menu but costs a tap for the commonest actions.

Neither was chosen. The ⋮ menu is the existing pattern, and the PR measures
the menu at 320 × 568 and at the largest text scale before it ships.

## Constraints

**Sync (`sync-spec.md`).** None of the new actions adds a record kind, a column
or a settings key, so **§6.15 (capability gate) and §6.6 (collision reconciliation) are not engaged.** Each field edit (status, source) is an ordinary dance edit
with `localUserEdit: true`, the provenance §6.8 counts as a deliberate
local edit. Delete and its Undo are not content edits: they are existence
transitions stamped by `_stampExistence`, which §6.8 handles separately.
`restoreMany` runs `restore`'s own body, which clears a pending deletion itself
(`_restoreAll`). If a later
decision adds a new kind (for example, a persisted saved selection), that goes
through §6.6 and §6.15 first. Nothing here should.

**Privacy registry (`AGENTS.md`; `field_registry.dart`).** No new persisted field
is introduced. The selection, the hidden count and the grouping choice are
session-only widget state, like `_groupTagId`. The columns written
(`dances.status`, `dance_sources.*`, and `program_slots.*` for Add to program)
are already
classified (`field_registry.dart`). Persisting a selection or
a per-device "selection mode default" would need entries on all three axes and is
not proposed. Subject-axis note: a source citation names a third-party work, and
a bulk add writes more of those; the existing classification already covers
them.

**`ux.md`.**
- *Undo/soft-delete everywhere, confirm only where Undo is impossible*
  (`ux.md`, "Cross-cutting UX rules"): every action here has Undo. Delete's confirmation
  follows *Confirm before delete* (N4-4).
- *Phone first*: Question 4's layout section is the check. The note's tests
  include a 320 dp width and 2× text scale.
- `ux.md`, "1. Collection (browse + search)", lists Collection's actions ("new dance, import, duplicate, batch
  tag") and must change in the implementing PRs.

**F14 (merged, #1993).** Batch writes stay single-transaction with transactional
Undo and a failure path. The new handlers copy `_batchSetLevel`,
`_undoBatchLevel` and `_finishBatch`.

**B8 and B9.** Covered under Delete. `restoreMany` runs the single `restore`'s body
inside one transaction.

**B14 (picker parity).** B14 extracts Collection's private search controls into
shared widgets, and the picker has **no multi-select** (`widgets/collection_picker.dart`
has no selection state), so no selection code is shared. The two branches
overlap only as edits to the same large file. Land the first N4 branch after B14
and B15.

**D-11.** Nothing here places Save, New or the header. The one title touched is
the selection bar's count, whose wording and position this note leaves as they
are.

**Docs the implementing PRs must update in the same PR (`AGENTS.md`).**
- `docs/user/collection.md`, "Change many dances at once", lists the
  actions and says what happens to hidden rows.
- `docs/user/collection.md`, "Keep your collection tidy" (its Delete bullet), gains the bulk path.
- `docs/design/ux.md`, "1. Collection (browse + search)".
- ARB keys in all six locales, each beside related keys, and a
  `changelog.d/<id>.json` fragment per user-visible PR.

## Decisions

*Planner's readings.* Where an answer left a detail open, the planning session
proposed a reading in `design-work-plan.md` ("Ambiguities the answers leave
open"). The maintainer accepted all eight on 2026-10-30
("Accept all 8 (Recommended)"), as recorded in `maintainer-decisions-2026-10-30.md`
under "Design plan / N1–N5". This note labels each one "planner's reading,
accepted by the maintainer 2026-10-30".

The maintainer answered all six on 2026-10-29/30. Each entry quotes the decision
as `maintainer-decisions-2026-10-30.md` records it, and the maintainer's note verbatim where there is one.

1. **N4-1, hidden selections (Q2).** "(b) Keep them and show the count. The
   count line says 14 selected (9 not shown), with Deselect those not shown; a
   longer result line." As recommended.
2. **N4-2, Select all scope (Q1).** "(a) Current results only. Selects exactly
   the list on screen; to select everything, clear the filters first." As
   recommended.
3. **N4-3, grouping while selecting (Q3).** "(a) Keep groups, add section
   checkboxes. Sections stay put, and each header gets a checkbox that selects
   or clears its rows." As recommended.
4. **N4-4, bulk delete confirmation (Q4).** "(a) Follow Confirm before delete.
   One rule for every delete; with the setting off a 200-dance delete is one
   tap, recoverable from Recently deleted." As recommended.
5. **N4-5, which actions (Q4).** "(b) All six together. Everything at once, but
   Add to program and Add source would pre-empt open decisions in those two
   notes." Maintainer's note: "but not mixer or mixed level". *Differs from the
   recommendation, (a).* So: delete, status, add to program and source. N2 and
   N3 were decided the same day, so neither pre-emption happens. The sub-question
   whether delete warns when selected dances appear in programs was not
   answered. The *planner's reading, accepted by the maintainer 2026-10-30*
   (`design-work-plan.md` ambiguity 6): the note's
   recommendation, no warning in the first PR. Ambiguity 8, also accepted: "all six together" means the
   same wave as separate branches, not one PR.
6. **N4-6, selection bar structure.** "(a) Grouped ⋮ menu, Select all icon.
   Keeps three icons, plus Select all where it fits; the rest go in a grouped
   menu with Delete last, in the error colour." As recommended.

## Branches

Format and sizing follow `decided-work-plan.md`: S < 150, M 150–400, L 400+
changed lines, tests included. Each UI branch adds its keys to all six ARBs and
a `changelog.d` fragment. The sizes are estimates, not measurements. Updated
2026-10-30 for the decisions above and for what has merged (`main` at
`90fe5e8`: U9 #2027, F10 #2022 and U7 #2033 have merged; F11 #2040 is open).
In the audit record's `design-work-plan.md` these are N4-S1 … N4-S6, with their
guard tests, docs and waves.

| # | Branch | Items | Main files | Size | Model | Depends on |
| --- | --- | --- | --- | --- | --- | --- |
| S1 | `feat/collection-select-all` | Select all; "N not shown" and *Deselect those not shown*; drop ids that no longer exist; end selection when online search turns on; `CollectionSelection` class | `search/collection_selection.dart` (new), `screens/dance_list_screen.dart` (`_selectionMode`, `_onCollectionData`, `_runSearch`, `_onOnlineToggled`, `_buildSelectionAppBar`, `_buildResultCount`), ARBs, `docs/user/collection.md`, `docs/design/ux.md` ("1. Collection (browse + search)"), tests | M (~300) | Sonnet | B14 and B15 (same file) |
| S2 | `feat/selection-keeps-groups` | Keep grouping while selecting; section checkbox with semantics | `screens/dance_list_screen.dart` (`_buildSectionHeader`; removes the grouping check's `_selectionMode ? null :` (#2075)), ARBs, tests | S–M (~200) | Sonnet | S1 |
| S3 | `feat/batch-delete` | `softDeleteMany`, `restoreMany`, Delete in the menu, confirmation through *Confirm before delete*, snackbar, failure path | `dance_repository.dart` (`softDelete`, `restore`), `dance_list_screen.dart`, `utils/confirm_delete.dart`, ARBs, core and widget tests | M (~350) | Opus (transaction, sync tombstones, shares the restore path with B9) | S1, B9 |
| S4 | `feat/batch-status` | Status: one core method, one dialog; the grouped ⋮ menu | `dance_repository.dart` (beside `setLevelForMany`), a new batch dialog, `dance_list_screen.dart` (`_BatchMoreAction`, `_buildSelectionAppBar`), ARBs, tests | M (~220) | Sonnet | S1 |
| S5 | `feat/batch-add-to-program` | Add to program for a list of dances, in list order; the multi-dance "already contains" question | `widgets/add_to_program_sheet.dart` and N3's list widget, `dance_list_screen.dart`, ARBs, tests | M (~350) | Opus (a multi-slot append and its Undo) | S4 (the grouped menu), N3-A2 (the list widget), F11 |
| S6 | `feat/batch-add-source` | Add source (add only); extract the editor's source picker | `screens/dance_editor/source_citations_editor.dart` (`_AddSourceAutocomplete`), `screens/dance_editor_screen.dart` (`_createSource`, `_editSource`), `dance_repository.dart`, new picker widget, ARBs, tests | M–L (~450) | Sonnet | S4; serialize with T3 on `dance_editor_screen.dart` |

S4 was `feat/batch-details` (status, mixer and mixed level, ~400), the name the
decisions file's N4-6 entry still uses. With mixer and mixed level dropped, *my
call* renames it and it shrinks to ~220: one core method and one dialog, plus the
menu restructure every later action needs. S5 changes model from Sonnet to Opus
under the work plan's rule, because it adds a transactional multi-slot write
and its Undo.

**Order.** S1, then S2, S3 and S4 in parallel (they edit different parts of the
selection bar, so serialise their merges), then S5 and S6 after S4 and their
other dependencies. All six edit `dance_list_screen.dart`, so none starts while
B14 or B15 is unmerged, and merges go one at a time.

**Every branch.** Run `python3 tools/preflight.py`. For each new behaviour,
show the guard test failing against the naive version first
(`docs/dev/agents/verification.md`): for S1, a search that hides a selected row
must fail the "not shown" assertion if the count is computed against the wrong
list; for S3, a failure mid-batch must leave every dance live.

## Risks not measured

- **Large selections.** Before the follow-ups described below, the batch handlers read each dance with
  `getById` before writing to capture priors (`_batchSetLevel`, `_applyTags`). With *Select all* on a
  collection of thousands, that was thousands of hydrations, each decoding
  `figures_json`, before the write begins. `CollectionData` already holds the
  hydrated dances (`data.dancesById`), so priors could come from there. Nobody
  has timed either path, and the S1 and S3 PRs must measure a 5,000-dance
  *Select all* then Add tags and Delete on the lowest-end target, and quote the
  figures in the PR body: taken on the final head, or naming the tree they
  were taken on and still holding
  ([the rule](../dev/agents/incidents.md#729-a-measurement-that-went-stale-before-merge)).
  S4 measured *Set status* on a 5,000-dance *Select all* in the widget-test harness
  (in-memory database, no device claim): the handler took about 5.6–6.1 s with a
  `getById` per dance and about 3.2–3.5 s with one `getByIds`; `setStatusForMany`
  itself takes about 0.9 s of that (core harness). The level, rating, tunes and
  custom-field handlers now read their priors with one `getByIds` as well
  (follow-ups bundle 1), and so does the tag handler, which reads inside its
  own transaction (follow-ups bundle 5). Same harness, 5,000 dances, *Set rating*
  from tapping Confirm to the settled list: about 6.4–6.6 s before and about
  3.8–5.1 s after, over two runs each on a shared machine, so read it as a
  direction, not a figure; no device claim. S3's Delete reads no priors; its
  figures are under Delete.
- **Sync after a mass delete.** S3 timed the local snapshot scan with 5,000
  tombstones (see Delete); a full pass to a server, with encryption and upload,
  is still untimed.
- **Menu length** at 320 × 568 with the grouped menu (up to 11 entries and five dividers once S5 and S6 land): S4 checks the menu as built (five entries and one divider after Select all) at 320 × 568 and 2× text in `test/screens/batch_status_test.dart`; it scrolls rather than overflowing. Re-check as S3, S5 and the Add source branch add entries. S3 re-checked it with Delete last (six entries, two dividers): the menu scrolls to Delete and it works (`test/screens/batch_delete_test.dart`).
