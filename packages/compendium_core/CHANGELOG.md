<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->
# Changelog

All notable changes to the Compendium Core are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Version headings are the `packages/compendium_core/pubspec.yaml` version at the
time of the release, written as a bare `major.minor.patch` with no `v` and no
prerelease suffix — the same convention `app/CHANGELOG.md` uses.

**This version is not pinned to the release tag, and drifts from the app's.**
The core is bumped only when it has unreleased changes, so a release that
touches only the app leaves it untouched, and one core version can span several
tags. See [Cutting a release](../../docs/dev/releasing.md#cutting-a-release).

Headings from `## [0.1.0-beta.9]` down are historical: they predate this
convention and are keyed to the release *tag* the change shipped with, not to a
core version. They are left that way deliberately — do not renumber them.

## [Unreleased]

## [1.0.1] - 2026-12-27

### Added

- Add `FigureRenderer.isStartingMoveWording` and `FigureRenderer.withoutStartingMoveWordings`, which tell and drop a dialect's move wordings still as the editor started them.
- The settings registry classifies `repeated_dance_handling`, the Repeated dances choice, as device-local: backups carry it and Device Sync does not.

### Fixed

- `FigureRenderer` reads a dialect's move wording that is exactly the text the editor starts it from as no wording, so summaries keep the words they add and a modifier's child keeps its own form.
- Applying a synced record overlays key by key only through a container of the wire mapping (`overlaySyncBody`). A field that is one value and holds an object, such as a setting's `value`, replaces the stored one instead of keeping the keys the other device removed.

## [1.0.0] - 2026-12-21

### Added

- The settings registry classifies `check_choreography`, the Experimental Check choreography switch, as a shareable preference.
- Classify the dance_details_side_panel settings key as a shareable preference (`_preference`: non-personal, app user, shareable) in the settings privacy registry, so Device Sync carries it.
- `barRangeAt`: the bars a figure spans, numbered within the phrase it starts in and counted on past its end, or null where no range is exact.
- Taxonomy v41: `zig_zag.places` (1–5, default 1) and `zig_zag.destination` (dancer set, default unspecified), shown on screen but not in canonical text. `ParamSpec.maxPlaces` lets a places param set a maximum below 10.
- Taxonomy v41: `roll_away.where` (`across`, `along`, `diagonally`, default `unspecified`), which reaches canonical text only when stated. The display renders the half-sashay or stay-put clause; the free-text, ContraDB and Caller's Box readers read them.
- Taxonomy v41: `star_promenade` gains `center` and `centerHand`, both defaulting to unspecified and stored only while stated; `who` admits unspecified.
- Contra taxonomy v41: forward_and_back.formation gains the value `custom`, whose words are the new text param `formationText`, read and stored only while the formation is `custom`.
- Contra taxonomy v41: `balance` gains `formation` and `formationText`; `balance_the_ring` becomes a listed alias of `balance` pinned to `who: everyone, formation: ring, hand: unspecified`. ECD taxonomy v2: `ecd_balance` gains the same params; `ecd_balance_ring` becomes a listed alias pinned to `who: [everyone], formation: ring` and an unstated `hand` and `where`.
- An inverse-pair alias may pin more than one param.
- ECD taxonomy v2: `ecd_shoulder_round.shoulder` takes `mirror` (`mirrorSide`) and `ecd_turn_single.shoulder` takes `towardPartner` and `awayFromPartner` (`ecdTowardPartner`, `ecdAwayFromPartner`). ECD's mirror has no `center`: it is listed in `ecdMirrorSideParams`, apart from contra's `mirrorSideParams`; `readsAsMirror` and `mirrorSideParamOf` cover both forms. The ECD parser reads `mirror` before a shoulder round, two clauses giving the two roles opposite shoulders after one (kept as its note, in the line's words), and a turn single toward or away from partner (or each other, for partners or one couple). Toward and away from the partner are each other's opposite (`ParamOpposites`).
- Contra taxonomy v41: `mirror` joins the side param of `allemande`, `do_si_do`, `pass_through`, `shoulder_round`, `mad_robin` and `pull_by`, and each gains a `center` param naming the pair that splits the other; the split pair is derived with `invertPairDancerSet`. Canonical text is unchanged for every figure that is not mirrored.
- Contra taxonomy v41: `contra_corners` gains `fraction` (`contraCornersFractionParam`), a `ParamKind.fraction` limited to `half` and `full`, default `full`, stored only while half (`Taxonomy.dropUnstatedParams`, `applyParamChange`). `paramBeats` derives half 8 and full 16, and `goodBeats` is `[8, 16]`. The renderer reads a half as `halfway` after the move on the display and canonical paths, and a full one as nothing, so a full contra corners keeps its canonical text. `parseFigureLines` reads a trailing `1/2` on `<dancers> turn contra corners`, and the display's `<dancers> contra corners halfway`, as half; the ContraDB front end never sets it. The saved-search resolver reports a figure param value the taxonomy never stores (`dropUnstatedParams` would remove it) as missing, as the Advanced panel no longer offers one.
- ECD taxonomy v2: `ecd_set.bothSides` (`ecdSetBothSidesParam`, a flag, default true), held by its name in canonical text and keyed in a snippet signature only when false; a dialect wording that forces it (`{!bothSides}`) reads as words (`ecdSetBothSidesForcedWords`), and a user's copy of the set leaves it out. A one-time pass guarded by `ecdSetBothSidesBackfillDoneKey` writes `bothSides: true` into every stored `ecd_set` that has no value and rebuilds the derived rows; `ArchiveRestorer` does the same to a restored backup. The ECD parser reads a set naming one side as that side only.
- ECD taxonomy v2: `destination` gains `placeOf`, `lineOfFour`, `square`, `diamond`, `becket` and `custom`, with `destinationOf` and `destinationText` params stored only beside the value that reads them (#2860).
- ECD taxonomy v2: `endFacing` gains `facingDancer` and `custom`, with `endFacingWhom` and `endFacingText` params stored only beside the value that reads them, moves onto every movement that takes a destination, and is held on its own by a new `ecd_face` step (2 beats) (#2861).
- ECD taxonomy v2: ecd_mad_robin gains a double flag (default false), stored only while true, shown as "double mad robin" and read from "double mad robin" by the ECD line reader (#2862). Contra's mad_robin is unchanged.
- Add ecdTaxonomyV2CanonicalRebuildDoneKey, a one-time canonical/FTS rebuild listed in oneTimeRepairMarkers, owed because a build on ECD taxonomy v1 indexes a double Mad Robin as a plain one.
- ECD taxonomy v2: `ecd_figure_eight.crosses` and `ecd_figure_eight.casts` (single selectors, default unspecified), stored only while they name dancers, in canonical text, and in a snippet key only when stated on a double figure eight. `dropUnstatedParams` drops them from a figure eight that is not double; the ECD parser does not take one couple as both. `applyParamChange` and the new `applyFigureEightStartChange` clear them when `double` is turned off; `hidesFigureEightStart` hides them from an editor while it is not double. The ECD parser reads "double figure eight, 1s cross and 2s cast to start", and a cross, a cast, or both said just before a double figure eight with no stop, `;` or `then` between them and it ("1s cast and 2s cross up, double figure 8").
- ECD taxonomy v2: `ecdSelectors` gains `headCouples`, `headRole1s`, `headRole2s`, `sideRole1s` and `sideRole2s`; the ECD line reader reads `heads`, `head couples`, and `head`/`side` before `role1s`/`role2s` (singular or plural), and the plural `leads` and `follows`, alone or after `head`/`side`, wherever it reads a dancer; a head or side carries over `and` or a comma to a bare role word of the other role (`head role1 and role2` is `headRole1s`, `headRole2s`), and the display writes `the` before a bare role after a head or side dancer (`head role1s and the role2s`) so it reads back as itself.
- ECD taxonomy v2 adds ecd_hey_for_five (who, whom, shoulder, where, fraction, endFacing, destination), and parseEcdFigureLine reads "hey for", "hey of", "reel of" and "reel for" with each hey's number of dancers as a word or a numeral.
- ECD taxonomy v2 adds ecd_spiral (who, inOut, direction, travel, destination), and parseEcdFigureLine reads "spiral in/out" and "spiralling in/out" with a direction and an extent.
- ECD taxonomy v2: a structural container may carry `destination`, `destinationOf` and `destinationText` in its params (`container_destination.dart`), rendered after the group's line in display and canonical text and counted by `figureCanonicalKey`; the ECD line reader moves a group-wide destination from a container's last step onto the container (#2875).
- `moveContainerDestinationOnto`: moves a container's destination onto the child that takes its place when the container is taken apart (#2875).
- `statedByOmission(moveId, key)` names the params a plain line states by carrying no key: a figure 8's `double`, a Rory O'More's `twoPlaces` and a contra corners' `fraction`.
- `FigureCounterparts.figureTaxonomy`: a dance form's taxonomy with the figures of the form it borrows from laid under it (`borrowingForms`: contra and English, and square since squares joined borrowing), for showing and checking borrowed figures. `FigureCounterparts.isLabelledBorrowing` says which borrowed figures are labelled with their form.
- `withBorrowedWording` and `DialectsByForm.wordingFor`, `wordingForDance` and `wordingWith` (ADR-010 §4.7): a dance form's dialect with each figure the dance borrows from another form named and worded by that form's dialect. `DialectsByForm` takes an optional wording source, which its equality and hash include; `forForm` and `forDance` are unchanged.
- `FigureCounterparts` and `shippedCounterparts` (ADR-010 §4.6): whether a figure is borrowed in a dance of another form, which of the dance's own figures stand for it (a namesake, a twin or a listed pair), and its twin when the twin maps every stored value. The tables are `contraToEcdTwins`, `ecdToContraTwins` (empty) and `listedFigurePairs`; `twinOf` converts one figure by a `FigureTwin`.
- `borrowed_figure_reading.dart`: `readBorrowedFigures`, `takesBorrowedReading`, `lendingFormOf` and `leavesLineUnread`, the one rule for reading a line as another borrowing form's figures (ADR-010 §4.4).
- `squareDanceOwnFigures` (`imports/borrowed_figure_reading.dart`): a square dance's own reading of a line from contra's grammar, kept when every figure fits a square dance (`figureFitsForm`) and otherwise the line unread, carrying the beats contra's figures state between them when they add up to more than the line's own count (a figure that states no count adds none), so a spreadsheet's `(8) Swing partner; (8) Promenade` is 16 beats of text.
- `FigureCounterparts.borrowingForms`, the forms whose dances borrow each other's figures, which a test can set (`shippedBorrowingForms` by default: contra, English and, since squares joined borrowing, square), and `FigureCounterparts.lendingFormsOf`, a dance form's lending forms in the order its lines are read with them (`lendingOrder`: contra tries English, then square; English tries contra, then square; square tries contra, then English).
- Five listed pairs in `listedFigurePairs` for square calls, which no name match finds: contra's `allemande` and `sq_hand_turn`, contra's `balance_the_ring` and `sq_balance`, `sq_do_si_do` and `ecd_back_to_back`, `sq_hey` and `ecd_hey_for_four`, and `sq_pass_by` and `ecd_pass_through`. Since squares joined borrowing, they decide which square calls a contra or English dance is offered and reads, and which contra and English figures a square dance does; they map no values, so the twin tables' fingerprint, and the pass over the collection it starts, are unchanged.
- `readSquareCallName` (`imports/square_name_reader.dart`): the name-only square reader (ADR-010 §9), the square call a line names when its whole text is a name of the squares' own taxonomy or the dialect's name for one. `figureFromWholeTypedName`: `figureFromTypedName` without the dancer form. `readTypedSquareCall` (`imports/free_text_entry.dart`): that reading with a count typed on the line, or one the caller read off it.
- `readSquareDanceLine` and `readUnreadLine` (`imports/borrowed_figure_reading.dart`): the rules every text-import path shares: a square dance's line read as a square call's name before contra's grammar, and a line its own reading leaves unread read as a square call's name in a square dance, then as figures borrowed from another form.
- `parseFreeTextFigureEntry`, `reparseImportGapFigures`, `mapCallersCompanionDance`, `csvRowToDraft`, `readTcbBorrowedFigures` and `readContraDbBorrowedFigures` take an optional `counterparts`, the shipped `FigureCounterparts` unless a test gives others.
- `borrowed_twin_upgrade.dart`: `upgradeBorrowedTwins` rewrites a contra or English dance's borrowed figures that `FigureCounterparts.fullTwin` maps fully as their twins, recursing into containers (ADR-010 §4.6), a figure with no stored count keeping its usual length in bars of an English dance's beats per bar (`danceBeatsPerBarForTwins`; `contraBeatsPerBar` beats to a contra bar), except a step of an English sequence, which keeps stating none; `twinTablesFingerprint` and `shippedTwinTablesFingerprint` fingerprint the twin tables.
- `DanceRepository.upgradeBorrowedTwinsInStore` applies the upgrade as an edit stamped one tick past the dance's own `updatedAt`, to the dances that need it, writing none that do not change; a dance it cannot write is reported and skipped. `upgradeBorrowedTwinFigure` upgrades one figure for a given form and beats per bar. `FigureCounterparts.fullTwin` and `twinOf` take an optional `beatsPerBar`, without which the count is kept as it danced, and `keepUnstatedCount`, with which a figure with no stored count is given none.
- Add borrowedTwinUpgradeFingerprintKey, an install-state marker listed in oneTimeRepairMarkers: `ensureMigrated` passes over the collection whenever the stored fingerprint is not this build's.
- `figure_as_stored.dart`: `danceFiguresJsonAsStored` reads an archive-shaped dance body's figures as a save stores it, counting their bars by the body's `phraseStructure`, `meter` and `beatsPerBar` (`danceBodyBeatsPerBarForTwins`) (move IDs normalised with `figureMoveIdsAsStored`, then borrowed figures upgraded to their twins); `normaliseFigureMoveId` and `normaliseFigureTaxonomyV34` are the per-figure normalisations `DanceRepository` applies.
- `contraCountInBars` counts a contra figure's beats as the same number of bars of a given beats per bar, or null where that is no whole number of beats; `twinOf` reads an unstated contra count into an English dance's bars by it.
- Taxonomy v41: dancer sets `fives`, `fifthNeighbors`, `oppositeNeighbors` and `trailBuddies` (also `hey.meetTarget` choices). `withDanceFormation`/`withOwnWording` (`taxonomy/dance_formation_context.dart`) set the formation a trail buddy reads in; `tcbPassPerson` decodes a Caller's Box people code, `TB` included. `offerableDancerSets` takes a `formation`, holds back `ParamVocab.fourFaceFourRelationships` outside `fourFaceFourShapes`, and retains every token of a list `currentValue`. `FigureReparser` and `reparseImportGapFigures` take the dance's `formation`, which reads a trail buddy in a Caller's Box dance.
- Contra taxonomy v41: `down_the_hall` and `up_the_hall` gain the `face` ender and a `faceWhom` dancer param, stored only while it names a dancer beside the `face` ender. The Caller's Box importer folds a counted facing line, and a `Bend the line; face …` line, into the hall walk before it, and the figure-text reader reads the summary's `and turn to face <dancer>` back.
- Taxonomy v41: `zig_zag.places` also takes half a place, `0.5` (`halfPlaceValue`), shown "veer left with partner" and defaulting to 2 beats; canonical text is unchanged. `ParamSpec.halfPlace` lets a places param take the half, and `placesValues` lists a spec's counts. The Caller's Box and free-text entry read `Veer left with partner`.
- Taxonomy v41: the contra `grand_chain` move (`who` role1s or role2s, `places` 1–3, default 2), read from `<role> grand chain` and `grand <role> chain` lines. It is a namesake of ECD's `ecd_grand_chain`, so each shadows the other as a borrowed figure.
- ECD taxonomy v2: `ecd_turn_as_couples`, `ecd_california_twirl` and `ecd_courtesy_turn`, each with `who`, the end facing and destination params, and `beats` (4); the courtesy turn adds `whom` and `direction`, which is `unspecified` until stated. Each is the twin of contra's figure of the same name in `contraToEcdTwins`. `FigureTwin.seeded` drops a carried value the source's figure editor seeds (a contra courtesy turn's `counterclockwise`), and `FigureTwin.facesDancer`, allowed only in a table into ECD, carries a source param holding a dancer faced as the twin's `endFacing: facingDancer` with `endFacingWhom`. The ECD parser reads their names, reads `wheel around` as a turn as a couple, `couples wheel` with `couples` as part of the name, and dancers on both sides of a courtesy turn as `who` and `whom`; a line or typed `;` row whose courtesy turn follows a chain or a right and left through is left unread (`ecdCourtesyTurnRepeats`).
- The ECD parser reads `loop left|right` as `ecd_turn_single`, a standalone draw as `ecd_poussette` with `style: draw` (tentative), and a hole-in-the-wall as a `modifier` titled "Hole-in-the-wall trade" of `ecd_pass_through` or `ecd_cross` and `ecd_turn_alone`. No taxonomy change. `readBorrowedFigures` takes the line being read, and never reads a line that says `loop` with the ECD grammar.
- `Dance.tempo` (`int?`, beats per minute, `kMinDanceTempo` 30 to `kMaxDanceTempo` 300, ECD only via `formHasTempo`; the constructor reads a value out of range or on another form as null), `isDanceTempoInRange` and `danceTempoFromImport`.
- Schema v43: the nullable `dances.tempo` column (`_ensureV43Schema`), classified `_choreography` in the privacy registry.
- Archive v9 (`archiveSchemaVersionDanceTempo`): a dance's `tempo`, written only when set; an archive is stamped v9 only when a dance has one.
- Device Sync carries the dance key `tempo`, omitted when null (`omittedDanceDefaults`), without a wire bump; a fresh-attach merge takes it from the most recent copy of the merged dance's form that holds one.
- `TempoFilter({int? min, int? max})`, compiled to an inclusive range on `dances.tempo`; the `tempo` facet (`CollectionFacetIds.tempo`, `FacetSelections.setTempo`) and its saved-search key `"tempo": {"min", "max"}`.
- `CsvColumnTarget.tempo`; the Dance Organiser and Caller's Companion `.USR` mappings fill `tempo` from `Tempo`; `DanceExportLabels.tempo` puts it on a card's music line.
- `Dance.beatsPerBar` (`int?`, 1 to `ecdMaxBeatsPerBar` 12, ECD only via `formHasBeatsPerBar`; the constructor reads a value out of range or on another form as null), `isDanceBeatsPerBarInRange` and `danceBeatsPerBarFromImport`. `danceBeatsPerBar` and `barTimingFor` take it, and it outranks the meter, which outranks the phrase structure; phrases that differ in beats per bar still count phrase by phrase. `barTimingForDance` and `danceBeatsPerBarToShow` are new, and `ecdMeterForBars` names a stated count as a meter.
- Schema v43: the nullable `dances.beats_per_bar` column (`_ensureV43Schema`), classified `_choreography` in the privacy registry.
- Archive v9 (`archiveSchemaVersionDanceBeatsPerBar`): a dance's `beatsPerBar`, written only when set; an archive is stamped v9 only when a dance has one (or a tempo).
- Device Sync carries the dance key `beatsPerBar`, omitted when null (`omittedDanceDefaults`), without a wire bump; a merge takes it from the most recent copy of the merged dance's form that holds one and has the merged phrase structure, so a count is never paired with a structure it was not set beside.
- `CsvColumnTarget.beatsPerBar`; `DanceExportLabels.countedIn` puts it on a card's music line. The `FigureReparser` callback takes the dance's `beatsPerBar`.
- The ECD line reader reads the keys of `dancerWords` that are a series letter and a number (`n0`-`n4`, `p0`-`p5`, `s1`, `s-1`, `s2`) whose selector is an ECD one, as a subject, a `whom`, a faced dancer and a `placeOf` destination, with the word that repeats a code (`N2 neighbor`, `P2 partner`, `S2 shadow`; as a faced dancer only the neighbors'). `n5` (`fifthNeighbors`) is not an ECD selector and does not read as a dancer. A code that owns a place (`to N2 neighbor's place`) is the place's owner, not a `whom`. The bare `P` and `N` do not take the noun. No taxonomy change.
- Taxonomy v41: `circle` and `star` gain `who`, defaulting to everyone, stored and shown only while it names someone else; it is display-only and does not reach canonical text.
- ECD taxonomy v2: `ecdSelectors` gains `fivesRole1` and `fivesRole2` (`ecdFifthCoupleDancers`), after the shared `ParamVocab.singleDancers`, which still stop at the fourth couple. They render as `fifth` and the role's singular term, and the ECD line reader reads `M5`/`W5`, `5M`/`5W`, `fifth`/`5th` before a role and a role before `5`.
- ECD taxonomy v2: `ecd_forward_and_back.where` takes `rightDiagonal` and `leftDiagonal`, worded "forward on the right diagonal" by `ecdTemplateFor` (the movement's template is unchanged). The ECD parser reads the sided phrasings and `advance and retire`; an unsided diagonal stays text.
- ECD taxonomy v2: `ecd_siding.shoulder` and `ecd_back_to_back.shoulder` take `mirror`, and `ecd_hand_turn.hand` and `ecd_arm_turn.hand` take it as a hand, each listed in `ecdMirrorSideParams` with no `center`. The ECD parser reads `mirror` before these moves (a bare `mirror turn` is a hand turn), and the per-role clauses after a siding or back to back, as for shoulder round. A contra mirror allemande or do-si-do with no `center` now has an ECD twin.
- Classify the horizontal_top_nav and horizontal_top_nav_size settings keys as shareable preferences (`_preference`: non-personal, app user, shareable) in the settings privacy registry, so Device Sync carries them.
- Contra taxonomy v41: `petronella` gains `twoPerson` (`petronellaTwoPersonParam`, a flag, default false), `who` (a contra dancer set, default `everyone`), `places` (1 to 10, default 1) and `direction` (`right` or `left`, default `right`). Each is stored only while it differs from that default (`Taxonomy.neverStoresParamValue`, `dropUnstatedParams`, `applyParamChange`) and takes no Settings default (`statedByOmission`). The display line is `{who} {twoPerson} {move} {places} {direction}`, each slot empty at its default; canonical text is unchanged. The shared line grammar reads a leading dancer set, `two-person`, `reverse` or `to the left`, a whole `N places`, and The Caller's Box's `: move CW one place around ring while spinning CCW` gloss when it agrees with the line. A ring balance, or a bare `Balance`, folds only into a petronella the whole ring dances; a pair's balance folds into a petronella only when the petronella names that pair. The shared line grammar writes a petronella's `balance` both ways, `false` when the line states none, and the ContraDB dialect reads `N places` and `to the left` after its `[balance] petronella`. The figure editor shows only a petronella's balance and beats before More options.
- Square taxonomy v2: `sq_grand_square` (`fraction` of `half`, `full` or unstated, a `reverse` flag, `beats` 16, or 8 for a half, the same with `reverse`; good beats 8, 16 and 32), labelled Mainstream in `squareCallPrograms`.
- Square taxonomy v2: `sq_sweep_a_quarter` (`who`, `beats` 4, or 2 for a `who` naming two couples; good beats 2 and 4), labelled Mainstream in `squareCallPrograms`.
- DanceCallingHistory.uncountedProgramCount: for an empty history, how many live programs contain the dance although the settings in force count none of them.
- GenericJsonAdapter raises an in-memory `archive_entries_unreadable` batch warning (`archiveEntriesUnreadableCode`, data `count`) for dance and program entries the codec left out, counted by `GenericJsonAdapter.unreadableEntryCount`; `ArchiveError` gains the in-memory `entrySkipped` flag. No archive format change.
- `FigureRenderer.renderComparisonSummary` adds a stated hey `pass2` to the summary for comparisons, and `diffFigures` uses it; `FigureDiffEntry.note` carries an added line's incoming figure note. `renderSummary` and the canonical key are unchanged.
- `ProgramExportLabels.continued` formats a figure-appendix card's title repeated on the page it runs onto, such as "Petronella (continued)".
- `DanceExportLabels.continuedPhrase` formats the label of a phrase a PDF page begins part-way through, such as "A2 (continued)".
- `ProgramMatrixExportLabels.shortenedInTable`, the heading of the matrix PDF's list of texts (dance titles, program labels, formations, column headings) too long for their table cell or in a column too narrow for their letters.
- Add `Program.alternateGroupRanges`, `Program.moveAlternateGroup`, `Program.moveAlternateWithinGroup` and `Program.moveAlternateOutOfGroup`, which move a primary with its alternates, reorder an alternate within its group, and take one out of its group as a primary or as another group's alternate.
- `ProgramMatrixExportLabels.legendNoFigures`, the matrix PDF's legend caption for the dash printed in a dance with no structured figures.

### Changed

- The saved-search resolver accepts a yes/no flag stored as a bool, as the app's Advanced panel now offers it; a flag stored as anything else still needs attention.
- Taxonomy v41: `roll_away.halfSashay` defaults to true; an unstated `where` is not stored. ContraDB's `half_sashay: false` is no longer imported, and the roll away's ECD twin (`ecdTwinOfContraMove`) carries the half sashay and declines a stay-put or diagonal roll away.
- `figure_codec` writes a stay-put `roll_away` with a `guideStaysPut: true` marker (`rollAwayStaysPutMarker`) and decodes a `halfSashay: false` without it, as written before v41 or by a v40 peer, as the default; a one-time sweep (`rollAwayPreV41HalfSashayRepairDoneKey`) rewrites stored dances and rebuilds their derived index.
- A Caller's Box `roll_away` stored before v41 from a stay-put line (the annotation only as a note) is repaired once (`callersBoxRollAwayStayPutRepairDoneKey`) and on archive restore. `FilterCompiler` reads an absent `ParamKind.flag` param as the figure line does (`unsetFlagReading`).
- ContraDB imports map a star promenade's subject and hand to `center` and `centerHand` with `who: unspecified`; The Caller's Box center annotation and a typed hand fill the same params; a one-time pass moves stored center notes into them. A star promenade read with no subject is `who: unspecified`, not the `role1s` default.
- The Caller's Box front end reads lines of an unnamed size, diagonal lines, a double square, two rings, and a role, numbered couple, top and bottom couple or "Individually" going forward as a forward_and_back with the custom formation. Typed free text reads a named shape or group of dancers before `forward and back` (lines of eight, a ring of six, the ones, the role2s) as the custom formation, and a listed formation spelled with a digit or without its "in" as that formation.
- `parseMeanwhileSide` reads one side of a meanwhile or `while` modifier with its front end, then, if that leaves it custom, as a forward and back by the Caller's Box reading (`forwardAndBackSideFrontEnd`) and the typed-line reading (`displayedForwardAndBackSide`); the ContraDB `while` split and the Caller's Box `||` and `while` splits use it, and Re-check (`reparseImportGapFigures`) tries `forwardAndBackSide` on a stored custom side of a meanwhile or modifier.
- The shared figure grammar reads a stated subject's balance with a bare shape (`Partner balance diamond`) as that subject's balance with the shape as its note, `ring of three` as a custom balance shape, and `the` before a balance's shape; new public helpers `balanceSubsetShapes`, `isBalanceSubsetShapeNote` and `isSubsetShapeBalance`.
- `balanceStatesShape` also holds a subset's shape balance (`Partner balance diamond`) out of every fold.
- `reparseImportGapFigures` and `FigureReparser` take the dance's `ProvenanceSource`; a star promenade line is read by the ContraDB import front end for a ContraDB dance (only a line that is not a meanwhile or modifier side and reads as one `star_promenade` with no note), by the fan-out for a Caller's Box or Caller's Companion dance, and left custom otherwise. `previewImportGapReparse` and `reparseImportGapFiguresForMany` pass it.
- `parseFigureLines` reads `center people` as the `centers` dancer set wherever it reads `centers`.
- `skipsMoveDefault` takes the move id first, and also skips every param `statedByOmission` names.
- The contra-to-ECD twin table that `ecdTwinOfContraMove` reads moved from `ecd_migration.dart` to `contraToEcdTwins`; its results are unchanged.
- `parseFreeTextFigureEntry` takes an optional `danceForm`; with it, a contra or English dance's line its own grammar leaves unrecognized is read with the other form's grammar and kept when the whole line reads as that form's figures, none shadowed. `reparseImportGapFigures` does the same for the form of the taxonomy it is given. The CSV, Dance Organiser, Caller's Box, ContraDB and Caller's Companion importers read lines this way; `readTcbBorrowedFigures` and `readContraDbBorrowedFigures` are the Caller's Box and ContraDB readings of such a line.
- `shippedBorrowingForms` holds `DanceForm.square` with contra and English (ADR-010 §9, "the flip"; #2903). `FigureCounterparts.figureTaxonomy`, `isBorrowed`, `isLabelledBorrowing` and `lendingFormsOf`, `withBorrowedWording` and `DialectsByForm.wordingFor`, and `upgradeBorrowedTwins` treat square dances and square calls as they treat the other forms; no twin table maps into or out of squares, so `shippedTwinTablesFingerprint` is unchanged.
- `mapCallersCompanionDance` and `csvRowToDraft` read a square dance's line as every text-import path does: a square call's name first, then of contra's reading only what fits a square dance, and any other line through the lenders, contra then English, where before they kept every contra figure contra's grammar gave.
- `readBorrowedFigures` tries a line with each lending form in turn, and the first whose reading reads the whole line decides: a reading it does not take leaves the line unread, whatever a later lender would make of it. Since squares joined borrowing, each dance has two lenders. Its callers dispatch on every form, and a square lender reads a line as a square call's name.
- `FigureCounterparts.counterpartsOf` adds an alias's target move's counterparts to the alias's own, so an alias is shadowed whenever the figure it names is (#2903, the maintainer's decision). Contra's `pass_by` and `meltdown_swing` are now shadowed in English dances.
- `parseFreeTextFigureEntry` and `reparseImportGapFigures` read a square dance's line that is a square call's name as that call before contra's grammar reads it, and so does every importer (Caller's Companion, CSV and text documents through `readSquareDanceLine`; Dance Organiser through `parseFreeTextFigureEntry`), where Caller's Companion and CSV read such a line with contra's grammar before. Since squares joined borrowing, a square line that is no call's name goes to the lenders, contra and then English, and each path reads a contra or English dance's unread line that is a square call's name as that call when it is unshadowed.
- `DanceRepository.create` and `update` (every write that normalises taxonomy) upgrade borrowed figures to their full twins before persisting; `writeFromSync` still keeps the peer's bytes.
- `DanceRepository.create` and `update` take `upgradeBorrowedTwins` (default true); a write that keeps a record's stamp (archive restore, import undo) passes false. `ArchiveRestorer.restore` takes `onRecoverableError` and `ensureMigrated` takes `onRecoverableError`.
- `choreographyFingerprint` compares a dance's figures as a save stores them, borrowed figures a twin maps fully counted as that twin, so import dedupe and fresh-attach dedupe match a body that still holds them.
- `SyncMergeEngine` settles an equal-`updatedAt` tie between dances without a review when their figures, read as a save stores them, make every user-visible field equal, keeping a copy already stored that way (sync-spec §6.3, amended 2026-12-13). `choreographyFingerprint` also normalises legacy move IDs before comparing figures.
- The figure readers (`parseFigureLine`, `parseEcdFigureLine`, the Caller's Box dialect, typed figure names) rethrow an `Error` from a recognizer, such as a `StateError` or `RangeError`, while assertions are on, so a crashing recognizer fails a test instead of quietly turning lines custom. A release build still falls back to a custom figure, and an `Exception` always does.
- The contra-to-ECD twin table carries `who` for `circle` and `star`.
- `CallersBoxAdapter` reads `SRN` as `sameRoles` on a wave of four's sides and `1C`/`2C` as `firstCorners`/`secondCorners` in its centre, a long wave's facing alone and a couple code (`1`, `2`) as a hold, and a wave of two with no subject (`_pairBalanceInWaveOfTwo`) as `balance` by `P`/`P1`, `P2`, `P3`, `O` or `TB`; `tcbLongWaveHolds` takes `balanceReading` for the wider long-wave shapes, off for the forming line (the maintainer's rulings of 2026-12-13 and 2026-12-14 on #3023; the agent's calls are named in docs/design/imports.md).
- `tcbWaveBalanceFrontEnd` (`callersbox_wave_balance.dart`) reads a balance-wave line with a `(…)` code through the import's decoders; typed entry and Re-check pass it through `typedFigureFrontEnds`, ahead of the shared `figureFanOutFrontEnds`, which is unchanged. The decoders moved out of `CallersBoxAdapter` into that library.
- withBorrowedSides reads each unread side of a meanwhile as borrowed figures (ADR-010 §4.4); parseFreeTextFigureEntry and the Caller's Box import use it.
- `parseFigureLines` on `tcbFigureFrontEnd` keeps a facing or shape clause (`isTcbFacingOrFormingStatement`) as a note after any figure, and puts a bare `face <x>` into a swing's, gate's or courtesy turn's `endFacing` when it holds that value (`tcbWithEndFacing`; `across` is `in`, the maintainer's ruling), both the maintainer's rulings (2026-12-12). A wave-of-four clause that does not read as `form_short_waves` stays custom (agent's call).
- `parseMeanwhileSide` on the Caller's Box, and Re-check (`reparseImportGapFigures`) on any stored custom line or side, read a move with trailing facing, shape or note-allowlist clauses as one figure (`lineWithTrailingFacings`) when that is what the Caller's Box reads; Re-check requires the move to read on its own as typed entry reads it (agent's calls).
- `CallersBoxAdapter` moves a 0-count facing or shape line onto the structured, non-container figure before it in its phrase, as its note or `endFacing`, under the rules for a 0-count `Form facing star` line; a counted one stays custom (#2911).
- `tcbBrokenHey` reads a Caller's Box hey whose pass list ends in a turn as two figures, the hey (with `meetTarget` the turning pair, `lessThanHalf` on a `1/2` or `1/4` line and `betweenHalfAndFull` on a whole or `3/4` one) and the allemande or shoulder round, in `parseFigureLines` on a line otherwise left custom. The maintainer gave the reading of TCB 17858 (2026-12-12); the rules for the other lines are the agent's calls, in docs/design/imports.md.
- `tcbGlossedHeading` reads a Caller's Box trade the wave gloss into `trade_the_wave` (`sides`, `center` and `centerHand` from the new wave's codes, which must agree with who trades) and keeps a modified box the gnat gloss as the note, in `parseFigureLines` and Re-check, on a line otherwise left custom. The maintainer approved both readings (2026-12-12); the rules are the agent's calls, in docs/design/imports.md.
- `tcbFigureWithTrailerNote` reads a Caller's Box line that is one figure and a relational trailer as that figure with the trailer as its note, in `parseFigureLines` and the single-line fan-out, on a line otherwise left custom (the maintainer's request, 2026-12-12). The trailer is either one return to a place after a star, hey, dolphin hey or swing, or clauses in which dancers follow (after a cast, lead or figure eight) or separate, and positions such as `past threes`; any other trailer, and `Follows`, decline (the agent's calls, in docs/design/imports.md). A line marked `continued` stays custom (the maintainer, 2026-12-12).
- `tcbFigureFrontEnd` reads a pull by's trailing turn, a mad robin's numbered or stationary dancer (a subject before it as the note), a qualified slice, and a couple's hey for three as a dolphin hey; `tcbHoleInTheWall` reads a hole-in-the-wall trade as a `modifier` titled "Hole-in-the-wall trade" of `pass_through` and `turn_alone`, which `CallersBoxAdapter` takes for a heading (with or without its colon) over its steps; `tcbNamedModifier` reads it and `Slice …; … give-and-take …` as a `modifier` of the slice and the give and take, in `parseFigureLines` and the single-line fan-out (the maintainer's rulings on the T6 survey, 2026-12-12; the agent's calls are named in docs/design/imports.md).
- Contra taxonomy v41 (unreleased): `cast.places` also takes 0 (`ParamSpec.zeroPlace`), a loop, as the maintainer asked (2026-12-12). The renderer shows "cast left" for it, and the shared parser reads `<dancer> loop left|right` and a bare-shoulder cast as 0 places.
- Contra taxonomy v41 (unreleased) gives `hey_for_three` the standard hey's `where` (direction, default `across`), as the maintainer asked (2026-12-12); the display and `readDisplayedHeyForThree` show and read a `where` other than `across`, and it carries to its ECD twin `ecd_hey_for_three`.
- `tcbTwoHeysForThree` reads a Caller's Box along or bracketed hey for three as a meanwhile of two `hey_for_three`s, by the maintainer's mapping (2026-12-12), in `parseFigureLines` and Re-check, on a line otherwise left custom.

### Fixed

- The Caller's Box dialect (`tcbFigureFrontEnd`) keeps every `[…]` group before a balance in a shape in its note, a role-set descriptor such as `[Heads (ones+fours)]` included, and keeps a subset's shape at the head of that note.
- A figure leaf that names at least one of an alias's pinned params, each it names with the pinned value, also matches figures stored under that alias, except a single-pin alias listed as a move; new `aliasesNamedByParams`. The ContraDB translation of such a leaf also asks for the alias's figure.
- `FigureRenderer` words an ECD mirror figure as a modifier child by its movement's rule rather than contra's "doing a", and an ECD circle with a stated `step` as "slipping"/"skipping"; `ecdTemplateFor` puts a slow circular hey's "slow" after its article when it states no `changes` (ECD taxonomy v2, canonical text included).
- `FigureRenderer` gives every ECD movement and alias its own modifier-child wording (#2945), checked by a test that enumerates them; `ecd_shoulder_round`'s template names its shoulder once (ECD taxonomy v2, canonical text included).
- The English line reader skips the article "a" before a named figure (the figures a modifier words "with a") and "dance" after a subject, at any step of a sequence.
- The shared figure grammar keeps a chain's bare `to opposite(s)` / `to corner(s)` as the chain's note, as it does for a grand chain, so the Caller's Box and Caller's Companion importers read the line the way Re-check and typed entry do.
- Full-text search matches straight and typographic apostrophes and double quotes, and hyphens, en dashes and em dashes, against each other: a substring-index word ORs its spellings (`ftsPunctuationVariants`), and `foldForSearch` (and so `cc_fold`) folds typographic punctuation to ASCII. Adds `foldTypographicPunctuation`.
- Re-check reads the sides of a line it has just turned into a meanwhile or modifier with the dance's borrowing form and counterparts, as it reads every other figure, so one run reads a `while` line whose halves come from different forms, as far as each half reads as a single figure; a half that reads as a sequence still waits for a second run.
- Keep unresolved Dance Organiser source identities from falling through to a resolved namesake when linking imported event slots.
- Match equivalent unambiguous UTC and wall-clock recurrence keys within a calendar UID without rewriting persisted event keys.
- Decline explicit fractional place/places counts in Caller's Box single-file promenades to custom text; preserve unitless turns and integer place counts.
- Preserve ECD circular hey and rights and lefts pass-list asides unless an explicit changes count matches the list length.
- Resolve move aliases for Caller's Box mirror split-annotation lookup without changing the parsed move identity.
- CSV import reads a bare Becket formation as Becket (CW) with an info note, and a value kept in the calling notes records the column it came from.

### Removed

- `migrateEcdDance`, `EcdMigration`, `ecdReadingOfContraWording`, `migrateEcdDanceForStorage`, `EcdDanceMigrator`, `EcdDanceMigrationResult`, `EcdMigrationPreview`, `DanceRepository.previewEcdMigration` and `DanceRepository.migrateEcdDances` (ADR-010 §9): the opt-in conversion of English dances is retired. `reparseImportGapFigures` no longer takes `borrowing`. `ecdTwinOfContraMove` and `ecdMigratableContraMoves` stay, unchanged, and now live in `figure_counterparts.dart`.
- The top-level `borrowingForms` (now `FigureCounterparts.borrowingForms`, shipped as `shippedBorrowingForms`) and `lendingFormOf` (now `FigureCounterparts.lendingFormsOf`).
- Remove `Program.moveSlotPromotingAlternate`; the builder now moves a primary together with its alternates.

## [0.12.2] - 2026-12-11

### Added

- Add the Dance Organiser import: `DanceOrganiserAdapter` and `mapDanceOrganiserDance` over a `DanceOrganiserDatabase` of `Dances` rows, `DanceOrganiserImporter` for the level custom field and published sources, the review filter helpers, a bounded RTF-to-text reader (`rtfToPlainText`), and the `notAccessDatabase`, `encryptedDatabase` and `notDanceOrganiserDatabase` import error codes.
- Add `buildDanceOrganiserPrograms`, `parseDanceOrganiserProgramme`, `parseDanceOrganiserTime`, `parseDanceOrganiserFee` and `planDanceOrganiserVenues`, `DanceOrganiserDatabase.events`, and an `events` option on `DanceOrganiserImporter.commit` that writes and undoes the programs and venues, built on a worker the caller passes as `runWork` (an `ImportWorkRunner`; `runImportWorkInline` by default).
- `weaveTheRingFromPassList`: The Caller's Box's `Weave the ring (<pass list>)` as a `sequence` titled "Weave the ring" of `pass_by`s (maintainer's ruling 2026-12-11), from `parseFigureLines`' no-separator fall-through. `parseFigureLineFanOut`'s Caller's Box attempt now tries both readers, so Re-check reads a grand right and left or weave the ring that is one sequence (agent's call, accepted by the session), except as one side of a meanwhile or one part of a modifier, or when it is longer than the phrase it starts in. The Caller's Box `Weave the line with neighbor N2 (…)` reads its subject as `who` (`N0`–`N4`), like `with N2 neighbor`.
- `grandRightAndLeftFlatRun` and `isPassListSequence`.
- `tcbFigureFrontEnd` reads an either-or line by its first alternative with the rest as the note `or …` (maintainer's ruling), `Modified` and a formation prefix on a move with no formation param as notes (maintainer's rulings 1 and 2), `Form long wave of <role> in center`, and `Right and left through in a triangle (…)`. The either-or reader is listed first and reads its first alternative through the others; the rest read a line only when no other reader does. The held moves (balance, balance the ring, star, circle, down and up the hall), `(continued)` lines and `for all` long waves stay custom (agent's calls).
- `parseFigureLines` on `tcbFigureFrontEnd` keeps a trailing clause as a note after `contra_corners` (any clause, maintainer's ruling) and after a do si do, star or allemande for the clauses the coordinator's proposed readings list, and reads `<role> balance while <move>` as a meanwhile (`balanceWhileMeanwhile`) and a grand right and left's trailing facing as the sequence's note (`grandRightAndLeftWithFacingTail`). `parseFigureLineFanOut` tries the last two, so Re-check reads them.
- `parseTcbFigureLineWithoutQualifierNotes` and `parseTcbFigureLinesWithoutQualifierNotes`: the Caller's Box reading with these readers off. `CallersBoxAdapter` uses them to keep a compound block's titled sequence when its header reads only by a batch D note and every child structures (agent's call), and to put a centre-wave line back as text where reading it would cost the role balance after it (agent's call).
- `parseFigureLinesFanOut` and `parseFigureLineFanOut` break a tie between front ends without counting the `or` that joins an either-or note's alternatives and counting a `//` left in a note as two, so the Caller's Box reading of `A // B` wins over ContraDB's `// B` note. A Caller's Box line whose `//` shares it with a `;`, `||` or `while` clause reads as it did before (agent's call). `CallersBoxAdapter` folds no either-or figure, and never folds a figure read with a batch D note away into another figure (the coordinator's call); such a figure may still take in the line beside it. Either-or lines, custom ones included, take part in none of the folds across a phrase boundary either.
- `CallersBoxAdapter` moves a 0-count `Form facing star …` line onto the structured, non-container figure before it in its phrase as a note, and leaves a forming line with its own count custom (both the maintainer's rulings, 2026-12-11; the exclusions are the agent's calls); `parseFigureLines` on `tcbFigureFrontEnd` keeps a `; form facing star …` clause as a note after any figure.
- Add `ImportWorkRunner` and `runImportWorkInline`, and a `runWork` option on `CallersCompanionUsrImporter` that builds the sets' programs on the given worker and, if the worker fails, takes back the dances already written.
- `strictGzipDecoder` (`package:compendium_core/strict_gzip.dart`, a separate entry point because it imports `dart:io`) reads a body of one gzip member without `dart:io`'s gzip decoder, which before Dart 3.15 can throw or lose data on a body of several gzip members (dart-lang/sdk#64218). Device Sync's client and the Athenaeum server now read gzip bodies with it.

### Changed

- `FigureRenderer` displays `balance.hand` after the move when it is stated; `renderCanonical` is unchanged, so no index rebuild is needed. Free-text entry reads a balance's hand after the move (`neighbor balance right hand`) as well as before it.
- `grandRightAndLeftFromPassList` returns one `sequence` titled "Grand right and left" of `pull_by`s carrying the line's count, for 2 to `kMaxSequenceFigures` passes (maintainer's ruling 2026-12-11, "named sequence container of pull-bys", applied to the lines that imported flat by the maintainer's "Go ahead"; wrapping every run of 2 to 4 passes is the agent's call, accepted by the session); a longer list keeps the flat run with the note `grand right and left` on the first pass. It also reads a clause-final `[with <dancer>]` and a leading `In columns across the hall,` as the sequence's note, and, after that formation, hand-only codes as `pull_by`s with no `who` (maintainer's rulings 2026-12-11). A line with a stray top-level `;` stays custom on every path.
- `CallersBoxAdapter` reads a phrase of exactly a `(10)` four-pass grand right and left and one `(6)` line as two 8-count figures (maintainer's ruling 2026-12-11; the scope is the coordinator's call), and keeps a grand right and left or weave the ring sequence only where it fits the phrase it starts in: otherwise the plain flat run, or the custom line. A compound's child is never such a sequence: a plain grand right and left child is its flat run, any other keeps the block custom (agent's call). `reparseImportGapFigures` makes the same phrase check from where each figure starts, and keeps the line custom when no `phraseStructure` is given (agent's call).
- `parseEcdFigureLine` and `recognizeEcdLine` read sentences and `;` clauses as steps of one sequence, up to six `meanwhile` sides, a leading `as`/`while`, and the callers' shorthand listed in `docs/design/imports.md`. `readEcdLineFigures` reads a `;` line clause by clause before reading it whole, so an import and the export's join check still give one figure per clause. No taxonomy change.
- The formation balance suggestion factor scores contra candidates against typical improper and Becket shares, a budget for less common formations, and runs of three or more in one non-improper family, with three new reason kinds: formationBelowTypicalShare, uncommonFormationsTonight and formationRun.

### Fixed

- The Caller's Box and Caller's Companion balance folds keep a stated hand the merged move cannot hold (a swing) as a note, via the new `balanceHandNote`.
- `FigureRenderer` empties a figure's `hand`/`shoulder` slot on the display path when the display move name's `%S` already states that side (template slots, and the balance, star and pass-through base lines), and `%S` expands to nothing (dropping a hyphen written against it) for an `unspecified` side. A line whose template has no `{move}` keeps its side.
- The Caller's Box front end reads `[go] forward` alone as a forward and back with `goBack: false` (long lines as `long_lines`), `In a square` / `As a square` as `inSquares`, and a sized ring as `inARing` noted `ring of six`. `whileModifierContainer` takes `forward_and_back` as a core alongside `long_lines` and `slice`. Contra DB's grammar reads no line as `forward_and_back`, so its `while` lines are grouped as before.
- `CallersBoxAdapter` folds a following `Form cozy line`, `Form cloverleaf` or right-hand-high-and-turn-alone line into a down/up the hall, as `ender: cozy`, `cloverleaf` or `rightHandHigh`, keeping the line's own wording as the note.
- The Caller's Box importer reads `Balance interlocking long waves [in center] [(…)]` as `form_a_long_wave` (`who: everyone`, `in`, no `out`, balanced, holds kept as the note), and `Balance right|left diagonal wave of four (…)` as `form_short_waves` with that `axis`. `interlocking` is no longer an unmodeled wave qualifier; `intersecting` and `circular` still are.
- The Caller's Box front end gains `_tcbToNumberedTarget` (a chain's or orbit's `to shadow S2` / `to corner C1` becomes its note) and `_tcbStandStill` (`Do nothing`, `Stand still`). `_tcbCast` splits a `(past …)` list on `and` as well as `;`, counts `top couple` / `top two couples` as that many places, and keeps a trailing `, inverting lines` as the note. `Hey 1` is a full hey, and a hey's trailing `, straightening out` is its note. `_tcbGroupForwardAndBack` reads `In a line of three`, `In lines of four at sides/heads` (a quoted `"heads"` too) and `with two-step`. `parseFigureLines` reads a Caller's Box line ending `, <group> shift <direction>` as a `meanwhile`, as the same line with `||`.
- `CallersBoxAdapter`'s whole-dance pass reads a role's or couple's `balance long wave in center` and `balance wave of two` on each side of a `meanwhile` too (`_meanwhileRoleBalances`), taking the figure before the meanwhile, never a sibling, as the figure before each side, and reads a role's second balance after its own balanced `form_a_long_wave`; a 0-beat `form_a_long_wave` ending a phrase folds with its own role's balance opening the next (`_foldCentreWaveAcrossPhrases`, maintainer's ruling 2026-12-11), and the trailing-balance fold takes that role's one-hand code (`(1R)`, `(WL)`) as the wave's note (maintainer's ruling 2026-12-11). With the Caller's Box front end, `parseFigureLines` gives a `form_a_long_wave` clause that states no `who` the role of the allemande or `do_si_do` clause straight before it: `role1s`, `role2s`, `ones` or `twos`, and `nextRole1s` or `nextRole2s` as `role1s` or `role2s` (`_tcbCentreWaveTakesSubject`). The adapter passes run on Caller's Box import only; the front-end reading also serves every `parseFigureLinesFanOut` caller (free-text entry, call shorthands, CSV import, Caller's Companion import, the plain-text export's read-back check), but not Re-check, which never `;`-splits a line.
- The Caller's Box front end reads five more wordings: a forward and back in a named formation, a group moving or sashaying up or down as a shift, a couple passing through each other with its own pass code, `C1`–`C3 corner` as the subject, and an `On (slight) right/left diagonal` prefix before any move that reads on its own.
- The Caller's Box front end gains `_tcbShoulderRoundGroup` (`All four` is `everyone`, the first and second contra corners `firstCorners` and `secondCorners`; a shoulder round naming its own dancer stays custom), `_tcbChainShifting` (a chain's `, shifting right to N2` follows its note), `_tcbTwirlToSwap` (`turn_as_couples`, brackets kept as the note), `_tcbTrailingPairCode` (`neighbor N2` and `partner P2` read as `N2 neighbor` and `P2 partner` on a give and take or a pass by), `_tcbArky` (the line without `arky`, noted `role2 on the left, role1 on the right`, keeping a right and left through's `with neighbor`/`with partner`) and `_tcbStarburst` (direction and whole-number `travel`, `(arc past …)` as the note and a trailing `[with shadow]` after it, `who`/`whom` assumed); `parseFigureLines` keeps a shoulder round's second clause `<role> <one|two> face in|out` as its note. `CallersBoxAdapter`'s whole-dance pass reads the ones' and twos' `balance long wave in center` too, a one-hand code naming the subject (`1`, `2`, `M`, `W`) as `balance.hand` and a two-hand code after the note (`long wave in center; (R;L)`), a subject's `balance wave of two` as `balance` noted `wave of two` (a two-hand code follows in its brackets, `wave of two; (L;R)`), and a group's slide alone (`Women slide right (past W)`, `Ones slide right (past P)`) as `rory_o_more` with `balance: false` (maintainer's ruling, 2026-12-10); the balance-wave + slide fold no longer gives `twoPlaces` a couple. These front-end entries also serve `figureFanOutFrontEnds` (free-text entry, call shorthands, CSV import, Caller's Companion import, Re-check).
- The Caller's Box front end's `_hey` reads a `<code> pull by <R|L>` pass as that pass, noted `N pull by L`; a trailing `(along the set)` or `(across the set)` as `where`, and `(across the hall)` as `across` (agent's call, confirmed by the maintainer); a leading `Modified` as the note `modified`; and `1 ricochet`/`2 ricochet` as it reads `M`/`W ricochet` (maintainer's rulings, 2026-12-10 survey rows 6 and 12). Ricochet slots now count the even pass positions when only the second pass is by a centre pair (agent's call, confirmed by the maintainer), and a ricochet must name the pair the display names for its slot (agent's call). `_hey` reads `5/8` and `7/8` as `betweenHalfAndFull` noted with the fraction, and `parseFigureLines`' `_tcbHeyPastWhole` splits `<head> hey 1 & <fraction> (<passes>)` into a full hey of the first eight passes and a hey of the rest (maintainer's rulings, 2026-12-10; sharing the beats by passes, and keeping a remainder of a whole hey or more custom, are the agent's calls). `_eighthHey` takes the same trailing direction as `pass_by.where` and a `[with …]` bracket as its note. The new `_tcbDolphinHey` reads `Dolphin hey <fraction> (<ones|twos|role1s|role2s> pass <M1-W4><R|L> to begin) [with …]` as `dolphin_hey` with `who`, `whom` and `shoulder`, the fraction and bracket as the note (row 26). All of these sit in `tcbFigureFrontEnd`, so `figureFanOutFrontEnds` (free-text entry, call shorthands, CSV import, Caller's Companion import, Re-check) tries them too; it keeps none whose note opens with an amount (a dolphin hey's fraction, `1/8 hey`, `1 pull by R`), by the #1971 rule (nor a `5/8`/`7/8` hey's, whose `length` is no amount), so those stay custom in typed entry and Re-check, while the readers that do not demote a note's tail (CSV import, call shorthands, and Caller's Companion import outside its comma split) read one whose note opens with a diagonal or `Modified`. `_tcbHeyPastWhole` runs in `parseFigureLines`: the readers that split a line (all but Re-check) split only when both heys read, and Re-check's one-figure `parseFigureLineFanOut` never splits.
- `mapCallersCompanionDance` keeps a stated Improper on every English formation shape but a square set (which keeps the word in its detail) and a circle or scatter mixer, and reads a `.USR` Type of "Sicilian Circle" as `FormationShape.sicilianCircle`.

## [0.12.1] - 2026-12-05

### Added

- CallersBoxAdapter fills Dance.links from the dance's TCB page, its Videos, VirtualVideos, VariantVideos and VariantVirtualVideos, and Appearances that carry an absolute address or a ContraDB id.

### Changed

- CallersBoxAdapter maps Status to DanceStatus, and adds BasedOn and each appearance's vol, no, date, altnames and notes to the calling notes.
- CallersBoxAdapter maps OtherNames to Dance.alternateTitles and InterpretedBy to StructuredDraft.interpreterNames instead of writing them into the calling notes.
- A square-through comma pass list with no count (`Square through (NR, PL, NR)`) takes its count from its passes, as a `;` list already does.
- Raise the drift, sqlite3, crypto and unorm_dart floors to their latest compatible releases (drift 2.35.4, sqlite3 3.9.2, crypto 3.0.8, unorm_dart 0.3.4; drift_dev 2.35.3) and regenerate the drift database code.
- The bundled SQLite is now 3.54.0 (from sqlite3 3.7.1), with SQLite3 Multiple Ciphers 2.7.0; SQL containing a NUL character now ends the statement at the NUL instead of never returning (sqlite3 3.9.2).
- The Caller's Box single-file circle reads a bare whole number as times around (`1` is four places, `1 & 1/4` five); `N places` is still a count of places.
- The Caller's Box square-through pass list with no count (`Square through (NR;PL;NR)`) takes its count from its passes; without hands it still needs one.

### Fixed

- A Caller's Box `Revolving door:` compound takes `who` and `hand` from its centre allemande child and `whom` from its star promenade child.

## [0.12.0] - 2026-12-03

### Added

- Add DataClassification.notInShareFiles, set on the thirteen shareable fields that share files leave out while Device Sync and backups keep them; the generated data-classification catalogue shows them as "shareable (not in share files)".
- glossaryEntryDanceForm reads the dance form an entry's payload names, contra for one that names none or an unknown one; UserFigureView.form carries it.
- `barTimingFor` gives how a dance counts its figures in bars; `BarTiming.maxBarsWithin`, `doubledBeatsForHalfBars`, `beatsPerBarOfHalfAt` and `isFixed` serve the Bars field; `childStartBeats` gives where a group's children start.
- The `sequence_exceeds_phrase` warning carries the `startBeat` of the sequence and the `limitStart` of the phrase that is its limit.
- The Collection search model and translator (FacetSelections, ByPhraseSelections, the Advanced builder nodes, buildCollectionFilter, isBareFullText, CollectionSort and CollectionFacetIds) moved, unchanged, from the app into compendium_core.
- FacetSelections.hasSelectionFor(tags) counts Untagged, and clearFacets clears it with the Tags section. FacetSelections.clearCount counts clears (in memory only). FacetSelections.keepSelectedTags marks the selected tags a host opened with, which retainTags then keeps even while no live dance carries them; a tag picked by hand is dropped as before. CollectionPanelState.fromSavedSearch says a state was read from a saved search; SavedSearchSpec.toPanelState sets it.
- Merging tags, authors or sources now rewrites every saved search that names a merged-away one to name the survivor, in the merge's own transaction (SavedSearchRepository.moveReferences, called from ReferenceEditRepository.merge). A saved search this build cannot read is left untouched, and Undo puts a rewritten search back only while nothing has changed it since. SyncLocalRepository.aliasMaps reads every alias in one query, for a host to give the saved-search resolver once per run; the resolver reads a readable search that still names a merged-away id as the survivor while the alias exists.
- A saved search's model, format and resolver: CollectionPanelState, SavedSearchSpec (a strict, versioned JSON codec that never throws), SavedSearch, and resolveSavedSearch, which turns a saved search into a DanceFilter against the data and settings of the day it runs, or names every reference that is gone instead of dropping it.
- monthsBackFromDate, calendarDayAt and SearchClock for a search window counted from the caller's own calendar day; VenueKey.fromStorageKey; and an optional currentProgramId on buildCollectionFilter.
- figureParamChoices and figureParamSelectableChoices moved, unchanged, from the app into compendium_core.
- SavedSearchRepository stores each saved search as its own settings value under the saved_search: prefix (Repositories.savedSearches): create, update, list (an unreadable value is listed as needing attention, never skipped), and delete as a tombstone that a later save of the same id revives. create refuses to add one while the device already holds 128 live ones (counting those a peer synced); updating or restoring one is not limited. SavedSearchUsageRegistry lets a dependent feature register a lookup so deleting a saved search that something uses is refused (SavedSearchInUse).
- The saved_search: prefix is classified as the user's own shareable configuration, and the savedSearches.v1 sync capability gates every key under it, through SyncCapabilityPolicy.gatedSettingKeyPrefixes. This release also advertises the capability (see the saved-searches entry), so saved searches publish once every device attached to the store advertises it.
- CompendiumRepositories.deletedRecordNames reads the names of deleted (tombstoned) tags, authors, sources, venues, levels and custom fields by id, for naming what a saved search uses that is gone. Read-only; nothing new is stored.
- splitFigureTextLines, maxFigureTextLines, maxFigureTextLength and FigureTextRefusal: split pasted text into figure lines for free-text parsing, under line-count, total-length and per-line caps, skipping label-only lines and optionally dropping a leading A1–C2 phrase label.
- splitPhraseLabel: the leading A1–C2 phrase-label splitter, shared with the Caller's Companion text adapter.
- Add `parseCsvNumber`: in a `;`-separated sheet `,` is the decimal mark and `.` or a space groups thousands, and a value that fits neither style is left for the calling notes. `CsvAdapter` reads number cells through it, and reads an existing choice field's cell through `normalizeShareableText`, writing the field's own option. `CsvImporter` trims a new choice option again after sanitizing and clamps it to the choice length after NFC, and a cell with nothing visible in it makes no option, no value and no field.
- Add an RFC 4180 CSV reader (`readCsv`, `detectCsvSeparator`, `decodeCsvBytes`) with caps on bytes, rows, columns and cell length, and typed `CsvReadException` failures.
- Add `CsvAdapter`, a `SourceAdapter` that reads one dance per row through a `CsvImportMapping`, and `CsvImporter`, which resolves the tags and new custom fields a sheet names at commit and removes them again on undo.
- Add `RawRecord.recordsProvenance`: when false, `ImportPipeline.commit` writes no provenance row, and a link or re-import keeps the existing dance's own.
- readTextDocument (with an optional danceLevel), detectTextDocumentDanceLevel, textDocumentHeadingLevels, textDocumentToCsv, textDocumentDefaultColumns and decodeTextDocumentBytes: read a text or Markdown file of dances into the spreadsheet import's columns, under the spreadsheet's caps (TextDocumentReadException).
- CsvColumnMapping.labelledNotes: a column kept in the calling notes as Label: value.
- splitLabelLine and splitByLine: the Label: value and by Name line readers, shared with the Caller's Companion text adapter.
- unescapeNameListItem reads \, as a comma and \\ as a backslash in one name, the reverse of escapeNameListItem.
- splitAuthorNames takes backslashEscapes: with it a comma written \, does not split an author name and \\ is a backslash; it is off by default, so every importer but the CSV import reads a backslash as before.
- joinNameList, splitNameList, escapeNameListItem and csvNameListSeparator write and read a comma-separated list of names in which a comma inside a name is written \, and a backslash \\.
- Add an RFC 4180 CSV writer (`encodeCsv`, `encodeCsvCell`, `guardCsvFormula`): comma separator, CRLF, UTF-8 with a byte-order mark, and formula-like cells written as text.
- Add `danceCardFigureLines`, the figure lines `danceToPlainText` writes, so other exports can word figures the same way.
- Add `customFieldLeavesIn`, the one rule for whether a custom field leaves the device in a share or a backup.
- Add the programTemplates.v1 sync capability, and let SyncCapabilityPolicy gate settings keys by prefix (gatedSettingKeyPrefixes; an exact key wins, then the longest prefix).
- Classify program_template:<id>, program_template_order and program_template_default in the settings privacy registry.
- Add ProgramSlot.placeholderSearchId (program_slots.placeholder_search_id, schema v42) with isPlaceholder; the constructor drops it on a slot with a dance or when blank. It syncs as slots.placeholderSearchId, travels in backups, and is classified non-personal, app user, shareable in the field registry.
- SavedSearchUse gains an optional detail, so a refusal can name where a use lives.
- Add Program.alternateGroupRange and Program.insertSlotAtGroupBoundary for inserting a slot before or after an alternate group.
- Add the event_rules table and the programs.event_rule_ids column to schema v42, classify them and the event_rules_enabled settings key in the privacy registries, sync rules as the eventRule record kind gated on the eventRules.v1 capability, stamp an archive holding applied rules as v8, and add the pure-Dart evaluateEventRules.
- Store an event rule's nickname as event_rules.nickname (renamed from #2340's unreleased event_rules.name, inside schema v42), sync it as the eventRule body's nickname, and classify it and the event_rule_order settings key, which is gated on eventRules.v1. Add EventRuleOrder, orderEventRules, eventRuleMatchesQuery and EventRuleRepository.usageCounts, which counts the live programs applying each rule.
- Add SyncCapabilityPolicy.gatedSettingValueFields and capabilitiesFor: a settings key can wait for a second capability while its value holds a given top-level field, and a program_template: value with a non-empty eventRuleIds waits for eventRules.v1 as well as programTemplates.v1.
- Add rankSuggestions, SuggestionRequest (with withCandidates), SuggestionRanking, RankedSuggestion, SuggestionReason, SuggestionReasonKind, SuggestionNeighbor and alreadyInProgramEffect: a pure-Dart scorer for the next dance of a program.
- Add SuggestionSettings, SuggestionSettingsRead, SuggestionWeight, SuggestionFactor, DifficultyCurveShape, VenueRecencyWindow, suggestionSettingsVersion, readSuggestionSettings and isValidStoredSuggestionSettings for the stored suggestion_settings value.
- Add SuggestionCandidate (with SuggestionCandidate.fromDance), the part of a dance the scorer reads, and SuggestionWorker with SuggestionRankSuperseded: a long-lived isolate that ranks, keeps the candidates it was sent, and ranks only the newest call. SuggestionWorkerInbox is its worker side, public for tests.
- Add buildMatrixRow, buildMatrixRowFromFigures, matrixColumnForKey, ProgramMatrix.isCollisionOnMove and ProgramMatrix.neighborRowIndices.
- Add calledSlotConditionsSql, the slot conditions a CalledFilter counts, shared by the filter compiler and ProgramRepository.latestCallByDance, the newest call per dance under a CalledFilter.
- DanceRepository.search takes currentProgramId, which leaves that program's slots out of the Last called sort as a CalledFilter's currentProgramId does.
- Add the suggestions.v1 sync capability (SyncCapabilities.suggestionsV1), gating suggestions_enabled and suggestion_settings, and classify both keys in the settings privacy registry.
- Add SuggestionPosition (atEnd, inserting, replacing): the slots before and after where a dance will go, and whether it takes an alternate's place.
- SuggestionRequest takes candidateIsAlternate, and SuggestionReason carries neighborDanceId, the neighbour an overlap or formation reason compares with.
- Add ProgramMatrix.collidingNeighborRowIndices, the neighbours a move collides with.
- Add CandidateRuleCheck, which says which applied event rules a dance would break at a SuggestionPosition from per-rule match sets (one evaluation per combination of rules a candidate matches), and markRuleBreakingSuggestions, which marks those suggestions (RankedSuggestion.wouldBreak) and lists them last.
- Add SwapKeepSeed (with hiddenFacets), SwapKeepFigure, SwapKeepChoices, SwapFigureKeep and swapKeepPanelState: the Keep choices a dance seeds for Perform's swap sheet, and the CollectionPanelState they search for.
- Add PerformSwapDefaults, PerformSwapDefaultsRead, PerformSwapKeepItem, performSwapDefaultsVersion, readPerformSwapDefaults and isValidStoredPerformSwapDefaults for the stored perform_swap_defaults value.
- Add Program.swapSlotDanceKeepingAlternate, which swaps a slot's dance, keeps the old dance on an unmarked alternate in the same group (a new one after the slot, or an unperformed alternate that already holds the new dance, by trading), and makes an alternate slot its group's primary so the new dance is the one that counts, unless the group starts with a note or a break, where the alternate is swapped in place.
- Add the performSwap.v1 sync capability (SyncCapabilities.performSwapV1), gating perform_swap_defaults, and classify the key in the settings privacy registry.
- Add swapCandidatePosition, the SuggestionPosition of a Perform swap's replacement with the swapped-out dance kept as an alternate, as Program.swapSlotDanceKeepingAlternate stores it, for CandidateRuleCheck; markRuleBreakingSuggestions takes includeEnglish to mark English dances too. Classify the event_rules_check_perform_swap settings key in the settings privacy registry and gate it on the eventRules.v1 sync capability.
- Classify the suggestions_in_perform_swap settings key in the settings privacy registry and gate it on the suggestions.v1 sync capability.
- Add orderProgramsForSeries, combineProgramsForMatrix (CombinedProgramMatrixInput) and findRepeatedDances (RepeatedDance, RepeatedDanceUse) to the program matrix analysis; classify the weekends_and_series_enabled settings key and gate it on the new weekendsAndSeries.v1 sync capability.
- Program.startMinute, endMinute, lessonMinute and arrivalMinute (schema v42 columns programs.start_minute, end_minute, lesson_minute, arrival_minute): optional minutes after midnight, validated 0-1439 in the constructor, with no time zone; Program.endsNextDay and Program.hasTimes. Duplicate keeps them; a Caller's Companion re-import keeps the prior times.
- Carry the four times in the archive codec and the program sync wire mapping (written only when set), stamping archive envelope v8 (archiveSchemaVersionProgramTimes) when a program has one. Classify the columns in the privacy registry (arrival_minute with subject appUser) and list them in syncUserVisibleFields.
- programToPlainText and programHeaderLines take formatTime and print the dance's start and end beside the date and the lesson on its own line, never the arrival time; programDanceTimes and isoTimeOfDay are exported. ProgramExportLabels gains lesson, timeRange, endsAt and nextDay.
- Add programsToICalendar, an RFC 5545 writer for program calendar events (floating local times or all-day dates, CRLF line ends, 75-octet folding that never splits a UTF-8 character, and TEXT escaping), with a stable `<program id>@callers-compendium` UID and a SEQUENCE derived from the program's last change.
- Add parseICalFeed and planCalendarImport: an RFC 5545 reader (unfolding, TEXT unescaping, DATE and DATE-TIME values with Z or TZID, STATUS, EXDATE, RECURRENCE-ID) and a planner that expands a supported RRULE subset (FREQ DAILY/WEEKLY/MONTHLY/YEARLY, INTERVAL, COUNT, UNTIL, BYDAY including positional, BYMONTHDAY, WKST) only 30 days ahead, keyed by calendarEventKey, a SHA-256 digest of the UID and recurrence id.
- Add Program.calendarEventKey (programs.calendar_event_key, schema v42) with its archive codec, sync wire field, privacy classification, and ProgramRepository.calendarEventKeyStates and programDeletedStates.
- Add Program.calendarEventFingerprint, calendarWrittenAt and calendarFlag (schema v42) with isUntouchedCalendarDraft, their archive codec, sync wire fields and privacy classifications; calendarEventFingerprint and calendarFingerprintChanges; and CalendarImportPlan.knownKeys, cancelledAnywhereKeys and canJudgeMissing, which tell a moved event from one that is canceled or gone.
- RepertoireRepository (CompendiumRepositories.repertoire) computes the Repertoire page's aggregates with a fixed number of SQL GROUP BY queries, and callingHistoryCountedSlotClause is the one shared composition of the counted-slot gates.
- `BarTiming` counts a bar range from a start beat, each bar as long as the phrase it starts in; `PhraseStructure.hasMixedMeter` tells whether a structure's phrases differ in beats per bar.
- `ecdBarCount`, `parseEcdFigureLine` and `parseFreeTextFigureEntry` take a `timing` and a `startBeat`.
- `ccMusicMeterAndKey` reads every meter in a Music text, keeping meters of different bars as written (which `ecdBeatsPerBar` reads as stating none), and `mapCallersCompanionDance` notes bars counted under them with `cc_bars_meter_mixed`.
- ICalEvent reads DTEND and DURATION, and ICalDateValue.localDateTime gives a value's wall-clock date and time for the reader. CalendarImportCandidate carries startMinute and endMinute, set for each occurrence (a series' length moves with each occurrence; an override keeps its own); the end is left empty for an event of no length, one that ends in its start's own minute, or one of a day or more. A Z event's end is computed as an instant and converted to local time, so it is right across a daylight-saving change. Candidates on one date are sorted by start time.
- SettingsRepository.transaction runs an action in one transaction on the settings database.
- SavedSearchGone, and isSavedSearchStored for a writer to check, in its own transaction, that a saved search it starts using is stored.
- csvFormOf reads a Type cell. CsvImportMapping.defaultForm types a row with no Type it reads, unless its formation is one only English dances are offered or is stated improper, and only where that form can hold the formation. Such a row taken as English reads its contra formation through ecdFormationFromContra; a row whose Type states English keeps its formation. DanceExportLabels gains form and formName, and danceToPlainText writes a Type line with the formation field.
- parseFigureLines and parseFigureLinesFanOut take laterClausesShareLineCount. When it is true and a `;` line states a count, every later clause that states none stores an explicit beats of 0, so a reader can tell a figure that shares its line's count from one given no count. The Caller's Box, Caller's Companion and CSV importers pass it (the text document import reads its figures through the CSV importer); free-text entry, which reads a clause's count as its own, does not.
- Add the contra `cast` move and the `hand_cast` alias of `gate` (contra taxonomy v40), with readers for The Caller's Box's cast wording, its `(past …)` counts and `(cw)`/`(ccw)` annotations, and the adapter's cast-back convention.
- Add the `threes` and `fours` dancer sets to the contra vocabulary (taxonomy v40), and read The Caller's Box's `role2 one`-style dancer names as the single-dancer tokens.
- Add squareTaxonomy (squareTaxonomyVersion 1): ADR-007 §7.1's traditional core under sq_ IDs, registered in shippedTaxonomies with the sq_ prefix in danceFormMovePrefixes. Add squareSelectors, squareRoleSelectorWords, squareRoleTokenWords, CallerlabProgram and squareCallPrograms.
- Add ParamBeats.rules and ParamBeatsRule, so a move's default beats can follow more than one parameter.
- FigureRenderer shows a square token that names a role (headRole1s, rightHandRole2, role1Place) with the dialect's role terms.
- Add squareTaxonomyCanonicalRebuildDoneKey, a one-time canonical/FTS rebuild listed in oneTimeRepairMarkers.
- Dance.squareKind, repeatOrder, repeatOrderText, newPartner, newPartnerText and singing (ADR-007 §8.1), with the SquareKind, SquareRepeatOrder and SquareNewPartner enums. They join the unreleased schema v42 and archive v8, are kept for every form, and are omitted from archives and sync bodies at their defaults.
- Add squareFormationShapes; offeredFormationShapes gives square dances square, circle and other (ADR-007 §8.1).
- Dance.freeForm (ADR-007 §8.1): the caller's free-form setting, or null to follow the kind, with Dance.isFreeForm for the value that applies; deriveSections takes freeForm, and PhraseStructure.unphrased is what a free-form dance is measured against. It joins the unreleased schema v42 and archive v8, is kept for every form, and is omitted from archives and sync bodies while null.
- deriveSections takes checkPhraseFill, which adds a figure_crosses_phrase warning (figureCrossesPhraseCode) for each top-level figure that runs past the end of a phrase; Dance.validate turns it on for square dances (ADR-007 §5.3).
- formHasSequenceSpan (ADR-007 Q10): an English dance's and a square's sequences may state a span of their own over untimed steps; a contra sequence counts its steps.
- joinPersonNames joins names with "; " when one holds the separator's mark. DanceExportLabels gains phrasesOfBars and barsOfBeats, and phraseStructureText takes english: to print an English dance's unnamed structure in words.
- ProgramRepository.archivedIds: the ids of the live programs that are archived.
- `splitCcEcdCountedLine` splits a Caller's Companion English body line before each bracketed count or bar range that starts a figure; `mapCallersCompanionDance` reads each piece as a line of its own.
- Add the contra `shift` move (contra taxonomy v40), with a reader for The Caller's Box's `<dancers> shift <direction>` lines; a bare `Shift left/right` still reads as `slide_along_set`.
- CsvColumnTarget gains composed, interpreters, interpreted, mixedLevel, rating and barnesReference; the CSV import reads them into the draft (interpreters into StructuredDraft.interpreterNames).
- Dance.alternateTitles (schema v42 column dances.alternate_titles, newline-joined; normalizeAlternateTitles trims, collapses whitespace and drops blanks and repeats) and Dance.barnesReference (column dances.barnes_reference; ECD only, cleared by the constructor for any other form, formHasBarnesReference), both ADR-006 §9.2 point 9. Archive envelope v8 is stamped when a dance carries either; sync omits them at their defaults, a fresh-attach merge unions other titles and takes the latest Barnes reference, and the choreography fingerprint ignores both.
- FullTextScope.title and All fields match other titles; All fields matches the Barnes reference.
- Classify the `undo_prompt_seconds` setting (how long the Undo prompt stays on screen) as a shareable app-user preference.
- `CustomFieldDefRepository.restore` takes `onlyIfDeleted`, which refuses, in the same transaction, to revive a definition that is missing or already live.
- `DialectsByForm` holds the dialect each dance form is shown in; `forDance` picks a dance's.
- Classify `custom_dialects_ecd`, `custom_dialects_square`, `active_dialect_ref_ecd`, `active_dialect_ref_square` and `last_used_dance_form` as shareable preferences; the two custom-dialect keys sync as whole collections.
- Add Program.calendarFeedDigest (schema v42, programs.calendar_feed_digest): which calendar a program was imported from, as a per-program salted HMAC-SHA256 of the calendar address, never the address. It has an archive codec, a sync wire field (omitted when null) and a privacy classification, and clearCalendarEventKey clears it.
- `ecdBeatsPerBar`, `splitEcdBarRange` and `ecdBarCount` read a leading bar range as a count by the meter; `parseEcdFigureLine`, `parseFreeTextFigureEntry`, `reparseImportGapFigures` and `FigureReparser` take a `meter`.
- `mapCallersCompanionDance(englishDances:)` and `CallersCompanionUsrAdapter.englishDancesOption` read a file's dances as English; `ccMusicMeterAndKey` reads an English dance's meter and key from Music, and `cc_bars_meter_unstated` notes bars counted with no stated meter.
- `ecdMeterForBars` names the meter an English dance's bars count by: its stated meter, else its phrase structure's beats per bar; `FigureReparser` and `reparseImportGapFigures` take a `phraseStructure` for it.
- `ecdRestStatesBeats` tells whether a line also states a count in beats after its bar range (`(8)`, `(4,4)`, `8 beats`); `CallersCompanionUsrImporter.plan` takes `englishDances`.
- The ECD line grammar (`parseEcdFigureLine`) reads `trade`, `pass X by <side>`, a leading `all`/`everyone` or a couple's `partner` before the dancers, `set right and left`, `go forward and back`, `go below` after a cross, and P/N shorthand, reads a change of places' shoulder as its `hand` (the side passed), and keeps a turn single's `forward` and a cast's follower as the figure's note.
- Dance.interpreterIds (schema v42 table dance_interpreters, shaped like dance_authors) and Dance.interpretedOn (column interpreted_on), with StructuredDraft.interpreterNames for imports (ADR-006 §9.2). Archive envelope v8 is stamped when a dance carries either.
- MeterFilter and MusicalKeyFilter match a dance's whole meter or key, folded for case and accents.
- applyCompendiumSqliteSetup registers a cc_fold SQL function that folds case and accents for search.
- `migrateEcdDance`, `ecdTwinOfContraMove` and `ecdReadingOfContraWording` convert an English dance's contra moves to their ECD twins, or else re-read their displayed words with the ECD grammar, re-read its import-gap lines with the ECD grammar and map its shape (ADR-006 §12.1 F5); `migrateEcdDanceForStorage` is the adapter for storage.
- `DanceRepository.previewEcdMigration` lists the English dances the migration would change, and `migrateEcdDances` applies it to chosen dances in one transaction.
- phraseStructureText renders a structure for a dance card: named phrases in playing order with their bars, using DanceExportLabels.namedPhrases and namedPhraseSeparator for the punctuation; anything else as stored.
- `PhraseStructure` reads named phrases (`A:2*4*2 + B:1*8*2`): `isNamed`, `namedPhrases`, `PhraseStructure.named`, `NamedPhrase`, `PhraseComponent.name`, `phraseNames` and `maxNamedPlays`; their labels are `A` for once and `A1`, `A2` for twice.
- `ecdPhraseStructureFor` gives an imported English dance's phrase structure from its sections' labels and counts (`EcdSectionBeats`), and `ecdStatedBeats` adds up the counts a line states; `mapCallersCompanionDance` sets an English dance's phrase structure from them.
- danceBeatsPerBar and barsText, the one rule for counting a dance in bars; DanceExportLabels.bars and count; a formLabelFor resolver on programToPlainText and programSlotLine.
- ProgramRepository.formsByProgram lists the forms of each program's live dances, and watchFormsByProgram follows them as dances are deleted, restored or changed.
- All fields search matches each word against the dance's meter, key and live interpreters' names.
- `parseEcdFigureLine` and `recognizeEcdLine` read one line of an English Country Dance into ECD taxonomy figures (ADR-006), and `ecdRingDancers` gives the ring size a formation shape implies.
- `ecdFormationFromContra` maps a contra shape an English dance was given to its ECD shape.
- `parseFreeTextFigureEntry` takes an optional `formationShape`.
- Add TaxonomyRegistry and shippedTaxonomies: forForm(form) gives the taxonomy a dance of that form is edited and parsed with, anyForm resolves a stored move ID of any form, and other forms' IDs carry their form's prefix (ecd_, ADR-006 §5.1).
- Add ecdTaxonomy (ecdTaxonomyVersion 1): ADR-006 §7's 52 movements under ecd_ IDs and the ecd_swat_the_flea alias, registered in shippedTaxonomies. Add ecdSelectors and ecdDestinations.
- Add ParamKind.dancerList (a list of dancer tokens, ECD's who), ParamVocab.soloDancerTokens and isValidDancerList.
- FigureRenderer renders a dancerList as an English list and expands ECD templates with ADR-006 §6.3's optional groups and flags; a sequence ending in an ECD star back to place reads "and back by the left".
- Add ecdSequenceSpanIssue and stepStatesTiming: an ECD sequence may carry one span for untimed steps (ADR-006 §5.5).
- Add ecdTaxonomyCanonicalRebuildDoneKey, a one-time canonical/FTS rebuild listed in oneTimeRepairMarkers.
- testFigure and the fixture-validity ratchet validate against shippedTaxonomies.anyForm, and the ratchet reads list literals.
- canonicalizeMoveSearchText lets the taxonomy's own form win a name or keyword another form also uses, so searching every form reads contra's keywords as before.
- figureSnippetSignature keys an ECD template's {?flag} and a dancerList (sorted, joined by +); migrateFigureSnippetSignature leaves ecd_ keys unchanged.
- Dance.meter and Dance.musicalKey (schema v42 columns meter and musical_key), Formation.improper (formation_improper), the ECD FormationShape values with offeredFormationShapes(form), and PhraseStructure.beatsForHalfBars for the half-bar rule (ADR-006 §12, F2 and F3; Q16). Archive envelope v8 is stamped when a dance carries any of them.
- DanceExportLabels and ProgramExportLabels take a labelSeparator, with labelled and heading, for the punctuation between a field's label and its value.
- `ProgramExportLabels.breakLabel` (default `Break`): what a break slot reads as in `programToPlainText` and the set-list lines it shares with the program PDF. The stored token `Program.breakSlotText` is unchanged.
- ParamVocab.pairDancerSets gains prevRole1s, prevRole2s, nextRole1s and nextRole2s, each straight after prevNeighbors or nextNeighbors, joining the unreleased taxonomy v40. They read through squareRoleSelectorWords, so they take the dialect's role words, and seriesDancerWords reads them back, plural only, from a figure's displayed text ("next larks swing"). They have no pair inverse or opposite. chain.who takes them too, and chainHandForWho gives each its role's hand.
- Classify the confirm_perform_exit setting (whether leaving Perform asks first) as a shareable app-user preference.
- Add `DanceShareField.music`, on by default, gating a dance card's meter, key and Barnes lines (`DanceCardContent.musicLines`).
- Add `DanceCardContent.creditLines` (authors with the composed year, interpreters with the interpreted year) and an `interpreterNames` input to `DanceCardContent.build` and `danceToPlainText`.
- Add a `tuneDetailsFor` resolver to `programToPlainText` and `programSlotLine`, printing a slot's meter and key in its details.
- Add credit and tune-detail label functions to `DanceExportLabels`.
- Add Program.archivedAt (schema v42, programs.archived_at) and ProgramRepository.archive/unarchive, which advance updated_at so the change syncs as an ordinary program edit. Archived programs still count toward calling history.
- Carry archivedAt in the program sync wire mapping and archive codec (written only when set), classify programs.archived_at in the privacy registry, and show it in the sync conflict comparison. A Caller's Companion re-import keeps a program archived.
- ProgramRepository.restore gains unarchive, which clears archived_at in the restore's transaction and advances updated_at.
- Add `dialectForDance`, `requiresLarksRobins` and `overridesRoleTerms`, which keep the role terms larks and robins for dances by Rachel ("Rae") Fifer, and `DanceCardContent.dialect`, the dialect a card was rendered in.
- Add `rory_o_more.twoPlaces` (contra taxonomy v40): `role1s`, `role2s` or `ends`, stored only while stated and shown only in the display summary, with a display read-back and The Caller's Box adapter's fold of a two-place slide after a balance-wave line.
- PhraseStructure.phraseBeatsAt and phraseStartAt give the length and the start of the phrase that plays at a beat.
- Add a `compactFigures` option to `danceToPlainText` (and `compact` to `danceCardFigureLines`): leaves off beat counts and puts each phrase label on a line of its own above the figures that start in that phrase.
- figureFitsForm, moveFitsForm, ownFigureForm and standStillMove (taxonomy/form_figures.dart): whether a figure belongs in a dance of a form, its own taxonomy's moves, a custom line, or a square's stand still placeholder.

### Changed

- A shared archive that carries the user's own figures (`userFigures`) is now stamped archive envelope v8 (archiveSchemaVersionUserFigures), joining the unreleased v8, so a reader that predates the section warns instead of dropping the definitions silently. requiredSchemaVersion takes includeUserFigures, false by default, and encodeArchive passes it in share mode only; a backup is never stamped on its account.
- UserFigureParam.spec is replaced by specIn(form), and a dancerSet or dancerPair parameter of a figure made for ecd takes ecdSelectors (userFigureDancerChoices); every other form keeps ParamVocab.dancerSets. userFigureSeedFromMove validates a copy as a figure of its taxonomy's form, and no longer starts a group of dancers from the unspecified default.
- `DanceExportLabels.count` takes a `BarTiming` and the figure's start beat in place of a beats-per-bar count.
- SyncCapabilityPolicy.build now advertises savedSearches.v1, so saved searches publish once every other device attached to the store advertises it. Deploy the sync server before the first client release that advertises it: the server validates the saved_search: prefix through the registry it is built from.
- The Caller's Box dialect reads the holds on a `form long wave` line through the decoder the long-wave balance uses, refuses a balance whose holds disagree, joins two consecutive forming lines, and keeps a bare long wave and a `for all` balance as text. The single-file promenade display states its rotation along the set, and ContraDB's reader reads it back.
- `form_long_waves` gains `whom2` and its `who` admits `unspecified` (contra taxonomy v40, unshipped; defaults unchanged). The Caller's Box dialect reads a bare `form long wave` as `form_long_waves`, decodes two-hand long-wave balances, folds a long wave's balance across a phrase boundary, reads a single-file promenade around the major set as `promenade`, and reads a choice of amounts (`(1 or 2)`) as the first amount, with the choice as the note.
- The CSV import reads the authors cell with backslashEscapes, so \, keeps a comma in a name; a cell with no backslash splits as before.
- The CSV import reads the tags and tunes cells through splitNameList, so \, is a comma and \\ a backslash inside a name; a cell with no backslash splits as before.
- The default_starting_program registry note says the key is legacy: shown as the first program template and copied into one at the first change to templates.
- The v41 to v42 step, and the check every open of a v42 file makes, add the nullable program_slots.placeholder_search_id column when it is missing; existing slots get NULL.
- rankSuggestions reads the difficulty curve at the position (before an alternate's primary when the candidate takes an alternate's place), and an overlap reason names the neighbour the move collides with rather than the first neighbour that has the move.
- `reparseImportGapFigures` and so `migrateEcdDance` count a bar range from where its figure starts, as re-read, when the phrase structure's phrases differ in beats per bar.
- ecdSequenceSpanIssue is now sequenceSpanIssue, in taxonomy/sequence_span.dart, and checks a square's sequences too; the figure index shares a square sequence's span among its untimed steps as it does an English one's.
- danceCardMusicLines prints the Barnes reference as typed; its render callback now applies to the meter and key only.
- ICalRecurrence.datesThrough lists only from its from date, tries only the days the rule can fall on, takes maxTries and returns null past it, and reports the tries spent counting a COUNT series' earlier occurrences. planCalendarImport bounds them by iCalCountWorkLimit per feed, offers a UID's overrides once however many series share it, matches RECURRENCE-ID and EXDATE values written in another form than DTSTART by local date and time, and reads an all-day series' UTC UNTIL written at 00:00:00 or 23:59:59 as its written date, and at any other time as its local date.
- parseICalFeed takes today and does not count one-off events already over toward maxEvents; ICalFeed.complete says whether the document closed, and canJudgeMissing requires it. ICalDateValue.tryParse refuses year 0000. Unfolding is linear in the line's length.
- Square taxonomy v1 (unreleased, amended): sq_right_left_through's renderTemplate gains {fullTurn}, which FigureRenderer writes as "with a full turn" in display and canonical text, and userFigureSeedFromMove takes as the copied flag's label.
- `splitCcEcdCountedLine` splits a Caller's Companion English line only when the line starts with a count or bar range (after an optional section label, `A1&A2` included), and not before a bracketed number followed by what it counts (steps, doubles, dancers, people, `and a half`). `ecdStatedCountPattern` (formerly private, now `@visibleForTesting`) and the section-label prefix of the bar-range pattern no longer backtrack quadratically on a long run of spaces.
- `mapCallersCompanionDance(englishDances: true)` reads a Square-typed dance as `DanceForm.ecd` with `FormationShape.square` (or `circle` for a big circle), keeping the source's formation words, start and direction as the detail and its SubType's repeat order. An English dance's contra `circleMixer` shape becomes `FormationShape.circle`; only a Circle Mixer Type, or a text-export formation that says "mixer", sets `mixer`.
- `dedupeTitleKeys` and the dedupe index also key a title without a date `splitCcNameTail` finds; `mapCallersCompanionDance` reads an English `scatterMixer` shape as `FormationShape.other` with the detail "Scatter mixer".
- `mapCallersCompanionDance` takes such a date off the title: a plain year becomes `composedOn` when `DateComposed` is blank, and any other tail is kept in `callingNotes` as `From the title: …`. Both Caller's Companion adapters' discovery labels drop the date too.
- allowedValues gives a combination's group-of-dancers parameter that fills no slot the groups of the combination's own form (ecdSelectors for ecd, as userFigureDancerChoices does), instead of contra's for every form.
- `canonicalize` does not report a dialect's own role words, or their possessives, as discouraged.
- `FigureRenderer.moveWordingTemplate` seeds an English Country Dance movement's wording that saves as it stands and reads as the movement does by default: each switch group (`[{?flag}words]`) becomes the condition `[if flag then words]`, and the template's own choices (a run of changes with no count, a hey with no `who`, a forward and back with no direction) become conditions too. A wording of an ECD movement now reads its slots in ECD's words ("back to place") and leaves no space before a comma.
- A wording condition on an ECD `who` (a list of dancers) is empty when the list names nobody; it read as filled before.
- `withReimportedChoreography` takes the incoming dance form when it takes the incoming figures, fills an empty meter and key from the incoming dance, and keeps the existing formation when it takes neither and the forms differ.
- `ecdBeatsPerBar` reads a text naming meters of different bars as no stated meter.
- `migrateEcdDance`, `migrateEcdDanceForStorage` and `EcdDanceMigrator` take the dance's `meter` and `phraseStructure`, so a re-read bar range counts by them.
- ecd_cast takes the parameter shape of contra's cast (#770, ADR-006 §9.4), amending unreleased ECD taxonomy v1: direction is left/right (the shoulder turned over)/up/down, places is new, where is removed, and destination adds top and bottom. An unstated direction reads "cast back", and a stated shoulder is always shown.
- Add the ecd_hand_cast alias of ecd_gate, pinning nothing and listed as a move of its own.
- The ECD line reader reads casts in the new shape (cast off is down one place unless the line states a count or an end; clockwise is the right shoulder) and reads "hand cast" as ecd_hand_cast. It never assumes a shoulder from a role.
- `parseEcdFigureLine` reads `cross … and go below` as `ecd_change_places` (hand right, or the cross's stated side) then the cast; a couple's `pass P by <side>` as `ecd_change_places`; `face P`/`face N` on a turn single as its note; a `(PR, NL, …)` note on rights and lefts or a circular hey as `whom` and the first `hand`/`shoulder`; `lefts and rights`; and `cross by <side>` as the cross's side.
- `splitEcdBarRange` counts a line's further bar ranges that follow on from the first and reports `several` and `firstBars`; `ecdBarCount` counts them all, or the first range's bars when all would pass 64 beats, and reports `several`; `parseEcdFigureLine` and `parseFreeTextFigureEntry` keep such a line as text.
- `ccMusicMeterAndKey` takes a meter after its own word first, otherwise skips a number after a track, disc or page word or followed by `of`, and reads an opening `A` before a meter and a lower-case word or a kind of tune as no key, taking an `in G` key instead; it no longer slows down on a Music text with a long run of spaces.
- `ecdFormationShapes` includes `FormationShape.longways`, and `ecdFormationFromContra` maps `becketCw`/`becketCcw` to `longways` with the detail "Becket" / "Becket CCW".
- `ecdRingDancers` takes the formation `detail` and reads a longways set described as a Becket as a ring of four; `parseFreeTextFigureEntry` takes `formationDetail`.
- The meter, key and interpreter matches of an All fields search, and the Author scope's new interpreter match, compare folded values.
- danceToPlainText counts an English dance's figures in bars.
- The search index places the untimed steps of an English sequence by an even share of its span, rather than at the sequence's start.
- `parseFreeTextFigureEntry` reads a line with the ECD grammar when its taxonomy is ECD's, `mapCallersCompanionDance` does so for an English dance, and `reparseImportGapFigures` does so when given ECD's taxonomy.
- `CcFigureLineCache` keeps an English dance's lines apart, per ring size (`lookup(line, ecd: true, ringDancers: n)`, `remember(..., ecd: true, ringDancers: n)`).
- `legacyRoleSynonyms` reads `gentleman` and `gentlemen` as `role1` and `role1s`.
- DanceRepository and CompendiumRepositories take an optional taxonomyForForm, with which a dance's import-gap lines are re-parsed by its own form; exports' default renderers use the any-form taxonomy.
- userFigureSeedFromMove seeds an ECD movement's dancerList parameter as a dancerSet with no default, the kind a figure of the user's can declare.
- ParamOpposites.of gives the dancerSet and dancerPair values top, bottom, ends, middles, leftFile, rightFile, firstDiagonals and secondDiagonals their opposite (_englishPairs, inside _dancerOpposite). ParamVocab.pairInverse is unchanged, and none of the eight is in ParamVocab.dancerSets, so contra, square and unknown forms are unaffected.
- Contra taxonomy v40: `pass_by` is an alias of `pass_through` pinning the new `passType: by`, listed as a move. `pass_through` gains `who` (default `unspecified`) and `passType`; `where` keeps its `along` default, and the alias keeps `who: neighbors` and `where: unspecified` for an omitted param through the new `MoveAlias.defaultParams`. Adds `Taxonomy.defaultParamValue`, `ParamSpec.requiredOnEntry` with `Taxonomy.unstatedRequiredParams`, `keepOmittedMeaning`, which `applyParamChange` runs when a change re-routes a figure, and `Taxonomy.isParamNamedById`, the param a figure's id already says, which Settings' per-move defaults and Advanced search do not offer.
- `dialectForDance` also drops, for a dance that `requiresLarksRobins`, each of the reader's move substitutions, move wordings and wording branches that holds a gendered role word (gent, gents, gentleman, gentlemen, lady, ladies, woman, women; not “man” or “men”, which are everyday words in German, Danish and Dutch). It returns a copy even when the reader's role terms already say lark and robin, whenever it drops one; the dialect passed in is never changed.
- `Taxonomy.dropUnstatedParams` also drops an unstated `rory_o_more.twoPlaces`.
- FigureRenderer names the nextNeighbors set "second neighbors" (singular "second neighbor") in every display path, including displayToken, wording-condition values and dancerTerms, under every dialect. The canonical render keeps "next neighbors", so canonicalText, the FTS index and the dedupe key are unchanged, and no taxonomy version moves.
- seriesDancerWords and the ECD free-text reader read "second neighbor(s)" as nextNeighbors alongside "next neighbor(s)", so free-text entry reads the display's wording back. "second partner" is still unread.
- A wording condition reads the next neighbors by any of "next neighbor(s)" and "second neighbor(s)", under every dialect, including one that sets its own word for them.
- sequenceExceedsPhrase takes the sequence's startBeat and measures it against the phrase it starts in; the sequence_exceeds_phrase warning's limit and limitStart are that phrase's length and start. The Caller's Box adapter groups a named compound only when it fits the phrase it starts in.
- Square taxonomy v1, amended before release: sq_forward_and_back takes goBack (default true; off, 4 beats) and sq_promenade takes direction (spinDirection, default counterclockwise, silenced in the display); a wrong-way promenade is direction clockwise, so variant no longer offers wrongWay.
- parseFreeTextFigureEntry and reparseImportGapFigures yield only figures of their taxonomy's form: a line that reads only as another form's calls stays custom.
- The Caller's Box figure dialect reads `Hey 1/8 (<pair><side>)` as `pass_by`, `As couples, … do si do` as `do_si_do` with an `as couples` note, `… Jersey twirl` as `california_twirl` with a `Jersey twirl` note, and the adapter's double-slice fold accepts `N<k>` then `N<k+1>` as well as `S1` then `S2`.
- The Caller's Box adapter folds a short-wave or pass-the-ocean forming line, a balance-wave line and a slide into the forming figure (the balance line's holds, no `balance`) and a balanced `rory_o_more`.
- The Caller's Box adapter folds a `<role> go forward` / `<role> bring back partner|neighbor` pair into `give_and_take`, and reads a `<role> balance long wave in center` line that nothing else claimed as `balance` with a `long wave in center` note.
- The Caller's Box figure dialect keeps a hey pass list's trailing `~` as the hey's note clause `last pass partial` instead of dropping it.
- The Caller's Box figure dialect reads a neighbour number before a role pair (`N2 role1s …`) as the role among those neighbours (`nextRole1s`, `prevRole2s`) when the pair does the figure together (a fixed list of pair moves: swing, allemande, do si do, chain and the like), as the numbered neighbours in `whom` or `who2` when the figure is done with a neighbour, and otherwise as the role pair with a `with` note; a role-pair clause ending in a lone `[with N0]`–`[with N4]` reads the same way. It also decodes `SRN` (same-role neighbours) in hey pass lists and keeps `with hands` and a trailing `[with …]` as the hey's note, and reads a nested wave annotation on pass the ocean.
- The figure parser keeps a right and left through's neighbour tag (`with neighbor N2`, `with N3`) as a `with N2` note, combined with the same-role note when both apply.
- The Caller's Box adapter's in-centre follower takes `who` from a role-prefixed balance (`<role> balance long wave in center`) after a bare `form long wave`, so the pair folds into `form_a_long_wave {who: <role>, balance: true}` instead of leaving the balance custom.
- The figure parser keeps a shift's or bare slide's destination tail as the note; The Caller's Box adapter folds a one-role slide after a balance-wave line (no bracket, `past each other`, or a bracket naming a dancer of that role, and a balance that does not name another centre or hand) into `rory_o_more` with `who` set to that role, and any other one-group slide (`Ends slide …`, `(past N)`) with `twoPlaces`.
- The shared figure grammar and the ECD grammar read a clause-final `turn around` as `turn_alone` (a dancer before the phrase is `who`; one after it declines), and The Caller's Box dialect no longer keeps a `role1s/role2s turn around` clause as a note; a single `with …` note on a turn alone straight after a star moves to the star.
- `chain.who` takes `prevRole1s`, `prevRole2s`, `nextRole1s` and `nextRole2s` (taxonomy v40, unreleased), and `chainHandForWho` gives each its role's hand; both chain readers accept them.
- The Caller's Box dialect reads a neighbour number before a role whose figure already names numbered neighbours as its counterpart without a contradicting note: the same set is read as written, another set makes the number name the role, as the role token only when the pair does the figure together and otherwise as the note `N2 role1s`; an explicit `N1` counts as a named set. The program matrix's role split puts the numbered roles in their role's column.
- The Caller's Box adapter carries a balance-wave line's centre, hand and sides back to a `form_short_waves` or `pass_the_ocean` that ends the previous phrase when the balance and the slide after it fold into a `rory_o_more`, as it already does within one phrase.
- A walk-forward pass through that names its subject (`Women walk forward to N2`, `… walk forward; form wave of four with <dancer>`) structures as `pass_through` with `who` unstated and the subject, in the source's words, leading its note (`role2s to n2`, `role2s walk forward`), in both the shared figure parser and The Caller's Box front end.

### Fixed

- readTextDocument folds the prose paragraphs under a single `#` dance in one pass, not with a removeAt per paragraph, so a file of many paragraphs is no longer quadratic to read. The output is unchanged.
- resolveSavedSearch reports a stored figure parameter the Advanced panel does not offer because the figure's id already names it (Taxonomy.isParamNamedById, such as a pass through's passType: by) or because that value is stored under an alias listed as a move (a forward and back's formation: longLines, stored as long_lines), instead of resolving it to a filter that can never match.
- Import a Caller's Box `PhraseStructure` that is a valid formula followed by one parenthesised note as the formula, adding the note to the calling notes as `Phrase structure note: …`. A formula that is still unreadable without the note keeps the warning and the standard structure.
- SavedSearchRepository.delete now runs its use check and the removal in one transaction, so the check can no longer pass on a use written between the two. A use written after the removal is still possible, and dependents still handle a missing saved search.
- EventRuleRepository.create, and save when it changes a rule's saved search, now throw SavedSearchGone, writing nothing, for a saved search that is not stored. A rule written by sync or a restore, an Undo, and an edit that keeps a search deleted since are not checked.
- The shared figure grammar reads `[who] pass by [[the] side [shoulders]] [direction]`, the direction as the display words it (`across`, `along`, or a `displayDirectionPhrases` phrase), in that order and with nothing else on the line, as `pass_by` in every front end, and the lone-letter spelling covers `pass by L`. After a ContraDB subject, the ContraDB dialect's pass by reader also takes `the <side> shoulder(s)` and `L`/`R shoulder(s)` as the shoulder, and a bare `[the] left|right` or `L`/`R` when nothing but `across`/`along` follows; a bare side with more after it declines the line (#2591).
- The ContraDB dialect's pass by and trade by readers decline a line when they read no shoulder and the first word after the move (past `on`, `the`, `to`, `your`, `along` or `across`) names a side (`left`, `right`, a lone `L`/`R`, or `left-…`/`right-…`), so it stays text rather than a defaulted shoulder beside that note; a side further into the note is kept (#2591).
- readEcdLineFigures, moved from the CSV importer to ecd_figure_parser, reads one English line as an import does. danceCardFigureLines checks an English dance's join with it, and joins in a free-form dance except into its only line.
- danceCardFigureLines writes a figure that stores beats 0 on the line of the figure before it, joined with "; ", when the line's first figure stores a count above 0, the figure before it has no note or progression mark, and the joined line reads back as an import reads it as the same moves, one each. With mixedMeterInBeats, which the dances CSV export passes, an English dance whose phrases differ in meter counts its figures in beats. FigureTextLine gains sharedBeats, cardText and progression for a line in the card's form, read with readFigureTextLine.
- The CSV importer reads an English row's count in bars in beats by the meter its Meter cell states, keeps a leading numbered dancer that is not written as a label, and splits a one-line cell with splitTopLevel.
- BeatSpan.overlaps treats a zero-length span as the beat before its start (beat 0 at the start of a dance), as labelForFigure labels a zero-beat figure at a phrase boundary, instead of the beat at its start.
- The CSV importer keeps the counts a `;` line's clauses state on their own figures, where the fan-out reads one plain figure per clause; any other line reads as before. Insert-button shorthand seeding passes laterClausesShareLineCount.
- The CSV importer reads an English row's lines with parseEcdFigureLine, retries a line that reads with a custom in CsvValueVocabulary.dialects' role words, and reads off a named phrase's label alone when two spaces follow it. danceCardFigureLines checks a join in the card's dialect.
- Bracket notes from The Caller's Box ("[with N2]") keep the source's dancer words instead of the dancer-set token.
- classifyFormationSetName keeps a bracketed couple order in the qualifier.
- Hoist the English parser's per-call regular expressions; the hot-path RegExp gate now checks ecd_figure_parser.dart and ecd_bars.dart.
- The Caller's Companion mapping gives a square dance a square shape (`square`, `circle` for a big circle, or `other`, ADR-007 §8.1) instead of `other` with detail "Square" or a contra shape.
- The Caller's Companion mapping reads a `.USR` English dance's own formation description as a square set only when it starts with "square" or names no shape besides a start word; otherwise it keeps the shape it names, with the description as its detail.
- withReimportedChoreography takes the incoming phraseStructure with the incoming figures when the existing dance has the standard structure (''), as it already fills an empty meter and key.
- FilterCompiler matches each free-text word also with no move name or keyword rewritten (its role words still canonical), and DanceRepository.searchText matches the query's role-canonical words too, so a move keyword no longer hides text typed in its words.
- FilterCompiler also reads a phrase kept whole only by an English or square move's name or keyword word by word, as a contra-only search split it; contra's own names and keywords, those added since v0.10.0-beta included, still count as one phrase.
- splitFigureTextLines keeps a leading C1 or C2 that is followed by corner or corners.
- parseFreeTextFigureEntry keeps an English line whose leading number counts hands or dancers as custom with no beats, and keeps an English bar-range line whose rest reads with a bare count of its own whole.
- The Caller's Box long-wave follower leaves a bare long wave unchanged when a role's in-centre balance line says more than the exact line.
- requiresLarksRobins matches the Fifer exception by the words of each credit in an author name.
- A link (CommitAction.link) keeps the linked-over dance's meter and key when the incoming record has none.
- The CSV import reads a formation's detail after ' — ', defaults a missing formation to its form's first offered shape, folds an indented line under a figure into that figure's note, keeps a figure line longer than maxFreeTextEntryLength as text unparsed, and folds new choice options by case.
- The Caller's Box figure dialect blanks (…) and […] annotations in time linear in the line.
- guardCsvFormula doubles a value's own leading apostrophe before a formula character, so unguardCsvFormula gives the value back.
- Opening a database already stamped schema v42 now adds any v42 column it lacks, so a file stamped by a pre-release build before later columns joined v42 no longer fails to read its dances.
- Render the other pair's ricochet in a hey no pair starts as "others", and read a hey's displayed ricochets back for any starting dancer when its second pass is unspecified, including the display-only names (`third corners`, `opposites`, `third role1` …) and a half hey's second clause that starts with `first` or `second`.
- Check set shapes (quadruplet, triplet, triple minor) before the proper/improper/indecent words, and triplet before triple, in the Caller's Box, ContraDB (JSON and HTML) and Caller's Companion text formation mappers; keep the start word as the formation detail.
- A figure's plural subject (such as a hey's first pass) and a wording condition on a dancer param show a role selector in the dialect's role words ("head larks") instead of the canonical token.
- The Caller's Box adapter's trailing balance-wave fold keeps a balance line's dancer word as the note's first part (its canonical token) when the folded figure has no `who` to state it.
- The Caller's Box adapter puts a bare `form long wave`'s whole line back as custom text when the in-centre balance that would decide it (#2331) is refused, within a phrase or across one; where the line cannot be found whole, the wave stays the bare long waves.
- mergeDanceCandidates (fresh-attach dedupe and a review's Merge) takes meter, musicalKey, interpretedOn, barnesReference, formation.improper and the square fields from the latest copy (for barnesReference and formation.improper, the latest copy of the merged dance's form) only when that copy holds at least one field added after v0.10.0-beta (those, alternateTitles or interpreterIds); otherwise each comes from the most recent copy that holds it. A latest copy from an older build cannot know them, so it used to clear them all (sync-spec §6.7, "Which copy speaks for them"). Wire bodies and content hashes are unchanged.
- mergeDanceCandidates takes formation.improper only from a copy of the merged dance's form, as it already took barnesReference (formHasImproperFlag): a newer copy of another form leaves the survivor's mark alone (sync-spec §6.7).
- Device Sync reads a program body's missing dialectName, payMinorUnits, payCurrency, archivedAt, startMinute, endMinute, lessonMinute, arrivalMinute, calendarEventKey, calendarEventFingerprint, calendarWrittenAt, calendarFlag and eventRuleIds, and an event rule body's missing nickname, as empty (omittedProgramDefaults, omittedEventRuleDefaults), as it already did for a dance's omitted defaults. The receiver used to keep its stored value for a key the sender left out, so un-archiving a program, clearing its times, pay, dialect or calendar flag, removing its last event rule, or removing a rule's nickname did not reach other devices, which then held different bodies at one updatedAt. Wire bodies and content hashes are unchanged.
- Natural-key reconciliation (sync-spec §6.6, "The remap") now rewrites every live saved search this build can read from a losing tag, author, difficulty level or custom field id to the survivor, as ReferenceEditRepository.merge does, and remaps an inbound saved search that names a losing id id_aliases holds. Each rewrite is stamped one tick past the search's own updatedAt or now, whichever is later, and published. SavedSearchSpec.movingReferences now also moves the Level filter and the custom-field filters; SavedSearchRepository.moveReferences stamps each rewrite that way when given no at; SettingsRepository.updatedAtOf reads a live setting's stamp.
- The Caller's Box adapter's trailing balance-wave fold keeps what an undecoded custom balance-wave line says after its balance phrase (`[dancer] balance [the|a] [long|short|ocean] wave[s] [of four] [in the center]`) as the folded figure's note. A line whose phrase names a wave the figure is not (`short` on a long wave, `in center` on a wave of four), whose head is not that phrase, or whose rest is longer than `kMaxClauseNote`, refuses the fold and stays custom.
- CallersCompanionUsrImporter.commit rebuilds a re-imported program from the stored one and takes from the file only what a .USR file says (and the Draft status, as before), so dialectName, pay, eventRuleIds and the calendar fields (calendarEventKey, calendarEventFingerprint, calendarWrittenAt, calendarFlag) are kept, and so is a field Program gains later.
- splitCcNameTail finds the gap before a Name's date in time linear in the Name's length; one pattern with two whitespace quantifiers sharing a run backtracked cubically over a long run of spaces no year follows.

### Removed

- Retire on-disk schema version v39: `kMinSupportedSchemaVersion` is now 40, the schema `v0.8.0-beta` shipped. The v40 upgrade step, the v39 schema dump and generated schema class, and the v39 release fixture are deleted; the floor fixture is now `v40.sqlite`, captured from `v0.8.0-beta`.
- PhraseStructure.longestPhraseBeats, which nothing uses any more.

## [0.11.0] - 2026-11-16

### Added

- Add the `amount` param to `figure_8` and `poussette` (taxonomy v39): a `ParamKind.rotation` opting into the `unspecified` sentinel, read only while `fraction` is `other`. Add `fractionAmountParam`, `fractionParamsForAmount`, `fractionTokenForAmount`, `isFractionAmount`, `statedFractionAmount`, `hidesFractionAmount`, `offersFractionChoice` and `kFractionOtherSeedAmount`.
- Add `ParamBeats.beatsPerAmount` and `ParamBeats.derive`: `figure_8` derives 16 beats per full amount for an `other` fraction, and validation no longer flags a derived count as atypical.
- Add `taxonomyV39CanonicalRebuildDoneKey`, a one-time canonical/FTS rebuild listed in `oneTimeRepairMarkers`.
- FigureRenderer.dancerTerms: the forms the renderer prints for every dancer and role token under a dialect, for display that sets dancers apart in a rendered line.
- Classify the calling_card_print setting (whether calling cards are offered, their size and layout) as a shareable app-user preference.
- DanceCardContent.formation and DanceCardContent.level: the formation and level labels on their own, gated by their DanceShareField like the rest of the card.
- Add an optional container title: `params['title']` (`containerTitleKey`) on a meanwhile, modifier or sequence, read through `Figure.containerTitle`, set by the container factories' `title` argument (or `extraParams['title']`), and normalized by `normalizeContainerTitle` (whitespace collapsed, trimmed, clamped to `kMaxContainerTitleLength`, 80) in the factories and the figure codec; a blank or non-string title is not stored.
- Every `FigureRenderer` render of a titled container, `renderCanonical` included, opens with `<title> - `, the title shown through the free-text role substitution.
- Add `ParamKind.number`, a whole number 0–99 rendered as its digits alone.
- Add the `double` flag to `figure_8` (taxonomy v39, display wording only: canonical text and beats are unchanged; stored only while true, so no other figure 8 gains a key), with a `{double}` and a `{cast}` display slot, and read the double wording back in the ContraDB display dialect.
- Add the `forward_and_back` move (taxonomy v39): `formation` (a `ParamKind.choice` of `forwardAndBackFormations`, default `longLines`), `goBack` and `beats`, with long lines' `goBack`-driven beats. Add `forwardAndBackFormations`.
- Add `MoveAlias.listedAsMove`: such an alias is offered where moves are and aliases are not, and a dialect's name and wording for it apply to it while its target's never do. Set for `long_lines` only.
- Add `Taxonomy.withoutListedAliasPins`: the params a figure stores without the value an alias listed as a move pins. The dance repository's write-time routing, the free-text read-back and `switchUserFigureUsesIn` (which also routes a use switched to long lines to `long_lines`) apply it, so a `long_lines` never stores `formation`.
- Add `savedMatrixConstraint`: a matrix column or compound step on `forward_and_back` stating `formation: longLines` is saved on `long_lines` without it.
- Add the `hey_for_three` move (taxonomy v39): the `dolphin_hey` params, template, beats (default 16, `goodBeats` `[16]`) and display wording, except that `who` takes only `ParamVocab.singleDancers`, as `whom` does, defaulting to `twosRole2`. Canonical text is `<who> hey for three <shoulder>`, with a glossary definition.
- Add `readDisplayedHeyForThree`, which free-text entry alone calls to read a hey for three's display line back, under its name or `hey for 3`; free-text entry also reads a bare `hey for 3` as the move. No import grammar reads either.
- Add `FormationShape.progressedImproper`; Callers Box imports of "Duple Minor - Progressed improper" now keep it as a first-class shape instead of reading it as Improper.
- Add `includeTitle`, `includeCallerBand` and `includeDateVenue` (default true) to `programToPlainText`, and `includeCallerBand` and `includeDateVenue` to `programHeaderLines`. With no header lines left, `programToPlainText` no longer starts with a blank line.
- Add the `starburst` move (taxonomy v39): `direction` (`spinDirection`, default `counterclockwise`), `travel` (`ParamKind.number`, default 1), `who` (`dancerSet`, default `role1s`), `whom` (`dancerPair`, default `partners`) and `beats` (default 8), with search keyword `dolphin loop` and a glossary definition. Canonical text is `starburst <direction> around <travel>, <who> lead <whom> out of the set`.
- Add `readDisplayedStarburst`, which free-text entry alone calls to read a starburst's display line back; no import grammar reads it.
- Add `threesRole1`, `threesRole2`, `foursRole1` and `foursRole2` to `ParamVocab.singleDancers` (taxonomy v39), at the end of `ParamVocab.dancerSets`. They display as `third`/`fourth` and the role's singular term, and free-text entry reads them back. `figure_8.lead` and `dolphin_hey.whom` take all eight single dancers, and The Caller's Box codes `M3`/`W3`/`M4`/`W4` map to the new four (`dancerWords`); ContraDB never names them, and the ContraDB advanced filter does not send them.
- Add the `trade_the_wave` move (taxonomy v39): `sides`, `center`, `centerHand`, `axis`, `balance` (stored default false, entry default true) and `beats` (4, or 8 with the balance, by `paramBeats`). Canonical text is the move name alone; the display line names the dancers who trade as the opposite of `sides` (`ParamOpposites`) and the side hand as the other hand.
- Free-text entry reads a displayed trade the wave back as that figure; the import grammar still keeps a bare `Trade the wave` as custom text, and the ContraDB advanced filter refuses a `trade_the_wave` leaf.

### Changed

- Render an `other` fraction as its amount (`1½`, `two`, `one and a half` verbose), or as `an unstated amount of` (`unstated amount` in canonical text) when it states none. The poussette's verbose rendering now uses the spelled-out fraction words.
- The ContraDB adapter keeps a quarter-step `half_or_full` amount up to 2.5 as `other` with `amount`; the figure parser reads a mixed amount (`1 1/2`) for a figure 8 or poussette; the display read-back reads the new wording.
- `applyParamChange` seeds the amount when the fraction becomes `other` (unless `seedFractionAmount` is false, as compound expansion passes), drops it for a named fraction, stores an amount a named fraction states as that fraction, and refuses a non-numeric amount; the rule is also public as `applyFractionAmountChange`. `Taxonomy.entryParams` no longer seeds the `amount` default, and `skipsMoveDefault` keeps a saved `other` or amount per-move default from being applied.
- `figureSnippetSignature` and `figureCanonicalKey` include the amount only while it is stated, so every key a pre-v39 figure had is unchanged; the v1 snippet-signature migration renames a legacy `amount` only for `orbit`.
- The calling_card_print setting's classification note mentions that it also records whether cards print several to a page.
- The Caller's Box adapter groups an unknown compound parent whose children all structure (#295) into one sequence titled with the scrubbed parent name, after the cross-line merge and only when every figure the block emitted came through it untouched, the block has two to four figures that a sequence may hold and fits the dance's longest phrase, and the name fits a title unchanged. Otherwise it keeps the flat reading, the name a note on the first child.
- `figuresCanonicallyIdentical` and `diffFigures` compare a top-level sequence as its steps, so a dance whose figures differ only in grouping (or a group's title) is identical, and a changed step inside a sequence is reported as that step. `figureCanonicalKey` is unchanged.
- `long_lines` is now an alias of `forward_and_back` pinning `formation: longLines`, with `inversePairId: forward_and_back`, so `resolvedMoveId` routes between the two on `formation`. Its canonical text (`long lines`) and display lines are unchanged; its effective params gain `formation: longLines`. Free-text entry's typed names and the figure editor's move pick start a figure under the id it is stored with, so a bare `forward_and_back` starts as `long_lines`.
- Render a `forward_and_back` as `<formation> forward & back` (verbose `forward and back`), or `<formation> forward` without `goBack`; canonical text is `<formation> forward and back`. The renderer's camelCase humanizer, and the app's `humanizeToken`, break before a capital that starts a word after a one-letter word (`inARing` → `in a ring`).
- Free-text entry reads a displayed forward and back back as that figure; the import grammar is unchanged.
- Program matrix parameterized and compound columns whose base move is an alias match its target with the alias's pinned params added, and a column for an alias listed as a move is labelled by the dialect's name for that alias.
- `figureSnippetSignature` of an alias listed as a move is its own id without its pinned params, so every `long_lines` keeps the signature `long_lines`.
- `FilterCompiler` never maps an alias's id through a dialect's move names, as it already did not a move's.
- The ContraDB advanced filter refuses a `hey_for_three` leaf: ContraDB has no such figure.
- `programSlotLine` no longer appends the `[performed]` marker for a slot with `performedAt` set; remove the now-unused `ProgramExportLabels.performed` field.
- The ContraDB advanced filter refuses a `starburst` leaf: ContraDB has no such figure.
- `circle.places` and `star.places` admit `ParamVocab.unspecified` (taxonomy v39), and `ParamKind.places` now accepts the sentinel wherever a spec lists it in `choices`, as `ParamKind.rotation` does. It renders as nothing, and a star's grip clause drops its closing dash when no count follows.
- A compound places param bound to `circle.places` or `star.places` admits the sentinel (from the slot's `paramDomain`), and one bound to no slot admits it too, as an unbound rotation does.
- `describeFigureSignature` reads an `unspecified` token back for a numeric param that admits it, instead of falling back to the raw signature.
- `validateUserFigure` adds the parameter's `index` to the data of each per-parameter issue, so an editor can mark the row at fault; of a key taken twice, the later parameter is the one reported.
- `userFigureSwitchTargets` offers a `ParamKind.number` target for a `ParamKind.places` parameter, as well as one of its own kind; the value is kept as it is. A number parameter still never maps onto places.

### Removed

- Retire on-disk schema versions v35–v38: `kMinSupportedSchemaVersion` is now 39, the schema `v0.7.0-beta` shipped. Their upgrade steps, schema dumps, generated schema classes and the v35 and v38 release fixtures are deleted; the floor fixture is now `v39.sqlite`, captured from `v0.7.0-beta`.

## [0.10.2] - 2026-11-12

### Added

- Add `CompendiumRepositories.oneTimeRepairMarkers` and `owedOneTimeRepairs`, which report the one-time repairs a database still owes so a caller can snapshot it first.

### Fixed

- The Caller's Box `Circulate: <X> cross, <inverse X> loop [left|right]` reader accepts one trailing `[with <dancer>]` or `[around <dancer>]` bracket, keeping its canonical text as the figure note; other brackets, unresolvable dancers and malformed definitions still read as custom.
- ArchiveRestorer.restore takes backupCreatedAt and stamps the records it writes there, clamped to now, instead of at restore time; SettingsRepository.setFromRestore/removeFromRestore and the glossary and figure-note restore writes stamp the same way, with a non-causal existence stamp (sync-spec §6.11, amended 2026-11-11).

## [0.10.1] - 2026-11-10

### Added

- anyFigure, a figure query that matches every figure, and its translation to ContraDB's any-figure wildcard.
- Add customNumberText, the one formatter for a custom number field's value: a whole number without its trailing ".0", at any size, shared by the search index, the dance screens and the editor.
- translateDanceFilterToContraDb translates a figure leaf's parameters onto ContraDB's positional filters and reports the ones it left out in ContraDbAdvancedExpression.ignoredParams.
- Add translateDanceFilterToContraDb and buildContraDbFilterBody to build ContraDB filter expressions from an Advanced search tree.
- parseContraDbNumberMatching reads the whole match count from a ContraDB search response.
- Add SettingsRepository.keysWithPrefixNewestFirst, listing keys by their last write.
- Add CallingHistoryTracking and the matching SQL and Dart date helpers, so the Called filter's recency window and the history order can each be gated on dated and performed slots.

### Changed

- ContraDbAdvancedUnsupported.figureDetail now means a phrase section only; figure parameters no longer refuse a figure.
- ThenFilter now matches a figure that immediately follows another, wrapping from the last figure to the first, instead of any later figure.
- ThenFilter pairs the only figure of a one-figure dance with itself, matching ContraDB, while two different concurrent sides of one container still never pair.
- CalledFilter.since now dates a slot through CallingHistoryTracking: by default only programs with an event date have a recency date. DanceCallingRecord.recencyDate is now a method taking the same flags.

### Fixed

- The shared figure grammar reads `<who> balance & box the gnat` (and swat the flea) with the balance set, and free-text entry gives such a box 8 beats when it is the line's only figure and the line states no count (a count in bars, or one too long to be beats, leaves it at 4) (`withBalancedBoxBeats`). The ContraDB figure reader reads `<who> balance & Rory O'More <side>` with the balance set, so free-text entry and the combined reader read it too, but the Caller's Box reader does not.
- The shared figure grammar reads the display's dancer names as subjects: the neighbour, partner and shadow series (`prev neighbor`, `next partners`, `second shadow`, from `seriesDancerWords` in `dance_vocabulary.dart`), `same roles`, `centers`, and `first`/`second` before a role word. The ContraDB figure reader reads the series names too. A plain `centers trade`, with no side, is still not read as a pass by in the shared grammar.
- The ContraDB figure reader reads the app's display wording for a gate (`_gateDisplay`, which also reads the display's one-word `counterclockwise`) and for a courtesy turn's `to face` clause. A gate line that states only a subject, or a Caller's Box shape without both direction and turn, is left to the existing readers, so imports read those as before. Free-text entry alone reads a courtesy turn's displayed `whom` (`readDisplayedCourtesyTurnWithWhom`), so imports still leave `whom` out unless a source states it, and its dancer-before-a-name lookup takes every subject the display writes. The display's facing phrases moved to `displayFacingPhrases` in `dance_vocabulary.dart`, shared by the renderer and the readers.
- The ContraDB figure reader's hey reads a displayed direction after `hey`, the partial-length `until` clause (with its named `meetTarget`), and the display's subjects; its dolphin hey reads the display's subjects. The shared grammar reads a circular hey with no extent as four changes, which reverses its earlier rule that such a line stays text, and reads the display's direction phrases after the shoulder.
- Free-text entry (`parseFreeTextFigureEntry`) retries a line with the dialect's role words, and then with the built-in role terms read by their meaning, not only when the line as typed reads no move, but also when it reads one only by leaving a note or an unread part. In that second case a retry is taken only if it reads the whole line, so a line read as typed keeps that reading unless the role words account for all of it. A meanwhile whose parts are all unread now counts as reading no move. A Leads/Follows line such as `half poussette - leads pull neighbor back then left` read as a bare poussette with the rest as a note, because `leads` is not one of the built-in role words the import scrub knows; `leads dance out while follows dance in …` split into two unread halves. Both now read back, which leaves only the deliberate exceptions in the Leads/Follows round-trip list. Imports are unchanged: they do not go through free-text entry.
- The ContraDB figure reader reads the app's display wording for a poussette, zig-zag and figure 8 (`_poussetteDisplay`, `_zigZagDisplay`, `_figure8Display`) and the display's subjects and `others` in a box circulate's cross-while-loop clause. It also reads a swing's displayed ending facing (`_swingEndFacingDisplay`, a whole line only), a promenade's displayed direction (in both the ContraDB and shared readers), a `single file circle`, a counterclockwise facing star, the display's subjects in a revolving door, give and take, facing star and the halls, and a hall's "forward then backward". ContraDB's own poussette reader now maps "back then left" to clockwise, as libfigure writes it (the poussette's turn is its `spin` parameter, whose clock wording writes `true` as "clockwise", and `poussetteWords` writes `true` as "back then left"); it read the sides reversed, and the ContraDB search translation's poussette mapping, inverted to match it, is un-inverted. Not read on purpose: a hall's "bend the line" ender, which ContraDB's own tests keep as a note; a figure 8 with no direction (`where: none`) and a box circulate without its balance, whose ContraDB and beat-implied readings this would override. The display's singular subjects in a take are read only on a whole line, and a figure 8 display line only with its own between pair and a single-dancer lead, so an import's custom lines are not newly force-matched. A trailing display direction is now read only where it ends the clause, so `facing up the hall` after a pass through, chain, pull by or right left through stays a note.
- The ContraDB figure reader reads a displayed direction after pass through, right left through, chain and pull by; the display's singular subject for pass by when its shoulder is stated; cross trails' display subjects, directions and `passing … shoulders` clauses, declining a second pass by the same shoulder; and slice's `one dancer` and return clauses. A bare `slice left` is still read at the default return, since whether ContraDB means `none` by it is not established.
- The ContraDB figure reader reads the app's display wording for a square through (`_squareThroughDisplay`, the whole pull sequence, declining a second pull by the same hand), a mad robin (`_madRobinDisplay`, reading a line without the in-front clause as `who: unspecified`) and a butterfly whirl's spin. A bare `mad robin` is left to the name lookup, which gives the move's defaults. Two import-side effects: a ContraDB square-through line in this wording is now read whole, so it no longer keeps what followed the first pull's hand (`pull by left`, or `pull by left, then repeat` for four places) as a note; and a mad robin line without an in-front clause (`mad robin clockwise`, `mad robin 1½ around`, `… around neighbor`), which stayed custom, is now structured with `who: unspecified`.
- The ContraDB figure reader also reads the app's display wording for `pass_the_ocean`, `form_short_waves`, `form_long_waves` (with `facing`, the pair held and the balance) and an in-place `form_a_long_wave`, and its `dance in to a long wave` subject takes `third corners`, `opposites` and the singulars `neighbor`, `partner` and `shadow`. The display readers read only a whole line. `<who> form a long wave in the center` is now `in: false, out: false` with its stated balance, where the taxonomy defaults used to make it a balanced dance-in. The display's direction phrases moved to `displayDirectionPhrases` in `dance_vocabulary.dart`, which the renderer and the readers share.
- ProgramRepository.danceCountLosingHistory no longer counts a permanently deleted dance.
- FilterCompiler binds a built-in move id as given instead of mapping it through the dialect's move names.
- The Caller's Companion program importer reads an ISO date as written and refuses an impossible one.
- The figure fan-out no longer treats "with balance", or a "balance first" that ends its clause, in a box circulate's note as a balance after it, and gives a box circulate whose note says "no balance" balance: false.
- translateDanceFilterToContraDb now translates the Collection's move ids (such as do_si_do) to ContraDB's moves through an exact-mapping table, and refuses moves with no exact ContraDB equivalent.
- Display `pull_by` as hand then direction and `slide_along_set` as "slide <side> along set"; word set directions as "on <side> diagonal" and "facing <direction>" on every built-in move's display line, after the hey or ocean wave they belong to; place Rory O'More's balance after its subject; say "passing" before cross trails' shoulders; and keep a subject plural where a plural verb agrees with it. Canonical text is unchanged, so the search index needs no rebuild.
- Index whole-number custom values as "3" rather than "3.0"; a one-time `ensureMigrated` pass behind `customNumberIndexRepairDoneKey` reindexes the dances holding a value for a number field.
- Reindex the trashed dances whose custom-field values are deleted when a recreated field adopts a tombstoned definition's key.
- A Caller's Companion re-import resolves the program's venue afresh when the prior `venueId` names no row at all, live or tombstoned (`VenueRepository.rowExists`).
- `resolveConfidentOnlineDanceId` returns the existing dance's id for a confident match with identical figures.
- `CompendiumSyncStorage.refreshConflictReviews` drops §6.6 step-1 rename-collision rows whose collision has ended, judged from local state only.
- `CustomFieldDefRepository.writeFromSync` drops the values trashed dances hold that no longer fit the field's new type or choices, without restamping them.
- Blanking a dance or program deletes its `review_queue` rows, including a dance ambiguity row naming it as either side.
- `CrashLogRecord.messageSafeErrorTypes` no longer lists `SyncFailure`, which is never thrown, so the entry matched nothing.

## [0.10.0] - 2026-11-02

### Added

- CcDanceRecord carries the .USR formation columns separately (subType, formationFamily, contraForm, direction, formationOther) and fromUsrColumns, set by ccDanceRecordFromColumns.
- splitCallersCompanionCommaLine splits a Caller's Companion body line at its top-level commas when it did not read whole, or read with a note holding its last piece (noteSwallowsPieces); the Caller's Companion mapper calls it. balanceFoldMoves exposes the Caller's Box Fold 1 move set, splitTopLevel the Caller's Box top-level splitter, and whileModifierMoves the moves that modify the figure before them.
- `peelUnnamedOthers` takes an "and others" / "& others" / "et al." credit off a dance's raw author fields.
- `CcUsrArchive.danceRecordIds` lists the file's `zk_Dance_ID`s, or is `null` when the file is cut short or damaged, has no `Dance` table, or has a `Dance` row without a `zk_Dance_ID`.
- `buildCcPrograms` takes `danceTitleByCcRowId` and `failedCcRowIds`, and raises `cc_program_deleted_dance` for a slot naming a dance not in the file; a deleted dance's first alternate takes its place.
- `CallersCompanionUsrImporter.commit` takes `danceTitleByCcRowId` for planned rows left out of the batch it commits.
- `frontTrailingArticle` moves a trailing `, The`/`A`/`An`/`La`/`Le`/`Les`/`L'` to the front of a title, keeping up to four bracketed annotations at the end.
- `Program.danceSlotCount` and `Program.danceSlotCountsOf` count the slots holding a dance, alternates included, as the one definition behind the Add to program marker and the program builder's "in program" count.
- `ProgramSlot.isPlannedDance`, `Program.plannedDanceCountOf`, `Program.danceNumbersForSlots`, `Program.removeSlotPromotingAlternate`, `Program.moveSlotPromotingAlternate`, `Program.alternatePromotedByRemoving` and `setListPrimaryLine`.
- `ProgramRepository.replaceIfUnchangedAndReadBack` compares and replaces like `replaceIfUnchanged`, and returns the program as stored.
- `CompendiumArchiveImporter.commit` takes `defaultTagIds`, added to each dance the commit creates.
- `SettingsRepository.keysWithPrefix` lists the live keys under a prefix without reading their values.
- `DanceCallCounts` carries `dated` and `performedDated` tallies, and `countFor` takes `requireEventDate`.
- `callingHistoryForDance`, `watchCallingHistoryForDance`, `halfCallingStatsForDance`, `lastCalledByDance`, `DanceRepository.search` and `CalledFilter` take `requireEventDate`, applied through the shared `callingHistoryEventDateClause`.
- Settings key `require_event_date_for_history`.
- DanceCardContent.hasBody tells whether a dance has figures, or selected calling notes or a walkthrough, worth a card beneath its title.
- DanceExportLabels, ProgramExportLabels and ProgramMatrixExportLabels gain pageOf, the localizable "Page x of y" footer.
- `DanceShareField.hook` and `DanceShareField.sources`, with `DanceCardContent.hook` / `sourceLines`, `danceCardSourceLines` and the `sourceLines` parameter of `danceToPlainText`. Both fields are excluded from `DanceShareField.allExceptTunes`.
- `DanceExportLabels.hook` and `DanceExportLabels.sources`.
- `ProgramRepository.linkTypedVenues` and `countTypedVenuePrograms` link live programs that carry a venue only as typed text to a venue record, matching by `VenueKey` and stamping each linked program for Device Sync.
- DanceRepository.softDeleteMany and restoreMany delete and restore many dances in one transaction each, through the single-dance soft delete and restore. restoreMany shares restore's own body and rebuilds the search index once for the whole batch.
- DanceRepository.setStatusForMany sets a status on many dances in one transaction, stamping only those that change.
- CallersCompanionUsrImporter.commitDances commits .USR dances alone, creating their user-field definitions first; commit takes earlierDanceIds so its programs and related-dance links can name those dances, and records the links it adds to them in CcUsrImportResult.linksAddedToEarlierDances.
- `ProgramRepository.renameDialect` renames a dialect on every program that names it and bumps their `updatedAt` so the change syncs.
- Add title-matching helpers (foldForTitleMatch, rankTitleMatch) and optional decimals and canonicalDiscouragedTerms display options on diffFigures.
- Add venue, recency (since a calendar date) and current-program scopes to CalledFilter, with VenueKey, the cc_venue_key SQL function registered by applyCompendiumSqliteSetup, DanceCallingRecord.recencyDate, VenueCallCount.key and ProgramRepository.calledVenues / watchCalledVenues.
- `CustomFieldDefRepository.onIndexedValuesChanged`, wired by `CompendiumRepositories`, reindexes the dances holding a value when a non-sync write changes whether a definition's values are indexed; `DanceRepository.reindexDancesHoldingCustomFields` does the reindex.
- A one-shot `ensureMigrated` pass behind `customFieldIndexRepairDoneKey` reindexes the dances an index written before this rule still carries such values for.
- FilterCompiler maps the active and saved dialects' move names to the taxonomy display name in full-text search.
- `ProgramRepository.clearPerformedAtIfMatches` takes an optional `restoreStatus`: in the same transaction, the program's status goes back to it while it is still Performed.
- `DedupeVerdict.reimport` takes `alsoTitleAndCredit`, and `withReimportedChoreography` an `alsoTitleAndCredit` flag: a re-import with it set also takes the incoming title and resolved authors (an empty incoming credit keeps the dance's).
- `CompendiumArchiveImporter.commit` commits a share's tags, custom fields and sources only for the rows that will write a dance (`ShareMetadataImporter.commit`'s new `only`, worked out with `resolveCommitAction`, now public), and `ShareMetadataImporter.dropUnused` takes back what a row that then failed needed.
- `CallersCompanionUsrImporter.commit` takes `earlierReimportedCcIds`, and `buildCcRelatedDanceLinks` takes `skippedSourceDanceIds`.
- Add `DanceRepository.permanentlyDelete` and `ProgramRepository.permanentlyDelete`, which erase an unpublished record or blank a published one down to its deletion record, and `removePermanentlyDeleted` on both, which finishes every record marked as permanently deleted (`isPermanentlyDeleted`).
- `ReferenceEditRepository` (`CompendiumRepositories.references`): rename, merge and delete for tags, authors and published sources, with an in-memory Undo. A merge keeps the smaller UUID, frees each loser's name with a suffix, tombstones it and records an `id_aliases` row through `remapIdentity`; a tag delete takes the tag off every dance, trashed ones included.
- `CompendiumSyncStorage.heldAliasLosers`, and `SyncAliasMap.heldLosers` in the app: alias losing ids this device still holds a row for.
- `ReferenceEditRepository.watchLiveDanceCounts`: every tag's, author's or published source's count of live citing dances as one grouped, watched query.
- `ReferenceEditRepository.deleteUnused` deletes an author or source no live dance cites, with Undo, and bumps any dance in Recently deleted that still cites it.
- `authorMergeConflicts` and `sourceMergeConflicts` list the values a merge will drop.
- `ChoreographerRepository.watchAll` and `PublishedSourceRepository.watchAll` stream the live rows.
- `ProgramRepository.danceCountLosingHistory` counts the distinct dances whose calling history lists a program, under the same performed-only, event-date and caller settings as `callingHistoryForDance`.
- Add the `sequence` structural container: 2–4 ordered children, rendered as an English list, nestable one level with meanwhile and modifier, with a `sequence_exceeds_phrase` warning and per-step `group_idx` for a top-level sequence.
- Add an optional onlyIds filter to DanceRepository.purgeDeleted and ProgramRepository.purgeDeleted that restricts the purge to the given ids.

### Changed

- `CompendiumSyncStorage` checks whether a live dance still cites a choreographer, tag, published source or custom field with one `EXISTS` query instead of one dances lookup per citing row.
- Schema v41 adds `dance_authors_choreographer_id`, `dance_tags_tag_id`, `dance_sources_source_id` and `custom_field_values_field_id` (`citedIdLookupIndexSql`).
- Reorder the down the hall and up the hall params so the ender precedes moving.
- The free-text fan-out ranks note-bearing readings by the letters and digits left in their notes, with front-end precedence breaking a tie, and rejects a reading whose note opens with an amount it did not take.
- mapCallersCompanionDance maps a .USR record's formation columns together and sets mixer for CC's Circle Mixer and Scatter Mixer types and mixer SubTypes; a text-export record keeps its single formation string. A .USR SetItem whose AlternateDance is "ALT" is an alternate.
- The Caller's Companion mapper reads a multi-line Level into a combined name (ccLevelScale order) with a cc_new_level issue carrying the name; ImportPipeline reuses a configured level of that name (ccLevelNameKey), and CallersCompanionUsrImporter reuses, restores or creates the rest, places the ones it kept by ccLevelScaleKey once the import has otherwise succeeded, and records them on CcUsrImportResult for undo.
- DifficultyLevelRepository.setPositions moves only the named levels, leaving every other level row untouched.
- CallersCompanionUsrImporter now requires difficultyLevels:.
- A cc_unmapped_level message no longer contains a line break.
- CallersCompanionUsrImporter takes a required publishedSources repository; it resolves CC Reference citations to published sources at commit and reverts them with the import (CcUsrImportResult.insertedPublishedSourceIds / restoredPublishedSourceIds).
- mapCallersCompanionDance reads CallingNotes, NotesOther, From, ProgressionOther, SourceURL, VideoURL…VideoURL5, CallersBox_id, Reference and PageNumber; CcSetItem gains breakAfter and CcSet hideAlternates, which buildCcPrograms applies.
- The shared recognizer spells a bare l/r as left/right straight after circle, pull by, pass, slide, slice or allemande; reads "alle" as allemande; and reads "R&L" (also "R & L" and "R&L thru") as right and left through. The ContraDB dialect's zig-zag reader takes a bare L/R as the side.
- The shared balance recognizer reads a hand before "balance": "R-hand", "Right hand", "RH-balance".
- The shared hey recognizer reads "<length> hey, <who> start <side> shoulder(s)", with 1/4 and 3/4 as the partial lengths, a leading left/right diagonal as where, and a trailing role ricochet on a half hey as rico1/rico2.
- The shared figure recognizer reads "new neighbor(s)" as nextNeighbors and a singular "corner" as firstCorners, with first/1st and second/2nd corner(s) naming either corner, for every source. A number after a corner word is not read as an amount.
- The shared figure recognizer reads "ring balance" as balance_the_ring, and a ring balance followed by a spin to the right as petronella with balance: true.
- In free-text entry and the re-parse upgrade, a note that only names the figure's own move ("(petronella)" on a petronella) no longer demotes the reading.
- The shared figure recognizer, and the ContraDB dialect for a line with one dancer set, read a relationship that is the line's only dancer set as roll_away's whom, leaving who to the default with assumedSubject; the recognizer also reads "rollaway" and "w/ half sashay".
- withBeatImpliedBalance sets box_circulate's balance from a whole line's beats (8: true, 4: false) when the line has no top-level `;`, in the Caller's Companion mapper, the Caller's Box per-line parse, reparseImportGapFigures and parseFreeTextFigureEntry.
- The CallersBox per-role roll-away annotation fills who on the whom reading for any roll-away relationship and clears assumedSubject; it also reads a role-named note ("role2s roll R, role1s step L"). A leading bracket that fills who clears assumedSubject, and does not overrule an annotation's roller.
- Taxonomy v38: form_short_waves' beats default becomes 0, with paramBeats balance true 4 / false 0 and goodBeats [0, 4, 8].
- The shared recognizer reads "balance (long) wave (of 4) and slide <side>" as a balanced rory_o_more and "make short wave(s)" / "make (a) wave of 4" as form_short_waves; the CallersBox front end reads "wave balance, (box) circulate" as a balanced box_circulate, taking who and hand from a "(<who> cross, <who> loop <side>)" bracket.
- splitCallersCompanionCommaLine gives a figure whose default is 0 beats none, and the last figure that takes beats the rest.
- withBeatImpliedBalance also sets square_through's balance from a whole line's beats (true when beats >= 2 x places + 4), unless the figure states a balance or the line says "without hands"; for the Caller's Box it runs on a standalone line only, after the cross-line merge, so a preceding balance line still folds in.
- The CallersBox front end reads "<who> <side>-hand balance, square through <n>" as one square_through with balance: true, and reads a comma pass list on a square through with hands, including spaced and spelled cells, and leaves its balance to the beats; a comma list of pass codes that does not decode becomes the note, and any other comma bracket goes on to the per-role and prose readers.
- Taxonomy v38 adds the pairDancerSets tokens thirdCorners and opposites, and moves firstCorners and secondCorners after fourthNeighbors; the hey meeting target (and mad robin and butterfly whirl pairs) accept both new tokens.
- tcbPassPeople maps c1, c2 and c3 to firstCorners, opposites and thirdCorners; the shared recognizer reads "Corner 1/2/3", "third corner" and "opposite(s)" (not before role, side, direction, way or hand).
- The CallersBox side-run decoder does not write a dancer the slot it would fill rejects (form_long_waves with an opposites code): the side still reads and the run is kept as the note.
- `mapCallersCompanionDance` credits only the named authors of an "and others" credit and records it as a `Choreography:` line in the calling notes.
- `buildCcPrograms` titles a program `YYYY/MM/DD - Location` (Location alone without a parsed date, the date alone without a Location), and keeps `ProgramSlot.guestCaller` only when a set's built slots name more than one caller or one other than the set's `Caller`, or the set's `Caller` names several people.
- `mapCallersCompanionDance` and both Caller's Companion adapters' discovery labels front a trailing article.
- `DedupeIndex` and `ImportPipeline.autoResolveAmbiguous` match titles on the new `dedupeTitleKeys`: the title as written and with any trailing article fronted. `normalizeTitle`, the sync title key, is unchanged.
- The `cc_missing_title` diagnostic no longer says the dance was pasted, since a `.USR` row reaches it too.
- titleSortKey folds accents like foldForTitleMatch, and the title and author sorts compare folded keys instead of relying on SQL COLLATE NOCASE.
- `ProgramMatrix.isCollision` skips a neighbouring row in a different numbered section, so dances either side of a break are never adjacent. Rows without a section, and slots in the same section, are compared as before.
- `CrashLogRecord.scrubbed` keeps the message of an error type listed in `CrashLogRecord.messageSafeErrorTypes` (still path-scrubbed) instead of withholding it.
- `programToPlainText` numbers planned dances only: the break is unnumbered and a leading alternate keeps its `ALT:` prefix without a number.
- `Program.duplicate` clears `eventDate`.
- `buildArchivePrograms` imports each program as `ProgramStatus.draft` with slot `performedAt` and `eventDate` cleared, and `CompendiumArchiveImporter.commit` always inserts a new program instead of updating one matched by provenance.
- `DanceCallingRecord.effectiveDate`, the calling-history order, `ProgramRepository.lastCalledByDance` and `DanceRepository`'s Last-called sort prefer the program's `eventDate` to the slot's `performedAt`: `COALESCE(event_date, performed_at, updated_at)`.
- `ImportPipeline.commit` keeps the linked-over dance's rating on `CommitAction.link` when the incoming record carries none (`_rebuildWithIdentity` takes `keepFrom` in place of `keepCustomFieldsFrom`).
- Change the taxonomy defaults for `circle.places` (4 to 3), `allemande.travel` (1 to 1.5), `star.hand` (right to left), `poussette.who` (`ones` to `role1s`), `square_through` places/beats (4/16 to 2/8), `roll_away.who` (`neighbors` to `role1s`), `orbit.who` (`ones` to `role1s`), `arch_and_dive.who` (`ones` to `twos`), `box_the_gnat.who` (`partners` to `neighbors`) and `figure_8.where` (`none` to `above`) (taxonomy v38). A one-time canonical/FTS rebuild (`taxonomyV38CanonicalRebuildDoneKey`) re-derives stored figures' canonical text; source JSON is unchanged.
- Add `ParamSpec.entryDefault` and `Taxonomy.entryParams`: the value the figure editor seeds on picking a move when it differs from the default a stored figure that omits the param means. `balance` (and its beats) use it on `box_the_gnat`, `box_circulate`, `pass_the_ocean` and `form_long_waves`. `box_the_gnat` and `box_circulate` now accept 4 or 8 beats.
- `Dance.duplicate` keeps each link's `transitive` flag, so a copy of a grouped dance stays in its group.
- `Dance.duplicate` and `DanceRepository.duplicate` accept `newTitle`, applied in the same write that creates the copy.
- Calling-history queries, the Called filter and half-calling stats count an alternate slot only once it is marked performed; Program.stampDanceSlotsPerformed skips alternates. Add ProgramSlot.countsTowardCallingHistory and ProgramSlot.isBulkMarkPerformedTarget.
- DanceRepository.search takes callerFilter and performedOnly, which scope the last-called sort; the sort orders by COALESCE(event_date, performed_at, updated_at).
- FilterCompiler splits a FullTextFilter query into words and ANDs one canonical-or-raw predicate per word; multi-word role, move and dialect move terms stay one word, and role terms are decided on the whole query (new analyzeRoleTerms).
- `ShareMetadataImporter` matches a custom field on its canonical key, type and, for a choice field, the set of choices. A field that differs goes to `<receiver key>_2`, `_3`, … (a compatible row already there is reused, two fields of one file never share a row, and every field tries its own key first, so a field that can keep its key is never moved to make room for one that clashes) and is noted as an `archive_custom_field_key_conflict` `ImportIssue` on the new `ShareMetadataImportResult.issues`, instead of throwing a `StateError`. Its `data` carries the receiver's own `label` and the new `key`, or nothing when the key is held by another field of the same file or by a deleted field.
- `ShareMetadataImporter.preview` and `CompendiumArchiveImporter.planMetadataIssues` return those notes at plan time without writing.
- `ImportPipeline.commit` writes a `CommitAction.reimport` with the new `withReimportedChoreography`: only figures, formation and progression come from the draft, plus a fresh provenance; an unreadable or empty incoming figure list keeps the dance's own. It resolves no author names and holds back none of the draft's links for a re-import. `CommitAction.link` is unchanged.
- `replaceDanceChoreography` and `DanceReimportResult` moved from the app into `compendium_core`, beside `withReimportedChoreography`.
- `DanceRepository.purgeDeleted` and `ProgramRepository.purgeDeleted` now blank an expired published record instead of leaving it whole, without changing its existence stamp, and still return only how many records they erased. In a merge, a tie between tombstones now takes the copy marked as permanently deleted.
- `removePermanentlyDeleted` no longer rewrites the records citing a dance unless asked (`rewriteCitations`, which only `permanentlyDelete` passes); a dance still cited keeps its title.
- `CompendiumSyncStorage._rewriteLocalReferences` moved, unchanged, to the storage helper `rewriteLocalReferences`, which returns the affected dance ids.
- Sync publishes and applies a user merge's loser tombstone under its own id rather than the survivor's (sync-spec §6.6, amended 2026-10-30).
- At §6.6 step 1, for tags and choreographers, a colliding update waits, unqueued, while the row holding the name is leaving it (in the same batch, or as a held tombstone that gave the name up with the suffix); and a tag or choreographer tombstone gives up the name with the suffix derivation.
- A source merge gives the citation a dance keeps the page and number of its citation of the source merged into, each filled from the dropped citation when empty, and its Undo puts them back.
- `DanceRepository`'s orphaned-reference garbage collection (`purgeDeleted`, `permanentlyDelete` and `hardDelete` with `gcOrphanedRefs`) erases only bare tag, choreographer and published-source rows; a row holding a detail survives unused.
- `app_locale`, `reduce_motion`, `auto_size_perform_cards` and `perform_stage_mode` are classified `deviceLocal` instead of `shareable`. A peer on an older build still publishes them; `SyncCoordinator` leaves them out of the peer manifests a pass reads and `SyncApplyEngine` discards any that reach it, so they are not applied, kept, shared back or reported (`syncWithdrawnSettingKeys`, sync-spec §6.7 as amended).
- `DanceRepository.restore` revives, in its transaction, the tombstoned difficulty level and custom-field definitions the dance names, and `ProgramRepository.restore` revives the tombstoned venue the program links to. Neither restores, or revives anything for, a permanently deleted record. A new `reviveReferences` parameter (default `true`) turns this off; the archive merge passes `false`, since it overwrites the row straight away, and so does the Caller's Companion import, whose undo would not re-tombstone a revived venue. `ProgramRepository.duplicate` no longer copies a `venueId` that names no live venue (LIFE-4).
- `DifficultyLevelRepository.isInUse`, `referenceCount` and `delete`, and `CustomFieldDefRepository.isInUse` and `listUsedChoiceValues`, count live dances only. Device Sync holds an inbound difficulty-level tombstone pending only while a live dance cites the level (sync-spec §6.8, amended). `DifficultyLevelRepository.hardDelete` refuses a level a live dance uses and tombstones one only a trashed dance names. Any local (non-sync) custom-field write, including a merge restore, drops the values trashed dances hold that no longer fit its new type or options, and restamps those dances when the field published them. `ArchiveExporter.export` clears `difficultyLevelId` on a tombstoned dance whose level is not live, so the backup stays restorable.

### Fixed

- The CallersBox front end reads "(box) circulate (<who> cross[, <who> loop <side>])" as a box_circulate with who and hand, leaving no note (nor after "wave balance,"). The fan-out has no reading for a box_circulate whose note holds a balance after it.
- The free-text leftover rule (demoteNoteTails) also demotes a note holding a spelled-out turn amount: "two times" and up, and a spelled count before a fraction word ("three quarters", "a half") at the end of a clause or before a turn word ("turn", "around", "times"), so "a half step" stays plain words.
- The free-text leftover rule (demoteNoteTails) also demotes a note that holds a turn amount or starts a clause with another move's name; free-text entry peels a count in bars into the figure's note; the display renders show the notes of meanwhile sides and modifier parts.
- diffFigures describes lines with the summary renderer, so a balance-only change no longer produces an identical removed/added pair.
- Full-text search across all fields no longer matches fragments of the internal role tokens in figure text.
- `dance_fts.custom_values` and `dance_substring_fts.custom_values` carry only the values of live definitions with `searchable` on and a type other than `boolean` (`customFieldIndexesValueText`).
- CallersCompanionUsrImporter.commit and CompendiumArchiveImporter.commit take existingDanceIdByExternalId, so program slots link to dances resolved outside the commit (a skipped re-import row's target, or a row committed on its own) instead of becoming unresolved-dance placeholders. ImportPipeline.withLiveExistingDances merges such a map with the committed one, dropping dances deleted since planning.
- `PublishedSourceRepository.upsert` refreshes the search index's `sources` text of the citing dances when a source's title or author changes.
- ImportPipeline.commit gives every imported link a fresh id and adds related-dance links after the batch is written, resolving each target by external id through the batch's writes and then a dedupe index read after them, under the record's source, then a live dance with that id; GenericJsonAdapter and the published-collection adapter name a related target by its record key when the file carries it. An unresolved link is dropped with an archive_related_dance_unresolved issue on the new ImportSession.issues.
- `refreshConflictReviews` drops queued conflict choices for settings in `syncWithdrawnSettingKeys`, even when the pass did not evaluate the record, and never queues one (sync-spec §6.7 as amended).

### Removed

- `CompendiumArchiveImportResult.updatedProgramPriorStates`, `restoredProgramIds`, `programRestoreAt` and `updatedProgramCount`: a shared-file import no longer updates or restores an existing program.

## [0.9.1] - 2026-10-26

### Added

- `DedupeVerdict.possibleMatchIds`, filled by `DedupeIndex.possibleTitleMatches` on `isNew` and `ambiguous` verdicts: existing dances with the same `dedupeCoreTitleKey` (trailing `{…}`/`(…)`/`[…]` annotations dropped unless the rest is a placeholder title such as `New Dance` or the bracket holds only a part number such as `{#2}`; `A-1` read as `a1`) and a shared author, but a different `normalizeTitle`. It never changes a verdict's kind or candidates and is never confident. `normalizeTitle` is unchanged.
- `DanceRepository.getByIds` and `ProgramRepository.getByIds` read a set of records in batched queries, hydrated as `listAll` hydrates them.
- `CompendiumRepositories.readTransaction` runs a read-only action as one SQLite read transaction, without taking the write lock.
- `syncArchiveBodyForEntity`, `syncBodyForArchiveBody` and `syncRecordBlobForArchiveBody` split `syncBodyForEntity` and `syncRecordBlobForEntity` into the archive-shaped body and the projection from it. The existing functions return what they did.
- `SettingsRepository.takeWriteSummary` reports whether the settings writes since the last call were all to keys that never sync.
- `SyncBaselineEntry.hasSameHashesAs(other)` says whether two baseline entries carry the same wire hash, body hash and body-hash version.
- ParamOpposites treats partners and the neighbor series as opposites for dancer sets.
- `CompendiumSyncStorage.existingRecords` reports which of a set of sync records still have a row, live or tombstoned, reading ids alone.
- `SyncLocalRepository.publishedAmong` reports which of a set of sync records carry a publication marker, read by key.
- Conditional wording templates (`wording_conditions.dart`): `checkWording` reads a template's display form against a `WordingVocabulary` and returns its stored form or `WordingIssue`s; `wordingForEditing` shows a stored template in words; `FigureRenderer.moveWordingVocabulary` and `userFigureWordingVocabulary` build the vocabularies; conditions render through the existing template assembly.

### Changed

- The shared figure parser's `star` recognizer reads a `left-hand`/`right-hand` token or a `left hand`/`right hand` pair as the star's hand.
- `mapCallersCompanionDance` retries a body line the fan-out missed when it carries exactly one `left-hand`/`right-hand`, reading it with the bare side, and keeps the result only when it is a single noteless figure whose `hand` is that side. A token followed by a dancer word or `diagonal` is not retried.
- `SyncApplyConcurrencyStorage.snapshotCandidates()` is replaced by `currentCandidates(addresses)`, which reads only the records an inbound batch touches instead of the whole library.
- `CompendiumSyncStorage.snapshot()` scans the library in a read transaction. Its writes, revalidating pending deletions and sweeping orphaned kept fields, run in short write transactions before and after the scan, and the sweep re-checks each record before it deletes. The returned snapshot is unchanged.
- `SyncApplyStorage.rebuildDerivedIndexes()` is replaced by `reindexDerivedAfterApply(Set<SyncRecordAddress> applied)`. `CompendiumSyncStorage` implements it by reindexing only the dances whose derived rows the applied records can change, and a pending tombstone the snapshot releases now reindexes the dances that read it; `CompendiumSyncStorage.rebuildDerivedIndexes()` remains for the dedupe and review-resolution paths.
- `DanceRepository.reindexDerived(danceIds)` rebuilds the derived rows of a given set of dances, as `rebuildAllDerived` would write them; `DanceRepository.danceIdsDerivingFrom(...)` finds the dances, in the Trash or not, whose derived rows read given choreographers, published sources, custom-field definitions or figures of your own.
- `CompendiumSyncStorage(memoizeSnapshots: true)` makes a later `snapshot()` reuse each entity record's blob and wire hash from the same instance's previous one when every input that built them is unchanged. It is off by default; the sync worker turns it on for its per-pass storage only. The returned snapshot is unchanged.
- `SyncLocalRepository.advanceBaseline` and `replaceBaseline` write their entries in one batch rather than one statement per entry. The rows they leave are unchanged.
- A user glossary entry's description may be empty, in the repository, archive import and sync body.
- A stored wording template may hold `{?if …}` condition markers; `FigureRenderer.isValidMoveWordingTemplate` reads them, and the 512 cap applies to the stored form.
- `wordingReservedWords` joins the reserved parameter keys of a figure of your own, and a definition whose conditions don't fit it is invalid (`UserFigureIssueCodes.badCondition`).

## [0.9.0] - 2026-10-17

### Added

- The Caller's Companion `.USR` reader reads the file's `Term` table as `CcUsrArchive.terms` (#1023): each `CcTerm`'s name, definition, source and notes, sanitized, bounded by `FmpReadLimits.maxTermRows`, a row with no name or over the glossary's bounds skipped (`CcUsrWarningCodes.termsSkipped`). A term's payload may carry a free-text `source` citation (`glossaryTermPayload(source:)`, `glossaryTermSource`).
- `mapUserFigureTemplateText`, `newUserFigureChoiceId` and `userFigurePayloadExtra` for editing a figure of your own (#1023).
- `glossaryTermPayload` writes a term's payload, keeping any keys a newer build stored (#1023).
- Add the `glossary.v2` sync capability (`SyncCapabilities.glossaryV2`) and `SyncCapabilityPolicy.gatedGlossaryEntryKinds`: a `glossaryEntry` record whose entry kind is `term` or `customFigure` waits for `glossary.v2`, read from the record's body (tombstones included) through the new `body` argument of `capabilityFor`. Every other entry kind stays on `glossary.v1` (#1023).
- `userFigureSeedFromMove` derives a new figure of the user's own from a shipped move: its parameters its wording uses (choices given choice ids of the user's own shape, "not stated" and a default "none" left out; an alias's pinned values as defaults), its default beats, and its wording, always valid (#1023).
- Add figures of your own (#1023): `UserFigureDefinition`, the `customFigure` glossary payload (dance form, a #822 wording template, default beats, declared parameters with stable choice ids), with `decodeUserFigureDefinition` and `validateUserFigure`; `glossaryEntryForm` reads any entry's form.
- Add the soft reference a dance holds to one (`userFigure`, `userFigureArgs` and `userFigureCheck` inside a `custom` figure's params), read by `userFigureUseOf`, built by `userFigureUseFigure`, frozen by `detachUserFigureUse`; `mapFigureLeaves` and `userFigureIdsUsedBy` walk containers.
- `FigureRenderer` takes an optional `UserFigureCatalog` and renders an attached use live from its definition on every path, canonical included, falling back to the stored line; `renderUserFigureCanonical` gives the line a use's text is refreshed to.
- `freezeUserFigureUsesIn` makes a list's uses of a figure of your own plain text, as a delete freezes a dance, and `DanceRepository.countTrashedDancesUsingUserFigure` counts the Trash's uses (#1023).
- `dialectUserFigureName`, `dialectUserFigureWording` and `dialectWithoutUserFigure` read and drop a dialect's `userFigure:<id>` entries; `FigureRenderer` uses them outside the canonical render, and `matrixColumnLabel` uses the name (#1023).
- `MatrixColumnConfig.withoutColumn` and `glossaryNameCollisions(exceptUserFigureId:)` (#1023).
- The dance index renders a use of a figure of your own from its live definition (#1023): `dance_figures.canonical_text` and `dance_fts` follow the definition, and the use's reference stays in `params_json` only while the use is attached and its figure is live. Writing such a definition locally rebuilds the derived rows of the dances using it (`DanceRepository.reindexDancesUsingUserFigure`) without rewriting them; a sync apply batch's full rebuild reads the live figures too.
- `CompendiumRepositories.deleteUserFigure` freezes each use in a live dance as plain text, the line it renders to now, and deletes the figure, in one transaction; `DanceRepository.countDancesUsingUserFigure` gives the count to ask about first. `UserGlossaryRepository.modelFromRow` exposes the row-to-model conversion.
- `buildProgramMatrix` and `columnKeyForFigure` take a `UserFigureCatalog`: a use that renders live is keyed `userFigure:<id>` in a `MatrixColumnKind.userFigure` column, and `userFigureColumnCatalog` lists one per figure (#1023).
- `userFigureRefPrefix`, `userFigureKeyFor` and `isUserFigureKey` name a figure of your own in a dialect key or a matrix column id (#1023).
- `CompendiumArchive.userFigures` and the share-mode `userFigures` section (`archiveUserFigureToJson`, `decodeArchiveUserFigures`, bounded by `kMaxArchiveUserFigures`), written without a schema version bump (#1023).
- `planUserFigureImport` sorts a shared archive's figures by what adding each would do, and `DanceRepository.remapUserFigureUses` points given dances' uses of a figure at a copy's new id (#1023).
- `UserFigureShorthands`, stored under the `user_figure_shorthands` settings key: shareable, a whole collection in sync, and held back with the user's new figures until every device advertises `glossary.v2` (#1023).
- Switching a figure of your own to the shipped figure of its name (#1023, maintainer decision 5): `shippedFigureNamed` finds the shipped move or alias a name belongs to; `UserFigureSwitch` maps each of the figure's parameters onto one of the target's (`userFigureSwitchTargets`: a choice onto any parameter taking words, another kind onto one of its kind taking all its values, never beats or an alias's pins) and each choice value onto one of its words (`userFigureSwitchValues`), checked complete by `userFigureSwitchProblems`; `switchUserFigureUsesIn` rewrites each attached use as the target, its beats always stated, freezing what it can't map as plain text; `CompendiumRepositories.switchUserFigureToBuiltIn` switches the live dances and retires the figure in one transaction.
- `shorthandTokenShadowsFigure` reports whether a shorthand token already reads as a figure when typed (#1827).
- `countUnreadableInsertCalls` counts the call buttons that `buildInsertCallShorthandCandidates` leaves out because their text does not read as figures (#1830).
- `splitShorthandCount` splits a leading or trailing beat count off a line, for callers that match shorthands of their own kind (#1861).
- `splitShorthandClauses` splits a line into its `;` parts the way a plain shorthand does, for callers that match shorthands of their own kind per part (#1866).
- `mapCallersCompanionDance` maps `CcDanceRecord.userFields` to text `CustomFieldValue`s under a placeholder field id; `CallersCompanionUsrImporter` (which now takes a `CustomFieldDefRepository`) matches or creates the definitions before the dances commit and reverts them on failure and on `undo` (#1890). Keys come from `ccUserFieldKeyForLabel`/`planCcUserFields`; new definitions are text and shareable.
- Taxonomy v37: `circular_hey.who2`, the group passed second by the other shoulder (default `unspecified`, display-only, not in canonical text). The free-text recognizer reads it back.
- Add `figureGlossaryEntries`, `FigureGlossaryEntry`, `FigureDefinition` and `contraFigureDefinitions`: the shipped, read-only glossary of the taxonomy's figures, with a definition and description for every figure.
- Add user compound figure definitions (`CompoundDefinition`, `decodeCompoundDefinition`, `validateCompound`, `allowedValues`, `expandCompound`): a named sequence of taxonomy figures with declared parameters bound to their slots, expanded through `applyParamChange`.
- Add `ParamOpposites`, which classifies every parameter kind's opposites (right and left, clockwise and counterclockwise, up and down, paired dancers through `invertPairDancerSet`), and `paramDomain`.
- Add `canonicalizeGlossaryText` for user-glossary text: discouraged terms are stored canonically, and under Leads/Follows a plural homograph directly after a singular subject is read as the verb. `canonicalizeText` is unchanged.
- Add `glossaryNameCollisions` and `normalizeGlossaryName`.
- The renderer's discouraged-term display and `canonicalizeGlossaryText` read one internal table of what each built-in discouraged term stands for.
- Add `CompoundShorthands` and the `compound_shorthands` setting: whole-collection, compared token by token, and held back by the sync capability gate until every device can read the glossary.
- `jsonNestedDeeperThan`: whether a JSON value nests lists and maps deeper than a limit, checked without recursion. `userGlossaryPayloadDeeperThan` now uses it.
- Add the `glossaryEntry` and `figureNote` sync record kinds, with `StoredUserGlossaryEntry`, `UserGlossaryRepository.writeFromSync` and `FigureNoteRepository.writeFromSync`. A glossary entry's kind and payload travel as stored text, so sync keeps and republishes byte for byte an entry a build cannot read; its `createdAt` travels unchanged.
- `SyncCapabilityPolicy.build` gates both kinds on `glossary.v1` and advertises it.
- Add `applyParamChange`, `seedChainHand` and `canonicalBeatsFor`: the rules the dance editor applies when a figure's param changes (hey and promenade resets, a balance flag's ±4 beats, chain's role-implied hand, inverse-pair rerouting and beats reconciliation), now in core so compound expansion can apply them too.
- Add the sync capability gate: `SyncCapabilityPolicy`, `closedSyncCapabilities`, the `sync_capabilities:<deviceId>` record (`syncCapabilityKeyPrefix`, `syncCapabilityRecordValue`, `decodeSyncCapabilityRecord`), and `SyncReportCode.withheldAwaitingDevices`. A device holds back data gated on a capability until every attached device advertises it. This build gates the `glossaryEntry` and `figureNote` record kinds and the `show_custom_figures` and `compound_shorthands` settings on `glossary.v1`, and advertises it.
- `decodeSyncManifest` and `SyncManifest.fromJson` take an opt-in `skipUnknownKinds` flag for reading a peer's manifest. Skipped kinds are listed in `SyncManifest.unknownKinds`. Strict decoding stays the default, which keeps the server strict.
- Add `SyncReportCode.newerRecordKind`, raised for a peer whose manifest lists a record kind this build does not know.
- Schema v40 adds the user_glossary_entries and figure_notes tables, with UserGlossaryRepository and FigureNoteRepository. Both tables are classified shareable.
- A backup carries the user's glossary entries and figure notes in an app.glossary section, and is stamped backupVersion 2 only when that section has something in it.

### Changed

- `user_glossary_entries.payload_json` is classified as personal data about a third party (as `published_sources.notes`): a term's source citation can name the author of the work it cites.
- `validateUserFigure` reports an over-length template or text default as `UserFigureIssueCodes.tooLong` (an over-length template was `badTemplate`), and refuses repeated choice labels, compared trimmed and ignoring case, so such a definition now reads as needing repair (#1023).
- `SyncCapabilityPolicy.build` now advertises `glossary.v2` alongside `glossary.v1`, so the user's own terms and figures (`glossaryEntry` records of kind `term` or `customFigure`) and the `user_figure_shorthands` setting publish once every attached device advertises it (#1023).
- Sync spec §6.15 permits a soft reference from ungated to gated data: one that carries its own fallback, so a device without the referent shows the fallback and never refuses, drops or rewrites the referring data (#1023).
- `validateFigure` accepts the three reference params on `custom`, checked together by shape; `figureCanonicalKey` keys an attached use by its figure and arguments; the archive decoder scrubs a use's arguments; #417's re-parse skips uses; figure shorthands refuse them.
- `CompoundDefinition` gains a dance `form` (written only when not contra) and carries payload keys it does not know through an edit.
- Search's move reverse maps skip a dialect key naming a figure of your own, and a `userFigure` id in a figure query binds as given rather than being canonicalized (#1023).
- `parseFreeTextFigureEntry` reads a bracketed `(N)` or `[N]` count at either end as the beats, keeps a count it cannot use in a custom figure instead of dropping it, and keeps a custom figure's typed text, count included. Re-parsing a saved custom figure no longer drops such a count.
- `parseFreeTextFigureEntry` adds a typed-by-a-caller layer (`typed_figure_names.dart`): spoken turn amounts are rewritten before the parse, the built-in discouraged role terms are retried by their meaning, and a line no parse reads is looked up whole as a taxonomy, alias, caller-phrasing or dialect move name. A count may carry a `beats` unit. Imports are unchanged; the custom-figure re-parse reads counts as before, except that a saved custom that free-text entry would keep custom for a second count stays custom instead of upgrading with both counts.
- `parseFreeTextFigureEntry`'s typed-name lookup (`typed_figure_names.dart`) ignores punctuation at the end of the line and reads one of `ones`, `twos`, `partner(s)`, `neighbor(s)`, `everyone`, `role1s` or `role2s` followed by a move name as that move with `who` set, when the move has a `who` param the taxonomy accepts; discouraged role words in the dancer's place are read by their meaning through the existing retries (`figureFromTypedDancerName`). Imports and the custom-figure re-parse are unchanged. Two corpus golden rows move, both free-text only: `Partner gate` and `Men give-and-take` now read as `gate` and `give_and_take`.
- Free-text entry reads `hey for four` and `hey for 4` as a full hey, or a half hey when the line's count is a half hey's beats.
- The Caller's Box figure dialect decodes `Square through <n> without hands (<pass list>)` as `circular_hey`, with `who2` from the pass list's even cells.
- Taxonomy v37: `courtesy_turn.direction` defaults to `counterclockwise` (was `clockwise`); display silences the default. A figure that stores no `direction` (parser imports, JSON, archive or sync data) now means counterclockwise; editor-authored figures stored an explicit `clockwise` and keep it, so their text now says so. A one-time canonical/FTS rebuild (`taxonomyV37CanonicalRebuildDoneKey`) re-derives stored courtesy turns' canonical text; source JSON is unchanged.
- UserGlossaryRepository.upsert and FigureNoteRepository.set refuse a write that would take the glossary past maxUserGlossaryBytes (4 MiB of stored text plus a fixed overhead per row) and grow its row: UserGlossaryEntryInvalid.overBudget() (field 'budget') and FigureNoteInvalid(overBudget: true). A write that does not grow its row is always accepted. writeFromSync, upsertFromRestore and setFromRestore are not budgeted.

### Fixed

- `parseFreeTextFigureEntry` matches a shorthand after peeling a leading or trailing beat count, and clause by clause on a `;` line (all-or-nothing, at most 64 clauses), instead of only against the whole line (#1827).
- Free-text entry reads a line whose count is too long to be beats (five or more digits, such as `circle left 10000 beats`, `(10000) circle left` or `circle left; turn alone (10000)`) as the figure it names, with the beats the figure has when picked from the list, instead of keeping it as a custom figure with no beats (#1863). The number is kept in the figure's note on the figure it was typed with, so it is not dropped. A line the parser does not read in full is still kept whole as a custom figure, as typed.
- Free-text entry keeps a beat count on the `;` clause it was typed with (#1870): `circle left (8); turn alone` gives the circle 8 beats instead of dropping the count, and a count on a later clause (`turn alone; circle left (8)`) goes on that clause's figure instead of the first one. When the clauses and figures do not line up one for one (a clause that became a note), the line is kept whole as a custom figure with its text as typed, rather than guess which figure a later count belongs to.
- Free-text entry no longer gives a one-figure shorthand a count outside the taxonomy's 0..64 beats range: the line is kept as a custom, as for a line with no shorthand. A count too long to be beats is read as a note on the figure (`splitShorthandCount(...).unread`) (#1879).
- `ImportPipeline.commit` keeps a re-imported or linked dance's existing custom-field values for fields the draft does not carry, instead of deleting them through `DanceRepository.update`.
- The renderer's discouraged-term display keeps a dialect's claimed role words as written, as glossary canonicalization already does.
- `difficulty_levels.id` has its own privacy classification note: a shipped level id or a UUID, not an opaque key.
- Fix a missing word in the shipped `contraFigureDefinitions` text for petronella, and reword arch_and_dive, dolphin_hey, facing_star and star_promenade; no run of 7 or more words now matches The Caller's Box glossary.
- A merge restore keeps the retained_sync_fields rows of the records it writes, as an archive import does, so a restored record still carries the details a newer version of the app added. Before, it cleared them while stamping the record newer than the peer's copy, and Device Sync then shared the body without the details.
- A replace restore keeps the retained_sync_fields rows, as a merge restore and an archive import do, instead of clearing the whole table. A row of a record the backup does not hold is dropped by the next snapshot. SyncLocalRepository.clearForRestore no longer deletes any retained_sync_fields row.
- syncUserVisibleBody, and so syncUserVisibleContentHash, the review resolver and the conflict details, compare only the part of a record this build syncs, leaving out the parts it keeps for a newer version, as the merge already did.
- An archive import clears no retained_sync_fields row, as a local edit does, instead of clearing the whole table.
- A private custom-field definition projects to an empty body whatever was kept for it for a newer version (spec section 6.7). The kept parts were merged into that empty body, which made the snapshot throw "body.id must be a non-empty string" on every pass; they are now swept with the record.
- A database stamped schema v39 by a pre-release build before the v39 step was complete is repaired on open: the missing peer_manifests table and published-manifest columns are created, instead of every sync pass failing.
- CompendiumSyncStorage.promoteRetainedSyncFields no longer throws StateError (which failed CompendiumRepositories.ensureMigrated on every open) when a kept part this build now syncs does not decode: it drops that part, keeps the parts the build still does not sync, and leaves the record as it was.

## [0.8.0] - 2026-10-14

### Added

- The shared figure recognizer reads `two-hand turn` (hyphenated, subject before or after, spin words and a trailing `and face …` kept as the note) as `two_hand_turn`, and `<ones|twos> arch, <twos|ones> dive` as `arch_and_dive` with the arching pair as `who`.
- Contra taxonomy v36 adds the `circular_hey` move (`who`, `changes` 1-10, `shoulder`, `where`), with 2, 4, 8 and 12 beats for one to four changes and 16 for five or more, and the shared free-text recognizer reads its display sentence (except the full circuit, which omits the extent and must be written with `full`) and the "square hey" alias.
- Classify the `update_retirement_notice` setting as device-scoped installation state, so it never syncs and is never backed up.
- `blob_batch_frames.dart`: the frame format of a `POST /v1/blobs/batch` response, with `encodeSyncBlobBatchFrameHead` for the server and the incremental `SyncBlobBatchFrameReader` for the client, and the route's caps (`syncBlobBatchMaxHashes`, `syncBlobBatchMaxBlobBytes`, `syncBlobBatchMaxResponseBytes`).
- `blob_batch_frames.dart`: `SyncBlobBatchFrameReader.upload` reads the body of a `PUT /v1/blobs/batch` (blob frames only, no hash twice, at most `syncBlobBatchMaxUploadBlobs`), and `SyncBlobBatchFormatException.exceedsCap` marks a body that broke a cap rather than the format.
- Schema v39 also adds the `peer_manifests` table, with `SyncLocalRepository.peerManifest`, `putPeerManifest`, `removePeerManifest` and `retainPeerManifests` (`SyncStoredPeerManifest`). `clearBaseline` clears it.
- A record blob whose body carries a part a newer build added that this build cannot keep in place throws SyncNewerFieldException (a FormatException) and is reported as SyncReportCode.newerRecordFields or SyncReportCode.newerFigures; unknown or known-but-private parts that can be retained are kept and reported as SyncReportCode.keptNewerFields. SyncApplyEngine.applyJson reports an unretainable part by those codes, and a newer envelope by its own code.
- `SyncReport.httpStatus` carries the HTTP status of the response that raised a report, when one did.
- `syncApplyKindOrder` exposes the apply engine's kind order, in which every other kind a record can cite comes before it (cross-kind only: a dance can still cite another dance).
- partitionInboundRecordBody and mergeRetainedFields split an inbound body into the part this build syncs and the parts it keeps for a newer version, and put them back; the retained_sync_fields table (schema v39) stores them, and every local body builder re-emits them.
- SyncReportCode.newerFigures and SyncReportCode.keptNewerFields; figureJsonKeys and unsupportedFigurePath.
- CompendiumSyncStorage.promoteRetainedSyncFields, run by ensureMigrated, moves kept parts this build now syncs into their records; pruneSyncedRetainedFields drops them wherever kept parts are put back.
- Schema v39 also adds nullable `baseline_state.published_manifest_hash` and `baseline_state.published_verified_at`, with `SyncLocalRepository.publishedManifest` and `setPublishedManifest` (`SyncPublishedManifest`).
- Add foldTitlePunctuation, titleMatchKey and contraDbTitleQueryVariants for matching online-source titles regardless of apostrophe, quote and dash style.

### Changed

- The figure parser reads "same-role neighbor" and "same-sex neighbor" as the `sameRoles` dancer set, and the TCB codes `S1`/`S-1` and `S2` as `shadows` and `secondShadows`.
- Round non-quarter rotation and places amounts to the nearest quarter (ties half up) in the shared figure decoders, recording the source amount in the figure note; add roundFractionToQuarters. Exact 2 1/4 turns now structure as 2.25.
- An equal-updatedAt tie is raised for the user only when the versions' user-visible fields (syncUserVisibleFields / syncUserVisibleBody) differ, with merged-away ids resolved; otherwise the version with the lowest content hash is kept on every device. SyncMergeEngine.plan takes the alias map. Every synced field must be in syncUserVisibleFields or syncUserHiddenFields (with a reason); a test enforces it.
- SyncRecordBlob accepts a body carrying fields this build does not classify shareable, refusing (SyncNewerFieldException) only a part it cannot put back exactly. The apply overlay writes only the synced part. A tie on updatedAt that differs only in kept parts is reported, not settled.

### Fixed

- The Caller's Box trailing balance-wave fold declines when the balance line's annotation does not decode, instead of dropping the annotation.
- The Caller's Box figure dialect keeps `around the major set` and any annotation on a promenade line as the note wherever the phrase appears, and fills `promenade.destination` from a `to <dancer>` tail or `(to <dancer>)` annotation.
- The Caller's Box front-end declines a line with a per-role turn-amount annotation `(M <amount>, W <amount>)` to custom.
- resolveConflicts accepts an offered version filed under the id it was merged into.
- CallersBoxAdapter's cross-line balance fold only merges a balance line into a following move when it balances the same dancers in the same formation: a stated subject must match the move's, a ring balance folds only into petronella, a balance-wave line only into a wave move, and a bare Balance never into a subject move.
- canonicalContraDbFigureQuery accepts typographic apostrophes, so "Rory O’More" resolves to the ContraDB figure.

### Removed

- Raise `kMinSupportedSchemaVersion` from v20 to v35, the schema shipped by v0.4.0-beta. The `onUpgrade` steps for v21–v35, their fixtures, generators, schema dumps and generated schema classes are deleted; a database stamped below v35 is refused.

## [0.7.0] - 2026-10-06

### Added

- Add optional `Program.payMinorUnits` and `Program.payCurrency` (schema v38, nullable `programs.pay_minor_units` and `programs.pay_currency`): the caller's pay as integer minor units plus an ISO 4217 code, set together or not at all, carried through the repository, Device Sync, archives and imports, with `parsePayMinorUnits` and `formatPayMinorUnits` helpers.
- Add typed `DifficultyLevelLabelEmpty`, `DifficultyLevelLabelDuplicate` and `DifficultyLevelInUse` errors and `DifficultyLevelRepository.referenceCount`.
- Add an optional `Program.dialectName` (schema v37, nullable `programs.dialect_name`): the name of the dialect Perform should use for that program, carried through the repository, Device Sync, archives, backups and imports. Nothing reads it yet; a name that no longer resolves is meant to fall back to the application dialect, so rename and delete never write to programs.
- Add `syncBookkeepingTables`, the set of Device Sync bookkeeping tables derived from the privacy field registry.
- `ArchiveRestorer.restore` takes an optional `onProgress(done, total)` callback that reports `(0, total)` first and then one call per restored entity, ending at `(total, total)`.
- DanceCardContent, the pre-gated, dialect-rendered content of a dance card that danceToPlainText and the PDF builders share; programHeaderLines, programSlotLine and isoDate are now public program_text helpers.
- Move wording templates accept `{!name}` slots, which force the slot to display even when it would otherwise be hidden (implied chain hand, alias-pinned params).
- The shared figure parser recognises `N`, `neighbour` and `neighbours` as neighbors, a hey with a starting pair and shoulder (`half hey, ladies start by the right`), and `allemande ... with <dancer>`.
- `parseFigureLineFanOut` and `parseFigureLinesFanOut` take an opt-in `demoteNoteTails` flag: a note-bearing parse whose notes are only another move name, `and back` or a bare number falls to the import-gap custom. Free-text entry and the custom-figure reparse upgrade turn it on; imports keep the default (off).
- `ImportPipeline.commit`, `CallersCompanionUsrImporter.commit` and `PublishedCollectionImporter.commit` take an optional `onProgress(done, total)`, called once per record and once more with `(total, total)` when the commit loop ends.
- Add `ProgramRepository.updateAndReadBack` and `ProgramRepository.replaceIfUnchanged`, an atomic compare-and-replace that writes only while the stored program still equals an expected stored form.
- Add `RoleCanonicalizer`, `RoleSpanDecision`, `RoleSpanKind`, `MoveWordLexicon`, `legacyRoleSynonyms` and `subjectBearingMovePhrases`.
- combineSyncCollection and syncCollectionLimit; SyncConflictDecision.combineTakingOther; CompendiumSyncStorage.reconsiderConflicts with SyncConflictReconsideration / SyncConflictRechoice; syncConflictGroupFor; SyncReviewFailureCode.combineUnavailable and combineOverLimit.
- syncCollectionEntries, compareSyncCollection and syncDifferingFields compare two versions of a conflicted record; SyncConflictGroup carries this device's copy projected to shareable fields and its last-changed time (CompendiumSyncStorage.recordUpdatedAt).

### Changed

- DanceRepository's batch edits (level, rating, tunes, custom field) read the selected dances in chunks instead of one at a time, and the level, rating and tunes batches no longer rewrite the search index.
- A sync record blob now encodes its canonical bytes once at construction and reuses them for every wire hash, and the sync snapshot reads dance and program timestamps with a four-column query instead of re-reading whole rows. Wire bytes and hashes are unchanged.
- Sync now holds a difficulty-level deletion pending while a dance in Recently Deleted still uses the level, matching the local Delete level guard, and counts those dances with one query instead of one lookup per dance.
- Add an opt-in includeDeletedAuthors flag to DanceRepository.getById that keeps soft-deleted choreographers in a dance's authorIds. The default read is unchanged.
- `DedupeIndex.fuzzyMatches` looks up exact normalized titles through a map and skips pairs whose title lengths make the threshold unreachable, with identical results; `ImportPipeline.plan` now yields to the event loop between records while deduping, as it already did while parsing.
- `parseFreeTextFigureEntry` accepts an optional `dialect`; when the line as typed parses to custom figures only, it retries with the line canonicalised against that dialect.
- CustomFieldDefRepository.delete throws CustomFieldInUseException (carrying the live dance count) instead of StateError; the choreographer, tag, published-source and custom-field delete guards count citations with a scalar COUNT instead of fetching every joined dance row.
- `canonicalize`, `canonicalizeText` and `roleSpans` no longer rewrite role terms that are move words to role tokens: the move name "mad robin" is written in lowercase and the verbs "lead"/"follow" are kept as typed.
- `Substitutor.apply` takes an optional `where` predicate.
- `scrubFigureText` no longer rewrites "madrobin" inside another word ("madrobins.com").
- CompendiumSyncStorage.resolveConflicts and SyncReviewQueueResolver.resolveConflicts now return a SyncConflictResolution (kinds written plus how to reconsider each choice) instead of a set of kinds.

### Fixed

- Chunk the id lists in DanceRepository's article-ignoring title sort and hardDelete so they stay under SQLite's bound-variable limit.
- Omni full-text search (and the relevance query) now also matches the query as typed over title, authors, sources, custom values, hook and notes, so a role word such as 'Robin' or 'ladies' in a name or prose is found verbatim; `figures_text` stays canonical-only.
- The ContraDB HTML figure dialect and the JSON adapter share one dancer-set vocabulary table; "first/second corners", "same roles", "centers" and "first/second gentlespoon/ladle" subjects structure from rendered HTML.
- Figure parser reads every spin direction through one reader, accepting hyphenated and spaced counter-clockwise forms; circles map spin words to left/right and leave contradictory lines custom.
- A whole-collection setting conflict choice now records the versions it chose against in review_queue, and the merge stops counting them as changes, so the deciding device no longer re-raises the conflict while a peer or a leftover manifest still publishes one of them.

## [0.6.3] - 2026-10-02

### Added

- `ImportPipeline.commit`, `CallersCompanionUsrImporter.commit` and `PublishedCollectionImporter.commit` accept `defaultTagIds`, added to the dances the commit creates.
- ImportBatchResult.warnings carries file-level ImportIssues, raised by adapters implementing BatchWarningSource: CallersCompanionUsrAdapter (from the new CcUsrArchive.warningCodes and FmpDatabase.truncated) and GenericJsonAdapter (archive_newer_schema).
- CompendiumSyncStorage.refreshConflictReviews and resolveConflicts queue and apply the user's conflict choices; SyncConflictDecision, syncConflictChoiceReason, syncWholeCollectionSettingKeys and SyncReviewFailureCode.clockOutOfRange.
- Add SyncNewerWireVersionException and SyncReportCode.newerWireVersion; the record-blob and manifest decoders check the envelope version before the key set.

### Changed

- Import errors now carry a typed ImportErrorCode, and ImportPipeline.plan returns an adapter's own ImportError unchanged instead of wrapping it in a 'Discovery failed' message.
- SyncMergeEngine returns a review decision (SyncMergeAction.review) for differing live bodies at an equal updatedAt and for a changed/changed conflict on a whole-collection setting, instead of an equalUpdatedAt report.
- SyncReviewQueueResolver.list() no longer returns conflict-choice rows; listConflicts() and resolveConflicts() handle them.

## [0.6.2] - 2026-10-01

### Changed

- Speed up the shared figure parser (~10x on Caller's Box-style input, more with repeated lines): share one tokenization of a line across the ContraDB recognizers, hoist per-call `RegExp` construction, memoize the last `scrubFigureText`, and cache the canonical-dialect `Substitutor`s. Output is unchanged.
- `mapCallersCompanionDance` accepts an optional bounded `CcFigureLineCache`; `CallersCompanionUsrAdapter` keeps one so a body line repeated across dances parses once.
- `CrashLogRecord.scrubbed` replaces a non-empty `errorMessage` with `CrashLogRecord.withheldMessage` instead of term-redacting it; the stack is still scrubbed.
- Raise the FileMaker reader's ceilings to admit a ~20,000-dance Caller's Companion library: `kMaxFmpSectors` from 16,384 to 65,536 (exactly the app's 256 MiB `.USR` cap in 4 KiB sectors), `kMaxFmpRecords` from 200,000 to 500,000, and `kMaxCcPhraseRows` from 20,000 to 150,000.
- `readFmp12` gains optional `tables` and `columnFilter` arguments, and discards the sectors that hold indexes, media and layouts instead of caching them; `readCcUsrArchive` uses them to read only the tables, and on `Dance`/`Phrase` only the columns, the importer needs. `CcDanceEntry.rawColumns` now holds only those columns.
- `CallersCompanionUsrAdapter` takes an injectable `CcUsrArchiveReader`, exposes `discoveredArchive`, and `CallersCompanionUsrImporter.import` decodes the file once.
- `ImportPipeline.plan` yields to the event loop while parsing and accepts an `onProgress` callback.
- `DanceRepository` no longer runs its per-dance FTS delete-by-scan when creating a new dance, which made a bulk import quadratic.

### Fixed

- Fix a `RangeError` in the Caller's Box `;`-clause note fallback when a note followed a walk-forward fold and a later figure, and a note between figures hanging on the figure after it: the host figure is now recorded when the clause is declined instead of reconstructed from clause counts.
- `ImportPipeline.commit` checks a reimport/link target before resolving authors, takes back the choreographer rows a failed record created or revived, and erases a variation's new dance when the reciprocal link write on its target fails, so a record that fails leaves no dance or author writes.
- `PhraseStructure.parse` now rejects components above 1,000, more than 64 components, more than 1,000 phrases, or more than 1,000,000 beats with a `FormatException`; this also closes a `totalBeats` overflow that could divide by zero.
- `PhraseStructure.labelAtBeat` computes the label from the phrase index instead of building every label.
- Dances whose stored phrase structure is out of bounds still load, as the standard structure (`PhraseStructure.parseOrStandard`).
- `CustomFieldDefRepository` now advances `updated_at` on every dance holding a value for a field, live or tombstoned, when the definition's wire eligibility changes (a `shareable` flip, or delete/restore of a shareable definition), in the same transaction (sync-spec §6.5 I1). Previously peers reported `equalUpdatedAt` for those dances indefinitely. Inbound definition writes still stamp nothing.
- Add the `sync-invariant-exclusion: join-hydrated-body` marker to `tools/ci/check_sync_invariants.py`; it excuses only the raw-SQL I2 check, for a dance stamp whose body change comes from a join.
- `DanceRepository` writes no longer delete a dance's `dance_tags` rows for tombstoned tags, so an unrelated edit (or a sync-applied body) does not destroy the association a tag tombstone retains.
- Full backups carry tombstoned tags and their retained dance joins in a new `deletedTags` archive array (schema v7, backup mode only, stamped only when one exists), and replace/merge restore re-applies them.
- Importing a large number of dances in one batch no longer slows down as the batch grows.

### Removed

- Remove the unused `DanceRepository.searchDances`, which hydrated each search result with separate child-relation queries; use `search` for ids and the batched loaders (`listAll`) for full objects.

## [0.6.1] - 2026-09-29

### Added

- Add `Program.plannedDanceCount`, the number of slots excluding alternates and the break.
- Add `TunesFilter`, a search leaf that matches a dance whose tune list contains a value (case-insensitive substring). A dance whose stored tunes cannot be decoded never matches, and no longer risks failing the whole query.
- Add `UntaggedFilter`, a search filter leaf matching dances with no live (non-deleted) tag.
- Add DanceShareField and field-gated rendering (author, formation, level, mixer, status, phrase, calling notes, walkthrough, tunes) to danceToPlainText and programToPlainText, behind new optional parameters no existing caller passes yet.

### Changed

- Check a `normalisation_skips` row's table name against the pass's own scope before interpolating it into SQL, and take the lookup key from the table's declared primary key; a row naming a table this build does not record for is discharged.
- Classify the nine one-time migration markers declared in `database.dart` as installation state; the settings classification ratchet now matches any `const String …Key` declaration, not only `k`-prefixed ones.
- `VenueRepository.listAll` and `ChoreographerRepository.listAll` accept `includeDeleted`.
- `CrashRedactor` collapses a path that ends at a home directory to the bare `<path>` placeholder.
- Raise the FileMaker reader's sector ceiling (`kMaxFmpSectors`) from 8,192 to 16,384 so it admits files up to the app's 64 MiB `.USR` cap.

### Fixed

- Add `Program.alternateGroupsForSlots` and an `alternateGroups` argument to `buildProgramMatrix`; `ProgramMatrix.isCollision` compares each row with every row of the alternate groups before and after its own instead of the flat previous/next row, and never with its own group.
- Read the `(R;L …)` / `(L;R …)` bracket on a Caller's Box `Weave the line` line into `zig_zag.slide` (`_weaveSlideAnnotation`); a non-mirrored pair keeps the default.
- Fold a `long_lines`/`slice` core `while` a `roll_away`/`give_and_take` into a `modifier` container in both the Caller's Box (`modifierFromWhile`) and Contra DB (`parseContraDbFigureLine`) front-ends through one shared `whileModifierContainer`; other `while` lines keep their previous reading.
- Rank a container with a custom child below a fully structured reading in the free-text/reparse fan-out, so a later front-end's clean parse is no longer shadowed.
- `FigureRenderer` silences `pull_by.where == 'along'` on the display path (the value the v35 migration synthesised for `pull_by_direction`), and no longer blanks the alias-pinned slots of an un-normalised `pull_by_dancers`/`pull_by_direction`, so un-normalised and normalised legacy pull-by figures render identically. Canonical text is unchanged.
- `FigureRenderer` builds the modifier-gerundive move-name needle from the effective params, so a `pass_by` child at its default shoulder is inflected ("passing by").
- Remove the bare `take` search keyword from `give_and_take`; `canonicalizeMoveSearchText` no longer rewrites prose containing the word.
- `Substitutor.apply` leaves a case-folded match whose lowercase is not a key (U+017F long s) as written instead of throwing; `parseFigureLine` also degrades a throwing scrub to a custom figure.
- `reparseImportGapFigures` carries `walkthroughOverride` onto an upgraded leaf figure.
- `parseFigureLine` reads "2 1/2", "2 & 1/2" and "2½" as a 2.5 rotation; "2 1/4" and "2 3/4" still decline to custom.
- `Dialect.validate()` also checks role plurals for collisions (skipping an invariant plural equal to its singular).
- `FilterCompiler` adds the `title COLLATE NOCASE` tiebreak to `recentlyAdded` and `recentlyEdited` in both directions; `SearchSort` docs now state the two-scalar, omni-scope limit on `relevance`.
- GenericJsonAdapter keys a received dance on `<upstream source>:<externalId>` (`externalIdFor`), and DedupeIndex.verdictFor tries RawRecord.priorExternalIds (the legacy bare id) before falling through to fuzzy matching; ImportPipeline.plan only honors that legacy fallback when exactly one current key in the batch claims it, so two dances from different sources that only share the alias no longer both reimport the same dance.
- DedupeIndex.fuzzyMatches skips an empty normalized title before scoring, so two such titles never match at any threshold (not just the default), and autoResolveAmbiguous resolves an empty normalized title to duplicate instead of linking.
- ImportPipeline.plan drops a repeated (source, externalId) within one batch and attaches a `duplicate_external_id_in_batch` warning to the kept record.
- ImportPipeline.commit captures an updated dance's prior state once per batch, so undo restores the true pre-import state.
- ArchiveRestorer clears `collection_import_events` on a replace-mode restore.
- Run every `onUpgrade` step inside one transaction, so an exception or process death mid-upgrade leaves the file at its pre-upgrade version instead of half-migrated under the old `user_version` stamp.
- Key each piece of the v34 difficulty-level step on its own precondition, so a file that already has `difficulty_levels` still gets its `dances.level` column rewritten to `level_id`.
- Run `beforeOpen`'s FTS-table repair on the open that migrates, not only on an open already at head.

## [0.6.0] - 2026-09-24

### Added

- A dance withheld from sync publication because its figures_json or tunes_json cannot be decoded now raises a withheldUnreadableRecord report, carried out of the fresh-attach snapshot, the dedupe plan and the merge-candidate build. Reports name the record and carry no peer id, and coalesce so one record raises one notice however many paths withheld it.
- Classify the Device Sync consent, WiFi-only, import-exclusion and last-success settings as device-scoped so they never sync.
- Implement the sync_exclude_imports publish-set filter: an imported dance no published record cites, directly or transitively, is withheld from this device's manifest, while a cited one stays published; a tombstone is never withheld.
- Add the persisted sync review queue resolver and transactional tombstone decision operations with stale-state and record-key validation.
- Classify the `sync_endpoint` setting as device-scoped, so it never syncs or travels in a backup.
- Add the shared SQLite connection setup (write-ahead logging and a busy timeout) that every connection to the collection database must apply.

### Changed

- Normalize inbound dance and program synchronization metadata at the storage boundary and in pending tombstone publication.
- A dance's transcription is now held as a FigureSource sum type rather than a bare figure list, so a future case for an undecodable transcription cannot be read as an empty list by accident. No behaviour change.
- Derive the Device Sync allow-list so a wire path backed by several columns is admitted only when every one of them is shareable, instead of when any one is. No path changes classification today.
- Add existence-first, baseline-aware classification-safe merge and transactional inbound-apply primitives for Device Sync, including conditional custom-field egress validation, tombstone-safe relation validation, fixed-point dependent pruning after parent-write failures, per-owner and duplicate dependent-row collision guards, malformed-body isolation, and optimistic protection against overwriting concurrent local edits.
- Implement pending tombstone publication, natural-key collision reconciliation, ID aliases, and safe reference rewrites for Device Sync.
- Add transactional fresh-attach dance deduplication with shipped title normalization, deterministic survivor selection, last-writer-wins scalar merging, additive collection union, alias and reference rewrites, derived-index cleanup, and canonical immutable review-queue insertion and resolution for choreography ambiguities.
- Add timestamp-window quarantine, peer-only repair, dependency-closure withholding, fallback availability negotiation, and publication planning for Device Sync.
- Archive restore and shared archive import now clear stale sync conclusions and normalization bookkeeping before revalidation.
- Correct the documentation of hard deletes: every hard-delete path is subject to §3.1's publication forfeiture, so a published record is tombstoned rather than erased, published tombstones are exempt from the retention purge, and VenueRepository.hardDelete retains a venue any surviving program still names. storage.md no longer states that Device Sync is unimplemented or that nothing reads existence_at for a merge decision.
- Give every syncable kind a writeFromSync entry point and route the inbound apply through it, per §6.7's rule that an apply never travels the interactive upsert path. The sync writer does not adopt a tombstoned row's identity, does not substitute the local natural key, and does not seed existence_at — it refuses the record and lets the engine report it.
- Add the sync-interactive-upsert ratchet so an inbound write cannot drift back onto the editor's path.

### Fixed

- Reject noncanonical inbound bodies before reconciliation and keep accepted timestamp projections aligned across persisted records, pending tombstones, and published wire hashes.
- The shareable-text normalisation pass clears a `normalisation_skips` entry once its row holds its target, and re-attempts outstanding entries by reading only the recorded rows rather than re-scanning every in-scope column and settings row.
- The pass's completion marker fingerprints the shareable subset of `settingsClassifications` and `settingsPrefixClassifications` alongside its columns, so reclassifying a settings key to `shareable` re-runs the pass over its stored values.
- The pass requests a derived-index rebuild after any rewrite rather than only after a `dances` rewrite, so repairs to `choreographers.name`, `published_sources.title`/`.author` and `custom_field_values.value_text` refresh `dance_fts` and `dance_substring_fts`. A one-shot sweep repairs indexes left stale by the previous condition, and where none is owed it retires immediately rather than leaving the obligation ambiguous.
- The shareable-text normalisation pass records a skip and continues when a stored JSON value cannot be canonicalised — malformed text, keys that normalise to the same string, or a value that decodes but cannot be re-encoded — instead of letting the exception abort the pass. Applies to the figures, tunes and custom-field-choice columns and to shareable settings values.
- Skip a dance whose stored figures cannot be decoded when scanning for import-gap figures to re-parse, instead of raising out of the scan.
- A dance whose figures_json cannot be decoded now loads as an UnreadableFigures transcription carrying the stored text verbatim, instead of raising out of the load path and aborting ensureMigrated(). Writes re-emit the stored text unchanged, and archives carry it in a new figuresRaw field at envelope version 5, stamped only when such a dance is present.
- A dance whose tunes_json cannot be decoded now loads as an UnreadableTunes list carrying the stored text verbatim, instead of raising out of the load path and aborting ensureMigrated(). Writes re-emit the stored text unchanged, batch tune edits skip such a row, and archives carry it in a new tunesRaw field at envelope version 6, stamped only when such a dance is present.
- The natural-key write paths now split sync-spec §4.1's normalisation carve-out from a genuine duplicate. TagRepository, ChoreographerRepository and CustomFieldDefRepository stored the row's OLD value on a colliding edit and recorded a normalisation skip, raising nothing; they now store the user's value un-normalised (sanitised, not composed) when the value is unchanged and its normalised target is merely occupied, and throw DuplicateNaturalKeyError with no skip recorded when the edit is a rename onto a value another row holds. DifficultyLevelRepository.upsert gained the carve-out it never had, so an archive merge re-importing a recorded level no longer throws. SettingsRepository.set catches ShareableJsonKeyCollision, stores the value whole and un-composed (still sanitised via sanitizeShareableJson, since sync-spec 4.6 binds the sanitiser to every write path with no carve-out) and records ('settings', 'value_json', key), mirroring the one-time pass. A pair of keys colliding under the sanitiser alone still raises, because no sanitised form of the object keeps both entries.
- The (table, column) spellings written to normalisation_skips now come from one shared source (NormalisationSkipColumn and the naturalKeyNormalisationColumns list), which §4.1 requires because the pass's retry correlates the two writers' entries by grouping on that pair.
- Tags, choreographers and custom fields refuse a creation onto a live natural key with DuplicateNaturalKeyError rather than letting a raw UNIQUE constraint violation escape. Re-creating an entity under a deleted name still adopts the tombstone, and inbound sync records are still reported to reconciliation unchanged.
- CompendiumSyncStorage._reconcileInbound now applies the sync-spec §6.6 step-1 rule to candidates reconciled within one inbound batch, not only against stored rows. The natural-key index is built from stored rows alone, so two locally-known records renamed onto one previously-unused natural key by two peers in the same batch both missed the step-1 guard and reached the in-batch merge, which adopted the lexicographically smaller UUID and hard-deleted the losing local row through _deleteIdentityRow — the path that does not coalesce deviceLocal fields. Such a pair is now routed to review_queue with both local rows left intact; the silent step-2 merge is kept when at most one side is a pre-existing local row, and candidates that resolve to the same identity (difficulty canonicalization onto a shipped ID) still collapse.
- CompendiumSyncStorage.resolveReviewQueue now resolves sync-spec §6.6 step-1 natural-key rename collisions, for both the ordinary and the shipped-difficulty variant. Keep both renames the row holding the colliding key -- counterpart_id, not record_id, because a step-1 row stores the candidate under record_id and the other local row under counterpart_id, the reverse of every other queued reason -- and then applies the candidate; Merge adopts onto the lexicographically smaller UUID (or the canonical shipped difficulty ID) without coalescing deviceLocal fields, as §6.6 requires for two pre-existing local rows. _enqueueCollisionReview now records local_hash for these reasons so both actions can refuse a decision taken against a record edited since it was queued, and SyncReviewQueueItem.isActionable branches on the reason rather than sharing one identity precondition that silently rejected every step-1 row.
- _reconcileInbound now renames the private local custom-field definition when a shareable inbound definition of a different UUID collides on key, instead of renaming the inbound one and restamping it with this device's clock -- which republished it under last-writer-wins and renamed the shared field on every peer. The suffix derives from the private definition's own UUID. A private definition is projected to an empty body and never reaches the wire, so every device that can observe the collision resolves it identically, satisfying ADR-004's rule that which record survives is never a function of local versus incoming. _renameInboundCustomField is removed with its last caller.
- A deliberate local edit cancels a held sync tombstone (sync-spec 6.8), stamping existence strictly above the held tombstone rather than only above the row's own value. Explicit restores use the same floor.
- Import undo removes its inserted venues through VenueRepository.hardDelete rather than delete(permanent: true), whose guard counts live programs only, so a venue a tombstoned program names is retained instead of erased.
- VenueRepository.hardDelete retains a still-referenced venue entirely, skipping the published-row tombstone as well as the erase. A tombstoned venue is invisible to every venue read and cannot be linked, so tombstoning one orphans the referencing program exactly as erasing it would.
- The permanent delete branches on choreographers, tags, published sources and custom field definitions tombstone rather than erase when any cascading join row still names the parent, which after the live-owner guard means a tombstoned dance holds it. The join row survives, so the association is recoverable — but the relation loaders inner-join on the parent's deleted_at IS NULL, so it reappears only once the parent is restored as well as the dance.
- TagRepository.delete(permanent: true) and hardDelete carry a referential guard for the first time, inside the delete's own transaction. It previously ran no check at all and was held closed only by one caller's check-then-act isInUse read.
- FilterCompiler._customField now joins custom_field_defs and filters deleted_at IS NULL, so CustomFieldFilter matches nothing for a tombstoned definition, as the author, source, tag and level leaves already did (sync-spec §3.1); no app screen reaches that path today, because collection_query builds custom-field facets only from live definitions, so this half is an API-level fix. DanceRepository.restore now rebuilds the restored dance's dance_figures and FTS rows from its hydrated model, and the single-write path resolves author names, source texts and custom-field values live-only as rebuildAllDerived always has. Since #1328 a parent may be deleted while only a soft-deleted dance cites it, so the index written at the dance's last save could outlive its parents; of the three kinds only the custom-field case is reachable from the app, authors and sources requiring import undo or an inbound sync tombstone.
- Referential delete guards for choreographers, published sources, custom fields and venues now count only live owners, matching the sync-side citation check and the schema contract that a purge refuses an entity referenced by a live record. Difficulty levels keep counting tombstoned dances, as `isInUse` documents.
- VenueRepository.hardDelete retains venues still named by any surviving program row, since programs.venue_id is not a foreign key and the program writer rejects a dangling reference.
- Keep publication lifecycle markers transactional at the manifest-attempt boundary while allowing record protection to be recorded before blob publication.
- Batch inbound sync relationship validation queries to stay within SQLite bind-variable limits.
- Persist the queue-time local wire hash and reject stale sync review resolutions before they can overwrite a newer local record.
- SyncLocalRepository.upsertAlias ignores a self-alias, which would otherwise make alias-chain resolution revisit the same id.
- Add SyncApplyRestorableStorage and use it to roll a record's parent write back when its join write fails, so the two-phase apply is atomic per record rather than only per batch.
- Treat an unnamed write failure as a per-record skip and report, matching §6.7's one-record-skipped contract, instead of letting it escape the apply engine and strand the batch.
- Re-settle each group against the parents that were actually written before writing join rows, so a failed parent prunes its same-kind dependents.
- Include the pending tombstone as the local candidate in merge planning, so §6.4's existence comparison runs for a record whose deletion is deferred by a live citation instead of the peer's live copy winning by default.
- SyncStorage.writeWithReport/_prepareEntity no longer null a program's venueId when the named venue is not live locally; the peer's body, including a dangling venueId, is now persisted verbatim and reported as an unresolved reference, so the receiver's rebuilt wire hash matches the peer's. Nulling it changed serialised content without advancing updatedAt, which is not I1's content-derived exception (sync-spec.md §6.5) and produced a permanent equal-updatedAt conflict.
- ProgramRepository's live-venue guard no longer runs on the inbound sync write paths (writeFromSync, writeFromSyncParent, writeFromSyncRelations), since programs.venue_id carries no database foreign key. The interactive create/update guard now also tolerates a save that leaves an already-dangling venueId unchanged, refusing only a newly chosen non-existent venue.
- Fire §6.6's baseline-absence tombstone guard only when step 2 would actually resolve the survivor to non-existence, so a live local row with the newer existence stamp reconciles silently instead of queueing a review that resolution is bound to refuse.
- Compare the inbound concurrency guard against the pending-live candidates as well as the local ones, matching how the coordinator builds its expected wire hashes.
- Retire id_aliases only when at least one peer manifest was observed; an empty peer set retained nothing and deleted every alias.
- Pass the known local identity when adopting a same-batch natural-key collision, so the losing row is migrated rather than leaving join rows pointing at an id with no row.
- Resolve the review-resolution survivor through the persisted alias chain before adopting and rewriting the candidate, roll an inbound batch back when a tombstone other records were reconciled against cannot be written, and report quarantined records under their own code.
- Re-queue persisted sync review rows whose candidate, reason, or queue-time local wire hash has changed, instead of ignoring the re-observation and pinning the first one.
- Discard a deferred deletion when an inbound revival wins §6.4's existence comparison against it, so the deletion cannot land after the revival that outranked it.
- Name inbound tombstones to the storage adapter only after every dependency group has settled, resolve canonical difficulty identities through the alias chain before adoption, and keep the choreography fingerprint free of collections it never compares.
- Align the inbound dance writer's difficulty-level guard with inbound reference validation: a record that is itself a tombstone may cite a tombstoned level, so a per-record failure can no longer escalate into a repeating whole-batch rollback.
- CompendiumSyncStorage.snapshot() and markSyncUsed() memoise the sync-identity verifier match per storage instance (one worker pass) instead of deriving it on every call; markSyncUsed short-circuits from the memo once a match is known, and the memo is updated, not invalidated, when a new verifier is written.

## [0.5.1] - 2026-09-19

### Added

- Support and validate the fixed ContraDB figure-search filter in the search request builder.

### Fixed

- Normalize archive-content validation failures into structured read and restore results while preserving unrelated programming errors.
- Plan shared-metadata tag and custom-field adoption on the repository's canonical natural key, resolving canonically-equivalent rows deterministically instead of colliding on the normalized unique key.

## [0.5.0] - 2026-09-11

### Added

- Classify the individual Perform timer preference as a shareable user setting.
- Add author-scoped full-text search over the existing derived author index.
- Add author-aware ContraDB search request bodies using the fixed choreographer filter.
- Add an opt-in display renderer for canonical wording of supported discouraged dance terms.
- Classify the program Perform caller-note display preference as a shareable user setting.
- Expose derived per-venue calling-history counts alongside the existing dance history stream.

### Changed

- Ship the v35 taxonomy contract and compatibility normalization for legacy figures.
- Route normalized formation detail independently across the CallersBox and ContraDB adapters, retaining unclassified source text and ContraDB HTML/JSON preambles.
- Change the mad robin subject default to role2s and preserve unspecified subjects for Callers Box imports.
- Callers Box imports now preserve the Reverse progression improper formation as a first-class shape.
- Classify meanwhile side defaults in the privacy registry so their shareability is enforced consistently.
- Persist and render bounded modifier containers with alternating meanwhile nesting.
- Replace the fixed DanceLevel enum with a persisted ordered difficulty vocabulary that carries stable IDs through storage, archive compatibility, and Device Sync tombstones.
- Classify the default starting-program preference as a shareable app-user setting in the privacy registry.
- Split ProgramSlot planned timing into nullable walkthrough and dance minutes with archive, import, sync, and database migration compatibility.
- Derive numbered program sections from every break while preserving the first/second calling-history projection.

### Fixed

- Add an atomic conditional rollback for performed stamps created by a bulk mark action.
- Decode CallersBox Circulate crossing subjects and explicit loop directions as box_circulate parameters.
- Correct CallersBox roll-away role assignment and repair legacy stored figures with a provenance-scoped migration.
- Retain structured ricochet flags when parsing rendered ContraDB hey figures.
- Add live-dance tag reference queries and transactionally garbage-collect tags during physical dance deletion without breaking soft-delete or restoration semantics.
- Recognize ContraDB's inline hall ender phrases in the figure importer.

## [0.4.0] - 2026-09-03

### Added

- **Portable canonical figure-text preference classification** — classify the
  app's canonical dance-detail availability gate as a shareable user preference.
- Add RFC 8785 canonical JSON and lowercase-hex SHA-256 helpers for Device Sync
  wire content and body hashes.
- Add the generated Device Sync privacy allow-list, fail-closed body validation,
  and shareable projection helpers derived from the core privacy registries.
- Add Device Sync record-blob, per-key settings-record, and kind-nested manifest
  codecs with canonical bytes, explicit null handling, and strict decoding.
- Add schema-v32 local Device Sync persistence for baselines, aliases, pending
  tombstones, review candidates, and publication history, with lifecycle-safe
  repository operations.
- Add shared Device Sync ID normalization, EFF diceware generation, advisory
  ranked strength scoring, base64url credential encoding, and HMAC storage-key
  helpers.

### Fixed

- Correct CallersBox parsing for bare 16-beat heys and supported bracketed
  balance-wave annotations.
- Correct shared figure rendering, taxonomy defaults, and source-specific
  CallersBox/ContraDB imports reported in issue #1160.
- Ensure Device Sync body validation distinguishes literal dotted keys from
  nested wire paths.

## [0.3.0] - 2026-09-01

### Changed

- Correct the seven backup-eligible settings classifications to `deviceLocal`
  rather than `deviceScoped`, matching their permitted local-backup route.
  
- **Schema 29 → 30** — remove redundant normalization collision snapshots;
  existing skip identities are retained while `recordNormalisationSkip` now
  accepts only the identifying table, column, and record triple.
  
- Add optional transitive related-dance markers, including schema 30 → 31
  persistence and archive compatibility.
  
- **Shareable text normalization** — sanitize before NFC composition and
  re-run the existing-data repair sweep when the normalization algorithm
  changes.

## [0.2.0] - 2026-08-31

### Added

- Add Draft and Variation values to the persisted `DanceStatus` enum.

### Changed

- Normalize shareable text to Unicode NFC and remove unsafe controls at all
  repository write boundaries, with collision-safe existing-data backfill.

## [0.1.3] - 2026-08-26

### Added

- Add called/not-called filtering to Collection and Program dance pickers using
  the active caller and performed-history scope.

### Fixed

- Use Caller's Box bracket annotations as an otherwise unstated supported dancer
  subject, preserve them as notes when a subject is explicit, and fall back to
  custom for unmodelled leading subjects.
- Parse selected Caller's Box fall-back, facing, formation, and complementary
  long-wave clauses into existing figures or retained notes rather than making
  the complete source line custom.

## [0.1.2] - 2026-08-25

### Changed

- Integrate signed Published Collections into dance import and align collection,
  program, and settings data with their updated app workflows.

### Fixed

- Limit parameter-specific wording controls to supported moves, consolidate
  legacy circle wording, and retain the automatic single-file circle prefix.

## [0.1.1] - 2026-08-24

### Fixed

- Accept optional `{move}` and either `{shoulder}` or `{shoulder_clause}` in
  custom move-wording validation for hey templates.
- Preserve non-shareable custom-field definitions, values, and sharing flags in
  backups while continuing to omit them from shared exports.
- Preserve dance walkthrough text when importing and re-importing generic JSON
  and published collections.
- Omit unspecified gate subjects and attach comma-prefixed forward clauses to
  the final rendered gate slot.
- Restore tombstoned dances and programs before re-import/archive writes and
  apply later soft-delete timestamps during compensation or undo.
- Add parameter-specific wording branches for long-wave in/out combinations and
  ordinary versus single-file promenades and circles.
- Rename canonical taxonomy terms to `dosido` and `seesaw` while retaining
  spaced and hyphenated parsing and full-text search spellings.
- Reroute inverse-pair figures immediately after hand or shoulder edits so
  autocomplete text reflects the updated values.
- Remove unpaired UTF-16 surrogates from imported text while preserving valid
  surrogate pairs.

## [0.1.0-beta.9] - 2026-08-21

### Added

- Add `promenade.destination`.
- Add configurable program-matrix columns.
- Add the matrix-column settings editor.
- Add parameterized matrix columns.
- Parse directed promenade rotations.
- Add compound matrix columns.
- Add standalone turn moves.
- Support composite phrase structures.
- Add optional program-editor auto-commit.
- Import signed published collections.
- Add scoped Collection search.
- Add `along` to gate and swing facing vocabularies.
- Add per-dance figure wording.
- Add configurable move wording templates.

### Changed

- Make the dance editor reactive.
- Move core design comments into agent/documentation tooling.
- Upgrade Flutter and Dart package metadata.
- Revise promenade turns, circle wording, and destination gating.
- Refactor display rendering around slots.

### Fixed

- Deduplicate shared-bundle venues by provenance.
- Correct published-collection review findings.
- Preserve venue liveness during archive re-import.
- Deduplicate Unicode-equivalent imports.
- Reject non-finite custom-field numbers.

## [0.1.0-beta.8] - 2026-08-14

### Added

- Persist Collection and Program sorting, including “Last used”.
- Create dances from program-note slots.
- Log caught user-facing errors.
- Recognize additional ContraDB figures.
- Add the `chain.hand` parameter.

### Changed

- Make Collection data reactive.
- Notify watchers after migration raw writes.
- Correct fixture-validation and local-gate documentation.
- Make Program lists reactive.
- Make reference-data surfaces reactive.
- Watch venues per consumer.
- Default the matrix to exact beat-overlap detection.
- Repair renamed collision tests.
- Classify prefix-declared settings.
- Make dance details reactive.

### Fixed

- Disambiguate matrix allemande/chain roles and swing prefixes.

### Removed

- Remove `ProgramsRefreshScope`.
- Remove support for schemas v11–v19.

## [0.1.0-beta.7] - 2026-08-12

### Added

- Add custom-field sharing disclosure and shareability flags.
- Add configurable Collection tile fields.
- Add tag colours.
- Add `Dance.mixer`.
- Add mixer partner-series vocabulary.
- Gate mixer partner tokens in the figure editor.
- Add mixer display, search, export, and set-list support.
- Import mixer partner-series tokens.
- Add quadruplet formations.
- Add timestamps and soft deletion to all syncable entities.
- Add “Include figures?” export controls.

### Fixed

- Exempt TCB parsing from the fan-out note-swallow guard.
- Recurse into `meanwhile` for parse quality and reparse.
- Render single-dancer identities through the active dialect.
- Assign zero-beat figures to the ending phrase.
- Include blank-caller programs in calling history.
- Exclude hidden dances from Caller's Box search.
- Render pass-through shoulders.
- Re-tombstone resurrected choreographers on undo.
- Remap archive IDs correctly in merge mode.
- Preserve dropped TCB prose annotations.
- Notify Drift watchers after remaining raw writes.

- **Bare ContraDB box-circulate form now recognized (#752).** ContraDB
  sometimes writes the figure as the component cross/loop path — `larks cross
  while robins loop` — without the `box circulate` head phrase. Previously this
  fell through to custom and, with #591's `while` fan-out active, became a
  `meanwhile[custom, custom]` container carrying no structured information. A
  new pre-recognizer `_boxCirculateBare` detects the `<subject> cross while
  <subject> loop [left|right]` form and maps it to `box_circulate`, recovering
  `who` from the crossing subject and `hand` from a trailing `left`/`right`
  when present. Both dancer-set subjects must resolve to known sets — unrelated
  `while` lines still reach the fan-out unchanged.

- **Dancer-qualified balance-wave lines now fold into the preceding wave figure
  (#872).** TCB writes `Men balance long wave in center`; the scrubber
  canonicalises that to `role1s balance long wave in center`. The previous
  `_isBalanceWaveLine` predicate required the text to lead with `balance`, so
  dancer-prefixed lines were not recognised and the balance appeared twice —
  once in `form_a_long_wave` (taxonomy default) and once as a surviving
  `custom` figure. Dance 18878 A1 now imports as a single
  `form_a_long_wave{beats: 8}` with no trailing custom.
  - The dancer-prefix mismatch guard in `_foldTrailingBalanceIntoWave` now
    resolves the wave's **effective** `who` — explicit param first, then the
    taxonomy default — so a bare `form_a_long_wave` (no explicit `who`,
    taxonomy default `role2s`) correctly refuses a `role1s balance long wave`
    line rather than silently folding it.

- **`Then(before, after)` no longer matches the two concurrent sides of a
  `meanwhile` container as if one preceded the other (#748).** The self-join
  correlated on `a.idx < b.idx`, but the #590 flattener gives an `X while Y`
  container's sides consecutive `idx` values under the `{danceId, idx}` primary
  key, so `Then(X, Y)` — and symmetrically `Then(Y, X)` — matched a container in
  which neither side happens before the other. The concurrency signal was absent
  from the index: no `dance_figures` column told two consecutive top-level
  figures apart from two sides of one container. A derived `group_idx` column,
  shared by every row flattened from one top-level figure and monotonic across
  them (`idx` stays unique for the key), now backs the correlation:
  `_then` keys on `a.group_idx < b.group_idx`, so two sides of a container share
  one `group_idx` and neither direction matches, while a genuine sequence still
  does. Multi-side and nested containers follow — all sides of a container share
  one `group_idx`. Schema **v21 -> v22**: `addColumn(group_idx)` plus a deferred,
  crash-safe derived rebuild repopulates it from `figures_json` (mirroring the v2
  `section` precedent). This resolves the limitation `docs/design/search.md` had
  recorded and deferred to #594, which shipped and closed without addressing it.

- **Caller's Box `Square through <n> (<pass list>)` no longer drops its pass
  list (#799).** The `()`/`[]` strip is recognition-only, so a structured
  `square_through` never saw the parenthetical `(N2R;SL)` and fell to the
  taxonomy defaults for `who`/`who2`/`hand`/`balance` — fabricating dancers the
  source never named and, because `square_through` defaults `balance:true`,
  doubling the balance the Caller's Box writes as a *separate* preceding line.
  A `tcbFigureFrontEnd` pre-recognizer now decodes the pass list the way the
  `hey` and `grand right and left` decoders already do: odd 1-based passes fill
  `who`, even passes fill `who2` (each parity must be internally consistent),
  hands alternate by parity from the first pass, `places` comes from the pass
  count, and `balance:false` is emitted explicitly for import fidelity (the
  `_roryOMore` precedent). This is the whole class of pass-list square-throughs,
  not only *Square Through 2*. OWASP bounds on `n` (2..10) and the cell count.
  The pass-list codes this consumes are the line's structured payload and are
  distinct from the prose parenthetical qualifiers tracked in #744, which this
  does not touch. Caller's Box and ContraDB still disagree on the *first*
  dancer for this dance (`N2` = `nextNeighbors` vs. `neighbors`), so the two
  imports are not byte-identical even after this fix — only the fabrication and
  the doubled balance are removed.

### Changed

- Catalogue and classify persisted fields.
- Add fixture-validity tooling and repair drifted fixtures.
- Normalize test import ordering.
- Report orphaned fixture-invalid markers.
- Resolve fixture paths independently of the working directory.
- Adopt Drift schema verification and raise the support floor.
- Export programs as JSON while suppressing venue addresses.
- Fold balances into `square_through`.
- Add archive-import choreographer-preservation coverage.
- Mark repository `upsert` results as required.
- Establish reactive repository watch APIs.

- **Star grip and single-file flags are now canonical render tokens (taxonomy
  v27, #749 Gap B + #840).** `star.grip`, `promenade.singleFile`, and
  `circle.singleFile` are now emitted by `renderCanonical`, so they appear in
  `dance_fts` and are FTS-searchable. A one-shot derived rebuild fires on first
  open to backfill existing databases.

  `contraTaxonomyVersion` bumped 26 → 27. No SQL schema change.

  Render form changes:
  - `star.grip`: `"star right - hands across - 4 places"` /
    `"star left - wrist grip - 4 places"` (grip clause added to all render
    paths; `none` still emits no clause).
  - `promenade.singleFile`: `"single file promenade along"` / `"…across"` — `who`
    always dropped; `dir` always shown even at the `across` default (v27
    ruling).
  - `circle.singleFile`: `"single file circle clockwise N places"` (prefix form
    replaces the v26 suffix; `turn:'left'` = clockwise per contra convention).
  - Canonical form for circle: `"single file promenade clockwise N places
    (circle)"` — parenthetical keeps "circle" in the FTS index.

- **ContraDB importer captures `dir:'along'` for single-file promenade (#749
  Part A).** The bare direction token immediately after `promenade` in a
  single-file line is now consumed as `params['dir']`. Previously it was left
  in the note.

- **TCB "Single file promenade clockwise/counterclockwise" now imports as
  circle (#749 Part E / #840).** Added `_singleFileCircleRecognizer` to
  `tcbFigureFrontEnd.preRecognizers`. Clockwise → `turn:'left'`;
  counterclockwise → `turn:'right'`. Recognizer is placed before
  `_sideRunAnnotation` so the `;`-run decoder does not claim it first.

- **General `;`-run consume (#843, Parts B and C, NO taxonomy change).** New
  pre-recognizer `_sideRunAnnotation` in `callersbox_figure_dialect.dart`,
  placed LAST in `tcbFigureFrontEnd.preRecognizers` so the four existing
  bespoke decoders (`_hey`, `grandRightAndLeftFromPassList`,
  `_squareThroughPassList`, the balance-a-wave decoder) keep every line they
  already claim.

  Unlike those four it lowers nothing onto a bespoke structure: it reads the
  same `<people-code><R|L>` notation and fills whatever slots the move it landed
  on declares. **The slot lookup is keyed on `ParamKind`, not on the param
  name.** #870 established the query-the-taxonomy pattern but keyed on the
  literal name `hand`; of the twenty moves with a side slot, seven call it
  `shoulder` and two call it `centerHand`, so a name check silently misses nine.

  **Values are written even when they equal the taxonomy default** (owner
  ruling). Byte-identical at both identity layers — `renderCanonical` and
  `figureCanonicalKey` both build from `effectiveParams`, which fills defaults —
  so the 2,388 same-value cases raise no #686 "Variation?" prompt. The 116
  inverse-value cases DO change the key, and should: the stored choreography
  contradicted its source.

  Dancer identity (Part C) fills `who`/`who2` where the move declares them, odd
  1-based positions naming `who` and even `who2`. `pass_through` declares no
  `who`, so its dancer code is dropped rather than forced into a slot the move
  does not have — writing it unconditionally makes `validateFigure` reject the
  figure and sends 2,136 corpus lines to the custom fallback.

  **A cell is a PASS**, so a move modelling fewer passes than the run states
  declines. In particular `square_through`'s cell count must equal `places`:
  #799 deliberately refused to guess the unstated third pass of `Square through
  3 (N2R;SL)`, and this decoder must not undo that ruling by the side door. A
  run contradicting a prose-stated side falls THROUGH to today's reading (prose
  wins, annotation dropped) rather than declining to custom — forcing custom
  would regress a line that structures today.

  Corpus (pristine `f3030cbc`): 2,504 dropped runs consumed — `pass_through`
  2,136, `square_through` 159, `cross_trails` 98, `pass_through + turn_alone`
  88, plus a short tail. Zero move-id deltas, zero beat deltas, zero
  custom/structured flips.

- **`O` documented in `tcbPassPeople`'s deliberate omissions (#843).** The most
  common unmapped prefix in the corpus (72 cells, ahead of `Ph` 21 and `SRN`
  17) was absent from both the map and its documented omissions list, which read
  as an oversight rather than a decision. No `opposites` token is added —
  `O` is primarily meaningful for non-duple formations (squares), which are
  not a current priority; behaviour was already correct (an unmapped code
  declines the run). Ruling by @ibanner56, confirmed 2026-08-11: non-duple
  formations are not immediately pressing.

- **`contraTaxonomyVersion` 26 (#843, Part A).** `star_promenade` LOSES its
  `hand` param and `{hand}` leaves its `renderTemplate` — the first param
  removal in this taxonomy (v19 retired a whole move; v21 renamed one).

  Owner ruling (2026-08-06): `who` names the dancer you PICK UP on the side,
  which is TCB's reading. The `hand` described a DIFFERENT pair — the two
  dancers in the centre — while rendering beside the subject, so "Neighbor star
  promenade right ½" implied a right-hand connection with the neighbour. TCB's
  flutterwheel decomposition shows both facts coexisting in one figure
  (`(4) Women allemande right 1/2` + `(4) Neighbor star promenade 1/2 (WR)`:
  `who` is `neighbors`, `(WR)` names the women), which is why they cannot share
  a slot.

  **Canonical-key change:** removing a declared param changes
  `figureCanonicalKey` for EVERY `star_promenade` figure, not only those that
  stored a `hand` — `effectiveParams` used to fill the `right` default for the
  rest. The derived rebuild is therefore OWED unconditionally — unlike the
  schema-v18/v19 precedents, which schedule one only when a figure actually
  changed — and is discharged by `_stripStarPromenadeHandIfNeeded` (marker
  `starPromenadeHandRemovalDoneKey`, written after success), mirroring #870.
  Owed is not the same as always-called: the pass skips its own rebuild when an
  earlier sweep already rebuilt during the same `ensureMigrated`, since that
  rebuild already paid the debt.
  **No DB schema bump:** nothing structural changes, and a leftover stored
  `hand` is already inert because `effectiveParams` iterates the MoveDef's
  declared params only. The strip is hygiene — it stops dead data resurrecting
  if a later taxonomy re-declares `hand` here with another meaning.

  Stored explicit `hand` values are DROPPED rather than converted into the new
  centre note: `figures_json` does not record which adapter wrote a figure, and
  the value means the real centre hand on a ContraDB-imported figure but a
  default on a TCB one. (Decided by the implementing agent, not the owner.)

- **Doc correction in the v25 block.** It claimed "the taxonomy version bump
  triggers a derived rebuild". It does not — `Taxonomy.version` is stored on the
  object and is never read by any runtime code, and #870's rebuild in fact came
  from its own settings-marker pass. Believing the claim is how a canonical-key
  change ships with a stale FTS index, so the mechanism is now named explicitly.

- **`FigureFrontEnd` gains an optional `declineToCustom` veto.** A front-end
  cannot decline a move by deleting its own recognizer: the shared recognizers
  in `figure_parser.dart` are source-neutral and will claim the line anyway.
  ContraDB's `star promenade` needed a real veto, since its subject means the
  centre role there and the pick-up relationship everywhere else. Runs before
  every recognizer, inside the existing try, so a throwing predicate degrades to
  custom like anything else.

- **TCB star-promenade centre annotation (#843).** New pre-recognizer
  `_starPromenadeAnnotation` in `callersbox_figure_dialect.dart`, on the
  existing `_annotatedMatch` seam (so it inherits the OWASP annotation caps and
  adds no new bound). `(WR)` becomes the note `role2s by the right in the
  center` — canonical role tokens, so it renders under the active dialect
  instead of freezing `W`. `who` is never written or overwritten. Anything that
  is not exactly one mapped `<people-code><R|L>` cell (multi-cell run, unmapped
  prefix, no `R`/`L` tail) is preserved verbatim rather than approximated,
  mirroring `_gateAnnotation`'s treatment of `(men stay put)`.

  Corpus (pristine `c9a0185f`, 24,107 files / 20,516 parseable / 11,499
  `Permission: full`): 626 raw lines import as `star_promenade`, all 626 carry
  an annotation, 625 are exactly one mapped cell (`m` 358, `w` 265, `n`/`n1` 2)
  and 1 is an unmapped `c` prefix. ZERO carry a prose hand, so the visible
  change is the removal of a DEFAULTED "right" that rendered on every one.

- **ContraDB star promenades decline to custom (#843).** Both producing paths
  are closed: the `'star promenade'` `_MoveMap` entry in
  `contradb_adapter.dart` is removed, and `contraDbHtmlFigureFrontEnd` carries
  the `declineToCustom` veto (its own recognizer is deleted, which alone was not
  enough). A deliberate, owner-accepted structure regression; the custom
  fallback keeps ContraDB's wording (scrubbed — role terms are canonicalized on
  every custom figure, so it is not byte-verbatim). **The count of affected ContraDB
  dances is NOT measured** — no ContraDB corpus or dump exists locally or is
  documented in `docs/research/contradb.md`.

- **`contraTaxonomyVersion` 25 (#870).** Three changes:
  - `balance` gains a `hand` param (default `unspecified`, choices
    `_handOrUnspecified`). Precedent: `form_long_waves.hand` (v21).
    **Canonical-key change:** every `balance` figure's `figureCanonicalKey`
    gains `hand=unspecified` — two different notions of "canonical" are in play
    (the renderer's canonical text vs. `figureCanonicalKey`'s dedupe/FTS key;
    `ParamVocab.unspecified` renders as empty but is a non-null STRING that the
    key includes). A derived rebuild is triggered by
    `inversePairNormalisationDoneKey`.
  - `MoveAlias` gains an optional `inversePairId` field. Two pairs declared:
    `swat_the_flea` ⇄ `box_the_gnat` (hand), `see_saw` ⇄ `do_si_do`
    (shoulder). `meltdown_swing` is not part of a pair (`prefix` is not a
    two-valued axis).
  - `Taxonomy.resolvedMoveId(figure)` re-routes a figure whose effective param
    contradicts its alias pin to the correct half of the pair. Called at write
    time (the single convergence point: `DanceRepository._upsert`) rather than
    on every read — `effectiveParams` (hot path) is untouched.
  - One-time normalisation of existing incoherent `figures_json` entries via
    `_normaliseInversePairMoveIdsIfNeeded` (rides the same startup path as
    `_recomputeSectionLabelsIfNeeded`). **Fresh install:** no incoherent figures
    exist; the scan finds nothing and writes the marker immediately.

- **TCB balance hand annotation extraction (#870).** New pre-recognizer
  `_balanceHandAnnotation` in `callersbox_figure_dialect.dart` extracts
  `(RH)` → `right`, `(LH)` → `left` from balance lines before
  `_stripAnnotations` drops them. The parenthetical is consumed into the
  `hand` param, not preserved as a note.

- **Balance fold hand threading (#870).** `_foldBalanceIntoMove` threads
  `balance.params['hand']` into the merged figure when the balance states a
  hand and the move accepts one. The convergence-point normalisation then
  re-routes the move id if the hand contradicts the alias pin.

### Removed

- Remove unused raw payload and snapshot storage.

## [0.1.0-beta.6] - 2026-08-01

### Changed

- Scope calling history to the default caller.
- Index `program_slots.dance_id`.
- Canonicalize hand-typed prose through the dialect chokepoint.
- Correct the v21 byte-stability documentation.
- Correct the rename/rebuild documentation.
- Bound courtesy-turn facing lookup at the search operation.
- Update `meanwhile` test fixtures.
- Restore verbatim storage of hand-typed prose, reverting the earlier
  canonicalization.

- **The sentinel workaround params now carry their natural `ParamKind`s
  (#739). Type information only — no behaviour change, no
  `contraTaxonomyVersion` bump.** `form_long_waves.hand` was declared
  `ParamKind.choice` and is now `ParamKind.handedness`;
  `mad_robin.direction` and `butterfly_whirl.direction` were `choice` and are
  now `ParamKind.spinDirection`. Each keeps its existing `choices` list, which
  already held the fixed vocabulary plus the `unspecified` sentinel. The
  `choice` declarations existed for one reason only: the typed dropdown kinds
  (`handedness`, `shoulder`, `spinDirection`, `fraction`, `direction`) used to
  render and validate from a *hardcoded* vocabulary that ignored
  `spec.choices`, so a sentinel declared on one of them was offered nowhere and
  rejected by the validator. All three consumers of the kind + `choices`
  contract now read `spec.choices ?? <fixed vocabulary>` — the figure param
  editor and `ParamSpec.validate` (#726), and the Advanced-search facet's
  `figureParamChoices` (#746) — so the workaround buys nothing and cost the
  taxonomy its type information.
  - **Nothing a user can see changes.** Verified by dumping every observable
    output for the whole taxonomy before and after — canonical text, display
    and verbose renders under every preset dialect, `renderSummary`,
    `validateFigure`, `effectiveParams`, snippet signatures and their
    descriptions, `ParamSpec.validate` over a fixed probe set, and
    `figureParamChoices` for every param of every move — and diffing:
    byte-identical (93,479 lines, matching SHA-256). Canonical text is the
    dedupe/FTS key, so this is the invariant that mattered.
  - **No `contraTaxonomyVersion` bump.** The constant is not serialized
    anywhere (it feeds only `Taxonomy.version`), no `MoveDef`, param, default
    or vocabulary changed, and no stored figure is rewritten — the same
    reasoning that applied to the `progressionCapable` removal (#551).
  - **`gate.direction` deliberately stays a `ParamKind.choice`**, and its
    comment now says so explicitly. Its domain includes `mirror` — the
    two-couple gate — which `ParamKind.spinDirection` (`clockwise`/
    `counterclockwise` only) cannot express, so it is not an instance of this
    workaround and converting it would silently drop `mirror`.
  - **`ParamVocab.unspecified`'s doc comment now states the rule instead of
    listing the params.** It enumerated which params opt into the sentinel and
    had already drifted (it omitted `form_long_waves.hand`/`whom` and most of
    the `gate.*` family). It now says what is actually true — a param admits
    the sentinel iff it names it in `ParamSpec.choices` and its kind's
    validator consults `choices`, which explicitly includes the typed kinds —
    and points at `sentinel_choices_test.dart` as the mechanically-enforced
    source of truth, so it cannot drift again.
  - **New guards.** `sentinel_choices_test.dart` now fails any
    `ParamKind.choice` whose domain, minus the sentinel, is exactly one of the
    fixed vocabularies (the workaround's precise signature, and one that does
    not flag `gate.direction`'s superset domain). `facet_param_choices_test.dart`
    gains the missing direction: the search facet must offer a param's declared
    domain *verbatim*, since the pre-existing sweep only caught the facet
    offering too much and would have stayed green while `unspecified` silently
    vanished from the search dropdown.

- **BREAKING (data): `form_a_short_wave` is renamed `form_short_waves` (#295).**
  The move is the whole set's short waves, and every Caller's Box wording is
  "wave of four" / "short waves", so its display label is now **"form short
  waves"** (was "form a wave"). Because stored figures carry the old move id
  this ships **`CompendiumDatabase` schema v19**, which rewrites `move` in every
  `dances.figures_json` blob — including sides nested inside a `meanwhile`
  container — and schedules a derived rebuild, but only when a figure actually
  changed. Per-row and per-figure parse-never-throw: an unmappable or malformed
  entry is left byte-identical and rides the non-destructive unknown-move path
  (#358). The pre-rename label stays searchable as a `searchKeyword`. Callers
  referencing the id in code must update it; there is no alias.

- **The fused `allemande_orbit` move is retired in favour of
  `meanwhile[allemande, orbit]` (#295).** With `orbit` now recognized
  standalone, the combined "X allemande while Y orbits" figure is modeled as a
  `meanwhile` container: the CallersBox `||` fan-out and the ContraDB `while`
  fan-out both produce it automatically, and the ContraDB combined-line
  recognizer plus the ContraDB structured-import shorthand build it directly
  (capturing the source's explicit orbit direction and orbiting pair). The
  `allemande_orbit` MoveDef and its dialect renderer are removed. **Schema
  migration v17 → v18:** stored `allemande_orbit` figures in `figures_json` are
  rewritten into `meanwhile[allemande{who, hand, turn=old inner},
  orbit{who=invert(who), turn=direction derived from hand, amount=old outer}]`,
  carrying the fused figure's beats as the shared container total. The rewrite
  is per-row/per-figure parse-never-throw — a figure with a wildcard hand or a
  non-invertible `who` is left byte-identical (falling through to the
  unknown-move path) rather than fabricated — and schedules a derived-index
  rebuild only when a figure actually changed.

- **A CallersBox annotation note no longer displaces a recognizer's own note
  (#729's collision, as it applies to the new `walk forward` anchor).**
  `_withAnnotationNote` combined the two with `??`, which was correct while only
  `gate` and `courtesy_turn` (neither of which emits a note) used it. It now
  JOINS them — recognizer note first, `'; '` separator, the joined string
  truncated on a rune boundary to the existing `_maxAnnotationNote` cap — so
  `Walk forward to N2 (women going on slight right diagonal, …)` keeps both its
  `to n2` destination and the parenthetical. No existing figure changes.

- **The two `gate` moves are now ONE figure (`contraTaxonomyVersion` 22,
  `CompendiumDatabase` schema 20).** `gate` (ContraDB) and `rotation_gate`
  (The Caller's Box, taxonomy v15) both rendered the display name "gate" and
  appeared as two identical rows in the move picker. The merged `gate` carries a
  direction, a duration **and** an ending facing; `rotation_gate` is removed and
  stored figures of both are rewritten by the schema-v20 migration (per-row and
  per-figure parse-never-throw, recursing into `meanwhile` containers, beat
  totals preserved exactly). Chains after the schema-v19 wave-move rename;
  neither step adds a column or table.
  - **Two source misreadings corrected**, verified against `libfigure`
    (github.com/contradb/contra @ master). `figure.js:841` renders a gate as
    `words(ssubject, smove, sobject, "to face", sgate_face)` over
    `{up: "up the set", …}` (`param.js:711`) — ContraDB's `face` is the
    **ending facing**, not "which way `who` orbits `whom`" as v15/v16 recorded,
    so the two sources were never in conflict. And `figure.js:844`
    ("*'ones gate twos' means: ones, extend a hand to twos - twos walk forward,
    ones back up*") shows `who` **backs up** and `whom` **walks forward**.
  - **TCB's subject maps to a new `pair` slot, never to `who`.** It names the
    pairing you gate *with*, a third axis from ContraDB's "which side backs up"
    (whose domain, `chooser.js:114`, cannot even hold `neighbors`/`partners`).
    Reusing `who` would have silently reinterpreted every TCB-imported gate.
    Same shape as the `mad_robin.whom` split at v20.
  - **`goodBeats` widens to `[2, 3, 4, 6, 8]`** — the counts attested across the
    186 gate lines in the 24,107-dance TCB corpus. The three 3-beat lines were
    verified rather than assumed: all are a 6-beat `Modified right and left
    through` compound split evenly into 3 + 3, which our own importer emits as
    children, so excluding `3` would warn on real imported data.
  - Every param defaults to the `unspecified` sentinel, so each source asserts
    only what it states. `turn` is the first `ParamKind.rotation` to opt into
    that sentinel (`ParamSpec.validate` now accepts it when a rotation spec
    lists it in `choices`), because ContraDB's gate has no amount param at all.

### Removed

- Remove the progression-capable editor hint.

- **`gateEndFacing` (the "derived taxonomy value" exemplar) is WITHDRAWN.** It
  derived a gate's ending facing from a nominal `in` start orientation, so every
  half-turn gate rendered "to face out of the set" — including straight after a
  down-the-hall, where the answer is "up". Passing the real start facing would
  not have fixed it: the rule is only ever *relative*, and promoting it to an
  absolute cardinal needs the orientation the dancers arrive in, i.e.
  choreography simulation. The facing is stored data now (`gate.face`).
  `taxonomy/gate_facing.dart` keeps only the shared `gateFacings` /
  `gateDirections` vocabulary, and the "Derived (computed-at-render) taxonomy
  values" section of `docs/design/figure-taxonomy.md` records the withdrawal.

### Fixed

- Recognize ContraDB `balance & <move>` prefixes.
- Parse Caller's Companion beat prefixes robustly.
- Extend ContraDB star, box-the-gnat, pass-through, and chain recognition.
- Fold trailing wave balances into pass-the-ocean.
- Bound and sanitize Phrase-table ingestion.
- Preserve program provenance in archives.
- Sanitize imported program text.
- Escape SQL `LIKE` metacharacters.
- Make guarded deletes atomic.
- Read archives transactionally.
- Chunk large repository `isIn` queries.
- Decode custom-field choices tolerantly and avoid duplicate choreographer
  loads.
- Correct low-severity equality, plurality, cryptography-comment, and CI
  issues.
- Preserve unstructured semicolon clauses as notes.

- **The rotation param editor represents the `unspecified` sentinel instead of
  coercing it to `1.0`.** `FigureParamEditor`'s `ParamKind.rotation` branch fell
  back to `1.0` for any non-numeric value, so `gate.turn`'s sentinel displayed as
  "1 turn" — a value no source stated — and the first stepper nudge would have
  promoted that fabrication into stored data. A rotation spec that lists
  `ParamVocab.unspecified` in `choices` now renders an explicit unset state,
  disables decrement while unset, adopts the domain minimum on the first
  increment (an unambiguous user action rather than a seeded "typical" value),
  and offers a clear affordance back to unspecified. Rotation specs WITHOUT the
  sentinel keep the numeric fallback unchanged.

- **Caller's Box gate annotations are no longer silently dropped.** 82 of the
  corpus's 186 gate lines state which side moves — `(ones forward)`,
  `(men stay put)`, `(women are posts)` — and a *structured* gate discarded it
  (the `()`/`[]` strip is recognition-only, so only the custom fallback kept
  it). A `tcbFigureFrontEnd` pre-recognizer now reads them and splits by whether
  the stated verb matches a slot's meaning: `"<dancers> forward"` naming a set
  we model (60 lines) maps onto `whom`, which means precisely "walks forward";
  **stationary** phrasings (`(men stay put)`, `(women are posts)`) fit neither
  `whom` nor `who` (which backs up — also moving) and are never structured; and
  anything else is preserved verbatim as the note. OWASP bounds on the
  annotation count, per-annotation capture length and joined note length.
  New `resolveDancerSetPhrase` in `figure_parser.dart` resolves a dancer phrase
  only when it consumes the whole phrase, so a partly-understood fragment
  resolves to `null` rather than to its first dancer word.

- **Caller's Box `chain`/`promenade`/`right_left_through` no longer silently
  drop a parenthetical qualifier — including one that NEGATES the
  choreography (#729).** `"Ladies chain to partner (optional double courtesy
  turn)"` and `"Partner promenade across (without courtesy turn)"` used to
  structure while losing the annotation entirely (`_stripAnnotations` is
  recognition-only), so the negating form left the imported figure asserting
  the opposite of what the source said. Three new `tcbFigureFrontEnd`
  pre-recognizers (mirroring `gate`/`courtesy_turn`/`walk forward`) now
  preserve every qualifier verbatim as the figure's note, for BOTH additive
  and negating wordings — a deliberate, owner-ruled choice: no new taxonomy
  flag models "a courtesy turn did or did not happen" on these moves, so the
  structured figure still asserts the un-negated choreography while the
  contradicting words live in the (human-readable, not machine-checked) note.
  `chain` and `right_left_through` already emit their own recognizer note
  (`to <dancer>` / `same-role`); the note-combine fix that keeps that note
  from being displaced (see "Changed", above) is what makes these two safe.
  Measured over the `Permission: full` corpus (117,981 figure lines / 12,001
  dances): **0 move IDs, 0 beat totals and 0 custom/structured flips
  change**; 1,061 figures gain or extend a note (`right_left_through` 594,
  `chain` 416, `promenade` 51).

- **A figure `note` leaked canonical role tokens (`role1s`/`role2s`) into
  plain-text export instead of the reader's dialect terms (#715).**
  `danceToPlainText` now routes the note through `FigureRenderer.renderFreeText`,
  mirroring how `callingNotes`/`walkthrough` are already rendered. Audited
  every other display/export path (dance detail, PDF export, perform mode) —
  each already called `renderFreeText`, so this was the only raw emission.
  `walkthroughOverride` (the per-figure walkthrough snippet override) was also
  checked and is editor-only; it is never emitted by any export/display path,
  so it stays out of scope.

- **A TCB compound parent with a `(START-END)` beat span was not recognised as a
  compound, corrupting section beats (#295).** `_beatsPrefix` gained span
  support in #555, but `_compoundParent` did not, so a block like
  `(7-12) [Top two couples] Neighbor flutterwheel:` fell through to the ordinary
  per-line path: the parent became its own figure **and** its indented children
  were emitted alongside it, so the block contributed parent + children beats
  (6 + 6 = 12 instead of 6) and every later section label drifted. The parent
  and child patterns now accept a span with the same inclusive
  `END - START + 1` rule the per-line beats prefix uses; a backwards span
  (`(12-7)`) yields 0 beats and safely declines the collapse. Covered by its own
  regression group.

- **Silent duplicate dances on program import (#685).** Every author-name
  field (a choreographer string, a Caller's Box `Authors[]` element, a
  Caller's Companion "by" line, `Author1`/`Author2`) now routes through one
  shared, ReDoS-safe `splitAuthorNames()` tokenizer instead of each adapter
  splitting (or not splitting) multi-author strings differently. This makes
  dedupe's author-overlap signal consistent across sources, and
  `DedupeIndex.fuzzyMatches` now *guarantees* an exact-normalized-title match
  with an overlapping tokenized author set is surfaced as a confident
  candidate (`DedupeCandidate.confident` / `DedupeVerdict.hasConfidentMatch`)
  regardless of score-threshold tuning — such a pair can no longer silently
  resolve to `isNew`.

### Added

- Import Caller's Companion Phrase-table choreography.
- Flag repeated figure/phrase combinations in adjacent dances.
- Mark already-imported ContraDB programs.
- Add partial-hey meeting targets.
- Seed shorthands from Caller's Companion call buttons.
- Recognize ContraDB single-file promenade/circle and take-only give-and-take.
- Show formations in the program matrix.
- Create venues from `.USR` set locations.
- Import `.USR` related-dance links.
- Add figure-level variation diffs to import deduplication.

- **The Caller's Box `walk forward` lines now map onto existing moves (#733) —
  NO new `MoveDef`, no `contraTaxonomyVersion` bump, no schema migration.**
  `walk forward` appears on **879** figure lines of the `Permission: full`
  corpus (11,499 dances); it is three families, none of which needs a move:
  - **Absorbed into `form_a_long_wave` (142 lines).** `[<dancer>] walk forward;
    form long wave in center` emits ONLY the wave figure — the move's `in`
    defaults to `true` and its rendered line already reads "*&lt;who&gt; dance in
    to a long wave in the center*", so a separate travel figure would state the
    inbound travel twice. The walk clause's dancer is **transferred** onto the
    wave's `who` and `assumedSubject` is cleared: the role is stated on the WALK
    clause and never on the wave clause, while `form_a_long_wave.who` defaults
    to `role2s`, so absorbing without the transfer would have rendered all 66
    `Men walk forward …` lines as women's figures.
  - **`pass_through()` + `form_short_waves` (127 lines).** `walk forward; form
    wave of four with <dancer>` walks into a wave with the dancer you are not
    currently facing, which is a pass through; the wave clause already parsed on
    its own.
  - **`pass_through()` with the destination as a note (181 lines).**
    `walk forward to <dancer>` — the `to <dancer>` names the DESTINATION you
    arrive at after passing your current neighbour (the standard contra
    progression), not a dancer you pass. `pass_through` has no destination
    param, so the destination rides as the figure's note (`to n2`), the shape
    `chain` already uses for its `to <dancer>` target; that keeps `to n0` /
    `to n1` / `to shadow` distinguishable from the ordinary progression target.
  - **`dir` and `shoulder` are never written.** Both are `pass_through`'s own
    taxonomy defaults; writing them would assert a direction and a shoulder the
    source did not state. Verified corpus-wide: the count of pass-throughs
    carrying a `dir` is unchanged (2,201) and none carries a `shoulder`.
  - **Prefer-custom everywhere else.** A bare `walk forward`, any travel
    qualifier the mapping cannot carry (`one step`, `slowly (step; step)`,
    `until right shoulders are adjacent`, `(out of the set)`), a non-dancer or
    qualified destination (`to center`, `to next star`, `to shadow S1`), a
    stated subject on either pass-through reading (`pass_through` has no `who`),
    and **every diagonal walk-forward line** (`form_a_long_wave` has no `dir` at
    all; `form_short_waves`'s `dir` describes the wave's orientation, not the
    direction of travel; `(optional spin)` has no slot) stay `custom`. 55 lines
    carry a diagonal on the walk clause; 29 of them would structure if it were
    flattened away, which is the measured cost of declining.
  - **Measured over the whole mirror**, `Permission: full`, mixers INCLUDED
    (11,499 figure-bearing dances — the other 9,017 parseable records are
    metadata-only stubs with no figures): custom figures 20,452 → **19,996**
    (−456), structured share 80.34% → **80.79%** (+0.45pp), **451**
    `walk forward` lines newly structuring end-to-end (0 → 451), and
    **per-dance beat totals byte-identical for all 11,499 dances**. Measured
    against `22d5664b` (i.e. on top of #734); that share is not comparable as
    an absolute to #734's own non-mixer 80.96%/82.57% series, though the
    deltas are. `atypical_beats` warnings rise by 340, almost all a 4-beat
    `pass_through` (`goodBeats: [2]`) — a leisurely pass through is a warning,
    never an error, and no beats param is fabricated to suppress it.
  - **Composes with #734.** One line structures only because both changes are
    present (dance 8166 B1, `… Pass through across (NR); face partner; walk
    forward to partner`): #734 note-ifies the middle facing clause, #733
    structures the trailing walk clause, and neither alone gets the line.
    #734's "a LEADING clause never note-ifies" rule is untouched — this change
    removes `Walk forward; form long wave in center` from the set where the
    leading clause FAILS (it is absorbed instead), rather than weakening the
    rule; the two tests pinning it now use `Women walk forward; form wave of
    four with N2`, which still fails at the leading clause because
    `pass_through` has no `who` slot.

- **New `courtesy_turn` move (`contraTaxonomyVersion` 23; `CompendiumDatabase`
  schema stays **20** — purely additive, no migration).** The Caller's Box
  writes a standalone courtesy turn on **115** of its 24,107-dance corpus's
  figure lines and, until now, every one of them — 228 lines mentioning one in
  total — fell to `custom`.
  - **Entirely TCB-sourced.** ContraDB models this figure **nowhere**: a
    repository-wide code search of `contradb/contra @ master` for "courtesy"
    returns zero hits. Its `chain` carries exactly four params
    (`subject_role_ladles`, `by_right_hand`, `set_direction_across`, `beats_8`)
    and its `right left through` exactly two; neither has a courtesy-turn slot,
    flag or ending facing. ContraDB treats the courtesy turn as an
    unparameterized sub-component of those figures — which is precisely why a
    TCB line writing one as its OWN figure line had no home.
  - **Four slots, each backed by a corpus census.** `who` (stated on every
    line — partner x53, neighbor x39, N2 neighbor x13); `whom` (**no source
    states it** — there is no two-dancer `X courtesy turn Y` form anywhere in
    the corpus, so it is authoring-only and never filled on import); `direction`
    (10 lines state one, all `clockwise`); `endFacing` (13 lines).
  - **`endFacing` is a DANCER, not a facing.** Despite sharing a name with
    `swing.endFacing`, it does **not** hold the four set-relative cardinals.
    Every attested value is a neighbor relationship — `, face N2` x8,
    `, face N3` x4, `, face N0` x1 — mapped through `tcbPassPeople`. The corpus
    does write cardinal facings on courtesy-turn lines, but always after a `;`,
    where the existing all-or-nothing compound rule keeps the line whole-custom
    before any recognizer sees it.
  - **`direction` deliberately carries no `unspecified` sentinel.**
    `ParamKind.spinDirection` is rendered by the app's param editor from a
    hardcoded vocabulary that ignores `spec.choices` (issue #726), and the
    editor's dropdown reconciliation would push a substitute value back into the
    draft — so a sentinel there would silently rewrite "unstated" into
    "clockwise" on open. A courtesy turn wheels clockwise by construction, so
    the real default is honest and no sentinel is needed.
  - **`goodBeats: [2, 3, 4, 6]`** — the counts attested across the 115 claimable
    lines (4 x97, 2 x8, 3 x6, 6 x4). The `5` and `8` a naive grep finds belong
    to lines that can never structure as this move. The marginal values were
    verified in context rather than assumed, per the v22 precedent.
  - **Rendering is split canonical/display.** Canonical (dedupe/FTS) keeps the
    flat `'{who} {move} {whom} {direction} {endFacing}'`; the conditional
    wording — `{who} courtesy turn {whom, when present} {direction, when not
    clockwise} {"to face" + endFacing, when set}` — lives on the display path,
    as the merged `gate`'s "to face …" clause does.
- **The Caller's Box recognizer for courtesy turns**, reading
  `[<dancer>] courtesy turn [<dancer>] [clockwise|counterclockwise]
  [face <dancer>]` under the whole-line contract, plus a front-end
  pre-recognizer that preserves a TCB annotation (`(in center)`, `(continued)`,
  `[Ones and threes]`) verbatim as the figure's **note** — so a structured match
  loses nothing the `custom` fallback kept. That single contract is also what
  keeps every unmodelable wording honest, with no exclusion logic written: a
  **chain** (or right-and-left-through / promenade) that also names its courtesy
  turn stays whole-custom (30 lines — structuring it would double-count both the
  figure and its beats, and neither model has a slot for the qualifier);
  **"arky"** stays custom (7 lines — reversed roles, unmodeled, and ContraDB has
  no such concept either); a stated **rotation amount** stays custom (6 lines —
  the move has no `turn` param); and every unmappable dancer (`phantom
  partner`, `P1`/`P2`/`P4 partner`, `next corner`, `opposite neighbor`,
  `bottom couple`, `fives`) declines rather than being approximated.
  - Measured over the whole mirror with the real adapter: custom figures
    22,272 → **22,180**, structured share 78.69% → **78.78%**, per-dance beat
    totals **byte-identical** for all 20,516 dances. A secondary win: **13
    compound parents** (`Modified ladies chain to partner:`, `Wheel chain to
    neighbor:`) now decompose into their children, because their all-or-nothing
    child list was previously blocked by the one child that could not structure.

- **Balance-a-wave lines from The Caller's Box now import as real figures
  (#295, subsuming #296).** TCB writes "balance an existing wave" as its own
  line (`Balance wave of four (NR,WL)`, `Balance long wave (NR, women face
  in)`) — 4,613 lines across the 24,107-dance corpus, formerly the single
  largest custom bucket. No `balance_the_wave` move was added: the taxonomy
  expresses "a wave exists and is balanced" as the wave-FORMATION move carrying
  its `balance` flag, so such a line maps onto that move as ONE figure keeping
  its own beats.
  - `form_long_waves` gains `whom`, `hand` and `balance`. `whom`/`hand` default
    to the `unspecified` sentinel and `balance` to `false`, and
    `renderTemplate` is unchanged, so `renderCanonical` — the search/dedupe key
    — is byte-identical for every previously stored `form_long_waves` figure.
    (The short-wave RENAME below is a separate, deliberate canonical change.) `who` keeps its
    ContraDB meaning (the pair that faces IN); TCB states the same fact.
  - The display path now surfaces a wave's balance as a trailing
    ` - and balance` clause on both `form_long_waves` and `form_short_waves`,
    and `form_long_waves` renders the pair + hand when the source stated them
    (`form long waves - neighbor by the right, role2s facing in, role1s facing
    out - and balance`). This is issue **#296** — whose own reference to
    `form_an_ocean_wave` is stale, that MoveDef having been removed at taxonomy
    v14. `form_a_long_wave` and `pass_the_ocean` already embedded their balance
    and are unchanged.
  - The mapping runs as a FINAL pass of the CallersBox cross-line merge, so it
    only ever sees lines no existing fold claimed: a balance destined for a
    following swing / petronella / rory o'more / box the gnat / box circulate
    still folds forward, and a balance following an explicitly-formed wave still
    folds backward into exactly ONE form figure — now also carrying any hand or
    pair the balance line stated that the forming line did not.
  - TCB's `(NR,WL)` / `(NR, women face in)` annotation is decoded into params
    (the role pair is the wave's centre, the relationship pair its sides, hands
    opposite — verified on 2,560 of 2,764 corpus lines). Conservative: wave
    sizes we do not model, exotic formations (`intersecting`/`interlocking`/
    `circular` — refused on the trailing-balance FOLD path too, so a
    formed-then-balanced wave never loses the qualifier either; 86 corpus lines
    carry such a qualifier, of which 85 already fell to custom and exactly 1 was
    being folded and losing it), two-hand-hold annotations, people codes the
    shared
    `tcbPassPeople` map deliberately omits (square corners, mixer partner
    series, phantoms, trail buddies) and `Balance long wave for all in center`
    all stay custom.
  - `form (a) wave of four [with <dancer>]` — TCB's dominant forming wording —
    now structures too, so the explicit-forming merge can fire.
  - Measured over the full mirror: custom figures 24,775 → 22,272, structured
    share 76.24% → 78.69%, **per-dance beat totals byte-identical for all
    20,515 dances**, and no forward-merge move losing a balance. Taxonomy
    version → 21.

- **`Grand right and left` and `flutterwheel` now structure, with NO new
  taxonomy moves (#295).** Both are compound shorthands, so instead of crowding
  the taxonomy they are lowered onto moves that already exist —
  `contraTaxonomyVersion` stays at 20 and no DB migration is implied.
  - **`Grand right and left (<pass list>)` → one `pull_by_dancers` per stated
    pass**, each carrying that pass's dancer (`who`) and hand.
    `grandRightAndLeftFromPassList` runs on `parseFigureLines`'
    no-top-level-separator fall-through and reuses the hey decoder's people-code
    map (TCB writes one notation for both). Evidence: *334* by Diane Silver in
    both databases — TCB #10042 A2 `(4) Grand right and left (N3R;N2L)` is
    ContraDB #3403 A2 `[2] 3rd neighbors pull by right` + `[2] 2nd neighbors
    pull by left`; ContraDB has no grand-right-and-left figure at all.
  - **An unknown compound parent whose children ALL structure now emits the
    CHILDREN**, each with its own source-stated beats, instead of one custom
    parent. This is a **general** rule over TCB's `(beats) Name:` +
    indented-children convention, not a single-figure special case: it covers
    **877 compound blocks across 81 distinct parent names** in the full corpus —
    `interrupted square through 2`/`… 4` (331), `modified right and left through
    with partner/neighbor` (141), `flutterwheel` (135, e.g.
    `(8) Neighbor flutterwheel:` == `(4) Women allemande right 1/2` +
    `(4) Neighbor star promenade 1/2`), `open ladies/gents chain` (66),
    `georgia rang tang` (47), `hey along sides` (34) and a long tail.
    Known parents (`revolving_door`, …) still collapse to the single parent move
    exactly as before, and a block with ANY unstructurable child still stays one
    whole-custom figure — never a half-structured mix. **The parent's shorthand
    name is preserved verbatim (post-scrub) as a note on the first child**, so a
    meaningful qualifier — the "interrupted" in `Interrupted square through 2`,
    the "modified" in `Modified right and left through with partner`, or a name
    like `Georgia Rang Tang` — is never lost when the block is expressed as its
    parts.
  - **Beats are exact.** Grand right and left splits the source total evenly
    across the passes and **declines to custom when it does not divide evenly**
    (an uneven split would invent a per-pass duration the source never states);
    compound children already sum to the parent by the existing exact-sum guard.
    `deriveSections`' cumulative section placement is therefore unchanged.
  - **Prefer-custom is preserved.** A pass code the taxonomy cannot faithfully
    represent keeps the whole line custom rather than approximating it —
    notably TCB's *square* corners `C1`-`C3`, which are a different relationship
    from the ECD first/second corners `ParamVocab` models — as does any leftover
    prose (`Progressive …`, `Same-role …`, `[with N2]`, a second parenthetical,
    a trailing `;` clause). 128 of the corpus's 353 grand-right-and-left lines
    decompose; whole-corpus structured share rises 75.09% → 76.24%.
  - **Security (OWASP).** Imported text is untrusted: the pass-list fan-out is
    bounded by the new `kMaxPassListCells` (12), mirroring `kMaxMeanwhileSides`;
    over the cap, or on any malformed input, the line degrades to the unchanged
    custom figure rather than fanning out unboundedly or throwing.
  - The shared TCB people-code map gains glossary-backed `P1` (→ `partners`),
    `S1` (→ `shadows`) and `S2` (→ `secondShadows`), so hey pass lists using
    those codes now decode too.

- **`mad_robin` and `butterfly_whirl` now carry the detail The Caller's Box
  states (#295).** `mad_robin` gains a rotation `direction`
  (`clockwise`/`counterclockwise`) and `whom` — the pair you travel AROUND,
  which is a different concept from the existing `who` (ContraDB's pair that
  steps *in front*). `butterfly_whirl` gains `who` and the same `direction`.
  New conservative TCB recognizers structure "Mad robin clockwise around
  neighbor N2" and "Partner butterfly whirl counterclockwise"; each requires
  BOTH stated facts, so a bare "mad robin" / "butterfly whirl" — or a butterfly
  whirl with a rotation amount, which no source models — still degrades to a
  faithful custom figure. Sourced from TCB's glossary and a 5,147-line TCB
  sample (24/24 and 18/18 lines respectively state both facts); ContraDB models
  neither, so ContraDB imports keep asserting nothing. Taxonomy version → 20.
  Purely additive: every new param defaults to an `unspecified` sentinel that
  renders as nothing, so `renderCanonical` — the search/dedupe key — is
  byte-identical for every figure stored before v20 and no database migration
  is needed.

- **`orbit` is now a first-class move (#295).** A standalone `orbit` move —
  `who` (dancerSet), `turn` (`clockwise`/`counterclockwise`, reusing the
  existing spin-direction vocabulary), `amount` (rotation, default ½), and
  `beats` — recognized from The Caller's Box's standalone phrasing ("Men orbit
  clockwise 1/2"). The recognizer is conservative: both the direction and the
  amount must be stated, so a bare "orbit" stays a custom figure. Taxonomy
  version → 19.
- **`meanwhile` display rendering (#594).** Human-facing renders
  (`FigureRenderer.render`/`renderVerbose`/`renderSummary`) now join a
  `meanwhile` container's concurrent sides with the caller-facing word
  "while" (e.g. "Larks allemande left 1 while Robins orbit clockwise ½"; 3+
  sides chain the same separator). `renderCanonical` is unaffected — it keeps
  joining sides with the structural `meanwhile` move id, so the dedupe/FTS key
  stays byte-stable.
- **`meanwhile` container figure (#590).** A first-class figure for simultaneous
  action: a single `meanwhile` container groups ≥2 concurrent sub-figures
  (nested in `params['figures']`, encoded recursively via the same figure codec)
  that share one beat count (`params['beats']`). `Figure.isMeanwhile`,
  `Figure.subFigures`, and the `Figure.meanwhile(...)` factory expose it;
  `kMaxMeanwhileSides` (6) bounds the side count and nesting is **flat only**.
  It rides `figures_json` **additively** — no `figureSchemaVersion` bump.
  `deriveSections` counts the shared beats exactly once, the search indexer
  flattens the container so each concurrent side stays individually matchable
  (`filterByMove` + FTS), and the archive/.ccshare sanitizer recurses into every
  nested side (scrubbing free text) while enforcing the depth + side-count caps
  defensively (clamp/flatten, never throw). Non-fabricating: it records only
  "these happen at once," never a synthesized combined move.

## [0.1.0-beta.5] - 2026-07-29

### Added

- Add full ContraDB rendered-figure recognition.
- Accept localized Caller's Companion dates.
- Add per-dance walkthroughs.
- Expand Caller's Box figure recognition.
- Add custom-field category grouping and inline choices.
- Add per-figure walkthrough snippets.
- Add swing ending-facing parameters.

### Changed

- Document the derived-taxonomy-value convention.
- Add per-adapter figure front ends.
- Route free-text parsing through source front ends.
- Localize exported documents.
- Localize core diagnostics.

## [0.1.0-beta.4] - 2026-07-23

### Added

- Batch-edit dance levels.
- Distinguish parser-gap custom figures.
- Reparse import-gap figures.
- Add Venue storage and schema v14.
- Add diagnostics and rotating crash logs.
- Add venue editor and settings support.
- Resolve venues in exports.
- Add import-review consent for shared files.
- Batch-edit ratings, tunes, and custom fields.
- Add free-text figure entry.
- Add user-defined figure shorthands.

### Changed

- Batch dance child hydration.
- Add purge/export regression coverage.
- Add seeded parser and binary-reader fuzz tests.

### Fixed

- Resolve ambiguous shared-program slots to existing dances.
- Include referenced choreographers in shared programs.
- Preserve figure modifiers in export.
- Fix purge-related corruption.
- Garbage-collect orphaned choreographers and sources.
- Make replace-mode restore atomic.
- Bound import and `.USR` input sizes.
- Mark defaulted figure subjects as assumptions.
- Exclude soft-deleted dances from FTS.
- Sanitize imported control, bidi, and formatting characters.
- Batch and report derived-index rebuilding.
- Scope author and last-called sorts correctly.
- Deduplicate re-imported venues.

## [0.1.0-beta.3] - 2026-07-20

### Added

- Add first/second-half derivation and matrix badges.
- Add TCB rotation-gate figures.
- Import ContraDB callers and event dates.
- Add first/second-half calling statistics.
- Add sort-direction controls.
- Add called-count metadata.
- Add opt-in decimal turn rendering.
- Add inline emphasis for user-authored figure text.

### Fixed

- Auto-stamp performed dance slots.

## [0.1.0-beta.2] - 2026-07-19

### Added

- Snap beats to the new parameter default.
- Add a hide-alternates export option.
- Add colour-name theme seeding.
- Import programs directly from ContraDB.
- Seed “The Baby Rose”.
- Search ContraDB programs during import.
- Collapse TCB compound figures correctly.
- Receive shared archive bundles.

### Changed

- Batch program-slot loading.
- Split the overloaded `form_an_ocean_wave` move.

### Fixed

- Import Becket direction from TCB.
- Decode TCB `N1` hey passes.
- Add the program-debut marker and dance-first flag.
- Correct display-default and subject rendering.
- Preserve unknown moves non-destructively.
- Match ContraDB zig-zag, slice, mad-robin, revolving-door, and box-circulate
  wording.
- Match ContraDB terse-clause wording.
- Match ContraDB ocean-wave wording and migrate the old move.

## [0.1.0-beta.1] - 2026-07-17

### Added

- Scaffold Flutter workspace, pure-Dart core package, and CI.
- Implement the core domain model.
- Add figure serialization and the dialect-rendering engine.
- Add the Drift/SQLite storage layer.
- Add dance browsing, sorting, and filtering.
- Add the search AST, SQL compiler, and schema v2.
- Add Collection search and query building.
- Add custom-figure lingo and accessible figure reordering.
- Add custom-field management and text/number search facets.
- Add the simple figure-move taxonomy.
- Add dancer-interaction figure moves.
- Add choice-enum figures and single-dancer vocabulary.
- Add the places figure family and `ParamKind.places`.
- Add the hey/wave family and complete the ContraDB move set.
- Add active-dialect settings.
- Add taxonomy-keyword underlining for custom figures.
- Add Program CRUD and navigation.
- Add program event metadata and schema v3.
- Add dance levels and schema v4.
- Add dance-level search.
- Add program printing and export.
- Add the programming matrix.
- Add composed and revised dates.
- Add ratings, sorting, and filtering.
- Add choreographer contact data.
- Add choreographer contact editing.
- Add published-source citations and schema v8.
- Add published-source full-text search and schema v9.
- Add published-source search UI support.
- Make dialect settings fully editable.
- Add dialect substitutions for dancer terms.
- Auto-link dance cross-references.
- Add custom dialect name resolution and storage.
- Add by-phrase figure search.
- Add per-dance calling history.
- Add dialect-aware dance text/PDF export.
- Add verbose and screen-reader figure rendering.
- Add live program adjustments.
- Add source adapters and provenance tracking.
- Add ContraDB named hey durations.
- Add parameter-dependent beat counts.
- Add the generic JSON archive codec.
- Add generic-JSON import.
- Add Caller's Companion clipboard/text import.
- Add ContraDB import.
- Add Caller's Box JSON import.
- Add ContraDB HTML-link import.
- Add Caller's Companion `.USR` import.
- Add Caller's Box online search and direct import.
- Derive beats from figure parameters.
- Add shared free-text figure parsing.
- Resolve imported authors to choreographers.
- Add downgrade protection and backup-before-migrate guards.
- Add additional TCB figure recognizers.
- Search using all saved dialects.
- Recognize Rory O'More and hall figures.
- Merge cross-line balance/bend-the-line figures.
- Recognize heys as structured figures.
- Add `box_circulate`, `star_through`, and the weave-the-line alias.
- Persist and undo imported `.USR` programs.
- Recognize Slide, contra corners, and give-and-take.
- Add ContraDB online title search.
- Recognize line-of-four hall prefixes.
- Recognize facing-star rotations.
- Split TCB semicolon compounds.
- Decode compound circle/star turn amounts.
- Add value equality to `SearchEnrichment`.

### Changed

- Add regression coverage for the auto-size load/toggle race.
- Apply the active dialect to editor vocabulary.
- Update dependencies and the `share_plus` API.
- Lowercase shipped dialect role defaults.
- Ignore leading articles when sorting titles.
- Split matrix swing by role and hey by length.
- Harden CI and analyzer consistency.
- Reduce collection/program full hydration.
- Harden purge, FTS, export, bootstrap, and Perform tests.
- Consolidate free-text scrubbing.
- Move hey length earlier in editor ordering.
- Add version, Flutter, and schema single-source guards.
- Canonicalize imported role and do-si-do spellings.
- Normalize TCB dialect text before recognition.
- Document why TCB gates were not recognized.

### Fixed

- Correct phrase labeling, `DanceLink` invariants, and Formation documentation.
- Address search-core review defects.
- Regenerate `DanceLink` IDs when duplicating dances.
- Render swing prefixes without unwanted editor scrolling.
- Sanitize FTS5 query text.
- Harden startup, purge, and database-open handling.
- Match ContraDB figure-summary modifiers.
- Enforce hey ricochet limits.
- Render balance and long-lines summary modifiers.
- Align `star_through` with `california_twirl`.
- Deduplicate re-imported Caller's Companion programs.

## [0.1.0-beta.0] - 2026-07-10

- Initial package scaffold.
