# ADR-010: Figures borrowed across dance forms

- **Status**: Proposed (11 December 2026). If accepted, it revises two
  rulings of the maintainer for contra and English dances: ADR-006 §12.2
  S1, that the figure editor offers only the dance's own form's figures
  (stated for squares in ADR-007 §3 and §5.1), and the ruling of
  24 November 2026 recorded in ADR-007 §12.3, that text is not read into
  figures of another form's taxonomy.
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: Maintainers

## How to read this record

Each part says who made it:

- **The maintainer asked** marks a requirement or example the maintainer
  gave on 11 December 2026, in the request that commissioned this record.
- **Author's proposal** marks a choice the author of this record made, with
  the alternative it rejected. The maintainer reviews these in the pull
  request. A proposal that needs a ruling revised says which open question
  decides it.
- **Open question** marks a choice left to the maintainer; §7 lists them,
  each with the author's recommendation.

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
- **A dance is edited with its own form's taxonomy laid over contra's**
  (`TaxonomyRegistry.forForm`; the dance editor's `taxonomy`). A contra
  dance is edited with contra's alone, which does not know an `ecd_` ID.
  That taxonomy supplies the picker's choices, a new row's parameters and
  defaults, and the check of required parameters that holds back a save.
- **The picker offers only the dance's own figures** (ADR-006 §12.2 S1;
  `_offeredInForm` in `move_autocomplete.dart`). A figure of another form
  that a dance already holds is kept and shown, but not offered again. The
  picker matches what is typed anywhere in a figure's name, dialect name,
  ID or search keywords.
- **Typed text is not read into another form's figures.** The maintainer
  ruled on 24 November 2026: "we should not parse out figures from the
  wrong taxonomy - we need to match the selected dance type" (ADR-007
  §12.3; `figureFitsForm` in `form_figures.dart`). Free-text entry and the
  re-read of unrecognized lines apply it. The importers are not bound by
  it: imports still read a square's lines as contra figures (ADR-007 §12.3,
  [imports.md](../design/imports.md)).
- **The editor warns about another form's figures** (`other_form_figures`
  in `dance_editor_controller.dart`): "This dance is Contra, but 2 figures
  are from English (ECD). They are kept as they are, but the figure picker
  offers only Contra figures." It treats them as leftovers of a change of
  form or an import.
