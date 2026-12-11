# ADR-010: Figures borrowed across dance forms

- **Status**: Proposed (11 December 2026). If accepted, it revises, for
  contra and English dances, ADR-006 §12.2 S1 (the figure editor offers
  only the dance's own form's figures; stated for squares in ADR-007 §3 and
  §5.1). It also departs from the maintainer's ruling of 24 November 2026
  (ADR-007 §12.3), which was made about squares and which this record reads
  as covering every form (open question 1).
- **Roadmap item**: "ECD and Squares support" (Later milestones in
  [ROADMAP.md](../ROADMAP.md))
- **Deciders**: Maintainers

## How to read this record

Each part says who made it:

- **The maintainer asked** marks a requirement or example the maintainer
  gave on 11 December 2026, in the request that commissioned this record.
- **Author's proposal** marks a choice the author of this record made, with
  the alternative it rejected. The maintainer reviews these in the pull
  request. A proposal that depends on an open question says which.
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
  dances" (below) leaves a contra hey, circular hey, Mad Robin, poussette or
  form long waves as it is, because its `who` names a different group in
  each form; a contra petronella, which includes the balance; and form
  short waves, whose centre and sides the English short wave does not show
  ([imports.md](../design/imports.md)). A pull request that changes a figure
  gets an advisory listing its namesakes in the other taxonomies
  (`tools/ci/report_figure_namesakes.py`; "Namesakes across dance forms" in
  [figure-taxonomy.md](../design/figure-taxonomy.md#namesakes-across-dance-forms)).
  Contra has no set, turn single or siding.
- **Figures with different names can also be the same figure.** The twin
  table of "Convert English dances" (`_twins` in `ecd_migration.dart`) maps
  contra's allemande to ECD's hand turn, its do si do and see saw both to
  back to back, and its right left through to right and left through, as
  well as same-named pairs such as circle and star. It maps one way, contra
  to ECD, keyed by the contra figure. Other pairs are related but named
  apart with no mapping, such as contra's "figure 8" and ECD's "figure
  eight"; ADR-007 §5.1 notes that the namesake report misses pairs like
  these.
- **Two mechanisms move figures from one definition to another.**
  "Switch to the app's figure" moves the uses of a user's own figure onto a
  shipped one that took its name, with a mapping of parameters and values
  the user chooses (`UserFigureSwitch`, #1023). "Convert English dances"
  turns an English dance's contra moves into ECD ones by the twin table,
  and then, by the maintainer's decision recorded in `ecd_migration.dart`,
  re-reads the words of any other contra move with the ECD grammar; the
  caller runs it for one dance or for all, after seeing what it would
  change (ADR-006 §12.1 F5).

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
  - a **twin** (§4.6): a figure declared as a copy of the other, whatever
    its name. A twin is a counterpart only in dances of its own form: ECD's
    hand turn shadows contra's allemande in English dances, but contra's
    allemande does not shadow ECD's hand turn in contra dances.
  - a **listed pair** (§4.6): two related figures with different names and
    no mapping, such as contra's figure 8 and ECD's figure eight, or
    contra's hey and ECD's hey for four. Each shadows the other.
  Whether the user's own figures can be counterparts is open question 5.
- **Shadowed**: a figure of another form is shadowed in a dance when the
  dance's own form has a counterpart for it.

## 3. Decision

*Author's proposal, contingent on open question 1.* A contra dance may hold
English figures, and an English dance contra figures. A borrowed figure is
stored under its home ID, and edited, checked and shown with its home
form's taxonomy, as it would be in a dance of its own form. The editor
offers another form's figure only where the dance's own form has no
counterpart for it, and adds no control for it. When a later taxonomy
version copies a figure into another form, it declares the copy as a twin;
the borrowed figure is then shadowed for new entry, and existing uses
switch to the copy when the caller chooses.

## 4. The parts of the decision

### 4.1 Storage: no change

*Author's proposal.* A borrowed figure keeps its home ID (`ecd_siding` in a
contra dance) and its home form's parameter values. Nothing is added to a
stored figure or a dance: the prefix already names the home form. There is
no new field to classify in the privacy registry and no change to the
stored or synced format. The twin and pair declarations of §4.6 are
shipped taxonomy data, not stored data (open question 7).

The prefix does not say whether a figure was borrowed on purpose or left
over from a change of form or an import. This record does not record that.
A figure that is not shadowed reads correctly either way. A shadowed one
gets a notice (§4.5). "Convert English dances" is run by the caller, who
sees each change before it is made, so the caller tells the two apart
there (§4.6).

*Rejected:* a per-figure "borrowed on purpose" field. It is a new
persisted field that every importer and the editor would have to set, and
what it would decide (a notice, and whether Convert proposes a change) the
caller already decides by looking.

**Builds already released** sync the same data but behave as today. They
show the `other_form_figures` warning on a borrowed figure. They show an
English figure in a contra dance read-only, as an unknown move, and edit a
contra figure in an English dance with contra's parameters. Their "Convert
English dances" proposes converting a borrowed contra figure that has a
twin or whose words the ECD grammar reads. A build older than the ECD
taxonomy shows an `ecd_` figure as an unknown move.

### 4.2 Which taxonomy does what

*Author's proposal, contingent on open question 1.*

| Use | Taxonomy |
| --- | --- |
| The picker's own-form choices, reading typed text | the dance's form's (`forForm`), as today |
| The picker's other-form choices | the other form's own taxonomy, under §4.3 |
| A row's parameters, defaults and required parameters, and the check of a stored figure | the figure's home form's (resolved through `anyForm`) |
| Showing a figure anywhere (the dance, the repertoire, print, perform, figure titles) | the figure's home form's (resolved through `anyForm`); which dialect words it is open question 3 |
| Checks of the dance as a whole (beats, phrases, a square's sequence span) | the dance's form's, as today |

### 4.3 The figure picker

*Author's proposal, contingent on open question 1.*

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

In the author's reading of the ruling of 24 November 2026 (open question
1), this departs from it for figures that are not shadowed, between contra
and English dances.

- *Author's proposal, contingent on open question 1.* A line is read with
  the dance's own form's grammar first, as today; when that reads it,
  nothing changes. When it does not, **free-text entry** tries the other
  form's grammar. A reading is accepted only when the whole line reads as
  figures of that form, none of them shadowed. Otherwise the line stays an
  unrecognized figure, as today. The user sees the result as they type,
  labelled with its form.
- *Author's proposal, contingent on open question 6.* **Importers and the
  re-read of unrecognized lines** do not fall back to the other form's
  grammar until a measurement shows what it would read. Every Caller's Box
  and ContraDB dance imports as a contra dance, so a fallback there would
  run the ECD grammar over every line contra's grammar misses, and figures
  such as ECD's cross, lead, fall back and arch have no contra counterpart
  to shadow them.

### 4.5 What the editor says about borrowed figures

*Author's proposal, contingent on open question 1.* In contra and English
dances, each borrowed figure falls in exactly one of these cases, taken in
this order:

1. **A square call** (`sq_`) in a contra or English dance: out of scope
   (§4.7), and counted by the dance's warning as today.
2. **A twin in the dance's own form whose mapping carries every value the
   figure holds**: the row names the twin and offers to switch to it
   (§4.6). Today that is a contra figure in an English dance, whose switch
   is "Convert English dances" for the one dance. A twin takes precedence
   over a namesake: a contra circle in an English dance is this case.
3. **Any other shadowed figure**, by a twin whose mapping cannot carry the
   figure's values, a namesake or a listed pair (a contra Mad Robin in an
   English dance): counted by the dance's warning, and no switch is
   offered, since there is no mapping that carries it. "Convert English
   dances" may still propose converting such a contra figure by re-reading
   its words, unless F5 keeps it as unlike in English dancing (a Mad Robin
   is kept; a promenade may be read again).
4. **Not shadowed**: the row carries its form's label and nothing more.
   "Convert English dances" may still propose converting such a contra
   figure, if the ECD grammar reads its words (§4.6, point 5).

The dance's one warning keeps its place but counts only cases 1 and 3,
naming the most frequent of their forms as it does today, and
its wording changes, since the picker no longer offers only the dance's own
figures: it says that the figures have a figure of the dance's own form
standing for them, or are square calls. Square dances keep today's warning
and wording unchanged (§4.7). The row labels and the switch offer of case 2
are new to the editor.

### 4.6 Twins and listed pairs: copying a figure into a taxonomy

*Author's proposal*, for R3 and R4. Twins and listed pairs are useful on
their own, for "Convert English dances" and for search; the shadowing in
point 2 matters only if borrowing is accepted (open question 1).

**A twin is declared by the copy (the target), which names the figures it
copies (its sources)** and maps each source's parameters and values to its
own. A target may have several sources, as ECD's back to back has contra's
do si do and see saw; a source has at most one target in each other form,
which a test over the shipped declarations checks. `_twins` in
`ecd_migration.dart` is the same information keyed the other way, and
becomes the declarations of ECD's targets. When contra gains a set
modelled on `ecd_set`:

1. **Contra's set names `ecd_set` as its source**, with the mapping of its
   parameters and values. The declaration is shipped taxonomy data (open
   question 7), so the mapping is the taxonomy author's, not the user's.
2. **From that version on, `ecd_set` is shadowed in contra dances**: the
   picker and free-text entry find contra's set (§4.3, §4.4). Nothing
   stored changes.
3. **A structured search for the target also finds its sources in dances
   of the target's form**, so a "Has figure" search for contra's set also
   finds the contra dances that still hold `ecd_set`, and not English
   dances. A search for a source does not find the target. Applying this to
   the existing table would widen today's searches for ECD figures, such
   as back to back finding English dances that hold a contra do si do; that
   is open question 8. A program's matrix keeps one column per stored ID
   until the uses are switched, as it keeps `circle` and `ecd_circle` apart
   today.
4. **Existing uses switch when the caller chooses**, for one dance or for
   all, as "Convert English dances" and "Switch to the app's figure" work
   today. A use with a value the mapping cannot carry stays as it is, as
   in F5. Whether exact mappings switch without asking is open question 2.
5. **"Convert English dances" is unchanged**, re-reading of words
   included. A contra figure a caller borrowed on purpose into an English
   dance may be proposed for conversion; the caller unticks the dance or
   leaves the figure as it is.

**A listed pair** names two related figures of different forms with no
mapping: contra's figure 8 and ECD's figure eight, and contra's hey and
ECD's hey for four. It shadows in both directions. The pairs live with the
taxonomies in `compendium_core`, and the namesake report reads them, which
gives it the extra pairs ADR-007 §5.1 asks for.

This is the path a user's own figure takes when the taxonomy adds one with
its name: a shipped figure takes over, and uses move to it with a mapping.
Here the mapping ships with the taxonomy.

### 4.7 Scope of the first implementation

*Author's proposal:* contra figures in English dances, and English figures
in contra dances. Square calls are not offered in either, and squares
follow once their imports read square lines with the square grammar;
today a square imported from text reads as contra figures (ADR-007 §12.3),
and quiet labels on those figures would hide that gap. See open question 4.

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

- **Easier:** entering a siding in a contra dance before contra has one;
  copying a figure into a taxonomy without stranding the dances that
  borrowed it. Imports gain the same once open question 6 is settled.
- **Imports stay as they are at first.** A Caller's Box contra dance's
  English lines still import as unrecognized figures, and the caller fixes
  them by typing them again, until the measurement in open question 6.
- **A dance can read in two vocabularies.** A borrowed English figure names
  its dancers with English selectors and a list, a contra figure with one
  contra selector. Which dialect a borrowed figure is worded in is open
  question 3.
- **The dialect editor** lists only a form's own figures
  (`dialect_editor_screen.dart`), so a borrowed figure cannot be given a
  name in the borrowing form's dialect.
- **A counterpart hides the other form's figure.** Where two forms' figures
  are namesakes or a listed pair but differ (a Mad Robin), a dance gets its
  own form's figure from the picker and from free-text entry. A caller who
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
  another type (`authoring.md`), and the dialect guide's statement that
  every dance reads in the dialect of its own type (`dialects.md`); and the
  `validationOtherFormFigures` string and its translations.

## 7. Open questions

1. **Borrowing between contra and English.** Let a contra dance hold
   English figures and an English dance contra figures, offered by the
   picker (§4.3) and read by free-text entry (§4.4) where not shadowed?
   This revises ADR-006 §12.2 S1, and departs from the ruling of
   24 November 2026 (ADR-007 §12.3) if, as the author reads it, that
   ruling covers every form and not only squares. *Recommendation: yes.*
2. **Switching to a twin.** When a mapping carries every value a use holds,
   switch it without asking, or always leave it to the caller?
   *Recommendation: leave it to the caller,* as F5 does: the borrowed
   figure keeps working, and the caller sees what changes.
3. **Wording.** ADR-006 §12.2 S3 shows each dance in its own form's
   dialect, with that form's role terms, and the user guide says every
   dance reads in the dialect of its own type. Which dialect is a borrowed
   figure worded in: its home form's, the dance's, or its home form's for
   its name and wording and the dance's for role terms? *Recommendation:
   the last,* so a contra dance that calls larks and robins does not show
   gents in a borrowed figure. This choice most needs the maintainer's
   judgement.
4. **Scope.** Start with contra and English, and add squares once square
   imports use the square grammar? *Recommendation: yes.*
5. **The user's own figures and combinations.** May a figure or
   combination of the user's own, made for one form, be used in a dance of
   another (the combination editor refuses one today); can the user's own
   figure be a counterpart; and may "Switch to the app's figure" target
   another form's figure? *Recommendation: defer* until borrowing shipped
   figures has been used. Meanwhile the user's own figures count only as
   matches in §4.3.
6. **Importers and the re-read.** Should imports and "Re-check
   unrecognized figures" fall back to the other form's grammar?
   *Recommendation: decide after measuring.* Run the ECD grammar over the
   Caller's Box and ContraDB lines that contra's grammar leaves
   unrecognized, count what it reads, sample the readings, and record the
   figures here. Allow the fallback only if the sample reads as English
   figures a caller would accept, and only for the figures it reads
   correctly.
7. **Declarations in the taxonomy.** Twins and listed pairs become shipped
   taxonomy data: a field of a figure's definition naming its sources with
   their mappings, and a list of pairs, each added in a taxonomy version.
   *Recommendation: yes,* in the version that adds the copy, as other
   additions are; the existing twin table moves into ECD's definitions
   without a version change of its own.
8. **Search across existing twins.** Should a structured search for an
   existing twin target, such as ECD's back to back or hand turn, also find
   English dances that still hold its contra sources? *Recommendation: yes,*
   since those dances mean the same figure, and say so in the release
   notes.

## 8. Revisit triggers

- Two forms gain counterparts with different meanings often enough that
  callers ask to enter the other form's.
- Users ask to name borrowed figures in the borrowing form's dialect.
- A fourth dance form is registered, or squares join (open question 4).
