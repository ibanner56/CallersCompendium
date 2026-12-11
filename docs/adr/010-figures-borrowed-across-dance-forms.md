# ADR-010: Figures borrowed across dance forms

- **Status**: Proposed (11 December 2026). If accepted, it revises
  ADR-006 §12.2 S1 (the figure editor offers only the dance's own form's
  figures) and the parser rule of 24 November 2026 recorded in
  `form_figures.dart` (a parser yields only figures of the dance's form).
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: Maintainers

## How to read this record

Each decision says who made it:

- **The maintainer asked** marks a requirement the maintainer set on
  11 December 2026, in the request that commissioned this record.
- **Author's call** marks a choice the author of this record made, with the
  alternative it rejected. The maintainer reviews these in the pull request.
- **Open question** marks a choice left to the maintainer; §7 lists them,
  each with the author's recommendation.

## 1. Context

### 1.1 Dance forms borrow figures

Dance forms take figures from one another. The Mad Robin came into contra
from English dancing; box the gnat and the grand square went the other way.
Dances in The Caller's Box mix the two: the session that is closing
Caller's Box parser gaps met dances that mix contra and English figures;
the lines of the other form import as unrecognized text. English dances
from ECDDB may hold contra figures in the same way.

### 1.2 What the app does today

- **A stored figure names its taxonomy.** Contra's move IDs carry no
  prefix, ECD's carry `ecd_` and squares' carry `sq_` (ADR-006 §5.1,
  ADR-007 §5.1; `danceFormMovePrefixes` in `taxonomy_registry.dart`).
  `TaxonomyRegistry.anyForm` resolves a stored ID of any form, and an ECD
  dance already holds contra moves: those saved before ECD had a taxonomy
  (ADR-006 §12.1 F5).
- **The editor offers only the dance's own figures.** ADR-006 §12.2 S1
  records the maintainer's ruling; `_offeredInForm` in
  `move_autocomplete.dart` applies it. A figure of another form that a
  dance already holds is kept and shown, but not offered again.
- **Parsers yield only the dance's own figures.** `figureFitsForm` in
  `form_figures.dart` records the maintainer's ruling of 24 November 2026,
  that a parser must not read figures from the wrong taxonomy. Free-text
  entry and re-reading unrecognized lines apply it; a line only another
  form's grammar can read stays an unrecognized figure.
- **The editor warns about another form's figures** (`other_form_figures`
  in `dance_editor_controller.dart`): "N figures are ECD figures in a contra
  dance". It treats them as leftovers of a change of form.
- **A dance is checked with its own form's taxonomy laid over contra's**
  (`TaxonomyRegistry.forForm`). A contra dance is checked with contra's
  alone, which does not know an `ecd_` ID.