- **Some figures are defined in more than one taxonomy.** `box_the_gnat`,
  `mad_robin`, `petronella`, `poussette`, `star` and `circle` are both
  contra and ECD moves, but they are not all the same figure: the
  conversion below leaves a contra hey, poussette, Mad Robin or petronella
  as it is, because each means something else in English dancing.
  `tools/ci/report_figure_namesakes.py` lists same-named figures as an
  advisory ("Namesakes across dance forms" in
  [figure-taxonomy.md](../design/figure-taxonomy.md#namesakes-across-dance-forms)).
  Contra has no set, turn single or siding.
- **Figures with different names can also be the same figure.** The
  conversion's twin table (`_twins` in `ecd_migration.dart`) pairs contra's
  allemande with ECD's hand turn, its do si do and see saw with back to
  back, and its right left through with right and left through.
- **Two mechanisms move figures from one definition to another.**
  "Switch to the app's figure" moves the uses of a user's own figure onto a
  shipped one that took its name, with a mapping of parameters and values
  the user chooses (`UserFigureSwitch`, #1023). "Convert English dances"
  turns an English dance's contra moves into ECD ones, by the twin table
  (`ecdTwinOfContraMove`) and by re-reading the rest with the ECD grammar;
  the caller runs it for one dance or for all (ADR-006 §12.1 F5).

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
- **Counterpart**: a figure of the dance's own form that stands for another
  form's figure. It is either a **namesake**, whose display name or ID stem
  (the ID after the form's prefix) is the same once both are compared as
  glossary names are (`normalizeGlossaryName`: trimmed, lower case, single
  spaces), or a **declared twin** (§4.6), whatever its name.
- **Shadowed**: a figure of another form is shadowed in a dance when the
  dance's own form has a counterpart for it.

## 3. Decision

*Author's proposal, contingent on open question 1.* A contra dance may hold
English figures, and an English dance contra figures. A borrowed figure is
stored under its home ID and edited and checked with its home form's
taxonomy, as it would be in a dance of its own form. The app offers and
reads another form's figure only where the dance's own form has no
counterpart for it, and adds no control for it. When a later taxonomy
version copies a figure into another form, it declares the copy as a twin;
the borrowed figure is then shadowed for new entry and imports, and
existing uses switch to the copy when the caller chooses.

## 4. The parts of the decision

### 4.1 Storage: no change

*Author's proposal.* A borrowed figure keeps its home ID (`ecd_siding` in a
contra dance) and its home form's parameter values. Nothing is added to a
stored figure or a dance: the prefix already names the home form. There is
no new field to classify in the privacy registry and no change to the
stored or synced format.

The prefix does not say whether a figure was borrowed on purpose or left
over from a change of form or an import. This record does not record that,
and treats the two alike when the figure is not shadowed: a contra hey in
an English dance is a contra hey either way, and it reads correctly. A
shadowed figure is the case where the difference matters, and §4.5 keeps a
notice for it.

*Rejected:* a per-figure "borrowed on purpose" field. It is a new persisted
field, it would have to be set by every importer, and the only behaviour it
would change is a notice on figures that are not shadowed.

**Builds already released** sync the same data but behave as today: they
show the `other_form_figures` warning on a borrowed figure, edit it with the
dance's form's taxonomy, and their "Convert English dances" converts a
borrowed contra figure in an English dance that has a twin or whose words
the ECD grammar reads. A build older than the ECD taxonomy shows an `ecd_`
figure as an unknown move.

### 4.2 Which taxonomy does what

*Author's proposal.*

| Use | Taxonomy |
| --- | --- |
| The picker's own-form choices, reading typed text first | the dance's form's (`forForm`), as today |
| The picker's and reader's other-form choices | each other form's own taxonomy, under §4.3 and §4.4 |
| A row's parameters, defaults and required parameters, and the check of a stored figure | the figure's home form's (resolved through `anyForm`) |
| Checks of the dance as a whole (beats, phrases, a square's sequence span) | the dance's form's, as today |

### 4.3 The figure picker

*Author's proposal, contingent on open question 1.*

- With nothing typed, the picker lists the dance's own figures, as today.
- As the user types, the dance's own figures that match are listed first,
  as today.
- Another form's figure is listed after them only when it is not shadowed
  and either its name is exactly what is typed, or nothing of the dance's
  own form (shipped or the user's own) matches what is typed. So typing
  "turn" in a contra dance lists contra's figures and no English ones, and
  typing "siding" or "turn single" lists ECD's.
- Each other-form figure is always labelled with its form ("siding ·
  English (ECD)"). This is a new rule for the dance editor's picker:
  `moveLabelWithForm`, which search, the By phrase panel and the perform
  swap sheet share, labels a figure only when it is named like one of the
  taxonomy's own, and stays as it is.
- No switch, setting or field is added.

*Rejected:* listing every other-form figure that matches as a substring.
Typing "turn" in a contra dance would list four English turns after
contra's, which is the clutter R2 rules out. *Also rejected:* offering
another form's figures only behind a "More figures" entry, or a per-dance
"this dance also uses English figures" switch. Each is a control the user
must find and understand before borrowing a figure.

### 4.4 Reading text: own form first, then the other

*Author's proposal, contingent on open question 1.* This reverses the
ruling of 24 November 2026 for figures that are not shadowed, between
contra and English dances.

- A line is read with the dance's own form's grammar first, as today. When
  that reads it, nothing changes.
- When it does not, the other form's grammar is tried. A reading is
  accepted only when the whole line reads as figures of that form, none of
  them shadowed. Otherwise the line stays an unrecognized figure, as today.
- Free-text entry, the re-read of unrecognized lines and the importers
  follow the same rule, so a line reads the same way wherever it is
  entered. For the importers this is new: they are not bound by the ruling
  today.

Shadowing by counterpart, not only by name, is what stops "neighbours do si
do" in an English dance being read as contra's do si do: contra's do si do
has a declared twin in ECD's back to back, so it is shadowed.

### 4.5 The warning

*Author's proposal.* For contra and English dances, the
`other_form_figures` warning is replaced:

- A borrowed figure that is not shadowed carries its form's label on its
  row and nothing more.
- A borrowed figure with a declared twin in the dance's own form keeps a
  notice that names the twin and offers to switch to it (§4.6). For a
  contra figure in an English dance, that is "Convert English dances" for
  the one dance.
- A borrowed figure shadowed by a namesake with no declared twin (a contra
  Mad Robin in an English dance) keeps today's warning, and no switch is
  offered: the two are not known to be the same figure.

Square dances keep today's warning unchanged (§4.7).

### 4.6 Declared twins: copying a figure into a taxonomy

*Author's proposal*, for R3 and R4. When a taxonomy version adds a figure
that copies another form's (contra gains a set modelled on `ecd_set`):

1. **The new figure declares its twin**: the ID it copies, and for each of
   that figure's parameters and values, the parameter and value it becomes.
   This generalizes `_twins` in `ecd_migration.dart` from contra-to-ECD to
   every pair of forms. The existing twin table counts as declarations
   already made. The declaration is shipped taxonomy data, so the mapping is
   the taxonomy author's, not the user's.
2. **From that version on, the copied figure is shadowed** in dances of the
   copying form: the picker and the reader find the new figure (§4.3,
   §4.4). Nothing stored changes.
3. **A structured search treats twins as one figure**, so a "Has figure"
   search for contra's set also finds the dances that still hold `ecd_set`.
   A program's matrix keeps one column per stored ID until the uses are
   switched, as it does for `circle` and `ecd_circle` today.
4. **Existing uses switch when the caller chooses**, for one dance or for
   all, as "Convert English dances" and "Switch to the app's figure" work
   today. A use with a value the mapping cannot carry stays as it is, as
   in F5. Whether exact mappings switch without asking is open question 2.
5. **"Convert English dances" leaves alone a borrowed contra figure that is
   not shadowed.** It converts twins, as today; it no longer re-reads the
   words of a contra figure that has no twin, since that figure is now a
   figure the dance may hold.

This is the path a user's own figure takes when the taxonomy adds one with
its name: a shipped figure takes over, and uses move to it with a mapping.
Here the mapping ships with the taxonomy.

### 4.7 Scope of the first implementation

*Author's proposal:* contra figures in English dances, and English figures
in contra dances. Squares follow once their imports read square lines with
the square grammar; today a square imported from text reads as contra
figures (ADR-007 §12.3), and quiet labels on those figures would hide that
gap. See open question 4.

## 5. Rationale

| Option | R1 seamless | R2 no clutter | R3 later copy | R4 future versions | Lost |
| --- | --- | --- | --- | --- | --- |
| Keep borrowed lines as unrecognized figures (today) | no | yes | yes | yes | structure, search, the matrix and checks for every borrowed figure |
| Copy each figure into every form that borrows it, before anyone can use it | yes, once shipped | yes | not needed | yes | every borrowing waits on a taxonomy release; taxonomies fill with copies few dances use |
| A per-dance "also uses figures of" switch | no | no | yes | yes | a control most users will not understand |
| Borrow by making a figure of your own from another form's | partly | yes | yes, by Switch | yes | every user rebuilds the same figures; a bulk import would create thousands |
| **Borrowed figures, shadowed by counterparts, with declared twins (this record)** | yes | yes | yes | yes | see §6 |

The chosen option needs no new stored data and adds no control to the
editor. It reuses what the app already has: prefixed IDs, a form label on a
suggestion, and a mapping that moves uses from one figure to another.

## 6. Consequences

- **Easier:** importing Caller's Box dances that mix contra and English
  figures with their figures read; entering a siding in a contra dance
  before contra has one; copying a figure into a taxonomy without stranding
  the dances that borrowed it.
- **A dance can read in two vocabularies.** A borrowed English figure names
  its dancers with English selectors and a list, a contra figure with one
  contra selector. Which dialect a borrowed figure is worded in is open
  question 3.
- **The dialect editor** lists only a form's own figures
  (`dialect_editor_screen.dart`), so a borrowed figure cannot be given a
  name in the borrowing form's dialect.
- **A namesake hides the other form's figure.** Where two forms' figures
  share a name but differ (a Mad Robin), a dance gets its own form's figure
  from the picker and from imports. A caller who means the other form's can
  only enter it as an unrecognized figure. This is the protection the
  ruling of 24 November 2026 wanted, kept for namesakes.
- **Each twin is work for the taxonomy author:** a mapping for every
  parameter and value. A figure whose parameters do not map is not a copy,
  and should get a name of its own.
- **Documentation to update when this is implemented:** ADR-006 §12.2 S1,
  ADR-007 §3, §5.1 and §12.3, and the comment on `figureFitsForm`; the
  "Namesakes across dance forms" section of figure-taxonomy.md;
  [imports.md](../design/imports.md) on what the importers read; the user
  guide's account of figures of another type (`authoring.md`), the import
  guide's "Convert English dances", and the dialect guide's statement that
  a figure reads in its own type's dialect (`dialects.md`); and the
  `validationOtherFormFigures` string and its translations.

## 7. Open questions

1. **Revise the two rulings.** Let the picker (§4.3) and the reader (§4.4)
   reach another form's figures that are not shadowed, between contra and
   English dances, revising ADR-006 §12.2 S1 and the ruling of 24 November
   2026 (ADR-007 §12.3)? *Recommendation: yes.*
2. **Switching to a twin.** When a mapping carries every value a use holds,
   switch it without asking, or always leave it to the caller?
   *Recommendation: leave it to the caller,* as F5 does: the borrowed
   figure keeps working, and the caller sees what changes.
3. **Wording.** ADR-006 §12.2 S3 shows each dance in its own form's
   dialect, with that form's role terms, and the user guide says a figure
   reads in its own type's dialect. Which dialect is a borrowed figure
   worded in: its home form's, the dance's, or its home form's for its name
   and wording and the dance's for role terms? *Recommendation: the last,*
   so a contra dance that calls larks and robins does not show gents in a
   borrowed figure. This choice most needs the maintainer's judgement.
4. **Scope.** Start with contra and English, and add squares once square
   imports use the square grammar? *Recommendation: yes.*
5. **The user's own figures and combinations.** May a figure or
   combination of the user's own, made for one form, be used in a dance of
   another under the same rule; and may "Switch to the app's figure" target
   another form's figure? *Recommendation: defer* until borrowing shipped
   figures has been used.

## 8. Revisit triggers

- Two forms gain same-named figures with different meanings often enough
  that callers ask to enter the other form's.
- Users ask to name borrowed figures in the borrowing form's dialect.
- A fourth dance form is registered, or squares join (open question 4).
