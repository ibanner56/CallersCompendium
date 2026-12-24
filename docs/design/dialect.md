# Design: Dialect system

*Roadmap item 1.9 · v0.1 (2026-07-10). Architecture adopted from ContraDB
(research/contradb.md) with its pitfalls corrected.*

## Model

A **dialect** is a user-level presentation mapping applied at render time.
Storage is canonical for structured data (move IDs, role IDs) and for
figure-bearing free text; hand-typed prose is stored verbatim (see
"Canonicalization on input").

A dance may also carry a per-figure **wording override** for display-only
authoring. It is stored with that dance occurrence, rendered through the
active dialect, and replaces the rendered line (including summary additions).
It is never included in canonical figure text, search, or deduplication. A
custom (free-text) figure uses its own text as its wording. The renderer ignores
an override on it, and saving a dance through the editor removes it from the
built figure.

```json
{
  "name": "Custom",
  "roles":  {
    "role1": {"singular": "Lark", "plural": "Larks"},
    "role2": {"singular": "Robin", "plural": "Robins"}
  },
  "moves":  {"shoulder_round": "%S shoulder round", "do_si_do": "dosido"},
  "dancers": {"neighbors": "the others", "nextNeighbors": "the next couple"},
  "moveWordings": {"swing": "[{who} ]{move}"},
  "moveWordingBranches": {
    "promenade": {
      "ordinary": "{who} {move} {turn} {direction} {destination}",
      "singleFile": "{prefix} {move} {turn} {direction} {destination}"
    }
  },
  "discouragedTerms": ["gypsy", "gents", "ladies", "..."]
}
```

