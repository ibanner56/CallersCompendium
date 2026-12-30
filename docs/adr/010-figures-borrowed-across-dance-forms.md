# ADR-010: Figures borrowed across dance forms

- **Status**: Accepted (11 December 2026). Proposed the same day; the
  maintainer answered its open questions on 11 December 2026 (§7). For
  contra and English dances it revises ADR-006 §12.2 S1 (the figure editor
  offers only the dance's own form's figures; stated for squares in
  ADR-007 §3 and §5.1), and it departs from the maintainer's ruling of
  24 November 2026 (ADR-007 §12.3), which was made about squares and which
  this record reads as covering every form (§7, question 1).
  Implemented (14 December 2026): every step of §9 has landed, squares
  joining borrowing included (§4.8, as revised). Four further steps on
  reading text (§4.4) landed on 23 December 2026. The pull requests are
  listed in §9, "What landed where".
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: Maintainers

## How to read this record

Each part says who made it:

- **The maintainer asked** marks a requirement or example the maintainer
  gave on 11 December 2026, in the request that commissioned this record.
- **The maintainer decided** marks a part settled by the maintainer's
  answers to this record's questions on 11 December 2026. §7 quotes them.
- **Author's call** marks a choice the author of this record made, with
  the alternative it rejected, that the answers left open. The maintainer
  reviews these in the pull request.

## 1. Context

### 1.1 Dance forms borrow figures

*The maintainer asked:* dance forms take figures from one another, as the
Mad Robin came into contra, and box the gnat and the grand square came into
English dancing. Some dances in The Caller's Box mix contra and English
figures, and the app reads the lines of the other form as unrecognized
figures. The app has no ECDDB importer yet (ADR-006 §12.3); if one is
built, English dances from ECDDB may hold contra figures in the same way.

### 1.2 What the app does today

- **A stored figure names its taxonomy.** Contra's move IDs carry no
  prefix, ECD's carry `ecd_` and squares' carry `sq_` (ADR-006 §5.1,
  ADR-007 §5.1; `danceFormMovePrefixes` in `taxonomy_registry.dart`).
  `TaxonomyRegistry.anyForm` resolves a stored ID of any form. An ECD dance
  already holds contra moves: those saved before ECD had a taxonomy
  (ADR-006 §12.1 F5).
- **A dance is edited and shown with its own form's taxonomy laid over
  contra's** (`TaxonomyRegistry.forForm`; the dance editor's `taxonomy`).
  A contra dance uses contra's alone, which does not know an `ecd_` ID: the
  editor shows such a figure read-only, as an unknown move, and screens
  such as the repertoire show its raw ID. The dance's taxonomy supplies the
  picker's choices, a new row's parameters and defaults, and the check of
  required parameters that holds back a save. The repository, programs and
  sync resolve figures through `anyForm`.
- **The picker offers only the dance's own figures** (ADR-006 §12.2 S1;
  `_offeredInForm` in `move_autocomplete.dart`). A figure of another form
  that a dance already holds is kept and shown, but not offered again. The
  picker lists nothing until something is typed, then matches it anywhere
  in a figure's name, dialect name, ID or search keywords, and puts an exact
  match first.
- **Typed text is not read into another form's figures.** The maintainer
  ruled on 24 November 2026: "we should not parse out figures from the
  wrong taxonomy - we need to match the selected dance type" (ADR-007
  §12.3; `figureFitsForm` in `form_figures.dart`). Free-text entry and the
  re-read of unrecognized lines apply it. Between contra and English the
  importers keep to it too, since each reads only its own form's grammar
  (the ECD parser never yields contra moves); squares are the exception,
  whose imports still read their lines as contra figures (ADR-007 §12.3,
  [imports.md](../design/imports.md)).
- **The editor warns about another form's figures** (`other_form_figures`
  in `dance_editor_controller.dart`): one warning per dance, counting the
  figures of the most frequent other form: "This dance is Contra, but 2
  figures are from English (ECD). They are kept as they are, but the figure
  picker offers only Contra figures." It treats them as leftovers of a
  change of form or an import. The combination editor refuses to save a
  combination that holds another form's figures.
