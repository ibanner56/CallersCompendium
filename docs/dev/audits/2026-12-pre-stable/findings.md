# Findings, pre-stable audit (2026-12-19 to 2026-12-20)

The pre-stable audit read every change from `v0.11.2-beta` (`f30fe224a`) to `main` at `68eb1bd32`, 210 commits and PRs #2879 to #3149, and put twenty items to the maintainer on a decision sheet, a private page in the audit lead's session. This file records, for each item, what the sheet said about where it came from and how it was checked: its origin, where it is, the evidence, the fresh reviewer's verdict, the strongest objection and what was not checked. It also records the sheet's header, the audit lead's summary of the chat answers that the sheet carried, the introductions to its sections, its Coverage section and its footer. The question each item put, the options, and the maintainer's answer are in [maintainer-decisions.md](maintainer-decisions.md), under the same heading.

The item IDs are this sheet's own, F-01 to F-20, and are not the November 2026 pre-release audit's finding IDs of the same shape ([that record](../2026-11-pre-release/findings.md) has its own F-01 to F-12). Cite an item as "pre-stable audit item F-10".

Everything below was written by agents: the audit lead, four area auditors, a parallel audit (F-10 to F-14 began as its RC1 to RC5, not in that order; each card names its own), helpers and three fresh reviewers. No maintainer reviewed it. A paragraph in italics is the agent's that wrote this record. The sheet marks how each finding was established: **Shown** means a test or probe reproduced it on `68eb1bd32`, and **Read** means it was traced in the code only; the reproductions were scratch tests and were not kept. In the sheet's text, "I" is the audit lead and "you" the maintainer; "question N" (and "QN") means a question in [the November decisions record](../2026-11-pre-release/maintainer-decisions.md); and "your answer 4" means chat round 1, question 4 in [maintainer-decisions.md](maintainer-decisions.md). File and line citations are as the sheet gave them, at `68eb1bd32`, and are not kept current.

## The sheet's header

*Word for word, as the audit lead wrote it. "I" is the audit lead and "you" the maintainer.*

**Sheet title: Pre-stable audit: seven should-fix, eleven minor, no blockers**

This sheet asks what to do about each defect found in a code audit of every change from **v0.11.2-beta** (`f30fe224a`, 11 December 2026) to **main** (`68eb1bd32`, 19 December). Full SHAs are in the footer.

The window is **210 commits, PRs #2879 to #3149**, not the 50 (#3067 to #3149) the brief expected. The clone was shallow at a depth of 50, and once fully fetched the tag sits further back. The window includes v1.0.0-beta (#3038, 14 December): 131 of the commits shipped in that beta and 79 have landed since.

Four agents audited separate areas: data and upgrades; figure reading; editors, settings and UI; and programs, Perform and export. I checked each finding myself. A fresh reviewer then saw only the evidence, rejected each finding unless the evidence held, and challenged it on accuracy and on how callers really use the app. **Shown** means a test or probe reproduced the finding on `68eb1bd32`; **read** means it was traced in the code only. Nothing here re-raises a point settled in the 2026-11 pre-release findings or maintainer decisions. “Question N” or “QN” means question N in `docs/dev/audits/2026-11-pre-release/maintainer-decisions.md`.

