# Findings, pre-release audit (2026-11-26 to 2026-11-29)

The pre-release audit read the 210 PRs merged after `v0.10.0-beta` (#2204 to #2554) and recorded these 190 findings. Code comments, tests and documents on `main` cite them as "pre-release audit finding X"; each has a heading below. The audit's ledger, where they were first recorded, was a private page in the audit lead's session.

Each entry gives the finding's title, its severity and state, the PRs it concerns, where it was found, what was found, its effect on users, and what became of it. Locations are at the audit commit (`523d849e`, or `8c4a56f5` for findings named L-) and have moved since. The auditors' evidence and reproductions are left out, because most relied on the audit's scratch space, which is gone; L10N-02 and L10N-05 carry theirs, which their text refers to and which cites only the repository. Severity is the review panel's where it reviewed the finding, and otherwise the auditor's (duplicates, merged before the panel, and BASE-01). In outcomes, "S" numbers (S12, S26, ...) name the audit's fix sessions, and "question N" the questions in [maintainer-decisions.md](maintainer-decisions.md): the decision sheet's, and two asked after it (90 and 91). Inside a finding's text, labels such as M17, L08, N01, T06, U05, A10 or S01 to S15 (in TESTS-11) name an auditor's mutants and probes, whose lists are not kept. Findings, severities and outcomes were written by agents (the auditors, the panel and the audit lead); the maintainer's own decisions are in [maintainer-decisions.md](maintainer-decisions.md).

States, as the panel set them (for duplicates and BASE-01, as the auditors set them): *accepted* (confirmed or judged likely), *plausible* (credible but not shown to happen in this release; many need a device or a reproduction to settle), *duplicate* (merged into another finding) and *rejected* (judged not a defect, or settled by the maintainer).

## A1-01: After the update every English and square dance reads in Larks/Robins: the dialect a caller had chosen or built is not carried to the new per-type dialects, and cannot be copied across

**Severity:** should-fix · **State:** accepted · **PRs:** #2248, #2282

**Where:** app/lib/src/data/dialect_library_controller.dart:172-215 (load), :143-145 (active); app/lib/src/screens/settings/dialect_section.dart:150-172 (Duplicate from); app/lib/src/data/program_dialect.dart:29-41

v0.10.0-beta had one active dialect and one list of custom dialects, used for every dance whatever its Type. #2248 gave ECD and square their own libraries under new settings keys (custom_dialects_ecd, active_dialect_ref_ecd, ..._square). On the first launch after the update those keys are absent, so each new library loads empty with no active name, and DialectLibraryController.active falls back to Larks/Robins. Nothing seeds them from contra's active_dialect_ref or custom_dialects. There is also no way to bring a dialect across: Settings > Dialect > Duplicate from lists only `controller.all`, the presets and custom dialects of the type being shown. A program that pins a custom dialect (Program.dialectName) is looked up in the library of each dance's own type, so the pin stops applying to that program's English and square dances (read from program_dialect.dart:43-51 and docs/design/dialect.md; not run). And an English dialect offers only English figures for renaming or rewording (#2282, _dialectNameableMoveIds), so wording the caller had for contra moves that an unconverted English dance still holds cannot be re-entered for English at all.

**User impact:** A v0.10 user who calls with Leads/Follows, or a dialect of their own, and holds dances typed English or Square (v0.10 offered all three Types) opens the new version and finds those dances in Larks/Robins in the collection, on the dance page, in Perform and in print. Their contra dances are unchanged, so the difference shows up dance by dance, most likely at a gig. A custom dialect has to be rebuilt by hand for each type.

**Outcome:** Fixed in PR #2570 (merged as ad65993), per the maintainer's rulings 1b, 15 and 16b.

## A1-02: Changing a saved dance's Type in the editor swaps its formation for the new type's first entry, so an improper contra dance becomes a proper duple minor and an English set becomes contra "duple improper"

**Severity:** minor · **State:** duplicate · **PRs:** #2369, #2249, #2273

**Where:** app/lib/src/screens/dance_editor/dance_editor_controller.dart:1961-1992 (setForm, _fitFormationToForm)

Boundary with A2: the function came in with #2369, which is in A2's list; #2249 and #2273 are the A1 changes it disagrees with. When the Type changes and the new type does not offer the current shape, _fitFormationToForm sets the shape to offeredFormationShapes(to).first and leaves the improper flag alone. Contra "duple improper" therefore becomes English "duple minor" with improper = false, although the app already has the right mapping: ecdFormationFromContra (packages/compendium_core/lib/src/imports/ecd_formation.dart:16-29) turns duple improper into duple minor with improper = true, and both Convert English dances (#2273) and the Caller's Companion English import use it. In the other direction every English-only shape (duple minor proper, three- to six-couple longways, circle, square, two-couple set) becomes contra "duple improper". No notice is shown; Undo restores the old shape.

**User impact:** A caller who retypes an English dance that was stored as contra (210 of the 222 dances in the library PR #2273 measured were typed Contra) by opening it and choosing English gets "Duple minor", proper, for a dance that is improper, and Convert English dances then sees an English shape and leaves the formation as it is. The same dance retyped through the ECD tag or the import keeps improper. The wrong formation then shows on the dance page and cards and, by ADR-006 section 6.4, decides which numbered places the English editor offers. It is visible in the Formation field, so a careful user can catch it.

**Outcome:** Merged into A2-03 before the panel; judged with it.

## A1-03: The larks-and-robins rule for Rachel ("Rae") Fifer's dances misses a name stored family-name-first or as one joint credit

**Severity:** minor · **State:** accepted · **PRs:** #2247

**Where:** packages/compendium_core/lib/src/dialect/author_role_terms.dart:54-61 (_isLarksRobinsChoreographer)

A choreographer matches only when the first word of the stored author name is "rachel" or "rae" and the last word is "fifer". A name written "Fifer, Rachel", or one author row that holds two people ("Bob Smith & Rae Fifer", "Rae Fifer and Bob Smith"), or a name with a trailing year, does not match, so the dance is shown in the reader's own role terms. The title fallback covers only the two named dances and only when no author is recorded.

**User impact:** The changelog promises her dances are "always shown, performed, printed and shared with the role terms larks and robins". A dance imported from a source that lists authors family name first, or as one joint string, is not. How often depends on the import sources; the app has no author-name normaliser that would reorder such a name.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## A1-04: Linking an import over an existing dance ("Same dance - replace") erases its meter and key when the record has none, while its Barnes reference, other titles and interpreters are kept

**Severity:** minor · **State:** accepted · **PRs:** #2249, #2375

**Where:** packages/compendium_core/lib/src/imports/import_pipeline.dart:1580-1584 (_rebuildWithIdentity)

_rebuildWithIdentity writes `meter: src.meter, musicalKey: src.musicalKey` with no fallback to the linked-over dance, two lines above `barnesReference: src.barnesReference.isNotEmpty ? src.barnesReference : keepFrom?.barnesReference ?? ''`. Its own comment gives the reason for the fallback ("A source that names no other title, or no Barnes reference (every adapter but the native archive), must not erase the ones the linked-over dance holds"), and the same holds for meter and key: only the native archive and the Caller's Companion mapping carry them. docs/design/imports.md:324-337 lists what a link keeps (rating, interpreters, interpretation date, other titles, Barnes reference, square fields), as the implementer's call the maintainer kept on 23 November 2026; meter and key are not on the list and nothing records a decision to leave them off. The re-import path does protect them (dance_choreography_reimport.dart:66-71: "A meter or key the existing dance already has is the person's and stays").

**User impact:** A caller who typed a meter and key on an English dance and later links a Caller's Box, ContraDB or share-file record over it loses both without a message; the meter is also what a later Re-check or Convert counts a typed bar range by. Narrow: it needs a link, not a re-import.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## A1-05: "men" and "man" are accepted in a dialect's move names, move wordings and its own name in every language, English included

**Severity:** nit · **State:** accepted · **PRs:** #2248

**Where:** packages/compendium_core/lib/src/dialect/gendered_terms.dart:33-53; packages/compendium_core/lib/src/dialect/dialect.dart:350-351, 379, 530-542

genderedRoleWordIn(text, inProse: true) skips "man" and "men" because they are everyday words in German, Danish and Dutch. The skip is not tied to the app's language, so an English dialect can rename a move "men's chain", word a move "men allemande left", or be named "Men lead", and each is saved and shown, while "gents", "ladies" and "women" in the same places are refused. The PR lists this as the implementer's call from review round 1; the maintainer's recorded answer covers refusing only English words, not letting two of them through in English prose (ADR-006 section 9.1 point 7: "Don't. show. gendered. role. terms.").

**User impact:** Small: a user has to type it into their own dialect. It is a gap in a rule the maintainer stated without exceptions, made by a call that was not put back to them.

**Outcome:** Fixed in PR #2570 (merged as ad65993), per the maintainer's rulings 1b, 15 and 16b.

## A1-06: ADR-006 and two code comments still state things later changes made untrue: the movement count, "no ECD taxonomy exists yet", and "printed cards and shared text don't show it yet"

**Severity:** nit · **State:** accepted · **PRs:** #2222, #2237, #2242, #2250, #2375

**Where:** docs/adr/006-english-country-dance-canonical-grammar.md:180, :428-430; docs/design/figure-taxonomy.md:58; packages/compendium_core/lib/src/model/dance.dart:277-278

(1) ADR-006 section 1 says "The registry (section 7) has **49 movements**"; the registry has 52 movements and 2 aliases, section 7 has 53 rows (the 52 plus the swat_the_flea alias row), and docs/design/figure-taxonomy.md:58 says 52. (2) ADR-006 section 5.1 says "ECD dances imported or entered today hold contra moves, because no ECD taxonomy exists yet", in an ADR whose status line and section 9.2 describe the shipped taxonomy. (3) The doc comment on Dance.barnesReference says "Printed cards and shared text don't show it yet", but packages/compendium_core/lib/src/export/dance_text.dart:64-78 documents and prints a "Barnes: <Barnes reference>" line and the changelog fragment dance-other-titles-barnes.json says it shows on the Perform card.

**User impact:** Readers of the ADR (it invites outside reviewers) get a wrong count and a stale description of the present; no behaviour is affected.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## A1-07: No app test builds its repositories with the per-form taxonomy registry the app runs with; the shared helper uses contra's alone

**Severity:** nit · **State:** accepted · **PRs:** #2244

**Where:** app/test/support/test_repositories.dart:44-48, :94-99

#2244 made production pass `shippedTaxonomies.anyForm` and `taxonomyForForm: shippedTaxonomies.forForm` to CompendiumRepositories (app/lib/src/data/app_database.dart:163-167, app/lib/src/sync/sync_isolate.dart:477-481). The app test helper openTestRepositories() still builds `CompendiumRepositories(db, contraTaxonomy)` with no taxonomyForForm. In an app test that saves an English or square dance, the repository therefore resolves, canonicalises and re-parses `ecd_`/`sq_` figures as unknown moves, which is not what a user's database does.

**User impact:** No user impact. A regression in how the app's screens save, search or re-check an English dance through the repository could pass the app suite.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## A1-08: PR #2396 reasoned that no released build could hold an English figure of your own with a contra-only group of dancers; v0.10.0-beta could, and such a figure now shows "Needs repair"

**Severity:** minor · **State:** accepted · **PRs:** #2396

**Where:** packages/compendium_core/lib/src/taxonomy/user_figure_definition.dart:98-104 (userFigureDancerChoices), :159-183

The PR body says "This is live on main, not in a release ... (I did not re-verify that), so no tester build shows it". The tag already let a user make a figure of their own for English: `git grep DanceForm v0.10.0-beta -- app/lib/src/screens/glossary/compound_editor_screen.dart` shows the Type dropdown at lines 1184-1190, and `UserFigureDefinition.form` exists at the tag. There a group-of-dancers parameter took the shared list, which includes `thirdCorners` and `opposites` (param_types.dart:92-93 at the tag). Since #2396 an English figure's group must be one of ecdSelectors, which has neither, so a v0.10 English figure whose default is one of those two stops decoding after the update.

**User impact:** Only a v0.10 user who made an English figure of their own with third corners or opposites as a default: the figure is marked Needs repair until they pick another group. Disclosed, and no data is lost; recorded because the decision was taken on the premise that no release was affected.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## A1-09: A dialect saved with gendered role terms is changed to Larks/Robins with no notice in the app, and the original is overwritten the next time the dialect list is saved

**Severity:** minor · **State:** accepted · **PRs:** #2248

**Where:** packages/compendium_core/lib/src/dialect/dialect.dart:321-366 (fromJson); app/lib/src/data/dialect_library_controller.dart:172-215 (load), :412-415 (_persistDialects)

Refusing gendered role terms and repairing stored ones is the maintainer's rule (ADR-006 section 9.1 point 7) and is not in question. What the user sees is: on the first launch the dialect keeps its name and reads Larks/Robins; any move or dancer substitution or wording that held one of the words is gone (a chain renamed "ladies chain" reads "chain" again); the dialect editor shows lark and robin as if they had been typed. Nothing in the app says a change was made or what was dropped; only the changelog does. The stored JSON is left alone at load, then replaced for every dialect in that list by the repaired copies at the next write of the list (adding, editing, renaming or deleting any dialect), after which the original wording exists nowhere on the device. custom_dialects syncs as a whole collection, so that write also goes to the caller's other devices (that last step is read from code, not run).

**User impact:** A caller whose own dialect used such words finds every dance reworded under the same dialect name, with no explanation in the app and no list of what was removed, so they cannot tell an intended change from a fault, nor see which other wordings to re-enter in accepted words.

**Outcome:** Fixed in PR #2570 (merged as ad65993), per the maintainer's rulings 1b, 15 and 16b.

## A2-01: Typing a Meter such as 3/2 or 4/4 on an English dance with unnamed phrases changes the length of a bar but not the phrases, so a correctly entered dance gets wrong phrase labels and a beat-count warning

**Severity:** should-fix · **State:** accepted · **PRs:** #2300, #2298, #2427, #2269, #2284

**Where:** app/lib/src/screens/dance_editor/dance_editor_controller.dart:2917 (onMeterChanged; doc at :2915 "An unnamed structure is not rewritten"); packages/compendium_core/lib/src/model/bar_count.dart:18-27 (danceBeatsPerBar: the Meter wins over the structure)

An English dance has two sources for "beats in a bar": the Meter text and the beats-per-bar number inside the phrase structure. Where the phrases agree, every surface counts bars by the Meter (danceBeatsPerBar), but phrase lengths, phrase labels, the total-beats check and the sequence limit still come from the structure. Editing the Meter rewrites the structure only when the phrases are named. With the default, unnamed structure (stored as "", read as 4*8*2) a Meter of 3/2 makes a bar 3 beats while each phrase stays 16 beats, which is 5 1/3 bars. The same split appears if the Meter of an imported 4*8*3 dance is later changed.

**User impact:** A caller who enters an English dance by hand in 3/2, 3/4, 9/8 or 4/4 and leaves the phrases unnamed sees figures filed under the wrong phrase (on the dance page, in By phrase search, on printed cards) and a warning that the figures do not fit, although the dance is entered correctly. In 4/4 the warning reads in bars ("32 bars ... expects 16 bars", by arithmetic, not run). Likely for any hand-entered English dance not in 2/2 or 6/8; imports are not affected. Naming the phrases makes it go away, but nothing says so.

**Outcome:** Fixed in PR #2563 (merged as 8f874518).

## A2-02: Typing or correcting an English dance's Meter after its figures are entered re-reads every figure's bars: 4 bars becomes "8 beats" in 3/2 and silently 2 bars in 4/4

**Severity:** minor · **State:** accepted · **PRs:** #2269, #2298, #2300, #2427

**Where:** app/lib/src/screens/dance_editor/dance_editor_controller.dart:2917 (onMeterChanged rewrites named phrases, never figure counts); app/lib/src/widgets/bar_timing.dart (BarsField shows stored beats in the current bar length)

Counts are stored in beats and shown in bars of the current Meter. A Meter edit changes the bar length for the whole dance at once. Named phrases keep their bars (their beats are rewritten), but figures keep their beats, so what the caller typed as bars changes meaning. Nothing converts the figures, asks, or says that their counts changed.

**User impact:** A caller who enters the figures first, or who fixes a mistyped Meter, finds every bar count changed and must retype each one. In 4/4 the change is a plausible-looking halving with only the phrase-total warning to give it away. Affects hand entry of English dances not in a two-beat meter; Undo restores the Meter and phrases in one step (checked).

**Outcome:** Routed to S21, whose PRs merged: #2590, #2611.

## A2-03: Changing a saved dance's Type in the editor replaces its formation with the new type's first entry and ignores proper or improper, where the app's own contra-to-English conversion keeps both

**Severity:** minor · **State:** accepted · **PRs:** #2369

**Where:** app/lib/src/screens/dance_editor/dance_editor_controller.dart:1987-1992 (_fitFormationToForm)

The boundary note is accurate. When the new form does not offer the current shape, setForm sets the shape to offeredFormationShapes(to).first and leaves the improper flag and the formation detail untouched. That suits the new dance the maintainer described, but it also runs on saved dances, and it disagrees with ecdFormationFromContra (packages/compendium_core/lib/src/imports/ecd_formation.dart), which Convert English dances and the Caller's Companion import use for the same step.

**User impact:** A caller who retypes a saved contra dance as English (the likely case: dances imported before this release as contra) gets a proper duple minor for an improper dance, or a duple minor for a triplet or Becket, unless they notice and fix the formation before saving. Convert English dances gives a different, more faithful result for the same dance.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## A2-04: A screen reader hears an English dance's figures in beats in the editor and in Perform, where the screen shows bars

**Severity:** minor · **State:** accepted · **PRs:** #2269, #2300, #2415

**Where:** app/lib/src/widgets/figure_list_editor.dart:2337-2348 (danceEditorFigureSummarySemantic gets draft.beats); app/lib/src/screens/perform_card.dart:1382-1390 (performFigureSemantic gets beats)

Both rows compute the visible count with timingLabel (bars for an English dance) and then pass the raw beat count to the ICU message that is the row's whole semantics label, which words it as "{beats} beats". The dance page's figure table (figure_table.dart:215-222) uses the bars label for its semantics, so the three surfaces disagree.

**User impact:** A caller using VoiceOver or TalkBack edits and calls an English dance in a unit the rest of the app, and English calling, does not use, and in triple time has to divide by three. Every English dance, every figure.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## A2-05: A printed or shared English card shows an unnamed structure as its formula (Phrase: 4*8*3), and named phrases in different meters without their beats to the bar

**Severity:** nit · **State:** accepted · **PRs:** #2308, #2298, #2320

**Where:** packages/compendium_core/lib/src/export/dance_card_fields.dart:59-70 (phraseStructureText)

#2308 made named phrases print "the way callers write them" because the stored text was unreadable. Any structure that is not named still prints as stored, and that is what the import gives most English dances outside 2/2: ecdPhraseStructureFor writes 4*8*N. Separately, the named form prints bars only, so A:2*4*3 + B:1*8*2 (an A in 3/4, a B in 6/8) prints the same "AAB (A 4 bars, B 8 bars)" as a tune in one meter.

**User impact:** Cards for imported triple-time English dances carry a line such as "Phrase: 4*8*3" that an English caller will not read as "four 8-bar phrases"; a mixed-meter card relies on the free-text Meter line to say which phrase is in which meter. Cosmetic.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## A2-06: The new drop-down fields and credit lines join names with a comma, so two people stored as "Family, Given" read as four names

**Severity:** nit · **State:** accepted · **PRs:** #2380, #2379, #2404

**Where:** app/lib/src/screens/dance_editor/name_picker.dart:71-73; app/lib/src/search/facet_labels.dart:68,86; packages/compendium_core/lib/src/export/dance_card_fields.dart:98

The closed Authors, Interpreted by and Tags fields read the chosen names joined by ", ". The chips they replaced kept each name apart. The interpreters line on the detail view, Perform card and printed cards is new and joins the same way (the authors line already did before this release).

**User impact:** Ambiguous credit text for callers who store names family-name-first, in the editor field and on shared cards. The open list still shows one person per row.

**Outcome:** Routed to S27, S31, whose PRs merged: #2601, #2610, #2613, #2614, #2617.

## A2-07: ADR-006 still says bars convert through the phrase structure; the code makes the Meter the rule, and an unreleased changelog line calls the Starts improper chip a checkbox

**Severity:** nit · **State:** accepted · **PRs:** #2300, #2253, #2284

**Where:** docs/adr/006-english-country-dance-canonical-grammar.md:555-568 and :1492-1494; changelog.d/ecd-w5-dance-editor.json:6

ADR-006 section 5.5 says the app "converts between bars and beats through the dance's phrase structure", and F3 says "Phrase structure still records beats per bar". Since #2284 and #2300 the Meter text decides the bar length whenever the phrases agree. The ruling is cited in code comments only ("Hudson, 19 November 2026: the meter is the rule", for example bar_count.dart:9-12 and ecd_bars.dart:1-6); the ADR, which the repo treats as the record of the maintainer's answers, does not carry it. Separately, the unreleased fragment ecd-w5-dance-editor says "a Starts improper checkbox under the formation"; the control is a filter chip (dance_editor_form.dart:1330-1336) and the user guide calls it a chip (authoring.md:826).

**User impact:** A reader checking the code against the ADR is told the phrase structure is the source of a bar's length. The changelog line reaches release notes with the wrong control name.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## B-01: Turning a square's Free form switch back to what its kind gives is not saved for an existing dance, so the switch is stuck

**Severity:** minor · **State:** accepted · **PRs:** #2482

**Where:** app/lib/src/screens/dance_editor/dance_editor_controller.dart:1887

The editor stores `_freeForm = null` when the switch equals the kind's default (setFreeForm, line 2086). On Save of an existing dance it calls `original.copyWith(..., freeForm: _freeForm, ...)` (line 1887). `Dance.copyWith` reads a null `freeForm` as 'keep mine' (`clearFreeForm ? null : (freeForm ?? this.freeForm)`, packages/compendium_core/lib/src/model/dance.dart:553), and the editor never passes `clearFreeForm` (grep: the flag is used only in core tests). So a stored choice can never return to 'follow the kind'.

**User impact:** A caller who turned Free form on for a main part or break (or off for patter), saved, and later changes their mind: the switch moves, Save reports nothing, and on reopening the dance is as before. The phrase labels, phrase checks and phrase field stay off (or on) on the editor, dance page, Perform, prints and text export. The only way out is the obscure one of changing Kind of square, toggling, and changing it back. Certain for anyone who uses the toggle twice on one dance.

**Outcome:** Fixed in PR #2563 (merged as 8f874518).

## B-02: A square imported from Caller's Companion still gets formation Other with detail "Square", not the Square shape ADR-007 says the importer moves to

**Severity:** nit · **State:** accepted · **PRs:** #2393, #2549, #2204

**Where:** packages/compendium_core/lib/src/imports/callers_companion_mapping.dart:1384

`_mapFormationColumns` maps the `.USR` Formation family 'Square' to `Formation(FormationShape.other, detail: 'Square')`. ADR-007 §5.4 says: "At dance level the formation is normally `FormationShape.square` ..., and the Caller's Companion importer stops using `other` + "Square"." #2393 gave squares the Square/Circle/Other list and makes a new square start on Square; #2549 then made a Square-typed dance in an English library come across with `FormationShape.square`. A real square from the same importer is the one case left on `other`. The doc comment #2393 wrote on `offeredFormationShapes` (formation.dart) says "a square imported before the square shapes existed keeps `other` with detail \"Square\"", which reads as if imports made now did not.

**User impact:** Caller's Companion is the only source that marks squares. Every square a caller imports shows Formation 'Other' (detail Square) beside hand-entered squares on 'Square', so a Formation = Square filter or Keep-formation swap misses all of them, and an English library's squares get the shape that real squares do not. Likely for any caller importing squares.

**Outcome:** Fixed in PR #2595 (merged as 1fe7ee5c). ADR-007 §5.4 records it as implemented.

## B-03: Searching "balance in the ring" cannot find a square's balance in the ring

**Severity:** minor · **State:** accepted · **PRs:** #2385

**Where:** packages/compendium_core/lib/src/taxonomy/square_taxonomy.dart:416

`sq_balance.where` has the value `inTheRing`, which the renderer writes into the indexed figure text as "in the ring". A search query is rewritten by `canonicalizeMoveSearchText`, which turns the word "ring" into "circle" (the keyword `ring` on `sq_circle`, line 300, and on ECD's `ecd_circle`). The stored text is not rewritten, so the query no longer matches it. The guard test 'no square keyword is a phrase another form's text uses' checks square keywords against contra's and ECD's words only, never against the square taxonomy's own.

**User impact:** A caller who types the words the app itself shows for the figure gets no results. Limited to this one value, but it is exactly the phrase a caller would search.

**Outcome:** Fixed in PR #2566 (merged as f364befa).

## B-04: Registering the square keywords changed what a search over every form finds: typed lines spelled "right and left thru", "turn by the hand", "docey doe" or "u turn back" are no longer found

**Severity:** should-fix · **State:** accepted · **PRs:** #2385

**Where:** packages/compendium_core/lib/src/taxonomy/square_taxonomy.dart:281

The square taxonomy adds search keywords that the every-form search (`shippedTaxonomies.anyForm`, which the app passes to `DanceRepository`) now rewrites in every query: 'turn by the hand' -> 'hand turn', 'right and left thru' -> 'right left through', 'docey doe' -> 'dosido', 'u turn back' -> 'U-turn back', 'pass thru' -> 'pass through', 'about face' -> 'turn alone'. Text the user typed (custom figure lines, unrecognized imported lines) is indexed as written, so a query in the user's own spelling stops matching it. #2385's body says "a search over every form reads as before (guard tests)"; the guard tests compare keywords with other forms' move names, templates and parameter words, which cannot cover free text.

**User impact:** A caller on v0.10.0-beta who finds their hand-typed or unrecognized imported lines by these spellings gets nothing after the update, in contra and English dances as well as squares. In exchange the same query now finds structured figures. Affects only these spellings; how common they are in real libraries was not measured.

**Outcome:** Fixed in PR #2566 (merged as f364befa).

## B-05: The Square dialect editor previews contra figures, so a wording set for a square call never shows in the preview

**Severity:** minor · **State:** accepted · **PRs:** #2204, #2385

**Where:** app/lib/src/screens/dialect_editor_screen.dart:2072

`_DialectPreview` picks its samples with `form == DanceForm.ecd ? _ecdSamples : _contraSamples` (and the free-text sample likewise), so the Square dialect falls through to contra's: `allemande`, `swing` with partners, `do_si_do` with `neighbors`. None is a square call, and `neighbors` is not a square selector. ADR-007 §8.3 says "squares need their own (phase 1)" and §9 phase 1 lists "square sample figures in the dialect editor"; no PR in this scope added them and no departure in §12 records it.

**User impact:** A caller renaming a square call in Settings > Dialect > Square sees a preview of contra figures that does not change, and a 'neighbors' line no square has. Every user who opens the Square dialect editor.

**Outcome:** Routed to S25, whose PRs merged: #2595.

## B-06: With the English answer, a `.USR` dance whose own formation text merely mentions "square" is refiled as a square set

**Severity:** nit · **State:** accepted · **PRs:** #2549

**Where:** packages/compendium_core/lib/src/imports/callers_companion_mapping.dart:1443

`_mapEcdFormation` treats a `.USR` record with no Formation family and no ContraForm as a square when `\bsquares?\b` matches its FormationOther text, and then replaces whatever shape `_mapEcdShape` found (unless it is `circle`). The PR's 'Deferred' list admits this for the text export only ("Square Through", "Square (sicilian)"); the same regex runs on `.USR` free text.

**User impact:** An English dance whose caller wrote a description such as 'Sicilian circle; square through to start' or 'longways, not a square' imports with the wrong formation shape. The text is kept as the detail, so nothing is lost; needs an unusual description. Applies to dances typed English too, whatever the answer.

**Outcome:** Routed to S25, whose PRs merged: #2595.

## B-07: Add figures from text keeps a leading A1…C2 label inside a square's line, as it does for English, though squares print the same labels contra does

**Severity:** nit · **State:** accepted · **PRs:** #2508

**Where:** app/lib/src/screens/dance_editor/dance_editor_form.dart:324

`dropPhraseLabels: controller.form == DanceForm.contra` (also line 395). A square is not contra, so it takes the English branch, whose reason is English-only (the ECD parser reads `A1 1-8 lead up`). Since #2508 every square line stays a custom line, so the label is stored in the line's text. ADR-007 §5.3 says square sources "print A1 to C2, which unnamed phrase structures give". docs/user/authoring.md documents the behaviour ("English and square dances keep it") but gives the reason for English only.

**User impact:** Pasting a square from Parkes or a syllabus gives rows that read 'A1 Heads forward and back (8)' under the app's own A1 heading, on screen, in Perform and in print; the caller edits each line by hand. Anyone pasting a labelled square.

**Outcome:** Routed to S25, whose PRs merged: #2595.

## B-08: A square right and left through with a full courtesy turn reads exactly like a plain one

**Severity:** minor · **State:** accepted · **PRs:** #2385

**Where:** packages/compendium_core/lib/src/taxonomy/square_taxonomy.dart:469

`sq_right_left_through` has a `fullTurn` flag that changes the default count from 8 to 12, but its template is `'{who} {move} {whom}'` and no display renderer mentions the flag, so the display and canonical text are the same either way. The same holds for `shoulder: left` on `sq_do_si_do` and `sq_shoulder_round`; those follow contra's templates, where a dialect can add the shoulder, so only the flag is new behaviour.

**User impact:** On the dance page, in Perform and in print the only sign of a full courtesy turn is the 12, which the caller has to know how to read. A left-shoulder do-si-do entered as such (not as the seesaw alias) reads as a plain one.

**Outcome:** Fixed in PR #2566 (merged as f364befa).

## B-09: Two changelog fragments for the same release contradict each other on what typing in a square dance does

**Severity:** minor · **State:** duplicate · **PRs:** #2385, #2508

**Where:** changelog.d/adr-007-square-core-calls.json

#2385's fragment says "Typing square figures as text still reads them as contra figures for now." and "A square dance that holds contra figures, such as one imported or typed as text, which still read as contra figures…". #2508 changed that and its own fragment (square-text-own-form.json) says such lines "are no longer turned into contra figures", as a 'changed' entry. Squares with their own calls were never released, so both land in one release's notes.

**User impact:** The release notes tell users that typed square text becomes contra figures, then that it does not. Readers of the changelog only.

**Outcome:** Merged into DOCS-02 before the panel; judged with it.

## B-10: The user guide says importing the dance spreadsheet maps every column back, but a square's four columns have no import target

**Severity:** nit · **State:** accepted · **PRs:** #2455

**Where:** docs/user/sharing.md:381

sharing.md lists the square columns the CSV export gained and goes on "so importing the file maps every column back to its own field", naming only interpreters as not read back. The code reserves the four headers with the comment "A square's own columns (ADR-007 §8.1), which the import has no target for yet" (app/lib/src/data/csv_import_mapping.dart:134), and csv_adapter.dart does not mention the fields. Free form is not exported at all.

**User impact:** A caller who edits squares in a spreadsheet and imports the file back loses kind, repeat order, new partner and singing call on new rows without being told (existing dances keep theirs through the import link rule).

**Outcome:** Routed to S25, whose PRs merged: #2595.

## B-11: Every phrase row's three fields carry the same labels, so a screen reader cannot tell the rows apart

**Severity:** minor · **State:** accepted · **PRs:** #2408

**Where:** app/lib/src/screens/dance_editor/phrase_groups_editor.dart:346

Each row's fields are labelled 'Phrases', 'Bars per phrase', 'Beats per bar' with no row number; only the remove button's tooltip has it. The heading above the rows repeats the label of the formula field below ('Phrase structure'). The PR body states both as a known gap and leaves all three accessibility boxes unticked; nothing in the repository tracks it.

**User impact:** With two or more rows (any tune such as `3*8*2 + 1*4*2`), a TalkBack or VoiceOver user hears the same three labels per row and cannot tell which row a field belongs to. This is now the first phrase control in every contra and square dance and in Settings > Defaults.

**Outcome:** Routed to S25, whose PRs merged: #2595.

## B-12: The figure list overflows at 320 dp width with 2x text, for a contra dance as much as a square

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta`

**Where:** app/lib/src/widgets/figure_list_editor.dart:5405

Opening the dance editor at 320 dp and text scale 2.0 on a dance with one sequence and a beat mismatch throws three RenderFlex overflows in the figure list: the 'Under by N beats' row (line 5405, by 149 px), the row at line 2377 (37 px) and the add row at line 1391 (23 px). The square's own fields, the Free form switch and the phrase rows did not overflow. The 'beats-warning' Row is in the tag's file too; I did not date the other two.

**User impact:** On a small phone with large text the beat warning and two rows are clipped (with the yellow-black stripe in debug builds). Not specific to squares.

**Outcome:** Routed to S25, whose PRs merged: #2595.

## B-13: A 96-beat square imported from Caller's Companion with A1…C2 sections keeps the 64-beat structure, so it opens with an overflow warning and wrapped labels

**Severity:** minor · **State:** rejected · predates `v0.10.0-beta`

**Where:** packages/compendium_core/lib/src/imports/callers_companion_mapping.dart:731

`phraseStructure: form == DanceForm.ecd ? ecdPhraseStructureFor(…) : ''`: only an English dance's phrase structure is derived from its labelled sections. A square (or contra) with six sections is stored with the standard four phrases. ADR-007 §8.1 says `6*8*2` "gives the 96-beat A1 to C2 that Parkes and Fuerst print", and that the default structure fits 14 of the 19 held squares, so about a quarter of them need another.

**User impact:** Such a square shows 'Over by 32 beats', and its last two phrases are labelled A1 A2 again, until the caller sets six phrases by hand (the new rows make that easy). Behaviour unchanged since the tag; it matters more now that squares are a headline feature.

**Outcome:** Rejected by the panel as not a defect in this release: the behaviour reproduces (a probe test, not kept, imported the 96-beat square with the standard structure and a 96-for-64 overflow), but it is unchanged since v0.10.0-beta, ADR-007 section 9 assigns Caller's Companion squares to its phase 3, the overflow warning is accurate, and the caller can set 6*8*2 by hand.

## BASE-01: The first preflight in a fresh clone reports a false format failure

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta`

**Where:** tools/preflight.py:542 (the format step) on main @523d849e

The format gate runs before any step has resolved Dart packages. With no .dart_tool/package_config.json, dart format cannot read each package's settings, reports 417 of 1,728 files as changed and exits 1. The next steps resolve packages as a side effect, so everything after passes, and a second run is green. Preflight prints only the last 12 lines of a failing step, which here are resolver warnings, so the cause is hidden.

**User impact:** No effect on users or on what ships. Every new agent or contributor session that runs the gates before resolving packages sees a red gate that is not real, which costs a re-run and teaches people to discount a red preflight.

**Outcome:** Fixed in PR #2598 (merged as 818a0aec).

## C-01: Re-importing a dance as English keeps its old phrase structure, so a triple-time or unevenly phrased dance gets its A and B labels in the wrong places

**Severity:** should-fix · **State:** accepted · **PRs:** #2284, #2291

**Where:** packages/compendium_core/lib/src/imports/dance_choreography_reimport.dart:46-78

#2284 made a re-import carry the dance form with the figures and fill an empty meter and key, 'so a dance imported as contra and re-imported as English becomes a consistent English dance'. The same import also computes the dance's phrase structure from its meter and section labels (`ecdPhraseStructureFor`, e.g. `4*8*3` for 3/2), but `withReimportedChoreography` does not take it. The re-imported dance has English figures counted in 3-beat bars and meter 3/2 under the standard structure of four 16-beat phrases.

**User impact:** This is the path the guide gives a caller whose English library was imported as contra in v0.10.0-beta (Caller's Companion types English dances 'Contra'): re-import the .USR and answer Yes. Every dance in 3/2, 3/4 or 9/8, and every dance whose sections are not four 8-bar phrases, comes out with phrase labels that cut figures mid-phrase in the dance view, on cards and in Perform, until the caller sets the phrase structure by hand on each one. Dances in 2/2 or 6/8 with A1 A2 B1 B2 of 8 bars are unaffected.

**Outcome:** Fixed in PR #2563 (merged as 8f874518).

## C-02: A Caller's Companion dance Name with a long run of spaces freezes the import for seconds to minutes

**Severity:** minor · **State:** accepted · **PRs:** #2545

**Where:** packages/compendium_core/lib/src/imports/callers_companion_title_tail.dart:14-17

The tail pattern `(?:[ \u00A0]{2,}|\t)\s*(?=…\d{4}(?!\d))` puts two whitespace quantifiers side by side. A run of spaces that no year follows is tried at every split, from every start, so the cost grows with the cube of the run's length. The split runs for every dance at discovery (both Caller's Companion adapters' labels) and again at mapping. Neither the pasted-text adapter nor the .USR reader caps a Name's length. #2291 fixed this same class in the Music key patterns ('40k spaces took about 13 s').

**User impact:** Only a malformed or hostile file reaches it: a real library pads a Name with ten or twenty spaces, which costs nothing. A Name holding several hundred spaces (a damaged export, or a crafted .USR or paste) makes the import review hang with no progress and no way to cancel. Unlikely in ordinary use.

**Outcome:** Fixed in PR #2561 (merged as 9be9aef0).

## C-03: Add figures from text reads a line that starts with a corner code (C1, C2) as a figure for the first corners, where the Move box keeps the line as text

**Severity:** minor · **State:** accepted · **PRs:** #2470

**Where:** packages/compendium_core/lib/src/imports/figure_text_lines.dart:7-10 and 109-113

On a contra dance the sheet drops a leading A1..C2 as a phrase label. The Caller's Box writes a corner dancer as C1 or C2 at the start of a line ('C1 corner promenade counterclockwise (3/8 or 5/8)' is #2431's own example). The parser deliberately keeps 'C2 corner allemande left 1' as an unrecognized figure, because no dancer set holds a numbered corner. With the code taken as a label the rest reads as a structured figure for `firstCorners`, so a second-corner line becomes a first-corner figure and the preview marks it recognized. The PR's first acceptance criterion is that each line is read the way the Move box reads it.

**User impact:** A caller pasting a Caller's Box dance that uses corner codes into a contra dance gets figures naming the wrong corners, with nothing flagged. Lines that start with C1 or C2 are uncommon in contra, as is a C part, so few pastes meet it.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## C-04: In an English dance, a line that opens with a number of dancers ('3 couples circle left', '2 men turn single') is read as that many beats, and the number of dancers is lost

**Severity:** minor · **State:** accepted · **PRs:** #2270

**Where:** packages/compendium_core/lib/src/imports/free_text_entry.dart:1012-1024 and 1041

The English typed-entry path reads a leading bare number as the figure's count unless the next word is `hand` or `hands` ('4 hands across' stays text). A number followed by a dancer noun is treated as a count too.

**User impact:** English notation for three- and four-couple sets says 'all 3 couples circle' and '2 men lead through'. A caller typing or pasting such a line gets a figure with a 2- or 3-beat count and no record of how many couples, and '1 man' or '2 ladies' becomes all the larks or robins. The odd count shows in the row, so it can be noticed, but the line is marked recognized.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## C-05: No test fails when typed figures stop counting as new entry, although the maintainer ruled that typed lines and the Add figures from text sheet must state who and where before the dance saves

**Severity:** minor · **State:** accepted · **PRs:** #2505, #2470, #2543

**Where:** app/lib/src/screens/dance_editor/dance_editor_controller.dart:2548-2555

#2505 records the ruling 'All typed entry counts as new entry, including the Add figures from text sheet'. The code does this in one place, _markEnteredNew, called from insertFreeTextFigures, replaceWithFreeTextFigures and draftsForFreeTextFigures. The tests for the rule cover a pass picked from the move picker and drafts built by hand; none types a pass or adds one through the sheet. #2505's body says each new guard was shown to fail.

**User impact:** No user effect today: the code follows the ruling. A later change to the typed-entry or sheet path can drop the rule without any test noticing.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## C-06: A bare 'form long wave' followed by a men's in-centre balance that carries any other word imports as the robins' centre wave with a balance of its own

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2517, #2409

**Where:** packages/compendium_core/lib/src/imports/callersbox_adapter.dart:1854-1885

#2517 applies the ruling that 'form long wave' then 'Men balance long wave in center' is the men's centre wave, but only when the balance line is exactly that. When the line has more on it, _inCenterFollower still turns the bare wave into form_a_long_wave with no `who`, and the fold then refuses the balance. form_a_long_wave's defaults are who: role2s and balance: true, so the wave reads as the robins' and as already balanced, and the men's balance line follows it as text.

**User impact:** For those dances the imported card says the robins form and balance the centre wave, then that the larks balance it. Nothing is lost (the men's line is kept as text), but the structured line states a role and a balance the source did not. How many Caller's Box dances write the balance with extra words is not known here. This shape was imported the same way before #2517 for every role-led line; #2517 fixed the exact line only.

**Outcome:** Routed to S24, S31, whose PRs merged: #2597, #2600, #2613, #2614, #2617, and #2632 on the maintainer's answers to questions 66 and 67.

## C-07: 'N2 Men allemande left 3/4' imports with the note 'with nextNeighbors', an internal token shown to the caller as written

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2501

**Where:** packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart:1297-1316; packages/compendium_core/lib/src/dialect/renderer.dart:2636

#2501 reads a numbered role pair as the line with a `[with N2]` bracket, whose note is the canonical token: 'with nextNeighbors', 'with thirdNeighbors'. Notes are displayed through renderFreeText, which substitutes role words only, so the camel-case token reaches the screen. The bracket convention predates the tag (#744); #2501 brings a commoner line shape onto it. #2543, two days later, rejected exactly this for its own notes: 'tokens like nextNeighbors, which the note renderer shows raw'.

**User impact:** On the Perform card and in the dance view the note reads 'with nextNeighbors'. Understandable, but it looks like a bug to a caller.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## C-08: The order a triplet or quadruplet ends in, '(231)' in 'Proper Triplet (231)', is dropped by all four formation importers

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2229

**Where:** packages/compendium_core/lib/src/imports/formation_set_names.dart:21-46

#2229 reads the set shape first and keeps the Proper / Improper / Indecent word as the formation's detail. The rest of the name is not kept. The PR's own examples, 'Proper Triplet (231)' and 'Improper Quadruplet (2341)', carry the couples' ending order in the brackets, which a caller needs and which the stored formation no longer says. It was dropped before the PR too (the name then became a duple proper with no detail).

**User impact:** An imported triplet shows 'Triplet · Proper' and nothing about who ends where; the caller has to work it out from the figures or look at the source again.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## C-09: The design doc's shift section still lists as 'Still custom' the lines the next bullet says are now read, and its count of shifts predates that change

**Severity:** nit · **State:** accepted · **PRs:** #2507, #2509, #2512

**Where:** docs/design/figure-taxonomy.md:2467-2471

The bullet reads: '117 figures read as a shift in those dances. Still custom: "Others shift …" …, a destination ("to next man's position", "to N2"), "one step", and the bare shifts with a target ("Shift left to N2", "Shift left with neighbor"), which were custom before.' The bullet after it records the maintainer's later ruling that a destination is kept as the note, and #2512 implements it and reports 10 more shifts and 44 more slides.

**User impact:** A maintainer or agent reading the section is told both that these lines stay text and that they do not.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## C-10: The new English line parser builds a regular expression per line and per word, in files the hot-path RegExp gate does not check

**Severity:** nit · **State:** accepted · **PRs:** #2270, #2284

**Where:** packages/compendium_core/lib/src/imports/ecd_figure_parser.dart:221 and 239; packages/compendium_core/lib/src/imports/ecd_bars.dart:202; tools/ci/check_hot_path_regexp.py (CHECKED_FILES, CHECKED_GLOBS)

The gate exists so that no `RegExp(` is built per call in the import and figure-parsing code. It checks dedupe.dart, figure_parser.dart and every *_figure_dialect.dart. ecd_figure_parser.dart and ecd_bars.dart are figure-parsing code under other names, so the gate does not see them: _lex builds one pattern per line and one per word, and ecdStatedBeats builds one per bracketed count.

**User impact:** None a caller would see at today's sizes. The gate's protection does not extend to the English parser, so the next such pattern in it will not be caught either.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## C-11: The Caller's Box whole-set single-file promenade is stored with no dancers, so it reads as partners (assumed), not as everyone as ContraDB's is

**Severity:** minor · **State:** accepted · **PRs:** #2409

**Where:** packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart:2250-2302

#2409 says the line imports as 'the shape ContraDB gives its own whole-set single-file promenade'. ContraDB's carries who: everyone; the Caller's Box reading writes no `who` and marks the subject assumed, so the figure's effective `who` is the promenade default, partners. The display hides the subject, so the two look alike, but the figure's own display reads back as a different figure.

**User impact:** In the editor the figure shows partners as its dancers; a walkthrough snippet saved for ContraDB's promenade does not apply to it, and an Advanced search for a promenade by everyone does not find it. Small, and the PR counted 67 such figures.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## D1a-01: Deleting the Default template silently makes Blank program the default, so with one template left New program (and calendar-import drafts) start blank and the remaining template cannot be used

**Severity:** minor · **State:** accepted · **PRs:** #2398

**Where:** app/lib/src/data/program_templates.dart:629 (deleteProgramTemplate leaves the default key), :419-424 (a default naming a missing template reads as Blank); app/lib/src/widgets/program_template_chooser.dart:34

deleteProgramTemplate removes only the template's own key and deliberately leaves program_template_default pointing at it (so Undo restores it as the default). loadProgramTemplates then reads the dangling default as Blank program. chooseProgramTemplate asks nothing when fewer than two templates exist and answers useDefault. A caller with templates A (default) and B who deletes A is left with B, default = Blank, and no chooser: every New program opens blank, the calendar import's drafts are blank, and nothing on screen says the default changed. B only becomes usable again after the caller finds Settings > Defaults > Default template and picks it. The same trap exists by design for one template plus an explicit Blank default. PR #2398 rejected 'leaving the default unset' for a single template for exactly this reason ('made a single template unreachable from New program since there is no chooser with one template'), but only on create (saveProgramTemplateDefaultIfUnset), not on delete.

**User impact:** A caller who replaces their default template (duplicate, tweak, delete the old one) finds New program blank from then on and calendar-import drafts empty, with no message. Nothing is lost and one setting fixes it, but the cause is not visible. Plausible for anyone who reorganises templates.

**Outcome:** Routed to S28, whose PRs merged: #2604.

## D1a-02: A program's times are always written in the app language's clock (12-hour AM/PM in English), while the picker that sets them follows the device's 24-hour setting

**Severity:** minor · **State:** accepted · **PRs:** #2403

**Where:** app/lib/src/data/regional_formats.dart:358-360 (formatTimeOfDay); app/lib/src/widgets/app_date_picker.dart:49-60 (showAppTimePicker); app/lib/src/screens/program_editor_screen.dart:5437-5481

formatTimeOfDay formats with DateFormat.jm(l10n.localeName), i.e. by app language only. The app ships en, da, de, fr, ja, nl, so every English-language user reads '7:30 PM' whatever their device says. The picker is Material's TimePickerDialog, whose dial and header follow MediaQuery.alwaysUse24HourFormat (the device setting), as app_date_picker.dart's own comment states. An English-UI caller on a 24-hour device (UK, Ireland, or an English-language phone anywhere in Europe) picks '19:30' on a 24-hour dial and then reads '7:30 PM' in the editor field, the summary, the set list, the PDF and the calendar event notes. The same app already follows the device region, not the app language, for dates (formatEventDate, regional_formats.dart:279-319). There is no setting to change the clock.

**User impact:** English-language callers on 24-hour devices see two clocks for the same field: 24-hour while choosing, AM/PM everywhere it is shown or exported. Cosmetic, no data effect, but it is on the headline surface of a new feature.

**Outcome:** Routed to S28, whose PRs merged: #2604.

## D1a-03: New program has no guard against a second activation while it reads the templates, so a double tap opens two builders (or two template choosers)

**Severity:** minor · **State:** accepted · **PRs:** #2398

**Where:** app/lib/src/screens/programs_list_screen.dart:727-741 (_openNewProgram)

Before #2398, _openNewProgram pushed the builder synchronously. It now awaits chooseProgramTemplate, which reads every template key, the order, the default and the legacy Starting program from settings before anything is pushed. Nothing marks the call as in flight, so a second tap, click or Enter that arrives before that read returns runs the whole method again. With fewer than two templates both calls open a builder (two stacked new-program editors, each with its own draft key); with two or more, two chooser sheets are stacked, and after the first program is saved the second sheet is still waiting underneath. The sibling flows added in the same area were given guards (_dancePickerBusy for Fill, _ruleDialogBusy for the slot-rule dialog, _leaving in the builder).

**User impact:** An accidental double tap or double click on New program leaves a second empty builder (or a second 'Start from a template' sheet) under the first. After saving, the caller lands on a blank new program they did not ask for. No data loss; confusing, and more likely on slow devices.

**Outcome:** Routed to S28, whose PRs merged: #2604.

## D1a-04: Search lists archived programs with nothing to tell them from live ones

**Severity:** minor · **State:** accepted · **PRs:** #2218

**Where:** app/lib/src/widgets/command_palette.dart:140-166; packages/compendium_core/lib/src/storage/repositories/program_repository.dart:1375-1392 (listIdsAndTitles)

Decision 4 on #2218 keeps archived programs reachable from search. The palette builds its program results from ProgramRepository.listIdsAndTitles, which returns only id and title for every non-deleted program, and gives each the subtitle 'Program' or 'Program · <types>'. An archived program therefore looks exactly like a live one. The Programs list and the summary mark the same program with an Archived chip (program_list_tile.dart:135, program_summary_screen.dart:1139).

**User impact:** Callers who archive past gigs and reuse titles see duplicate-looking results in the phone's programs search and the global palette. Opening the wrong one is harmless (its summary shows the Archived chip) but it is a wasted step each time.

**Outcome:** Routed to S28, whose PRs merged: #2604.

## D1a-05: A slot rule whose saved search is gone cannot have its label corrected: Edit opens with Save disabled until another search is chosen, and never when there is none; the code comment says the opposite

**Severity:** nit · **State:** duplicate · **PRs:** #2515

**Where:** app/lib/src/screens/settings/program_templates_screen.dart:1436-1440, 1455-1456 (_canSave), 1476-1478 (comment)

_SlotRuleDialog starts with _searchId null when the rule's saved search is not among the readable ones, and _canSave requires _searchId != null. The comment above the no-searches branch says 'editing still lets the label change, and says there is no search to choose', but with no saved search left Save can never enable, so the typed label cannot be saved; with other searches present, the caller must repoint the rule at a different search just to fix a typo in the label. The storage layer would accept the label-only edit: saveProgramTemplate with SlotRuleSearchCheck.added skips ids the stored template already names.

**User impact:** Rare: needs a saved search deleted from another device (or unreadable) while a rule still names it. The caller can still delete and re-create the rule. The comment misleads the next person to touch the dialog.

**Outcome:** Merged into D2-03 before the panel; judged with it.

## D1a-06: In the template editor, a slot's Move up, Move down, Edit and Delete buttons do not name the slot, a move is not announced, and a failed save is only logged

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2398, #2515

**Where:** app/lib/src/screens/settings/program_templates_screen.dart:1312-1352 (row buttons), 1143-1147 (onReorder), 931-960 (_persist)

Three small gaps in the template's slot list, carried over from the old Starting program editor that #2398 moved here, plus the Edit button #2515 added. (1) Every row's buttons carry the same tooltips ('Edit', 'Move up', 'Move down', 'Delete'), so a screen-reader user hears identical buttons for every slot; the template manager one level up names the template ('Actions for {name}'). (2) Moving a slot is not announced, while the manager announces the new position (announceMoved, :460). (3) _persist catches a failed settings write and only logs it, so an edit that did not save still shows on screen; the manager's writes show 'Couldn't save that change to your templates. Try again.' (_write, :292-323). #2398's description lists 'move buttons announce position' and 'a failure is logged and shown' for the manager; neither holds for the slot list inside a template.

**User impact:** Screen-reader and switch users editing a template's slots get less than the neighbouring screens give them; sighted users are unaffected. A silent save failure needs a database write error, which is rare.

**Outcome:** Routed to S28, S31, whose PRs merged: #2604, #2613, #2614, #2617.

## D1b-01: In Perform's swap sheet, a suggestion reason names the venue from the program's typed venue text, not the linked venue the history was counted for

**Severity:** nit · **State:** accepted · **PRs:** #2490

**Where:** app/lib/src/screens/perform_adjust_sheet.dart:417-425

The swap sheet builds its PickerProgramContext with venueLabel: program.venue (the free-text field). The venue factor is scored for the venue key, which prefers the linked venue record (PickerProgramContext.venueKey: venueId first). Linking a venue in the builder never touches the typed text (program_editor_screen.dart _onVenueLinkChanged: 'Never touches [_venueController]'), so the two can differ or the text can be empty. The builder's own pickers resolve the label from the linked venue (program_editor_screen.dart:4814-4816), so the builder and Perform disagree for the same program.

**User impact:** A caller with Suggestions and 'Use in Perform's Swap this dance' both on (both Experimental, both off by default) whose program links a saved venue sees reasons that name no venue ('a saved venue') or a different venue than the one the history is for. The order is right; the stated reason is wrong.

**Outcome:** Routed to S28, whose PRs merged: #2604.

## D1b-02: After 'Swap this dance' on the dance being called, the old dance's 'dance started' mark and per-slot clock stay on the new dance

**Severity:** minor · **State:** rejected · **PRs:** #2479

**Where:** app/lib/src/screens/perform_program_screen.dart:916-941 (_applyProgram), :1647-1648 (card keyed on slot id)

_applyProgram keeps the reading view on the slot by id and resets the per-slot timer and walkthrough mark only when that slot is gone. A live swap keeps the slot id and changes its dance, so _walkthroughEndedAt (the 'dance started' mark), the per-slot elapsed time and the 'over' cue computed from them all carry over to a dance that has not been walked through. The card's scroll view is keyed ValueKey(('perform-card', slot.id)) with the comment 'so a slot always opens at its top', so a scrolled card would also keep its offset for the new dance (read, not run). The PR body says the timer keeping running is intended; it does not mention the mark. docs/user/perform.md says the mark 'clears when you move to another slot, swap in an alternate or jump to a slot', and the Swap a dance section says nothing about timing.

**User impact:** The case the feature is for: the walkthrough of dance X goes badly, the caller has already marked the dance started, and swaps to Y. Y then shows X's walkthrough readout (for example 'walkthrough 4:10 (+1:10)') and an 'over' cue counted from X's mark, until the caller notices and taps the button twice. Timing is display-only, so nothing is saved wrong.

**Outcome:** Maintainer (decision sheet, question 12a): after Swap this dance in Perform, the clock and the 'dance started' mark both carry over, as now.

## D1b-03: Formation reasons state a count and a formation the caller cannot find in the program: alternates and the other Becket direction are counted, and a Becket (CCW) neighbour is described as Becket (CW)

**Severity:** minor · **State:** accepted · **PRs:** #2426, #2439

**Where:** packages/compendium_core/lib/src/analysis/suggestions.dart:598-601, 815-851; app/lib/src/widgets/picker_suggestions.dart:284-346

_formationCounts counts every other slot's dance by formation family (Becket CW and CCW are one family), alternates included, even the alternates of the very slot being replaced, which can never be danced alongside the candidate. The reason carries the candidate's own shape, and the app renders 'Already {count} {formation} dances tonight' and '{formation}, like {dance}, after it' with formationShapeLabel of that shape. So the sentence can name a formation no planned dance has and a number larger than the planned dances of that family; and the penalty itself (count >= 3 and at least half of the other dances) can be triggered by alternates alone.

**User impact:** With Suggestions on (Experimental), a caller reading Why? is told a number and a formation that do not match the program on screen. Programs with alternates, and with Becket dances of both directions, are ordinary. The order shifts only by the Formation balance weight (A little by default).

**Outcome:** After the release, per the maintainer (question 13): count both Becket directions together, and do not count alternates.

## D1b-04: Perform's swap sheet does not use #2451's rule for naming a reason's column, though dialect.md says the picker's reasons do

**Severity:** nit · **State:** accepted · **PRs:** #2451, #2490

**Where:** app/lib/src/screens/perform_swap_sheet.dart:304-333; docs/design/dialect.md:167-175

#2451 made a suggestion reason name its figure in the dialect the program matrix names that column in, through CollectionPicker.suggestionDialectForColumn, which the program editor passes at its three picker sites. #2490, merged later, shows the same reasons in Perform's swap sheet but its CollectionPicker gets no suggestionDialectForColumn, so every column there is named in the picker's one dialect (the swapped dance's form's). dialect.md states without exception that 'The reasons the dance picker gives for a suggestion ... name a column through the same rule as the program matrix, matrixColumnDialect'. #2451's body also says its three editor call sites are not guarded by any test.

**User impact:** Only a caller who has given contra, English and squares different dialects, uses Suggestions in Perform's swap, and gets a reason about a non-contra figure sees a figure named differently from the matrix. Contra-only users see nothing.

**Outcome:** Routed to S28, whose PRs merged: #2604.

## D1b-05: Three behaviours these PRs describe have no test that fails when they are removed

**Severity:** nit · **State:** accepted · **PRs:** #2426, #2479

**Where:** packages/compendium_core/lib/src/analysis/suggestions.dart:841; app/lib/src/screens/perform_adjust_sheet.dart:404-411; app/lib/src/editor/program_slot_rebase.dart:160-165

Mutations that survived the test files I ran: (a) the 'formation already common' rule's two conditions: `count >= 3 && count * 2 >= _otherDances.length` changed to `count >= 2 && ...` and, separately, to `count >= 3` alone; (b) the swap sheet's 'Your alternates' leaving out an alternate already marked performed (`member.performedAt == null` removed from alternateIds): such an alternate would be listed, and picking it adds a duplicate instead of trading; (c) performAdjustmentStillApplies' check that the group's front slot's performed mark is unchanged (`currentGroup.front.performedAt != wasGroup.front.performedAt` removed). #2479's body says 'Each concurrency guard test was shown failing with its check disabled'; for (c) the existing test 'the group's primary marked performed elsewhere' passes without the check, because the demoted primary is itself a swapped slot and is caught by the per-slot performedAt comparison. The check only matters for a group led by a note or break, which no test covers.

**User impact:** None today. A later edit could drop any of the three without a red test.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## D1b-06: Four of the five new settings keys need the sync server deployed first, and only the fifth's PR says so

**Severity:** minor · **State:** duplicate · **PRs:** #2426, #2479, #2490, #2531

**Where:** docs/design/sync-spec.md:5277-5303 (suggestions.v1, performSwap.v1), :5329-5343; server/lib/src/athenaeum_app.dart:1502-1513

#2531's body carries a release note: the sync server validates settings keys against the registry it is built from, so it must be deployed before the first client that advertises weekendsAndSeries.v1, and sync-spec section 6.15 says the same for that capability. The same dependency applies to suggestions_enabled, suggestion_settings, suggestions_in_perform_swap (#2426, #2490) and perform_swap_defaults (#2479): they are exact settings keys classified in the same registry. Their section 6.15 paragraphs do not say it and their PR bodies carry no release note; only the general 'Server.' paragraph at the end of the section covers them.

**User impact:** If the client ships before the server is redeployed from this tree (or a self-hoster keeps an older server image), a device that changes Suggestions or the Swap a dance defaults may have that setting refused by the server. How visible that is to the user is unverified.

**Outcome:** Merged into SEC-02 before the panel; judged with it.

## D1b-07: A program's block heading in the combined matrix is one ellipsised line 280 px wide, so the date that tells two sessions apart is the first thing cut

**Severity:** nit · **State:** plausible · **PRs:** #2531

**Where:** app/lib/src/widgets/program_matrix_table.dart:803-848 (_BlockHeading)

The heading is '{title} · {date}' in a Container of width rowHeaderWidth (168) + formationColumnWidth (112), with an icon, maxLines: 1 and TextOverflow.ellipsis. The body strip beside it is empty, so the space to the right is unused. The full label is in the semantics label, but there is no tooltip or long-press for sighted users. Weekend sessions usually share a title prefix and differ by day.

**User impact:** On the wide layout, two blocks of a weekend can read 'Fall Ball Saturday eveni…' and 'Fall Ball Saturday after…' with no date. Experimental and off by default.

**Outcome:** Fixed in #2627 (S35), on the maintainer's answer to question 71 ("Fix all of them now.").

## D2-01: Restoring a backup that this version made before the caller had any rules keeps every rule made since, and deletes the saved searches those rules use

**Severity:** minor · **State:** accepted · **PRs:** #2521, #2534

**Where:** app/lib/src/data/backup_document.dart:489-490 (section written only when there is a rule); app/lib/src/data/backup_service.dart:869-876 and :900

A backup holds the rules under app.eventRules only when there is at least one (`if (doc.hasEventRules) 'eventRules': [...]`). A restore replaces the rules only when the file has that section (`if (read.hasEventRulesSection)`), on the reasoning that a file without it was made before event rules existed. A backup made by this build while the caller had no rules therefore looks the same as an old one: a Replace restore replaces the programs and removes every saved search the backup lacks, but leaves every rule on the device. The rules made after the backup survive 'Replace all data', and any of them whose saved search was also made after the backup now names a deleted search. This is the mechanism MIG-04 and D3-06 report for backups from v0.10.0; it also applies to backups this release writes, which is the path a caller trying the feature is most likely to take (back up, try rules, restore to go back).

**User impact:** A caller who backs up, then makes their first rules, then restores that backup finds the rules still listed, each marked Needs attention when its saved search was newer than the backup. Nothing is lost that the backup held; the leftover rules can be deleted by hand. Only callers who turned on the Experimental feature are affected.

**Outcome:** Routed to S23, whose PRs merged: #2596.

## D2-02: The program's and the template's rule picker shows a spinner forever when the saved searches can't be read: the defect #2548 fixed in Manage rules is still in its siblings

**Severity:** minor · **State:** accepted · **PRs:** #2521, #2525, #2548

**Where:** app/lib/src/widgets/program_event_rules.dart:661-663 and :673-684 (_RulesPickerState._read); app/lib/src/screens/settings/event_rules_screen.dart:356-365 (EventRuleEditorScreen._read); app/lib/src/widgets/program_event_rules.dart:163-180 (the builder checker's rules watch)

#2548 made Manage rules survive a failed read of the saved search names (catch, log, still list the rules). The same unguarded read is in three sibling places it did not touch. (1) The rule picker: _read awaits eventRules.listAll() and savedSearches.list() with no try/catch (only the Rule order read below them is guarded), and is started with unawaited() from a stream listener that has no onError; if either read throws, _rules stays null and the sheet shows its spinner for as long as it is open, with the error unhandled. (2) The rule editor: _read has no try/catch, so _searches stays null and the whole editor body is a spinner. (3) The builder's ProgramEventRulesController listens to watchAll() with an async callback that awaits listAll(includeDeleted: true) with no catch and no onError.

**User impact:** Only when the settings store cannot be read (the 'damaged or locked settings store' #2548 names), which is rare. Then the caller cannot tick, untick or see a program's rules, and cannot open a rule to edit it, while Manage rules now works.

**Outcome:** Routed to S23, whose PRs merged: #2596.

## D2-03: A rule whose saved search is gone cannot be renamed, although #2538, its changelog entry and the design doc say that edit is allowed so that it can be

**Severity:** minor · **State:** accepted · **PRs:** #2538, #2521

**Where:** app/lib/src/screens/settings/event_rules_screen.dart:361-363 and :396; packages/compendium_core/lib/src/storage/repositories/event_rule_repository.dart:156-157; docs/design/domain-model.md:405-406; changelog.d/2529-saved-search-gone-on-save.json (core, fixed)

#2538 deliberately left one write unchecked: 'an edit that keeps a search deleted since, so the rule ... can still be renamed' (PR body; the same sentence is in EventRuleRepository.save's doc comment, domain-model.md and the changelog). The only caller of that edit is the rule editor, and the editor cannot make it: when it opens a rule whose saved search is not in the list of readable searches it clears the choice (`if (_searchId != null && !names.containsKey(_searchId)) _searchId = null`), and Save needs a choice (`_canSave => !_saving && _searchId != null && _countValue != null`). So for a rule whose search was deleted on another device, or is stored but unreadable, the caller can type a nickname and Save stays disabled until they choose a different search. The exemption the PR reasoned about is reachable only through the repository API.

**User impact:** A caller with a rule marked Needs attention because its search is gone cannot give it a nickname or change its number without first pointing it at another search. They are not stuck (choose another search, or delete the rule), and the screen does not say why Save is off. The written claim misleads the next maintainer more than it hurts a user.

**Outcome:** Routed to S23, whose PRs merged: #2596.

## D2-04: The rule picker lists a rule that can't be checked like any other, so it can be ticked with no hint; #2544 added the Needs attention mark to the template's Rules row but not to the picker that row opens

**Severity:** nit · **State:** accepted · **PRs:** #2544, #2525, #2521

**Where:** app/lib/src/widgets/program_event_rules.dart:964-982 (the picker's CheckboxListTile); docs/user/settings.md:1378-1380

Manage rules and, since #2544, a template's Rules row mark a rule whose saved search is gone or that a newer version made with 'Needs attention' and the reason. The rule picker (the builder's Rules sheet, and the same sheet opened from a template) shows such a rule as an ordinary tick box: one without a nickname reads 'At most 1 dance matching "…" in the whole program', and a newer version's rule reads by its nickname or as 'A rule from a newer version of the app'. Nothing says it will not be checked. settings.md says 'A rule made by a newer version of the app, or whose saved search is gone, is marked Needs attention and is never checked'. The picker also reads the saved search names only when a rule changes (_read is driven by the rules watch), so a search renamed or deleted while the sheet is open is not reflected.

**User impact:** A caller ticks a rule that is never checked and learns it only after closing the sheet, from the builder's strip ('1 rule needs attention'); in a template there is no strip, only the row. Cosmetic for most; it matters to someone choosing rules for a template on a device where a search has been deleted.

**Outcome:** Routed to S23, whose PRs merged: #2596.

## D2-05: Saving a rule fails without a word: at the 500-rule limit, or on any write error, Save in the rule editor does nothing the caller can see

**Severity:** minor · **State:** accepted · **PRs:** #2521

**Where:** app/lib/src/screens/settings/event_rules_screen.dart:447-450; packages/compendium_core/lib/src/storage/repositories/event_rule_repository.dart:133-134

EventRuleRepository.create throws EventRuleInvalid('limit') once the device holds 500 live rules (maxEventRules). The editor's _save catches everything but SavedSearchGone with `catch (error, stackTrace) { logCaughtError(...); if (mounted) setState(() => _saving = false); }`: it logs and re-enables Save, and shows nothing. Neither Manage rules' New rule… button nor the picker's New rule… line is disabled or explained at the limit. The same silent path takes any other failed write (a locked database, for one).

**User impact:** A caller at the limit taps Save repeatedly and nothing happens. 500 rules is far more than anyone will write by hand, so in practice this is the generic failed-save case; it is rare, and the diagnostic log holds the error.

**Outcome:** Routed to S23, whose PRs merged: #2596.

## D2-06: On a phone, each row of Manage rules gives the rule's text under a third of the width

**Severity:** nit · **State:** plausible · **PRs:** #2525

**Where:** app/lib/src/screens/settings/event_rules_screen.dart:239-280 (_EventRuleTile)

#2525 put a drag handle before each rule and three icon buttons after it (Move up, Move down, Delete). On a 360-wide screen that leaves 112 logical pixels for the title and subtitle. A rule is a sentence of 60 to 80 characters, and a nicknamed rule shows the nickname and the sentence, plus the Needs attention note when it applies, all in that column. The width is fixed by the layout, not by the font.

**User impact:** On a phone a rule row is an estimated five to seven lines tall at default text size and far taller at large text, so a caller with a handful of rules scrolls to see them. Nothing is cut off or unreachable. Tablets and desktops are unaffected.

**Outcome:** Device check after the release: question 5, with the maintainer's note that real-device tests come after the release. On 2026-12-09 the maintainer left it to beta testers (question 86), and it is not listed in the release notes.

## D2-07: Two wordings in a template's rules are wrong for the case they cover: the picker's help says 'this program', and the Rules row calls a rule that isn't on the device 'Removed'

**Severity:** nit · **State:** accepted · **PRs:** #2527

**Where:** app/lib/src/widgets/program_event_rules.dart:923 (programsRulesPickerNotHereHelp, used whatever forTemplate is); app/lib/src/screens/settings/program_templates_screen.dart:730 (programTemplateRuleRemovedUnknown)

(a) #2527 reuses the program's rule picker for a template with a forTemplate flag that changes 'only the title and the "full" message'. The 'rules not on this device' line was not given a template form, so in a template's picker it reads 'Added on another device and still on the way, or gone for good. Remove takes them off this program.' in all six languages. (b) The template's Rules row names a rule id this device holds neither live nor deleted as 'Removed: a rule that isn't on this device'. The program's picker describes the same state as 'still on the way, or gone for good'; 'Removed' is true only of the second. It is what a caller sees for a rule a restore skipped (the case #2534 chose to keep on purpose) or one a sync has not delivered yet.

**User impact:** Wording only, in a state few callers reach (a rule not yet synced, or skipped by a restore, on a template).

**Outcome:** Routed to S23, whose PRs merged: #2596.

## D2-08: Five statements about event rules were made untrue by later PRs in the same series and still stand

**Severity:** minor · **State:** accepted · **PRs:** #2521, #2527, #2525

**Where:** docs/design/domain-model.md:366-368; packages/compendium_core/lib/src/model/event_rule.dart:153-154; changelog.d/2340-event-rules.json; packages/compendium_core/lib/src/storage/repositories/saved_search_repository.dart:50-51; app/lib/src/data/event_rules_scope.dart:10

(1) domain-model.md: 'It is empty by default and never filled automatically: creating, duplicating or importing a program applies none.' Since #2527 a program created from a template that carries rules starts with them, and a calendar import's draft takes the Default template's rules without the caller choosing anything (newProgramEventRuleIds, called from ProgramEditorScreen and commitCalendarImport). The user guide was corrected (programs.md:516-519); the design doc was not, and #2527's body does not list it. (2) The EventRule class comment says the same: 'none is ever added automatically'. (3) The #2340 changelog fragment says 'a rule is never added to a program for you', and the #2342 fragment, which will be compiled into the same release notes, says a calendar import's draft 'starts with the template's rules'. (4) SavedSearchUsageRegistry's comment: 'Nothing is registered until a dependent feature lands, so every delete is allowed until then.' Two features now register (repositories.dart:285 for event rules, program_templates.dart:756 for slot rules). (5) kEventRuleOrderKey's comment: 'Read when the picker opens; nothing else reads it'; the Settings tile reads it too (experimental_section.dart:288).

**User impact:** Readers of the release notes see two sentences that disagree about whether rules are ever added for them. The rest misleads maintainers only.

**Outcome:** Fixed: the changelog statement in #2560 (S1); statements 1, 2, 4 and 5 in #2598 (S26).

## D3-01: With the Collection scrolled, tapping a pinned search tool opens its panel off screen above the list, so nothing appears to happen

**Severity:** should-fix · **State:** accepted · **PRs:** #2374

**Where:** app/lib/src/widgets/search_panel_bar.dart:143 (_toggle); app/lib/src/screens/dance_list_screen.dart (the CustomScrollView built in _buildSearchPanels' layout)

#2374 pins the row of Filters / By phrase / Advanced buttons while the list scrolls, and the user guide says this is so you can "change your search without scrolling back up". But the open tool's panel is a SliverToBoxAdapter placed between the pinned row and the pinned count, at the top of the scroll extent, and SearchPanelBar._toggle only flips state: nothing scrolls the panel into view. Tapping a pinned button while scrolled down flips its chevron and inserts the panel far above the viewport. The scroll offset is unchanged, so the rows on screen also jump down by the panel's height.

**User impact:** Every user who scrolls the Collection and then taps Filters, By phrase or Advanced: the button looks pressed, the list jumps, and no panel is visible until they scroll all the way back to the top. This is the headline behaviour of a user-visible changelog entry, so it will be met on the first use of the pinned buttons.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## D3-02: A Repertoire drill-down replaces the search but leaves the saved search 'loaded', so Update "…" overwrites it with the drill-down

**Severity:** minor · **State:** accepted · **PRs:** #2414, #2494

**Where:** app/lib/src/screens/dance_list_screen.dart:3212 (_applyRepertoireDrillDown) versus :1559 (applyPanelState) and :1733 (_clearAll)

applyPanelState and _clearAll both set _loadedSearch = null ("Whatever was loaded is not on screen any more"). _applyRepertoireDrillDown, which also clears and replaces the whole search, resets _panelFromSavedSearch (#2447 did that) but not _loadedSearch, which #2494 added a day later. After a drill-down the ⋮ menu still offers Update / Rename / Delete for the search that was loaded before, Update is enabled because the panel now differs, and the missing-reference notice of that search (if it had one) stays above an unrelated list.

**User impact:** Only for users who turned on Experimental ▸ Repertoire. One tap on Update "<name>" after a drill-down silently replaces a saved search with the drill-down's query; an event rule or template slot rule that uses that search then means something else, with no Undo for Update.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## D3-03: A saved search that filters on a deleted custom field tells the user to remove the filter, but nothing in the panel can remove it and Update saves it back

**Severity:** minor · **State:** accepted · **PRs:** #2447, #2494

**Where:** app/lib/src/widgets/facet_panel.dart:639-758 (withSelectedFields iterates allCustomFields only); app/lib/src/widgets/saved_search_actions.dart:770 (savedSearchNoticeRest); docs/user/collection.md:494-500

Loading a saved search with a Filters selection on a custom field that has since been deleted (or whose type changed) keeps the selection in FacetSelections (choiceValues / booleanValues / textValues / numberValues keyed by the dead id). The notice says "The rest of the search is shown. Remove these yourself to update it." and the user guide says the filter "is left out of the results until you remove it". But FacetPanel builds custom-field sections only for live definitions (allCustomFields), so the selection has no chip or field; it is still counted in the Filters button's number, and Update writes it back unchanged. The only ways out are Clear filters (which drops every other filter too) or building a new search. Until then every dependent (event rule, slot rule) reports the search as needing attention.

**User impact:** A user who deletes a custom field that a saved search filters on. They are told to do something the screen offers no way to do; the notice returns on every load, and rules built on the search stay flagged.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## D3-04: Merging a tag while a saved search that names it is loaded leaves the panel on the merged-away tag, and Update writes the loser back over the rewritten search

**Severity:** minor · **State:** accepted · **PRs:** #2433, #2494

**Where:** app/lib/src/screens/dance_list_screen.dart:1690 (_refreshLoadedSearch re-reads only the name); packages/compendium_core/lib/src/search/collection_search_state.dart:167 (retainTags keeps a loaded tag); app/lib/src/widgets/saved_search_actions.dart:251 (update)

The merge rewrites the stored saved search to the survivor (#2433), but a Collection that already has that search loaded keeps the loser's id in its panel: keepSelectedTags (#2447) stops retainTags dropping it, and _refreshLoadedSearch (#2494) only refreshes the name. The list goes on filtering by a tag no dance carries any more, and the first Update writes the loser's id back into the stored search, undoing the merge's rewrite. On the merging device the alias hides this until it is retired; a peer holds no alias for a user's merge (sync-spec §6.6, 'User merges': the alias is recorded by the merging device, read not run), so there the search reports a deleted tag, and the name it shows is the tombstone's, which the merge renamed with a suffix ("Bouncey_00000000" in the core probe).

**User impact:** Narrow: a user merges a tag, author or source in Settings while a saved search naming the loser is loaded in the Collection, then edits and updates it. The saved search then names a merged-away id again and later shows a 'which was deleted' notice for something the user merged.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## D3-05: When sync itself merges two records that share a natural key (the same tag or author name on two devices), saved searches are not rewritten and later report a 'deleted' item nobody deleted

**Severity:** minor · **State:** accepted · **PRs:** #2433, #2494

**Where:** packages/compendium_core/lib/src/storage/reference_rewrite.dart:236-242 (no case for settings); packages/compendium_core/lib/src/sync/sync_storage.dart:4563-4578 (reconciliation remap); app/lib/src/sync/sync_coordinator.dart:2156-2163 (retireAliases)

A user's merge rewrites saved searches (#2433). The merge that sync's reconciliation performs when two devices each created a record with the same natural key (the same tag name or author name; levels and custom fields are reconciled the same way) calls rewriteLocalReferences, which moves dance joins only, and records an alias. The saved search keeps the losing id and resolves through the alias until sync_coordinator retires it (once no peer manifest lists the loser); after that resolveSavedSearch returns UnresolvableSavedSearch, the Collection shows "A tag that was deleted" (the losing row was erased, so no name is known), and event rules and slot rules built on the search need attention. The same holds on any peer that receives a user's merge after it edited the search, because only the merging device holds the alias. The PR bodies of #2433 and #2494 list this as a known limit with no issue filed; issue #2325's acceptance line "A saved search arriving from a peer that still names L resolves to S through id_aliases" holds only on the device that holds the alias.

**User impact:** Users with two or more syncing devices who created or imported the same tag or author on both before they synced, and saved a search by it on the device whose copy lost. Some passes later the saved search silently stops matching and reports a deletion that never happened.

**Outcome:** Routed to S14, whose PRs merged: #2578, #2583, #2586.

## D3-06: Restoring a backup made before this release removes every saved search but keeps the event rules that use them

**Severity:** minor · **State:** duplicate · **PRs:** #2401

**Where:** app/lib/src/data/backup_service.dart:869-877 (settings keys absent from the backup are removed) and :900-902 (_applyEventRules runs only when the backup has an eventRules section)

saved_search: keys are backup-eligible settings, so a replace restore tombstones every saved search the backup does not hold. Event rules live in their own table and are replaced only when the backup has an eventRules section ("A section the file does not describe is left untouched"). A backup written by v0.10.0-beta, or by any build before event rules, has a settings section but no eventRules section, so after restoring it the device has no saved searches and still has every event rule, each pointing at a search that is gone. The removal goes around SavedSearchRepository.delete's in-use refusal (documented for restore), so nothing warns.

**User impact:** A user who restores an older backup after creating saved searches and event rules: every rule shows as needing attention. Uncommon, and the rules can be repointed or deleted by hand.

**Outcome:** Merged into D2-01 before the panel; judged with it.

## D3-07: A loaded saved search scoped to a venue that currently has no counted call shows the venue as "Unnamed venue"

**Severity:** nit · **State:** accepted · **PRs:** #2388, #2447

**Where:** app/lib/src/widgets/calling_history_scopes.dart:147-149 and :188-192; docs/design/search.md:970-971

The codec does not store historyVenueLabel; search.md says "it is looked up again on load". The only lookup is the chooser's own rows (venues with a counted call under the current Calling history settings). A saved venue scope whose venue is live but has no counted call now (its last program was deleted or unmarked, Require mark performed was turned on, or the programs have not synced to this device yet) falls through to collectionFacetVenueUnnamed, although the venue record and its name are there. #2447 added name lookups for levels, authors, tags and sources, not venues.

**User impact:** Cosmetic and uncommon: the chip misnames a venue the user can see in Settings ▸ Venues. The search itself is right.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## D3-08: The name dialog counts characters but the format counts UTF-16 units, so some names it accepts are refused with "That name can't be used"

**Severity:** nit · **State:** accepted · **PRs:** #2494

**Where:** app/lib/src/widgets/saved_search_actions.dart:836 (TextField maxLength: savedSearchMaxNameLength); packages/compendium_core/lib/src/search/saved_search.dart:259-262 (name.length > savedSearchMaxNameLength)

TextField.maxLength counts user-perceived characters; SavedSearch.decode limits name.length, which counts UTF-16 code units. A name of 51 to 100 emoji, or one with enough combining sequences, passes the field's counter and is then refused by SavedSearchRepository.save with the snackbar written for a name of only invisible characters.

**User impact:** Rare: only long names made mostly of emoji or combining sequences. The message does not say the name is too long.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## D3-09: The Advanced panel and the saved-search resolver no longer judge a stored figure parameter by the same rule, though two comments and search.md say they do

**Severity:** nit · **State:** accepted · **PRs:** #2388, #2447

**Where:** app/lib/src/widgets/advanced_query_builder.dart:874-883 and :951-956; packages/compendium_core/lib/src/search/saved_search_resolver.dart:318-355; docs/design/search.md:1117-1121

The panel leaves out a parameter the figure's id already names (taxonomy.isParamNamedById, added by #2513 after these PRs) and a value stored under a listed alias (_storedAsListedAlias), and shows a stored one as a "(not offered)" notice. The resolver checks only pinned params and figureParamSelectableChoices, so it resolves a pass through with passType: by, or a forward and back with formation: longLines, to a filter that can never match (those are stored as pass_by and long_lines). The comment at advanced_query_builder.dart:883 ("the same rule the saved-search resolver reports such a param by") and search.md's "(the rule the resolver uses, above)" are no longer true.

**User impact:** None through the UI today: no control writes such a value. A hand-edited or future-version value would give dependents an always-empty filter instead of 'needs attention'.

**Outcome:** Fixed in #2627 (S35), on the maintainer's answer to question 71 ("Fix all of them now.").

## D3-10: Settings ▸ Collection shows "No saved searches yet" when reading the list failed

**Severity:** nit · **State:** accepted · **PRs:** #2494

**Where:** app/lib/src/screens/settings/collection_section.dart:74-77

_read's catch block logs the error and sets _saved = const [], which the build renders as the empty state (settingsSavedSearchesEmpty) with its instructions for saving a first search.

**User impact:** Only if the settings read throws (a locked or failing database): the user is told they have no saved searches.

**Outcome:** Routed to S8, whose PRs merged: #2567.

## DOCS-01: The release notes' Data / Migrations section says nothing about devices still on 0.10.x, the server a self-hoster must update, or the one manual conversion step

**Severity:** should-fix · **State:** accepted · **PRs:** #2274, #2280, #2409, #2431, #2504, #2505, #2507, #2250, #2385, #2273, #2540

**Where:** changelog.d/*.json `app.data_migrations` entries, as compiled by the release tooling at the audit commit; docs/design/figure-taxonomy.md:2353-2357, 2379-2389, 2426-2431, 2482-2485, 2600-2612; app/CHANGELOG.md:92-103

Compiled, the section has 10 lines: the Starting program becoming a template, six lines about schema v42 columns, two about backup version 3, and the 0.7.0 retirement. H-01 and H-02 already report the missing taxonomy 39 -> 40 line and the first-launch index rebuild. Treating the section as a whole, five more things an upgrading user needs are absent. (1) Mixed versions. The 0.10.0 section carried a 'Devices still on 0.9.x' line for every new figure and dancer value. This release adds cast, hand cast, shift, the threes and fours, a second long-wave hand-hold, Rory O'More 'two places', the pass by / pass through merge, 52 English figures and 19 square calls, and only two entries (prev/next neighbours; English-only dancer groups) say what an older device does. The design ledger records the answers, including two where an older device changes the data and the change syncs back. (2) Server. A device on this version syncing with a self-hosted server that has not been updated has uploads refused (MIG-02, SEC-01); the app notes do not mention the server. (3) Manual step. English dances stored before this release keep contra moves until the caller runs Settings > General > Import > Convert English dances; that is announced only as a new feature. (4) One more first-launch pass. The shareable-text normalisation scan re-runs in full because its scope changed; docs/dev/releasing.md:285 names this exact case as one the gate cannot see and the author must describe. (5) The v42 lines list the program and other-titles columns but not the English and square dance columns, the interpreters table or the event-rules table, so 'schema v42' is described six times and still partly.

**User impact:** A caller with a phone on this version and a tablet still on 0.10.0 sees new figures by internal names, and can silently change a threes/fours dancer or a long wave's facing on every device by opening the figure on the older one; nothing in the notes warns them to update both first. A self-hoster learns of the server requirement from a sync failure. Likely for anyone with two devices, since stores update days apart.

**Outcome:** Fixed in PR #2560 (merged as 031eef32).

## DOCS-02: Three more pending release-note sentences were made untrue by later PRs in the same cycle, and the notes label and punctuate inconsistently

**Severity:** should-fix · **State:** accepted · **PRs:** #2221, #2246, #2250, #2270, #2283, #2404, #2300

**Where:** changelog.d/perform-adjust-exit-autosize.json:6; changelog.d/shared-state-widgets.json:7; changelog.d/ecd-w2-figure-registry.json:6; changelog.d/print-dance-details.json; changelog.d/ecd-print-bars-forms.json

Not among the fragment sentences already reported (E2-01 Show code, B-09 typed square text, A2-07 the improper checkbox). (1) perform-adjust-exit-autosize: 'You can turn off the Exit Perform? question in Settings › Program › Performance with Confirm before leaving Perform'. #2283 renamed the header to 'Perform mode' and the switch to 'Confirm before leaving Perform mode'; its own fragment, copy-pass, says 'the Program header "Performance" is now Perform mode' in the same notes. (2) shared-state-widgets: 'it now shows the same message with a Retry button everywhere'. copy-pass says '"Retry" is "Try again" everywhere', and no string reads Retry. (3) ecd-w2-figure-registry: 'Typing English figures as text still reads them as contra figures for now.' #2270's fragment ecd-typed-entry says 'Typing a figure line into an English country dance now reads it as English figures', which is what the code does. This is the English twin of B-09. Smaller: the calling-card entries (print-dance-details 'Calling card layouts have a new music block', ecd-print-bars-forms 'An English dance's calling card ... now count in bars') do not say Experimental, as the 0.10.0 notes did for the same opt-in feature; and copy-pass announces 'menu paths use one arrow' while the notes write paths with › (6 fragments), → (ecd-migration) and ▸ (25 fragments).

**User impact:** A reader following the first sentence looks for a Performance heading that does not exist; the third tells English callers that typing does not work when it does. Release-note readers only.

**Outcome:** Fixed in PR #2560 (merged as 031eef32).

## DOCS-03: About 35 Changed and Fixed release-note entries describe changes to features that are themselves new in this release

**Severity:** minor · **State:** accepted · **PRs:** #2427, #2436, #2415, #2284, #2450, #2469, #2476, #2382, #2538, #2548, #2369, #2308, #2306, #2291, #2282, #2278, #2300, #2368, #2424, #2396, #2442, #2454, #2438, #2411, #2451, #2537, #2539, #2544, #2549

**Where:** changelog.d/*.json `changed` and `fixed` entries, as compiled by the release tooling at the audit commit (Changed and Fixed)

Each PR wrote its fragment against the state of main at the time, so the compiled notes narrate the development cycle instead of the difference from 0.10.0. A user of 0.10.0 reads fixes for bugs they never had and 'no longer' sentences about behaviour no release showed. The individual contradictions others found (E2-01, B-09, DOCS-02) are the visible end of the same pattern. The notes are 304 entries and 83 KB; folding these into the entry that introduces each feature would shorten them and remove the confusion.

**User impact:** Every reader of the release notes. Nothing misbehaves; the notes are longer and harder to trust than they need to be for what the maintainer wants to be a welcome release.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## DOCS-04: Two user-guide lists were not extended for this release: what an older version refuses to restore, and what waits to sync until every device is updated

**Severity:** minor · **State:** accepted · **PRs:** #2403, #2413, #2421, #2515, #2521, #2398, #2426, #2479, #2453

**Where:** docs/user/backup-portability.md:158-174; docs/user/settings.md:1883-1892, :461; docs/user/collection.md:480; docs/user/perform.md:320 (and the bundled copies under app/assets/docs/user/)

(1) 'Restoring on an older version of the app' lists what makes versions up to 0.10.0 refuse a backup: Glossary entries, pay, a Perform dialect, the English and square dance fields, and an archived program. Five more conditions added in this release stamp a backup the same way and are not listed: a program with a start, end, lesson or Arrive by time; a program imported from a calendar; event rules; a program with rules applied; an unfilled placeholder slot. Each PR said so in its release note but did not touch this list. (2) 'New kinds of data wait for every device' lists your own figures and notes, the Custom Figures setting, shorthands, saved searches, event rules and the Weekends and series switch. Three more kinds wait the same way: program templates, the Suggestions settings and the Swap a dance choices. The Suggestions and Swap a dance sections each send the reader to this list. (3) Nits: settings.md:461 writes the setting as 'Sync only on WiFi' (the app: 'Sync only on Wi-Fi'); collection.md:480 and perform.md:320 shorten paths to 'Settings ▸ Calling history' and 'Settings ▸ Collection filters', which are under Program and Defaults.

**User impact:** A caller who sets a start time on one program and then tries to restore that backup on a device still on 0.10.0 is refused, and the guide's list of reasons does not include theirs. Uncommon; low harm, since the restore changes nothing.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## DOCS-05: The domain-model design doc still says English and square dances are reserved and their taxonomies unpopulated, and its Dance table lists none of this release's dance fields

**Severity:** nit · **State:** accepted · **PRs:** #2244, #2249, #2250, #2251, #2375, #2385, #2393, #2455, #2482

**Where:** docs/design/domain-model.md:13, :45-62, :236-241, :489-492; docs/design/storage.md:109-116 and :147-150

docs/dev/README.md sends 'What does the data model look like?' to this file. Three statements became false in this cycle: the Dance table's `form | enum DanceForm | contra (v1); ecd, square reserved`; 'ECD/square taxonomies (schema-ready, not populated)' under 'Explicitly out of v1' (which also still lists 'Multi-user/sync'); and principle 2's 'so ECD/Squares can add their own later'. The Dance field table has no row for meter, musical key, interpreters and interpreted date, other titles, Barnes reference, the improper flag, or the seven square fields, all stored since schema v42, and the Formation section lists only contra shapes. The file was edited in this cycle (138 lines, for program times, placeholders and event rules), so the Dance half was passed over, not frozen. Smaller: storage.md's abridged table sketch gained the new dances columns but shows programs and program_slots without the ten columns v42 added to them.

**User impact:** A contributor or reviewing agent reading the data-model doc concludes ECD and squares are not implemented and misses 13 persisted fields. No user impact.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## DOCS-06: The line-citation ratchet reports 0 stale of 31 while several citations land on unrelated code, two of them re-pointed to another wrong line in this cycle

**Severity:** nit · **State:** duplicate · **PRs:** #2313, #2316, #2521, #2455

**Where:** docs/design/sync-spec.md:4969; docs/adr/004-device-sync-and-athenaeum.md:850; docs/design/sync.md:4574; docs/design/add-to-program-sheet.md:155; docs/design/selectable-text.md:129; docs/design/bulk-selection.md:380-381; tools/ci/check_doc_line_citations.py

The ratchet added by #2313 flags a citation only when it lands on a blank line, a comment or past the end of the file. A citation that lands on live code of the wrong declaration passes. (1) sync-spec.md:4969 and ADR-004:850, both in a normative MUST clause, cite '(`_freeformNote`, `field_registry.dart:264`)'. Line 264 is the closing `);` of `_syncRetainedPayload`; `_freeformNote` starts at :309. The citation read :251 at the tag, already wrong (the constant was at :296). #2521 added 13 lines above, the ratchet fired, and the PR bumped both to :264, which satisfies the gate and is still wrong. (2) add-to-program-sheet.md:155 cites '`enums.dart:22`: draft, finalized, performed'. That was right when #2316 lowered the ceiling to 0 on 20 November; #2455 inserted the square enums above and line 22 is now `const SquareKind(this.wireName);`. ProgramStatus is at :123. (3) sync.md:4574 cites `artifact_downloader.dart:412` for the isAllowedArtifactHost re-check on every hop; :412 is inside a write-stall watchdog and the check is at :640 (wrong at the tag too). (4) selectable-text.md:129 cites `search_panel_bar.dart:108,125` for defaultTargetPlatform branches, which are at :162, :179 and :308; bulk-selection.md:380 cites `privacy/field_registry.dart:365-368` for dances.status, which is at :390, and :381 cites `dance_editor_form.dart:667`, now a lone `),`. Those two notes say their numbers date from an older commit, as does tags-and-people.md (about ten more citations that no longer match); the gate still counts all of them as current.

**User impact:** A reader following the sync spec's citation for the venue-notes residual-risk decision lands on a different classification. Developers only. The larger cost is false assurance: a ceiling of 0 reads as 'all citations are right'.

**Outcome:** Merged into H-05 before the panel; judged with it.

## DOCS-07: The website's home and privacy pages were not touched by this cycle's renames, and the README and site describe a contra-only app with none of this release's headline features

**Severity:** minor · **State:** accepted · **PRs:** #2226, #2238, #2283

**Where:** site/index.html:7, :50, :64, :118, :164, :276, :311; site/privacy/index.html:276, :318; docs/dev/store-submission/privacy-policy.md:191; README.md (opening paragraph and Features)

(1) Licence spelling. #2226 and #2238 wrote the licence as AGPL-3.0-only 'everywhere in the app' and 'outside the app', and the pending note says 'The user guide's footer link to the licence now reads "License (AGPL-3.0-only)"'. The guide pages are rendered with that footer, but the same site's home page and privacy page still say 'AGPL-3.0' (hero line and footer; policy section 8 and footer), as does the store copy of the policy. site/index.html has not changed since the tag. (2) Naming. #2283 settled on 'Perform mode' throughout the app and guide; site/index.html says 'Performance mode' three times, once as the title of the link to the guide page named Perform mode. (3) Scope. README and site both open with 'for contra dance callers'. This release ships English country dance and traditional square figures, and the store promotional text already says 'for Contra, ECD, and Squares callers'. Neither feature list mentions English or square dances, spreadsheet and text import and export, calendar import and export, saved searches, program templates or dance QR codes; the README's Imports bullet and the site's Imports card list only the sources 0.10.0 had.

**User impact:** The public landing pages undersell the release and show two spellings of the licence and two names for one mode on one site. Visitors only; nothing is false about what the app does.

**Outcome:** Routed to S18, whose PRs merged: #2582.

## DOCS-08: The privacy policy promises that material changes are noted in the release notes; three sections changed and the notes tie only one of them to the policy

**Severity:** minor · **State:** accepted · **PRs:** #2412, #2453, #2495, #2511

**Where:** site/privacy/index.html (sections 2, 3, 4 and 9); docs/dev/store-submission/privacy-policy.md:197; changelog.d/2353-calendar-import-startup.json, 2328-take-a-photo-of-a-card.json, 2336-scan-a-dance-code.json, 2351-calendar-export.json

Section 9 says 'Material changes will also be noted in the app's release notes.' Since the tag the policy's effective date moved from 12 to 24 November 2026 and three statements changed: a venue's street address was 'always excluded' from shared content and can now leave in a calendar file when ticked; a new network connection, the calendar import; and Permissions went from 'does not request access to your camera' to asking for the camera on iPhone and iPad. The pending notes describe all three behaviours, but only the startup calendar import says 'The README and privacy policy list it'. Nothing tells a reader that the policy itself changed for the camera and for the address.

**User impact:** A reader relying on section 9 to learn of policy changes would miss two of three. Low; the behaviours themselves are described.

**Outcome:** Routed to S18, whose PRs merged: #2582.

## DOCS-09: Status lines that lag the code: two shipped ADRs still read Proposed, the roadmap says the square pilot 'has started', and one operator-guide anchor is broken

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2204, #2226, #2238

**Where:** docs/adr/002-distribution-and-update-channels.md:3; docs/adr/005-custom-dance-difficulty-vocabulary.md:3; docs/ROADMAP.md:137; docs/dev/store-submission/google-play.md:17

(1) ADR-002 (distribution and update channels) and ADR-005 (user-defined difficulty levels) say 'Status: Proposed'. Both are implemented and released, and each carries a dated erratum; ADR-002's says 'The accepted text below is left as written'. ADR-002 was edited twice in this cycle (#2226, #2238) without the status changing; ADR-005 was not touched. (2) ROADMAP.md, updated in this cycle, says of squares that 'its pilot implementation has started'; at the baseline the 19 core calls, square formations, the square dance fields, free form, phrase-fill warnings, sequence counts and the Glossary list have all landed (seven pending release notes). (3) google-play.md:17 links to #account-type-decision-read-first; the heading is 'Account type decision (read first) — [One-time, Gate]', whose anchor is longer.

**User impact:** Readers of the ADR index and roadmap get an out-of-date picture of what is decided and shipped. No user impact.

**Outcome:** Fixed: the roadmap line and the broken anchor in #2582 (S18); ADR-002 and ADR-005 read Accepted, with errata recording what shipped differently, in #2636 (S26), on the maintainer's answer to question 68 (a). #2636 left one difference out of ADR-002's errata, as privacy wording: the update check's User-Agent. On the maintainer's answer to question 78, fix session S38 changed it to send the app's name, and recorded that in ADR-002's errata, in #2639.

## E1-01: Importing from a different calendar address labels every upcoming program imported from the first calendar "No longer in your calendar"

**Severity:** minor · **State:** accepted · **PRs:** #2421, #2413, #2453

**Where:** app/lib/src/data/calendar_import.dart:184-186 (judgement), :412-420 (write); packages/compendium_core/lib/src/imports/ical_feed.dart:1006-1007 (canJudgeMissing)

A program remembers which event it came from (calendarEventKey) but not which calendar. buildCalendarImportPreview judges every program that has a key against whatever feed was just fetched: a key the feed does not hold, on a program dated today..today+30, gets calendarFlag 'missing'. The address is 'one per device' and never syncs, so two ordinary situations feed it a different calendar: (a) the caller changes the address (their own gig calendar, then a dance series' public calendar), (b) a second device has its own address while the programs arrive by Device Sync. In both, every upcoming program from the other calendar is labelled gone. The review lists them 'for information only' with no tick box, pressing Import for any new event writes the flags (applyCalendarUpdates applies every flagChange), the flag is a synced, user-visible field, and importing from the first calendar again clears them and flags the other set, so two devices with different addresses flip the labels back and forth. The startup run counts them as 'N changes need you' at every launch. An empty-but-valid calendar (sharing switched off upstream) has the same effect.

**User impact:** A caller with more than one calendar, or with a phone and a laptop pointed at different calendars, sees valid upcoming gigs marked 'No longer in your calendar' in the Programs list and on the summary, on every device, and again after each import. Nothing is deleted, but a false 'your gig is gone' label a few days before the gig is exactly the kind of thing a caller acts on.

**Outcome:** Routed to S22, whose PRs merged: #2593.

## E1-02: A calendar with many old repeating events that carry COUNT freezes the app for tens of seconds, at every launch if the startup import is on

**Severity:** minor · **State:** accepted · **PRs:** #2413, #2421, #2453

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:517-533 (ICalRecurrence.datesThrough), called twice per series at :924 and :989

For a series with COUNT, datesThrough walks one day at a time from the series' DTSTART to the horizon ('count is counted from start'), and planCalendarImport does that twice per series (offers, then known keys). The walk is bounded by neither the 30-day horizon nor any work budget, only by how old DTSTART is, and it runs synchronously on the UI isolate (buildCalendarImportPreview, from the import screen and from the startup run in main.dart). #2352's acceptance criterion asks for 'a guard against unbounded expansion'; the guard bounds the occurrences produced, not the work.

**User impact:** Needs a crafted or very unusual feed: ordinary calendars (series without COUNT, or COUNT series that ran out) are cheap. But the feed is somebody else's server, the app otherwise treats it as untrusted (size, redirect and host caps), and a subscribed public calendar that turned hostile would freeze the app on every manual import, and with the startup import on, shortly after every start (as soon as the fetch returns), leaving little or no time to reach Settings and switch it off; going offline is the way out.

**Outcome:** Routed to S32, whose PRs merged: #2615.

## E1-03: A one-off timed event imported while the device is in another time zone lands on the wrong day and hour, and re-importing at home never offers the correction

**Severity:** nit · **State:** accepted · **PRs:** #2413, #2430, #2421

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:82-98 (localDate / localDateTime), :637-654 (fingerprint from asWritten); app/lib/src/data/calendar_import.dart:291

A DATE-TIME ending in Z is converted with the device's current zone (DateTime.toLocal). To my knowledge Google Calendar's iCal feed writes one-off timed events in UTC and only repeating ones with a TZID (not verified against a live feed in this audit), so for the commonest provider the stored date, start and end depend on where the phone is on the day of the import. The fingerprint deliberately hashes the event as written (PR #2421 round 6), so a later import in the home zone sees the same fingerprint, lists the event as Already imported and offers nothing: the draft keeps the away reading for good. The same conversion gives a home-zone clock time for a gig that is itself in another zone (a Boston caller's 7 pm gig in California reads 10 pm), where the guide promises 'the clock at the hall' only for TZID events.

**User impact:** A caller who runs the import (or has the startup import on) while travelling gets home gigs a day late or early whenever the offset crosses midnight, e.g. US evening dances read from Europe, and hours off otherwise. The wrong date then flows into the Programs list, the .ics export and the programs CSV. Callers who travel to call are a core audience.

**Outcome:** Mitigated in #2615 (S32): the import review says times are read in this device's zone. Reading the feed's own time zones is the maintainer's call later.

## E1-04: Dances exported to CSV do not come back whole: eleven exported columns start on Ignore, formations with a detail fall back to Duple improper, and figure notes become extra figures

**Severity:** should-fix · **State:** accepted · **PRs:** #2407, #2429, #2450, #2469, #2476

**Where:** app/lib/src/data/csv_import_mapping.dart:49-85 (targets), :121-143 (reserved headers 'the import has no target for'); packages/compendium_core/lib/src/imports/csv_adapter.dart:472-484 (formation), :586-587 (defaults), :616 (_figureLinesOf); packages/compendium_core/lib/src/export/dance_text.dart:261 (indented note line)

Round trip of the app's own export through the app's own import, with the mapping the app chooses: (1) Composed, Interpreted by, Interpreted in, Mixed level, Rating, Barnes reference, Kind of square, Repeat order, New partner, Singing call and Published sources have no import target, so their columns start as Ignore and the values are dropped, not kept in the calling notes. (2) A formation with a free-text detail is exported as 'Duple minor, improper — first corners cross'; the import knows only bare shape names, so the dance gets the default FormationShape.dupleImproper and the text goes to the calling notes. Caller's Box and Caller's Companion imports set a detail routinely. (3) A figure's note is exported as an indented line under its figure; the import reads every line as a figure, so the note comes back as an additional unrecognized figure and is no longer attached to its figure. (4) A row with no readable formation gets dupleImproper whatever its type, a shape neither English nor square dances offer (the editor would pick duple minor / square).

**User impact:** A caller who exports, tidies titles in Excel and imports the file back as new dances (the workflow sharing.md points to) silently loses ratings, dates, Barnes references, square settings and sources, gets English and square dances filed under a contra formation, and gets a stray extra figure for every figure note. 'Same dance — replace' keeps some of these from the existing dance; a fresh library or another device does not have that fallback.

**Outcome:** Fixed in PR #2574 (merged as 91cc3def).

## E1-05: Undo after a manual calendar import hard-deletes the drafts, so Add-drafts mode re-creates them at the next start, and it deletes drafts edited since

**Severity:** minor · **State:** accepted · **PRs:** #2468, #2413, #2453

**Where:** app/lib/src/screens/calendar_import_screen.dart:259-262

PR #2468 made Undo on the startup message move untouched drafts to Recently deleted so 'the next start does not add them back', and left the manual import's Undo as `repos.programs.hardDelete(ids)` (stated in the PR body). With 'Import calendar when the app starts' set to 'Add them as drafts', a caller who presses Import by hand and then Undo has the same events added again at the next launch: the exact symptom #2468 fixed, one screen over. The manual Undo also has no isUntouchedCalendarDraft check, so a draft opened and edited while the prompt is still up (it never times out under a screen reader, or with the 'Until I close it' setting) is erased with the rest.

**User impact:** Only callers who use both the manual import and Add-drafts mode. They undo an import and find the drafts back the next morning; or lose a few minutes' edits to an Undo pressed late.

**Outcome:** Routed to S32, whose PRs merged: #2615.

## E1-06: When an event's location is just an address, its street line is stored as the program's shareable venue label

**Severity:** minor · **State:** duplicate · **PRs:** #2413

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:872; packages/compendium_core/lib/src/privacy/field_registry.dart:633-638

The import keeps the first comma-separated segment of LOCATION on the theory that the rest is 'usually a street address'. When the event has no place name, which is what a calendar app writes for a house party or any address typed without a name ('12 Elm Street, Springfield, MA 01101, USA'), the first segment is the street address. It goes into programs.venue, which the registry classifies shareable and describes as 'Free-text venue label, not an address', so it syncs and is written to share files, PDFs, the programs CSV and the .ics export with no address consent.

**User impact:** A private host's street address ends up in a field every export treats as a harmless label. The caller sees it in the review before importing, so it is not hidden, but nothing says it will travel in shared files.

**Outcome:** Merged into PRIV-02 before the panel; judged with it.

## E1-07: The 5,000-event cap counts past events in file order, so a long-lived calendar can have exactly its upcoming gigs cut off

**Severity:** minor · **State:** accepted · **PRs:** #2413, #2453

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:252-254

parseICalFeed keeps the first 5,000 VEVENTs it meets and ignores the rest. Past one-off events can never be offered, yet they use up the cap. An 8 MiB response holds roughly 16,000 ordinary events, so a calendar between 5,000 and 16,000 events passes the size cap and is truncated here. If the provider writes oldest first, what is dropped is the future. The review says 'Only the first 5,000 were read'; the startup run says nothing (0 new events).

**User impact:** Callers who point the app at their main personal calendar rather than a gigs-only one (the title filter exists for exactly them) and have ten years of history. For them the import finds nothing, or only some gigs, with one line of explanation and no remedy.

**Outcome:** Routed to S32, whose PRs merged: #2615.

## E1-08: "Encode off the UI isolate" moved 3% of the dances CSV export's work; building the rows still blocks the UI for about a second per 3,000 dances

**Severity:** minor · **State:** accepted · **PRs:** #2450, #2407

**Where:** app/lib/src/widgets/dances_csv_export_action.dart:57-65; app/lib/src/export/csv_export.dart:13-23

PR #2450's stated purpose is that 'a library-sized sheet is not quoted and joined on the UI isolate'. Quoting and joining is the cheap part. buildDancesCsvRows, which renders every figure of every dance through the dialect renderer, still runs synchronously on the UI isolate, with no progress indicator and nothing stopping a second tap on 'Export dances as a spreadsheet'.

**User impact:** A visible freeze of a second or more on a large library when exporting everything from Settings. No data is at risk.

**Outcome:** Fixed in #2627 (S35), on the maintainer's answer to question 71 ("Fix all of them now.").

## E1-09: The startup import's message can replace an Undo prompt the caller still needs, and arrives up to a minute after launch wherever the caller then is

**Severity:** nit · **State:** accepted · **PRs:** #2453, #2460

**Where:** app/lib/src/screens/calendar_startup_message.dart:98; app/lib/src/utils/undo_snack_bar.dart:76; app/lib/main.dart:2157-2226

In Add-drafts mode the message is shown with showUndoSnackBar, whose first act is messenger.clearSnackBars(). The run finishes at an arbitrary moment: after the first frame, plus up to 30 s waiting for Device Sync, plus up to 30 s of fetch. If the caller deleted a dance or program in that first minute, that action's Undo prompt is removed and replaced by '3 draft programs added from your calendar'. Under a screen reader Undo prompts never time out, so the earlier prompt is always still there to be replaced. The message is shown on the root messenger, so it also appears over whatever route is open by then, Perform mode included.

**User impact:** Rare for sighted users (the earlier prompt lasts a few seconds), likely for screen-reader users who act in the first minute: the Undo for their delete vanishes. The item is still in Recently deleted, so nothing is lost for good.

**Outcome:** Fixed in #2629 (S34) and in #2677 (S40). #2629, on the maintainer's answer to question 71 ("Fix all of them now."), made the startup message wait behind an Undo prompt instead of replacing it. #2677, which the maintainer asked for in chat on 2026-12-03, holds it while a Perform route is open and shows it once Perform closes; if the app closes first it is not shown, and the drafts stay added.

## E1-10: A response cut off mid-file still counts as "the whole calendar", so programs whose events were in the lost part are flagged gone

**Severity:** nit · **State:** accepted · **PRs:** #2421, #2413

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:225-298 (no check for END:VCALENDAR or an open component), :1006-1007

canJudgeMissing is false for a truncated event count, an unreadable rule or an unreadable start, but a body that simply stops (no END:VCALENDAR, a VEVENT left open) is accepted as complete. PR #2421 lists 'a feed not read whole flags nothing gone' as a fixed review item; this is the remaining way a feed is not read whole.

**User impact:** An occasional false 'No longer in your calendar' on a flaky connection or a provider hiccup, written only if the caller presses Import, and cleared by the next good import.

**Outcome:** Routed to S32, whose PRs merged: #2615.

## E1-11: Feeds that write RECURRENCE-ID, EXDATE or UNTIL in another form than DTSTART give a duplicate or a dropped occurrence

**Severity:** minor · **State:** accepted · **PRs:** #2413, #2421

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:935 (override lookup by text), :1023-1029 (EXDATE), :1041-1068 (_untilKey)

Occurrences are matched to overrides and exclusions by their written text. (1) An override whose RECURRENCE-ID is in UTC while the series' DTSTART has a TZID does not match its occurrence: the unmoved occurrence is offered and the moved one is offered too, two drafts for one gig. (2) A UTC EXDATE against a TZID series removes nothing (documented in the code as a deliberate 'never a false gone'), so a deleted occurrence is offered. (3) An all-day series whose UNTIL is a UTC date-time loses its last occurrence on a device west of Greenwich. RFC 5545 asks for matching forms, so conformant feeds (Google, iCloud, current Outlook) are unaffected; hand-rolled and older generators are not.

**User impact:** Occasional duplicate or missing draft for callers whose calendar comes from a less careful generator. The review shows the list before anything is created.

**Outcome:** Routed to S32, whose PRs merged: #2615.

## E1-12: Small CSV wording and edge-case nits: an apostrophe-first title loses its apostrophe, new choice options differ only by case, the calendar address is shown in the import screen, one stale comment, two PR check boxes never ticked

**Severity:** nit · **State:** accepted · **PRs:** #2429, #2452, #2413, #2421, #2407

**Where:** packages/compendium_core/lib/src/imports/csv_adapter.dart:731 (unguardCsvFormula); packages/compendium_core/lib/src/imports/csv_import.dart:191; app/lib/src/screens/calendar_import_screen.dart:31-32, :97

(a) A title that really begins with an apostrophe and then =, +, - or @ is written unguarded and read back without the apostrophe, because unguardCsvFormula cannot tell it from its own guard. (b) A new choice field made from a column takes its options case-sensitively ('High' and 'high' become two options), while a cell is matched to an existing field's option ignoring case. (c) docs/user/settings.md:443-445 says the address 'appears only when you edit it', but the import screen shows it in full in its text field every time it opens, including from the startup message's Review. (d) calendar_import_screen.dart's class comment says 'the caller of this screen offers Undo'; the screen shows the Undo prompt itself (programs_list_screen.dart:799-800 says so correctly). (e) PR #2429's and PR #2421's bodies were merged still saying the full preflight on the final head was 'running'; the acceptance box in #2429 is unticked.

**User impact:** Cosmetic or documentary; listed so they are not rediscovered.

**Outcome:** Fixed: parts a and b in #2574 (S6), part c in #2582 (S18), part d in #2615 (S32). Part e concerns two merged PR bodies and has no fix.

## E2-01: The Show code release note still says a shown code cannot be opened in the app, which the same release makes false

**Severity:** should-fix · **State:** duplicate · **PRs:** #2390, #2406, #2511

**Where:** changelog.d/2334-show-dance-code.json:6

The fragment #2390 added ends: "Opening a shown code in the app is not available yet: another phone's camera shows its link as text." #2406 (camera app opens the link in the app, paste a link into Import) and #2511 (Scan a dance code, Dance code from a picture) landed after it and ship in the same release, and neither edited this fragment. The compiled release notes will carry this sentence next to the two entries that contradict it. The same fragment also says the code is shown "with the Caller's Compendium logo in the middle" without the condition (only a link of up to 983 bytes gets the logo).

**User impact:** Every reader of the release notes is told the headline feature's receiving half does not exist, in the release that ships it.

**Outcome:** Merged into DOCS-02 before the panel; judged with it.

## E2-02: On iPhone and iPad the two "from a picture" buttons open the Files browser, so a photo or screenshot in the Photos library cannot be chosen

**Severity:** should-fix · **State:** accepted · **PRs:** #2492, #2511

**Where:** app/lib/src/data/text_recognition.dart:271-279 (pickRecognitionImage); app/lib/src/data/dance_code_scanner.dart:239-246 (pickDanceCodePicture)

Both pickers call file_selector's openFile. On iOS that plugin presents the document picker (UIDocumentPickerViewController, import mode), which browses file providers (iCloud Drive, On My iPhone, third-party drives). The Photos library is not a file provider, so photos of dance cards and screenshots of a code, which iOS saves to Photos, are not offered. The user must first export the picture from Photos to Files. Issue #2327 asked for "the system file or photo picker" and told the implementer to check the chosen picker against the iOS photo picker; the PR bodies do not mention the choice. image_picker (already a dependency since #2495) can open the system photo picker (PHPicker), which needs no permission.

**User impact:** An iPhone caller who photographed cards earlier, or was sent a screenshot of a code, cannot pick it from the place it lives. Take a photo and Scan a dance code still work, so the feature is narrowed, not broken. Likely for every iPhone user who tries the picture route.

**Outcome:** Routed to S13, whose PRs merged: #2576. Checked on 2026-12-01 for the maintainer's answer to question 73 (b), on the iPad Air 11-inch simulator (iOS 26.5 runtime) with a debug build of `main` at 31429c4c. "Dance code from a picture…" opened the Photos picker with no permission prompt, and the picked code opened the import review. "From an image…" opened the same picker with no prompt, and the picked picture was read: it holds only a QR code, so the app said "No text was found in this picture." After both, no `image_picker_` files were left in the app's temporary folder or caches. Not checked: an iPhone (the iPhone simulator would not launch the app, and the cause was not looked into) and real devices.

## E2-03: Scan a dance code has never read a real photograph, and photo-like pictures of real-size codes miss about one time in five in simulation

**Severity:** minor · **State:** plausible · **PRs:** #2511

**Where:** app/lib/src/data/dance_code_scanner.dart:112-170 (decodePixels), :177-202 (readQrCode)

The scanner takes one still photo and runs zxing2 once on it (plain, then inverted). Its tests feed it only sharp, axis-aligned codes drawn at a whole number of pixels per module, holding a 416-character link (QR version 13 at the level the test draws). Real dances need version 31 to 35 (141 to 157 modules a side), and a hand-held photo of a phone screen is turned a little, slightly blurred and at a fractional module size. The repo's own test records that the reader is touchy about this: "Scaled to 2048 instead, each module would be 6.1 px, and this code then misreads" (app/test/data/dance_code_scanner_test.dart:45-46). The PR says no device was used ("Not checked: a real iPhone or Android device"). Issue #2336 itself warned that a pure-Dart decoder is "slower and less tolerant of blur". A miss is not a wrong import (no wrong text was ever returned), but it costs the user a retake each time, and the message says no code was found or the code is damaged.

**User impact:** The in-app scanner is the fallback the docs point to when a camera app will not open the link. If it misses often on real photos, in-person sharing fails at the moment it is used, with a message that blames the code. Likelihood unknown until someone scans with a phone.

**Outcome:** Device check after the release: question 5, with the maintainer's note that real-device tests come after the release. On 2026-12-09 the maintainer left it to beta testers (question 86), and it is not listed in the release notes.

## E2-04: Whether a phone's camera app actually opens a dance code was never recorded, although issue #2335 required it

**Severity:** minor · **State:** accepted · **PRs:** #2406

**Where:** app/android/app/src/main/AndroidManifest.xml (the ccdance VIEW filter); app/ios/Runner/Info.plist (CFBundleURLSchemes ccdance)

Issue #2335's acceptance criteria require a real iPhone Camera scan, the same on at least two Android vendors' camera apps or Google Lens, and long links, with results recorded in the PR. PR #2406's body records only simulator and emulator runs that opened the link by intent (xcrun simctl openurl, a Safari page tap, adb), and leaves the real-device table (iPhone Camera, two Android vendors, Google Lens; short and ~2,900-character links) unticked under "Still to do on real devices (maintainer)". The issue was closed by the merge. Nothing in the repo or the later PR bodies I read records those scans. The cap has since dropped to version 35, so the longest link a code holds is 2,303 characters.

**User impact:** This is the primary way a dance code is received (docs/user/sharing.md:141-145). If a common Android camera app does not open the link, those users fall to the paste workaround or the in-app scanner (see E2-03).

**Outcome:** Device check after the release: question 5, with the maintainer's note that real-device tests come after the release. On 2026-12-09 the maintainer left it to beta testers (question 86), and it is not listed in the release notes.

## E2-05: On Android, a dance link (or shared URL) that launched the app is likely handled again whenever Android recreates the activity

**Severity:** minor · **State:** plausible · predates `v0.10.0-beta` · **PRs:** #2406

**Where:** app/android/app/src/main/kotlin/org/callerscompendium/compendiumApp/MainActivity.kt:55 (handleIntent(intent) in configureFlutterEngine)

MainActivity handles `intent` every time configureFlutterEngine runs. That runs once per activity instance, and Android hands a recreated activity its original launch intent again (after the process was killed in the background and the task is reopened from Recents, or with "Don't keep activities"), marked FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY where it comes from history. Nothing in MainActivity.kt or IncomingFileStager.kt checks that flag or savedInstanceState, and the router's "already pulled" state is per instance. So when the app was cold-started by a ccdance link, each later recreation would route the same link to Dart again and open the import review for a dance the user already imported or declined. The mechanism predates the tag for a text/plain URL share and a VIEW of a file (a file URI's grant has usually expired by then, so it fails quietly); #2406 adds the dance link, which carries its whole payload and so always re-opens.

**User impact:** A repeated, confusing import prompt for a dance already dealt with. Nothing is written without the user's commit, so no data is at risk. Likelihood depends on step 4, which needs a device.

**Outcome:** Reproduced on an Android emulator on 2026-12-01 (process killed in the background, then the app reopened from Recents: the import review opened again for a dance already discarded). Fixed in PR #2649, at the maintainer's request in chat on 2026-12-01. Checked on 2026-12-02 on the same Android 17 emulator (Pixel 10 Pro AVD) with a debug build of `main` at 6c4335cf: after the same steps (a dance link, Discard, the process killed in the background, the app reopened from Recents), the app came back on the Collection, not the review. A fresh link still opened the review, and a second link sent to the running app opened it too. Not checked: "Don't keep activities", which re-creates the activity from saved state while the process lives on; a task reopened from Recents with no saved state (after a reboot, say), which the fix handles through the launched-from-history flag (read from the code, not run); the shared-URL, shared-file and opened-file intents, which pass the same launch-intent check; and real devices.

## E2-06: The decoder's doc promises the exact bundle or a refusal, but a link with one wrong character often opens as a different dance

**Severity:** nit · **State:** accepted · **PRs:** #2378

**Where:** app/lib/src/export/dance_code.dart:281-282 (doc comment on decodeDanceLink), :318-367

The comment says decodeDanceLink returns "byte for byte what [encodeDanceLink] was given. Throws [DanceLinkException] for anything else." The format has no checksum: raw DEFLATE carries none and the decoder checks only that the output is a JSON object. A payload changed in one character can inflate to a different, still valid JSON object, which then validates and opens in the review as a dance with an altered id, title, timestamp or figure text. Only truncation is reliably refused (every cut of a good link was refused in my run). A scanned code is protected by the QR code's own error correction, so this reaches only a link that was pasted, typed or passed through another app.

**User impact:** Low: a mistyped or mangled pasted link can import a slightly wrong dance with no warning. A scanned code is not affected.

**Outcome:** Routed to S30, whose PRs merged: #2605, #2612.

## E2-07: A 740-character link from any web page or QR code holds the app's interface for about a second before it is refused

**Severity:** nit · **State:** plausible · **PRs:** #2406

**Where:** app/lib/src/data/dance_link_intake.dart:42-56 (validateDanceLink); app/lib/main.dart:1728-1732; app/lib/src/screens/import_review_screen.dart:947-952

decodeDanceLink and ArchiveIntakeService.validateBytes run on the UI isolate (validateDanceLink is async in name only). The 512 KiB inflate cap bounds the cost, but a cheap link still buys about a second of it: a payload of 170,000 empty objects under "dances" (or "programs", "venues", "tags") compresses to a 738-character link. The BROWSABLE filter and the iOS URL scheme let a web page hand such a link over.

**User impact:** A brief freeze, then the "damaged" or "no dances" message. Nuisance only; nothing is written.

**Outcome:** Routed to S30, whose PRs merged: #2605, #2612.

## E2-08: Reading a large text file freezes the import screen for seconds, in one case quadratically

**Severity:** minor · **State:** accepted · **PRs:** #2487

**Where:** packages/compendium_core/lib/src/imports/text_document_adapter.dart:415-431 (the fold loop, blocks.removeAt at :428); app/lib/src/screens/import_review_screen.dart:1324-1332, :1386-1391

readTextDocument and textDocumentToCsv run on the UI isolate, at first read and again on every change of Each dance starts at, with no progress shown. The PR says a re-read near the 19,999-dance cap takes about 0.5 s. Two shapes are much slower. (a) A file with one # heading followed by many prose paragraphs: each paragraph is folded into the dance with List.removeAt inside a loop, which is quadratic. (b) A file near the 25 MiB byte cap of short lines is read in full before the per-dance cap refuses it.

**User impact:** Unlikely with a caller's real notes file; a very large or odd file makes the screen look hung for a few seconds on a computer, longer on a phone.

**Outcome:** Fixed in part in #2605 (S30): the quadratic fold. Reading a 25 MiB file of short lines on the UI isolate was deferred.

## E2-09: The picture picker's file-type filter is named "Images" in English in every language

**Severity:** nit · **State:** accepted · **PRs:** #2492, #2511

**Where:** app/lib/src/data/text_recognition.dart:255

recognitionImageTypeGroup() hard-codes label: 'Images'. The Windows and Linux file dialogs show this label in their file-type list for From an image... (Windows) and Dance code from a picture... (Windows, Linux). Every other filter with a word in its name goes through FileDialogLabels and follows the app's language (app/test/data/file_dialog_labels_test.dart); the literal ones are format names ('CSV', 'TXT, MD').

**User impact:** A Danish, German, French, Japanese or Dutch user on Windows or Linux sees one English word in the file dialog.

**Outcome:** Routed to S13, whose PRs merged: #2576.

## E2-10: A link with a nonsense version is reported as made by a newer version, with advice to update

**Severity:** nit · **State:** accepted · **PRs:** #2378, #2406

**Where:** app/lib/src/export/dance_code.dart:308-310; app/lib/src/data/dance_link_intake.dart:65

Any version segment other than exactly "1" is unknownVersion, which the user is told means "made by a newer version of Caller's Compendium. Update the app to open it." That includes ccdance://0/..., ccdance://01/..., ccdance://+1/... and ccdance://zz/..., which no newer app would write.

**User impact:** A user with a current app and a mangled link is sent to look for an update that does not exist. Rare.

**Outcome:** Routed to S30, whose PRs merged: #2605, #2612.

## F-01: The 'data too old to open' screen tells the caller to install the older bridge release, which an Android phone refuses and an iPhone cannot get from the page the button opens

**Severity:** should-fix · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2283

**Where:** app/lib/src/widgets/app_bootstrap.dart:343-366 (_BelowFloorRecoveryScreen); app/lib/l10n/app_en.arb migrationBelowFloorBody, migrationBelowFloorGetBridge, migrationBelowFloorBackupSavedAt

The screen shown when the stored library is below the schema floor (kMinSupportedSchemaVersion = 40, so anyone still on v0.7.x, schema 39) says: "Your data can be recovered. Install {bridgeTag}, open the app once to let it update your data, then install this version again." #2283 made 'Get v0.10.0-beta' the filled primary button, opening <releases>/tag/v0.10.0-beta, and put the two resets under 'Start fresh instead'. The instruction is true on desktop only. On Android the bridge release is an older APK with a lower versionCode (release.yml builds with --build-number=$ANDROID_VERSION_CODE); Android's package installer refuses to install a lower versionCode over the installed app, so the only way to 'install v0.10.0-beta' is to uninstall first, and uninstalling erases the app's private storage, which is where the database is (getApplicationSupportDirectory, app/lib/src/data/app_database.dart:71-111) and also where 'Back up + reset' writes its snapshot (main.dart:2607-2609: <db dir>/backups). On iPhone and iPad the release page has no iOS download at all (release.yml:304-311: the .ipa goes to TestFlight and 'deliberately stages NOTHING under dist/'). The 'Backup saved to: <path>' line then shows a path inside private storage that a phone user cannot open.

**User impact:** An Android caller who skipped from v0.7.x follows the screen's primary, reassuring instruction and has to uninstall to do it, which deletes the whole library the screen said could be recovered. An iPhone caller reaches a dead end. Few people are likely to still be on v0.7.x, but for each of them this is total loss while being told the opposite.

**Outcome:** Routed to S15, whose PRs merged: #2579, #2584. Checked on 2026-12-01 for the maintainer's answer to question 73 (b), on an Android 17 emulator (Pixel 10 Pro AVD) with a debug build of `main` at 31429c4c and an old library at schema 20 to 34 (the screen named the v0.6.0-beta bridge, which only that range gets; the exact version was not read). The screen tells the caller the data is still on the device and not to uninstall, and offers no Get button. Its main action, "Share a copy of your data", opens the share sheet with the recovery copy, which was not sent anywhere. "Reset only" asks before it acts. Not checked: "Back up + reset" and its confirmation, the "How to update it on a computer" link, the round trip through a bridge release on a computer, iOS, and a schema-39 library, for which the screen names v0.10.0-beta.

## F-02: Six text-entry surfaces added after the typed-text PRs still throw typed text away on a stray tap, Esc or Back; the worst is "Add figures from text", which can hold a whole pasted or photographed dance

**Severity:** should-fix · **State:** accepted · **PRs:** #2219, #2236

**Where:** app/lib/src/widgets/figure_text_sheet.dart:80-93 (FigureTextSheet.show: showModalBottomSheet with a drag handle and no guard); app/lib/src/screens/settings/program_templates_screen.dart:162-229 (_TemplateNameDialog) and :1414-1560 (_SlotRuleDialog); app/lib/src/widgets/saved_search_actions.dart:479-488, 791-850 (_SavedSearchNameDialog); app/lib/src/screens/settings/calendar_settings_tiles.dart:96-113, 310-365 (_TextSettingDialog: the calendar address and other text settings); app/lib/src/screens/settings/event_rules_screen.dart:300-600 (EventRuleEditorScreen)

#2219 and #2236 wrapped every text-entry dialog in DirtyDialogGuard and the import and pairing screens in DiscardChangesGuard. Feature PRs merged afterwards added new ones without a guard: the 'Add figures from text' sheet (#2470, later extended by #2492 and #2495 to fill itself from a picture or the camera), a dismissible bottom sheet whose text box can hold every figure line of a dance; the template name and slot-rule dialogs (#2398), the saved-search name dialog (#2494) and the calendar settings text dialog (#2413), each a bare AlertDialog opened by showDialog (barrierDismissible defaults to true, no PopScope); and the event-rule editor, a full-screen editor with Save in the top bar but no DiscardChangesGuard. Nothing guards the rule: no test scans for it (grep 'DirtyDialogGuard' under app/test finds only behaviour tests of the guarded dialogs).

**User impact:** A caller who has pasted a dance's figures, typed them line by line, or had them read from a photo loses all of it to one tap above the sheet, a downward swipe, Esc or Back, with no prompt. On a phone the sheet sits under the thumb and the scrim is the strip above it. The five smaller surfaces lose a name, a label or a pasted calendar address the same way. The guide says this cannot happen.

**Outcome:** Routed to S7, whose PRs merged: #2577.

## F-03: A keyboard-only user needs about twenty Tab presses to reach Undo on a forty-row list, and the prompt only waits once focus is already inside it

**Severity:** minor · **State:** accepted · **PRs:** #2234, #2245

**Where:** app/lib/src/utils/undo_snack_bar.dart:28-31 (doc claim), :332-352 (_onFocusChanged); app/lib/src/widgets/app_shortcuts.dart:78-92 (no Undo shortcut)

The helper's doc says 'A keyboard, switch or slow-reading user reaching for Undo is never timed out mid-reach.' The hold starts only when keyboard focus is inside the snackbar. Getting focus there means tabbing through everything between the control that deleted and the snackbar; there is no shortcut for the prompt (Ctrl/Cmd-Z exists only inside the dance editor, dance_editor_screen.dart:1064-1083). #2234 also removed the always-on confirmation from venue, custom-field, shorthand, dialect, custom-theme, snippet and matrix-column deletes, so for a keyboard user those now rest on an Undo they may not reach in 10 seconds (or 2 or 5).

**User impact:** With the default 10 seconds, a keyboard or switch user who deletes the wrong venue, dialect or theme on a long list usually cannot get to Undo before it goes; nothing else in the app brings those back. 'Until I close it' in Settings avoids it, but only for someone who already knows.

**Outcome:** Routed to S29, whose PRs merged: #2608.

## F-04: A second delete replaces the first delete's Undo, and for everything except dances and programs that first item is then gone for good

**Severity:** minor · **State:** accepted · **PRs:** #2234

**Where:** app/lib/src/utils/undo_snack_bar.dart:76 (messenger.clearSnackBars()); app/lib/src/screens/venue_manager_screen.dart (class doc: "once the Undo prompt has gone nothing in the app brings one back"); app/lib/src/screens/recently_deleted_screen.dart:113-131 (dances and programs only)

showUndoSnackBar clears the queue before showing, so prompts replace each other. Before #2234, venues, custom fields, shorthands, dialects, custom themes, walkthrough snippets and matrix columns asked 'Delete?' every time. They now delete on one tap with 'Confirm before delete' off (the default) and rely on the prompt. Deleting two in a row, or doing anything else that shows an Undo prompt, drops the first Undo. Only dances and programs appear in Recently deleted; venues and custom fields are tombstoned rows with no screen that restores them, and the settings-backed items (dialects, themes, shorthands, snippets, columns, and the later templates, event rules and saved searches) are removed from the settings value outright.

**User impact:** Tidying a list by deleting several venues or dialects in a row leaves Undo for the last one only; a mis-tap among the earlier ones is permanent, where before this release each delete asked first. A dialect or custom theme can represent real work.

**Outcome:** Fixed in #2629 (S34), on the maintainer's answer to question 71 ("Fix all of them now."), and its follow-ups in #2677 (S40), which the maintainer asked for in chat on 2026-12-03: a prompt in a split view's pane is offered again in the messenger above when the pane goes; a prompt offered again gives way to a message (not another Undo prompt) shown while it is at the front of the queue and has not yet come in, though not to one shown while it still waits behind another snackbar; and library renames and merges (the dance editor's author merge among them) are carried like deletes, under a line that now reads "Undo also reverses 1 earlier change." On 2026-12-09 the maintainer chose to fix that last case too (question 83), and #2822 did: a prompt offered again that has not come in is checked again each time a snackbar joins the queue or another reaches its front, so a message shown while it still waited behind another snackbar now goes first as well. As in #2677, it gives way only to a snackbar that is not an Undo prompt; without that, two prompts offered again would give way to each other for ever. Two further conditions were the implementer's choices, which the maintainer approved on 2026-12-10 (question 90, though the question stated only half of the first). First, that snackbar must close by itself, and nothing ahead of it may wait for the user to close it (a message that persists, or an Undo prompt with no time limit, unless that prompt was itself offered again and gives way in turn): before, the prompt gave way to any snackbar that was not an Undo prompt, so a message with an action, such as the startup calendar message's Review, which stays until it is closed, could hold the Undo as long, and a message behind such a one gained nothing. Second, a prompt with a time limit stays if any snackbar behind it waits for the user (one that persists, or an Undo prompt with no time limit), since it would be offered again behind that one; a prompt with no time limit, as under a screen reader, waits for the user anyway and still gives way. A prompt that gives way is offered again at the back of the queue, behind every snackbar then waiting, because the messenger's queue cannot be reordered; a steady run of messages therefore keeps putting it off until they stop. On the implementer's initiative, which question 90 also approved, #2822 also keeps a prompt the user closed, or that timed out, from being offered again, or carried into another prompt, when the app shows a message or another prompt, hides it again, clears the queue or takes its messenger away while it goes out: the prompt goes by the reason it was first closed for.

## F-05: The Event rules manager (Experimental) uses none of the shared patterns: its New rule button does not fold on a landscape phone, its empty state is a bare line, and its failures are silent

**Severity:** nit · **State:** accepted · **PRs:** #2268, #2246, #2283

**Where:** app/lib/src/screens/settings/event_rules_screen.dart:122-141 (FloatingActionButton.extended, bare Text empty state), :75-79 and :103-119 (errors only logged)

#2268: 'every labelled floating button folds to its icon' in a short window, through adaptiveExtendedFab, 'the single extended floating button for all nine call sites'. #2246: empty states and load errors use EmptyState and LoadErrorView. #2283: one shape for errors. The event-rules manager, added later, floats a raw FloatingActionButton.extended (the only one in app/lib; `grep -rn FloatingActionButton lib/src` shows it beside adaptive_fab.dart), shows its empty state as a plain Text in a Padding, keeps the spinner forever if the rules watch errors (onError only logs), and logs a failed delete or reorder without telling the user. test/screens/floating_button_role_test.dart passes because it checks only the icon and that the file uses AppSpacing.fabClearance, not that the button folds.

**User impact:** Only with Settings > Experimental > Event rules on. On a landscape phone the wide 'New rule…' pill covers part of the short list; an empty list reads as a stray sentence; a failed read looks like loading forever.

**Outcome:** Routed to S29, whose PRs merged: #2608.

## F-06: The test that pins destructive confirmations is a fixed list of ten buttons, so confirmations added later are unchecked; two later ones do not follow the rule

**Severity:** nit · **State:** accepted · **PRs:** #2234

**Where:** app/test/theme/destructive_confirm_scan_test.dart:12-47; app/lib/src/widgets/saved_search_actions.dart:452-476; app/lib/src/screens/settings/suggestion_settings_screen.dart:246-260

#2234: 'Destructive style everywhere', guarded by 'a source-scan test (test/theme/destructive_confirm_scan_test.dart) [that] walks delimiters to pin each confirm button's style and label.' The test looks up ten named ValueKeys; it does not discover confirmations. Two added since: (a) the 'saved search can't be read' dialog confirms Delete with a plain TextButton (key saved-search-unreadable-delete); (b) Suggestions > 'Reset to defaults' discards the caller's choices at once, with a 'reset' snackbar and neither a confirmation nor Undo, where calling-card Reset and the dialect editor's Restore defaults ask with a destructive button.

**User impact:** Cosmetic today (one plain Delete button, one unconfirmed reset of a handful of toggles), but the guard cannot stop the next unstyled or unconfirmed destructive action.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## F-07: On phones and tablets a select-only drop-down now gives assistive technology no tap action, only "expand"; whether TalkBack, VoiceOver, Switch Access and Voice Control can still open it has never been checked on a device

**Severity:** should-fix · **State:** plausible · **PRs:** #2292, #2309

**Where:** app/lib/src/widgets/app_dropdown_field.dart:602-651 (DropdownMenu with selectOnly: !filterable; on touch the field node cannot take focus and the arrow is not a separate node)

Every drop-down in the app (61 AppDropdownField call sites, including all the Settings rows and the dance editor's Type, Formation and Progression) moved from DropdownButton / DropdownButtonFormField to DropdownMenu. The old widgets were buttons whose semantics node carried a tap action (Flutter's DropdownButton; not probed here). On Android and iOS a select-only AppDropdownField is one semantics node with the actions focus and expand and no tap. A screen reader's activate gesture, Switch Access and Voice Control work through the platform's click or activate action, which Flutter maps to the tap action. #2309 says this itself: 'Not checked on a device: a select-only field's semantics node offers expand rather than tap ... A device check with TalkBack and VoiceOver is the only real check', and notes labeledTapTargetGuideline cannot see these fields. That check has not been done.

**User impact:** If any of these tools cannot activate the node, a blind or switch user cannot change any select-only drop-down on a phone or tablet: language, date format, dance type, formation, program status and the rest. The same migration already lost mouse clicks once (#2315) for a reason its tests did not model.

**Outcome:** Not fixed: #2581 (S16) fixed the sibling TESTS-06 and showed the tap action cannot be added from outside Flutter's DropdownMenu. The maintainer filed it upstream as flutter/flutter#197952 (questions 40 and 52), and issue #2603 tracks it (question 53). Checked on 2026-12-01 for the maintainer's answer to question 73 (b), on the iPad Air 11-inch simulator (iOS 26.5 runtime) with a debug build of `main` at 31429c4c: Accessibility Inspector lists **Activate** on the Settings ▸ General ▸ Undo prompt drop-down, and performing it opens the list, though the field's semantics still offer no tap action (probably iOS simulating a touch; not confirmed). No assistive tool was run, so whether VoiceOver, Voice Control and Switch Control on iOS, or TalkBack, Switch Access and Voice Access on Android, can open it is still unchecked. #2603 has these results. Also seen in the Inspector, not judged: the drop-down's own label is empty (its title reads "10 seconds, Button, Collapsed"), so its name, "Undo prompt", is only in the separate text element before it. On 2026-12-09 the maintainer left the device checks to beta testers (question 86), and they are not listed in the release notes.

## F-08: The new launch screens have never been drawn on any device; three things may look wrong when they are

**Severity:** minor · **State:** plausible · **PRs:** #2220

**Where:** app/ios/Runner/Base.lproj/LaunchScreen.storyboard; app/ios/Runner/Assets.xcassets/LaunchBackground.colorset, LaunchImage.imageset; app/android/app/src/main/res/values*/styles.xml, drawable*/launch_background.xml; app/macos/Runner/MainFlutterWindow.swift:32-42

#2220 says of itself that the iOS storyboard, both Android launch paths and the macOS window colour 'could not be rendered in this environment and still need checking on a device or Mac'. Nothing since records that check. What I could verify by reading is consistent: iOS images are 120/240/360 px with dark variants and the storyboard's named colour has light and dark values; Android has light and night marks at five densities (120 to 480 px), values/colors.xml and values-night/colors.xml carry #F4F6FA and #121A24, values-v31 and values-night-v31 both set windowSplashScreenBackground to #1E2A38, and the manifest uses LaunchTheme and NormalTheme. Three suspicions need a device: (a) iOS keeps a cached snapshot of an app's launch screen across updates, so people updating from v0.10.0-beta may keep seeing the old blank white screen until the device restarts or the app is reinstalled; (b) every launch surface follows the OS light/dark setting, not the app's theme (the PR lists this as deferred), so a caller with a dark app theme on a light OS, or High contrast, sees a pale flash before the first frame, and on Android NormalTheme's window background (the same colour) can show at the edges while the window resizes or the keyboard opens; (c) macOS: the Flutter view's background is now .clear over an appearance-dependent window colour, which is what shows in the strip exposed while a window is dragged larger before Flutter repaints: light on a light OS even when the app theme is dark (it was black before).

**User impact:** Cosmetic, but it is the first thing every user sees after updating, and the PR's aim was to remove exactly these flashes.

**Outcome:** Device check after the release: question 5, with the maintainer's note that real-device tests come after the release. On 2026-12-09 the maintainer left it to beta testers (question 86), and it is not listed in the release notes.

## F-09: "Your caller's box, in the palm of your hand" is described as referring to no other project, but The Caller's Box is the third-party archive the app imports from

**Severity:** nit · **State:** rejected · **PRs:** #2226

**Where:** app/lib/l10n/app_en.arb:2362 (settingsAboutTagline); packaging/linux/org.callerscompendium.compendiumApp.desktop:6; docs/user/glossary.md:51-55; README.md:159

PR #2226 records the maintainer's choice of tagline with the reasoning: '"The caller's box" is a colloquialism among callers, not a trademark or a reference to another project.' In this repository 'The Caller's Box' is a named third-party project: the user guide's glossary defines it as 'A community archive of contra dances (by Chris Page and Michael Dyck) that the app can import from', README.md:159 links to it, and the import code allow-lists its host. So the app's one tagline, shown on About and as the Linux launcher comment, can be read as naming a project the app is not.

**User impact:** An English-speaking caller who knows The Caller's Box can read the tagline as 'this is The Caller's Box on your phone', an affiliation the project does not have. A wording and courtesy question for the maintainer, who chose the tagline; what is inaccurate is the PR's stated premise.

**Outcome:** Maintainer (decision sheet, question 24): keep the tagline; a caller's box is a colloquialism that The Caller's Box itself riffs on, not an original product name.

## F-10: Two documents still describe what later PRs in this area changed: where a custom theme is created, and which deletes "Confirm before delete" covers

**Severity:** nit · **State:** accepted · **PRs:** #2235, #2310, #2234

**Where:** docs/design/ux.md:595-597; docs/user/accessibility.md:254-258; docs/user/settings.md:67-71

(1) ux.md, written by #2235: 'a list inside a settings section (dialects, custom themes, the compound shorthands section) creates with an inline button.' #2310 moved custom themes to the Theme screen, where they are created from the floating '+ Custom theme' button (docs/user/settings.md:517 says so; theme_screen.dart:263). #2310 updated ux-modernization.md but not this line. (2) The user guide lists what Confirm before delete covers: 'a venue, custom field, tag, author, source, shorthand, dialect, custom theme, walkthrough snippet or matrix column'. Program templates, saved searches and event rules, added since, also go through confirmDeleteIfEnabled and are not listed.

**User impact:** Readers of the design doc get the old rule; the user guide under-describes a setting. No behaviour is wrong.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## F-11: The colour dialog applies "-12345" and "+12345" as colours instead of rejecting them

**Severity:** nit · **State:** rejected · **PRs:** #2252

**Where:** app/lib/src/widgets/color_edit_dialog.dart:77-81 (_parseHex), :101-108 (_apply)

#2252: 'Colour dialog Apply uses the typed hex (validated); invalid text keeps the dialog open with an error.' _parseHex strips '#', requires six characters and calls int.tryParse(cleaned, radix: 16), which accepts a leading sign. '-12345' parses to -74565 and Apply returns Color(0xFF000000 | -74565), which is #FEDCBB; '+12345' becomes #012345.

**User impact:** A mistyped value is applied as an unrelated colour with no error. Rare.

**Outcome:** Rejected by the panel: Read color_edit_dialog.dart:145-148: the hex field has FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F#]')) and a 7-character limit, which also filters pasted text, so '-' and '+' cannot be entered. The parse quirk in _parseHex (int.tryParse accepts a sign) is real in isolation, but no caller can feed it a sign.

## F-12: Once any letter key event is seen on a phone or tablet, the app assumes a hardware keyboard for the rest of the session

**Severity:** nit · **State:** accepted · **PRs:** #2268, #2319

**Where:** app/lib/src/widgets/hardware_keyboard_presence.dart (_keyPressed is set once and never cleared); app/lib/src/screens/theme_screen.dart (search autofocus follows it)

HardwareKeyboardPresence sets a static flag on the first Tab, modifier or A-Z key-down event and never resets it. Two things follow it: the rail's Ctrl/Cmd-K hint (#2268) and the Theme screen's search box taking focus when the screen opens (#2319). After a Bluetooth or Smart keyboard is disconnected, or if an on-screen keyboard delivers a letter as a key event (the PR's reasoning is that soft keyboards send only Backspace, Enter, arrows and digits that way, which holds for the common ones but is not guaranteed), every later visit to Theme focuses the search box and raises the on-screen keyboard over the gallery, which is what #2319 set out to avoid on phones.

**User impact:** Minor annoyance on tablets used with a detachable keyboard; none on phones unless an on-screen keyboard sends letter key events.

**Outcome:** Fixed in #2627 (S35), on the maintainer's answer to question 71 ("Fix all of them now.").

## GAPC-01: Importing a Caller's Companion .USR file again erases the pay, Perform dialect, event rules and calendar link of every program it matches

**Severity:** should-fix · **State:** accepted · **PRs:** #2403

**Where:** packages/compendium_core/lib/src/imports/callers_companion_usr_import.dart:1657 (_rebuildProgramWithId), called at :589 and written at :618

A second import of a .USR file overwrites each program it imported before ('Re-import: overwrite the matched program in place'). The replacement is built field by field from the file's program plus a short list carried over from the stored one: the venue link, the archived state and, since #2403, the four times. Everything else a .USR file cannot express is left at its default and written: payMinorUnits and payCurrency, dialectName, eventRuleIds, calendarEventKey, calendarEventFingerprint, calendarWrittenAt and calendarFlag. #2403 added the times to this function with the comment 'a .USR file has no times, so a re-import must not erase the ones the caller added here'; the same holds for the others. Pay and dialect were already lost this way at v0.10.0-beta (the tag's function has neither); the rules and the four calendar fields are new in this release and were never added.

**User impact:** A caller who keeps using Caller's Companion and re-imports the library to pick up new dances loses, on every program that came from it, the pay they recorded, the dialect chosen for Perform, the event rules attached, and the link to the calendar event (so a later calendar import or export no longer recognises the program). Nothing on screen says so; the import's own Undo restores it, but only if the caller notices before leaving. Likely for exactly the callers this release's .USR work is aimed at.

**Outcome:** Fixed in PR #2561 (merged as 9be9aef0).

## GAPC-02: Re-importing an English dance's choreography from a contra source removes its Barnes reference and Starts-improper flag, though the guide says the rest of the dance is kept

**Severity:** minor · **State:** accepted · **PRs:** #2284, #2291

**Where:** packages/compendium_core/lib/src/imports/dance_choreography_reimport.dart:65 (withReimportedChoreography, `form: incomingFigures == null ? null : incoming.form`); packages/compendium_core/lib/src/model/dance.dart (the constructor clears barnesReference unless the form is ECD); app/lib/src/screens/dance_reimport_flow.dart:369

#2284 made a re-import take the incoming dance's form whenever it takes its figures. The Dance constructor keeps a Barnes reference only for an English dance, so `existing.copyWith(form: contra)` silently drops the one the caller typed, along with the improper flag. On the dance page (Re-import choreography) there is no notice at all: the flow shows a preview of the incoming dance and an Import button. #2284's body lists under Deferred that 'the re-import warning and the detail screen's confirmation don't say the dance form can change'; #2291 added the words to the three import-review strings only. docs/user/imports.md:1185-1189 says the refresh 'makes it a contra dance' and then 'This keeps your title, notes, rating, tags, links, custom fields, authors, citations, and other saved metadata', and :1101 says 'Everything else on the dance is yours and stays as it is'.

**User impact:** A caller who refreshes an English dance from The Caller's Box, ContraDB, an older JSON export, or a .USR file answered 'No, read their types' finds the dance filed as a contra with its Barnes reference gone. Changing the form back does not bring the reference back. Uncommon, and limited to English dances that carry a reference.

**Outcome:** Routed to S24, S31, whose PRs merged: #2597, #2600, #2613, #2614, #2617.

## GAPC-03: Undoing Mark all performed after another edit turns a deleted-dance slot into an ordinary note

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2515

**Where:** app/lib/src/screens/program_editor_screen.dart:1929-1960 (_mergeUndoSlot)

_mergeUndoSlot rebuilds each slot with the ProgramSlot constructor and passes every field except isPurgedDance, so the rebuilt slot takes the constructor default, false. A slot that keeps the title of a permanently deleted dance (isPurgedDance true), or a legacy text slot whose marker is null, comes out as false. #2515 added placeholderSearchId to this same list and left the omission in place; the function is the same at v0.10.0-beta. The sibling merge in program_slot_rebase.dart (_mergeFields, line 242) does carry isPurgedDance.

**User impact:** In a program that holds a slot for a dance since deleted for good: tap Mark all performed, change anything, tap Undo. That slot stops being shown as a deleted dance and is saved as a plain note. Rare, and nothing but the marker is lost.

**Outcome:** Fixed in #2629 (S34), on the maintainer's answer to question 71 ("Fix all of them now.").

## GAPC-04: In an English dance, a typed line with a bar range and then a bare count ('1-4 8 circle left') drops the count without a trace

**Severity:** nit · **State:** accepted · **PRs:** #2284

**Where:** packages/compendium_core/lib/src/imports/ecd_bars.dart (ecdRestStatesBeats, _statedBeats); packages/compendium_core/lib/src/imports/free_text_entry.dart (the bar-range branch of parseFreeTextFigureEntry)

The rule #2284 states is that the bars are the count and 'a line that also gives a count in beats is kept as written'. ecdRestStatesBeats recognises a bracketed count and 'N beats', but not a bare leading number, which free-text entry otherwise reads as a count ('8 circle left' is a circle of 8 beats). So the rest '8 circle left' is read as a circle with 8 beats and the bars then overwrite the 8.

**User impact:** A disagreement between a typed count and the bar range is hidden instead of kept visible. The spelling is unusual; no figure is mis-read.

**Outcome:** Routed to S24, whose PRs merged: #2597, #2600.

## GAPE-01: In a combination made for English, no parameter can fill a figure's Who, and the editor's reason reads "its kind is dancers; this setting's is dancers"

**Severity:** minor · **State:** accepted · **PRs:** #2308, #2442, #2278

**Where:** packages/compendium_core/lib/src/taxonomy/compound_definition.dart:495-506 (kind check); packages/compendium_core/lib/src/taxonomy/ecd_taxonomy.dart:97-102 (`who` is ParamKind.dancerList); app/lib/src/screens/glossary/compound_editor_screen.dart:35-49 (compoundParamKinds has no dancerList) and :846-851 (the reason); app/lib/src/screens/glossary/custom_figure_detail.dart:31-32 (one label for both kinds)

An English movement's Who is a list of dancers (dancerList). A combination's parameter can only be a group (dancerSet) or a pair (dancerPair), and a parameter may fill a setting only of its own kind. So in a combination made for English, who dances can never come from a parameter: 48 of the 52 shipped English movements have a Who, all of them a list. The combination editor lists the parameter under the figure's Who as unavailable, with a reason that names the same kind twice, because dancerSet and dancerList share one label. PR #2278 solved the same mismatch for a figure of your own (a copied English movement's list becomes a group); nothing does so for a combination. PR #2442's body says a parameter that fills a slot 'takes that slot's own groups ... so an English combination already worked'; that holds only for the 25 `whom` settings and four other group settings, not for Who.

**User impact:** A caller who turns on Custom Figures and builds an English combination such as 'set and turn single' cannot let each use say who dances: the Who is whatever was typed into the combination, so one combination is needed per group of dancers. The reason shown does not help them see why. Custom Figures is an opt-in feature, so few callers meet this, but every one who builds an English combination does.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## GAPE-02: Under an English dance's figures the running Total, and Over by or Under by, are still in beats, as are a combination's counts

**Severity:** minor · **State:** accepted · **PRs:** #2269, #2300, #2308

**Where:** app/lib/src/widgets/figure_list_editor.dart:5366-5430 (_BeatSummary: danceEditorBeatTotal, danceEditorOverByBeats, danceEditorUnderByBeats) and :2988-2994 (danceEditorCompoundExpandsTo); app/lib/src/screens/glossary/compound_editor_screen.dart:1535 (FigureListEditor with no BarTimingScope); app/lib/src/screens/glossary/custom_figure_detail.dart:790 (glossaryCustomExpandsTo)

PR #2269 made an English dance's editor show and take each figure's count in bars, and PR #2300 put its warnings in bars. The line under the figure list was not changed: it reads the total and the phrase structure's total in beats, and 'Over by' or 'Under by' in beats, directly above a Warnings card that states the same mismatch in bars. A combination placed in an English dance says 'Becomes N figures (M beats) when the dance is saved' while its row says bars. The combination editor and the Glossary's 'Expands to (N beats)' line time an English combination's figures in beats too, since neither is under a bar timing. PR #2269 lists what it left in beats (the validation card, the calling card, search, the screen-reader summary); these lines are not on that list, and no later PR in the area mentions them.

**User impact:** An English caller enters 4-bar figures and reads 'Total: 16 / 64 beats, Under by 48 beats' beneath them, then 'The figures total 8 bars; the phrase structure expects 32 bars' in Warnings. In 3/2 the two differ by a factor of three. Nothing is stored wrongly; the caller has to convert in their head to use the one line meant as a running check. Every English dance edited shows it.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## GAPE-03: An English sequence's Bars for all takes 0, which saves a sequence of no length with no warning; the same field for a square dance refuses 0

**Severity:** minor · **State:** accepted · **PRs:** #2269

**Where:** app/lib/src/widgets/figure_list_editor.dart:3207-3226 (BarsField for an English span with no minimum; BeatsField for a square's with minBeats: 1); app/lib/src/widgets/bar_timing.dart:258-290 (BarsField.onChanged accepts 0 half bars)

The span field of an English sequence is a BarsField with no lower bound, so '0' is reported as a span of 0 beats. With its steps left without bars of their own, the sequence saves with a count of 0 and untimed steps, and neither the sequence's own check nor the dance's warnings say anything (sequenceSpanIssue returns null when no step is timed). The square dance's version of the same field, added later, sets minBeats: 1, and its doc comment gives the reason: 'a count of 0 would leave its untimed steps no time' (bar_timing.dart:324-325). The English field was not given the same floor.

**User impact:** A caller who types 0, or clears a digit while retyping the span, can save a sequence that takes no time: its figures then add nothing to the total and the figures after it are labeled as if it were not there. It needs an odd entry, so it is unlikely, and retyping the span repairs it.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## GAPE-04: A Barnes reference that names a tune is reworded on the dance page and the Perform card: "Ladies of London" shows as "Robins of London"

**Severity:** minor · **State:** accepted · **PRs:** #2384, #2370

**Where:** app/lib/src/screens/dance_detail_screen.dart:1567-1579 (Barnes books section) and :1186-1202 (title and other titles shown as typed); app/lib/src/screens/perform_card.dart:1044-1058; app/lib/src/search/facet_labels.dart:109 (meterAndKeyLabel's render); packages/compendium_core/lib/src/export/dance_card_fields.dart:124-141 (printed cards, from a later PR, the same rule)

PR #2370 passes the meter and key, and PR #2384 the Barnes reference, through the free-text renderer with discouraged-term conversion, as a dance's hook and notes are. That setting ('Auto-convert all discouraged terms') is on by default. For a hook that is the point. A Barnes reference is a pointer to a printed book, and callers also write the tune's name in it; the conversion then rewrites the name. The dance's own title and its other titles, a few lines above on the same page, are shown as typed, so a dance titled 'Ladies of London' keeps its title and loses it in the reference. The editor stores and shows the field as typed (dance_editor_controller.dart:1863 trims it and nothing else), so the caller does not see the change where they typed it. PR #2384 lists the conversion as an acceptance criterion ('Gypsy p. 4 reads Shoulder round p. 4') and does not say who decided it.

**User impact:** Only a reference that holds a tune or book name containing a discouraged term is affected ('Ladies', 'Gypsy'); the book-and-page form the guide suggests is not. Where it happens the caller reads a tune name on stage that no book prints, and the printed card says the same. Rare, and nothing stored changes.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610. In the dance editor, the Barnes field became plain in #2614 (S31), on the maintainer's answer to question 60 (a), and the Title and Other titles fields in #2637 (S31), on question 65 (a).

## GAPE-05: No test covers the dance list handing each form's dialect to the Advanced search; only the program builder's picker is guarded

**Severity:** nit · **State:** accepted · **PRs:** #2458

**Where:** app/lib/src/screens/dance_list_screen.dart:3785 (`dialects: ActiveDialectScope.maybeOf(context)`)

PR #2458 names a figure of your own in its form's dialect in the Advanced search of both the dance list and the program builder's picker. The picker's call site has a test; the dance list's has none. The PR body says so: 'If that line were deleted, the dance list's advanced search would silently go back to contra's dialect for your figures, and nothing would fail.' That is still true on the baseline.

**User impact:** None for users today. A later edit that drops or mistypes that argument would return the Collection's own Advanced search, the surface most callers use, to contra's dialect for English figures of their own, with a green build.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## GAPF-01: Saving a dance whose Title is empty (or whose phrase structure does not parse) says only "Couldn't save the dance... Try again" when that field has scrolled out of the form, and trying again never works

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2491, #2235

**Where:** app/lib/src/screens/dance_editor_screen.dart:473 (validate), :481 (hasInvalidFieldUnder), :544 (buildDance), :577 (generic SnackBar); app/lib/src/screens/dance_editor/dance_editor_form.dart:459 (lazy ListView), :1154-1156 (doc claim)

The dance form is a lazy ListView. Title and the setup panel (which holds the phrase-structure field) are its first item, and an unfocused item more than about 250 px above the viewport is disposed, which unregisters its FormFields from the Form. Save runs `_formKey.currentState.validate()`, which then has no Title or phrase field to ask, so it returns true; #2491's `hasInvalidFieldUnder(_formKey, 'setup-tile')` finds nothing either, because the tile is not in the tree. The save then throws inside its try block (for the phrase text the log shows the FormatException from `PhraseStructure.parse`), and the catch shows the generic save-failed SnackBar. Nothing scrolls to the field and no field shows its own message. The doc on `_buildSetup` says of the panel 'Its fields stay mounted while it is folded, so their validators still run on save, which opens it to show an error': that holds only while the list still has the panel's item built. The behaviour is older than this release (the form was already a lazy list with these two validators at v0.10.0-beta); #2491 added a save-time path that is meant to surface exactly these errors and cannot see them here, and #2235 put Save in the top bar where it is the natural thing to press from the bottom of the figures.

**User impact:** A caller who starts a new dance on a phone by entering figures first (the flow this release encourages by sending Title's Next to the figures and folding the setup panel), then presses the check mark while looking at the last figure, is told the save failed and to try again. It fails the same way every time, with no hint that the title is missing. Nothing is lost (the draft is kept), but it reads as a broken app at the moment of saving. The same happens to anyone who leaves an unparseable phrase structure at the top and saves from further down. Likely for new dances on phones; the form is already taller than the screen with the default template.

**Outcome:** Routed to S27, whose PRs merged: #2601, #2610.

## GAPF-02: In Perform's stage mode the keyboard focus ring is drawn in the app theme's colour, so with a light theme it is faint on the dark stage, and with a light custom theme it can be invisible

**Severity:** minor · **State:** accepted · **PRs:** #2224, #2221

**Where:** app/lib/src/widgets/focus_ring_layer.dart:158 (`AppThemeExtension.of(context)` from the layer's own context) and :17-19 (the contrast claim); app/lib/main.dart:3456 (one layer above every route); app/lib/src/screens/perform_card.dart:730 (PerformStageTheme = AppTheme.highContrast); perform_dance_screen.dart:115 and perform_program_screen.dart:475 (`_stageMode = true` by default)

#2224 draws one focus ring for the whole app from a layer above the Navigator, coloured with the app theme's `focusRing` (the scheme's primary; #FFD54A only when the app theme itself is High contrast). Perform's stage mode, on by default, re-themes its own route in AppTheme.highContrast, and since #2221 its exit dialog and its metronome, jump and adjust sheets too. The ring over those is still the app theme's primary. A light theme's primary is tuned to read on a light canvas, so on the stage's near-black surfaces it is at or below the 3:1 that the layer's doc comment and palette_contrast_test.dart promise ('its contrast is the ring colour against the surface tiers ... 3:1 for every scheme'); that test only pairs each theme's ring with the same theme's surfaces.

**User impact:** A caller who uses a keyboard in Perform (Tab to the toolbar, the exit dialog's buttons, the adjust sheet) with a light app theme and the default stage mode gets a focus ring that is hard to see on seven bundled themes and effectively absent on a light custom theme with a dark accent. The page itself and pedal navigation are unaffected. Narrow audience, but it is the one screen meant to be read across a room, and the release's accessibility notes rest on the ring being visible everywhere.

**Outcome:** Routed to S29, whose PRs merged: #2608.

## GAPF-03: The release notes will announce 'a Retry button everywhere', a label the same release renamed to 'Try again'

**Severity:** nit · **State:** duplicate · **PRs:** #2246, #2283

**Where:** changelog.d/shared-state-widgets.json:7; app/lib/src/widgets/load_error_view.dart (button text `l10n.commonTryAgain`); docs/user/style-guide.md:175

#2246's changelog fragment says: 'When a screen can't load, it now shows the same message with a Retry button everywhere'. #2283, later in the same release, renamed that button to 'Try again' in every locale, removed the `commonRetry` string, and recorded in the style guide that 'Retry' was rejected. The fragment was not updated, so the compiled notes will name a button the app does not have.

**User impact:** Two lines of the same release notes contradict each other; a reader looking for 'Retry' finds 'Try again'. Cosmetic.

**Outcome:** Merged into DOCS-02 before the panel; judged with it.

## H-01: Tagging main as it stands fails the release workflow's first job: the release notes have no taxonomy 39 -> 40 line, and nothing checks for one before the tag is pushed

**Severity:** should-fix · **State:** accepted · **PRs:** #2274, #2293

**Where:** tools/ci/check_changelog_promoted.py:311 (_taxonomy_errors); .github/workflows/release.yml:250; changelog.d/770-contra-cast.json

contraTaxonomyVersion is 39 at v0.10.0-beta and 40 on the baseline. The tag-time gate requires the release's Data / Migrations section to contain a line with the word 'taxonomy' and a range ending at 40. None of the 156 pending fragments has one: the PR that made the bump (#2274) recorded v40 only in a `core` entry, and the ten pending `data_migrations` entries are about schema v42, backups and the 0.7.0 retirement. The gate that checks this runs only in release.yml's `meta` job, after a tag exists. PR CI runs the gate's unit tests, not the gate.

**User impact:** Certain unless a line is added: the release-preparation PR is green and merges, the tag is pushed, and 'Resolve release metadata' fails before anything builds. The tag has to be deleted, a second PR has to add the line (the compiler then merges it into the existing section), and the tag pushed again. It fails closed, so no user is affected; the cost is a release-day round trip of the kind this audit is meant to prevent.

**Outcome:** Fixed in PR #2560 (merged as 031eef32): the release-note line. The pre-tag guard against a missing taxonomy line is #2575 (S12, question 32).

## H-02: The compiled release notes do not tell users that the first launch rebuilds the search index, and the schema lines read in the wrong order

**Severity:** minor · **State:** duplicate · **PRs:** #2250, #2385, #2293

**Where:** packages/compendium_core/lib/src/storage/repositories/repositories.dart:2654-2699; tools/ci/check_changelog_promoted.py:275-298; docs/dev/releasing.md:265-276

Two one-time passes are new since the tag: `__ecd_taxonomy_canonical_rebuild_done__` (#2250) and `__square_taxonomy_canonical_rebuild_done__` (#2385). On the first launch after upgrading, each upgrading library gets one full `runDerivedRebuild` (the two share it), then the markers are written. No pending `app` entry mentions a rebuild, an index or the first launch. docs/dev/releasing.md says the notes must 'describe every one-time pass the release runs over stored figures or text: what it rewrites, and whether it changes the user's data or only the search index'. The gate for this (`_repair_marker_errors`) only requires a non-empty Data / Migrations section, which the unrelated schema entries already satisfy, so it passes. Separately, the compiler orders entries by fragment file name, so four lines that begin 'The database's move to schema v42 also...' or 'The same schema v42 step also...' come before the line that introduces the move ('The database moves from schema v41 → 42 ...', from program-archive.json, eighth of ten).

**User impact:** Every upgrading user: a one-time wait on first launch that the notes do not mention, in a release whose notes otherwise say 'Nothing in your library changes' four times. The ordering is cosmetic but reads as if a line were missing.

**Outcome:** Merged into DOCS-01 before the panel; judged with it.

## H-03: The release dry run cannot pass: its iOS leg stops on a shell error before building anything, so main's iOS release build has not been exercised since the last tag

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta`

**Where:** .github/workflows/release.yml:987 and :1037-1043; tools/release/test_release_workflow_recovery.py:292-295

The 'Build signed iOS .ipa (App Store archive)' step runs under `set -euo pipefail` and expands `"${codename_define[@]}"`. On an input-free `workflow_dispatch` (the documented dry run) the codename is empty, so the array is empty, and the macOS runner's /bin/bash treats an empty array under `set -u` as an unbound variable. The step exits before `flutter build ios`. A real tag carries a codename, so the array is not empty and the step ran on v0.10.0-beta. The same lines exist in five other build steps (Linux, macOS, Android APK, Android AAB, Windows); none of those sets `-u`, and they passed.

**User impact:** The maintainer has dispatched four dry runs since the tag and none can go green. The archive-and-export path for iOS (manual signing, two provisioning profiles, the share extension stamp) will first run against the new native code on the real tag; if it fails there the build job fails, no draft is created, and the tag has to be fixed and pushed again. CI's PR build does cover `flutter build ios --release --no-codesign`, so a plain compile error would have been seen; the archive, export and upload steps are what is unproven.

**Outcome:** Routed to S12, whose PRs merged: #2571, #2572, #2573, #2575.

## H-04: Nothing on main records that the next release is 0.11.0: the app still calls itself 0.10.0, and every gate would accept a stable v0.10.0 tag cut from main

**Severity:** minor · **State:** accepted · **PRs:** #2293, #2295

**Where:** app/pubspec.yaml:4; tools/ci/check_changelog_promoted.py:223-272; docs/user/backup-portability.md:173; changelog.d/program-archive.json

app/pubspec.yaml and kAppVersion are 0.10.0, the version of the last beta. User-facing text already assumes the next release is 0.11.0 (the user guide: 'needs version 0.11.0 or later ...: versions 0.5.2 to 0.10.0 refuse that'; two pending notes say the same; #2218 is titled '[0.11.0]'). The release docs say 'Derive the next tag from the existing tags. Do not assume the increment', and the cadence section says a stable tag follows a beta that has soaked 7 days, which v0.10.0-beta has. A session that derives `v0.10.0` from that is not stopped by tooling: the compiler merges all 304 pending app entries into the existing `## [0.10.0]` section, and the patch-release schema rule deliberately allows a `Z == 0` promotion to differ in schema. That tag would publish 204 unsoaked PRs, schema 42 and a raised floor to the stable channel for the first time, under notes that say 0.10.0 refuses the backups this build writes.

**User impact:** Only if the wrong tag is chosen, which is a human or agent decision; the maintainer may well have 0.11.0 firmly in mind. If it happened, the release would be mis-stamped and the published text about which versions refuse which backups would be false. Builds of main (including the dry-run artifacts) already identify as 0.10.0.

**Outcome:** Fixed in PR #2560 (merged as 031eef32).

## H-05: The doc line-citation check reports 0 stale citations while at least 8 of the 31 remaining ones point at unrelated code, one of which went stale after the ceiling was set to 0

**Severity:** nit · **State:** accepted · **PRs:** #2313, #2316

**Where:** tools/ci/check_doc_line_citations.py:111-124 (check_line); docs/design/add-to-program-sheet.md:155; docs/design/sync.md:4574; docs/design/tags-and-people.md:60,239; docs/adr/004-device-sync-and-athenaeum.md:850; docs/design/sync-spec.md:4969

The check calls a citation stale only when its line is blank, comment-only, past the end of the file, or its path does not resolve. A citation that has slid onto a different line of code passes. That is the ordinary way these go stale ('goes stale whenever lines are added above it', docs/dev/README.md), so the ratchet, exact at 0, stays green through it. #2316's body says so about the 42 it left ('did not individually verify the rest'); the PR title and the gate's name do not.

**User impact:** Readers and agents following a design doc to code land on the wrong lines, in documents the repository treats as verified by a gate. No effect on the app.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## H-06: The 'do not bump an unreleased version twice' gate does not watch the square taxonomy version, although the ledger gate does and the version is unreleased

**Severity:** minor · **State:** accepted · **PRs:** #2276, #2277, #2385

**Where:** tools/ci/check_version_bump_policy.py:64-69; tools/ci/check_version_history.py:77-83; CONTRIBUTING.md:92-99 and :135-136; .github/workflows/ci.yml:430-431; tools/ci/check_changelog_promoted.py:20-21

#2385 added `squareTaxonomyVersion` to the version-history gate (five ledgers) but not to the vNext policy gate (four constants) or to CONTRIBUTING.md's table ('Four version numbers'). The policy gate's own comment says adding a constant is the maintainer's call, and I found no record of that call for squares either way. The workflow comments that describe the ledger gate still name only 'the sync wire version and the ECD taxonomy version'. A third set exists at release time: check_changelog_promoted.py asks for notes only when the schema or the contra taxonomy moved, so a later ECD or square bump will owe no Data / Migrations line.

**User impact:** Small and soon moot: after the next tag square v1 is released and a bump is legitimate. Until then a square taxonomy change can take a second number unnoticed. The lasting part is that three gates and one contributor table each list a different set of versioned formats.

**Outcome:** Routed to S12, whose PRs merged: #2571, #2572, #2573, #2575.

## H-07: Once the release is tagged, a change written as 'add to the unreleased schema step' would edit a released schema version, and no gate can tell

**Severity:** minor · **State:** plausible · **PRs:** #2276

**Where:** CONTRIBUTING.md:177-205 ('Adding to an unreleased version'); tools/ci/check_schema_migration.py; tools/ci/check_version_bump_policy.py:127-128

While main is ahead of the last tag, CONTRIBUTING.md tells contributors to put new DDL inside the existing `if (from < 42)` step and regenerate the v42 dump, and it says none of the version gates notice because the constant does not move. The day v0.11.0-beta is tagged that same edit changes a schema version that users have: their databases are stamped 42, `onUpgrade` never re-runs the step, and the first query on the new column fails. CONTRIBUTING.md describes exactly this failure for development databases. Nothing marks the moment the instruction flips, and no check refuses an edit to a released version's step or dump.

**User impact:** Not a defect in this release. It is a trap for the first schema change after it: a branch started before the tag, or an author following the 'amend vNext' section from memory, would break every upgraded install without a red check. Likelihood low, consequence a launch-time failure for all users.

**Outcome:** Fixed in PR #2607 (S26), merged by the maintainer as 92d8cfde on 2026-11-29; the contributor-docs half is in #2598 (S26).

## H-08: The Claude review action bump changed the meaning of the tool allow-list the review workflow relies on, and the workflow and its docs were not updated

**Severity:** minor · **State:** accepted · **PRs:** #2241

**Where:** .github/workflows/claude-code-review.yml:413-416 and header :45-48; docs/dev/agents/code-review.md:238 and :261

The review job passes `--allowedTools "Read,Glob,Grep,Write,Bash(gh pr diff:*),Bash(gh api --method POST .../reviews:*)"` and no permission mode. The workflow header and code-review.md present that list as a hard boundary: '`gh issue view` is not allowed. Neither is `gh pr view`, which can print comments from any account', 'The review cannot run `gh pr view` or `gh issue view`', 'The job cannot run tests or scripts'. #2241 moved the action from 1.0.270 to 1.0.276. The upstream release notes quoted in that PR's body mark 1.0.273 as breaking: 'Sessions start in auto mode. A safety review now decides tool calls that no allow rule covers. Calls that used to be denied can run if the review passes, so `--allowedTools` is no longer a strict list. Workflows with a `prompt` can also edit workspace files without an allow rule. Opt out: ... `--permission-mode default` for workflows with a `prompt`.' The bump was merged by hand (Claude does not review a PR that changes its own workflow) with no change to `claude_args`.

**User impact:** The reason given in the workflow for excluding `gh pr view` and `gh issue view` is that text from any account must not reach a model that holds a token able to post the review that the merge gate reads. That is now enforced by the prompt and the action's own safety review, not by a deny-by-default list. No misuse observed; the documented guarantee is weaker than written. It does not affect the app or the release artifacts.

**Outcome:** Fixed in PR #2572 (S12), merged by the maintainer as e0b8993b: S12 confirmed from the action's source at the pinned commit that auto mode since v1.0.273 made --allowedTools not a boundary.

## H-09: The release-PR title check does not stop a merge, the documented auto-merge path never reads it, and correcting a wrong title probably leaves the merge script's CI gate red until a new push

**Severity:** nit · **State:** plausible · **PRs:** #2295, #2463

**Where:** .github/workflows/release-pr-title.yml:12-13 and :18; docs/dev/agents/merging.md:121-135; tools/ci/check_pr_review_gates.py:587-599; docs/dev/agents/incidents.md:368-390

Three things, the first two by design and stated in #2295. (1) 'Release PR title' is not a required status; the ruleset requires only `Merge gate`. (2) merging.md's path for a PR whose CI is still running is to clear `findings`, `review`, `threads` and `closes` and enable auto-merge; `ci`, the only gate that reads non-required checks, is left to GitHub, which waits for `Merge gate` alone. A release PR with a wrong title merges on that path, and a squash subject cannot be changed afterwards. (3) The workflow's remedy for a wrong title is to edit it (`edited` is among its triggers). An edit starts a new workflow run on the same head. By the repository's own #2222 incident, a new run is a new check suite and the old failed run stays in the check-runs listing that `gate_ci` reads, so `check_pr_review_gates.py ci` keeps failing. Re-running the failed job, the cure for the review workflow, would not help here if a re-run reuses the original event (as code-review.md says it does), because the title in that event is the old one. A new commit clears it, and then needs a new review round.

**User impact:** On the next release PR only if its title is wrong at some point. The correct form is easy to get right, and the last four release PRs did. If it goes wrong: either a mis-titled commit on main (auto-merge path), or a blocked merge script and an extra push and review round (direct path).

**Outcome:** Fixed in the process docs in #2630 (S35), on the maintainer's answer to question 71 ("Fix all of them now."): merging.md and the release guides now say a release-preparation PR is not auto-merged, and how to correct a wrong title. The title check itself still does not stop a merge; #2630 left that sturdier fix, a workflow or ruleset change, to the maintainer. It edits docs/dev/agents/merging.md, so the audit lead held it for the maintainer, who merged it. On 2026-12-09 the maintainer chose to leave the check as it is (question 87): the docs, and merging release PRs by hand, are the guard.

## H-10: The screenshot rule's fallback for contributors without a device names a golden-test command, and the repository has no golden tests

**Severity:** nit · **State:** accepted · **PRs:** #2223, #2233

**Where:** AGENTS.md ('A UI change ships with a screenshot'); CONTRIBUTING.md:86-89

Both files say: no device? 'a golden from `fvm flutter test --update-goldens` is acceptable if it covers the whole surface that changed'. Nothing in app/test calls `matchesGoldenFile`, so the command writes no image. An external contributor would first have to write a golden test, and choose fonts for it, which the text does not mention. The sentence also costs resident bytes in AGENTS.md, which had 9 bytes of budget left at #2483.

**User impact:** An external contributor following the fallback gets nothing to attach. Rare; no effect on the app.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## H-11: The preflight script's own usage example names a step that does not exist

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta`

**Where:** tools/preflight.py:16

The docstring shows `python3 tools/preflight.py --only privacy fixtures`. There is no `privacy` step.

**User impact:** A copied example fails with a clear message. Trivial.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## L-01: A Caller's Companion English line that writes each count after its figure is now split so each count lands on the next figure, and the first figure loses its count

**Severity:** should-fix · **State:** accepted · **PRs:** #2554

**Where:** packages/compendium_core/lib/src/imports/callers_companion_mapping.dart:1101-1140 (splitCcEcdCountedLine) and :1155-1160 (_ccMidLineCount); the English read at :652-658

splitCcEcdCountedLine splits before every bracketed count that follows the line's start and is followed by a word, which assumes the count leads its figure. When a caller writes the count after the figure ('Set (4) Turn single (2)'), the line has no leading count, the split falls between 'Set' and '(4) Turn single (2)', and the 4 stated for the set becomes the turn single's count. Before #2554 such a line stayed one text figure (a decline); now it is structured with wrong counts. The design doc and the PR consider a count that 'ends a piece' only when another count follows it ('... into (6) (3-4) Ladies ...').

**User impact:** A caller whose Caller's Companion library writes counts after figures gets English figures with plausible but wrong beat counts: the first figure of each such line uncounted, the next one given the wrong count, wrong totals and possibly wrong phrase labels, and nothing marks the line as guessed. #2554's body reports only one line reading worse on the one library measured, so this style may be rare there; other callers' libraries were not measured.

**Outcome:** Fixed in PR #2564 (merged as df9a99ea).

## L-02: A bracketed number that counts steps, doubles, dancers or people (rather than hands or places) splits an English Caller's Companion line, adding beats and structuring a truncated figure

**Severity:** minor · **State:** accepted · **PRs:** #2554

**Where:** packages/compendium_core/lib/src/imports/callers_companion_mapping.dart:1155-1166 (the exclusion list in _ccMidLineCount and _ccMidLineRange)

The split skips a count followed by hands, places, times, couples, bars, beats or changes, but any other counted noun splits the line: the words before it are read as a whole figure with the line's count, and the rest becomes a text figure carrying the number as extra beats.

**User impact:** Uncommon wording, but when it occurs the dance gains beats it does not have and a figure loses its qualifier ('lead up' without 'two doubles and back'), silently. Less likely than L-01.

**Outcome:** Fixed in PR #2564 (merged as df9a99ea).

## L-03: The user guide says a Caller's Companion English line joining two figures with a count is kept as written; #2554 now splits that exact example

**Severity:** minor · **State:** accepted · **PRs:** #2553, #2554

**Where:** docs/user/imports.md:724-726 (and the bundled copy app/assets/docs/user/imports.md)

#2553 added to the Caller's Companion section: 'A line that joins several figures with a count, as "First corners trade by right (4) Second corners trade by right" does, is still kept as written.' #2554, merged next, rewrote the paragraph above to say such lines come across as one figure per count, but left this sentence. #2553's own body says 'A follow-up PR splits those'.

**User impact:** The guide tells a caller the opposite of what the import does. Small.

**Outcome:** Fixed in PR #2564 (merged as df9a99ea).

## L-04: The claude-code-action bump brings an upstream breaking change (the base branch's AGENTS.md replaces the PR's in the working tree) that Dependabot's truncated notes hid and neither workflow accounts for

**Severity:** nit · **State:** accepted · **PRs:** #2551

**Where:** .github/workflows/claude.yml:51-53; .github/workflows/claude-code-review.yml:296 and the prompt at :305-316

Between the old pin (v1.0.276) and the new one (v1.0.286), upstream v1.0.277 is marked breaking: 'Use the base branch's AGENTS.md on pull requests' (anthropics/claude-code-action#2059). Its description says: 'On a pull request, Claude follows the base branch's AGENTS.md ... The pull request's version is kept at .claude-pr/AGENTS.md ... the replaced file stays in the working tree for later steps. If Claude stages everything, or edits AGENTS.md and commits it, the commit can undo the pull request's change to that file.' #2551's body shows notes only for 1.0.281-1.0.286, then '... (truncated)', so the breaking note was not in front of whoever merged it. This repository keeps its agent rules in AGENTS.md and PRs edit it (612eb17b #2483, 0984ed60 #2289). (1) claude.yml: an @claude request on a PR that edits AGENTS.md runs with the base copy in the working tree, so a commit Claude makes there with `git add -A` could revert the PR's AGENTS.md edit. (2) claude-code-review.yml: the prompt says 'Everything else ... you read from the normal checkout, which is the PR merged into its base', no longer true of AGENTS.md, and it tells the model to leave `.claude-review/` out of searches but not the new `.claude-pr/` copy. The workflow's own base-rubric design agrees with the change.

**User impact:** Maintainer tooling only, not the app or release artifacts. Can silently revert an AGENTS.md edit on a PR where @claude is asked to commit, and makes the review prompt's description of the checkout wrong for AGENTS.md.

**Outcome:** Routed to S12, whose PRs merged: #2571, #2572, #2573, #2575.

## L-05: An English Caller's Companion body line with a long run of spaces takes seconds to import, quadratic in the run's length, in the bar-count pattern

**Severity:** nit · **State:** accepted · **PRs:** #2298

**Where:** packages/compendium_core/lib/src/imports/ecd_bars.dart:212-215 (_statedCount), reached through ecdStatedBeats from callers_companion_mapping.dart:705 for every English line (and :1111 since #2554)

The second alternative of _statedCount, `(?<![\w/.-])\(?\s*(\d{1,3})\s*[-–—]...`, can start at every position inside a run of spaces (a space passes the lookbehind), and from each start `\s*` scans the rest of the run before failing, so the cost is quadratic. The contra path does not call it.

**User impact:** Needs a damaged or crafted .USR or text file whose body line holds thousands of spaces; then the import freezes for seconds to minutes. Same class as C-02/SEC-05 (the Name), in a pattern those findings do not cover. Low likelihood.

**Outcome:** Fixed in PR #2564 (merged as df9a99ea).

## L-06: A code comment on the cast rule gives 'second corners cast, partner follow' (with a comma) as a line whose follower becomes the note; with the comma the line stays text

**Severity:** nit · **State:** accepted · **PRs:** #2553

**Where:** packages/compendium_core/lib/src/imports/ecd_figure_parser.dart:1433, the cast _MoveRule (comment '`second corners cast, partner follow`: who follows has no parameter, so the words are the note.')

The tested and documented form has no comma ('Second corners cast partner follow' in ecd_figure_parser_test.dart and docs/user/authoring.md). With the comma the reader takes 'partner follow' as a second step, fails, and keeps the line as text.

**User impact:** None for users (a decline); a misleading example for the next person editing the rule.

**Outcome:** Fixed in PR #2564 (merged as df9a99ea).

## L10N-01: In Dutch the whole Repertoire page says dances were "telephoned" (gebeld) where it means called

**Severity:** minor · **State:** accepted · **PRs:** #2414, #2494

**Where:** app/lib/l10n/app_nl.arb: 28 keys in all: the repertoire* keys, savedSearchWindowCalled/NotCalled, collectionFacetCalled/NotCalled/WithinNever/HistoryInert, settingsExperimentalShowRepertoireSubtitle

Dutch renders "called" (a caller calling a dance) with the verb bellen, which means to telephone or ring a bell. The rest of the Dutch file uses the loan verb callen for the same thing, and the repo glossary pins "call" as "not a phone call".

**User impact:** A Dutch caller who turns on Repertoire reads a page about how often they phoned their dances and which authors they phone. The Called / Not called facets in Collection have said the same since before the tag. Every Dutch user of those screens sees it.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-02: German uses three words for calling a dance, and the commonest one (aufgerufen) reads as "opened" or "viewed"

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2414, #2426, #2494, #2340

**Where:** app/lib/l10n/app_de.arb: repertoire* keys, suggestionReason*Here*, suggestionFactorVenueRecencyHelp, savedSearchWindow*, collectionFacet*, collectionSortLastCalled, danceVenueCallCount

The same English verb is "aufgerufen / Aufrufe" in Collection, Repertoire, suggestions and saved searches, "gecallt" in Settings, and "ansagen" in event rules. In German software "aufrufen" means to open or invoke something, so a list headed "Am haeufigsten aufgerufen" reads as "most often opened", and "Autoren, die du aufrufst" as "authors you summon". French and Danish translate the same header literally too (see evidence).

**Evidence:** app_de.arb: repertoireMostCalledHeader "Am häufigsten aufgerufen"; repertoireAuthorsHeader "Autoren, die du aufrufst"; repertoireNoCalls "Keine gezählten Aufrufe in diesem Zeitraum."; suggestionReasonCalledHereRecently "Am {date} in {venue} aufgerufen"; collectionSortLastCalled "Zuletzt aufgerufen". Against: settingsHistoryOrderIgnoreUndatedTitle "Verlaufsreihenfolge und Zuletzt gecallt ..." (names the same sort differently), settingsRecencyRequireEventDateSubtitle "des Gecallt-Filters" (names the filter whose label is "Aufgerufen"), programsRuleBreachIfCalled "Wenn du {title} ansagst", programsSlotRuleMarkerAlternate "Verletzt eine Regel, wenn angesagt". 12 lines of app_de.arb had "aufgerufen" at the tag (the v0.10.0-beta file, counted with grep -ci); 45 strings use aufgerufen / Aufruf at the baseline. Same header in fr: "Auteurs que vous appelez" and da: "Forfattere, du kalder" (literally authors you phone / call out to); those two languages are at least consistent about the verb, so I report them as likely, not certain.

**User impact:** A German caller cannot tell from Settings which control "Gecallt-Filter" and "Zuletzt gecallt" refer to, because the controls are labelled "Aufgerufen" and "Zuletzt aufgerufen"; the Repertoire headings read as usage statistics of the app, not of their calling.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-03: The German interface switches between formal "Sie" and informal "du", sometimes on neighbouring rows; 32 strings added since the tag use "Sie"

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2246, #2273, #2310, #2470, #2487, #2511

**Where:** app/lib/l10n/app_de.arb (208 strings address the user as Sie/Ihr, 301 as du/dein); app/lib/l10n/app_nl.arb (3 new strings use "u", 465 use "je")

German has no single form of address. The mix predates the tag, and each feature since has added to one side or the other, so a single flow changes register part-way.

**User impact:** Reads as unpolished to any German speaker; the register flips inside one dialog. Cosmetic, but it is on most screens.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-04: The "one name per thing" pass was not carried into the translations: slots, beats, notes, breaks and Custom Figures each have two names in the same language

**Severity:** nit · **State:** accepted · **PRs:** #2283, #2398, #2427, #2440, #2426, #2429, #2494

**Where:** app/lib/l10n/app_{da,de,fr,ja,nl}.arb (counted by the auditor with a script, not kept)

English settled on one word per concept (#2283), and later features kept to it. The translations of those later features chose new words for concepts the same language already named, so two labels for one thing meet on one screen.

**User impact:** A caller following Help text to a control finds it under another name (the template editor's "Einträge" are the builder's "Slots"). No data is at risk.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-05: Five translations added or changed since the tag are grammatically wrong or misspelt, and French mixes two apostrophes

**Severity:** nit · **State:** accepted · **PRs:** #2283, #2273, #2340, #2407, #2487

**Where:** app/lib/l10n/app_de.arb, app_nl.arb, app_da.arb, app_fr.arb (keys in evidence)

Concrete errors a native reviewer would correct, as opposed to preferences.

**Evidence:** 1. de settingsShowIndividualPerformTimerTitle: EN "Show timer when performing one dance"; DE "Timer beim Perform eines einzelnen Tanzes anzeigen". "Perform" is the mode's name, not a German noun; correct: "Timer im Perform-Modus für einen einzelnen Tanz anzeigen". Same in settingsShowProgramSlotCallerNotesTitle "Caller-Notizen beim Perform eines Programms anzeigen" -> "Caller-Notizen im Perform-Modus für ein Programm anzeigen" (#2283). 2. nl ecdMigrationPreviewLines: EN "1 unrecognized figure now read"; NL "1 niet-herkend figuur nu gelezen". Dance "figuur" is a de-word everywhere else in the file (importIssueMoveFallback "niet-herkende figuur", compoundEditorOtherFormFigures "verwijder hem"); correct: "1 niet-herkende figuur nu gelezen" (#2273). 3. nl programsSlotRuleMarkerAlternate: "Overtreedt een regel als hij wordt gecald"; and programsSlotRuleMarkerAlternateSemantic has the same spelling; 21 other strings spell it "gecalld"; correct: "gecalld" (#2340). 4. da csvColumnCallingNotes and importTextTargetLabelledNotes: EN "Calling notes"; DA "Kaldsnotes" / "Kaldsnotes, med betegnelsen". "notes" is an English plural; Danish is "noter", as the file itself writes in "callernoter" (settingsShowProgramSlotCallerNotesTitle) and "Tags, bedømmelser, noter"; correct: "Kaldsnoter", which importTextMapIntro in the same file already uses ("i kaldsnoterne") (#2407, #2487; six older keys carry "Kaldsnotes" too). 5. fr danceFigureBars: "{halfBars, plural, =1{{bars} mesure} =2{{bars} mesure} other{{bars} mesures}}" gives "1½ mesures"; French takes the singular below 2, so add =3{{bars} mesure}. 6. fr apostrophes: 225 French strings contain a straight apostrophe between letters (programsInsertionCancelledAnnounce "s'ajoutent", importScanUnreadable "l'image", the saved-search strings of #2494) and 609 the typographic one ("l’image"); the straight-quote rule in docs/dev/localization.md is for English only. A typographic slip, not a meaning error.

**User impact:** Visible to users of those three languages on Settings > General, the Convert English dances preview, the program builder and the CSV column mapper. None changes meaning.

**Outcome:** Fixed: items 1 to 4 and 6 in #2580 (S17) (the straight apostrophes left in app_fr.arb are in the product names, which #2580 kept as written, and in three English descriptions); item 5, the French "1½ mesures", in #2635 (S31), on the maintainer's answer to question 69 (a).

## L10N-06: Lists and sentences shown on screen are still joined with hard-coded ", ", "; " and " ": the Japanese punctuation fix covered printed and shared cards only

**Severity:** minor · **State:** accepted · **PRs:** #2320, #2321, #2340, #2426, #2453, #2494

**Where:** app/lib/src/widgets/program_event_rules.dart:469; app/lib/src/widgets/picker_suggestions.dart:175,187; app/lib/src/widgets/program_slot_list_editor.dart:1415; app/lib/src/screens/calendar_startup_message.dart:80; app/lib/src/screens/calendar_import_screen.dart:281; app/lib/src/widgets/saved_search_actions.dart:706; app/lib/src/search/facet_labels.dart:68,86; app/lib/src/screens/sync_conflict_details.dart (14 joins)

#2320 and #2321 gave exports a localised list separator and label colon (exportNamedPhraseSeparator, exportLabelSeparator, danceAlsoKnownAsSeparator; Japanese "、" and "："), and sync notices already had settingsSyncNoticeListSeparator. Features added since join their lists in Dart with ASCII punctuation, and join whole sentences with a space.

**User impact:** Japanese users see mixed half-width and full-width punctuation in rule breaches, suggestion reasons and the startup calendar message. The other five languages are unaffected.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-07: A break in a program is the English word "Break" in every language, and the new event rules and templates depend on it

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2340, #2398

**Where:** packages/compendium_core/lib/src/model/program.dart:157-168 and :541 (breakSlotText = 'Break'); app/lib/src/screens/program_editor_screen.dart:2874; app/lib/src/screens/settings/program_templates_screen.dart:1140; packages/compendium_core/lib/src/analysis/event_rules.dart:196-203

A break is a text slot whose text equals "break" ignoring case. The translated button ("Pause einfügen", "Insérer une pause", "Pauze invoegen", "Indsæt pause") writes the English token, so the row it adds reads "Break" in a German, French, Dutch or Danish program, on screen, in Perform and on the printed set list. A caller who types the word in their own language gets an ordinary note. That design predates the tag; since the tag, event rules scoped "before / after the first break" (#2340) and template slot rules (#2398) read it.

**User impact:** Non-English callers see an English word in the middle of their program, and those who type their own word for it get rules that silently check nothing. Likely for anyone who built programs before using the Insert break button.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-08: When a program starts to break a rule, the Rules strip appears without telling a screen reader

**Severity:** minor · **State:** plausible · **PRs:** #2340, #2537

**Where:** app/lib/src/widgets/program_event_rules.dart:443-475 (EventRulesStrip); app/lib/src/screens/program_editor_screen.dart:4646

The strip ("1 rule not met") is inserted above the slot list when an edit makes the program break a rule, and each offending slot gains a "Breaks a rule" marker. Neither is a live region and the builder sends no announcement for it. The warnings card a few lines below it in the same builder marks every warning liveRegion: true, and the builder announces adds, moves and removals through SemanticsService.sendAnnouncement.

**User impact:** A blind caller adds a dance, hears "Added X", and is not told that the program now breaks a rule; they find out only by exploring back to the top of the builder. The feature exists to warn.

**Outcome:** Routed to S29, whose PRs merged: #2608.

## L10N-09: No screen added since the tag is in the large-text sweep or the keyboard walk, the sweep's Settings list misses the new Collection page, and every sweep runs in English only

**Severity:** nit · **State:** accepted · **PRs:** #2494, #2414, #2340, #2398, #2426, #2302, #2307

**Where:** app/test/a11y_guidelines_test.dart:50-60 (_settingsSections) and :293-448 (screen list); app/test/keyboard_traversal_test.dart:606-685 (screen list); AGENTS.md "A UI change ships with a screenshot"

a11y_guidelines_test.dart walks Collection, Advanced search, Programs list, Program summary, Program builder, Perform, the dance editor and detail, nine Settings pages, Theme, Tags and Import review. Its comment says _settingsSections is "Every page Settings opens on a phone ... except diagnostics", but #2494 added a Collection page to Settings (settings_screen.dart:119) and the list was not extended. Repertoire, Manage rules and the rule editor, Program templates and the template editor, Combined view, Suggestion settings, Perform swap defaults and Convert English dances are in neither sweep. Both sweeps pump the app in English; only three tests in app/test combine a non-English locale with a text scale. There are no golden tests at all, although AGENTS.md and CONTRIBUTING.md offer "a golden from fvm flutter test --update-goldens" as a substitute for a screenshot.

**User impact:** Nothing is broken today on the screens I ran. The risk is the next change: an overflow or an unreachable control on any of these screens, or in German on any screen, would pass CI.

**Outcome:** Routed to S29, whose PRs merged: #2608.

## L10N-10: The CSV export and the template list sort titles by raw lower-case code units, so accented titles fall after Z, unlike the Collection

**Severity:** nit · **State:** accepted · **PRs:** #2407, #2398

**Where:** app/lib/src/export/dances_csv.dart:122-126; app/lib/src/data/program_templates.dart:335-337; app/lib/src/screens/settings/program_templates_screen.dart (byName sort)

The Collection sorts titles through titleSortKey (packages/compendium_core/lib/src/search/title_sort_key.dart), which folds accents so "École" files with E. The dances CSV added in #2407 and the template lists added in #2398 sort with `a.toLowerCase().compareTo(b.toLowerCase())`.

**User impact:** A caller with French or Danish titles gets a spreadsheet in a different order from the list on screen. Cosmetic.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-11: The translation glossary tells translators the app has no bars, and has no entry for the terms the translations disagree on

**Severity:** nit · **State:** accepted · **PRs:** #2283

**Where:** tools/ci/i18n_glossary.json ("beat" and "beats" notes)

The glossary is the hint every assisted translation is given. Its "beat" entry says "NEVER a bar or measure: the app has no bar concept", which stopped being true when English dances began to be timed in bars (danceEditorBarsLabel "Bars", danceFigureBars). It has no entry for slot, template, placeholder, phrase, bar, break, event rule or the form of address, which are exactly where L10N-03 and L10N-04 found two renderings, and its "call" entry did not stop the Dutch in L10N-01.

**User impact:** No direct user effect; it is why the term drift keeps recurring.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## L10N-12: In Danish, German and Dutch a preset dialect's row in Settings > Dialect overflows on a 320 dp screen at 2x text

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta`

**Where:** app/lib/src/screens/settings/dialect_section.dart:338-346

The row is `Row(children: [Flexible(child: Text(dialect.name)), SizedBox, _presetBadge(...)])`. The badge is not flexible, so when its translated label is wider than the space the tile leaves, the row overflows. The lines are unchanged since the tag, and 320 dp is below the 360 dp floor the repository's own sweep uses.

**User impact:** On the smallest phones (320 dp wide, such as a first-generation iPhone SE) with the largest text, the "preset" badge is clipped with the overflow stripe in three languages. Rare.

**Outcome:** Routed to S17, whose PRs merged: #2580.

## MIG-01: Un-archiving a program on one device leaves it archived on the caller's other device and puts a sync conflict in the review queue of both; the same happens when a program's time, last event rule, calendar flag, pay or dialect is cleared, or an event rule's nickname removed

**Severity:** should-fix · **State:** accepted · **PRs:** #2218, #2403, #2413, #2421, #2521, #2525

**Where:** packages/compendium_core/lib/src/sync/sync_apply.dart:478 and :960; packages/compendium_core/lib/src/serialization/archive_entity_codec.dart:316-351; packages/compendium_core/lib/src/sync/sync_event_rule_body.dart:12

A program body leaves a key out when its value is empty: archivedAt, startMinute, endMinute, lessonMinute, arrivalMinute, calendarEventKey, calendarEventFingerprint, calendarWrittenAt, calendarFlag and eventRuleIds (all new since the tag), and payMinorUnits, payCurrency and dialectName (already written this way by v0.10.0-beta). An event rule body leaves out nickname the same way. The receiving device lays an inbound body over its stored record key by key, so a key the sender left out keeps the receiver's old value. Dances had the identical problem and were given a fix (withOmittedDanceDefaults, applied in syncInboundKnownBody); programs and event rules were not. The spec's list of keys that may be omitted (sync-spec.md section 4.1, 'body fields') names only the dance fields, so the program keys also contradict its rule 'explicit null for an empty shareable field'.

**User impact:** Callers with Device Sync on and two or more devices. They un-archive a program on the phone; on the laptop it stays hidden, and both devices show a sync conflict for that program that they did nothing to cause. Same for clearing a start time, removing the last rule or clearing pay. Nothing is lost, and repeating the action on the other device is expected to settle it. Archiving is new in this release, so un-archive will be tried.

**Outcome:** Fixed in PR #2562 (merged as 2d0cce58). Run against the v0.10.0-beta build: an older device's edit keeps the new values.

## MIG-02: The server changelog tells self-hosters that archived and calendar-imported programs need the new server; twenty more new record keys, a new record kind and about twenty new settings keys are refused by an older server too, and are not mentioned

**Severity:** minor · **State:** duplicate · **PRs:** #2249, #2251, #2375, #2403, #2455, #2482, #2515, #2521, #2525

**Where:** server/CHANGELOG.md:9 ([Unreleased])

The Athenaeum server rejects (422) any record carrying a key its generated allow-list does not name, and a client must not retry a 422 (sync-spec section 7.2). The [Unreleased] section lists three allow-list additions (archivedAt; calendarEventKey; the three calendar change-tracking keys). The allow-list gained far more since the tag.

**User impact:** The hosted service is deployed before clients by the release workflow, so its users are not affected. A self-hoster who reads the changelog and judges the update optional gets a refusal on the first English dance with a meter, the first square, or the first program with a start time.

**Outcome:** Merged into SEC-02 before the panel; judged with it.

## MIG-03: Main must not be released before 30 November 2026, and only two pull request descriptions say so

**Severity:** minor · **State:** accepted · **PRs:** #2540, #2542

**Where:** docs/dev/release-checklist.md:91; tools/release/gen_release_metadata.py; changelog.d/retire-0-7-0.json

Raising the schema floor to v40 (#2540) and stamping userFigures at archive v8 (#2542) both rest on v0.7.0 having reached its announced end of life, 2026-11-30. The audit baseline is dated 2026-11-26. The release checklist checks that a floor raise was announced, not that the announced date has passed, and the release tooling validates the date's format only.

**User impact:** If a release is tagged in the next four days, by a person or by an agent working from a green main, a v0.7.0 user who updates is refused at startup before the date their app told them, and the release notes state something not yet true. Recoverable (the screen names v0.10.0-beta as the bridge, and that release exists with Android, Linux, macOS and Windows assets).

**Outcome:** Fixed in PR #2560 (merged as 031eef32).

## MIG-04: Restoring a backup made before saved searches existed keeps the caller's event rules but deletes the saved searches those rules use, and reports nothing

**Severity:** minor · **State:** duplicate · **PRs:** #2521, #2401

**Where:** app/lib/src/data/backup_service.dart:869-876 and :900

A restore removes every backup-eligible settings key the backup does not hold. Saved searches (saved_search:<id>), program templates (program_template:<id>) and the English and square dialect libraries (custom_dialects_ecd, custom_dialects_square) are ordinary settings keys, so any backup written by v0.10.0-beta removes all of them. Event rules live in their own table and are deliberately left alone when the backup has no eventRules section ('absent is not empty'). The two rules together leave every kept rule pointing at a deleted search. The restore dialog does say it replaces everything including settings, so losing the searches is defensible by itself; the defect is the half-kept state, and that it is silent.

**User impact:** A caller who has started using event rules and then restores an older backup (their own v0.10.0 backup, to undo a mistake) finds every rule needing attention with no search to point it at, and their templates and English dialects gone, with no warning. Uncommon; event rules are Experimental.

**Outcome:** Merged into D2-01 before the panel; judged with it.

## MIG-05: When two copies of one dance are joined at first sync, a later copy from a device still on v0.10.0 wipes the meter, key and square fields the newer device's copy had

**Severity:** minor · **State:** accepted · **PRs:** #2249, #2455

**Where:** packages/compendium_core/lib/src/sync/sync_merge.dart:356-374

_mergeDanceBodies takes meter, musicalKey, interpretedOn and the seven square fields from the latest copy, and removes the key when that copy lacks it ('a missing key is the default, not keep the survivor's'). That reading is right for two copies written by this build. A copy published by v0.10.0 never has these keys whatever the caller entered elsewhere, so when it is the later one its silence is taken as 'no meter'.

**User impact:** Narrow: the same dance imported separately on two devices, one not yet updated, the updated device's copy given a meter or key first, and Device Sync turned on afterwards. The meter or key is then silently absent from the joined dance.

**Outcome:** Routed to S14, whose PRs merged: #2578, #2583, #2586.

## MIG-06: No test opens a database written by v0.10.0-beta, the release nearly every upgrading user is on; the one real-release fixture is from v0.8.0 and holds nothing that later releases added

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2540

**Where:** packages/compendium_core/test/storage/real_release_fixture_test.dart; packages/compendium_core/test/storage/fixtures/v40.sqlite

The floor fixture v40.sqlite is the only starting file with real rows. Its four dances use swing, balance, circle, robins_chain and one meanwhile. Every v41-to-v42 test starts from an empty schema snapshot and seeds the rows it asserts on. So no test checks that what only v0.9 and v0.10 could write survives today's main: long lines, figure 8 and poussette amounts, hey for three, pass by and pass through (which taxonomy v40 merged into one figure), program pay. Keeping a fixture for the floor only is the policy from before the tag (then v39.sqlite); what is new is a taxonomy change in this release that re-reads ids already stored. This audit's run answers the question once, and the answer was clean (the auditor's check of #2540, not kept), but nothing in the suite would notice if a later change broke it.

**User impact:** None by itself. It is why 'does a v0.10.0 collection survive' had no automated answer.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## MIG-07: A comment in the migration says the atomicity test throws after the v41 step; since #2540 the test throws inside the v42 step

**Severity:** nit · **State:** accepted · **PRs:** #2540

**Where:** packages/compendium_core/lib/src/storage/database.dart (onUpgrade, the paragraph beginning 'test/storage/migration_atomicity_test.dart covers both windows')

#2540 moved the test's injected failure into the v42 step and edited this sentence from 'v40' to 'v41', which is not where the test throws.

**User impact:** None for users. A reader checking the transaction's coverage is pointed at the wrong step.

**Outcome:** Routed to S26, whose PRs merged: #2598, #2599, #2607, #2609, #2616, #2621, #2623.

## MIG-08: A dance given one of the new formation shapes or named phrases on an updated device is replaced everywhere by the old copy if the caller then edits that dance on a device still on v0.10.0; the recorded decision and the pending release note describe only 'skips it until updated'

**Severity:** should-fix · **State:** accepted · **PRs:** #2249

**Where:** docs/adr/006-english-country-dance-canonical-grammar.md:1241-1242 and :1294-1299; changelog.d/ecd-w3-dance-record.json (app.added); packages/compendium_core/lib/src/model/formation.dart (FormationShape, values from dupleMinor on); at the tag, decodeSyncRecordEntity in packages/compendium_core/lib/src/sync/sync_codec.dart

v0.10.0 cannot decode a dance whose formation shape is one of the new values (the English shapes, and `square` and `circle` for squares) or whose phrase structure has names. It refuses the record and keeps the copy of that dance it already holds. That copy stays fully editable there. An edit made there (a calling note, a rating) carries a later stamp than the updated device's version, and when the updated device receives it, it applies it: the shape, phrase names, meter, key, interpreters, other titles, Barnes reference, square fields and the English or square figures are all gone, with no conflict and no report. The population is exactly the upgrade case: English dances and squares a caller already holds from before this release, converted or edited on the first device they update. The cost was put to the maintainer, and is told to users, as temporary: the older device 'skips' the dance 'until it is updated'. The second cost is written nowhere.

**User impact:** A caller with two synced devices who updates one, converts or edits English dances or squares there, and before updating the other device touches one of those dances on it. The work done on the updated device for that dance is silently undone on every device. Single-device callers, and callers who update every device before editing, are unaffected.

**Outcome:** Release-note and guide warning added in PR #2560 (merged as 031eef32), per the maintainer's answer 2a.

## PRIV-01: Clearing the calendar address in Settings leaves the secret address in the database for good

**Severity:** should-fix · **State:** accepted · **PRs:** #2413

**Where:** app/lib/src/screens/settings/calendar_settings_tiles.dart:82-83 and :131 (the tile removes the key without `permanent: true`); packages/compendium_core/lib/src/storage/repositories/settings_repository.dart:248-315 (a plain remove is a tombstone that keeps value_json)

The calendar address is the one value in this release that the registry, the issue and the user guide all call a secret ("a private calendar's secret address embeds an access token"). When the caller empties the field in Settings > Program > Calendar > Calendar address and saves, `_write(kCalendarFeedUrlKey, null)` calls `settings.remove(key)`. A plain remove only sets `deleted_at`: SettingsRepository documents that "the row and its JSON value stay on disk until a purge", and nothing purges settings tombstones (the only deletes of settings rows are permanent removals, named migration markers and the sync-capability sweep on detach). So the address the caller just removed stays in `compendium.sqlite` indefinitely, while the app shows "Not set". The repository already has the right tool and names this exact case: "A key that can never travel has no peer to tell ... pass [permanent]". calendar_feed_url is deviceLocal and never syncs, so its tombstone informs nobody. The sync address, device id and endpoint are removed with `permanent: true` on detach (sync_controller.dart:1416-1419); the calendar address was not given the same treatment. A side effect: collectSensitiveTerms reads the key through `settings.get`, which skips tombstones, so once cleared the address is no longer a redaction term for the scrubbed diagnostics export although it is still on disk.

**User impact:** A caller who removes the address because they stopped using the calendar, or because they are handing the device or a copy of the data folder to someone, believes the secret is gone. It is still in the database file, and so in every later pre-migration snapshot (db_backups/), in an operating-system device backup or phone-to-phone transfer (PRIV-03), and in the file itself for anyone who can read it. The app's own backup export does not carry it. Every caller who clears the address is affected; the consequence needs someone else to get the file.

**Outcome:** Fixed in PR #2559 (merged as 16ac2407).

## PRIV-02: A calendar event's street address is stored as the program's shareable venue whenever the location is not written 'name, address': address-only locations, and locations written name, line break, address

**Severity:** should-fix · **State:** accepted · **PRs:** #2413, #2421

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:872 (`_clean(e.location?.split(',').first)`), :1127-1131 (_clean strips line breaks), :382-394 (`\n` unescaped to a line break); packages/compendium_core/lib/src/privacy/field_registry.dart:633-638 and :759-771; docs/user/programs.md:263-268

Independent re-test of E1-06, which holds, and one wider case. Issue #2352 kept only the first comma-separated segment of LOCATION "to keep street addresses out of the shareable programs.venue column", whose registry note says "Free-text venue label, not an address". That works only when the calendar writes the place name, a comma, then the address. Two other forms put the street line into programs.venue: (a) E1-06's case, a location that is only an address ("12 Elm Street, Springfield, MA 01101, USA" keeps "12 Elm Street"); (b) a location written as a name and then the address on following lines: the unescaped `\n` characters fall inside the first comma segment, and `_clean` removes line breaks rather than splitting on them, so "The Smiths\n12 Elm Street\nSpringfield, MA 01101\nUnited States" is stored as "The Smiths12 Elm StreetSpringfield": name, street and town run together, which is also wrong to look at. Form (b) is, to my knowledge, how Apple Calendar and iCloud write a location picked from their map search (name, then the address on following lines); I did not fetch a real feed to confirm it. programs.venue is shareable, subject none: it goes to Device Sync and into the .ccshare/JSON share file, the PDF, the set-list text, the programs CSV and the .ics export, none of which treats it as an address (the .ics address tick governs only a linked venue record). Two registry notes are made untrue: programs.venue ("not an address") and programs.calendar_event_fingerprint ("... first location segment ... all of which are already stored on the program"): the fingerprint keeps a truncated SHA-256 of that segment after the caller edits the venue away, and it syncs.

**User impact:** The import review shows the venue before anything is saved, so the address is not hidden from the caller. What they are not told is that it is now a label every export and Device Sync carry, against the guide's "is not kept". For a house party or a private hall that is a private person's address in files sent to other callers and, with sync on, on the sync server. If form (b) is what iCloud calendars write, it is the usual case for callers whose calendar is Apple's, not an edge case, and every such draft also gets a run-together venue name.

**Outcome:** Fixed in PR #2559 (merged as 16ac2407).

## PRIV-03: On Android the whole database, calendar address included, is eligible for Google's automatic device backup and phone-to-phone transfer; nothing in the manifest opts out

**Severity:** minor · **State:** plausible · predates `v0.10.0-beta` · **PRs:** #2413, #2453

**Where:** app/android/app/src/main/AndroidManifest.xml:4-8 (`<application>` has no android:allowBackup, android:dataExtractionRules or android:fullBackupContent; res/xml holds only locales_config.xml); app/lib/src/data/app_database.dart:101-105 (Android keeps compendium.sqlite in the app documents directory)

The app's own backup file is built with care: the calendar address is left out "so a restore asks for it again", and everything about Device Sync is left out because "a backup restored onto another device must not silently attach it to someone else's store or clone a routing identity" (backup_service.dart:143-155). Android has a second backup the app never considers. With no allowBackup/dataExtractionRules attribute the platform default applies: app-private files, the directory holding compendium.sqlite among them, are copied to the user's Google account by Auto Backup (up to 25 MB) and to a new phone by device-to-device transfer, and restored on reinstall. That copy is the raw database, so it carries what the registry says never travels: calendar_feed_url (deviceLocal, "kept out of backup files"), the editor drafts (deviceScoped: "must never leave this device by any route, including a local backup file"), the installation markers, and sync_id, sync_device_id, sync_enabled and sync_endpoint, plus the unscrubbed diagnostics log in the support directory. The manifest predates the tag; what is new in this release is a stored secret whose registry note, user guide (docs/user/settings.md:443-449, docs/user/backup-portability.md:106-109) and issue #2352 all say it stays on the device it was typed into.

**User impact:** A caller who sets up a new Android phone from the old one, or reinstalls, gets the old phone's calendar address without entering it, and, if the startup import was on, the new phone starts fetching that calendar. Device Sync arrives switched on with the old phone's device id; if both phones stay in use, two devices publish under one id, which the sync design assumes cannot happen. The secret address also sits in the user's Google backup. Likely for any Android user with device backup on, which is the default; the harm is bounded by it being the user's own account.

**Outcome:** Routed to S18, S19, whose PRs merged: #2582, #2585.

## PRIV-04: A custom field made from a spreadsheet column is shared by default, and the one-time notice that custom fields travel is never shown on that path

**Severity:** minor · **State:** accepted · **PRs:** #2429

**Where:** packages/compendium_core/lib/src/imports/csv_import.dart:232-240 (CustomFieldDef created with no `shareable`, which defaults to true: model/custom_field.dart:74); app/lib/src/screens/custom_fields_screen.dart:211-222 (the only place the disclosure is shown); docs/user/imports.md:292-293 against :725-727

The maintainer's ruling that custom field values are shareable came with two obligations, recorded in docs/dev/data-classification.md ("Decisions on record") and in the registry note on custom_field_values.value_text: "(1) creating a custom field shows a one-time disclosure that its contents travel with exports". The CSV import (#2429) adds a second way to create custom fields, "a new custom field of the type you choose, named after the column", and it creates them with Include in sharing on and shows nothing: the disclosure and its latch live only in the custom fields screen. A caller's own spreadsheet is exactly where private columns are (who booked me, a phone number, what I was paid, private remarks about a dance). Mapped to a new field, each becomes a value that travels in every dance and program share file, in a shown QR code, and in the dances CSV. The Caller's Companion section of the user guide warns about this ("New fields are shared like any other custom field, so if a column holds private notes, turn off Include in sharing"); the spreadsheet section says nothing, and neither does the map-columns screen ("New custom field ({type})").

**User impact:** A caller who imports their spreadsheet and later shares a dance or a program sends the private columns they mapped to new fields, without ever having been told custom fields travel. They can turn Include in sharing off per field, but only if they know to look. Plausible for anyone whose sheet has a private column; the import is the feature's main use.

**Outcome:** Fixed in PR #2574 (merged as 91cc3def).

## PRIV-05: Files staged for sharing, and the picker's copies of imported files, are never deleted on phones, although the same release deletes every photo copy at once

**Severity:** minor · **State:** plausible · predates `v0.10.0-beta` · **PRs:** #2407, #2412, #2425, #2429, #2487

**Where:** app/lib/src/export/share_file.dart:86-98 and :177-200 (writeBundleFile into the temporary directory; shareOrSaveBundleFile never deletes it); app/lib/src/export/csv_export.dart (writeCsvTempFile); app/lib/src/export/program_calendar_export.dart:215-216; app/lib/src/data/import_io.dart:309-313 and :329-335 (CSV and text pickers) against app/lib/src/data/dance_code_scanner.dart:239-272

On iOS and Android, Share writes the file to the app's temporary directory under its real name and hands it to the share sheet; nothing removes it afterwards, and no start-up sweep covers it (the only sweeps are for update downloads and camera photos). The Save path does delete its staged copy (share_file.dart:152-157), so the omission is specific to Share. The pattern predates the tag for .ccshare/.json bundles and for the mobile backup (backup_io.dart:294-306), but this release adds the files with the most private content: programs_<date>.csv with pay, dances_<date>.csv with star ratings, and an .ics that carries a venue's street address when the caller ticked it for "that one export". The import side has the mirror image: the picture pickers delete the copy the system picker makes (deletePickerCopy, deleteAndroidPickerCopy, with a comment saying where those copies live), while the new CSV and text-file pickers, like the older JSON, .USR and backup pickers, read the same kind of copy and leave it.

**User impact:** After sharing, a spreadsheet with the caller's pay, or a calendar file with a hall's address, stays in app-private cache until the system clears it; a restored backup's picked copy (the complete library, unredacted) stays the same way. Nothing else on the device can read the app's cache, so this is leftover private data rather than an exposure, but it sits oddly beside "the photo is deleted as soon as it has been read" and outlives deleting the program in the app.

**Outcome:** Routed to S30, whose PRs merged: #2605, #2612.

## PRIV-06: What the privacy ratchets cannot see: six ways of declaring a settings key or prefix, any new backup section, and every field that is "synced but stripped from share files"

**Severity:** nit · **State:** plausible · predates `v0.10.0-beta` · **PRs:** #2218, #2289, #2413, #2421, #2515, #2521

**Where:** app/test/data/settings_classification_test.dart:46-58 (the two declaration patterns); app/lib/src/data/backup_document.dart:467-491 (backupToJson) with no reconciling test; app/test/privacy/share_bundle_egress_test.dart:278-300 (reconciles only non-shareable columns); packages/compendium_core/lib/src/sync/sync_storage.dart:7258 and :7265

Ratchet strength, by mutation on 523d849e. What goes red, as it should: a schema column with no registry entry; a top-level `const String ...Key` / `...KeyPrefix` with no entry; a deviceScoped key taken off the backup denylist; each of the four program strips in sanitizeProgramForCsv removed; the calendar event key dropped from the diagnostics terms. What stays green: (1) Settings keys declared in any other shape. A probe file with eight declarations (not kept) was added under app/lib/src/data. settings_classification_test named two of them, `const String kPrivAuditTypedKey` and `const String kPrivAuditPrefixedKeyPrefix`, and was silent on the other six: `const kPrivAuditUntypedKey = '...'` (no type), `const String kPrivAuditSetting` (a name not ending in Key), `final String kPrivAuditFinalKey`, a class member `static const String memberKey`, `const String kPrivAuditBarePrefix` (a prefix whose name does not end in KeyPrefix) and `const kPrivAuditUntypedKeyPrefix`. The untyped shape already exists in the tree: `const syncLastUsedFingerprintKey = 'sync_last_used_fingerprint';` and `const syncExcludeImportsKey = ...` in sync_storage.dart are invisible to the ratchet and are classified only because the app declares typed twins. (2) A new backup section. Adding a section `'auditProbe': {...}` to the `app` object that backupToJson writes left backup_document_test, backup_service_test and backup_event_rules_test entirely green (0 failures in each). There is no list of backup sections to reconcile against, and the settings map inside a backup is "everything not on the denylist", so a new key that is deviceLocal rather than deviceScoped (as calendar_feed_url is) reaches backups unless its author remembers the denylist and writes a test by hand, as #2413 did. (3) The class of field this release grew most: classified shareable so Device Sync carries it, with a note saying share files strip it (dances.rating, programs.dialect_name, pay and its currency, archived_at, the four calendar columns, event_rule_ids, program_slots.placeholder_search_id). Egress has no value for "own devices yes, other people no", so share_bundle_egress_test, which derives its probes from non-shareable columns, cannot require a strip for the next such column; each existing one is held by a test someone wrote for it by name. That is the boundary-as-prose defect class from docs/dev/agents/incidents.md, relocated into registry notes.

**User impact:** No user-visible defect today: every key and field now in the tree is classified and stripped where its note says. The risk is the next one: a settings key written as a class constant or without `String`, a backup section, or a private program column added without its by-name strip test ships silently, which is how the venue address shipped before #853.

**Outcome:** Fixed: parts 1 and 2 in #2622 (S33); part 3 in #2633 (S33), on the maintainer's answer to question 70 (a), which came with a condition; the record of that answer gives the lead's reading of it.

## PRIV-07: The scrubbed diagnostics export has no redaction term for this release's new free text: other titles, music fields, rule nicknames, saved searches, template names, the calendar title filter

**Severity:** minor · **State:** plausible · **PRs:** #2249, #2375, #2398, #2401, #2413, #2455, #2525

**Where:** app/lib/src/diagnostics/sensitive_terms.dart:98-134 (dance fields read) and :298-307 (the only settings value read); app/test/privacy/crash_log_term_sources_test.dart:135-152 (`_alsoRequiredColumns`, a by-name list)

collectSensitiveTerms is the term list behind the default diagnostics export, which the UI labels as having "user content ... removed". Its own doc comment says "Every simple, always-populated free-text scalar column is added on that basis, whatever its registry subject". The ratchet that keeps it honest requires a term source only for TEXT columns the registry classifies third-party or personal, plus a hand-kept list; the list was not extended for any free-text column added since the tag (dances.alternate_titles, meter, musical_key, barnes_reference, repeat_order_text, new_partner_text; event_rules.nickname), all classified non-personal. Settings values are not covered at all, and this release moved a lot of the caller's own words there: saved-search names and search text, program-template names and notes, the calendar title filter. An alternate title is as much the caller's content as the title that is redacted.

**User impact:** None found in practice, because the message is withheld. It is the defence in depth, and the stated rule of the file, that has fallen behind; if a later change keeps another error type's message, these values would pass through.

**Outcome:** Routed to S30, whose PRs merged: #2605, #2612.

## SEC-01: Against a sync server older than this release, a device stops sharing everything the first time it saves a new dance, and the server changelog says other records are unaffected

**Severity:** should-fix · **State:** accepted · **PRs:** #2218, #2248, #2249, #2251, #2375, #2403, #2413, #2421, #2455, #2482, #2515, #2521, #2525

**Where:** app/lib/src/sync/sync_coordinator.dart:2839-2853 (a refused upload returns before the manifest PUT at :2866) and :4137-4157; app/lib/src/screens/dance_editor_screen.dart:583 and :598 (every new dance writes last_used_dance_form); server/CHANGELOG.md:13-25

The Athenaeum server refuses (422) any record or settings key its own build does not know. A server built from v0.10.0-beta refuses 55 things a baseline client can send. One refusal fails the whole pass before the device's manifest is written, so nothing queued behind the refused record is shared either, on that pass and every later one. Saving any new dance in the editor writes the settings key last_used_dance_form (#2248), which is one of the 55, so against an older server a device stops sharing at its first new dance. A refused settings key cannot be taken back: removing the setting leaves a tombstone the server refuses too. The server changelog lists three program fields and says programs without them 'are unaffected'.

**User impact:** Who: anyone whose sync server is older than their app. The hosted server is deployed before clients by the release workflow (docs/dev/release-checklist.md:133-136), so its users are affected only if that order slips. A self-hoster who reads the changelog and judges the update optional loses sync from each updated device at its first new dance: the device keeps receiving, shows 'The sync server refused what this device sent', and shares nothing until the server is updated. Nothing is lost on the device.

**Outcome:** Wording fixed in #2560 (S1): the release notes and the server changelog now say the server must be updated first. The app still stops all uploads at one refused record; changing that was parked under question 10, with the maintainer's note "The server deploys before the app in the release pipeline".

## SEC-02: The deploy-the-server-first rule is written out for three of the six new sync capabilities and for none of the 35 ungated keys and fields

**Severity:** minor · **State:** accepted · **PRs:** #2398, #2401, #2426, #2479, #2490, #2521, #2525, #2531, #2248

**Where:** docs/design/sync-spec.md:5225-5343 (section 6.15) and :5510-5518 (section 7.2); docs/dev/agents/releasing.md:45-51; docs/dev/release-checklist.md:133-136 and :276-278

The general rule is stated once (sync-spec section 7.2, 'the server MUST be deployed before any client emits a new `shareable` field or a new record kind') and the release checklist orders the server deploy before any client. Per item, section 6.15 repeats the rule for savedSearches.v1, eventRules.v1 and weekendsAndSeries.v1 and not for programTemplates.v1, suggestions.v1 or performSwap.v1. docs/dev/agents/releasing.md names one capability, savedSearches.v1, as the reason this release needs the server first. Nothing names the ten new settings keys that no capability gates, or the 25 new dance and program fields, although an older server refuses those the same way (SEC-01). This extends D1b-06 and MIG-02, whose authors could not run the server.

**User impact:** No user effect while the release workflow's order holds. The risk is a later release or a hotfix where someone reads section 6.15 or releasing.md, sees that the capability they touched carries no server-first sentence, and ships a client first.

**Outcome:** Routed to S1, whose PRs merged: #2560.

## SEC-03: Three more calendar inputs freeze the app for minutes: a repeating event dated year 0000, a file with old-Mac line ends, and many events sharing one UID

**Severity:** should-fix · **State:** duplicate · **PRs:** #2413, #2421, #2430

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:122-131 (any four-digit year is a date), :517-533 (the COUNT walk starts at DTSTART), :300-314 (_unfold appends with +=), :833-837 and :948-954 (every series offers every override of its UID); app/lib/src/data/import_io.dart:870-892 (unfoldICalendarBytes ignores a bare CR); app/lib/src/data/calendar_import.dart:110-119 (runs on the UI isolate)

E1-02 reported that many old repeating events with COUNT freeze the app. Three further members of the class, each measured. (1) DTSTART accepts year 0000 and a series with COUNT is walked one day at a time from DTSTART to today, twice. (2) Folded lines are joined with string += in core; the app unfolds CRLF and LF folds on bytes first, but not folds after a bare CR, which core then joins quadratically. (3) Every VEVENT with an RRULE offers every RECURRENCE-ID override that shares its UID, so n series and m overrides with one UID yield n times m candidates.

**User impact:** Who: whoever writes the calendar file the caller subscribed to, such as a club's hosted .ics or a compromised calendar host. They need the caller to have entered that address. They get an app that stops responding for minutes on each import, and at every launch if 'import at startup' is on; the caller has to turn the option off within the first minute of a launch or clear the address. No data is read or changed. An honest calendar reaches none of the three.

**Outcome:** Merged into E1-02 before the panel; judged with it.

## SEC-04: A spreadsheet or text file with a long run of ( or [ in one Figures cell freezes the import for a minute per cell

**Severity:** minor · **State:** accepted · **PRs:** #2429, #2487

**Where:** packages/compendium_core/lib/src/imports/csv_adapter.dart:530-538 (a Figures or phrase cell goes to the figure parser at any length up to the 65,536-character cell cap); likely packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart:4824-4825 (_parenRe, _bracketRe); packages/compendium_core/lib/src/imports/free_text_entry.dart:45 (the 2,000-character cap typed entry has)

The figure-line parser takes time that grows with the square of the length of a run of opening parentheses or brackets. Typed entry refuses a line over 2,000 characters before parsing; the new spreadsheet and text-file imports pass a cell of up to 65,536 characters straight in. The import plans on the UI isolate.

**User impact:** Who: someone who gives the caller a .csv, .txt or .md file to import. They get a frozen import screen, one minute per hostile cell, until the caller force-quits. Nothing is written and nothing repeats at the next launch. A real spreadsheet does not contain such a cell.

**Outcome:** Fixed in PR #2574 (merged as 91cc3def).

## SEC-05: Confirms C-02 by measurement: a Caller's Companion Name with 1,600 spaces inside it takes 38 seconds to split, and the time grows eightfold each time the run doubles

**Severity:** minor · **State:** duplicate · **PRs:** #2545

**Where:** packages/compendium_core/lib/src/imports/callers_companion_title_tail.dart:14-17 (_tailStart)

Independent test of C-02. `(?:[ \u00A0]{2,}|\t)\s*(?=...)` backtracks cubically over a run of spaces that is not followed by a year. The run has to be inside the name: a run at the end is trimmed before the expression sees it, which is why a first probe with trailing spaces showed nothing.

**User impact:** As C-02: a .USR file or pasted text whose Name holds a few thousand spaces freezes the import for minutes to hours. Someone has to craft the file; Caller's Companion pads names with a handful of spaces, not thousands.

**Outcome:** Merged into C-02 before the panel; judged with it.

## SEC-06: The private-network guard on fetched addresses lets through other spellings of 127.0.0.1, and the new calendar fetch relies on it

**Severity:** minor · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2413

**Where:** app/lib/src/data/import_io.dart:567-589 (isBlockedImportHost: a host that InternetAddress.tryParse does not read is treated as a DNS name and allowed), reached from fetchCalendarFeed (:905) through _sendGuarded and _guardFetchUri (:674-682)

The guard blocks `127.0.0.1`, `[::1]`, `localhost`, the private ranges and the IPv4-mapped form, on the first address and on every redirect. It allows `2130706433`, `0x7f.0.0.1`, `0177.0.0.1` and `127.1`, which the system resolver reads as 127.0.0.1.

**User impact:** Close to none in practice, and the reason should be stated in the code: the fetch is HTTPS only and nothing on a loopback or private address can present a certificate valid for such a host name, so the connection fails at the handshake. What remains is that a link or a redirect can make the app attempt a TCP connection to a local port. The dartdoc presents the guard as blocking private addresses, which is stronger than what it does.

**Outcome:** Routed to S30, whose PRs merged: #2605, #2612.

## SEC-07: An older signed collection catalog is accepted as current: the catalog carries nothing that says which is newer

**Severity:** nit · **State:** accepted · predates `v0.10.0-beta` · **PRs:** #2213

**Where:** app/lib/src/published_collections/published_collection_manifest.dart:181-239 (parse reads schema, minReaderVersion and collections only); app/lib/src/published_collections/published_collection_service.dart:50-91 (verify, parse, return; nothing remembered)

The catalog's signature is verified over its bytes before parsing, under either pinned key, and an archive is checked against the signed size and SHA-256. The catalog has no issue date or sequence number and the app stores nothing about the last catalog it accepted, so a catalog and signature captured earlier verify for ever. #2213's rotation leaves this as it was: a catalog signed under the current key stays acceptable to every install that pins it, which the comment at published_collection_config.dart:21-22 states ('Removing a key does not revoke it for installs that already shipped with it').

**User impact:** Who: someone able to answer for analect.callerscompendium.com over HTTPS (the host itself, or a party that can intercept TLS on the caller's network). They get to show an old catalog, so a caller is offered a superseded version of a collection that the maintainer did once sign. The import screen already warns when a version is older than the one imported. Low.

**Outcome:** Next release, per the maintainer (question 29a).

## TESTS-01: Permanent deletion is not checked to erase a dance's interpreter credits and Barnes reference or a program's calendar key, and a person credited only as interpreter of a trashed dance can be erased with the credit

**Severity:** minor · **State:** accepted · **PRs:** #2251, #2375, #2413

**Where:** packages/compendium_core/lib/src/storage/repositories/dance_repository.dart:3003-3005 and :3136 (_blank); program_repository.dart:2642 (_blank) and :1216 (_deletedStates); choreographer_repository.dart:323-333 (delete, permanent)

Five guards on permanent deletion have no test that fails without them. (1) M17: _blank (purge of a trashed dance that was synced) deletes the dance's dance_interpreters rows. (2) M15: _blank clears barnes_reference. (3) M21: the program _blank clears calendar_event_key. (4) M09: ChoreographerRepository.delete(permanent: true) downgrades to a tombstone when a trashed dance still credits the person as interpreter (the #1357 rule for authors, extended to interpreters by #2251). (5) M23: _deletedStates leaves a permanently deleted program out of calendarEventKeyStates/programDeletedStates, as its doc comment says. Interpreters, other titles/Barnes and calendar keys were all added in this release; the author-credit and title equivalents of the same guards are tested.

**User impact:** None today: the code does all five. A refactor of _blank or of the delete guard could leave permanently deleted text on the device and on every synced peer, or lose an interpreter credit on restore, with a green build.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-02: Restoring a backup or importing a dance is not checked to keep interpreters, other titles, the Barnes reference or a square's new-partner rule

**Severity:** minor · **State:** accepted · **PRs:** #2251, #2375, #2455

**Where:** packages/compendium_core/lib/src/serialization/archive_service.dart:617-619 (_applyRemap); packages/compendium_core/lib/src/imports/import_pipeline.dart:1566-1568, :1582-1584, newPartner lines after :1596 (_rebuildWithIdentity)

(1) M48: when a restore adopts an existing tombstoned person by name, _applyRemap rewrites author ids to the written id, and interpreter ids too. Without the interpreter half the dance keeps an id no row has; per the method's own doc 'the subsequent DanceRepository.create call will surface the dangling reference as its own _guard-caught error', so that dance is not restored. (2) L08/L09/L10: _rebuildWithIdentity carries a source's other titles, Barnes reference and new-partner rule onto both a fresh insert and a linked-over dance. Replacing each with the empty value survives every core import test and the app's import, re-import, archive-intake and share-bundle tests. The existing import_pipeline_test cases (:818-863) cover only the other direction: a source with none keeps the linked-over dance's.

**User impact:** None today. A slip in either function would silently drop fields from restored backups and imported share files. These are the fields this release added, and fields MIG-08/A1-04 already show going missing on other paths.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-03: Sync's handling of interpreter credits and of the first program-template write is untested: a merged person's interpreted dances are not checked to be restamped, an interpreter is not checked to count as a dependency, and the template copy is not checked to leave a peer's template or default alone

**Severity:** minor · **State:** accepted · **PRs:** #2251, #2398

**Where:** packages/compendium_core/lib/src/storage/reference_rewrite.dart:70; packages/compendium_core/lib/src/sync/sync_quarantine.dart:380 (syncRecordReferences); app/lib/src/data/program_templates.dart:383-388 (materializeProgramTemplates)

(1) M13: rewriteLocalReferences (used by sync collision reconciliation and by the user's merge of two people) adds every dance that credits the losing person as interpreter to the set whose updated_at is bumped and whose index the caller rebuilds. Its doc says the bump is needed 'because its serialised content changed without its row being written (§6.5 I1)'. (2) M26: syncRecordReferences lists a dance's interpreterIds as references. That set drives quarantine closure, exclude-imports withholding (sync_storage.dart:1056) and the coordinator's waiting/upload checks (sync_coordinator.dart:3332, :3774). Without it, an imported person credited only as interpreter can be withheld while the dance citing them is published, and a peer then holds the dance back as referencing a missing record. (3) T08 and T05: materializeProgramTemplates writes the migrated Starting-program template and the default only `if (!await settings.contains(...))`. Its doc says this is so a device 'cannot write over, or bring back, what a peer already did'. Making either write unconditional survives the two-device template test.

**User impact:** None today. A regression would show up as two devices holding one updated_at over different dance bodies after a merge (conflicts or silent divergence), as dances held back on peers, or as a peer's edited template or chosen default overwritten when this device first edits its templates.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-04: No test makes a calendar import fail halfway, so the all-or-nothing rollback of new drafts and of applied updates is unguarded, as is the drop of an event listed twice

**Severity:** minor · **State:** accepted · **PRs:** #2413, #2421

**Where:** app/lib/src/data/calendar_import.dart:141 (seen.add), :439 (hardDelete(created)), :559 (undoCalendarUpdates then rethrow); app/lib/src/screens/calendar_import_screen.dart:236 (drafts removed when updates fail)

Commit, Apply updates and the screen that runs both promise all or nothing ('The drafts go too, so Import is all or nothing'). Deleting each rollback survives every calendar test, because no test makes a write fail partway. Separately, buildCalendarImportPreview keeps the first of a VEVENT listed twice ('One feed can list the same occurrence twice'). planCalendarImport does not dedupe, so without that line both copies are offered and importing creates two drafts for one gig.

**User impact:** None today. A regression would leave half an import behind after an error (stray drafts, or some programs moved to new dates and others not), or duplicate drafts from a feed that repeats an event.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-05: The calendar reader's YEARLY rule, its two override paths and the title filter on unreadable series run in no test

**Severity:** minor · **State:** accepted · **PRs:** #2413, #2430

**Where:** packages/compendium_core/lib/src/imports/ical_feed.dart:556 (YEARLY), :895-897 (override whose series is missing), :942-948 (override moved into the window), :909-913 (unreadable series and the title filter)

LCOV showed these lines unexecuted and none of the four mutants is caught. L01: a YEARLY rule matching every day (with the 30-day horizon, one yearly gig becomes about 30 drafts). L02: an override whose series is not in the feed is never offered. L03: an override moved into the window from an occurrence outside it is never offered. L04: an unreadable repeating event that matches the title filter is no longer listed. It then no longer clears canJudgeMissing, so programs from that series can be flagged 'No longer in your calendar'.

**User impact:** None today. These are the paths that real feeds (annual festivals, a moved occurrence of a series) take. A regression would flood the review with drafts, drop moved gigs, or flag live programs as gone.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-06: Every filterable drop-down's open/close arrow is a separate button with no name for screen readers, failing Flutter's labeled-tap-target guideline in three surfaces the a11y probe rendered

**Severity:** minor · **State:** accepted · **PRs:** #2292

**Where:** app/lib/src/widgets/app_dropdown_field.dart:625-650 (DropdownMenu, no trailingIcon label); Flutter 3.47.0 packages/flutter/lib/src/material/dropdown_menu.dart:1435-1460 (_buildDefaultSuffixIcon)

A filterable AppDropdownField is a DropdownMenu with selectOnly false and a focusable field, so DropdownMenu.isButton is false. Flutter then exposes the trailing arrow IconButton as its own semantics node, with no tooltip or label (the ExcludeSemantics around it only excludes when isButton is true). A screen reader lands on an unnamed 'button' beside the field. The repository's own sweep (test/a11y_guidelines_test.dart) applies labeledTapTargetGuideline, but none of the swept screens shows a filterable drop-down at its end state.

**User impact:** TalkBack/VoiceOver users meet an extra unnamed 'button' next to every searchable drop-down (dialect, currency, figure parameters, custom fields, CSV column mapping, matrix columns). It works, but they have to guess what it does. Likely on every phone use of those fields; desktop screen readers too, since the field takes focus there.

**Outcome:** Routed to S16, whose PRs merged: #2581.

## TESTS-07: The CSV import's Progression, Status and Mixer columns are not checked to import the value in the cell

**Severity:** minor · **State:** accepted · **PRs:** #2429

**Where:** packages/compendium_core/lib/src/imports/csv_adapter.dart:491, :507, :514

Always importing the first Progression, the first Status, or the inverted Mixer value survives every CSV test in core and app. LCOV showed the three assignments unexecuted.

**User impact:** None today. A regression would import every mapped spreadsheet's dances with a wrong progression or status, or mixers flipped, with no error.

**Outcome:** Fixed in PR #2574 (merged as 91cc3def).

## TESTS-08: Six controls on new screens are never operated by a test: Repertoire's dance-type chips and Since date, re-ticking a dance in English conversion, Combined view's Show alternates, the calendar title-filter dialog, and ticking a calendar change

**Severity:** nit · **State:** accepted · **PRs:** #2414, #2273, #2531, #2413, #2421

**Where:** app/lib/src/screens/repertoire_screen.dart (_setForm, Since picker); ecd_migration_screen.dart (_selected.add); combined_programs_screen.dart (_showAlternates toggle); settings/calendar_settings_tiles.dart (title filter save); calendar_import_screen.dart (_acceptedChanges.add)

N01: choosing a dance type highlights the chip without reloading. N02: a picked Since date is ignored. N03: re-ticking a dance leaves it unticked. N04: Show alternates does nothing. N05: the title filter is always saved as none. N06: ticking a change that starts unticked never applies it. Each mutant survives the screen's own test file. LCOV showed the handlers unexecuted.

**User impact:** None today. A regression in any of these would ship with a green build.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-09: Four event-rule and suggestion behaviours have no test: a pair with an unfilled placeholder waits, a leading alternate is tried in the what-if, Recently deleted programs do not count as called here, and a split figure column is named in a reason

**Severity:** nit · **State:** accepted · **PRs:** #2521, #2426

**Where:** packages/compendium_core/lib/src/analysis/event_rules.dart:179 and :136; packages/compendium_core/lib/src/storage/repositories/program_repository.dart:1590 (latestCallByDance); packages/compendium_core/lib/src/analysis/program_matrix.dart:1642 (matrixColumnForKey)

M51: a neighbouring pair that includes an unfilled placeholder is skipped ('a pair with it waits until it is filled'). Without the skip, an 'at least N in each pair' rule reports a breach caused only by an empty slot. M55: _calledInstead inserts a leading alternate with no primary 'where it stands'. Without the insert, such an alternate is never blamed. M25: latestCallByDance excludes programs in Recently deleted (calledSlotConditionsSql has no deleted_at clause of its own), so 'called at this venue' suggestions would count a trashed program. L12: a reason about swing:partner or chain:... is labelled as an unknown column. No test calls matrixColumnForKey.

**User impact:** None today. Event rules and suggestions are Experimental. A regression would give wrong warnings or reasons.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-10: Length and value bounds on data arriving from files, sync or stored settings are untested for four fields: a program's calendar fingerprint, flag and event-rule ids, a slot's placeholder search, a template's name, and the Undo prompt's seconds

**Severity:** minor · **State:** accepted · **PRs:** #2421, #2521, #2515, #2398, #2234

**Where:** packages/compendium_core/lib/src/serialization/archive_codec.dart:1008 and :1018; app/lib/src/data/program_templates.dart:203; app/lib/src/data/undo_prompt_duration_scope.dart:21-26

M41: _boundedStringOrNull drops a machine string over 128 code units ('anything that is not a string of at most 128 code units is dropped'). It covers calendarEventFingerprint, calendarFlag and placeholderSearchId. M43: the same cap for event-rule ids. T06: a stored template longer than kMaxProgramTemplateNameLength is refused. U05: only an offered number of seconds, or 0, is accepted for the Undo prompt; anything else reads as the default. Each cap can be removed without a red test. The sibling cap on calendarEventKey (M40) and the event-rule body caps (M38, M39) were CAUGHT.

**User impact:** None today. These decoders sit on trust boundaries (share files, backups, synced settings), so a regression lets an oversized or unexpected value into storage. For U05, a 1-second Undo prompt from a newer build or a hand-edited backup would be honoured.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-11: Eight source-scan guards miss their rule when it is written in another ordinary shape (a line break, a local constant, a sibling API, a new file)

**Severity:** nit · **State:** accepted · **PRs:** #2272, #2224, #2235, #2246, #2292, #2494

**Where:** app/test/theme/radius_tokens_test.dart, spacing_literals_test.dart, typography_weights_test.dart, app_motion_test.dart; app/test/screens/floating_button_role_test.dart; app/test/state_widgets_test.dart:101; app/test/widgets/dropdown_sites_scan_test.dart; app/test/search/host_today_source_test.dart:19-23

Probe files that break each rule (not kept) were added to the app, and the scan stayed green. Radius: `BorderRadius.circular(\n 12,\n)`, a radius behind a condition or a local const, Radius.elliptical (S02, S03). Spacing: `const _pad = 10; EdgeInsets.all(_pad)` (S04). Weights: FontWeight.values[4], FontVariation('wght', 500) (S06). Floating Save: a FilledButton.icon in floatingActionButton (S07), or a FloatingActionButton that is Save when dirty and New otherwise (S08). Error glyph: `Icon(Icons.error_outline, color: c, size: 48)` with an argument before size (S10; the regex at state_widgets_test.dart:101 needs size right after the icon). Drop-downs: AppDropdownField without type arguments (S11), Material DropdownMenu or a PopupMenuButton (S12). Today: a host not in the fixed _hosts list building a filter from DateTime.now() (S13). Dialogs: showGeneralDialog/showAdaptiveDialog with no motion style (S14). The controls (S01, S05, S09, S15: the plain shapes) were CAUGHT, so the scans run and do read lib/.

**User impact:** None today. The rules hold by convention more than by test. S13 matters most: a new search host taking 'today' from DateTime.now() is the time-zone defect class the scan exists for.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.

## TESTS-12: Four small guards have no test: Undo of a theme delete refuses an id that exists again, Undo of a user-figure shorthand refuses one the library would drop, an end time equal to the start is not the next day, and the conflict review shows this device's date for an event rule

**Severity:** nit · **State:** accepted · **PRs:** #2234, #2403, #2521

**Where:** app/lib/src/data/custom_themes_controller.dart:140; app/lib/src/data/shorthand_mappings_controller.dart:339; app/lib/src/editor/program_times.dart:41; packages/compendium_core/lib/src/sync/sync_storage.dart:1852-1855 (recordUpdatedAt, eventRule)

A10: CustomThemesController.restoreDeleted throws when the theme's id exists again (reachable when sync brings the theme back before Undo is tapped). Disabling the check inserts a duplicate. A12: restoreUserFigureAt refuses a shorthand UserFigureShorthands.keeps would drop on the next load. Without that, Undo 'succeeds' and the shorthand silently disappears later. U12: ProgramTimes.endsNextDay uses e < s, 'the same rule as Program.endsNextDay'; e <= s survives. L11: recordUpdatedAt returns null for an event rule, so the conflict choice shows no 'last changed' date for this device's version (display only).

**User impact:** None today.

**Outcome:** Routed to S33, whose PRs merged: #2618, #2619, #2622.