- **Many figures are defined in both contra's and ECD's taxonomy**, with
  the same display name or ID stem: among them `circle`, `star`, `swing`,
  `balance`, `chain`, `promenade`, `box_the_gnat`, `mad_robin` and
  `poussette`. Not all of them are the same figure. "Convert English
  dances" (below; retired since, §9) left a contra hey, circular hey, Mad
  Robin, poussette or form long waves as it was, because its `who` names a
  different group in each form; a contra petronella, which includes the
  balance; and form short waves, whose centre and sides the English short
  wave does not show (the reasons now sit on `contraToEcdTwins` in
  `figure_counterparts.dart`). A pull request that changes a figure
  gets an advisory listing its namesakes in the other taxonomies
  (`tools/ci/report_figure_namesakes.py`; "Namesakes across dance forms" in
  [figure-taxonomy.md](../design/figure-taxonomy.md#namesakes-across-dance-forms)).
  Contra has no set, turn single or siding.
- **Figures with different names can also be the same figure.** The twin
  table of "Convert English dances" (`_twins` in `ecd_migration.dart`), a
  table in code that only that conversion used when this record was
  written, maps contra's allemande to ECD's hand turn, its do si do and see
  saw both to back to back, and its
  right left through to right and left through, as well as same-named pairs
  such as circle and star. It maps one way, contra to ECD, keyed by the
  contra figure. No figure definition records a twin. Other pairs are
  related but named apart with no mapping, such as contra's "figure 8" and
  ECD's "figure eight"; ADR-007 §5.1 notes that the namesake report misses
  pairs like these.
- **Two mechanisms move figures from one definition to another.**
  "Switch to the app's figure" moves the uses of a user's own figure onto a
  shipped one that took its name, with a mapping of parameters and values
  the user chooses (`UserFigureSwitch`, #1023). "Convert English dances"
  turns an English dance's contra moves into ECD ones by the twin table,
  and then, by the maintainer's decision recorded in `ecd_migration.dart`,
  re-reads the words of any other contra move with the ECD grammar; the
  caller runs it for one dance or for all, after seeing what it would
  change (ADR-006 §12.1 F5). It dates from before English was a dance type
  of its own, when English dances imported as contra had to be tagged and
  converted by hand.
- **No search treats two figures as one.** A structured search finds the
  stored ID it names.

### 1.3 Requirements

*The maintainer asked* for a way to use a figure of one form in a dance of
another that:

- **R1.** is clean, seamless and intuitive;
- **R2.** does not clutter the figure entry form or overwhelm the user with
  options;
- **R3.** does not block copying the figure into the dance's own taxonomy
  later, as some figures are already duplicated across the taxonomies;
- **R4.** stays compatible with future taxonomy versions, as a user's own
  figures are promoted to shipped ones when the taxonomy adds them.

## 2. Terms

- **Home form**: the form whose taxonomy defines a figure, read from its
  stored ID's prefix (`TaxonomyRegistry.formOfMoveId`).
- **Borrowed figure**: a figure in a dance whose form is not the figure's
  home form.
- **Names compare** as glossary names do (`normalizeGlossaryName`:
  trimmed, lower case, single spaces).
- **Counterpart**: a shipped figure of the dance's own form that stands for
  another form's figure. It is one of:
  - a **namesake**, whose display name or ID stem (the ID after the form's
    prefix) compares equal to the other figure's. Search keywords and
    dialect names do not count, so shadowing does not depend on a keyword
    list or on the user's dialect.
  - a **twin** (§4.6): a figure recorded as the same figure as the other,
    whatever its name, with a mapping of its parameters and values. A twin
    is a counterpart only in dances of its own form: ECD's hand turn
    shadows contra's allemande in English dances, but contra's allemande
    does not shadow ECD's hand turn in contra dances.
  - a **listed pair** (§4.6): two related figures with different names and
    no mapping, such as contra's figure 8 and ECD's figure eight, or
    contra's hey and ECD's hey for four. Each shadows the other.

  An alias's counterparts include those of the figure it names, so an alias
  is shadowed whenever that figure is (*the maintainer decided*, #2903
  comment 7691973473, decision 3; see the end of §9). The user's own
  figures are not counterparts (§7, question 5).
- **Shadowed**: a figure of another form is shadowed in a dance when the
  dance's own form has a counterpart for it.
- **A twin maps a figure fully** when every value the figure stores has a
  value in the twin's mapping.

## 3. Decision

*The maintainer decided* (§7, questions 1, 2, 4 and 6): a contra dance
may hold English figures, and an English dance contra figures; the editor
and every reader of text (free-text entry, the re-read of unrecognized
lines, and the importers) offer or read another form's figure where the
dance's own form has no counterpart for it; and a borrowed figure that a
twin in the dance's own form maps fully is upgraded to that twin silently.
That covers the contra figures already in English dances too (§7,
question 2, confirmed in a follow-up).

*Author's call* (§4): a borrowed figure is stored under its home ID, and
edited, checked and shown with its home form's taxonomy, as it would be in
a dance of its own form; no control is added for it; and when a later
taxonomy version copies a figure into another form, the copy is recorded
as a twin, so the borrowed figure is from then on shadowed and its fully
mapped uses are upgraded.

## 4. The parts of the decision

### 4.1 Storage: no change

*Author's call.* A borrowed figure keeps its home ID (`ecd_siding` in a
contra dance) and its home form's parameter values. Nothing is added to a
stored figure or a dance: the prefix already names the home form. There is
no new field to classify in the privacy registry and no change to the
stored or synced format. Twins and listed pairs are tables in code (§4.6),
not stored data.

The prefix does not say whether a figure was borrowed on purpose or left
over from a change of form or an import. This record does not record that.
A figure that is not shadowed reads correctly either way, and one that a
twin maps fully is upgraded either way (§4.6; §7, question 2).

*Rejected:* a per-figure "borrowed on purpose" field. It is a new
persisted field that every importer and the editor would have to set, and
nothing this record decides would depend on it.

**Builds already released** sync the same data but behave as today. They
show the `other_form_figures` warning on a borrowed figure. They show an
English figure in a contra dance read-only, as an unknown move, and edit a
contra figure in an English dance with contra's parameters. Their "Convert
English dances" proposes converting a borrowed contra figure that has a
twin or whose words the ECD grammar reads. A build older than the ECD
taxonomy shows an `ecd_` figure as an unknown move, and a build older than
the taxonomy version that adds a copy shows an upgraded figure as an
unknown move.

### 4.2 Which taxonomy does what

*Author's call.*

| Use | Taxonomy |
| --- | --- |
| The picker's own-form choices, and reading text first | the dance's form's (`forForm`), as today |
| The picker's other-form choices, and reading text second | the other form's own taxonomy, under §4.3 and §4.4 |
| A row's parameters, defaults and required parameters, and the check of a stored figure | the figure's home form's (resolved through `anyForm`) |
| Showing a figure anywhere (the dance, the repertoire, print, perform, figure titles) | the figure's home form's (resolved through `anyForm`), worded as §4.7 says |
| Checks of the dance as a whole (beats, phrases, a square's sequence span) | the dance's form's, as today |

### 4.3 The figure picker

*The maintainer decided* that the picker offers another form's figures
(§7, question 1). *Author's call* on how:

- As the user types, the dance's own figures that match are listed first,
  as today, an exact match first among them.
- Another form's figure is listed after all of the dance's own, even when
  it matches exactly, and only when it is not shadowed and either its
  display name compares equal to what is typed, or nothing of the dance's
  own form, shipped or the user's own, matches what is typed. So typing
  "turn" in a contra dance lists contra's figures and no English ones, and
  typing "siding" or "turn single" lists ECD's.
- Each other-form figure is always labelled with its form ("siding ·
  English (ECD)"). This needs a new mode of `moveLabelWithForm`, which the
  picker shares with search, the By phrase panel and the perform swap
  sheet; today it labels a figure only when it is named like one of the
  taxonomy's own, and the other surfaces keep that behaviour.
- No switch, setting or field is added.

*Rejected:* listing every other-form figure that matches as a substring.
Typing "turn" in a contra dance would add ECD's turn single and arm turn
after contra's turns, the clutter R2 rules out. *Also rejected:* offering
another form's figures only behind a "More figures" entry, or a per-dance
"this dance also uses English figures" switch. Each is a control the user
must find and understand before borrowing a figure.

### 4.4 Reading text

*The maintainer decided* that free-text entry, the re-read of unrecognized
lines and the importers all read another form's figures (§7, questions 1
and 6). In the author's reading of the ruling of 24 November 2026, this
departs from it for figures that are not shadowed, between contra and
English dances. *Author's call* on how:

- A line is read with the dance's own form's grammar first, as today; when
  that reads it, nothing changes.
- When it does not, the other form's grammar is tried. A reading is
  accepted only when the whole line reads as figures of that form, none of
  them shadowed. Otherwise the line stays an unrecognized figure, as today,
  except for the sides of a meanwhile (next point).
  In free-text entry the user sees the result as they type, labelled with
  its form.
- *The maintainer decided* (13 December 2026): a `||` line that mixes the
  forms borrows per side. When the line is not borrowed whole, each side of
  a meanwhile that the dance's own grammar left unread is read on its own
  with the other form's grammar, under the same rule, and replaced by one
  figure, or by one container of figures, as Re-check replaces a side
  (`withBorrowedSides`): `Men allemande left 1/2 || Women turn single
  right` in a contra dance is contra's allemande beside ECD's turn single.
  Re-check already read each side of a stored meanwhile on its own;
  free-text entry, the Dance Organiser import (which reads through it) and
  every importer now do too for a contra dance: the Caller's Box import
  first, then the ContraDB, Caller's Companion and spreadsheet imports and
  the text or Markdown file import that reads through the spreadsheet's
  (§9, "Per-side borrowing in every import"). *Author's calls:* a typed
  `while`
  line, which is also stored as a meanwhile, borrows per side as well,
  since Re-check cannot tell the two apart; a `;` clause or a sequence's
  step is not a side; a side that the import's own reading gives as
  several figures stays custom beside a side that reads, where Re-check may
  join them in a sequence, except in a Caller's Box dance, whose import and Re-check both
  make it one sequence (the maintainer, 26 December 2026; [imports.md](../design/imports.md),
  "A line of steps"). Only contra dances borrow per side so far: the English grammar
  reads a meanwhile only when every side reads, so an English dance's line
  with a contra side stays one custom figure. *(Square dances borrow per
  side too since they joined borrowing, in free-text entry and Re-check:
  their own reading splits a `||` line into unread sides, each then read
  on its own; §9, "the flip". The Caller's Companion and spreadsheet
  imports leave a square dance's sides as text; §9, "Per-side borrowing in
  every import".)*
- *Author's call* (#2967, 13 December 2026): a line that says `loop`
  outside a bracketed aside is not read with the English grammar. English
  reads a loop as a turn single, and contra reads one as a cast of 0 places
  and keeps one it does not read as text.
- *Author's call:* the importers reach this through the shared reading
  code. The maintainer's "work will follow to address changes to the
  import adapters" (§7, question 6) is separate work; reading a Caller's
  Box dance's form would be an example.

### 4.5 What the editor says about borrowed figures

*Author's call*, following §7, question 2. In contra and English dances,
each borrowed figure falls in exactly one of these cases, taken in this
order. *(Since squares joined borrowing, the cases hold in a square dance
too, and case 1 is retired: a square call in a contra or English dance is
case 3 or 4 like any other form's figure; §9, "the flip".)*

1. **A square call** (`sq_`) in a contra or English dance: out of scope
   (§4.8), and counted by the dance's warning as today.
2. **A twin in the dance's own form maps it fully**: it is upgraded to the
   twin (§4.6) and is no longer borrowed. Nothing is shown. A twin takes
   precedence over a namesake: a contra circle in an English dance is this
   case.
3. **Any other shadowed figure**, by a twin that does not map it fully, a
   namesake or a listed pair, or, for an alias, by whatever shadows the
   figure it names (a contra Mad Robin in an English dance, or contra's
   pass by there):
   counted by the dance's warning, and left as it is, since no mapping
   carries it. "Convert English dances" could still propose
   converting such a contra figure by re-reading its words, unless it kept
   the figure as unlike in English dancing (a Mad Robin was kept; a
   promenade could be read again), until it was retired (§9).
4. **Not shadowed**: the row carries its form's label and nothing more.
   "Convert English dances" could still propose converting such a contra
   figure, if the ECD grammar read its words, until it was retired (§9).

The dance's one warning keeps its place but counts only cases 1 and 3,
naming the most frequent of their forms as it does today, and its wording
changes, since the picker no longer offers only the dance's own figures: it
says that the figures have a figure of the dance's own form standing for
them, or are square calls. Square dances keep today's warning and wording
unchanged (§4.8). The row labels are new to the editor. *(Since the flip
(§9), square dances are warned and labelled as contra and English dances
are, and the warning's two square wordings are retired: it says, in a dance
of any form, that its own form has a figure of its own for each.)*

### 4.6 Twins and listed pairs

*The maintainer decided* that twins and listed pairs are recorded as tables
in code, as `_twins` is today, with no field on figure definitions (§7,
question 7), and that a figure a twin maps fully is upgraded to it silently
(§7, question 2), including the contra figures already in English dances.
*Author's call* on the rest:

- **A twin table** maps figures of one form (the sources) to a figure of
  another (the target), with each source's parameters and values mapped to
  the target's. A target may have several sources, as ECD's back to back
  has contra's do si do and see saw; a source has at most one target in
  each other form, which a test over the tables checks. `_twins` becomes
  the contra-to-ECD table, and moves to where the editor, the readers and
  the upgrade can all use it, not only "Convert English dances".
- **A listed-pair table** names two related figures of different forms with
  no mapping: contra's figure 8 and ECD's figure eight, and contra's hey and
  ECD's hey for four; and, for squares joining borrowing (shipped with
  the flip, §9), four square pairs too (the end of §9). *(Amended
  22 December 2026: five square pairs. #3037 added square's pass by with
  English's pass through; see "What landed where" in §9.)* Both tables live with the taxonomies in
  `compendium_core`, and the namesake report reads them, which gives it the
  extra pairs ADR-007 §5.1 asks for.
- **The upgrade** rewrites a borrowed figure that a twin in the dance's own
  form maps fully as that twin, keeping its beats, note and the rest of the
  row, as "Convert English dances" did for one figure, though their rules
  for a figure that states no count differed. In the upgrade such a
  figure keeps the length it danced: into an English dance, its home
  move's usual count in bars, counted in the dance's beats per bar
  (`danceBeatsPerBar`: its Counted in, else its meter, else its phrases'),
  except a step
  of an English sequence, which keeps stating none (see §9 step 5);
  "Convert English dances" kept the count in beats (it is retired, §9). It
  runs when a dance
  is saved, imported or synced in, and once over the collection when a
  build first has a twin table entry it did not have before, or a new
  version of the upgrade's own rule; each upgrade is an ordinary edit that
  syncs. A figure the twin does not map fully
  stays as it is (case 3 of §4.5). The upgrade applies only to borrowed
  figures, a dance of one form holding figures of another. It never
  changes a figure in a dance of its own form, and never changes a dance's
  form: a dance stored as contra that is really English keeps its contra
  figures until its form is changed. The first build with the shared
  tables counts today's `_twins` entries as new, so its pass over the
  collection upgrades the contra figures in English dances that those
  entries map fully, which until then waited for "Convert English dances". The
  maintainer confirmed that the upgrade covers them (§7, question 2).
- **Sync.** Two devices may upgrade the same figure before they sync. Both
  write the same twin with the same values; how sync settles two such
  edits is to be checked when this is implemented (§6). Step 5 checked it
  against the specification (§9).
- **Copying a figure into a taxonomy.** When contra gains a set modelled on
  `ecd_set`, the same version adds an `ecd_set` to contra `set` entry to an
  ECD-to-contra twin table. From that version on, `ecd_set` is shadowed in
  contra dances, so the picker and the readers find contra's set, and the
  contra dances that hold an `ecd_set` the entry maps fully are upgraded.
- **Search is unchanged.** A structured search finds the stored ID it names
  (§7, question 8). A program's matrix keeps one column per stored ID, as
  it keeps `circle` and `ecd_circle` apart today.

This is the path a user's own figure takes when the taxonomy adds one with
its name: a shipped figure takes over, and uses move to it with a mapping.
Here the mapping ships with the taxonomy, and fully mapped uses move
without asking.

"Convert English dances" is otherwise unchanged. The maintainer expects to
retire it, now that an import can say a collection is English (§7,
question 2); retiring it is not part of this record. *(Since retired, after
step 5, by the maintainer's decision of 12 December 2026; see the end of
§9.)*

### 4.7 Wording

*The maintainer decided* (§7, question 3): a borrowed figure's name and
wording come from its home form's dialect, and its role terms from the
dance's form's dialect, so a contra dance that calls larks and robins does
not show gents in a borrowed figure.

*Author's note:* the dialect editor lists only a form's own figures, so a
borrowed figure cannot be given a name in the borrowing form's dialect
(§6).

### 4.8 Scope of the first implementation

*The maintainer decided* (§7, question 4): contra figures in English
dances, and English figures in contra dances. Square calls are not offered
in either, and squares follow once their imports read square lines with the
square grammar; today a square imported from text reads as contra figures
(ADR-007 §12.3), and, in the author's view, quiet labels on those figures
would hide that gap.

*Revised by the maintainer on 14 December 2026* (#2903, comment
7690750222): square figures are not excluded from borrowing. The text
above is kept as the original decision; see §9 for what has landed.
Squares joined borrowing on 14 December 2026 (§9, "Squares joining
borrowing: the flip"): square calls are offered in contra and English
dances, and contra's and English figures in square dances, under the same
rules as between contra and English.

## 5. Rationale

| Option | R1 seamless | R2 no clutter | R3 later copy | R4 future versions | Lost |
| --- | --- | --- | --- | --- | --- |
| Keep borrowed lines as unrecognized figures (today) | no | yes | yes | yes | structure, search, the matrix and checks for every borrowed figure |
| Copy each figure into every form that borrows it, before anyone can use it | yes, once shipped | yes | not needed | yes | every borrowing waits on a taxonomy release; taxonomies fill with copies few dances use |
| A per-dance "also uses figures of" switch | no | no | yes | yes | a control most users will not understand |
| Borrow by making a figure of your own from another form's | partly | yes | yes, by Switch | yes | every user rebuilds the same figures; a bulk import would create thousands |
| **Borrowed figures, shadowed by counterparts, upgraded by twins (this record)** | yes | yes | yes | yes | see §6 |

The chosen option needs no new stored data and adds no control to the
editor. It reuses what the app already has: prefixed IDs, a form label on a
suggestion, and a table that maps one figure onto another.

## 6. Consequences

- **Easier:** entering a siding in a contra dance before contra has one;
  importing a dance that mixes contra and English figures with its figures
  read; copying a figure into a taxonomy without stranding the dances that
  borrowed it.
- **The ECD grammar reads contra dances' leftover lines.** Every Caller's
  Box and ContraDB dance imports as a contra dance, so the ECD grammar runs
  over every line contra's grammar misses. ECD figures such as cross, lead,
  fall back and arch have no contra counterpart to shadow them, so a
  contra line contra's grammar cannot read may be read as one of them.
- **Stored figures change without the user acting.** The upgrade rewrites
  borrowed figures as edits that sync. A build older than the taxonomy
  version that added the twin shows the upgraded figure as an unknown move.
- **The dialect editor** lists only a form's own figures
  (`dialect_editor_screen.dart`), so a borrowed figure cannot be given a
  name in the borrowing form's dialect.
- **Two devices may upgrade the same figure** before they sync (§4.6).
- **A dance can read in two vocabularies.** A borrowed English figure names
  its dancers with English selectors and a list, a contra figure with one
  contra selector.
- **A counterpart hides the other form's figure.** Where two forms' figures
  are namesakes or a listed pair but differ (a Mad Robin), a dance gets its
  own form's figure from the picker and from the readers. A caller who
  means the other form's can only enter it as an unrecognized figure. In
  the author's reading, this keeps for counterparts what the ruling of
  24 November 2026 protects.
- **Each twin is work for the taxonomy author:** a mapping for every
  parameter and value. A figure whose parameters do not map is not a copy,
  and gets a listed pair or a name of its own instead.
- **Documentation to update when this is implemented:** ADR-006 §12.2 S1,
  ADR-007 §3, §5.1 and §12.3, and the comment on `figureFitsForm`; the
  "Namesakes across dance forms" section of figure-taxonomy.md;
  [imports.md](../design/imports.md); the user guide's account of figures of
  another type (`authoring.md`), the import guide's "Convert English
  dances", and the dialect guide's statement that every dance reads in the
  dialect of its own type (`dialects.md`); and the
  `validationOtherFormFigures` string and its translations (removed, with
  `validationOtherFormFiguresSquareCalls`, when squares joined borrowing,
  §9).

## 7. Questions and the maintainer's answers

The maintainer answered on 11 December 2026. Questions 2 and 7 needed
follow-up the same day.

1. **Borrowing between contra and English.** Let the picker (§4.3) and
   free-text entry (§4.4) reach another form's figures that are not
   shadowed, between contra and English dances, revising ADR-006
   §12.2 S1, and departing from the ruling of 24 November 2026 if, as the
   author reads it, that ruling covers every form? **Answer: yes.**
2. **Switching to a twin.** When a twin's mapping carries every value a use
   holds, switch it without asking, or leave it to the caller? **Answer:**
   "if it's a perfect mapping we should silently upgrade to the
   in-taxonomy figures on behalf of the user, rather than hand them a
   potentially-confusing popup". Asked whether that covers the contra twins
   already in English dances, which then waited for "Convert English
   dances": "silent upgrade should only apply to dances in one form with
   figures from another". The maintainer added that "Convert English
   dances" dates from before English was a dance type and "will likely be
   retired soon, now that users can specify on USR import that the
   incoming collection is ECD vs Contra". Asked again whether the upgrade
   covers the contra figures already in English dances, the maintainer
   answered: "Yes, cover them". It covers a contra figure in an English
   dance as well as an English figure in a contra dance, and never a
   figure in a dance of its own form (§4.6).
3. **Wording.** Which dialect words a borrowed figure: its home form's for
   its name and wording, and the dance's for role terms? **Answer: yes.**
4. **Scope.** Start with contra and English, and add squares once square
   imports use the square grammar? **Answer: yes.** *Revised by the
   maintainer on 14 December 2026* (#2903, comment 7690750222): squares
   are not excluded, without waiting for square imports; see §9. Squares
   joined borrowing the same day (§9, "the flip").
5. **The user's own figures and combinations** across forms, as
   counterparts, and as targets of "Switch to the app's figure"?
   **Answer: defer.** Until then, this record keeps the user's own figures
   as matches only in §4.3, and the combination editor keeps refusing
   another form's figures.
6. **Importers and the re-read.** Should imports and "Re-check
   unrecognized figures" also read another form's figures? **Answer:**
   "both are in-scope for this, and work will follow to address changes to
   the import adapters once support is available".
7. **Recording twins.** The question proposed a new field on figure
   definitions. **Answer:** "we don't do this today, do we? I don't see
   value in adding this field if it's not already present." No such field
   exists; the only record of twins is `_twins`, a table in code. Asked
   whether to keep twins and listed pairs as tables in code like it, or
   record none, the maintainer chose tables in code.
8. **Search across twins.** Should a search for a twin target also find its
   sources? **Answer:** "only if it's already supported, otherwise a
   per-form wording for a figure is probably only seeking dances in that
   specific form". It is not supported, so search is unchanged.

## 8. Revisit triggers

- Two forms gain counterparts with different meanings often enough that
  callers ask to enter the other form's.
- The ECD grammar is found reading contra lines as English figures they
  are not.
- Users ask to name borrowed figures in the borrowing form's dialect.
- "Convert English dances" is retired. *(Met: retired after step 5, §9.
  Whether it calls for revisiting this record is for the maintainer.)*
- A fourth dance form is registered, or squares join (question 4).
  *(Squares joined, §9, "the flip". Whether that calls for revisiting this
  record is for the maintainer.)*

## 9. Implementation

The steps of 12 to 14 December 2026 were tracked in
[#2903](https://github.com/ibanner56/callerscompendium/issues/2903),
one pull request per step, in this order. The four steps of 23 December
2026 were not tracked there; each has its own pull request, listed in
"What landed where". Each step updates this section.

1. **Twin and listed-pair tables** (§4.6): landed. `_twins` moved out of
   `ecd_migration.dart` into `contraToEcdTwins` in `figure_counterparts.dart`,
   beside an empty `ecdToContraTwins` and `listedFigurePairs` (contra's
   `figure_8` and ECD's `ecd_figure_eight`; contra's `hey` and ECD's
   `ecd_hey_for_four`). `FigureCounterparts` answers whether a figure is
   borrowed, its counterparts in a dance's own form, and its twin when the twin
   maps it fully. "Convert English dances" reads the same table and behaves as
   before. The namesake report lists twins and listed pairs.
   *Implementer's call:* a twin table holds its form's quirks as data (values
   that state nothing, values a twin declines), so `ecdTwinOfContraMove` and
   the upgrade share one conversion instead of keeping a contra-to-ECD one
   apart. The rejected alternative kept that conversion in
   `ecd_migration.dart` and wrote a second one for later tables.
2. **Showing and editing borrowed figures** (§4.2): landed.
   `FigureCounterparts.figureTaxonomy` lays the other borrowing form's figures
   under a dance's own taxonomy (`borrowingForms`: contra and English, §4.8),
   so the dance editor's rows and its required-value check, and the
   repertoire's figure names, resolve a borrowed figure through its home
   form. Whatever enters or reads figures by name in the editor (the picker,
   a typed or pasted line, the figure words a note marks) keeps the dance's
   own taxonomy (`BorrowedFiguresScope.entryTaxonomy`) until steps 3 and 4
   (since step 4, a typed or pasted line it leaves unrecognized is read with
   the other form's grammar too; see below).
   Contra's stand still, the placeholder in every form, is never borrowed.
   A borrowed figure the dance's own form has no counterpart for carries its
   form's label on its row (`isLabelledBorrowing`). *The maintainer decided*
   (12 December 2026) that only those rows are labelled: "once a figure makes
   it into a dance form's own taxonomy, it should stand on its own". Rows the
   warning counts because a counterpart shadows them, and square calls, are
   not labelled (square calls are, where unshadowed, since the flip,
   below). *Implementer's call:* a figure inside a container (a side of
   a meanwhile, a step of a sequence) carries no label, since the container's
   row reads as one sentence; the rejected alternative labelled each side's
   own editor. *Implementer's call:* the wording of §4.7 (a borrowed
   figure's name from its home form's dialect) is step 2b. With the shipped
   dialects, which rename no figures, a borrowed figure already reads in its
   home form's names and the dance's role terms. The rejected alternative
   blended dialects in this step, which touches every screen that picks a
   dance's dialect. *The maintainer decided* (13 December 2026), for step
   2b, that the home form's *active* dialect names a borrowed figure even
   where a program or a Perform session picks the dance's dialect by name,
   and that 2b lands after steps 3 to 5.
   **Step 2b, the wording of §4.7: landed.** `withBorrowedWording`
   (`dialects_by_form.dart`) takes a dance form's dialect and, for each
   other form of `borrowingForms`, drops its move names, move wordings and
   wording branches for that form's figures borrowed in the dance
   (`FigureCounterparts.isBorrowed`) and takes the home form's dialect's
   instead; role terms, dancers, discouraged terms and the name stay the
   dance's form's, and a square, or a dialect it leaves alone, comes back
   unchanged and identical (a square only until squares joined
   borrowing; since the flip, below, a square dance's dialect is blended
   too). `DialectsByForm.wordingFor` and
   `wordingForDance` return the blend with the home dialects taken from a
   wording source, the app's active dialects; `wordingWith` blends a dialect
   resolved elsewhere, as Perform's program and session picks by name are.
   Every surface that shows a dance's figures uses them: the dance detail
   and its exports; in the dance editor, the figure rows, each row's wording
   override preview and the choreography check; Perform (one dance and a
   program); the program editor, summary and combined programs; the
   matrix, calling cards, the program PDF and set lists; the CSV export,
   import review's figure diff, the sync conflict sheet and the
   repertoire's figure names. With the shipped dialects nothing changes.
   *Implementer's call:* the blend is for display only. `forForm` and
   `forDance` stay the dialect chosen for a form, which settings, the quick
   switch and a program's pick compare by identity or name. The rejected
   alternative blended `forForm` itself, which would make those comparisons
   see a dialect nobody chose.
   *Implementer's call:* what reads text keeps the dance's own form's
   dialect: typed and pasted lines, free-text entry, the lingo and role
   canonicalizers, the picker's match on a dialect's names, the dance
   editor's Move box, a figure's note, and
   Collection search. A borrowed figure's other-form name is shown and not
   read back. The rejected alternative also read the home form's dialect's
   names in typed text and search, which widens §4.4's reading.
   *Implementer's call:* an entry is the home form's when it is for a
   figure the dance borrows (`isBorrowed`), not when its ID merely lacks or
   carries a prefix, so an English dance's entries for contra's stand
   still, a custom line, a container or a figure of the user's own
   (`userFigure:` keys, deferred by §7 question 5) stay its own. The
   dance's own dialect's entry for a borrowed figure is dropped even where
   the home dialect has none. The rejected alternative went by the ID's
   prefix alone, which reads those unprefixed keys as contra's.
   *Implementer's call:* a program matrix column, and a suggestion reason
   that names one, reads in `wordingFor` of the dances' form when every
   dance using it borrows its figure, so an English figure in a contra-only
   program takes its English name and contra's role terms; otherwise as
   before. The rejected alternative kept the column in its figure's form's
   dialect, English role terms included.
   *Implementer's call:* the blend comes before `dialectForDance`, so on a
   dance whose choreographer asks for larks and robins a borrowed figure's
   gendered name is dropped as the dance's own are. The rejected
   alternative blended afterwards, which would show such a name.
   *Review call* (the orchestrating session's, not the maintainer's): the
   dance detail's Canonical switch shows when the dialect chosen for the
   dance's form is not Canonical, or when the dance holds a borrowed figure
   whose words the blend changes; turned on, it shows borrowed figures
   canonically too. The rejected alternatives compared the blended dialect,
   which showed a switch that did nothing on every contra dance once an
   English dialect renamed an English figure, and compared the chosen
   dialect alone, which hid it on a dance whose borrowed figure did read
   otherwise.
   *The maintainer decided* (14 December 2026) that picking Canonical,
   in Settings, a program or a Perform session, does not override the
   home form's active dialect for a borrowed figure: the rule above holds
   for Canonical as for any other dialect.
   No shipped English movement has wording branches, so only a contra
   figure borrowed into an English dance can show one.
3. **The picker and the editor's warning** (§4.3, §4.5): landed.
   `MoveAutocomplete.borrowingFor`, set by the dance editor's figure rows
   (a row, a compound's or user figure's row, and a container's side or step)
   from `BorrowedFiguresScope`, appends the other borrowing form's figures
   after every option of the dance's own: moves and aliases listed as
   moves, not shadowed, never contra's stand still or (until the flip,
   below) a square call, whose
   name is exactly what is typed or, when no figure of the dance's own
   (shipped or the user's own) matches, that match it as the dance's own
   do. They are named with `figureTaxonomy` and always labelled with their
   form (`moveLabelWithForm(..., always: true)`); search, the By phrase
   panel, the perform swap sheet and the advanced query keep the default.
   An exact match moves to the front of its own group only, so a borrowed
   figure is first only when nothing of the dance's own is offered.
   *Implementer's call:* leaving the box takes another form's figure only
   when nothing of the dance's own is offered, so typing "cross" in a contra
   dance and leaving puts the row's text back rather than borrowing ECD's
   cross over contra's cross trails. The rejected alternative took the
   figure the text names exactly (AUTH-1). Enter took the first option
   then, so the two agreed. Since 30 December 2026 Enter takes what was
   typed ([ux.md](../design/ux.md) §3), so it borrows ECD's cross; leaving
   a row that has a move stays the more careful of the two (*agent's
   call*), and leaving an empty row does what Enter would. Nor does another form's
   figure named exactly keep a shorthand of the user's own from being sent,
   on Enter or on leaving the box. *Implementer's call:*
   a borrowed figure named exactly is kept within the list's cap of eight
   by taking the last slot. The rejected alternative let eight of the
   dance's own crowd it out.
   The warning (`other_form_figures`) counts, in contra and English
   dances, the figures of another form that are not labelled borrowings
   (`isLabelledBorrowing`): square calls, and shadowed figures, which
   included those a twin maps fully until step 5. As before, it reports the
   form most
   of them are from and how many are of that form. It names square calls
   as such, and
   otherwise says the dance's own form has a figure of its own for each;
   square dances keep the count and wording they had. (Until the flip,
   below, which retires both square cases.)
   *Implementer's call:* a figure a twin maps fully (case 2 of §4.5) was
   still counted, since until the upgrade it stayed in the dance; the
   rejected alternative left case 2 uncounted, so such figures would sit
   unmentioned and unlabelled. Step 5 removed this once the upgrade landed.
4. **Reading text** (§4.4): landed. `readBorrowedFigures`
   (`borrowed_figure_reading.dart`) holds the rule once. When the dance's own
   grammar leaves a line unrecognized (a custom line anywhere in its
   reading), the line is read with the other borrowing form's grammar
   (`lendingFormOf`: English for a contra dance, contra for an English one,
   none for a square; since replaced by `FigureCounterparts.lendingFormsOf`,
   below). That reading is taken only when each figure in it,
   each leaf of a container included, is a figure of that form's own
   taxonomy that resolves and is not shadowed in the dance
   (`takesBorrowedReading`); otherwise the line stays unrecognized. Its
   callers are free-text entry (`parseFreeTextFigureEntry`'s new
   `danceForm`, which the dance editor's Move box and Add
   figures from text sheet pass, as the Dance Organiser import does), the
   re-read of unrecognized lines (`reparseImportGapFigures`, so Re-check),
   the spreadsheet import, which the text and Markdown import reads
   through, and the Caller's Box, ContraDB and Caller's Companion imports
   (below). "Convert English dances" re-read with the ECD grammar alone
   (`borrowing: false`) until it was retired, and the parameter went with
   it. A typed borrowed figure's row is built with
   `figureTaxonomy`, so it takes its home form's values and carries its
   form's label as step 2 shows it.
   *Implementer's call:* one rule, with each caller reading the line with its
   own reader given the lending form's taxonomy, so a line borrowed into a
   dance reads as that path reads it in a dance of the lending form. The
   rejected alternative read every borrowed line with one shared reader,
   which would read a typed line in a contra dance otherwise than the same
   line typed in an English dance.
   *Implementer's call:* free-text entry borrows only when given the
   dance's form, which the dance editor passes from
   `BorrowedFiguresScope.danceForm`; a figure list with no scope (a
   combination) and the check of a shorthand's token read as before. The
   rejected alternative took the form from the taxonomy's, which would read
   English figures into a contra combination that the combination editor
   then refuses (§7, question 5).
   The Caller's Box, ContraDB and Caller's Companion importers call it too,
   at the point where a line their own reading leaves unrecognized would
   become an unrecognized figure, after their source's scrubbing and
   dialect: the Caller's Box on each `(beats)` line, on a compound's
   heading that does not read as its steps (`readTcbBorrowedFigures`) and,
   since "Steps under a title in the Caller's Box import" below, on each
   text step of a compound whose title contra does not read, or reads only
   with a qualifier,
   ContraDB on each row (`readContraDbBorrowedFigures`), and Caller's
   Companion on each body line, with its contra reading or its English one
   (`mapCallersCompanionDance`). Each of them, like free-text entry, the
   Dance Organiser import and the spreadsheet import, also reads each
   unread side of a contra dance's meanwhile line it does not borrow whole
   (`withBorrowedSides`, the maintainer's ruling of 13 December 2026 in
   §4.4; the Caller's Box import since that ruling, the others since
   "Per-side borrowing in every import", below). The Caller's Box and ContraDB make every
   dance a contra dance, so their lines borrow English figures, read as an
   import reads an English line (`readEcdLineFigures`); a Caller's
   Companion dance takes its form from its Type, or the "Are these English
   country dances?" answer, and a square never borrows (until the flip,
   below). *The maintainer
   decided* (13 December 2026) that these importers are routed, rejecting
   an earlier implementer's call that left them to reach the rule through
   Re-check: "The whole point of ADR-10 is that lines which would be
   declined to custom by one of those importers will instead be captured as
   figures recognized from another form."
   *Implementer's call:* a Caller's Box compound kept whole as custom
   because its heading reads but holds a top-level `;` is not read again,
   since contra's grammar read that heading; only a heading it leaves
   unread is. The rejected alternative read the other form's grammar over
   every custom block.
   *Implementer's call:* the words a note or custom text marks keep the
   dance's own taxonomy, since §4.4 covers lines of figures, not notes. The
   rejected alternative underlined another form's figure names in notes too.
   *Implementer's call:* the Add figures from text sheet's preview counts a
   borrowed line as read, and names no figure, so it shows no label; the
   rows it inserts carry it. The rejected alternative added the label to the
   preview, which would need it to name each line's figures.
   *Known misreading, since fixed:* three Caller's Box lines in contra
   dances that call a square-style grand chain for one role ("Robins grand
   chain (with Opposite)") read as ECD's grand chain, a grand right and left
   for all. *The maintainer decided* (13 December 2026) first to borrow the
   square figure, then, as contra's `chain` shadows the square one, to add
   a contra `grand_chain` of its own (both recorded on #2950). It shares
   ECD's name, so it shadows ECD's as a borrowed figure, and those lines
   read as contra's.
5. **The silent upgrade** (§4.6): landed. `upgradeBorrowedTwins`
   (`borrowed_twin_upgrade.dart`) rewrites each borrowed figure of a contra
   or English dance that `FigureCounterparts.fullTwin` maps fully as the
   twin, inside containers as at the top level, and leaves every other
   figure, a square dance and the dance's form as they are; it re-reads no
   words. It runs in four places. A save or an import upgrades as it
   writes (`DanceRepository._upsert`, beside the taxonomy normalisation),
   on every create and update whose caller stamps the write. A caller that
   writes a record with a stamp it keeps passes `upgradeBorrowedTwins:
   false`, since a changed body under a kept stamp would break sync-spec
   §6.5's I1: an archive restore writes each dance as the backup holds it
   and, once the restore commits, upgrades the restored dances with the
   method below; an import's undo puts back the dance it replaced, bytes
   and stamp, and upgrades nothing afterwards, leaving it to the dance's
   next save or the upgrade after the next sync pass that applies a dance.
   Every other write that keeps a record's stamp — the sync write, and a
   trash restore (*agent's call* below) — is likewise not upgraded as it
   writes. A sync write keeps the peer's bytes (`writeFromSync`), so after
   a pass that applied a dance the app's sync runtime calls
   `DanceRepository.upgradeBorrowedTwinsInStore`, which writes each dance
   it changes as an ordinary edit, as "Convert English dances" did, and
   writes none it does not change (I2); the write schedules the pass that
   uploads it. And `ensureMigrated` runs the same method over the
   collection when the fingerprint of the shipped twin tables
   (`twinTablesFingerprint`, a SHA-256 of a canonical rendering of the
   tables' entries and mappings; it leaves out `FigureTwin.facesDancer` and
   `seeded`, which the maintainer decided on 22 December 2026 to add the next
   time those tables change) differs from the one stored at
   `__borrowed_twin_upgrade_fingerprint__`, absent included, and stores it
   once the pass has examined every candidate. The method writes each
   dance in its own nested transaction, so a dance whose write fails is
   rolled back alone, logged, and left for its next save or the upgrade
   after a sync pass, while the rest are upgraded; no such failure, nor
   any error the pass throws, stops `ensureMigrated` from completing, and
   a pass that throws writes no marker. It rebuilds the derived index for
   each chunk of written dances in one bulk pass. Its progress is not
   reported: the startup screen's only progress bar is labelled as the
   search index being rebuilt, and the pass would send it from full back
   to empty, so the screen stays indeterminate while it runs. The marker is
   installation state (`deviceScoped`, left out of backups) and is listed
   among the one-time repairs the migration preflight snapshots for. Dedupe
   compares figures as a save stores them: `choreographyFingerprint`, which
   the import's confident match and fresh-attach dedupe (sync-spec §6.10)
   share, and the import review's figure diff upgrade an incoming body's
   borrowed figures before comparing it, so a file or a peer's body that
   still holds a contra figure matches the English dance the upgrade
   rewrote; legacy move IDs are normalised first, as a save does. The
   comparison uses the build's own twin tables, so two builds whose tables
   differ (a build before step 5 and one after, or two after it with
   different twin entries) can disagree about which pairs are duplicates
   at fresh attach, and one leaves as two dances a pair the other merges,
   until every device runs the same version. *The maintainer decided*
   (13 December 2026, "Accept, document"; recorded on
   #2903) to accept and document this. The
   editor's warning no longer counts a figure a twin maps fully (case 2 of
   §4.5), which step 3 counted until now. *The maintainer decided*
   (12 December 2026) that the pass over the collection is gated by a
   per-installation marker holding a fingerprint of the twin tables, and runs
   when the fingerprint changes. The rejected alternatives were a version
   number bumped by hand and a scan at every launch.
   *Agent's call* (the implementing session, after its review of step 5;
   not the maintainer): every automatic upgrade — after a sync pass, after an
   archive restore and in the pass over the collection — is stamped one
   stored tick past the `updatedAt` of the body it rewrote, not at the
   clock or the backup's creation time. A human edit of the dance made
   anywhere after that body, still in flight or made after a backup, has a later stamp and wins last-writer-wins (§6.3)
   instead of losing to a rewrite of the version it replaced — unless the
   edit is stamped in the same one-second slot as the upgrade (stamps are
   whole seconds), when the two tie; and two devices with the same twin
   tables that upgrade the same version write the same body under the
   same stamp. The rejected alternative stamped at the clock (or, for a
   restore, the backup's creation time), which can beat such an edit.
   The one-tick stamp does outrank another device's edit made in the same
   second as the body it rewrote, a tie sync puts to the user (§6.3). So the
   upgrade skips a dance whose choice is waiting in the review queue, and an
   archive restore, which clears that queue, skips the dances whose choice
   was waiting when it began. A skipped dance is upgraded at its next save,
   or after a sync pass that applies a dance once the choice is gone. *The
   maintainer decided* (24 December 2026, recorded on #3163) to fix this
   and to accept what is left: a same-second edit this device has not synced
   yet is in no queue, so the upgrade outranks it and nobody is asked.
   One more case is left: a restore, a file import and joining a store clear
   the queue, and an upgrade that runs before a sync pass has read the other
   device's copy again (after a pass cut short, say) finds nothing queued
   and can still settle the choice.
   *The maintainer decided* (25 December 2026, recorded on #3163) to accept
   that too, as a known limit; the rejected alternative stored which dances
   were waiting, so that the list outlives the queue.
   *Agent's call* (the implementing session, not the maintainer): skipping
   the dance, as the pre-stable audit proposed (item F-15), and reading the
   queue in the upgrade itself rather than in each caller. The rejected
   alternative, one check at startup only, would leave the dance to the
   next pass after a sync, which examines every candidate.
   *The maintainer decided* (13 December 2026, "One tick past +
   auto-resolve"; recorded on #2903) to keep the one-tick stamp and have sync merge settle
   the ties it makes routine: devices whose builds have different twin
   tables upgrade one version to different bodies under one stamp, and a
   build before step 5 can save the version it holds in the same second.
   Sync merge settles an equal-stamp tie between dances without asking
   when each copy, its figures read as a save on that build stores them
   (move IDs normalised, borrowed figures a twin maps fully upgraded), has
   every field the user is shown equal; it keeps a copy already stored
   that way, else the copy with the lowest content hash, which the upgrade
   after the sync pass then rewrites one tick past its stamp where it still
   holds a borrowed figure a twin maps fully (a copy differing only in a
   legacy move ID waits for its next save), the same on every device
   running that build (sync-spec §6.3, amended 13 December 2026). A build whose twin tables cannot see the two as one, an older
   build among them, still asks, as does a same-second human edit that
   differs in anything but such figures: it is an ordinary equal-stamp
   conflict.
   *Agent's call* (likewise): the marker is written once the pass has
   examined every candidate, even if some dance failed. The rejected
   alternative withheld it after any failure, rerunning the whole pass at
   every launch, with no cap, while one dance stayed unwritable.
   *Agent's call:* after a sync pass, the dances examined are those whose
   derived `dance_figures` rows hold a move some twin table maps from into
   the dance's own form, found by one indexed query per borrowing form;
   the same queries choose the dances the pass over the collection
   decodes. Not every figure they find maps fully, so some of the dances
   decoded are not changed. The rejected alternative carried the applied
   dances' ids across the sync worker's isolate boundary, which reports
   only the kinds applied; it would widen that message, and would miss a
   dance a failed pass applied before it threw.
   *Agent's call:* the pass over the collection runs last in
   `ensureMigrated`, after the retained sync fields are promoted, since it
   edits dances and a kept field must reach its record before any edit
   does. The rejected alternative ran it beside the figure repairs.
   *Agent's call:* the fingerprint covers the tables alone, with a version
   of the upgrade itself to bump if its rule changes, not the taxonomies'
   versions. A taxonomy change that lets a twin hold a value it refused
   before upgrades the figure at its next save or sync rather than in a
   pass. The rejected alternative fingerprinted the taxonomy versions too,
   which would pass over the collection at every taxonomy release.
   *Agent's call:* a trash restore (`DanceRepository.restore`) brings a
   dance back with its own body and stamp and does not upgrade it, so that
   undoing a delete revives the record rather than also editing it; the
   dance is upgraded at its next save, or after the next sync pass that
   applies a dance. The rejected alternative ran the stamped upgrade over
   the restored ids, adding a content edit to every Undo.
   *Agent's call:* a figure the upgrade will change is not counted by the
   editor's warning even before the dance is saved. The rejected
   alternative counted it until saved, naming a figure that the save then
   silently changes.
   **The meter of the dance.** *The maintainer decided* (13 December 2026):
   "Counterparts traveling into ECD should respect the meter of the dance
   in which they're used." ([#2903](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7679358463))
   The first rule kept a figure's home count in
   beats, so a contra pass through (usual 2 beats, one bar) in an English
   dance in 3/4 became a 2-beat `ecd_pass_through`, two-thirds of a bar.
   Since algorithm version 2 of the upgrade, a contra figure that states no
   count becomes its ECD twin with its usual count read in contra's bars of
   two beats (the standard `4*8*2`; `contraBeatsPerBar`) and counted in the
   English dance's beats per bar: a pass through is 3 beats in 3/4 and 2 in
   2/2 or 6/8, a circle 12 in 3/4. Where that is the twin's usual count, no
   count is stored, as before. ECD's usual counts are fixed beats that do
   not follow the meter (`ecd_taxonomy.dart`), so a twin in 3/4 usually
   stores its count.
   *Agent's call:* the dance's beats per bar is the bar its editor, Perform
   and exports count by (`danceBeatsPerBar`): the stated beats per bar,
   else the meter, else the phrases' one beats per bar, which is 2 in the
   standard structure, so a dance stating neither keeps the contra count.
   A dance whose phrases differ in beats per bar has no one bar length and
   keeps the count as it danced, as before. The rejected alternative
   counted such a figure by the phrase it starts in, which the upgrade does
   not know without walking the dance's timing, and which would change if
   a figure before it changed length.
   *Agent's call:* a stated count is not converted: a count typed in an
   English dance's editor is entered in its bars and stored as the dance's
   beats, and a stored count cannot say whether it was typed or seeded. The
   editor never seeds a contra figure that has a twin in an English dance:
   its picker offers only borrowed figures no English figure shadows
   (`MoveAutocomplete`), and a typed or imported line is taken as borrowed
   figures only when none is shadowed (`takesBorrowedReading`), so such a
   figure has no twin to become. A contra figure with a twin reaches an
   English dance with a stated count another way: chiefly a dance whose
   Type is changed from contra to English, since every figure picked in a
   contra dance stores its usual count. *The maintainer decided*
   (13 December 2026, [#2903](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7679748359))
   that a change of Type from contra to English converts the count of each
   contra figure with an English twin into the new dance's bars, choosing
   that from the options put to them over storing whether a count was
   seeded or typed and over leaving such counts in contra beats. The editor
   does so in the change of Type's own undo step
   (`DanceEditorController.setForm`), by the rule the upgrade reads an
   unstated count by (`contraCountInBars`, which `twinOf` also uses), in
   the bar a save counts by (`danceBeatsPerBar`, after the phrases take the
   dance's Meter or Counted in count): a pass through picked while the dance
   was contra, 2 beats, is 3 beats once it is English in 3/4, and saves as
   a 3-beat `ecd_pass_through`. In a bar of two, or where the phrases differ
   in beats per bar, no count changes; nor does one that is no whole number
   of the new beats or that its twin cannot hold, nor a use of one of the
   caller's own compound figures (#709), which has no move or count of its
   own (its count is its expansion's).
   *The maintainer decided* (13 December 2026, [#2903](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7682737117)):
   "Convert once". The counts are converted only the first time an edit
   makes a contra dance English; an Undo of that change arms the
   conversion again (*agent's call:* a Redo of it disarms it again, as the
   redone change converted). No later change of Type in the
   same edit changes a count either way, so a dance changed back to contra
   keeps its English counts, and English again converts none
   (`DanceEditorController._countsInEnglishBars`, set by the first change
   from contra to English; kept with each undo step, not persisted). The
   maintainer chose this over the
   agent's restore-on-change-back, which review kept finding holes in, and
   over remembering each figure's conversion.
   *Agent's call:* a dance opened English starts with the mark set, so
   changing it to contra and back converts none of its counts: a stated
   count in an English dance is in its own bars already, and a borrowed
   contra figure the upgrade would map is a twin by its last save. The cost:
   a figure picked while such a dance was briefly contra keeps its contra
   count (a pass through stays 2 beats in 3/4). The rejected alternative
   started every opened dance unmarked, which would re-count, on a change to
   contra and back, a stated count the dance already held in its bars.
   *Agent's call:* the mark is not persisted, so a dance opened again, or a
   restored autosave draft, takes it from its form: one left contra after
   its counts were converted (made English, then contra, then saved, or
   the app closed before saving) converts them again on its next change to
   English, a pass through picked in contra going 2, 3 and then 4½ (left
   at 3, as no whole count) and a circle 8, 12 and 18 in 3/4. The rejected
   alternative kept the mark in the autosave draft, a change to a
   persisted format, and would still lose it for a dance saved contra.
   *Agent's call:* a change to English from a square converts nothing and
   leaves the mark as it is, so a later change from contra still converts.
   The rejected alternative converted from a square too, beyond the
   decision's "contra to English".
   A change of Type from any other form, or from English to contra, changes
   no count; a stated
   count the upgrade meets anywhere else (an import, a sync, the pass over
   the collection) is still carried as it is. A Meter typed after the dance
   is made English already kept every count's bars, borrowed figures'
   included (`onMeterChanged`, A2-02), so only a bar the dance states
   before its Type changes needed the conversion.
   *Agent's call:* a figure's count is converted only when, with the new
   count, a twin maps it fully (`FigureCounterparts.fullTwin`), so a save
   makes it the twin with that count. The rejected alternative converted
   every figure the twin table lists, which would also re-count one the
   save keeps borrowed (a roll away whose guiding dancer stays put, a count
   too long for its twin), leaving a contra figure stating English bars.
   *Agent's call:* a sequence's steps are converted with the other figures,
   and a meanwhile's sides and a modifier's parts too, with a group's count
   following its sides again where it did before. A contra dance's sequence
   states no span of its own (the editor drops one when a dance is made
   contra), so it counts its steps and its length follows them, with no
   `sequence_span_mismatch`. A meanwhile's or modifier's count of its own
   (one that does not follow its sides) is converted the same way, where
   the result is a whole count within a count's bound (64 beats,
   `ParamKind.beats`), when any figure in the group was. The
   rejected alternatives converted top-level figures only, leaving a pass
   through in a sequence two beats where the same figure beside it became
   three, and kept a group's own count, leaving it shorter than its
   converted sides; converting a group's count when none of its figures
   was would leave it longer than them instead.
   *Agent's call:* a converted count is marked as the caller's own
   (`FigureDraft.beatsTouched`), as the same count is once the dance is
   saved and reopened, so a later edit of a param that changes the move's
   usual count (a swing's balance) does not set it back to the contra
   usual count; it stays as converted, as a typed count does. The
   rejected alternative had the count follow the new usual count in the
   dance's bars, which needs the row editor's param rules
   (`applyParamChange`) to know which counts are in English bars, a change
   beyond the change of Type. A count rescaled by a Meter edit
   (`rescaleFigureBars`) is not so marked and can still be set back, as
   before this change.
   *Agent's call:* a length that is no whole number of the dance's beats
   (an odd contra count in a bar of three) has no twin there and stays
   borrowed; no shipped contra source of a twin has an odd count (every
   default and `paramBeats` value in `contra_taxonomy.dart` is even), so
   none does today. The
   rejected alternative rounded it, stating a count no source gave. A
   length longer than a count can hold (64 beats, as a hey for three's
   eight bars are in a bar of 9 or more) has no twin there either, and the
   figure stays borrowed.
   *Agent's call* (not the maintainer): a step of a `sequence` in a dance
   whose form gives sequences a span of their own (`formHasSequenceSpan`:
   English, and square, into which no shipped twin table maps) that states no count stays
   with no count when it becomes its twin, whatever the meter and whatever
   the twin's usual count. Its time is a share of the sequence's span
   (ADR-006 §5.5, `sequenceSpanIssue`), not its home move's usual count, so
   a count given it would overstate the sequence: a 12-beat English
   sequence in 3/4 of a bare contra circle and swing became a 12-beat
   circle and a 12-beat swing, and the dance gained a
   `sequence_span_mismatch` warning the user never caused. The same held
   before the meter rule wherever the twin's usual count differs from the
   home one (a contra pass through's 2 beats against ECD's 4). The
   rejected alternative scaled the step's count anyway, which overstates
   the sequence. Only a sequence's own steps share its span: a meanwhile's
   sides and a modifier's figures carry counts that are never summed
   against the container's (`Figure.meanwhile`, `Figure.modifier`), so
   they keep the rule above, and a step that states a count carries it as
   it is. "Convert English dances" still gave such a step its home count
   where the twin's usual count differs, as before, until it was retired.
   *Agent's call:* whether a twin exists can depend on the bar (a length
   no count can hold), so the editor's warning asks `fullTwin` with the
   bar the save counts by, and as a sequence's step for a step of an
   English sequence: it names exactly the figures the save keeps
   borrowed. The rejected alternative asked without a bar, which named a
   figure as upgraded that the save then kept. The save path, the pass
   over the collection and the import
   review's draft read the bar length from the dance
   (`danceBeatsPerBarForTwins`); sync merge's tie rule and dedupe read it
   from the body's `form`, `phraseStructure`, `meter` and `beatsPerBar` as
   the archive codec decodes them (`danceBodyBeatsPerBarForTwins`), so
   every device on a build reads one body the same way. Dedupe still
   leaves `meter` and `beatsPerBar` out of what it compares, but its
   figures now depend on them: two copies of a dance that differ in meter
   and still hold such a figure can fingerprint apart. "Convert English
   dances" (`ecdTwinOfContraMove`) kept the old count rule: its dances
   were stored as contra, it was about to be retired, and threading the bar
   through its conversion was more than a one-line change. It has been
   retired since (below); `ecdTwinOfContraMove`, which outlives it in
   `figure_counterparts.dart`, still converts with no bar length.
   The upgrade's algorithm version is bumped, so the pass over the
   collection runs again on an installation that ran version 1. A dance
   version 1 already upgraded holds English figures, no longer borrowed,
   and is not repaired by the rerun. No distributed build held version 1
   (no release tag contains ffda2a86c, and releases are built only from
   tags), so none needs a repair. *(Amended 22 December 2026: v1.0.0-beta
   and v1.0.0 contain ffda2a86c, but also fc5bfedc5, which bumped the version
   to 2, so it is still true that no distributed build held version 1.)*
   Two devices on one build that upgrade one version of a dance before
   they sync publish the same record, body and stamps, so under sync-spec
   §6.3 the pair is not a tie and they converge (checked against the
   specification and by a test that upgrades one body in two databases and
   compares the records each would publish, not by a two-device sync test).
   Devices whose builds have different twin tables write different bodies
   under one stamp: a tie, which the merge rule above settles on a build
   that maps both to one body (checked by merge-plan tests, not by a
   two-device sync test).

*The maintainer decided* (12 December 2026) to retire both conversions that
predate English as a dance type, since an import can now say a collection is
English: the on-launch prompt that changes dances tagged "ECD" to English
dances, in its own pull request (done: the prompt is gone, and its setting is
kept classified but no longer read), and "Convert English dances" (§4.6), once
the silent upgrade has landed (done, after step 5: its Settings row and
screen, `migrateEcdDance`, `ecdReadingOfContraWording` and the repository's
preview and apply are gone; it wrote no setting or marker of its own, only
dances, so nothing persisted changes). The upgrade then covers its twins, and
step 4 its re-reading of unrecognized lines. Re-reading a contra figure's
words with the ECD grammar, and converting a contra formation to its ECD
shape, are retired with it. `ecdTwinOfContraMove` stays, as the contra-to-ECD
conversion of one figure by `twinOf` with no bar length, and
`ecdFormationFromContra` stays for the dance editor's change of Type and the
importers.

**Squares joining borrowing: the plumbing (implementation, no change in
behaviour).** *The maintainer decided* (14 December 2026) not to exclude
square figures from borrowing, revising §4.8 and §7 question 4
([#2903 comment 7690750222](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7690750222)),
and that a line the dance's own grammar leaves unread is tried with the
other forms in a fixed order, contra trying English then square, English
trying contra then square, square trying contra then English, where "the
first grammar that reads the whole line decides" and a shadowed reading
does not fall through
([#2903 comment 7691973473](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7691973473)).
The first pull request toward that changes nothing a user sees, since the
shipped borrowing forms are still contra and English:
`borrowingForms` became `FigureCounterparts.borrowingForms`, which a test
can set (`shippedBorrowingForms` by default), and everything that read the
set reads it there; `lendingFormOf` became `FigureCounterparts.lendingFormsOf`,
the decided order (`lendingOrder`) kept to the borrowing forms other than
the dance's own; `readBorrowedFigures` tries each lender in turn; and each
caller's reader is an exhaustive switch on the lending form, which reads a
square lender as nothing. Square reading in the importers' adapters is the
maintainer's to coordinate separately (comment 7691973473); free-text entry
and Re-check wait for a name-only square reader.
*Corrected 14 December 2026:* that sentence misrecorded decision 1. The
maintainer ruled
([#2903 comment 7703572964](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7703572964))
that no import path was to be excluded: "I just meant that I would work on
improving fidelity in the adapters separately per-text-source. This should
just be a part of the standard import from anywhere, like the rest of the
text import path - I don't want per source forking". Every caller's square
lender now reads a square call's name, as the next paragraph but one
records (the name-only square reader).
*Agent's call:* a lender *reads* a line when its reading is non-empty and
leaves nothing unread (`leavesLineUnread`, no import-gap custom line at any
depth), the test the readers already used for a line read; a reading the
lender makes of the whole line decides even when it holds a figure of a
third form, and is then not taken. The rejected alternative passed such a
reading on to the next lender, which would make "decides" depend on what
the reading holds, not on whether the line was read.
*Agent's call* (an exception to "the first reader decides"): a line that
says `loop` outside a bracketed aside is treated as one the English
grammar does not read, though it reads one as a turn single (#2967, above),
so the next lender is tried, where before English was the only lender and
the line stayed unread. The rejected alternative let English decide and
then left the line unread, which would keep a later lender from a line
English was only kept from to protect contra's own reading of a loop.
*Agent's calls, not the maintainer's* (recorded among the agent's own
calls in comment 7691973473, beside the maintainer's decisions): the
picker groups borrowed offers by lender in that order, and it leaves out
a later lender's figure when an earlier lender's figure it found for the
same text is its counterpart (`counterpartsOf` in the earlier lender's
figures). *Agent's call:* that is judged against the figures found for the
text typed, so a figure is left out only while its stand-in is listed
(`sq_` in a contra dance lists the square's lead, though `lead` lists only
ECD's); the rejected alternative judged it against every figure the dance
is offered. *Agent's call:* of the borrowed figures named exactly, only the
first moves to the front of the borrowed ones and keeps the last place
when the dance's own fill the list; two of different lenders named
exactly alike are namesakes, so the later is already left out.

**Squares joining borrowing: counterparts for square calls.** *Agent's
call* (recorded among the agent's calls in
[#2903 comment 7691973473](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7691973473)):
four listed pairs that the namesake match misses, contra's allemande and
square's hand turn, contra's balance the ring and square's balance,
square's dosido and ECD's back to back, and square's hey and ECD's hey for
four (`listedFigurePairs`). The rejected alternative wrote square twin
tables now, which the maintainer's decision 4 in that comment left for
later; a listed pair maps no values, so it upgrades no figure and leaves
the twin tables' fingerprint, and the pass over the collection, as they
were. *The maintainer decided* (comment 7691973473, decision 3, "Follow
the target") that an alias is shadowed whenever the figure it names is:
`counterpartsOf` adds an alias's target's counterparts to its own. With
the shipped borrowing forms, contra and English, that changes one thing a
user sees: contra's pass by, an alias of its pass through, which ECD's
pass through stands for, is no longer offered in English dances' figure
picker nor taken from a line typed or imported there. An English dance
that already holds one, picked or read before this change or kept by a
change of Type, keeps it: its row loses the "· Contra" label, and the
dance's warning counts it among the figures English has one of its own
for (§4.5, case 3); no twin maps it, so it is never upgraded. Contra's meltdown
swing, an alias of its swing, is shadowed in English dances too, but it
is not listed as a move and the readers store it as a swing, so no picker
or reader offered it before. Squares' own dances and square calls are not
borrowed yet, so the square pairs change nothing a user sees until they
are (they are since the flip, below). With the alias rule, one of the four, balance the ring and square's
balance, decides no shadowing on its own (balance the ring is an alias of
contra's balance, which square's balance already stands for); it is kept
so that square's balance lists balance the ring among its counterparts.
*Agent's call:* the rule runs one way: an alias takes its target's
counterparts, but a figure that stands for the target does not thereby
stand for the target's aliases, so a later lender's figure is not left out
of the picker for an earlier lender's alias of its counterpart (reachable
only when a square dance borrows, and has no forward and back of its own,
and so in no shipped build, the flip included, since squares have one). The rejected alternative also counted the
own form's aliases of each counterpart. It would decide no shadowing
(`isShadowed`; a figure with a counterpart already has one) and change
only the picker's leaving out of a later lender's figure (`standsIn` in
`move_autocomplete.dart`), the one other reader of `counterpartsOf`, in
that same unshipped case; it was left out as going beyond the
maintainer's rule, which runs from an alias to its target.

*The maintainer decided* (14 December 2026, #2903, the last change that
issue tracked) a fifth listed pair, square's pass by and ECD's pass through.
Contra's pass by, an alias of its pass through, already stood for both
square calls, but nothing tied square's pass by to English's pass
through, so an English dance's picker offered "pass by · Square" though
typing `pass by` there gave text (contra, the first lender, reads it, and
contra's pass by is shadowed in English dances). With the pair, square's
pass by is shadowed in English dances and is neither offered nor read
there; no other form's dances change, and the twin tables' fingerprint
is unchanged.

**Squares joining borrowing: the name-only square reader.** *The
maintainer decided*
([#2903 comment 7691973473](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7691973473),
decision 1, "Mostly option A") that, as a stopgap until ADR-007 phase 3's
square parser ([ADR-007 §9](007-square-dance-canonical-grammar.md#9-delivery-phases)),
a line that is just a square call's name reads as that call, with the
square taxonomy, in two roles: as a square dance's own first pass, and as
the square lender to contra and English dances; and (correcting how that
decision was first recorded here,
[#2903 comment 7703572964](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7703572964))
that it is part of the standard text import from every source, with no
source excluded and no per-source forking: free-text entry, Re-check
unrecognized figures, and every importer (Caller's Companion, CSV and the
notes documents read through it, Caller's Box, ContraDB, Dance Organiser).
Improving the fidelity of each source's reading of squares is the
maintainer's separate work.
`readSquareCallName` reads a line whose whole
text is the name of a move or alias of the squares' own taxonomy, or the
active dialect's name for one, as contra's typed names are read
(`figureFromWholeTypedName`: case, `&`, hyphens and an ending full stop
ignored), and `readTypedSquareCall` reads it with a count typed on it
(`allemande left (8)`); nothing else on the line is read: no dancer before
the name, no direction, no `;` clauses (but for "The Caller's Box's glossed
sweep a quarter" and its "broken circle", below). In a square dance every
path reads
the line as a square call's name first, before contra's grammar
(`readSquareDanceLine`; free-text entry and Re-check after the user's
shorthands); then every path calls one rule for a line its own reading
leaves unread, `readUnreadLine`, which tries that again and then the
lending forms (`readBorrowedFigures`), whose square lender reads it the
same way. Each caller's reader is still an exhaustive switch on the form,
and each one's square arm is `readTypedSquareCall`, given the count the
caller reads off the line as its contra and English arms are (Caller's
Companion's `(8)` prefix, a spreadsheet's `(16 beats)`, a ContraDB row's
count column and progression mark). The Dance Organiser import reads each
clause through free-text entry. As a lender it reads a contra or English
dance's unread line, after that dance's other lender, and its call is
taken when unshadowed (§4.4, "the first reader decides"); squares lend
nothing while `shippedBorrowingForms` is contra and English, so in this
build only the first role is seen (both are, since the flip, below). Before it landed, free-text entry and
Re-check read no square call's name in a square dance: every such line was
custom, and the only lines a square dance read as figures were contra's
stand still, which is no square call's name. The Caller's Companion and
spreadsheet importers read a square's lines with contra's grammar and kept
the contra figures it gave, so there a line that is a square call's name
and that contra's grammar also reads (`allemande left`) changes, from
contra's figure to the square call, as free-text entry reads it. Every
contra, English and square name and alias, with counts and in `;` and `||`
lines, and the free-text corpus, were compared before and after, through
the Caller's Companion, CSV, Caller's Box and ContraDB importers as well
as free-text entry and Re-check: in contra and English dances nothing
changed, and in a square dance each figure that changed went from an
unread line, or from a contra figure read from a line that is a square
call's name, to that square call.
*Agent's call, following the maintainer's ruling* (decided by the
coordinating agent session, not the maintainer): every importer reads a
square dance's line as a square call's name before contra's grammar, as
free-text entry does, since the ruling asks for no per-source forking. The
rejected alternative read the name only where an importer's own reading
left the line unread, which kept contra's allemande for `allemande left`
in a Caller's Companion or spreadsheet square dance where free-text entry
gives `sq_allemande_left`.
A square dance's line the name reader does not read is still read
differently by source. Free-text entry and Re-check keep it custom unless
contra's grammar gives figures a square dance holds (`figureFitsForm`); the
Caller's Companion and spreadsheet importers keep the contra figures
contra's grammar gives (`swing partner` is contra's swing there). *The
maintainer decided* (14 December 2026, #2903) that those two importers
move to the common rule in the pull request that makes squares a borrowing
form, where contra's figures come back through the contra lender as
borrowed figures, so no import loses figures in between; this change
leaves the difference as it was. *(Done in the flip, below.)*
*Agent's call:* a line that states a count of its own when the importer
has read one off it already (`(16) Grand square (8)`) is not read as a
call: two counts for one call are a stray count, as free-text entry treats
one. The rejected alternative let either count win, dropping the other
without a trace.
*Agent's call:* an importer that does not read each side of a meanwhile on
its own for a contra dance (Caller's Companion, CSV, ContraDB) does not
for a square dance either; Caller's Box, which does for a contra dance, reads them
through the same rule. The rejected alternative added side reading to
those importers for squares alone, a per-source change the ruling leaves
to the maintainer. *(Those importers now read each side for a contra
dance, and still not for a square dance: "Per-side borrowing in every
import", below, which gives the reason.)*
*Agent's call:* an alias reads as the alias (`allemande left` is
`sq_allemande_left`), as contra's reader stores `see_saw`, rather than as
the move it names; a search keyword is not a name, as for contra's reader.
The rejected alternative also read keywords, which hold loose and legacy
words contra's reader does not read.
*Agent's call:* a user's shorthand is matched before the square name, as
in every form, so a shorthand whose token is a call's name keeps its
expansion; the rejected alternative read the name first, which would have
made such a shorthand unreachable.
*Agent's call:* in a square dance, free-text entry (and the Dance
Organiser import, which reads through it) also reads each unread side of a
meanwhile (`hey || hey`) as a square call's name, since Re-check
reads each stored side on its own and would otherwise upgrade a line just
typed; the rejected alternative read only the whole line, which leaves
Re-check something to find in a line it was given moments before.
Re-check read the names without a dialect, as it read every line, until
*the maintainer ruled (23 December 2026)* that it reads in the collection's
dialect: a line or a side that a form's grammar does not read as stored is read
by it again in the role words of the dialect chosen for the dance's form, before
the next form's grammar is asked, and a square call by that dialect's name for
it. *Agent's call:* the halves of a box circulate, of
a long wave or of a titled sequence are left as they are. The app words all
three with a `while` of their own (`balance & box circulate - leads cross
while follows loop left`), and a Leads/Follows sheet that an older version
imported has the halves as two sides, so reading the second would put a cast
beside the box circulate it is part of. A titled sequence is known by a first
side that has a ` - ` and does not read. The rejected alternative joins the
halves again.

**Squares joining borrowing: the flip.** *The maintainer decided*
(14 December 2026, #2903) the rule every path follows: "each dance type
should follow its own import path first, then pass lines that would
decline to custom text over to the lender, which would then determine if
that line parses as any other dance form and returns that structured,
borrowed figure instead (following the order of dance forms we aligned on
previously)." `shippedBorrowingForms` now holds square with contra and
English, so square dances borrow contra's figures, then English's, and
contra and English dances borrow square calls after each other's
(`lendingOrder`). *The maintainer decided*
([#2903 comment 7708597677](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7708597677),
"In the flip PR") that the Caller's Companion and spreadsheet importers
move to the common rule here: a square dance's own reading there is a
square call's name, as everywhere else, and contra's figures reach a square
dance only through the contra lender, as borrowed figures. The labels and
the warning of §4.5 apply to square dances as to contra and English dances
(an agent's call, recorded on
[#2903 comment 7691973473](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7691973473)):
a borrowed figure squares have no counterpart for carries its form's label
(`mad_robin` · Contra, `ecd_siding` · English (ECD)); one squares have a
call for (contra's swing, which `sq_swing` stands for) is counted by the
warning; a square call in a contra or English dance is case 3 or 4 like
any other form's figure, so case 1 of §4.5 is retired. The warning's two
square wordings, `validationOtherFormFigures` (a square dance's, which
named the form the picker offered) and
`validationOtherFormFiguresSquareCalls` (square calls in a contra or
English dance), are removed in every locale; every dance's warning is now
`validationOtherFormFiguresShadowed`. No persisted format, settings key or
stored field changes: the warning's data loses its `pickerForm` entry, and
a validation issue is not stored. No twin table maps into or out of
squares (decision 4 of comment 7691973473 leaves those for later), so the
twin tables' fingerprint is unchanged and the pass over the collection
does not run again for this build; a test compares the shipped
fingerprint with the fingerprint of contra's and English's tables alone.

What a user sees change:

- **Square dances.** A line a square dance's own reading leaves unread is
  read by contra's grammar, then English's, in free-text entry, Re-check
  unrecognized figures and every importer, and kept when no figure in it
  is shadowed in a square dance: `California twirl` is contra's, `siding`
  English's, `Neighbors cross` English's cross. A reading with a figure
  squares have a call for (contra's swing, circle, promenade, long lines,
  balance, pull by, turn alone) is not taken, and the line stays text, as
  the rule of comment 7691973473 says ("a shadowed reading does not fall
  through"). In the Caller's Companion and spreadsheet importers that is a
  change: there a square dance kept every figure contra's grammar gave it,
  so `Swing partner` was contra's swing and is now text, as free-text entry
  already kept it. The note above that "no import loses figures in
  between" holds for contra's figures squares have no call for, which come
  back as borrowed figures; it does not hold for the shadowed ones, which
  until ADR-007 phase 3's square grammar now stay text in every path alike.
  *The maintainer decided* (14 December 2026, #2903) that this is right:
  "Figures that exist in the squares taxonomy that would fail to parse,
  because we don't have a full importer for squares yet, should not take a
  matching figure from another form as a borrowed figure. They either stay
  custom square dance figures, even though they would parse in a different
  taxonomy (less work), or they parse in that other taxonomy then convert
  back using a known mapping (probably too much work)"; the first is what
  this does. Reading square dances from text is a separate issue from this
  record ("it's not like it's a new problem, it was an issue before this
  ADR too").
  Contra's stand still, the placeholder in every form, still reads in a
  square dance (below).
- **Contra and English dances.** A line both of the dance's other readers
  leave unread may now be a square call (`Grand square` in a contra dance
  is `sq_grand_square`, labelled · Square), and the picker offers square
  calls the dance's form has no counterpart for, after the other lender's,
  labelled with their form. Nothing else in a contra or English dance
  reads differently.
- **Wording (§4.7).** A square dance's dialect is now blended like every
  other's: a contra or English figure in a square dance takes its name
  from its home form's active dialect, with the square dialect's role
  terms, and a square call in a contra or English dance its name from the
  active square dialect. A square dialect's own names for contra figures
  (the legacy contra figures many square dances still hold from before the
  square taxonomy) are therefore no longer shown for a figure borrowed into
  a square dance, in the dance's views or a program's matrix. This follows
  from §4.7 and the revision of §4.8. *The maintainer decided* (14
  December 2026, #2903): "Follow §4.7"; the changelog and the user guide
  say so, since a user with a customised square dialect will notice it.
- **One name, two lenders' figures, by path.** The review of this change
  found that a square dance's lenders give some names a contra figure in
  one path and an English one in another: free-text entry's contra grammar
  reads a bare `mad robin`, but Re-check's and the Caller's Companion and
  spreadsheet importers' does not, so the English lender reads it there,
  as ECD's mad robin (likewise `orbit`, `gate`, `contra corners`,
  `circular hey`, `dolphin hey`, `hey for three`, `turn as a couple`).
  *The maintainer decided* (14 December 2026,
  [#2903 comment 7714281551](https://github.com/ibanner56/CallersCompendium/issues/2903#issuecomment-7714281551),
  as clarified there) that this is the rule working: a figure the dance's
  own form has is never borrowed (§4.4), but one it does not have is
  borrowed from the lenders in the dance's order, even where an earlier
  lender has a figure like it too ("We identified a borrowing order for
  each dance form and that should be honored"). What contra's import
  grammar leaves unread of those names is that grammar's open work.

*Agent's call:* a square dance's line that stays text because contra
reads it into figures squares have their own of keeps the counts contra's
reading stated (`squareDanceOwnFigures`), so a spreadsheet's `(8) Swing
partner; (8) Promenade` is 16 beats of text, as it was 16 beats of contra
figures; a figure that states no count adds none. The rejected
alternative kept only the line's leading count, which the review found
moved a multi-line cell's phrases and raised a count warning.

*Agent's call:* a square dance's own reading keeps, of contra's grammar,
only what fits a square dance (`figureFitsForm`: contra's stand still, and
a line's split into unread sides, `A || B` as a meanwhile of two unread
lines that are each then read on their own; one no side of which then reads is
one text again, [imports.md](../design/imports.md), "Only the dance's own form's
calls"), and a line whose contra
reading holds anything else is the square dance's unread line, handed to
the lenders (`squareDanceOwnFigures` for the Caller's Companion and
spreadsheet importers; free-text entry and Re-check already filtered so).
Stand still therefore arrives in a square dance through its own reading,
where it did before; it would arrive the same through the contra lender,
since it has no counterpart in squares. The rejected alternative read a
square dance's line with the square name reader alone. It would lose stand
still where no dance form is given (the square compound-figure editor),
read `A || B` as one unread line rather than two sides, and lose a mixed
`stand still || Grand square`. *Agent's call:* a shorthand `;` line in a
square dance is unchanged: contra's grammar still reads its clauses,
filtered to what fits a square dance. The rejected alternative read each
clause through the lenders, a change to shorthand lines the rule does not
ask for. *Agent's call:* the line caches the Caller's Companion importer
shares between dances hold contra's grammar's reading only, never a
dance's borrowed choice or a square dance's filtered reading, so a
contra and a square dance reading the same line each get their own answer
(`Neighbors back to back` is ECD's back to back in a contra dance and text
in a square dance, where `sq_do_si_do`'s listed pair shadows it); tests in
both directions guard this. The rejected alternative keyed the cache by
form as well, which caches the same contra reading twice.

*Checked before and after:* 8,286 lines (every contra, English and square
name and alias, alone and with counts, as `;` and `||` lines, and the
free-text corpus) through free-text entry, Re-check, and the Caller's
Companion, spreadsheet, Caller's Box and ContraDB importers, in dances of
each form (the Dance Organiser import reads through free-text entry). In
contra and English dances the only lines that changed were unread lines
that became a square call: 42 and 32 through Caller's Companion, 50 and 38
through the spreadsheet import, 44 and 30 through free-text entry, 12 and
9 through Re-check, 42 through Caller's Box and 16 through ContraDB. In
square dances: through free-text entry 1,284 unread lines were read (58
whole by contra, 27 whole by English, 1,199 side by side or in part), and
through Re-check 783 (29, 41 and 713); through Caller's Companion 1,143
lines that contra's grammar read became text and 14 more that it read in
part, and 311 unread lines were read (27 whole by English, 284 in part);
through the spreadsheet import 1,023 and 14 became text, 340 unread lines
were read, 74 lines that the import splits at `;` itself lost a contra
part to text, and 13 mixed both changes across their parts; and the
Caller's Box and ContraDB borrowing readers, called for a square dance,
read 910 and 850 lines they gave nothing for before as contra's or
English figures (those importers make every dance a contra dance, so no
import reaches this today). Contra's stand still
reads in a square dance on exactly the lines it did before.

**Per-side borrowing in every import.** *The maintainer asked* (22
December 2026, in the direction that resumed the Caller's Box import
survey, quoted in the pull request that made this change) that every
contra import path read borrowed figures as §4.4 describes, per side of a
`while` or `||` line included, not the Caller's Box import alone. For a
contra dance, the ContraDB import (`ContraDbHtmlAdapter`), the Caller's
Companion import (`mapCallersCompanionDance`) and the spreadsheet import
(`csvRowToDraft`; the text or Markdown file import reads through it) now
pass a line they do not borrow whole to `withBorrowedSides`, as free-text
entry and the Caller's Box import do. Each unread side of a meanwhile is
read as that import reads a line its own reading leaves unread
(`readUnreadLine`): by the dance's lenders in their order, English's
grammar and then a square call's name, the first that reads the whole
side deciding and a shadowed reading giving none. `Men allemande left 1/2
|| Women turn single right` is now contra's allemande beside ECD's turn
single from the Caller's Companion and spreadsheet imports, and a ContraDB
row `neighbors balance while ones turn single right` is a balance beside
ECD's turn single. (ContraDB's own reading splits a row at `while` alone; one
holding `||` is a meanwhile where contra's typed grammar reads it as one.) The
meanwhile keeps the
line's count and its progression mark, and a borrowed side is given no
count from the line, as the side read beside it is given none. Re-check,
which reads each stored side on its own (at the time with no dialect), made the same
figures of the corpus's lines ("Checked before and after", below), and
finds no side left to borrow in them but one whose steps a `;` separates.
The two are not one reader. They can differ on a side that opens or ends
with a count in brackets, on a side whose steps a `;` separates (each
below), and, after an import that reads no dialect (a Caller's Companion
file), on a side in the role words of the caller's.

*Agent's call:* each import reads a side with the lenders' readers it
reads a whole line with, given the side's words, so a side a lender reads
that states no count of its own is the figure the same words give on a
line of that file, and what a lender's reader does with a line's words it
does with a side's: the English reader keeps a bracketed aside as the
figure's note, does not add again an aside that repeats the note so far
(`(now) (now)` is `now`, where `(now) (4) (4)` is `now; 4; 4`), and cuts
a note it joins from several asides at 400 characters
(`kMaxFigureNote`). The Caller's Box
import and free-text entry already read a side so, and a test holds the
four imports to one reading of the sides it lists (an aside, a count
before or after the side's words, a bar range, a square call's name with
a count, a repeated aside, a long note, steps joined with a comma). One
reader is not the import's own. The Caller's Companion import reads a
side's English with the reader the other imports read it with
(`readEcdLineFigures`), not with its own reading of an English line.
Its own reading makes one sequence, with one `4` for its note, of `Women
set (4); turn single right (4)`; the shared reader reads those words as
two figures, which is no side, so that side stays text from every import
but the Caller's Box one, which makes a line or side of several figures one
sequence (the maintainer, 26 December 2026; [imports.md](../design/imports.md),
"A line of steps"). `Twos lead up; turn single` stays text so too, and
Re-check then joins it. Not every side whose steps a `;` separates stays text:
the shared reader reads `Women set; turn single right;` and `1-4 Women
set; turn single right` whole, as one sequence, and each of the four
imports then has that sequence (a test holds them to one reading of
these `;` sides, the spreadsheet's from a cell with a second line). The
steps of a sequence share one note: as a side, `Women set (4), turn
single right (4)` keeps one `4` from these imports, as it does from the
Caller's Box import, where Re-check leaves a stored side of those words
as text. A whole line of those words reads so from each of the four
imports on `main`, and this step does not change the English reader. None
of the four borrows a line, or a side, that only says which way dancers
face ("A facing line in the other imports" and "A facing side of a
meanwhile", below). *The maintainer ruled (23 December 2026)* that the ContraDB
import, whose own reader is ContraDB's, tries contra's typed grammar on words
that reader leaves unread before it asks the lenders, for a row and for a side:
`Ones lead up (past twos)` is contra's up the hall from every import and from
Re-check, where a ContraDB row or side of those words had been ECD's lead. The
rejected alternatives read every import's sides with one shared reader, which
would read a side otherwise than the same words as a whole line of the same
file, or kept Caller's Companion's joined reading of a `;` side, which read a
side otherwise than the other three imports do: `Women set (4); turn single
right (4)` was one sequence with one `4` there and text in the others.
*Agent's call:* a count a borrowed side's own words state is read as the
Caller's Box import already read it on a side: `Women turn single right
(4)` beside the line's `(8)` is the turn single with `4` kept as its
note, and `Grand square (4)` holds that count as its beats, as a side
that opens with a bar range does, the phrase label before the range
going unread as on an English line (`B1: 5-8 Women turn single right` is
a turn single of 8 beats). Re-check keeps the two bracketed sides custom
as stored, for their stray count, as it keeps `(4) Women turn single
right` (`splitForReparse`), so there an import reads a side Re-check
would not; the bar-range side Re-check reads too. The rejected
alternatives kept such a side custom in every path, as Re-check does,
which took from the Caller's Box import and free-text entry readings
they had before this change, or in these three
imports alone, which reads a side otherwise than the Caller's Box import
reads the same side.
*The maintainer then ruled (25 December 2026)* that a number in brackets after
a figure is its count, on a side the side's: typed entry and the Caller's
Companion and spreadsheet imports now give that turn single 4 beats beside the
line's 8, and Re-check gives a stored side of those words the same
([imports.md](../design/imports.md), "Counts after a figure"). The Caller's Box
and ContraDB imports still note it; no Caller's Box line has one. The
maintainer also ruled (23 December 2026) that a side a lender reads as a
sequence has no count unless it states one, rather than the lender's default.
*Agent's call:* a square dance's sides are left as the Caller's Companion
and spreadsheet imports read them before this change: as text, which
Re-check reads as it did. A square dance's first lender is contra's
grammar, and the reader of it those imports have is the one that reads a
line (`parseFigureLinesFanOut`). That reader then read past a bracketed
aside it did not take for a note, one with no lower-case letter among them,
without keeping it: `Men walk forward; form long wave in center (2H)` is
contra's long wave, and the `2H` was gone, as a `(4)` would be. Those
imports read a contra dance's whole line so before this change (`(8)
California twirl (4)` from Caller's Companion kept only the 8), and
free-text entry a square dance's side, which is not changed here; on a
side from these imports it would be new, and words they kept until now
would be lost. The rejected alternatives asked contra's grammar only for
a side that holds no number in brackets, which leaves the other asides
that reader drops, or asked a square dance's other lender alone, which
changes which lender decides a side. That reader now keeps what it reads
past ([imports.md](../design/imports.md), "Annotations the readers read
past"), so a square dance's sides could follow; they are still text.
*Agent's call:* the dance's own reading of a side is left as it was in
these three imports, which is stricter than its reading of a line (a
balance or a swing with words after it, or an either-or, stays custom as a
side). The Caller's Box import, by a later ruling, reads such a side as a
line of its own ([imports.md](../design/imports.md), "A side as a line of
its own"). *The
maintainer ruled (23 December 2026)* that a spreadsheet meanwhile's
sides are read in the caller's dialect with the row's own grammar,
before any lender is asked: `follows allemande left 1½ while leads shift
left (one place)`, as a Leads/Follows caller's export writes dance
15257's line, is contra's allemande beside the text, where a contra row
had kept both sides as text. The line is read again in that dialect, as
a line that is text already was, and a side it leaves unread keeps the
sheet's words. A line that reads in full there is taken whole, so
`balance & box circulate - leads cross while follows loop left` (dance
10082) is one box circulate, not a box circulate beside a text. *Agent's
call:* otherwise the two readings' sides are matched by position, and
only where a side the dialect leaves unread holds the same words in both,
since a line split at different places would lose some. A line that is one
text there stays one, in the sheet's words (`leads allemande left 1 to place
while follows orbit clockwise ½`, dance 9716), as does any line neither side of
which reads, and the
last step of a titled sequence, which this app words with a `while`, is not
read as a side beside the rest (`Spin the top - partner allemande right ½ and
leads allemande left ¾ while follows orbit clockwise ¼`, dance 13264). The
rejected alternative read each side as a line of its own in that dialect, which
reads a side that the row's own side reader keeps custom.
*Agent's call:* what a lender reads a side as is never kept in the line
cache the Caller's Companion import shares between dances, which holds
contra's or English's reading of a line: what is borrowed depends on the
dance's form, as a borrowed line does. Tests guard it in both
directions: a contra dance's borrowed side is not handed to a square
dance, and a square dance's reading of a line does not keep a contra
dance from borrowing its side.

*Agent's call:* the ContraDB JSON adapter (`ContraDbAdapter`), which no
import path uses, is left as it is. It reads ContraDB's structured
figures, not lines of text. What it keeps as text is a ContraDB `custom`
move's own words, a custom its author entered, which the rule does not
read; the same words on an entry that names no move; words the adapter
rebuilds from a figure's move and parameters where such an entry has no
words, where the adapter has no mapping for the move or for a
parameter's value, or where an allemande with an orbit does not come
apart; or a placeholder for an entry that is no figure.

*Checked before and after* on the 12,737 distinct figure lines (106,324
uses) of the full-permission Caller's Box corpus (the survey's copy, which
the repository does not hold), each read as a one-line contra dance by
each path, against `main` at 8dc2ec34a: the Caller's Companion import
reads a borrowed side on 69 lines (130 uses) and the spreadsheet import on
84 (215), the same whether the sheet is read with no dialect, with
Larks/Robins (what the app passes unless the caller chose another), with
Leads/Follows or with the canonical words; in a cell with a second line
the spreadsheet import reads one on 69 lines (130 uses). The ContraDB
reading, given that Caller's Box wording, reads one on the 4 lines (5
uses) it splits at `while`. No line's reading changed otherwise, none
gained an unread part, and the Caller's Box import and free-text entry
read every line as before. The lines Re-check then changes fell from 186
uses to 56 for Caller's Companion and from 264 to 49 for the spreadsheet
import; what is left is Re-check reading contra's own figures (mostly a
balance or a swing with words after it), and none of it gains a borrowed
figure but the one side whose steps a `;` separates (`Twos lead up;
cloverleaf turn single (ML,WR)`), from Caller's Companion and from a
spreadsheet cell with a second line. That corpus has no `||` side that
states its own count, and no
ContraDB corpus is held, so those are covered by their tests alone. It is
in the Caller's Box's men/women words, which a sheet reads alike in every
dialect. Its 3,057 lines that name a role, reworded to Leads/Follows and
read in a Leads/Follows sheet, gain a borrowed side on 60 lines (149
uses), each the reading the import and then Re-check gave before. On 17
of those (26 uses) a lender had a side contra's grammar reads in
canonical words (`Leads trade by right || Follows trade by right` was
ECD's change places twice, and contra's pass by twice in canonical
words), and about 400 other lines kept a side as text that reads in
canonical words, as they did before this change (between 362 and 424
lines, by how a line's sides are matched between its two readings). Both
are now read in the caller's dialect first (above), so that example is
contra's pass by twice.

**The Caller's Box's glossed sweep a quarter.** *The maintainer asked* (22
December 2026, in the direction that resumed the Caller's Box import
survey, quoted in the pull request that made this change) that a known
gap be closed: the Caller's Box's "sweep a quarter" borrowing the square
call `sq_sweep_a_quarter`. That direction relays a survey note of 13
December 2026 to the same effect, which is recorded outside this
repository. The Caller's Box writes the figure as a heading and a
gloss, `Sweep a quarter: With partner, shift clockwise 1/4 around group of
four`, which is more than the call's name, so the name-only reader left it
unread. `readSquareCallName` now reads that line as the call, the gloss
kept as the figure's note and the line's count as the call's. Every path
reads a square call's name through it, so a contra dance's line is the
borrowed call from every import, from free-text entry and from Re-check,
also as one side of a meanwhile, and a square dance's line is its own
call. The same gloss in brackets after the name (`sweep a quarter (With
partner, shift clockwise 1/4 around group of four)`) is read too: that is
how the text export writes the call's note when the call is one side of a
line, so the export's words read back as the call. The name is read as
any call's name is, so a dialect's name for the call takes the gloss too
when it ends in a letter or a digit (a name that ends in punctuation is
the call on its own and takes no gloss), and runs of spaces read as one,
as an import stores an unread line.
This widens by one line the stopgap the maintainer decided above, where
a line that is just a square call's name reads as that call.
*Agent's calls:* only the four glosses the Caller's Box writes are read
(`With partner` or `With neighbor`, `shift clockwise` or `shift
counterclockwise`, then `1/4 around group of four`), word for word; any
other words after the colon leave the line unread, as do a full stop or
anything else after the gloss, punctuation between the name and the
gloss's colon or bracket, and a prefix before the heading (`[Top two
couples] Sweep a quarter: …`, one corpus line). The
gloss is kept as the note, not dropped and not read into parameters. The
call has no parameter for who sweeps with whom or which way: its meaning
is a quarter more the way the couples were already turning, and on all 33
of the corpus's lines the sweep follows a star promenade and the gloss
names that star's direction, so the gloss says what the call means, and
the note keeps its words. The rejected alternatives read the gloss in the
Caller's Box import alone, against the maintainer's ruling that the
square-name reading is shared by every source (#2903), or dropped a gloss
that says nothing new, which loses words an import had. The bracketed
form is read for this gloss alone. The rejected alternatives left it
unread, which turns a borrowed side back into text on a round trip
through the export, or read a bracketed aside after any call's name as
its note, which changes the shared name reading for every call and
belongs with a square grammar (ADR-007 §9, phase 3).
*Measured* on the full-permission Caller's Box corpus (the survey's
copy, 11,499 dances), read by the Caller's Box import: 32 of its 33
glossed sweep-a-quarter lines, each in a dance of its own, now read as
the call, each note the gloss word for word and each count kept; the
33rd, with dancers before the heading, stays text; no other line reads
differently. Counted as the survey counts (its exclusions leave 11,208
dances), custom lines fall from 7,946 to 7,914.

**The Caller's Box's broken circle.** *The maintainer ruled* (23 December
2026, in the import survey's decision sheet) that the Caller's Box's broken
circle a quarter round is the square call `sq_sweep_a_quarter`, its direction
and gloss kept as the note until the call has a direction and an amount:
`Broken circle left 1/4 (women draw neighbor clockwise 1/4)` (dance 2052) is
the call with the note `Broken circle left; role2s draw neighbor clockwise
1/4`. `readSquareCallName` reads it, so every path does. The rest of the
ruling is that the other broken circles wait for those parameters: a half or
three quarters round, and those of lines of three. The bracketed aside one line
has after the gloss (`[with N2]`, dance 15453) is in the note too. *Measured* on
the corpus above: 12 lines, each in a dance of its own, now read as the call,
and no other line reads differently.

**A Caller's Box line with a `while`.** *The maintainer ruled* (23 December
2026, in the import survey's decision sheet) that the Caller's Box import splits
an `A while B` line only when both sides then read, by contra or by a lender,
and otherwise keeps it as one line of text: most of these lines describe one
motion (`"Tag the line": as couples, trade while facing down; individually, turn
alone`, dance 10175, which straight after a hall walk is that walk's ending). `Neighbor do-si-do while ones arch` (dance 19804) is a do
si do beside ECD's arch, and `Women fall back while men turn alone; face P1`
(dance 1340) is ECD's fall back beside a turn alone. Re-check of a Caller's Box
dance reads a stored line the same way (`readTcbWhileLine`).
*Agent's calls:* a clause after the two that only says which way the dancers face
or what they form is the pair's note, as it is after a figure, with the rejected
alternative of leaving those lines as text; and a roll away danced in long lines
is the `while` modifier it is with no such clause (dance 2504). A line with any
other clause after it stays text. *Measured* on the corpus above: 12 lines in 11
dances now read, each as one figure of two sides, and no other line reads
differently.

**A facing side of a meanwhile.** *The maintainer ruled* (25 December
2026, in the import survey's decision sheet, quoted in the pull request
that made this change) that a side of a contra dance's line that only
says which way its dancers face goes back to text: `Ones fall back ||
[Twos and threes] face neighbor` is ECD's fall back beside a side of
text. A contra dance has no `face` figure, so none is made of a side by
any import, by typing the line, or by Re-check on a stored side. Nor is a
line borrowed whole when a side of the borrowed meanwhile would be a
facing: English reads all of `ones fall back while [Twos and threes] face
neighbor`, which is how the text export writes that line, and its sides
are read one by one instead. The ruling undoes #3254, which had the
Caller's Box import read a facing side as ECD's `face`, and also the same
reading on the other surfaces and, for a facing after a bracketed word,
in that import before #3254. A `face` figure already stored on a side
stays as it is.
*The maintainer also ruled* (23 December 2026, on the same sheet) that a
Caller's Box line whose every side is a facing (`(0) Men face down ||
Women face up`) is the note of the figure before it, as the same words
joined by a comma are, and text when it is the first figure. *Agent's
calls:* that text is the whole line in one figure, not a meanwhile of two
texts, since nothing is danced on either side; and typed entry keeps
such a line, with a `||` or a `while`, as one text too, as the other imports do
until "A facing line in the other imports", below. An English dance's side is its own `face`, as before, and so
is `Face down` typed as a line of its own in a contra dance.
*Measured* on the full-permission Caller's Box corpus (the survey's
copy, 11,499 dances), read by the Caller's Box import: five dances change
(4492, 16206, 18327, 18328 and 18360). Three keep their meanwhile with
the facing side as text, and two, each with the line first in its dance,
have it as one line of text. No corpus dance has such a line after a
figure. Counted as the survey counts (its exclusions leave 11,208
dances), custom lines rise from 7,883 to 7,888. Those dances' three
lines, as The Caller's Box writes them and as the text export writes
them (five wordings), are the only two-part lines that typed entry and
the spreadsheet and Caller's Companion imports read differently. That
was checked on the corpus's 1,281 distinct lines with a `||` or a
`while` and on the 1,246 the text export writes for its dances, imported
before this change or with it. The ContraDB import, which does not split
at `||`, differs only on the exported ones with a `while`.

**Steps under a title in the Caller's Box import.** *The maintainer
asked* (22 December 2026, in the direction that resumed the Caller's Box
import survey, quoted in the pull request that made this change) that
each import be checked for what it does with a line that reads as
another form's figure, whole and per side, and the gaps closed. The
Caller's Box writes some figures as a title and its counted steps
(`(8) Hey 1/2 with phantoms:` over `(4) Partner pass right` and
`(4) Turn single left`). The import read a step with contra's grammar
alone. So one step only a lender reads kept the whole block a single
custom figure, its steps in the note, and an unread side of a step that
is a meanwhile stayed text, which Re-check then read. A step that is
text now goes whole to the dance's lenders, as a line of its own does,
and a block whose steps all read that way is one sequence under its
title. In a block read as its steps, by contra alone or with the
lenders, each unread side of a step that is a meanwhile goes to the
lenders as a `||` line's side does. The lenders read no step under a
title contra reads with no qualifier, nor in a block kept as one custom
figure: there the steps are the figure's note.
*The maintainer ruled* (23 December 2026, in the import survey's decision
sheet) that the lenders read the steps before a title marked with a
qualifier is taken for that figure: "The modified chains are likely better
entered as their parts rather than losing information by calling them
chains". So `Modified ladies chain:` over `Partner pull by right` and
`Turn single left` is those steps under its name, no longer the chain
marked modified with the steps in its note. The same goes for a title read
as a lender's figure *(agent's call, for the same reason)*: dance 8220's
`Women chevron:` is its trade and fall back, no longer ECD's chevron. Where a step does not read, the title keeps its
own reading (`P1 partner right shoulder siding:` is ECD's siding).
*Measured* on the corpus above: 19 chains in 13 dances and dance 8220's
two chevrons change, and no other line reads differently. As first
merged (#3257), those titles kept their own reading. A step that only says which way its dancers face is not borrowed whole,
as a line of its own is not, and a block with a step no lender takes
stays one custom figure with its steps in the note.
*Agent's call:* a lender's reading of a step is taken only when its
figures count what the step counts. A block's steps sum to its title's
count in the source, and an English reading can carry another: `(0)
Twos arch, ones lead up to place` reads with English's own count. Such
a block stays one custom figure. The rejected alternative took the
reading with its count, which changes the phrase's total. No block in
the corpus has such a step.
*Agent's call:* where a block becomes one sequence under its title, a
side is taken only where it reads as one figure. A side that reads as a
sequence (`Women set and turn single`) would sit below a meanwhile
below that sequence, deeper than the model holds, so it stays text, as
Re-check leaves it there; a block that stays flat takes it, as a line
of its own does. The rejected alternative took it everywhere, which
made a titled sequence the import already gave flat. No block in the
corpus has such a side.
*Measured* on the full-permission Caller's Box corpus (the survey's
copy, 11,499 dances), read by the Caller's Box import: 57 dances
change. In 52 of them, 59 blocks that were one custom figure are now
their steps, 53 as a sequence under the title and six flat; 50 of the
59 are `Hey with phantoms` or `Hey 1/2 with phantoms`, a pass or a
pull by and then a turn single, once or twice. In one of the 52
(16661) the line after the block, `(0) Form wave of two`, which was
text, is now the last step's note, as it is after any figure that
reads. In the other five (5239, 18211, 18688, 18689 and 18807), six
sides of steps that were text are a lender's figure, as Re-check
already read them. No other dance reads differently. The survey's exclusions (11,208 dances are left) take out
the phantom dances; counted that way, custom lines fall from 7,893 to
7,883: four blocks and the six sides.
*The maintainer then ruled* (25 December 2026, in the import survey's decision
sheet, quoted in the pull request that made this change) that such a block is
taken only when it comes out as one titled sequence, and is otherwise the one
text figure it was before. A block whose steps the lenders helped read had
been emitted as loose steps when it could not be a sequence, or when a line
beside it folded into one of its steps. *Measured* on the same corpus: four
dances change, one for each of those six blocks that was still flat. Three (15823,
18399 and 19787) have `Modified corner trade 4 (Colonnade)` as one text figure
again, since its steps are sequences themselves; 16661 has `Hey with phantoms`
as one titled sequence, with the line after it, `(0) Form wave of two`, as
text. The other two of the six, 17276 and 17277's `Modified petit fours`,
were already one titled sequence each, since the English reader folds a facing
after a `;` (below). Custom lines rise from 7,888 to 7,891, counted with the
survey's exclusions.
*Agent's calls:* the sequence is made before the cross-line merge, so 16661's
hey keeps its title and the wave line after it stays a line of its own, as such
a line does after any sequence; the rejected alternatives kept the whole hey as
text, or let that line fold into its last step, which leaves the steps loose.
Made there, the sequence is not checked against the length of its phrase, as
one contra reads is; no block of the corpus is longer than its phrase.

**A facing after a `;` in the English reader.** English's reader made a
`face` figure of its own of the last clause of `Fall back; face down`, so a
dance that borrowed the line got two figures for one. The maintainer ruled
(25 December 2026) that such a step becomes the end facing of the step before
it when that figure can hold one and states none, and its note otherwise.
*Measured* on the same corpus: seven dances change (11609, 13888, 17235,
17276, 17277, 17316 and 17353). In 17276 and 17277 the block `Modified petit
fours` had five figures for its four steps, so it came in flat; it is one
sequence under its title again. No line becomes text or stops being text.
The reader's rule, and what stays a step, is in
[imports.md](../design/imports.md) (*End facing*).

**A facing line in the other imports.** *The maintainer ruled* (25 December
2026, in the import survey's decision sheet, quoted in the pull request that
made this change) that in a contra dance the ContraDB, Caller's Companion and
spreadsheet imports fold a line that only says which way the dancers face into
the figure above it, as the Caller's Box import does; that one with nothing
above it stays text; and that Re-check does not turn a stored one into a face.
These three imports had borrowed `Face partner` as ECD's `face`, a figure of
its own that a contra dance does not have. The fold is the Caller's Box
import's own (`addContraLine`): a line with no count is the `endFacing` or the
note of the figure above, one with a count is the `face` ender of a hall walk,
and one with a count after any other figure stays text. Typed as a line of its
own, `Face partner` is still ECD's `face`, since a figure was asked for there.
*The maintainer then ruled* (27 December 2026: "Align on a single import
behavior") that the Dance Organiser import and the lines of a pasted card, read
as typed ones, do as the other imports. *Agent's call:* one pasted with no line
above it is text too, though the dance may have figures already, since pasting
adds rows and changes none. A text or Markdown file, and the
text of a photo, are read by the spreadsheet import's reader, so their facing
lines fold as a spreadsheet's do. A line whose every side is a facing (`(0) Men
face down || Women face up`) folds in the three imports as in the Caller's Box
import; one with a `while` stays text.
*Agent's call:* the figure above may be the last of the phrase before, where
the Caller's Box import folds only within a phrase. One corpus line with no
count starts a phrase after a figure (dance 16919), and the rejected
alternative had each import track where its phrases start for that one line.
*Measured* on the same corpus, each dance's lines read as a Caller's Companion
dance, as a spreadsheet row (a column for each phrase, and one cell of the
app's own text export) and as the rows of a ContraDB page, in The Caller's
Box's words, since the survey has no ContraDB pages. ECD's `face` figures fall
from 79 to 4, from 141 to 4, from 21 to 0 and from 80 to 4. Of the lines that
only say which way dancers face, 110, 155, 1 and 14 join the figure above, and
the others are text. The `face` figures left are dance 18837's four
`Face neighbor; clap (own knees; …)`, where a clap follows the face; the
Caller's Box import makes each line one sequence of the two (the maintainer,
26 December 2026; [imports.md](../design/imports.md), "A line of steps").

**Re-check of a Caller's Box dance.** *The maintainer ruled* (23 December 2026,
in the import survey's decision sheet, quoted in the pull request that made this
change) that Re-check reads a Caller's Box dance's stored line with that
import's own reader, so that it finds nothing after a fresh import and picks up
only what a later version's import learns. A side of a meanwhile is borrowed as
that import borrows one, where it reads as one figure or as one sequence of
steps (17913's `Twos lead up; cloverleaf turn single (ML,WR)`). What it reads, its
limits and its measure are in [imports.md](../design/imports.md), "Re-check of a
Caller's Box dance".

### What landed where

Every step above, with its pull request and squash commit on `main`
([#2903](https://github.com/ibanner56/callerscompendium/issues/2903)
tracked those of 12 to 14 December 2026):

| Step | What | Pull request | Commit | Merged |
| --- | --- | --- | --- | --- |
| 1 | Twin and listed-pair tables shared in core | #2905 | `5fe2b1e1d` | 12 Dec 2026 |
| 2 | Showing and editing borrowed figures with their home form | #2910 | `5910228c7` | 13 Dec 2026 |
| — | The on-launch "Convert ECD dances?" prompt retired | #2926 | `7d83b41d2` | 13 Dec 2026 |
| 3 | The picker offers borrowed figures; the warning counts only what has a counterpart | #2942 | `52fd3b45b` | 13 Dec 2026 |
| 4 | Reading borrowed figures from text and imports | #2953 | `8d3abff3d` | 13 Dec 2026 |
| 5 | The silent upgrade to a twin that maps a figure fully | #2993 | `ffda2a86c` | 13 Dec 2026 |
| 5, the meter | Borrowed contra figures keep their bars in an English dance's meter | #3004 | `fc5bfedc5` | 13 Dec 2026 |
| 5, a change of Type | A change of Type from contra to English converts twinned figures' counts once | #3010 | `607513205` | 14 Dec 2026 |
| — | "Convert English dances" retired | #3018 | `a550544ca` | 14 Dec 2026 |
| 2b | A borrowed figure is named in its home form's active dialect (§4.7) | #3025 | `4b49f181e` | 14 Dec 2026 |
| Squares 1 | Ordered lenders, the first reader decides | #3028 | `89c44cf41` | 14 Dec 2026 |
| Squares 2 | Counterparts for square calls; an alias follows its target | #3030 | `7d1e6715f` | 14 Dec 2026 |
| Squares 3 | A square call's name reads as that call, from every source | #3033 | `b62528af0` | 14 Dec 2026 |
| Squares 4 | Squares become a borrowing form (the flip) | #3035 | `c04f03b7b` | 14 Dec 2026 |
| Sides, every import | Per-side borrowing in the ContraDB, Caller's Companion and spreadsheet imports | #3249 | `fa3f34573` | 23 Dec 2026 |
| Sweep a quarter, glossed | The Caller's Box's glossed sweep a quarter reads as the square call | #3252 | `ac5437292` | 23 Dec 2026 |
| Facing sides | The Caller's Box import borrows a facing side of a meanwhile (undone since: "A facing side of a meanwhile") | #3254 | `88f26f240` | 23 Dec 2026 |
| Steps under a title | The Caller's Box import sends a titled block's text steps, and the unread sides of its steps, to the lenders | #3257 | `1908eda86` | 23 Dec 2026 |
| A facing after a `;` | The English reader makes a clause that is only a facing part of the figure before it | #3320 | `508ce4df5` | 25 Dec 2026 |
| A facing side | A side that is only a facing stays text in a contra dance, and a line whose every side is one is one line | #3324 | `c36d3937b` | 25 Dec 2026 |
| A facing line in the other imports | The ContraDB, Caller's Companion and spreadsheet imports fold a contra dance's facing line into the figure above it, and Re-check leaves a stored one as text | #3325 | `89676bfd9` | 26 Dec 2026 |
| A titled block | A titled block of the Caller's Box that only a lender reads whole is taken as one titled sequence, or stays one line of text with its steps in the note | #3326 | `03cdce9e7` | 26 Dec 2026 |
| Words in brackets | Typed entry, Re-check and the Caller's Companion and spreadsheet imports keep a bracketed aside they read past as a note, on its side in a meanwhile | #3327 | `74626e79f` | 26 Dec 2026 |
| Counts | A bracketed count after a figure, or after a side of a meanwhile, is that figure's, a borrowed side has none it does not state, and the text export writes a side's own | #3328 | `0899acf70` | 26 Dec 2026 |
| Re-check of a Caller's Box dance | Re-check reads the dance's stored text as its import does, so it finds nothing right after an import | #3329 | `481c25648` | 26 Dec 2026 |
| ContraDB's free-text moves | A `custom` move's words are read by contra's typed grammar before a lender's | #3330 | `7ec76106d` | 26 Dec 2026 |
| A spreadsheet's sides | A contra spreadsheet row's sides are read by contra in the caller's dialect before a lender | #3342 | `d3d994e94` | 26 Dec 2026 |
| Re-check in the caller's dialect | Re-check reads a stored line or side again in the role words of the dialect chosen for the dance's form, when the stored words don't read | #3344 | `05f033d7e` | 26 Dec 2026 |
| A turn's bare number | The English reader takes a bare `1` or `2` after a turn as times round, so a contra dance borrows `Partner arm right 1` | #3346 | `c4b54c649` | 26 Dec 2026 |
| The broken circle | The Caller's Box's `Broken circle left 1/4 (…)` reads as the square call sweep a quarter | #3347 | `c1edd61b7` | 26 Dec 2026 |
| A side as its own line | A Caller's Box `||` side left as text reads as the same words on a line of their own, where that gives one figure | #3348 | `6dcc3785a` | 26 Dec 2026 |
| A `while` line | A Caller's Box `A while B` line reads as the two at once where both sides read | #3349 | `89e061ae1` | 26 Dec 2026 |
| A modified chain | A Caller's Box title contra reads only with a qualifier, or that only a lender reads, is taken after the lenders have read its steps | #3351 | `3febe64ca` | 26 Dec 2026 |
| Hey corner codes and remarks | A Caller's Box hey takes `1C` and `2C` as the first and second corners, and a closing remark as its note | #3353 | `4c1787221` | 26 Dec 2026 |
| Wave balances, swings, arches with extra words | A Caller's Box balance in a wave fills the wave figure's own fields and notes the rest; a swing's manner or closing remark, and the divers of any two groups' arch and dive, are the note | #3354 | `792cb3427` | 26 Dec 2026 |
| Lines of four and backward walks | A Caller's Box hall walk whose own line ends with the bend, or with how or how far it goes, is one hall figure; `(backwards)` is its facing | #3355 | `b626af569` | 26 Dec 2026 |
| A line of steps as one sequence | A Caller's Box line or side whose every step reads as one figure is one sequence holding the line's beats; a body turn (`turn right`) is no hand turn | #3358 | `5c9667208` | 27 Dec 2026 |
| Who a circulate's balance holds hands with | A Caller's Box circulate keeps, as its note, the hands its folded balance line gives | #3361 | `f3d4be1b9` | 27 Dec 2026 |
| English leads to the top or bottom of the set | An English lead up or down whose line names the end of the set reads with that destination, also from a contra line | #3362 | `e4b1a38ab` | 27 Dec 2026 |
| The words beside a balance's hand | A Caller's Box balance that names a hand keeps the line's other brackets as its note | #3366 | `8822ca573` | 27 Dec 2026 |
| A wave of four and its balance in the next phrase | A Caller's Box wave of four with no beats that ends a phrase, and its balance opening the next, are one figure in the phrase of the balance | #3367 | `ba232958a` | 27 Dec 2026 |
| `while` lines neither side of which reads | Typed, pasted, or imported from anything but The Caller's Box, such a line is one text, as in The Caller's Box import; one that also has a `||` is split there, except from ContraDB, which writes none | #3371 | `56f8c7566` | 27 Dec 2026 |
| Facing lines, one way in every import | In a contra dance, a line that only says which way the dancers face joins the figure above it when pasted or imported from Dance Organiser too, and in a caller's own role words | #3373 | `4c6c003df` | 27 Dec 2026 |
| `Tag the line` after a walk down the hall | In The Caller's Box import, a whole `Tag the line` straight after a hall walk is that walk's sliding doors ending | #3376 | `ecf29285a` | 27 Dec 2026 |
| `\|\|` lines neither side of which reads | In every import and typed entry, such a line is one text, as a `while` line is; a step under a title in a Caller's Box dance keeps its two sides | #3377 | `b3da0b7de` | 27 Dec 2026 |
| Groups named on a star or a circle | In The Caller's Box import, a `[…]` group with parentheses inside it, on a star or a circle, is that figure's note | #3378 | `8feaaf6cf` | 27 Dec 2026 |
| The order dancers stand in on a hall walk | The order in brackets on a walk up or down the hall is the start of its note, in role words, in every import and typed entry | #3379 | `2f1cf99ac` | 28 Dec 2026 |

Follow-ups found during the work #2903 tracked were put to the maintainer
there. The maintainer ruled (14 December 2026) that none of them is tracked
separately, except one fixed as that work's last change (#3037): square's
pass by, which no counterpart tied to English's pass through, was offered
in an English dance; a fifth listed pair now ties them (§9, "counterparts
for square calls").