- **Some figures are already defined in more than one taxonomy:** among
  them `mad_robin`, `box_the_gnat`, `petronella`, `poussette`, `star`,
  `circle` and `hey` are both contra and ECD moves. Contra has no set, turn
  single or siding. Nothing keeps such namesakes alike;
  `tools/ci/report_figure_namesakes.py` lists them as an advisory
  ("Namesakes across dance forms" in
  [figure-taxonomy.md](../design/figure-taxonomy.md#namesakes-across-dance-forms)).
- **Two mechanisms already move figures from one definition to another.**
  "Switch to the app's figure" moves the uses of a user's own figure onto a
  shipped one that took its name, with a parameter and value mapping the user
  chooses (`UserFigureSwitch`, #1023). "Convert English dances" turns an
  English dance's contra moves into ECD ones, by a fixed table of twins
  (`ecdTwinOfContraMove` in `ecd_migration.dart`) and by re-reading the rest;
  the caller runs it for one dance or for all (ADR-006 §12.1 F5).

### 1.3 Requirements

The maintainer asked for a way to use a figure of one form in a dance of
another that:

- **R1.** is clean and seamless, and intuitive;
- **R2.** does not clutter the figure entry form or present the user with
  many options;
- **R3.** does not block copying the figure into the dance's own taxonomy
  later, as some figures have been copied already;
- **R4.** stays compatible with future taxonomy versions, as a user's own
  figures are promoted to shipped ones when the taxonomy adds them.

## 2. Terms

- **Home form**: the form whose taxonomy defines a figure, read from its
  stored ID's prefix (`TaxonomyRegistry.formOfMoveId`).
- **Borrowed figure**: a figure in a dance whose form is not the figure's
  home form.
- **Shadowed**: a figure of another form is shadowed in a dance when the
  dance's own taxonomy has a figure of the same name (as
  `report_figure_namesakes.py` compares names) or one that adopts it (§4.6).
- **Adoption**: a taxonomy version adding a figure to one form that copies a
  figure of another, and declaring which figure it copies.

## 3. Decision

A dance may hold figures of any form. A borrowed figure is stored under its
home ID, with its home form's parameters and checks, exactly as a figure of
that form is stored in a dance of its own form. The app offers and reads a
borrowed figure only where the dance's own form has nothing by that name,
and it offers no new control for it. When a later taxonomy version copies a
borrowed figure into the dance's form, it declares the copy, and the
borrowed figure is from then on shadowed for new entry and imports, and
existing uses can be switched to the copy by the caller.

## 4. The parts of the decision

### 4.1 Storage: no change

*Author's call.* A borrowed figure keeps its home ID (`ecd_siding` in a
contra dance) and its home form's parameter values. Nothing is added to a
stored figure or a dance: the ID's prefix already names the home form, so
there is no new field to classify in the privacy registry, no schema change
and no sync change. A build that does not know the home taxonomy shows the
figure as an unknown move, as it shows any figure from a newer taxonomy.

*Rejected:* a per-figure "borrowed from" field. It would repeat what the
prefix says, and could disagree with it.

### 4.2 Checking: each figure by its home taxonomy

*Author's call.* A figure is checked with its home form's taxonomy, found
through `anyForm`. Checks of the dance as a whole (beats, phrases, a square's
sequence span) are the dance's form's, as today. A contra dance is then no
longer checked with contra's taxonomy alone, so an `ecd_` figure in it is a
known move.

`forForm(form)` keeps its role as the vocabulary a dance's lines are read
and named with, its own form first; what changes is the taxonomy a stored
figure is resolved and checked with.

### 4.3 The figure picker

*Author's call*, revising ADR-006 §12.2 S1:

- With nothing typed, the picker lists the dance's own figures, as today.
- As the user types, the dance's own figures that match are listed first.
  Another form's figures are listed after them only when they match what is
  typed and are not shadowed (§2). Each is labelled with its form ("siding ·
  English (ECD)"), with the label search over all dances already gives a
  figure named like one of another form (`moveLabelWithForm`).
- No switch, setting or field is added. A user who never types the name of
  another form's figure never sees one (R2).

Shadowing is the rule that keeps the namesakes in §1.2 apart: typing "box
the gnat" in an English dance finds `ecd_box_the_gnat`, and contra's is not
offered. It is also what makes R3 hold without further work: once contra
gains a set, ECD's stops being offered in contra dances.

*Rejected:* offering another form's figures only behind a "More figures"
entry or a per-dance "this dance also uses English figures" switch. Each is
a control the user must find and understand before borrowing a figure, and
neither tells them anything the label on the suggestion does not.

### 4.4 Reading text: own form first, then the others

*Author's call*, revising the parser rule of 24 November 2026:

- A line is read with the dance's own form's grammar first, exactly as
  today. When that reads it, nothing changes.
- When it does not, the other forms' grammars are tried, in the order the
  registry lists the forms. A reading is accepted only when the whole line
  reads as figures of one other form, none of them shadowed. Otherwise the
  line stays an unrecognized figure, as today.
- Free-text entry, imports and re-reading unrecognized lines follow the same
  rule, so a line reads the same way wherever it is entered.

The rule of 24 November protects against a line that only another form's
grammar reads, in that form's meaning: a square's "swing" read as contra's
swing. Shadowing keeps that protection, because a word the dance's own form
uses is never read as another form's.

### 4.5 The warning becomes a label

*Author's call.* The `other_form_figures` warning is replaced:

- A borrowed figure that is not shadowed carries its form's label on its row
  and nothing more. It is a figure the dance means to hold.
- A borrowed figure that is shadowed, such as the contra moves an English
  dance kept from before ECD had a taxonomy, keeps a notice that names the
  dance's own figure and offers to switch to it (§4.6).

### 4.6 Adoption: copying a borrowed figure into a taxonomy

*Author's call*, for R3 and R4. When a taxonomy version adds a figure that
copies another form's (contra gains a set modelled on `ecd_set`):

1. **The new figure declares what it adopts**: the ID it copies, and for
   each of that figure's parameters and values, the parameter and value it
   becomes. This generalizes the twins table `ecdTwinOfContraMove` uses
   today from one direction to every pair of forms, and it is shipped data
   in the taxonomy, so the mapping is the taxonomy author's, not the
   user's.
2. **From that version on, the adopted figure is shadowed** in dances of the
   adopting form: the picker and the parsers find the new figure (§4.3,
   §4.4). Nothing stored changes.
3. **A structured search treats the two as one figure**, so a "Has figure"
   search for contra's set also finds the dances that still hold `ecd_set`.
4. **Existing uses switch when the caller chooses**, for one dance or for
   all, as "Convert English dances" and "Switch to the app's figure" work
   today. A use with a value the mapping cannot carry stays as it is, as in
   F5. Whether exact mappings switch without asking is open question 2.

This is the same path a user's own figure takes when the taxonomy adds one
with its name: a shipped figure takes over, and uses move to it with a
mapping. Here the mapping ships with the taxonomy.

### 4.7 Scope of the first implementation

*Author's call:* contra and English figures, each in a dance of the other
form. Squares follow once their imports read square lines with the square
grammar; today a square imported from text reads as contra figures
(ADR-007), and borrowing across that boundary would hide the gap. See open
question 4.

## 5. Rationale

| Option | R1 seamless | R2 no clutter | R3 later copy | R4 future versions | Lost |
| --- | --- | --- | --- | --- | --- |
| Keep borrowed lines as unrecognized text (today) | no | yes | yes | yes | structure, search, the matrix and checks for every borrowed figure |
| Copy each figure into every form that borrows it, before anyone can use it | yes, once shipped | yes | not needed | yes | every borrowing waits on a taxonomy release; taxonomies fill with copies few dances use |
| A per-dance "also uses figures of" switch | no | no | yes | yes | a control most users will not understand |
| Borrow by making a figure of your own from another form's | partly | yes | yes, by Switch | yes | every user rebuilds the same figures; a bulk import would create thousands |
| **Cross-form references with shadowing and adoption (this record)** | yes | yes | yes | yes | see §6 |

The chosen option needs no new stored data, adds no control to the editor,
and reuses three things the app already has: prefixed IDs, the
form-labelled suggestion, and a mapping that moves uses from one figure to
another.

## 6. Consequences

- **Easier:** importing mixed dances from The Caller's Box and ECDDB with
  their figures read; entering a Mad Robin in a contra before or after
  contra has its own; copying a figure into a taxonomy without stranding the
  dances that borrowed it.
- **A dance can read in two vocabularies.** A borrowed English figure names
  its dancers with English selectors and a list, a contra figure with one
  contra selector. Which dialect words a borrowed figure is open question 3.
- **The dialect editor** lists only a form's own figures
  (`dialect_editor_screen.dart`), so a borrowed figure cannot be given a
  name in the borrowing form's dialect.
- **Ordering of shadowing depends on names.** Two forms' figures with the
  same name that mean different things will keep the borrowing form's. That
  is the protection §4.4 wants, but a caller who means the other form's
  figure must choose it by its label in the picker, and an import cannot.
- **Each adoption is work for the taxonomy author:** a mapping for every
  parameter and value. A figure whose parameters do not map is not a copy,
  and should get a name of its own instead.
- **Documentation to update when this is implemented:** ADR-006 §12.2 S1
  and the rule in `form_figures.dart`, the "Namesakes across dance forms"
  section of figure-taxonomy.md, the user guide's account of figures of
  another type (`authoring.md`), and the import guide.

## 7. Open questions

1. **Revise the two rulings.** Allow the picker (§4.3) and the parsers
   (§4.4) to reach another form's figures under the shadowing rule, revising
   ADR-006 §12.2 S1 and the rule of 24 November 2026? *Recommendation: yes.*
2. **Switching to an adopted figure.** When a mapping carries every value a
   use holds, switch it without asking, or always leave it to the caller?
   *Recommendation: leave it to the caller,* as F5 does: namesakes can
   legitimately differ, and the borrowed figure keeps working.
3. **Wording.** Which dialect words a borrowed figure: its home form's, the
   dance's, or the home form's for its name and template and the dance's for
   role words? *Recommendation: the home form's dialect for the figure's
   name and template, and the dance's for role words,* so a contra caller
   who calls larks and robins does not see gents in a borrowed figure. This
   choice most needs the maintainer's judgement.
4. **Scope.** Start with contra and English, and add squares once square
   imports use the square grammar? *Recommendation: yes.*
5. **The user's own figures.** May a figure of the user's own, made for one
   form, be used in a dance of another under the same rule; and may
   "Switch to the app's figure" target another form's figure that is not
   shadowed? *Recommendation: defer* until borrowing shipped figures has
   been used.

## 8. Revisit triggers

- A taxonomy gains two figures of the same name with different meanings in
  forms that borrow from each other often enough that shadowing misreads
  imports.
- Users ask to name borrowed figures in the borrowing form's dialect.
- A fourth dance form is registered.