- `%S` placeholder injects direction/handedness into a move substitution
  (renders "right shoulder round" / "left shoulder round"). An `unspecified`
  side injects nothing, together with a hyphen written against it (`%S-hand`
  → `hand`). On the display path the default line then empties the side's own
  slot (`renderer.dart` `_sideStatedByMoveName`): the template slot (for an
  ECD move, its ECD words such as "by the left" too), and the bare side of the
  balance, star and pass-through base lines. A line whose template never shows
  the move name (ECD's `{hand} hands across`, `arm {hand}`) keeps its side, as
  do a side worded inside a phrase ("take {hand} hands") and any slot a
  dialect wording writes out. A mirror figure (taxonomy v41) states no side:
  a built-in `%S` name is skipped for it, and a dialect's own `%S` name
  injects nothing, so "turn by the %S hand" reads "mirror turn by the hand".
  The six mirror moves' wordings also offer an optional `{center}` slot, the
  split (`ones split twos`). A wording without it shows the split after a
  comma, as the default line does, and so does one whose `{center}` sits in a
  branch that did not apply. The slot is empty on a figure that is not
  mirrored or names no center, so write `[ ({center})]` to drop its brackets
  too. A wording whose line does not show the move name (`mirror allemande`),
  such as one without `{move}`, is not used for a mirror figure, which would
  lose the word "mirror"; the default line reads instead. Both are judged on
  the rendered line, not on the slots the wording names.
- `dancers` substitutes the dancer tokens (ContraDB's parallel `dancers` map) —
  the positional/relational sets (`neighbors`, `ones`, `partners`,
  `nextNeighbors`, `centers`) **and** the single-dancer identities
  (`onesRole1`/`onesRole2`/`twosRole1`/`twosRole2`, and from taxonomy v39
  `threesRole1`/`threesRole2`/`foursRole1`/`foursRole2`, and in an English
  dance from ECD taxonomy v2 `fivesRole1`/`fivesRole2`). The role-driven
  tokens `role1s`/`role2s` are **excluded**: they flow through role-term substitution
  (`roles`) instead, so they are never listed here. Like `moves`, presets ship
  an **empty** `dancers` map — no gendered or house-specific dancer terms are
  baked in. The display does name one set otherwise than its token: the
  `nextNeighbors` set reads `second neighbors` (singular `second neighbor`), so
  the series runs `prev`, `second`, `third`, `fourth` neighbors. That is a
  display-only default of the renderer, not a `dancers` entry, so it applies
  under every dialect, a `dancers` entry still replaces it, and the canonical
  render, which is persisted and is the dedupe key, keeps `next neighbors`.
  The dialect editor labels the row the same way. Free-text entry and a
  dialect's wording conditions still read `next neighbors` as well.
- A single-dancer identity is the one dancer token with a **derived default**
  rather than a humanized one: with no substitution set it renders
  `<first|second|third|fourth|fifth> <role singular>` ("second robin"),
  composed from the active `roles`, mirroring ContraDB's `chooser_dancer`
  naming, extended to the third and fourth couples (v39) and, in an English
  dance, the fifth (ECD taxonomy v2). Setting a `dancers`
  entry overrides that wording (a caller who says "robin two" enters it there);
  the ordinal construction is the default, not a hardcoded choice (issue #832).
- `discouragedTerms` is **user-editable data with shipped defaults**, not
  hardcoded (ContraDB pitfall #3): the entry editor flags these terms, it
  never blocks.
- `moveWordings` maps canonical move IDs to optional **display-only sentence
  templates**. Templates use the computed slots for that move (for example
  `{who}` and `{move}`); unknown slots are empty, nested bracketed groups are
  omitted when their slots are empty, and substituted values are not rescanned.
  A `{!name}` slot forces that slot to display even where the normal render hides
  it (the stored `chain.hand` the role already implies, or an alias-pinned
  param); slots owned by a display base renderer have no forced form and read as
  the plain slot. Display-only: canonical text is unaffected.
  A `[if … then … else …]` group words the line differently in some cases
  (see [Conditional wording](#conditional-wording)).
  Malformed or empty templates fall back to the normal renderer. The editor
  warns when a template omits available slots and requires confirmation before
  saving it. A new wording starts from the move's default display template,
  except slide along set: it reads "slide left along set" by default, spelling
  its name around the side, but starts a wording from `{move} {slide}`, so a
  dialect's own name for it still shows; `slide {slide} along set` keeps the
  default order. An
English country dance movement starts from its display template rewritten as
a wording that saves: each `[{?flag}…]` group becomes `[if flag then …]`, and
the template's own choices (a run of changes with no count, a hey with no
`who`, a forward and back with no direction) become conditions too, so the
template says what the default line says.
  **A wording still exactly as it was started is no wording** (the
  maintainer's ruling of 23 December 2026, #2996): every line reads as if
  there were none (`FigureRenderer.isStartingMoveWording`), including the
  words a summary adds and the form a modifier's child takes, and saving a
  dialect in the editor leaves it out (`withoutStartingMoveWordings`). A
  dialect stored earlier keeps such an entry until it is next saved there.
  Only the text the running build starts from is recognised: changing a move's
  template leaves untouched copies of the old text reading as the caller's.
  An untouched branch of `moveWordingBranches` already reads as the default
  line; the editor leaves a move's branches out when none was changed, and
  keeps the untouched ones beside an edited one, so it still shows them filled
  in (the agent's call). A copy of a figure of your own's template is
  left out on saving too, as it was before. Imported
  templates are sanitized, capped at 512 UTF-16 code units
  each as stored, conditions included, and limited to 256 entries per dialect.
- A `moveWordings` key may be prefixed `gerund:` (`gerundWordingKey`):
  `gerund:<moveId>`, or `gerund:userFigure:<id>`. It holds the caller's
  **wording for the figure as a `modifier`'s child** ("ones lead up, *neighbor
  turning single*"; the maintainer's rulings of 23 December 2026, #2996), with
  the same slots and conditions as the plain wording. It replaces the child's
  whole text, so nothing is added before or after it
  (no dancers on a circle, "single file" or mirror split either), and it goes before the
  plain wording and the app's own form. One wording covers every branch of a
  move with branch wordings. It reaches a child that is a single figure, the
  first figure of a `meanwhile` child, and every figure of a `sequence` child;
  a top-level line, a top-level `meanwhile` and the canonical render never read
  it. A per-dance wording override still wins. One that is malformed, renders
  blank, or can't word the figure at hand (the cases where a plain wording is
  set aside, such as a mirror figure whose wording lacks `{move}`) is not used,
  and the figure reads as if there were none. Older builds keep the key, as
  they keep every key, and never render it; their dialect editor lists it as a
  move wording row labelled with the raw key, where it can be edited or
  removed.
- `moveWordingBranches` stores fixed branch-specific templates for
  `form_a_long_wave` (`inOnly`, `outOnly`, `inAndOut`, `neither`) and
  `promenade` (`ordinary`, `singleFile`). The editor reveals these branches only
  after the caller selects a wording template for that move. A branch template is
  usable only when it is valid and contains every slot in that branch's contract.
  Missing or incomplete branch entries, including imported or programmatically
  constructed values, fail closed to the normal renderer. Legacy `moveWordings`
  entries remain compatible only with their default branch; they never cross into
  a different guarded branch. A circle uses one `moveWordings` template for both
  forms; its single-file rendering supplies the fixed `single file` prefix.
  Legacy circle branch data retains its ordinary template and discards the
  single-file template. Branch templates are display-only and share the
  512-code-unit/256-entry limits, and may hold conditions too.
- Shipped presets are **role-neutral only**: **Larks/Robins (default)** and
  Leads/Follows (plus Canonical). The app never offers a gendered role term
  as a choice (Hudson's rule, 2026-11-18, ADR-006 §9.1, point 7, as the
  ruling below limits it).
  **A caller's own dialect is kept as they wrote it**, gendered role words
  included. The maintainer's ruling, 2026-11-27: "If the user explicitly adds
  a gendered dialect, that's their prerogative, unfortunately, and we should
  not force them to a gender-free dialect without their permission. That does
  not mean ask for their permission, either - that just means don't overwrite
  a user's dialect." So `Dialect.validate` does not judge the words in a role
  term, substitution, wording or name; the Settings name dialog and the
  dialect editor take what is typed; `Dialect.fromJson` reads every entry as
  stored and `DialectLibraryController.load` keeps every name, so a dialect
  read and written again is unchanged; and the sync conflict review and the
  program editor show a dialect's name and words as written, with no prompt
  or warning. (This replaces an implementer's reading, under which a custom
  dialect refused gendered role terms and one saved earlier was repaired on
  read and renamed on load.) No gendered-word check runs on a
  dialect any more, so the maintainer's answer on "man" and "men" (2026-11-27:
  exempt them only in text marked as Danish, German or Dutch) has nothing to
  apply to here. The separate **Auto-convert all discouraged terms** setting
  is unchanged; it shows a role word of the active dialect as written (see
  [Canonicalization on input](#canonicalization-on-input-single-chokepoint)),
  and the entry editor does not flag one as discouraged, even when the
  dialect's own discouraged list (a preset copy keeps the default one) holds
  that word (`canonicalize`; the implementer's call, following the ruling).
  Everything a dialect can set is editable in Settings → Dialect:
  role terms, per-move substitutions, dancer-term substitutions, and the
  discouraged-terms list. Users may
  keep a custom dialect and switch instantly (e.g. per-gig) — this generalizes
  CC's binary "on the fly gendered↔gender-free switch". The active dialect
  (including a full custom one) is persisted as JSON.

  **One dialect library per dance form** (ADR-006 §9.1, Hudson 2026-11-18;
  storage chosen by Hudson on 2026-11-19). Each `DanceForm` has its own custom
  dialects and its own active dialect. Contra keeps the keys it always had
  (`custom_dialects`, `active_dialect_ref`, and the legacy `active_dialect`
  blob); English country dance and square use `custom_dialects_ecd` /
  `active_dialect_ref_ecd` and `custom_dialects_square` /
  `active_dialect_ref_square`. The presets are the same for every form.
  After the update that added them, the English and square libraries start
  empty, so those dances read in Larks/Robins until the caller chooses a
  dialect for that type or copies one: **Duplicate from another type…** in
  Settings → Dialect lists the other forms' custom dialects and copies the
  chosen one into the form shown, under its own name when that form has none
  of that name (so a program that names it applies it there too) and with
  every entry as written. That is the maintainer's ruling of 2026-11-26 on the
  pre-release audit, which rejected seeding the new libraries from contra's;
  listing only custom dialects, keeping the name and copying every entry are
  the implementer's calls.
  `DialectLibraries` holds one `DialectLibraryController` per form, and
  `DialectsByForm` carries the active dialect of each form; a dance renders in
  `DialectsByForm.wordingForDance(dance)`: its form's dialect (`forDance`),
  with each figure the dance borrows from another form (contra, English or
  square) named and worded by that form's dialect (`withBorrowedWording`, ADR-010
  §4.7), and the role terms, dancers and discouraged terms the dance's form's.
  `forForm`/`forDance` stay the dialect chosen for a form, which settings, the
  quick switch and a program's pick compare, and with which typed text is read
  and the dance editor's Move box names a figure; a borrowed figure's
  other-form name is shown, not read back from what is typed (implementer's
  call, ADR-010 §9 step 2). All the custom-dialect keys are
  whole-collection sync settings (conflicts go to review). Contra's library
  travels in the backup's `app.dialects` section and the other forms' as plain
  `app.settings` entries; older builds keep the unknown keys whole (ADR-004).
  The Glossary shows each form's built-in figures in that form's dialect, as
  the dialect editor's preview samples and each walkthrough snippet (by its
  figure's form) are. The user's own figures, combinations and terms are shown
  in the dialect of the form each was made for (its stored `form`, as
  `glossaryEntryDanceForm` reads it; contra's for one that names none or a form
  this build does not know) in the Glossary, the figure editors and detail, the
  Custom Figures screen, the program matrix's column and the sync-conflict
  sheet (#2294). A shorthand for one reads in its target's form's dialect,
  derived and never stored; with no target here it reads in contra's. A
  shorthand is matched in a dance of any form, so the warning that its token
  reads as a figure checks each form's own figures and dialect. The figure
  editor keeps one dialect for its fields, that of the form being edited, and
  shows every field again in the new form's dialect when the form changes. Some
  surfaces stay on contra's dialect: Settings (the defaults' figure lists and
  their links to a figure's own defaults, the card and matrix-column layouts,
  and the program templates' dance picker) and the parts of import review that
  name a plain shorthand or a term. Import review's check that a shared
  figure's name is taken follows the figure's own form, as the Glossary's does.
  The advanced search, in the dance list and in the program builder's picker,
  names each figure of your own in the dialect of its form, and finds it by
  that, through `userFigureSearchLabels`: two
  figures of different forms whose labels read alike are each followed by their
  form's name, as a move is when another form's move is named like one of the
  search's own. The moves in the same field still read in the search's
  dialect, contra's, whatever their form: the search has no form of its own
  yet, so an English or square move reads in contra's words there, and a figure
  of your own made for English does not. Typing the exact name of a figure that
  is followed by its form's name ("hey" against a contra and an English figure
  both called Hey) is no longer an exact match, so Enter takes the built-in move
  of that name. The reasons the dance picker gives for a
  suggestion ("Same ... beats as the previous dance") name a column through the
  same rule as the program matrix, `matrixColumnDialect`: a figure of your own,
  and an `ecd_` or `sq_` figure, read in the dialect of their own form, as the
  column does, except that where the program's dances are all of one form that
  borrows the figure, it reads in that form's `wordingFor` (ADR-010 §4.7). The picker has no
  matrix to say which dances use a figure, so it goes by the program's
  dances. A figure with no prefix (contra's) reads in contra's dialect when
  they are all contra, in English's or square's `wordingFor` when they are all
  of that form (its contra name, their role terms; that form's dialect alone for
  a figure the form has a counterpart for), and in contra's when they mix forms or there are none; in a
  program that mixes forms, its column may still read in the form of the
  dances using it where the reason reads in contra's. Program-wide
  text and the switch screen's names for the app's figure, which is always one
  of contra's, read in contra's dialect. Plain shorthands are matched against contra's figures only, and read
  in contra's dialect.
  Program-wide text (notes, set lists) is rendered in contra's dialect, while
  each dance in a program renders in its own form's (implementer's call; the
  alternative, rendering program text in the form of most of its dances, was
  rejected as unpredictable). The matrix names a figure's column in its
  figure's form's dialect (a figure every dance using it borrows reads in
  those dances' form's `wordingFor`: its home form's name, their role terms,
  ADR-010 §4.7), and a column of the user's own figure in the
  dialect of the form that figure was made for (not that of the dances using
  it; a free-text custom column reads in contra's), and shows each dance's
  formation details in that dance's dialect. A figure
  with no prefix is contra's, and a dance of another form can use it too
  (an English or square dance may keep a contra figure from an earlier
  import):
  its column reads in the dialect of the dances that use it when they are all
  of one form, and in contra's when forms mix; a column no dance uses (a
  baseline swing column) reads in the program's form when all its dances are
  of one form (implementer's call; the alternative, always contra's, would
  word a square-only program's columns unlike its rows).

  A program may also name its own dialect (`Program.dialectName`, issue #1554),
  which only that program's Perform view uses; the editor, summary and exports
  keep the active dialect, and the active dialect is never changed by it. The
  program stores only the dialect's **name**, resolved live in Perform
  (`resolveProgramDialect`, comparing names after `normalizeShareableText`): a
  name that no longer resolves — deleted, or not yet synced to this device —
  silently falls back to the active dialect. With a library per form, Perform
  looks the name up among the dialects of the form of the dance on screen, and a
  form with no dialect of that name uses its own active dialect; the presets
  share names across forms (implementer's call, ADR-006 §12.2 S3 left this open).
  A figure a dance borrows from another form still reads in that form's
  *active* dialect, with the role terms of the program's pick (the
  maintainer's decision of 13 December 2026, ADR-010 §9 step 2):
  `DialectsByForm.wordingWith` blends the pick with the active dialects, and
  the adjust sheet's `DialectsByForm` of the picks names the active dialects
  as its wording source.
  Because names are unique only within a form, a rename is carried to
  programs only while no other form still has a dialect of the old name;
  otherwise programs keep the old name, which that other form still answers
  to (implementer's call; recording the form beside the name was rejected as
  a persisted-format change). Delete never
  writes to programs.
  Rename does (amended 2026-10-29, @ibanner56's ruling on PRES-11/LIFE-11):
  `DialectLibraryController.rename` saves the library, then
  `ProgramRepository.renameDialect` gives every program naming the old dialect
  (trashed ones included, names compared after `normalizeShareableText`) the
  new name and a newer `updatedAt`. The library syncs as the `custom_dialects`
  setting and each program as a record, so another device receives the two
  independently, in either order, and ends on the new name. A program edited
  on another device before it receives the rename is an ordinary record
  conflict, and the loser keeps the old name, which reads as unavailable. Saving
  an editor opened on an existing dialect goes through
  `DialectLibraryController.updateTerms`, which replaces by name and writes
  nothing when no custom dialect has that name any more (renamed or deleted
  while the editor was open), so a stale editor can neither add a second dialect
  nor revive a deleted one; the screen says the changes were not saved. A
  dialect has no id, so a deleted name that a new dialect has since taken cannot
  be told apart from the original.

  Every explicit quick-switch selection inside Perform is session-local,
  for both a single dance and a program, regardless of whether the program
  has a name or that name resolves. Program Perform keeps a separate selected
  name per `DanceForm`; returning to a form restores its valid selection.
  Text and break slots keep the Contra fallback. Names are resolved live:
  a missing session selection falls back to the program's named dialect for
  that form, then its active app dialect. Neither app defaults nor
  `Program.dialectName` is written, and a new Perform screen starts fresh.
  Borrowed figures still take their home form's *active* wording, not its
  temporary session pick. The checked menu shows a wrapping, non-selectable
  form heading and "This performance only"; its accessible trigger also
  names the current selection, form and scope. The ordinary quick-switch
  outside Perform still changes the active app dialect.

  **Choreographer exception: larks and robins only.** Rachel ("Rae") Fifer has
  asked the dance community at large that her dances only ever be called with
  the role terms "larks" and "robins". This is the one place the reader's
  dialect does not win. `dialectForDance` (`dialect/author_role_terms.dart`)
  takes the reader's dialect for the dance's form
  (`DialectsByForm.wordingForDance`)
  and the dance's title and author names, and when `requiresLarksRobins` and
  the reader's role terms are not already lark and robin (`overridesRoleTerms`)
  returns a copy with `lark`/`robin` role terms. That copy also
  drops the reader's single-dancer substitutions (`onesRole1` …, which usually
  spell a role) and stops flagging lark and robin as discouraged. A caller's
  own dialect may hold a gendered word (ADR-006 §9.1, point 7), so on her
  dances it also drops each move substitution, move wording and wording
  branch that holds a gendered role word, and that move reads in the app's
  default wording: a caller's "ladies chain" reads as the default chain. The
  maintainer decided this (question 35 of the pre-release audit's decision
  sheet, 2026-11-27); every other move substitution and wording stays the
  reader's, and the stored dialect is never changed. Its words are the app's
  own former list of gendered role words (gent, gents, gentleman, gentlemen,
  man, men, lady, ladies, woman, women), restored privately in
  `author_role_terms.dart` from the file #2570 removed; that choice, and
  keeping the list's rule that "man" and "men" in a sentence are everyday
  words in German, Danish and Dutch, were the audit's lead session's call,
  not the maintainer's. The cost of that rule: an English wording whose only
  role word is "man" or "men" is kept. Even when the reader's role terms
  already say lark and robin, so the roles need no change, these wordings
  are still dropped, in a copy that changes nothing else; so a copy alone does
  not mean the role terms were set aside, and the dance page asks
  `overridesRoleTerms` before it shows its note. Two limits, the implementer's
  calls: it covers dialect entries only, so a figure of the caller's own whose
  dropped dialect name or wording falls back to that figure's own definition
  shows the definition's words, gendered or not; and the dance editor parses
  typed figures through the same dialect, so on her dances a caller's own
  gendered move name that no built-in alias covers is not recognised when
  typed and stays unparsed text (giving the parser the reader's unfiltered
  dialect would mean threading a second dialect through the editor form).
  A dance requires it when any
  author credit holds the words Fifer and Rachel or Rae, in any order, so
  "Fifer, Rachel" and "Rachel Fifer (2019)" count. An author name that holds
  a joint credit ("Bob Smith & Rae Fifer", split at `&`, `+`, `/`, `;`, "and",
  "with", and into comma pieces, where a one-word piece is a family name put
  first and takes the next piece as its given names) is read one person at a
  time, so neither "Bob Fifer & Rachel Smith" nor "Bob Fifer, Rachel" does,
  while "Bob Smith, Fifer, Rachel" does (pre-release audit finding A1-03; the
  split is the implementer's call, over matching the words of the whole name,
  which would catch that pair). An initial alone ("R. Fifer") does not count.
  "Renewed Joy" and "If I Was Dead and It Wouldn't Go To Waste" also require it
  when no author is named (none, or only Unknown/Traditional), so a dance
  imported without its author is still caught. The request that added this
  rule named those two dances and said she would probably prefer the rule to
  cover all her dances, so it does. The rest was decided while implementing it,
  not by the request: the title fallback, keeping the reader's move wording
  (rather than switching the whole dialect to the Larks/Robins preset, which
  would discard choices that have nothing to do with roles), and dropping
  single-dancer substitutions (which would otherwise leak a role word such as
  "first gent").

  Every surface that shows one dance resolves its dialect through
  `dialectForDance`: the dance page (which notes the override when it sets the
  reader's role terms aside, `overridesRoleTerms`), the editor (whose controller
  resolves its form's dialect through it, and converts its drafts as the
  title or authors start or stop requiring it), Perform (single dance and
  each program slot), the Collection list tile, the program summary row, the
  program editor's slot row and its matrix's formation column (on screen and
  in the PDF), the import review preview, and every export
  built on `DanceCardContent`, which carries the dialect it rendered in
  (`DanceCardContent.dialect`) for its consumers' figure rendering. Program-level
  text keeps the reader's dialect: slot notes (Perform renders a slot's caller
  note in the reader's dialect beside the dance's own, `PerformCard.
  callerNoteDialect`), and the program matrix's column labels, which span
  several dances (each in the reader's dialect for its figure's form, or,
  for a figure every dance using it borrows, in those dances' form's
  `DialectsByForm.wordingFor`, ADR-010 §4.7). The sync-conflict comparison
  renders each field without the dance's authors, so it also keeps the
  reader's dialect (a dance's in `wordingFor` of its form).
  Storage is unaffected: the dance stays canonical.

## Conditional wording

A wording template, a dialect's move wording (`moveWordings`,
`moveWordingBranches`, and its wording for a figure of your own) or a figure
of your own's own template (#1023), may word its line differently in some
cases with a **conditional group**:

```text
[if who is neighbors then neighbor swing else if who is in (partners, shadows) then {who} swing else {who} swing]
```

`wording_conditions.dart` holds the language: its reader, the stored form,
rendering, and the issues a caller is shown.

**The language.** These choices were made by Isaac (maintainer) in the design
session for this change; the PR that adds it lists each one as he made it.

- A group is `[if` *condition* `then` *wording*, any number of `else if`
  *condition* `then` *wording*, and at most one `else` *wording*, then `]`. A
  `[…]` that does not start with `if` keeps its meaning (left out when its slots
  are empty). The wording of the first condition that holds is shown; with none
  and no `else`, nothing.
- A test is a *name* (a switch is on, or a detail is filled in), or a name
  followed by `is` and one of: a value, `not` a value, `in (`values`)`,
  `not in (`values`)`, `empty`, `not empty`, `more than`, `less than`,
  `at least` or `at most` and a number. `not` negates; `and` and `or` join, and
  mixing them needs parentheses.
- Only `is not` negates `is`; `isn't` is refused with a message offering
  `is not`.
- A name is anything the template could use as a slot, computed ones included:
  a figure of your own's opposites (`otherWho`), and a move's other slots (a
  long wave's `subject`), as well as a move's parameters its templates do not
  show as slots (the long wave's `in` and `out`).
- **Reserved words.** A parameter of a figure of your own may not be named
  `if`, `then`, `else`, `not`, `and`, `or` or `is` (`wordingReservedWords`,
  ignoring case), the words that can stand where a name does. The other words
  (`in`, `empty`, `more`, `than`, `at`, `least`, `most`) are read only after
  `is`, so a parameter may be named any of them, and no built-in parameter or
  slot needs renaming (`wording_conditions_test.dart` sweeps the taxonomy). A
  stored figure with a parameter named a reserved word reads as **Needs
  repair** and is repaired by renaming it: Custom Figures had only just
  shipped, and Isaac judged that acceptable (same session, same PR).
- Error messages are part of the language, not decoration: each one says what is
  wrong, quotes the words it is about, and how to fix it, often with the
  corrected words (`wording_issue_labels.dart`, one message per
  `WordingIssueCode`; the standard is a caller fixing a condition from the
  message alone).

**Implementer's choices** (decided in the change, with the alternative):

- **Words are read by where they stand.** A name only where a test starts, an
  operator only after `is`, a value only where one is due, matched against the
  values that name has (`WordingVocabulary`); `is in` is the operator only
  before `(`, so `direction is in` compares with the direction "in". Every
  reading is tried, and a condition with two is refused, naming both in a form
  that has one (`style is rock and roll`, with choices "rock" and "rock and
  roll" and a switch `roll`). The rejected alternative, longest match wins,
  would choose silently.
- **A value is written in the words shown**: a role in the dialect's term
  (singular or plural), a dancer in its substitution or plain name, a choice by
  its label, a built-in value by its plain name ("right diagonal") or its
  rendered word; numbers as digits, and a turn as `1.5`, `1½`, `once` or
  `twice`. The words are English, as rendered dances are; localizing them is not
  part of this change.
- **`is empty` always means no value**, never a choice labelled "empty"; a
  warning says so and offers `is in (empty)`. Free text and text-only slots are
  tested only for being filled in; a switch only bare or with `not`;
  `is not more than` is refused for `is at most`.
- **Stored by meaning.** The stored form holds each condition in a `{?…}`
  marker, its values as tokens and choice ids:
  `[{?if who is in ('neighbors', 'nextNeighbors')}…{?else}…]`. Renaming a role,
  a dancer word or a choice never changes what a stored condition tests, and the
  editor shows it in the current words (`wordingForEditing`). A template with no
  condition is stored exactly as typed. A figure of your own's literal words are
  canonicalized around the markers (`mapUserFigureTemplateText` keeps them as
  written).
- **The 512 cap is on the stored form.** A stored condition can be longer
  than its words, but raising the cap was rejected: a build before
  conditions truncates a longer template on reading a dialect, and would sync
  the broken copy back. The editors refuse, with a message, a template that is
  too long once stored; they never cut one short. Typed text longer than any
  template within the cap can show (`wordingTypedLimit`, from the longest
  word a value has) is refused before it is read, with its own message, which
  bounds how long reading any text a caller can type takes.
- **Older builds fall back.** A build before conditions refuses a brace holding
  anything but a slot name, so it reads a stored condition as a malformed
  template: a dialect wording falls back to the normal wording, and a figure of
  your own reads as needing repair while dances show their stored lines. Gating
  the data behind a sync capability (§6.15 of the sync spec) was rejected for
  the beta, as #1899 was.
- **Fit is checked where it is used.** A stored condition testing a name the
  move or figure lacks, a value it does not have, or in a way its kind does not
  take (`wordingConditionsFit`) makes a dialect wording unused, as an unknown
  slot does, and a figure of your own's definition invalid
  (`UserFigureIssueCodes.badCondition`).
- **Shown so it reads back the same.** The editors show a stored condition in
  its plain words only when reading them back gives the same condition
  (`readableWordingCondition`); otherwise explicitly, a value of several
  words or one spelled like an operator in `is in (…)` and each test of a
  chain in parentheses. A list of one value is stored as the value, so
  `is in (x)` and `is x` keep the same stored form.
- **What isn't edited isn't read again.** An editor keeps a wording left as it
  showed it in its stored form, while its conditions still fit what it may
  test: one for a figure not on this device, or one saved before conditions
  whose brackets start with "if" (which now reads as a condition), saves
  untouched. Shown, such brackets start with an empty `[]`, which renders as
  nothing and keeps "if" as a word, so an edit keeps their meaning too; an
  imported branch's "else" shows as `[else]`, and an else branch starting with
  "if" starts with `[]`, for the same reason. These add a few characters to
  the stored form once the wording is edited, so one at the 512 cap may need
  shortening then. Brackets or parentheses nested deeper than
  `maxWordingNesting` (64), counted through any brace that isn't a slot, and
  `not`s negating one another deeper than that, are refused, each with a
  message of its own: the reader never needs more stack than that depth.
  Renaming or swapping role or dancer words in the dialect editor, or a
  choice's label in a figure's editor, shows each wording again in the new
  words from what it last read as, so it keeps its meaning. A condition names
  a parameter by its name, so renaming the parameter, or removing a choice it
  tests, leaves the wording as typed, and the editor reports what it no longer
  has; a wording that didn't read when the words changed stays as typed, and
  is read in the new words.
- **Warnings, not errors**, for wording that saves but likely not as meant:
  `else` after "everyone" and its kin (the words "everyone else" go in their own
  `[…]`, where `else` is ordinary wording), `otherwise` or `elif` in a branch,
  and the `is empty` rule above.

## Rendering pipeline (pure functions, golden-tested)

```
Figure ──renderTemplate──▶ canonical text ──dialect subst──▶ display text
free text (notes/custom) ──term regex (case-preserving)──▶ display text
```

- Substitution covers: role terms, move display names, dancer terms
  (positional/relational sets and single-dancer identities alike), and terms
  inside free text (notes, hooks, unrecognized figures) via compiled word-boundary
  regex with case preservation.
- Per-dance wording overrides use the same dialect substitution, but do not
  enter the canonical rendering or any search/deduplication identity.
- Display wording precedence is per-dance wording override, then the active
  dialect's move template, then the existing renderer output. Move templates
  replace the display line; summary modifiers are not appended to a templated
  line.
- A use of a figure of your own (#1023) renders from its definition's
  template: its slots are filled first, in one pass that never rescans a
  value, so an argument cannot inject a slot; the assembled line, arguments and
  labels included, is then rendered in the dialect as free text, which never
  reads a `{…}` or `[…]`, so a dialect's role word cannot add one either. The
  canonical render does the same in the canonical dialect. Without the
  definition, the use shows its stored line as any unrecognized figure does.
  Outside the canonical render, a dialect's `moves` and `moveWordings` entries
  under `userFigure:<id>` stand in for the figure's name and template
  (`dialectUserFigureName`, `dialectUserFigureWording`; plan C8): keys older
  builds keep, as they keep every key. A wording that is not a valid template,
  or that uses a slot the figure lacks, is not used; nor is a name holding
  `%S`, which has no side to fill. The canonical render never reads them, so
  stored lines and the index stay the figure's own. Deleting the figure drops
  its entries from every dialect (plan C9).
- A figure of your own may also hold `gerundTemplate` in its definition
  (#2996): its wording as a `modifier`'s child, over the same slots as
  `template`. A dialect's `gerund:userFigure:<id>` goes before it, and a dialect
  that words the figure (`userFigure:<id>` in `moveWordings`) sets it aside: it
  was written to go with the wording the dialect replaced (the agent's call). A
  copy of the figure's own `template` there replaces nothing, so it doesn't.
  One that doesn't read, or uses a slot the figure lacks, is not used and never
  makes the figure unreadable; the editor refuses to save one. It is not part
  of the canonical render, so stored lines and the index never change with it.
- Search always runs against canonical text/structures → dialect never affects
  results (dialect-agnostic search for free).
- Print and text exports render each dance in the active dialect of its form
  (`wordingForDance`, with the larks and robins some choreographers ask for,
  `dialectForDance`), whatever the dance page's Canonical switch says, and do
  not name the dialect.

## Canonicalization on input (single chokepoint)

ContraDB's `DialectReverser` ran only on some code paths (pitfall #7). Here,
**figure-bearing free text passes through one `canonicalize(text, dialect)`
function** before persistence: it maps the user's role words and known role
synonyms back to canonical role tokens, and flags other terms. Legacy move words
(gypsy → shoulder round) are rewritten by `scrubFigureText`, in imported text
and in a figure line typed as free text, and by `canonicalizeGlossaryText`, in
glossary text. The editor marks terms inline ("lingo line" underlining: recognized
terms underlined, discouraged terms struck through, unknown terms plain).
Free-text figure entry parses the typed line as written first and canonicalises
against the active dialect only when that reading does not account for the
whole line: on a parse miss, or (since #2121) when it found a move only by
leaving a note or an unread part, as `half poussette - leads pull neighbor back
then left` did. In the second case the role-word reading is taken only if it
reads the whole line. So a dialect term that is also a move word (`lead` in
"ones lead down the hall") keeps parsing as the move, and a line read as typed
keeps that reading unless the role words account for all of it. After that it
reads the built-in discouraged role terms by their meaning,
as user-glossary text is read (`canonicalizeGlossaryText`): `ravens chain` is a
`role2s` chain, unless the active dialect's own role word is or holds the term,
which keeps the dialect's meaning. Only when every parse misses is the line
looked up as a move's name (#1826, `imports/typed_figure_names.dart`):
taxonomy display names, then alias names, then a few caller phrasings, then the
active dialect's own move names, so a dialect name that is another move's
taxonomy name does not shadow that move. Punctuation at the end of the line
(`hey.`) is ignored. A name read whole wins; failing that, a dancer word
(`ones`, `twos`, `partner(s)`, `neighbor(s)`, `everyone`, `role1s`, `role2s`)
followed by a name reads as the move with that `who` (#1857, `ones arch and dive`;
`neighbor pass by` is read by the import grammar since #2591).
Since #2121 the dancer may be any the figure display names before a move
(`_dancerPhrases`): `shadow(s)`, `centers`, `opposites`, `same roles`, the
corners, `first`/`second` before a role word, and the neighbour, partner and
shadow series (`prev neighbor`, `second neighbor`, `third partners`, `second
shadow`), so
`third corners gate` reads back. Only a move with a `who` param takes one; for
any other (`hey` names its dancers in `pass1`) or an unknown word the line
stays custom. Role words (`ravens mad robin`) are not in that list: the dancer
lookup also runs on the retries' text above, so they keep the meaning the
dialect gives them. After those, a courtesy turn naming a second dancer in the
display's wording (`partner courtesy turn larks`) is read with that dancer as
`whom` (#2121, `readDisplayedCourtesyTurnWithWhom`), and then a few other lines
in the display's own wording: trade the wave, forward and back, starburst and
hey for three. The import
grammars do not use these readings, except that a side of a meanwhile or of a
`while` line which they leave custom may be read as a displayed forward and back
(`parseMeanwhileSide`), and that Dance Organiser's import reads each clause as
typed entry does. An imported line still leaves a courtesy turn's `whom` out
unless a source states it (the maintainer's decision, recorded in #2121). A
Dance Organiser line that names the dancer (`partner courtesy turn larks`) states
it, so that import records the larks (the maintainer's decision, 2026-12-22).

**Role words that are also move words.** The chokepoint does not rewrite every
role term it finds (`RoleCanonicalizer`, `dialect/role_canonicalizer.dart`).
Each occurrence is classified first, from the figure grammar's own vocabulary
(`taxonomy/dance_vocabulary.dart`) and the taxonomy's move names:

1. A role word inside a multi-word move name or search keyword — today only
   "mad robin(s)" — names the move, in every dialect (`robin` is a legacy
   synonym, so this applies under Larks/Robins too). It is not rewritten to a
   role; the move name is stored in lowercase and single-spaced ("Mad Robin"
   is stored as `mad robin`), the same bytes the import scrub stores, so typed
   and imported text deduplicate (maintainer choice B, 2026-10-06; this
   reverses the earlier editor rule, #1678, that kept it as typed).
   A ratchet test fails if the taxonomy gains another role-bearing name until
   it is classified as a move name or as a name whose role word is the dancer.
   A custom dialect's own move substitutions are display wording, not move
   names, and are not shielded: a role word in one ("robins chain") comes from
   the dialect's expansion, so a no-edit save keeps the stored role token.
2. The calling verbs that are also role terms, "lead" and "follow"
   (`roleHomographVerbs`), are decided from their neighbours in the same
   clause. The plural ("Leads chain") and a form after a determiner ("the
   lead", "second follow") are roles. A form after an auxiliary ("to lead"),
   or followed by a direction, object or dancer word ("lead down", "follow
   your partner"), is a verb and kept. Anything else is a role. A dancer word
   in front is not verb evidence, because the renderer itself writes the
   `twosRole2` dancer as "twos follow". Neighbours are read across any Unicode
   whitespace and the editor's `*bold*` and `_underline_` markers.
3. Every other role term is rewritten as before.

This applies wherever the chokepoint runs: figure notes, unrecognized figure text,
the import scrub, free-text entry's retry, search queries and the editor's
lingo underline. Notes stored by earlier versions are not repaired
(maintainer decision, 2026-10-06): a note stored as `mad role2` still reads
"mad follow" under Leads/Follows until it is edited, and one stored as
`Ones role1 down the hall` is corrected the next time it is saved under
Leads/Follows. The chokepoint is an input-side transform only; Device Sync
admission never re-runs it, so changing it needs no sync wire-version bump.

The chokepoint is deliberately **not** applied to long-form hand-typed prose.
`canonicalize` is a word-boundary substitution over an always-on synonym set
that includes ordinary English words and proper nouns — `man`, `men`, `woman`,
`women`, `lady`, `ladies`, `gent(s)`, `lark(s)`, `robin(s)`. Over a figure line
those are reliably roles; over a caller's prose they are not. Applied to prose
it rewrote dance titles, tune names and people's names: `Lady of the Lake`
became `role2 of the Lake` and re-rendered as "robin of the Lake"; `Robin
Hayden` became `role2 Hayden`; `The ladies room` became `The role2s room`. The
rewrite is in-place and the substitution also discards the caller's
capitalisation, so the original text is not recoverable. Prose is therefore
stored exactly as typed (issue #613).

Where the chokepoint IS wired:

- **Imports** canonicalize incoming **figure text** — the `custom` figure text
  and figure notes built by the free-text adapters — through `scrubFigureText`,
  which calls `canonicalizeText(…, Dialect.canonical)` so the always-on legacy
  synonyms resolve roles. Imported **dance-level prose** (`hook`,
  `callingNotes`, `walkthrough`) is only sanitized (`sanitizeImportedText`),
  never canonicalized, matching how hand-typed prose is stored.
- **Figure notes** (`Figure.note`) are canonicalized against the caller's
  **active** dialect in the dance editor's save path (`buildDance`), and
  rendered back via `renderFreeText` on load and at every display site
  (detail, perform, PDF/text export). A note carries modifiers and clarifiers
  for the figure beside it, so its language must stay consistent with the
  figure — and importers already store note text canonically through
  `scrubFigureText` (issue #715).
- **Unrecognized figure text** (`params['text']` of a `custom` figure) typed in the
  dance editor goes through the same active-dialect chokepoint as figure notes
  when the dance is saved (`FigureDraft._canonicalParams`, called from
  `buildDance`), and is rendered back via `renderFreeText`. Move words that
  are also role terms are not rewritten to roles, as above: a verb "lead" is
  kept as typed and "mad robin" is stored in lowercase. Other role words are
  substituted and lose their capitalisation, so
  "Larks chain wide" is stored as `role1s chain wide` and reads back as
  "larks chain wide".
  This is deliberate (maintainer decision, 2026-10-06, post-audit finding
  parser-2): imports already store role words lowercase, and preserving case
  (`Role1s`) would give the same words different canonical bytes and split
  the line-level dedupe identity (`figureCanonicalKey` in `figure_diff.dart`)
  between a typed figure and the identical imported one. The same identity
  holds for the move name: an all-caps "MAD ROBIN, LADIES IN" stores
  `mad robin, role2s IN` from the editor and from an import alike
  (maintainer decisions D6 and B, 2026-10-06).
- **Hand-typed dance prose** — `hook`, `callingNotes`, `walkthrough` — is
  stored **verbatim, exactly as typed**, in whatever dialect the caller uses.
  It is not canonicalized on save and not rewritten on load. Display sites
  still route it through `renderFreeText`, which is a no-op for text holding no
  canonical role tokens.
- **Search** canonicalizes the query at the compiler boundary, and Omni also
  matches the query as typed against the verbatim columns (title, authors,
  sources, custom values, hook, notes). Because prose is stored verbatim, a
  role term typed into prose ("ladies chain") is found by its own spelling,
  while a Larks/Robins reader searching "Robins" still reaches canonical
  `role2s` figures through the canonical branch. The caller's prose is never
  rewritten. The scoped Title/Author/Figure searches are unchanged.

> Intentionally not wired: **program-level prose** (`Program.notes`, free-text
> `ProgramSlot.text`) is stored and displayed verbatim — it is not
> canonicalized. This text is predominantly logistical (venue notes, set
> breaks, potluck/sound-check reminders) rather than role-bearing
> choreography, and since `canonicalizeText` is roles-only and leaves non-role
> text unchanged (byte-for-byte identical), wiring the chokepoint here would be
> a no-op for the overwhelming majority of program prose. Tracked as issue #665,
> closed as not planned.

**User-glossary text (#709).** Text the user writes into their own glossary — a
custom compound's name, definition, description, keywords and notes, and their
notes on shipped figures, and a new figure's (#1023) wording template, choice
and flag labels and text defaults — has its own variant of the chokepoint,
`canonicalizeGlossaryText` (`dialect/canonicalize.dart`). It is
`canonicalizeText` plus two rules, and `canonicalizeText` itself is unchanged:

- The built-in discouraged terms are stored canonically: `ladies` → `role2s`,
  `gents'` → `role1s'`, `gypsy` → `shoulder round`. The table is the one the
  renderer displays them from (`dialect/discouraged_terms.dart`), so a stored
  term reads back as the renderer would show the term itself; it is that
  built-in table, not the dialect's own editable discouraged list, because
  display uses the same table. One exception: a role word of the active
  dialect that is one of the table's terms, or holds one as a word, keeps the
  dialect's meaning. In a custom dialect whose role1 is "Raven", "ravens" is
  stored as `role1s`, not the table's `role2s`; in one whose role1 is "Lady
  Bird", "lady birds" is `role1s` while "lady" alone is still `role2`. The
  renderer's **Auto-convert all discouraged terms** display makes the same
  exception: it shows such a word as written rather than as the table's role
  (fixed after #709; it used to show a "ravens" typed into a dance's text as
  that dialect's role2). A stored possessive
  also keeps the canonical token's spelling (`role1s'`), so where a dialect's
  plural does not end in "s" it reads back as, say, "Leaderfolk'" where the
  display path writes "Leaderfolk's", as any stored possessive role token
  does. These are the implementer's choices.
- Under a dialect whose roles are "lead"/"follow", the plural form directly
  after a singular subject in the same clause is the verb, not the plural
  role: "The robin follows the lark across" stores `The role2 follows the
  role1 across`. A singular subject is:
  - a singular role term or token;
  - a pronoun that is only ever a subject: it, he, she, who, whoever, and
    everyone, someone, anyone, nobody and their "-body" forms ("It leads into
    a swing", "Everyone follows the leader");
  - "this", "that" or "which" **when a direction, an object or a dancer word
    comes next** ("a call that follows the balance"); otherwise they are a
    conjunction or a determiner and the roles after them are plural ("Make
    sure that leads cross first" stores `role1s`);
  - a dancer noun after a determiner ("your partner leads");
  - any other singular noun after a determiner, with the same condition on the
    next word ("The caller follows the music", "The line leads down the
    hall").

  A bare noun ("swing partner follows cross", "swing caller follows the
  music") is not a subject, so there `follows` is the role. "leads cross +
  follows loop" still stores `role1s cross + role2s loop`.

  **Who decided.** Only the exception for a singular role term is recorded as
  decided (the maintainer, 2026-10-14, per the comment on
  `canonicalizeGlossaryText`). Everything else here is the implementer's
  choice, not a recorded maintainer decision: the dancer nouns, the pronouns,
  the open-noun rule and its lookahead.

  **Why the open-noun rule is narrow.** "determiner + word + leads" is also a
  plural role whenever the word is an adjective, a count or a quantity. So
  the word before the verb must not:
  - end in "s" ("the ones leads down", "the class follows" stay roles);
  - be a role term, a count ("the two leads down the hall") or a quantity
    ("several"), a determiner other than an ordinal ("the other leads down"),
    an auxiliary ("to", "not", "will") or a verb complement ("up", "down",
    "all", a dancer word), or a single letter;

  and the word after the verb must be a direction, an object or a dancer word
  **and not a role term** ("the new leads follow the ones" and "the inside
  leads, follows outside" stay roles). A hyphen before it counts as a space
  ("leads-up").

  **Known limitations.** In each of these the plural form is stored as the
  plural role (`role1s`, `role2s`), as it was before the rule, though a reader
  would take it for the verb:
  - a subject followed by nothing, a comma or a non-complement word ("The set
    follows.", "The set follows, then leads cross");
  - a modifier between the determiner and the noun ("The opening figure leads
    into a swing", "The new caller leads down the hall", "The whole set
    follows the music"): the noun must be the word right after the determiner;
  - a hyphenated noun ("the call-out leads down the hall"), a noun ending in
    "s" ("the class follows the music"), "the other follows", "no one
    follows", and "what follows" or "whatever follows";
  - a subject that the built-in discouraged-term table rewrites first: "the
    gypsy follows the ones" is stored `the shoulder round role2s the ones`,
    because the rewrite runs before the verb is decided;
  - "that", "this" and "which" followed by a complement are read as the
    subject even where a conjunction and a plural role is meant: "Note that
    follows the balance", "Make sure that follows your partner", "Remember
    that leads the way", "Ensure that follows them" and "Do this follows the
    music" are stored with the literal verb. The two readings are the same
    words and the next word cannot tell them apart, so the lookahead is a
    compromise: "Make sure that leads cross first" is the plural role and "a
    call that follows the balance" the verb. When the next word is not a
    complement the role wins even for a real subject ("This follows
    established practice" is stored `This role2s established practice`);
  - the render round trip, which can also turn a plural role into the verb.
    Glossary text is stored in canonical form, shown through the active
    dialect, and a no-edit save stores what was shown, so the decision is made
    again on the shown text. "the active larks down the hall" typed under
    Larks/Robins is stored `the active role1s down the hall`, shown under
    Leads/Follows as "the active leads down the hall", and a re-save there
    keeps `leads` as a literal word. The tests pin
    `canonicalize(canonicalize(x))`, not `canonicalize(render(canonicalize(x)))`.
    The drift is accepted: closing it needs the renderer to mark which role
    word it wrote.

  Rejected: reading any word after a determiner as the subject (it stores "the
  new leads" as the verb and survives every pre-existing test); a longer
  closed list of nouns (it cannot name "caller", "line" or "set", and glossary
  prose has no closed vocabulary); no lookahead (it makes every "determiner +
  adjective + leads" a verb); and a lookahead-free "that", "this" and "which"
  (it stores "Make sure that leads cross first" with a literal `leads`).

Every one of those fields is canonicalized, the prose ones included. That
takes on, for this text only, the proper-noun risk that keeps hand-typed prose
verbatim (#613): the maintainer accepted it (recorded in #709's consolidated
spec), because glossary text describes figures and is read back through the
active dialect like a figure note.

The Glossary's custom-figure editor and its notes on built-in figures save
through it, against the active dialect, and render the stored text back with
`renderFreeText`.

One field of a custom compound does not: a note on one of its parts is a
figure note, and is stored with `canonicalizeText`, as the dance editor stores
a dance's figure notes. Expanding the compound copies the note into a dance,
where every later save of that dance runs it through `canonicalizeText` again;
stored with the glossary variant, a note such as "The follow leads across"
under Leads/Follows would be stored `The role2 leads across` and then turned
into `The role2 role1s across` by that later save. The implementer chose
this; the rejected alternative was the glossary variant for every field.

Edge rules:
- Round-trip safety: `canonicalizeText(render(x)) == x` for the four role
  tokens, tested over preset and custom role words
  (`canonicalize_test.dart`).
- Collisions (user maps two canonical terms to one word) are rejected at
  dialect-edit time, since they'd make reversal ambiguous.
- Canonicalization is conservative: unknown phrases are stored as typed; only
  exact role words and synonyms are rewritten.
- Migration: a schema-v17 step once canonicalized existing prose in place. It
  was reverted before any release contained it (see above), so no database in
  the wild was rewritten. v17 stayed a no-op step, so v18+ kept their
  numbering, until the steps below the schema floor were retired.

## Scope of substitution

| Surface | Dialect applied? |
|---|---|
| Dance card, editor previews, performance mode | ✅ |
| Free text: unrecognized figures, figure notes | ✅ (canonical on save, rendered on read) |
| User-glossary text: custom compounds, notes on built-in figures | ✅ (glossary variant on save, rendered on read; #709) |
| Figure notes inside a custom compound's parts | ✅ (`canonicalizeText` on save, as a dance's figure notes; #709) |
| A figure of your own's wording template, choice and flag labels, text defaults | ✅ glossary variant on save, the template's literal text only (slots kept as written); rendered on read (#1023) |
| A use's text arguments | ✅ rendered on read (#1023) |
| Hand-typed prose: hooks, calling notes, walkthrough | ❌ verbatim (intentional; #613) |
| Per-dance figure wording override | ✅ display-only; canonical identity unchanged |
| Program notes / free-text slots | ❌ verbatim (intentional; #665 not planned) |
| Search input | canonicalized before matching |
| Stored data, snapshots, JSON export (canonical mode) | ❌ canonical |
| Print/share | ✅ active dialect |

## A11y note

Screen-reader strings use the same dialect output (the caller's own vocabulary
is their clearest language), with abbreviations expanded (per accessibility
baseline).