**Added 20 December: F-10 to F-14.** These come from a parallel audit that read main at `0fae85a7c` (#3099), 34 commits before `68eb1bd32`. It read the code only and never ran it. You asked me to check its five findings and add the ones that survived. I reproduced each one on `68eb1bd32`: two myself, and three by helpers whose key cases I then re-ran. A fresh reviewer then challenged all five. Four survived; one was rejected. Each of those cards names the parallel audit's own ID (RC1 to RC5). My own audit missed F-10 and F-11.

**Added 20 December, later: F-15 to F-20**, from your answer 4. F-15 (the borrowed-figure upgrade) I showed myself. For the three layout observations, a helper measured the full app, and I re-ran each test. Two more problems turned up along the way: F-17 (the date field) and F-18 (the Matrix legend). A third fresh reviewer then challenged all six. It upheld five, widened F-16 and F-17, and agreed that the side-rail overlap (F-20) is not real. Four of the six sit above Android's 2.0× or outside English, where the automated text-size sweep doesn't look. **Main has moved** to `7b2773c1c` (#3150, #3151). Both PRs only change PDF export and add strings, and none of the code cited on any card changed. Line numbers are at `68eb1bd32`; on the new main, F-07's last three French lines are 8 lines lower.

**Every severity and every recommendation on this sheet is Claude's call, not a maintainer decision.** Choose one option on each card; your answers and notes save as you go. **Copy answers as text** marks any answer that differs from the recommendation.

## The sheet's summary of the chat answers

*The sheet carried this block above its cards, added by the audit lead to record the maintainer's chat answers. It is the audit lead's summary, not the maintainer's words; the questions and the maintainer's replies themselves are quoted in [maintainer-decisions.md](maintainer-decisions.md), under "The chat rounds".*

**Decided in chat after the cards, 20 December (your answers)**
- **F-03, how to test it:** option (a). Add a CI step that runs the week strip's test file under New York time, so the test can fail on a daylight-saving bug. The PR changes a CI workflow, so under your merge rules it comes to you rather than being merged by an agent.
- **F-11, what stays pinned:** nothing. The week strip, the dance-type chips and the count line all scroll with the program list.
- **F-01, looking ahead:** yes, as a test-only change (answered later on 20 December). Add a test that fails whenever a figure's snippet key changes without a version bump. F-01 itself stays struck, so walkthrough snippets saved before 1.0 are not migrated.
- **Unexamined items:** yes, check them read-only before stable. That covers the three possible problems seen in passing (under Coverage) and whether the borrowed-figure upgrade can settle a pending “choose a version” item without asking. **Done:** F-15 to F-20.
- **F-15, after the cards:** option (c) of the follow-up question, which replaces the card's strike. No change for stable; fix it before the first release after stable that changes the twin tables. That needs a tracking issue, which the session that writes the durable record will file (your answer, 20 December). Until the fix, ADR-010, `archive_service.dart` and `dance_repository.dart` still say the upgrade outranks only the body it rewrote; the fix makes that true.
- **F-20, scope of your remedy:** confirmed. On Android and iOS in a short window (under 480 px tall, the rule in `docs/design/ux.md`), the Guide button scrolls as the rail's last item instead of being pinned. Desktop and tablets keep it pinned, as #1919 chose.

## The sheet's sections

*The sheet grouped its items under four headings, each with its own introduction, quoted here word for word. Each item below names its section.*

### Blockers: must fix before stable

None. No finding reached the blocker bar: data loss or corruption, wrong data persisted or synced, a crash, a broken upgrade, or a caller at a gig shown wrong information with no way to tell. F-15 can lose one device's edit, but only after a same-second edit on two devices, so the reviewer and I rated it minor; read it and move it up if you disagree. The coverage section says what we looked at and what we would have expected to see if something were that wrong.

### Should-fix

User-visible wrong behaviour with a workaround.

### Minor

Ordered by how many callers it reaches and how much it costs them. Every one has a workaround or is invisible to callers.

### Rejected by the reviewer

The reviewer rejected none of my nine findings. It lowered one severity (F-02, should-fix to minor) and corrected the wording of three (F-06, F-07, F-09); those cards carry the corrections. It rejected one of the parallel audit's five (F-14). Of the item-4 checks, the side-rail observation (F-20) was refuted by the helper, and both I and the third reviewer confirmed the refutation.

## F-10: In program Perform, a tap on the Show walkthrough button's icon goes to the previous dance

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-10.

**Origin:** **Raised by the parallel audit as RC1**, from reading the code. I reproduced it on main, and the reviewer re-ran it.

**Where:** #3079 (17 December). It landed after v1.0.0-beta, so it hasn't been released.
- The button: `perform_card.dart:1486-1500`, inside the card's 24 dp padding (`:317`).
- The edge zones are translucent tap targets placed above the card (`perform_program_screen.dart:2020`, `:2061-2087`).
- Previous and Next restart the slot timer (`:1014-1029`, `:846-852`).
- The existing tests tap the label. Their prose dance is in the first slot, where the left zone does nothing.

**Evidence:** **Shown.** A widget test tapped the icon on the second of two slots:
- At 1400 × 2400 and on a 360 × 780 phone, it went to the previous dance and opened nothing.
- Controls: a tap on the label opened the walkthrough, and a tap on an empty part of the edge still went back.
- On the 360 dp phone with a third slot, a tap 10 dp in from the button's right end went to the next dance.
- The reviewer re-ran it with auto-size on, the app default, at 390 × 844 and 1024 × 768. Same result.

**Reviewer's verdict:** Upheld. Should-fix.

**Strongest objection:** “Only about 32 dp at each end of a button roughly 340 dp wide sends the tap the wrong way. The label, keyboard, screen readers and the toolbar toggle all work, the slot change is visible, and one tap undoes it. What's lost is the slot timer, which resets.”

**Not checked:** A real device. Stage mode and large text: by reading, the card padding and the 56 dp zones are the same in all of them.

## F-11: At iOS's two largest text sizes, the Programs week strip can leave no room for the program list

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-11.

**Origin:** **Raised by the parallel audit as RC3.** Its 360 × 340 example isn't a realistic window; the realistic cases are iPhones held upright.

**Where:** #3093, which landed after v1.0.0-beta. `programs_list_screen.dart:1439-1466`: only the list scrolls; the strip, chips, count and divider are fixed above it. The wrap is at `weekday_header_strip.dart:101-122`.

**Evidence:** **Shown**, in the full app with its navigation bar, real fonts and 20 programs:
- iPhone SE (375 × 667) at 3.12× with chips: the screen overflows by 112 px and the list has 0 dp.
- Controls: 188 dp without chips; 160 dp with chips at 2.35×, where the strip fits on one row; no overflow at 1.0×.
- The reviewer re-ran an iPhone 15 (393 × 852, with its screen insets) at 3.12×: 300 dp without chips, 0 dp with them.

A helper (not re-run by me) put back the strip from before #3093. The same iPhone SE then kept 48 dp with chips, but with the dates clipped, which is what #3093 fixed.

**Reviewer's verdict:** Upheld. Should-fix (accessibility).

**Strongest objection:** “The 0 dp list needs both AX5 and the chip row, which was already about 300 dp tall at that size before #3093. Without chips every iPhone keeps at least 188 dp, and turning the phone is a workaround.”

**Not checked:** A real iPhone. That AX5 is 3.12× in Flutter rests on the repo's own test comment. Weeks with one-digit dates (only 20–26 December was measured). More than two chips. Other languages.

## F-01: Walkthrough snippets saved before 1.0 stop filling in for every balance, roll away and English balance

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-01.

**Where:** #2881 (a roll away gains `where`) and #2886 (a balance gains `formation`), both in v1.0.0-beta. At 68eb1bd32: there is no skip rule for an unstated `where` or `formation` (`snippet_signature.dart:240-293`). Templates: `contra_taxonomy.dart:416`, `:1000`; `ecd_taxonomy.dart:717`. `snippet_library.dart:113` migrates keys only when the stored version isn't 2, and `walkthrough_assembler.dart:15-26` looks up the exact key.

**Evidence:** **Shown.** I computed the key for the same stored figures with the v0.11.2-beta build and with main:
- `balance(who=neighbors)` became `balance(formation=unspecified,who=neighbors)`.
- `roll_away(who=role1s,whom=partners)` gained `where=unspecified`.
- `ecd_balance(…)` gained `formation=unspecified`.

The key version is 2 on both builds. A library saved with the old keys finds nothing for those three figures on main, while a swing control still resolves. The reviewer recomputed the key of all 129 moves: exactly these three changed.

**Reviewer's verdict:** Upheld. Should-fix.

**Strongest objection:** “Nothing is lost: the text is still listed in Settings ▸ Walkthrough snippets. Per-figure overrides and walkthroughs already written into dances are untouched. Only the reusable default stops matching, and the caller can retype it.”

**Not checked:** The app end to end. How many callers keep a snippet library. Keys for figures with non-default parameters: the 129-move dump used each move's entry parameters.

## F-12: Opening a guide heading from Find or a link can leave it off screen while screenshots above it load

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-12.

**Origin:** **Raised by the parallel audit as RC4**, against #3091. The bug is older than that PR: v1.0.0-beta does the same for links between guides.

**Where:** Already in v1.0.0-beta, through links; #3091 added Find as a second way in.
- `user_guide_doc_view.dart:166-194` scrolls once, after the first layout.
- The late-layout correction covers only Back (`:235-255`, `:296-304`).
- Images have no reserved size (`:485-523`).

**Evidence:** **Shown.** With an empty image cache at 800 × 600, **Find** ▸ **All guides** ▸ “Add a dance” left the heading at y 967 in a view ending at 600. Control: with the screenshots already loaded it landed at the top (y 65). The helper and the reviewer each reproduced it through a link too, and the helper also on a worktree at v1.0.0-beta.

**Reviewer's verdict:** Upheld, but older than #3091, not a regression from it. Should-fix, low.

**Strongest objection:** “It has shipped since the beta through links; #3091 inherited it. It's guide reading, not stage use, and the reader scrolls down.”

**Not checked:** How long images take to decode on a real device. Screen readers.

## F-17: In French and German, the Program builder's date field squeezes “No date set” into a narrow column at large text

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-17.

**Origin:** **Seen in passing** during the item-4 checks you asked for (your answer 4). The reviewer found it is worse than the overflow first reported.

**Where:** `program_editor_screen.dart:5611`: a `Row` with the text in an `Expanded` beside a `TextButton.icon`. It dates from #31 and is identical at v0.11.2-beta, so it is older than the window.

**Evidence:** **Shown.** The reviewer ran the full app in English, French and German, with and without a date, and saved screenshots, which I looked at. I re-ran the German and English cases on a 360 dp phone at 2.0×. German: the text is 45 dp wide and the field 320 dp tall. English control: 40 dp tall. The French 18 dp overflow also showed up in my own run of the floating-button test (F-16).

**Reviewer's verdict:** Upheld. Should-fix (accessibility); the reviewer's severity, which I share.

**Strongest objection:** “The button works at every size, and nobody needs to read ‘No date set’ to set a date.”

**Not checked:** A real device. Danish, Dutch and Japanese. Seen in passing, not followed up: Flutter's own date picker overflows by 24 dp at 320 dp and the largest size.

## F-16: At the largest text sizes, floating buttons such as New program run off the screen; in French and German their labels are cut

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-16.

**Origin:** **Seen in passing by the F-11 helper** (listed under Coverage), and checked at your request (your answer 4). The reviewer found it reaches every labelled floating button, not only New program.

**Where:** `adaptive_fab.dart:38-42`: `isExtended` depends only on the window's height. It is used by 11 screens, for example `programs_list_screen.dart:1094-1103`, `program_summary_screen.dart:1016-1022` and `venue_manager_screen.dart:216`. Older than the window: #31 and #2268.

**Evidence:** **Shown.** In the full app I measured New program at 320, 360, 375, 393, 430, 820 and 1024 dp in English, French and German, and looked at the French screenshot. The reviewer measured 9 of the 11 buttons in a bare screen. Its figures for New program matched the full app's. I re-ran its 440 dp case. Controls: English fits at 375 dp and wider at every size; at 320 dp it fits up to 2.35×.

**Reviewer's verdict:** Upheld. Should-fix (accessibility). The reviewer widened it from one button at 320 dp to every labelled floating button, in French and German on every iPhone.

**Strongest objection:** “Every button still works and reads its name aloud. In English, only a 320-point window loses text, and the French and German cases need the two largest sizes.”

**Not checked:** A real device. Other languages. The New rule button. Landscape.

## F-18: On small iPhones at the largest text size, the Matrix tab's legend leaves no room for the matrix

**Sheet section:** Should-fix. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-18.

**Origin:** **Seen in passing** during the item-4 checks you asked for (your answer 4).

**Where:** `program_matrix_table.dart:285-290`: the legend, a divider and the matrix in a `Column`, with only the matrix in an `Expanded`. The legend line is from #3139, which landed after v1.0.0-beta. The compact view for narrow windows sits inside the same `Expanded`, so it doesn't help.

**Evidence:** **Shown.** In the full app I measured the room left for the matrix on main at 3.12×. 375 dp: +102 dp with a dance holding figures, −2 dp with a notes-only dance. 320 dp: −97 and −201 dp. The reviewer re-ran these and added 2.0× and 2.35×. It also ran the same cases at v1.0.0-beta: −97 dp at 320 dp and +102 dp at 375 dp, with or without figures.

**Reviewer's verdict:** Upheld. The reviewer split it: should-fix for the matrix hidden at 320 dp, which is older than #3139, and minor for #3139 extending it to 375 dp.

**Strongest objection:** “The largest size in a 320-point window is the rarest setup the app supports, and the matrix PDF shows the same grid.”

**Not checked:** A real device. The caption under the matrix about omitted free text also takes height; it wasn't measured. Landscape has less height, so it should be worse.

## F-02: A synced device still on 0.11 is asked to choose a version for each dance the update tidied

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-02.

**Where:** The unstamped one-time passes from #2881, #2900, #2929, #2884 and the English turn single migration, all in v1.0.0-beta: `repositories.dart:3078`, `:3117-3170`, `:3235`, `:3278`, `:3384`. A body that differs from the last synced one is uploaded (`sync_merge.dart:686`). For roll aways, #2881's read rule alone already changes the uploaded body.

**Evidence:** **Shown** at the sync-engine level, on both builds:
- On main, a tidied roll away uploads at its unchanged timestamp, and only its figures differ.
- On the v0.11.2-beta engine, the same pair goes to review, for a roll away and for an English set. Identical copies get no action (control).

The reviewer checked that real sync builds and admits bodies the same way. Nobody ran it end to end through two databases and a server.

**Reviewer's verdict:** Upheld at a lower severity: minor (proposed should-fix). The reviewer added the permanent-undo harm described above.

**Strongest objection:** “The prompts come from a mixed-version state the guide already tells callers to avoid. They clear with one tap, and no meaning changes whichever copy is kept. The same release already shipped them to every beta user.”

**Not checked:** How the 0.11 review screen shows these pairs. What happens to queued items once the old device updates. A real two-device session.

## F-03: In daylight-saving weeks, the Programs week strip shows a wrong date and drops gig dots

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-03.

**Where:** Pre-existing, from #684 (July 2026). #3089/#3093 rewrote the widget inside this window and kept it. `weekday_header_strip.dart:47-49` and `:56-59` step through the week in 24-hour units on a local time, and `:69` compares each cell exactly against midnight.

**Evidence:** **Shown.** I re-ran a widget test under `TZ=America/New_York`: it gave 7, 9, 10 … on 11 March, no dot for Saturday 14 March, and 1, 1, 2 … on 1 November. The same file passes under UTC, which shows the test itself works. The existing tests use only July dates.

**More** *(an illustration on the sheet, flattened to text when it was copied)*: Strip as drawn: S 7, M 9, T 10, W 11, T 12, F 13, S 14.

**Wed 11 March, New York:** the first cell should read 8.

Strip as drawn: S 1, M 1, T 2, W 3, T 4, F 5, S 6.

**Sun 1 November, New York:** should read 1 to 7.

Illustration, not a render of the app.

**Reviewer's verdict:** Upheld. Minor, pre-existing.

**Strongest objection:** “It predates the window (since #684 in July 2026). It's a glanceable header the programme list beneath it contradicts, so nobody is misled about a gig.”

**Not checked:** Zones whose clocks change at midnight. A real device's time-zone data.

## F-04: Re-check needs two runs to read the English half of a contra “while” line

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-04.

**Where:** #2932 added the second look at each half (12 December). #2953 threaded borrowing through Re-check the next day but missed this one call. `reparse_custom_figures.dart:366-375` passes no `borrowFor` or `counterparts`; every other call site in the file does.

**Evidence:** **Shown.** I re-ran three lines: “… while twos siding”, “… || twos turn single” and “… while twos set”. In each, the first run leaves the English half as text and the second upgrades it. The auditor added the two arguments in a scratch copy: the repro then passed, and three related test files stayed green.

**Reviewer's verdict:** Upheld. Minor.

**Strongest objection:** “The Re-check preview counts what is left, so a caller who reopens it sees the one remaining figure and finishes. And the lines that trigger it are rare in real contra imports.”

**Not checked:** Square dances. How often such lines occur in real imports. The Re-check screen itself.

## F-05: Settings search shows results with the same words, so you can't tell which one you'll open

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-05.

**Where:** #2971 (Settings search, v1.0.0-beta) shows a result as its label and section only, deliberately per the entry's doc comment (`settings_screen.dart:596-604`). #3059 moved card fields, shared fields and filters from Defaults to Collection, which turned the earlier “Authors / Defaults” pair into a third “Authors / Collection” (`settings_search.dart:283`, `:346`, `:404`). #3059's body says it fixed duplicate labels for scrolling to the row, not for the list.

**Evidence:** **Shown.** I ran a test over the English search index: it lists the identical lines above. The two “Custom Figures” results mirror the pane itself, a switch under a heading of the same name, so that pair may be by design.

**More** *(an illustration on the sheet, flattened to text when it was copied)*: **Authors**Collection**Authors**Collection**Authors**Collection

Search “Authors”: three results that read alike.

Illustration, not a render of the app.

**Reviewer's verdict:** Upheld. Minor.

**Strongest objection:** “Every result does exactly what it should, and the row it opens shows which one it was. Telling the rows apart is a UX design change (adding the group as a subtitle), not a coding error.”

**Not checked:** Real screen readers. Other languages (likely the same).

## F-19: From the third-largest iOS text size up, the Program builder's Build and Matrix tab labels overflow their bar

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-19.

**Origin:** **Seen in passing by the F-11 helper** (listed under Coverage), and checked at your request (your answer 4). It isn't specific to 320 dp windows, as first reported.

**Where:** `program_editor_screen.dart:4205-4217`: tabs with an icon and text, the only such tabs in the app. material_ui's `tabs.dart` gives them a fixed 72 dp height (the `Column` at `:218`). Older than the window: #37. The automated text-size sweep stops at 2.0×.

**Evidence:** **Shown.** I re-ran the helper's full-app test at seven sizes: 16 dp at 3.12× on 320, 375, 430 and 1100 dp windows; 9 dp at 2.76×; 1 dp at 2.35×; none at 2.0× or 2.2×. The reviewer reproduced it and added the French cases.

**Reviewer's verdict:** Upheld. Minor.

**Strongest objection:** “The tabs work at every size. The overlap is an underline crossing the bottom of two short words, and only a faded label loses any text.”

**Not checked:** A real device. Languages other than French.

## F-06: A Caller's Box “stay put” roll away that arrives from a not-yet-updated device keeps the wrong reading

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-06.

**Where:** #2900 (v1.0.0-beta). The repair runs behind a one-time marker (`repositories.dart:3012`), and nothing on the sync, share-file or link paths repairs. The arriving flag is read as a half sashay.

**Evidence:** **Read** only: traced by the auditor and the reviewer, not run. The reviewer corrected the auditor's “never repaired”: the review path heals it once the old device updates, except through a share file or link, or after an edit.

**Reviewer's verdict:** Upheld with a correction. Minor.

**Strongest objection:** “Repairing on receipt would break the sync admission rule that a receiver never rewrites content named by the sender's hash. The gap was disclosed, and it heals through review once the old device updates.”

**Not checked:** The share-file and dance-link paths. The review prompt after the old device updates.

## F-15: The borrowed-figure upgrade can settle a pending “choose a version” item without asking, and the other device's edit is lost

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-15.

**Origin:** **Checked at your request** (your answer 4). Coverage listed it as considered but not established. It is now shown.

**Where:** #2993, shipped in v1.0.0-beta.
- The upgrade picks dances by their figures only and never looks at the queue: `dance_repository.dart:4142-4205`.
- Each sync re-derives the waiting choices and drops any the merge no longer raises: `sync_storage.dart:1860-1958`.
- Its callers: the startup pass (`repositories.dart:1215-1265`), the pass after each sync that applies a dance (`sync_runtime.dart:151`), and archive restore (`archive_service.dart:273`).

**Evidence:** **Shown** at the sync-engine level. The setup is a same-second tie on an English dance holding circle, with a different title on the other device.
- Before the upgrade: queued and listed.
- After it: the next merge uploads this device's copy, and nothing is queued.
- Controls: the same tie without the upgrade, and a dance the upgrade doesn't change. Both keep the choice.
- The reviewer ran it through the real startup pass with every one-time repair owed, as for a 0.11 database, with and without a sync baseline. Same result.
- The reviewer also ran the other device's side: it downloads this device's copy and asks nothing.

No real 0.11 database file and no two real devices were used.

**Reviewer's verdict:** Upheld at minor, the reviewer's call, which I share. It is rare now, but when it happens an edit is lost without a word, and it can recur with every twin-table change.

**Strongest objection:** “It needs two devices editing one dance in the same second. And any later edit of a tied dance already settles the choice by last-writer-wins.”

**Not checked:** A real 0.11 database file. Two real devices. The archive-restore path (read only). By reading only: between the upgrade and the next sync, the choice is still listed but can't be decided.

## F-07: French hints send you to “Réglages ▸ …”, but the French screen is called “Paramètres”

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-07.

**Where:** Introduced before the window by #2283 (November 2026). #3059 rewrote two of the strings and kept the word. The hints are at `app_fr.arb:4235`, `5199`, `8537`, `11181`, `13061` and `13517`; the headings are at `:43`, `:371` and `:399`. The macOS menu item “Réglages…” and the references to the iPhone's Settings app are right.

**Evidence:** **Read** (a grep of main and the tag). The reviewer found a sixth hint the auditor missed.

**Reviewer's verdict:** Upheld. Minor, pre-existing, very low impact.

**Strongest objection:** “The two words are synonyms every French user knows, and the app itself uses 'Réglages' for the macOS menu item. The window only carried the wording forward.”

**Not checked:** Whether a French reviewer chose “Réglages” on purpose.

## F-08: A new preflight self-test can fail on a slow machine because it checks elapsed time

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-08.

**Where:** #2960 (13 December), kept by #3112. `tools/test_preflight.py:4750`. The same test already checks the early-stop message and that the runner was stopped, so the time check adds nothing.

**Evidence:** **Read.** The reviewer timed one run at 2.4 seconds, a margin of about 20×.

**Reviewer's verdict:** Upheld. Minor.

**Strongest objection:** “With a 20× margin, mostly spent in 1-second polling sleeps, it fails only under extreme load. The maintainer accepted a one-minute limit in Q91's follow-up 1.”

**Not checked:** Whether it has ever flaked in CI.

## F-09: A dance-editor comment says the phrase rows are only for other dance forms; since #3138 English dances use them too

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-09.

**Where:** #3138.

**Evidence:** **Read.** The reviewer corrected the auditor's wording: the “English dances” half is still true, and the “other forms” half is the stale one.

**Reviewer's verdict:** Upheld with a correction. Minor.

**Strongest objection:** “The comment describes who calls the method, not what it does. Nothing behaves differently.”

**Not checked:** Nothing further.

## F-13: Settings search could land above three Collection settings if saved searches load very slowly

**Sheet section:** Minor. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-13.

**Origin:** **Raised by the parallel audit as RC5.** The mechanism is real, but no realistic setup was shown to trigger it.

**Where:** #3059, which landed after v1.0.0-beta, moved the three groups below the saved searches; in the beta nothing searchable sat below them.
- `collection_section.dart:77-114` and `:301-351`.
- `settings_reveal.dart:157-174` stops after two identical frames.

**Evidence:** **Shown only with an artificially held read.** The setting was on screen before the read arrived and off screen after it. With an immediate read it stayed on screen (control). The helper and the reviewer measured the window differently, about 6 frames against about 9 counted from the tap, but both put it over 100 ms. The read times come from a test database on this machine, not a phone.

**Reviewer's verdict:** Plausible but unproven. Minor.

**Strongest objection:** “No realistic configuration was shown to lose the target. It needs a contended or very slow read, and even then the setting sits a few rows lower.”

**Not checked:** A phone in release mode, especially a slow one at 120 Hz with many saved searches. A failed read.

## F-14: A restored old draft stops warning about newer changes once its roll aways are confirmed

**Sheet section:** Rejected by the reviewer. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-14.

**Origin:** **Raised by the parallel audit as RC2**, against #3046.

**Where:**

- `dance_editor_screen.dart:1001-1011`.
- `dance_editor_controller.dart:1978-1995`: every draft write records the version of the dance the editor is open on.
- `:1333`: a restore marks the editor as changed.
- `:1946-1958`: closing the app writes a changed editor's draft.

**Evidence:** **Shown.** After the confirmation, the stored draft records the newer version and a second recovery doesn't warn. Controls: one ordinary edit after a restore gives the same result, a path that predates #3046; restoring with no edit keeps the warning. The reviewer added the case of closing the app on a computer with no edit, which re-bases the draft too.

**Reviewer's verdict:** Rejected as a regression.

**Strongest objection:** “Re-basing is how drafts are designed: every draft write records the version of the dance the editor is open on, and has since #1996, before the beta. An ordinary edit after a restore does the same, and so does closing the app on a computer. The warning you saw and accepted at restore is what AUTH-10 asked for. #3046 adds one more write, after you've made an explicit choice.”

## F-20: In the side rail on a landscape phone at large text, tapping Programs opens the Guide

**Sheet section:** Rejected by the reviewer. The question, the options and the maintainer's answer: [maintainer-decisions.md](maintainer-decisions.md), F-20.

**Origin:** **Seen in passing by the F-11 helper** (listed under Coverage), and checked at your request (your answer 4).

**Where:** `app_shell.dart:543-557`: the rail scrolls, with the Guide button pinned below it (#1919, older than the window).

**Evidence:** **Shown not to overlap.** Programs had scrolled out of view. Its label is at y 308–340, below a rail viewport that ends at 264, and the Guide button is pinned below that, at 272–348. The test tapped the hidden label's centre, which is where the Guide button really is. Once the rail is scrolled, Programs and Settings open correctly. The helper, I and the reviewer each ran it.

**Reviewer's verdict:** Rejected as stated: there's no overlap. A side observation, minor if raised: on that phone, Settings is below the fold even at normal text size, and phones show no scrollbar, so nothing hints that the rail scrolls. #1919 chose the scrolling rail on purpose; a scroll hint wasn't discussed.

**Strongest objection:** “A user taps what they see, and what they see there is the Guide button. The rail was made to scroll on purpose.”

## Coverage

*The sheet's Coverage section, word for word. Its tables and lists were flattened to text when it was copied, so each line below was a row or an item.*

This section has no questions. It covers what the audit looked at, what it couldn't, and what we would have expected to see if something were badly wrong.

### Read closely

Data and upgrades. Every one-time upgrade pass: its order, its marker and whether it can run twice ( repositories.dart 916–1265 and 2816–3420). Every repair in dance_repository.dart . Archive restore and its repairs. The schema v43 migration (tempo and beats per bar). Sync and archive codecs for the new fields, the sync allow-list, and the privacy and settings registries. The equal-timestamp sync rules on both builds. Snippet keys. The editor draft format. The borrowed-figure upgrade pass.

Figure reading. ADR-010 (figures borrowed across dance forms) in full against the readers that implement it. Re-check unrecognised figures. The square name reader. Search folding. The crash guard round the figure readers. Roll-away and stay-put display.

Render-and-read-back sweeps , run on both builds: each figure is rendered as text and typed back in. English single parameters: 8,639 figures, 0 regressions. English pairs: 70,181, 0 new regressions. Square: 994. Borrowed figures for every form and lender. Contra pairs over the 31 moves this window touched: 7,529, with 2 regressions, both unrealistic roll-away combinations. Searchable text, base against main: 59 changes, all English and all deliberate, rebuilt once on upgrade.

Editors, settings and UI. All 161 Settings search entries against the headings they reveal. Every “Settings ▸ …” path in the user guide, and every guide link (none broken). The bundled guide matches docs/user byte for byte. Ctrl/Cmd-F on every screen. The draft round trip, including the new fields. Bar-timing rescale against questions 14, 48, 64 and 74. The restore dialog. The theme-contrast test (34 schemes; it can fail).

Programs, Perform and export. Alternates in the builder (#3134, #3139, #3146). Save from Matrix (#3078). Perform resume (#3067, #3092), checked against your answers on the UX sheet (B01). Esc order and walkthrough (#3125, #3145). PDF keep-together (#3147). Programs CSV (#3080). Choosing a dance on online import (#3143). Import review (#3127, #3142): the question 58 warning and the question 9 notice are still on all three paths. Calendar identity (#3039; its tests are independent of time zone). The week strip (#3093).

The lead. Tools and CI changes. All 58 pending changelog fragments, checked against each other and against the code; the only contradiction is the one in F-02. Your UX-sheet answers against the shipped strings, all consistent. python3 tools/preflight.py --fast on 68eb1bd32 : 54 steps ok, 0 skipped.

### The parallel audit's five findings (added 20 December)

RC1 → F-10 and RC2 → F-14: I reproduced these myself with scratch tests, each with a control. For F-14, the control shows the same result on a path that predates #3046.

RC3 → F-11: a helper measured the full app at about 60 combinations of window size, text size, dance-type chips and screen insets, plus the same cases with the strip from before #3093. I re-ran its seven pinned cases on main. The reviewer added an iPhone 15 case.

RC4 → F-12 and RC5 → F-13: a helper reproduced these, ran F-12 against v1.0.0-beta, and timed real saved-search reads. I re-ran the main case and its control for each.

Why my audit missed F-10 and F-11: my programs-and-Perform auditor read #3079 and #3093 closely. Nobody tapped the edge of the new button, or measured a short, narrow window at the largest text size.

Seen in passing by the F-11 helper, now checked (your answer 4): the side-rail overlap is F-20 (rejected), the New program button is F-16, and the builder tabs are F-19.

### The item-4 checks (added 20 December)

F-15: I traced the upgrade's three callers and the queue's reconciliation, and showed it in a core test with two controls. The reviewer extended it through the real startup pass and checked the other device's side. I computed the twin-table fingerprint on v1.0.0-beta and main: identical.

F-16, F-19 and F-20: a helper measured the full app at about 35 combinations of window, text size and language, at main and at v1.0.0-beta. I re-ran all three test files on main. The reviewer re-ran them and probed the other floating buttons.

F-17 and F-18: seen in the helper's runs. I measured F-18 with and without figures and re-ran F-17's German and English cases. The reviewer ran F-18 at v1.0.0-beta.

Seen in passing, not investigated: Flutter's own date picker overflows by 24 dp at 320 dp and the largest size. The French bottom bar breaks “Programmes” mid-word at 375 dp and the largest size. The Matrix tab's omitted-text caption also takes height (see F-18).

### Skimmed only

#2957 (count formats), #3063, rubric verification.dart , individual Caller's Box readers beyond what the sweeps exercised, ContraDB and CSV importer fixtures, square v2 beyond the name reader.

The data side of #2926, #3018 and #3028–#3035. Perform state keys (#3049, #3067, #3092; session only).

#3041, #3044, #3047, #3051, #3053, #3055, #3058, #3068 and #3124. Dance-detail rendering. #2904, #2909, #2930, #2948, #3027, #3062, #3083, #3103 and #3111. Nav-bar layout (#2974, #2991). Floating-button clearance (#3122).

Not read: the Perform swap and adjust sheets beyond their captions; the calling-card and matrix PDFs; Dance Organiser internals; the server's admission rules beyond the allow-list; iOS and Android OS backup.

### Needs a device or platform we didn't have

Screen readers (TalkBack, VoiceOver), large text on a 320 dp screen, the feel of dragging in nested reorder lists, Android Back against Esc on hardware, the macOS menu bar, printed or opened PDFs, custom themes.

The 0.11 review screen for F-02 (tested at the sync-engine level only).

### Upgrade and persisted-data paths not tested end to end

A real v0.10 or v0.11 database file upgraded on disk to main. The passes were traced and tested at the engine level only.

A real two-device Device Sync session across versions. Only the merge engine was tested, on both builds.

A share file from v1.0.0-beta (archive v9) opened in 0.11: read only. The changelog documents its warning.

Release-build behaviour of the crash guard round the figure readers: read only.

### What we'd have expected to see if something were badly wrong (and didn't)

An upgrade pass re-running on every launch, or writing its marker before it succeeds. None: every pass writes its marker after the rewrite and index rebuild, in the same transaction.

A new column or settings key missing its privacy classification or its sync allow-list entry. None: the ratchets pass, and all three privacy axes were checked by hand.

Searchable text for stored figures changing without a rebuild. All 59 changes are covered by the English v2 rebuild marker.

Figures that no longer read back after the taxonomy bumps. None realistic in about 87,000 rendered figures.

A test that depends on the date, time zone or locale. One was found (F-03's widget is only tested in July, so its bug never showed). The calendar and offset tests added in the window are fixed-date and can fail.

### Candidates dropped before review

The auditors dropped these (I dropped one) before the reviewer saw anything. They are listed so nobody has to re-derive them.

Considered but not established at the time; now shown as F-15: the borrowed-figure upgrade pass (#2993) re-stamps a dance that is already waiting in the “choose a version” queue. It might settle that choice without asking. The data auditor couldn't trace how the queued item is reconciled afterwards, and it needs a pending conflict plus a fully mapped borrowed figure on the same dance at upgrade time. It wasn't raised then. You asked for it to be checked, and it is now F-15.

Already present at v0.11.2-beta: mirror pull by with a where ; several English parameters that don't read back (shoulder on heys, tandem reel where , poussette style); a PDF note taller than a page; a lone same-source match importing as a duplicate; the second alternate of an orphan run not being indented.

By design or already ruled: lender order for borrowed figures (ADR-010 §4 and §9); the square name reader's limits (ADR-007 §9); ecd_balance_ring ; the session dialect resetting on resume; slot timers on swap (question 12, B01); Key and square fields hidden but saved (#3138); program import using the first candidate; unreadable figures reported as “differs” (#1347); the choreography check being contra only (ADR-008 §3.5); the #3124 subtitle wording.

Too rare or theoretical: tempo and beats per bar merging when the newest copy holds only one of them (question 37); two unrealistic roll-away combinations; English figure eights crossing to non-couples; a Completer shared by Save from Matrix and Review; a group taller than a page getting no “continued” title.

Checked and consistent: Device Sync search visibility; same-label rows revealing the right one; draft upgrade and downgrade; typed text kept through copy, confirm and live references; the CSV count and pay column; import-review choices keyed by row; search folding on both sides; every mirrorSideParams caller; the import-review 20-second deadline loop (it waits on a condition, as question 91 allows).

Dropped by me: two changelog fragments that both announce the darker Everforest Light text. That is redundant, not wrong.

## The sheet's footer

*Word for word.*

Window: v0.11.2-beta f30fe224a5e34fcce7c7a2f2fe22c497bd2f8b9a to origin/main 68eb1bd32335b45cd69da5a1a7bc9e75180d13dc : 210 commits, PRs #2879–#3149, fetched with full history on 19 December 2026.

Sources: the repository at those two commits; docs/dev/audits/2026-11-pre-release/findings.md and maintainer-decisions.md ; docs/dev/agents/verification.md ; ADR-010; the user guides and changelog lines cited on each card; PR bodies; your answers on the UX audit sheet (B01, B03, B08, X1). The reproductions were scratch tests, run and then deleted. Nothing was committed, pushed or filed.

Measured on 19 December 2026, last re-run at 19:50 UTC. F-10 to F-14 were measured on 20 December 2026 against the same commit, 68eb1bd32 ; main had not moved. Their source is a parallel audit's report, which read 0fae85a7c ; you supplied it, and it had not been checked. F-15 to F-20 were measured on 20 December 2026 against 68eb1bd32 . Main then moved to 7b2773c1c (#3150, #3151); neither PR touches the code cited on any card.

Written by agents. The findings, severities and recommendations were written by agents: four area auditors, the lead session and a fresh reviewer, for F-10 to F-14 a parallel audit, two helpers and a second fresh reviewer, and for F-15 to F-20 one helper and a third fresh reviewer. No maintainer has reviewed them.
