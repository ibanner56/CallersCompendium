# Maintainer decisions, pre-stable audit (2026-12-19 to 2026-12-21)

The pre-stable audit read every change from `v0.11.2-beta` (`f30fe224a`) to `main` at `68eb1bd32`, 210 commits and PRs #2879 to #3149, before the first stable release. Its decision sheet, a private page in the audit lead's session, put twenty items to the maintainer, F-01 to F-20; its findings and their evidence are in [findings.md](findings.md). The maintainer (ibanner56) answered every item on the sheet between 2026-12-20 04:58 UTC and 2026-12-20 23:05 UTC, and five rounds of follow-up questions in the audit lead's chat between 2026-12-20 15:14 UTC and 2026-12-21 00:08 UTC.

The item IDs are this sheet's own. They are not the November 2026 pre-release audit's finding IDs of the same shape: F-01 to F-12 name other findings in [the November findings record](../2026-11-pre-release/findings.md). To cite an item here without ambiguity, write "pre-stable audit item F-10"; each has a heading below. Cite a chat question by its round, as "chat round 3, question 1".

Each item entry gives the item as the sheet put it, word for word: its title, what happens and what was intended, the options it offered and the recommendation. Then come the maintainer's answer, with the time the sheet's storage saved it (UTC) and *(differs from the recommendation)* where it does; the maintainer's note, verbatim, where they left one; and the issue that carries the work. Where a chat answer later changed or added to an item's answer, a paragraph says so and names the round. After the items, each chat round quotes the audit lead's numbered questions and the maintainer's whole reply, word for word.

Every finding, severity, recommendation, option and question was written by agents: the audit lead, area auditors, a parallel audit, helpers and fresh reviewers. The maintainer's words are only their answer on each card, their notes and their chat replies. A paragraph in italics is the agent's that wrote this record, not the maintainer's. In the sheet's text, "I" is the audit lead and "you" the maintainer; "question N" (and "QN") means a question in [the November decisions record](../2026-11-pre-release/maintainer-decisions.md); and "your answer 4" means chat round 1, question 4. File and line citations in the sheet's text are as the sheet gave them, at `68eb1bd32`, and are not kept current.

## F-10: In program Perform, a tap on the Show walkthrough button's icon goes to the previous dance

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-10.

**What happens:** A dance with no figures but a walkthrough shows a **Show walkthrough** button on its Perform card. In program Perform, the left and right 56 dp of the screen are the edge zones that change dance, and they lie on top of the card.
- The button starts 24 dp from the left edge. A tap on its book icon, or anywhere in its first 32 dp, goes back one dance and restarts that dance's slot timer at 0:00. The walkthrough doesn't open.
- On a phone the button also reaches into the right-hand zone, so a tap on its right end moves to the next dance when there is one.
- A tap on the middle of the label works.

Single-dance Perform has no edge zones and isn't affected.

**What was intended:** #3079 adds a button “opening the existing overlay”. `docs/user/perform.md:195` presents the edge zones as places to tap, and says nothing about a card control sharing them. The nearest ruling is your decision of 18 December on the open walkthrough (#3117): a tap shouldn't act on the layer below what's in front. It doesn't cover this button.

**Options (as the sheet put them):**

- (a1) Take it: keep the button clear of the edge zones. Indent the walkthrough button so neither end sits in a 56 dp zone at any width. Add a test that taps its icon and both ends on a middle slot. Scope: `perform_card.dart` and one test. Cost: about an hour.
- (a2) Take it: let a control under the finger win over the edge zones. Change the edge zones so a tap that lands on a button belongs to the button, which also covers any control added to the card later. Scope: the edge zones in `perform_program_screen.dart`, and tests. Cost: a few hours, and it changes the gesture code every slot change goes through.
- (b) Defer: ship stable with it. Callers who teach from a walkthrough-only dance can be sent to the wrong dance on stage and lose its slot timer. The release notes would need a line saying to tap the button's label.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a1). Why: It's a new control on a stage screen that sends a caller to the wrong dance. (a1) fixes it without touching the gesture code every slot change depends on.

**Maintainer's answer on the sheet:** (a1) Take it: keep the button clear of the edge zones. Saved 2026-12-20T04:58:06.984Z (sheet storage timestamp, UTC).

**Work issue:** #3154

## F-11: At iOS's two largest text sizes, the Programs week strip can leave no room for the program list

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-11.

**What happens:** At iOS's largest accessibility text sizes (AX4 and AX5), the week strip on a phone wraps to two rows, 248 dp tall. It stays fixed above the list, with the dance-type chips and the count line.
- On an iPhone SE, 13 mini or 15 at the largest size, when your programs mix dance types (so the chips show), the list gets no height. No program can be reached from it.
- Without the chips, every iPhone keeps a list but loses 160 dp of it. An iPhone SE is left with 188 dp, and one program row is 390 dp tall at that size.
- A Plus or Pro Max on its side keeps 51–83 dp.

Android's largest setting (2.0×) doesn't wrap the strip on ordinary phones. The workaround is a smaller text size.

**What was intended:** The release checklist's text-size gate (`docs/dev/release-checklist.md:251-261`) tests iOS at its largest accessibility size and requires that “layouts reflow instead of overflowing off-screen”. It doesn't name the Programs list, but on a phone that list is the way into the Program builder, which it does name. You approved the 4 + 3 wrap itself (#3093's body), not a list with no height. #3093's known limits measured a phone on its side and an iPad pane only.

**Options (as the sheet put them):**

- (a) Take it: let the strip, chips and count scroll with the list. Make them the list's first items, so their height costs scrolling rather than the list's room. Whether anything stays pinned is your call. Test the full screen at iPhone SE size, 3.12×, with chips. Scope: `programs_list_screen.dart` and `programs_list_text_scale_test.dart`. Cost: half a day. It touches the same screen as F-03, so land them one after the other.
- (b) Defer: list it as a known limit. iPhone callers at the two largest text sizes who call more than one dance type can't reach their programs from this list. The release notes and the text-size gate's record would need to say so, since the gate otherwise fails here.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It fails the release's own iOS text-size check on the way into the Program builder, it's new since the beta, and the fix changes layout only.

**Maintainer's answer on the sheet:** (a) Take it: let the strip, chips and count scroll with the list. Saved 2026-12-20T04:59:47.938Z (sheet storage timestamp, UTC).

**Maintainer's note, verbatim:** "Let them"

*Chat round 1, question 2 asked the maintainer to confirm that their note "Let them" means the strip, the dance-type chips and the count line all scroll with the list, with none pinned. They answered "Yes".*

**Work issue:** #3153

## F-01: Walkthrough snippets saved before 1.0 stop filling in for every balance, roll away and English balance

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-01.

**What happens:** A caller who saved walkthrough snippets before v1.0.0-beta updates. **Fill from snippets** now leaves out every balance, roll away and English balance, and the snippet field on each of those figures is empty. The saved text is still listed in Settings, but nothing matches it any more. Typing it again saves a second entry beside the old one, which may read the same. Every other figure still finds its snippet, and walkthroughs already written into dances are untouched.

**What was intended:** The key contract in `snippet_signature.dart:10-16`: “bump this and migrate stored keys, never change the rules silently”. The same function holds eight rules that keep older keys stable when a figure gains a parameter, each commented “no signature version bump is owed”. `docs/user/authoring.md:586-612` describes Fill from snippets.

**Options (as the sheet put them):**

- (a1) Take it: keep the old keys. Leave an unstated `where` or `formation` out of the key, as the sibling rules do. On load, strip `formation=unspecified` and `where=unspecified` from stored keys, so entries saved on v1.0.0-beta match too. Every version then computes the same key. Scope: `snippet_signature.dart`, `snippet_library.dart`, and a key-stability test over every move. Cost: small (about half a day with tests).
- (a2) Take it: bump the key version to 3 and migrate. Scope: the same files plus a migration. Cost: medium. It changes a synced setting's stored format. An older device treats a version it doesn't know as version 1 and re-runs the old migration on it (read, not tested).
- (b) Defer: ship stable with it. Callers with a snippet library lose these defaults until a fix. The release notes would need a line saying to type them again, and the entries retyped meanwhile are ones a later fix must also accept.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a1). Why: It breaks a stated contract on a synced setting, and it hits the most common contra figure. (a1) is the pattern the same function already uses for eight other parameters, and it needs no format change.

**Maintainer's answer on the sheet:** (c) Strike it down: not a defect *(differs from the recommendation)*. Saved 2026-12-20T07:54:57.753Z (sheet storage timestamp, UTC).

**Maintainer's note, verbatim:** "In the future we would care about this but snags from when the app was still in beta are acceptable."

*Chat added to this answer without changing it. Chat round 1, question 3 asked whether the fix work should add a test that fails whenever a figure's snippet key changes without a version bump; the maintainer answered "I haven't decided". Asked again as chat round 2, question 2 (not answered by that round's reply) and chat round 3, question 3, they answered "Test-only change is okay". The question asked only about adding that test, so the sheet's answer, a strike, was not changed; the guard test is the work issue below.*

**Work issue:** #3161

## F-12: Opening a guide heading from Find or a link can leave it off screen while screenshots above it load

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-12.

**What happens:** Screenshots in the user guide take no space until they've loaded. You open a heading in another guide, through **Find** ▸ **All guides** or a link. The guide scrolls to where the heading was before the screenshots above it loaded, and then they push it down.
- In an 800 × 600 or 1280 × 800 window, Collection's “Add a dance” ends up about 900 px lower, off screen.
- On a phone it stays on screen, lower down.

It happens the first time a guide's screenshots load in a session. Back already handles this.

**What was intended:** #3091's Find takes you to the heading you choose. Its own fix for Back shows the intended behaviour.

**Options (as the sheet put them):**

- (a) Take it: hold the heading in place while the page settles. Keep the chosen heading as the reading point through late layout, reusing #3091's mechanism for Back, and release it as soon as the reader scrolls. One fix covers Find and links. Scope: `user_guide_doc_view.dart` and a test with an empty image cache. Cost: a few hours.
- (b) Defer to a patch. Readers sometimes scroll down to the heading they chose, as in the beta. No note needed.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (b). Why: It's as old as the beta, costs one scroll and isn't on a stage screen. A patch release can fix links and Find together.

**Maintainer's answer on the sheet:** (a) Take it: hold the heading in place while the page settles *(differs from the recommendation)*. Saved 2026-12-20T07:55:18.929Z (sheet storage timestamp, UTC).

**Work issue:** #3156

## F-17: In French and German, the Program builder's date field squeezes “No date set” into a narrow column at large text

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-17.

**What happens:** The Event date field puts its text (“No date set”, or the date) beside a **Set date** button, and the button can't shrink. When the button is wide, the text gets almost no room. It wraps a few letters to a line, and the field grows very tall.
- **German, Android's largest text size (2.0×), 360 dp phone:** “Kein Datum festgelegt” gets 45 dp of width and breaks mid-word (“um / fes / tge / leg / t”). The field is 320 dp tall; on a 320 dp phone it is 760 dp.
- **French or German, iOS's largest size, iPhones upright:** in French at 375 and 393 dp, about one letter to a line and a field about 1,050 dp tall. The button's label also runs past the field's edge: 18 dp in French at 375 dp, and 63 dp in German at 375 dp, still 7.6 dp at 430 dp.
- **English:** at 320 dp and the largest size, the field is 372 dp tall. The reviewer reported no other English case.

Every program without a date shows it. The button still opens the date picker.

**What was intended:** The release checklist's text-size gate (`docs/dev/release-checklist.md:251-261`): Android at 2.0× and iOS at its largest size, with no text clipped or overlapping and layouts that reflow. The automated sweep (`a11y_guidelines_test.dart`) checks 2.0× in English only, and the German 2.0× case raises no layout error, so no test would catch it.

**Options (as the sheet put them):**

- (a) Take it: let the button drop below the text when they don't fit side by side. Use a wrapping layout, so the text keeps a readable width and the button moves to its own line. Test German at 360 dp and 2.0×, and French at 375 dp and 3.12×. Scope: `program_editor_screen.dart` and one test. Cost: an hour or two. It's in the same file as F-19, so land them one after the other.
- (b) Defer: list it as a known limit. German callers at Android's largest text size see a broken-up date field on every program without a date. The text-size gate's record would need to say so.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It fails Android's own text-size gate in German, it shows on every program without a date, and the fix is local to one row.

**Maintainer's answer on the sheet:** (a) Take it: let the button drop below the text when they don't fit side by side. Saved 2026-12-20T21:48:11.481Z (sheet storage timestamp, UTC).

*Chat round 2, question 1 asked for answers to F-15 to F-20 on the sheet; the maintainer's chat reply, "Replied in the sheet", came at 2026-12-20T23:05:54.423Z.*

**Work issue:** #3152

## F-16: At the largest text sizes, floating buttons such as New program run off the screen; in French and German their labels are cut

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-16.

**What happens:** The labelled floating buttons fold to an icon only in a short window, never in a narrow one. At large text a button grows to the full width of the window, and its 16 dp margin pushes it off the left edge. This covers New program, Edit program, New dance, New venue, Custom theme, Add your figure, New shorthand and the rest.
- **French and German, iOS's largest size, any iPhone upright:** the labels of Edit program (“Modifier le programme”, “Programm bearbeiten”) and New venue in German (“Neuer Veranstaltungsort”) run off both sides even on the widest iPhone (440 dp). On a 375 dp iPhone, French New program reads “ouveau programm”, with no “+”.
- **The next size down (AX4):** French Edit program and New program are cut on common iPhones.
- **English:** the label leaves the screen only at 320 dp (a first-generation iPhone SE, or an iPad in Slide Over), where the “+” is half off. At 360–375 dp the icon of Custom theme, Add your figure and New shorthand goes partly off.
- **Android's largest size (2.0×):** labels stay on screen. On a 360 dp phone, the icon is partly off for New venue in German and Edit program in French.

The buttons still work, and screen readers read the full name.

**What was intended:** The release checklist's text-size gate (`docs/dev/release-checklist.md:251-261`). `docs/design/ux.md:92-94` folds the button only in a short window. `programs_list_text_scale_test.dart` tests the Programs list at 3.12× in a 320 dp pane (#3093), but it passes with the button off-screen, because nothing checks where the button is.

**Options (as the sheet put them):**

- (a) Take it: fold a floating button to its icon when its label won't fit. In `adaptiveExtendedFab`, measure the label and show only the icon, with the name in its tooltip and for screen readers, when the full button would be wider than the window less its margins. One change covers all 11 buttons. Add a check to `programs_list_text_scale_test.dart` that the button is on screen. F-11 changes the same test, so land them one after the other. Cost: half a day.
- (b) Defer: list it as a known limit. French and German callers at the two largest iOS sizes see cut-off labels on each screen's main action. The text-size gate's record would need to say so.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: One shared fix covers every labelled button. Today the main action on several screens loses its label for French and German callers at the two largest sizes.

**Maintainer's answer on the sheet:** (a) Take it: fold a floating button to its icon when its label won't fit. Saved 2026-12-20T21:48:37.862Z (sheet storage timestamp, UTC).

*Chat round 2, question 1 asked for answers to F-15 to F-20 on the sheet; the maintainer's chat reply, "Replied in the sheet", came at 2026-12-20T23:05:54.423Z.*

**Work issue:** #3153

## F-18: On small iPhones at the largest text size, the Matrix tab's legend leaves no room for the matrix

**Sheet section:** Should-fix. Evidence and review: [findings.md](findings.md), F-18.

**What happens:** The Program builder's Matrix tab puts its legend above the matrix, and the two don't scroll together. At iOS's largest size:
- **iPhone SE (1st generation), or an iPad in a 320 dp Slide Over:** the matrix gets no height, whatever the program holds. Already so at v1.0.0-beta.
- **iPhone SE (2nd and 3rd generation), 375 × 667:** the matrix keeps 102 dp, until the program holds a dance with no figures (“a dance you have only notes for”). #3139 then adds a “No structured figures” line to the legend, which takes the rest, and the matrix is hidden.

At the third-largest iOS size the matrix keeps at least 83 dp at 320 dp. At Android's largest size it keeps at least 157 dp. The workarounds are the matrix PDF or a smaller text size.

**What was intended:** The release checklist's text-size gate (`docs/dev/release-checklist.md:251-261`). `docs/user/programs.md:814-816` covers large text, and `:873-874` says the compact layout “conveys the same information”. The legend line itself was your decision (#3121, F9 option A, “with a legend entry”). Its effect on the layout wasn't discussed.

**Options (as the sheet put them):**

- (a) Take it: let the legend scroll with the matrix. Make the legend part of what scrolls, or fold it behind a Legend button at large text, the same approach you chose for F-11 (nothing stays pinned). Test 320 and 375 dp at 3.12× with a notes-only dance. Scope: `program_matrix_table.dart` and one test. Cost: half a day. It's on the same screen as F-17 and F-19.
- (b) Defer: list it as a known limit. At the largest iOS size, callers on the smallest iPhones can't see the matrix, and on an iPhone SE they lose it as soon as a program holds a notes-only dance.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: #3139 brought it to a common small iPhone, and the fix follows the approach you chose for F-11.

**Maintainer's answer on the sheet:** (a) Take it: let the legend scroll with the matrix. Saved 2026-12-20T21:48:52.460Z (sheet storage timestamp, UTC).

*Chat round 2, question 1 asked for answers to F-15 to F-20 on the sheet; the maintainer's chat reply, "Replied in the sheet", came at 2026-12-20T23:05:54.423Z.*

**Work issue:** #3152

## F-02: A synced device still on 0.11 is asked to choose a version for each dance the update tidied

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-02.

**What happens:** A caller syncs a phone and a tablet, both on 0.11, and updates the phone first.
- On first open, the phone rewrites the affected dances in place without a new timestamp, then uploads them. That covers every contra dance with a roll away saved before taxonomy v41, every English dance with a set, and a few star promenades, turn singles and Caller's Box roll aways.
- The tablet finds two copies with the same timestamp and different figures, and queues a “choose which version to keep” item for each one. For roll aways and sets the two copies look the same on 0.11.
- If the caller keeps the tablet's copies, they are re-stamped and win on every device. For those dances that permanently undoes the star promenade and turn single note moves and the Caller's Box stay-put repair, because the one-time passes have already run.

**What was intended:**

- The released [1.0.0] notes say the English set and turn single changes “stay on this device: it is not synced as an edit” (`app/CHANGELOG.md:192-193`).
- sync-spec §4.1 justifies unstamped passes because every device writes the same bytes, which holds only once both devices run the pass.
- `docs/user/device-sync.md` “Devices on different versions of the app” doesn't mention it.
- Decision sheet question 2 covered editing on an older device, not this.

**Options (as the sheet put them):**

- (a1) Take it: say it in the guide and the stable notes. Add a paragraph to device-sync.md (and the bundled copy) and a release-note line: until every device is updated, an older device may ask you to choose a version of dances the update tidied; choose **Keep all from the other device**. Correct the two “not synced as an edit” lines in the next notes. Scope: docs and one changelog fragment. Cost: about an hour.
- (a2) Take it: stop uploading changes made only by a one-time pass. Scope: sync storage and merge. Both the auditor and the reviewer found that refreshing the last-synced record isn't enough: the newer device would then treat the older copy as changed, and for English sets it would ask too. Cost: medium to large, and risky this close to stable.
- (b) Defer, with no note. Beta testers have already been through it. Stable users who update from 0.11 with two devices meet it unexplained.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a1). Why: The prompt is recoverable, but its safe answer isn't obvious, and the other answer undoes migrations for good. One paragraph tells callers which button to press. Changing sync this close to stable risks more than it saves.

**Maintainer's answer on the sheet:** (a1) Take it: say it in the guide and the stable notes. Saved 2026-12-20T07:55:42.918Z (sheet storage timestamp, UTC).

**Work issue:** #3160

## F-03: In daylight-saving weeks, the Programs week strip shows a wrong date and drops gig dots

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-03.

**What happens:** This hits callers whose week starts on Sunday (the US default) and whose clocks change on a Sunday:
- **Spring forward.** On Wednesday 11 March 2026 the strip reads 7, 9, 10, …, 14: Sunday's column says 7 and the 8th is missing. On Sunday 8 March no gig that week gets its dot.
- **Fall back.** On Sunday 1 November the strip reads 1, 1, 2, …, 6: the 1st appears twice and the 7th is missing.

The program list below the strip stays right.

**What was intended:** `docs/user/programs.md:63-64`: “a strip shows the current week, with a dot on each day that has a program's event date”. The widget's own doc: “time-of-day is ignored”.

**Options (as the sheet put them):**

- (a) Take it: count the week in calendar days. Build each cell from date parts, `DateTime(y, m, d + i)`, as the test helper already does. Scope: `weekday_header_strip.dart` and its test. Cost: about an hour, plus deciding how a test can see a clock change while CI runs in UTC. That means either one CI step running the file with `TZ=America/New_York`, which is a workflow change you'd approve, or a check that no local-time Duration arithmetic is left.
- (b) Defer: ship stable with it. For two weeks a year, Sunday-first callers in the US and Canada see a wrong date and missing dots in the strip. No note needed.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It's a small, contained fix for a wrong date that most US callers see twice a year. It predates the window, but the first stable release is a natural point to stop shipping it.

**Maintainer's answer on the sheet:** (a) Take it: count the week in calendar days. Saved 2026-12-20T07:56:14.098Z (sheet storage timestamp, UTC).

*Chat round 1, question 1 settled how the fix is tested: the maintainer answered "A", that question's option (a), a CI step that runs the week strip's test file under New York time.*

*Erratum, 2026-12-21 (an agent's; the maintainer chose, on the orchestrating session's decision sheet of 2026-12-21, one small PR to correct this): option (a) above and chat round 1, question 1 both say "CI runs in UTC". The runners do, but CI's test suites do not: CI and preflight run the core, app and server suites under `TZ=Pacific/Honolulu` (`CORE_TEST_TZ` in `tools/ci/run_core_tests_with_coverage.py`, `APP_TEST_TZ` in `tools/ci/run_app_tests_with_coverage.py`, `TEST_TZ` in `tools/preflight.py`; the server suite's `TZ` in `.github/workflows/_checks.yml`). Honolulu has no daylight saving either, so the point the claim made still holds: only a zone with a clock change can show this bug, and the decision stands. The step it chose now runs in CI (`_checks.yml`, "Test the week strip across a clock change (TZ=America/New_York)"). Both quotes are left as the maintainer was shown them. The orchestrating session found the error while briefing #3155 and corrected that issue's body then.*

**Work issue:** #3155

## F-04: Re-check needs two runs to read the English half of a contra “while” line

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-04.

**What happens:** A caller upgrading from 0.10 or 0.11 has a contra dance imported with an unread line, such as “ones swing while twos siding”.
- Re-check unrecognised figures says it will upgrade 1 figure. After applying, the swing is structured but “twos siding” is still plain text.
- Re-check offers the dance again, and a second run finishes it.
- Typing the same line in the editor reads both halves at once.

**What was intended:**

- `docs/user/authoring.md:1621-1625`: a line its own type can't read is tried as another type's figures, as a typed line is.
- ADR-010 §4.4.
- The code's own comment: “Read its sides now, so one run finds what a second would”.
- The Re-check screen's “applying is idempotent”.

**Options (as the sheet put them):**

- (a) Take it: pass the two arguments in that call. Add the repro as a test. Scope: `reparse_custom_figures.dart` plus one test. Cost: under an hour, plus the Re-check suites.
- (b) Defer: ship stable with it. Affected callers run Re-check twice. No note needed.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: Two arguments make a guarantee the code and screen already state true.

**Maintainer's answer on the sheet:** (a) Take it: pass the two arguments in that call. Saved 2026-12-20T07:56:56.511Z (sheet storage timestamp, UTC).

**Work issue:** #3158

## F-05: Settings search shows results with the same words, so you can't tell which one you'll open

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-05.

**What happens:**

- Typing “Authors” in Settings search lists three results, each “Authors” over “Collection”. They are the Collection filter, the Collection card field and the shared-dance field, and a screen reader reads the same words for all three.
- Tags, Sources, Formation, Status and Level give two each.

Each result opens the right row, but a caller can't choose between them beforehand, and could switch off Authors on shared or printed dances when they meant the Collection row.

**What was intended:** `docs/user/settings.md:48-51`: “choose a result to go straight to it”.

**Options (as the sheet put them):**

- (a) Take it: name the group in the result's subtitle. Show the group, such as “Collection ▸ Collection card fields”, where results share a label, with a test that no two results for a query read alike in any language. Scope: `settings_search.dart` (fill in the entries' groups), `settings_screen.dart` and a test. It should need no new strings. Cost: a few hours.
- (b) Defer: ship stable with it. Callers sometimes open the wrong one first. No note needed.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It's the only way a screen-reader user can tell the results apart, and the headings already exist.

**Maintainer's answer on the sheet:** (a) Take it: name the group in the result's subtitle. Saved 2026-12-20T07:57:11.377Z (sheet storage timestamp, UTC).

**Work issue:** #3157

## F-19: From the third-largest iOS text size up, the Program builder's Build and Matrix tab labels overflow their bar

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-19.

**What happens:** The builder's two tabs each show an icon above a label in a fixed 72 dp box. From iOS's third-largest size up, the label grows past the box: by 1 dp, then 9, then 16 at the largest size. That happens at every window width. At the largest size, the selected tab's underline runs through the bottom of “Build”. At 320 dp, “Matrix” fades out at its right edge. In French, “Construire” fades well short: it needs 215 dp and gets 155 at 375 dp. The tabs still switch. Android's largest size (2.0×) is unaffected.

**What was intended:** The release checklist's text-size gate (`docs/dev/release-checklist.md:251-261`): no text overlapping other content or truncated without a way to reveal it. #3089's “out of scope” list noted the 1 dp and 9 dp cases, and nothing tracks them.

**Options (as the sheet put them):**

- (a) Take it: drop the tab icons at large text, or let the bar grow. Show text-only tabs above about 2.2×, or size the tabs and the bar to the text. Test English and French at 3.12×. Scope: `program_editor_screen.dart` and one test. Cost: an hour or two. It's in the same file as F-17, so land them one after the other.
- (b) Defer: ship stable with it. Callers at the three largest iOS sizes see the tab labels crowd the underline, and French callers see a faded “Construire”.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It's cheap, and it's on the screen callers spend the most time in.

**Maintainer's answer on the sheet:** (a) Take it: drop the tab icons at large text, or let the bar grow. Saved 2026-12-20T21:49:20.413Z (sheet storage timestamp, UTC).

*Chat round 2, question 1 asked for answers to F-15 to F-20 on the sheet; the maintainer's chat reply, "Replied in the sheet", came at 2026-12-20T23:05:54.423Z.*

**Work issue:** #3152

## F-06: A Caller's Box “stay put” roll away that arrives from a not-yet-updated device keeps the wrong reading

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-06.

**What happens:** After the phone updates, the tablet (still on 0.11) imports a Caller's Box dance with “(W roll R, M stay put)”. On the phone it shows as a roll away with a half sashay, while the figure's note says “M stay put”. The phone's one-time repair has already run, so nothing fixes it there.
- When the tablet updates, its own repair fixes its copy, and the phone is offered that copy through “choose a version”.
- If the dance came by a share file or dance link, or was edited in between, the wrong reading stays.

**What was intended:** The released [1.0.0] notes say these roll aways “are corrected once”. #2900's body lists sync from an older device and dance links as not addressed. That was the implementer's call, not a ruling.

**Options (as the sheet put them):**

- (a) Take it: repair such roll aways when they arrive. Scope: the receive paths for sync, share files and links. It conflicts with the sync admission rule above. Cost: medium.
- (b) Defer: ship stable with it. Rare: it needs mixed versions plus a fresh import of a rare annotation, and the note shows the real meaning. If you take F-02 (a1), its guide line, to update every device before going on, covers this too.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (b). Why: The case is narrow and visible, and the fix would bend a sync rule that protects more than this.

**Maintainer's answer on the sheet:** (c) Strike it down: not a defect *(differs from the recommendation)*. Saved 2026-12-20T08:56:51.682Z (sheet storage timestamp, UTC).

**Work issue:** none *(struck on the sheet)*

## F-15: The borrowed-figure upgrade can settle a pending “choose a version” item without asking, and the other device's edit is lost

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-15.

**What happens:** When two devices edit the same dance in the same second and the edits differ, Device Sync asks you to choose which version to keep. Suppose the automatic borrowed-figure upgrade rewrites that dance while the choice is waiting. It stamps the dance one second newer, so the next sync keeps this device's copy and overwrites the other device's. The choice disappears, and neither device asks. When it can happen:
- **At stable:** on the first launch after updating from 0.10 or 0.11. It needs a choice that was waiting on 0.11, on an English dance that still holds a contra figure the upgrade maps, such as circle, or the reverse. That is rare, because it needs a same-second edit on two devices.
- After an archive restore whose backup holds the tied version.
- **Every future build that changes the twin tables** reruns the upgrade over the whole collection, so any choice still waiting on an affected dance is settled.

Updating from v1.0.0-beta to stable doesn't rerun it, because the twin tables are unchanged.

**What was intended:**

- sync-spec §6.3 (`docs/design/sync-spec.md:3089-3100`): an implementation “MUST NOT substitute a convergent rule … for the user's choice: a rule that converges still discards one device's edit without asking”.
- §6.2 step 5 (`:2926-2932`) and §4.1 (`:1313-1315`): the choice stays queued until the user decides.
- Your 13 December decision (“One tick past + auto-resolve”, #2903) says the upgrade “never outranks a later human edit”. A tied edit isn't later, so that decision neither accepts nor rules out this case.
- Three places claim the upgrade outranks only the body it rewrote, which isn't true while a choice is waiting: ADR-010:834-846 (an agent's call), `archive_service.dart:259-264` and `dance_repository.dart:4104-4107`.

**Options (as the sheet put them):**

- (a) Take it: leave dances with a waiting choice out of the upgrade. Skip them in all three callers. The kept version is upgraded at its next save, or after the next sync that applies a dance. Add a test that plants a waiting tie and runs the startup pass. The three “outranks only” claims then hold. Scope: `dance_repository.dart` and its test. Cost: half a day.
- (b) Defer: fix it before the next twin-table change. Correct the three claims now to say a waiting choice can be settled, and make the fix before any build changes the twin tables. With your OK, I'd file an issue so it isn't lost.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It breaks a MUST in the sync spec, three places in the docs and code say it can't happen, and the fix is small and in one place. Deferring relies on someone remembering it before the next twin-table change.

**Maintainer's answer on the sheet:** (c) Strike it down: not a defect *(differs from the recommendation)*. Saved 2026-12-20T21:50:17.028Z (sheet storage timestamp, UTC).

**Maintainer's note, verbatim:** "Upgrade hiccups from legacy beta builds are not a concern at this time"

*Chat round 2, question 1 asked for answers to F-15 to F-20 on the sheet; the maintainer's chat reply, "Replied in the sheet", came at 2026-12-20T23:05:54.423Z.*

*Chat changed this answer. Chat round 3, question 1 asked again what should happen and offered three options of its own; the maintainer answered "C", that question's option (c), not the card's: "Fix it before the first release after stable that changes those tables." The audit lead recorded this, in chat round 4 and in a summary on the sheet, as replacing the card's strike: nothing changes for stable, and the fix comes before the first release after stable that changes the twin tables (the chat's "figure-matching tables"). The maintainer did not say otherwise. Chat round 4, question 1 left the tracking issue to the session that writes this record ("leave the F-15 issue for the record session"); it is the work issue below. The question's option (b), correcting the three claims now, was not chosen, so until the fix lands ADR-010, `archive_service.dart` and `dance_repository.dart` still say the upgrade outranks only the body it rewrote.*

**Work issue:** #3163 *(the tracking issue, filed with this record as chat round 4's answer asked)*

## F-07: French hints send you to “Réglages ▸ …”, but the French screen is called “Paramètres”

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-07.

**What happens:** Six French messages point to places such as “Réglages ▸ Collection”, “Réglages ▸ Général” and “Réglages ▸ Diagnostics”. The tab and title say “Paramètres”, and the section is “Diagnostic”.

**What was intended:** The one-name-each rule (`app/test/l10n/one_name_each_test.dart`, which checks English only), and the practice that a hint's path names the headings on screen (`docs/user/settings.md`).

**Options (as the sheet put them):**

- (a) Take it: say “Paramètres ▸ …” and “Diagnostic” in the six hints. Scope: `app_fr.arb` and the generated localizations. Cost: minutes, plus a French check.
- (b) Defer: ship stable with it. French callers read a synonym. No note needed.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: Six strings make every French path match what's on screen.

**Maintainer's answer on the sheet:** (a) Take it: say “Paramètres ▸ …” and “Diagnostic” in the six hints. Saved 2026-12-20T08:57:22.925Z (sheet storage timestamp, UTC).

**Work issue:** #3160

## F-08: A new preflight self-test can fail on a slow machine because it checks elapsed time

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-08.

**What happens:** `test_core_coverage_driver_reruns_after_a_dropped_load_that_hangs` asserts the run took under 50 seconds. On a heavily loaded host it could fail with nothing wrong. This affects contributors and CI, not callers.

**What was intended:** Decision sheet questions 81, 85 and 91: tests must not pass or fail on the machine's speed.

**Options (as the sheet put them):**

- (a) Take it: delete the timing assert. One line, in `tools/test_preflight.py`. Cost: minutes.
- (b) Defer: ship stable with it. A rare false failure under load. No note needed.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It's redundant and goes against your rule on timing, so removing it costs nothing.

**Maintainer's answer on the sheet:** (a) Take it: delete the timing assert. Saved 2026-12-20T09:00:00.389Z (sheet storage timestamp, UTC).

**Work issue:** #3160

## F-09: A dance-editor comment says the phrase rows are only for other dance forms; since #3138 English dances use them too

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-09.

**What happens:** Internal only: callers see no effect. The doc comment on `setPhraseStructureText` (`dance_editor_controller.dart:3485`) describes its callers as “the named phrases (English dances) or the phrase rows (other forms)”. Since #3138, English dances whose phrases aren't named use the rows too (`dance_editor_form.dart:1664-1668`).

**What was intended:** AGENTS.md, “Documentation is part of the change”: a comment made untrue by a later PR.

**Options (as the sheet put them):**

- (a) Take it: fix the comment. Fold it into whichever fix touches the file next. Cost: minutes.
- (b) Defer: ship stable with it
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (a). Why: It costs nothing alongside another change, and the repo treats stale comments as defects.

**Maintainer's answer on the sheet:** (a) Take it: fix the comment. Saved 2026-12-20T09:00:20.691Z (sheet storage timestamp, UTC).

**Work issue:** #3160

## F-13: Settings search could land above three Collection settings if saved searches load very slowly

**Sheet section:** Minor. Evidence and review: [findings.md](findings.md), F-13.

**What happens:** In Settings search, choosing **Collection card fields**, **Shared dance fields** or **Collection filters** opens Collection and scrolls to that setting. Saved searches sit above those settings and load separately. If they arrive after the scroll has settled, they push the setting down. It goes off screen once there are at least 3 (filters), 6 (shared fields) or 10–14 (card fields) saved searches. The scroll takes about 100 ms or more to settle; reading 20–128 saved searches took 10–46 ms on this machine. The workaround is to scroll down, or choose the result again.

**What was intended:** `docs/user/settings.md:48-51`: “choose a result to go straight to it”.

**Options (as the sheet put them):**

- (a) Take it: wait for saved searches before building what's below them. Build the rows below Saved searches once the first read has settled, so the scroll finds the setting where it will stay. Add a held-read test for all three. Scope: `collection_section.dart` and a test. Cost: a couple of hours.
- (b) Defer, with no note. If it happens at all, the setting is a few rows below where search left you.
- (c) Strike it down: not a defect
- (d) Correct it: the finding is partly wrong. Put the correction in the note. I'll re-examine it before anyone acts on it.

**Recommended (the audit lead's, an agent's):** (b). Why: The mechanism is real, but nothing realistic was shown to reach it, so it isn't worth changing Settings days before stable.

**Maintainer's answer on the sheet:** (b) Defer, with no note. Saved 2026-12-20T09:01:11.295Z (sheet storage timestamp, UTC).

**Work issue:** none *(deferred on the sheet, with no note)*

## F-14: A restored old draft stops warning about newer changes once its roll aways are confirmed

**Sheet section:** Rejected by the reviewer. Evidence and review: [findings.md](findings.md), F-14.

**What happens:** You restore an old draft over a dance that has changed since, and the editor warns you first. If the draft has roll aways to confirm, the editor saves your choices at once, and that save records the dance as it is now. If the app is then killed before you edit or save, the next recovery doesn't repeat the warning.

**Options (as the sheet put them):**

- (a) Agree it's struck. Close it with no change.
- (b) Reinstate it. Say in the note what a second recovery should do. It would apply to every restore, not only this one.

**Recommended (the audit lead's, an agent's):** (a). Why: The behaviour is the editor's long-standing design, and #3046 doesn't change what you're warned about.

**Maintainer's answer on the sheet:** (a) Agree it's struck. Saved 2026-12-20T09:01:26.567Z (sheet storage timestamp, UTC).

**Work issue:** none *(struck on the sheet)*

## F-20: In the side rail on a landscape phone at large text, tapping Programs opens the Guide

**Sheet section:** Rejected by the reviewer. Evidence and review: [findings.md](findings.md), F-20.

**What happens:** The claim was that at 740 × 360 and 2.0×, the rail's Programs destination and the Guide button overlap for taps.

**Options (as the sheet put them):**

- (a) Agree it's struck. Close it with no change.
- (b) Reinstate the side observation. Add a scroll hint to the rail on phones, such as a scrollbar or a fade at the bottom edge. Cost: an hour or two. Say in the note if you want it.

**Recommended (the audit lead's, an agent's):** (a). Why: The reported overlap doesn't exist. The discoverability point is real, but minor and a consequence of a deliberate design.

**Maintainer's answer on the sheet:** (b) Reinstate the side observation *(differs from the recommendation)*. Saved 2026-12-20T23:05:42.534Z (sheet storage timestamp, UTC).

**Maintainer's note, verbatim:** "Don’t pin the guide icon on mobile devices in landscape mode"

*Chat round 2, question 1 asked for answers to F-15 to F-20 on the sheet; the maintainer's chat reply, "Replied in the sheet", came at 2026-12-20T23:05:54.423Z.*

*Chat round 3, question 2 settled the scope of the maintainer's note. The audit lead read "mobile devices in landscape" as the app's existing short-window rule in `docs/design/ux.md` (a window under 480 px tall), applied on Android and iOS only, where the Guide button would scroll as the rail's last item, with desktop and tablets keeping it pinned as #1919 chose. The maintainer answered "Yes".*

**Work issue:** #3159

# The chat rounds

*The audit lead asked these in its session's chat after the cards. Each round quotes the numbered questions, and any list they refer to, then the maintainer's whole reply. The list after each round says which sheet item each answer settles; it is the agent's that wrote this record.*

## Chat round 1

Asked 2026-12-20T09:02:40.755Z by the audit lead; answered 2026-12-20T15:14:54.768Z by the maintainer (UTC, from the session transcript).

**The audit lead's questions** (its message's "Needs your decision" section, word for word):

> 1. **F-03's test.** The bug only shows in a time zone with daylight saving, and CI runs in UTC. Either (a) add a CI step that runs the strip's test file under New York time, which changes a workflow and so needs your approval, or (b) add a repo check that no date in that code is stepped in 24-hour units. **I recommend (a):** it's the only one that can fail on the real bug.
> 2. **F-11's "Let them".** Confirm that the strip, chips and count line all scroll with the list and none stays pinned. **I recommend yes:** pinning the chips alone would still leave about 300 dp fixed at the largest text size.
> 3. **F-01, looking ahead.** Your note says you'd care about this in future. Should the fix work include a small test that fails whenever a figure's snippet key changes without a version bump? It would take about an hour, and existing keys stay as they are. **I recommend yes.**
> 4. **The unexamined items above.** Should a later read-only session check the three passing observations and the borrowed-figure question before stable? **I recommend yes for the rail overlap and the builder tabs**, since both sit under the release's text-size check; the other two are lower priority.
>
> You can reply in the form "1 a, 2 yes, 3 yes, 4 yes".

*Erratum, 2026-12-21: question 1's "CI runs in UTC" is wrong for the tests: CI runs its suites under `TZ=Pacific/Honolulu`, which also has no daylight saving, so the answer stands. See F-03's erratum above.*

**The list question 4 refers to, from the same message's "Deferred or out of scope" section:**

> - **Not examined:** the three possible problems seen in passing (side-rail tap overlap at 740 × 360; New program button wider than a 320 dp window; Program builder tabs overflowing at 3.12×). Also the dismissed question of whether the borrowed-figure upgrade can settle a pending "choose a version" item without asking.

**The maintainer's reply** (whole, word for word):

> 1. A
> 2. Yes
> 3. I haven't decided
> 4. Yes

*What it settles:*

- *Question 1: F-03's test is option (a), a CI step that runs the week strip's test file under New York time.*
- *Question 2: F-11's note "Let them" means nothing stays pinned.*
- *Question 3: not decided in this round; settled in chat round 3, question 3 (F-01).*
- *Question 4: the unexamined items were checked before stable. The borrowed-figure question became F-15, the New program button F-16, the builder tabs F-19 and the side-rail overlap F-20; F-17 and F-18 turned up during those checks. Their cards cite this answer as "your answer 4".*

## Chat round 2

Asked 2026-12-20T16:29:34.851Z by the audit lead; answered 2026-12-20T23:05:54.423Z by the maintainer (UTC, from the session transcript).

**The audit lead's questions** (its message's "Needs your decision" section, word for word):

> 1. **F-15 to F-20:** pick an option on each card. My recommendations are in the table above.
> 2. **F-01's guard test, still open from before:** should the fix add a test that fails when a figure's snippet key changes without a version bump? I recommend yes; no other answer depends on it.
> 3. **Main has moved** to `7b2773c1c` (#3150 and #3151, PDF export only). Neither touches any code cited on the sheet. F-07's last three French line numbers are now 8 lines lower; the sheet's footer notes this. No decision is needed unless you want the cards re-checked against the new main.

**The table question 1 refers to, from the same message's "Done" section:**

> | Card | What happens | Severity | Recommended |
> |---|---|---|---|
> | **F-15** | The automatic borrowed-figure upgrade can settle a waiting "choose a version" item without asking, and the other device's edit is lost. This breaks a "MUST NOT" in sync-spec §6.3, and three places in the docs and code say it can't happen. It is rare now, but it can recur whenever a future release changes the figure-matching tables. | Minor | Fix it (skip dances with a waiting choice) |
> | **F-16** | At the largest text sizes, the labelled floating buttons run off the screen. In French and German, "Edit program" and "New venue" are cut even on the widest iPhone. | Should-fix | One shared fix for all 11 buttons |
> | **F-17** | On a 360 dp Android phone at its largest text size (2.0×), in German, the Program builder's date field squeezes "No date set" into a 320 dp-tall column. This fails Android's own text-size check, and no test catches it. | Should-fix | Let the button wrap below the text |
> | **F-18** | On small iPhones at the largest text size, the Matrix tab's legend leaves no room for the matrix. #3139's new legend line brings this to the iPhone SE 2nd/3rd generation when a program holds a dance with only notes. | Should-fix | Let the legend scroll, as you chose for F-11 |
> | **F-19** | From the third-largest iOS text size up, the builder's Build and Matrix tab labels overflow their bar. | Minor | Fix it (small) |
> | **F-20** | Rejected: the side-rail "overlap". Programs had scrolled out of view, and the tap landed on the Guide button below it. | — | Agree it's struck |

**The maintainer's reply** (whole, word for word):

> Replied in the sheet

*What it settles:*

- *Question 1: answered on the sheet; the answers to F-15 to F-20 are on their cards above, saved between 2026-12-20T21:48:11.481Z and 2026-12-20T23:05:42.534Z.*
- *Question 2: not answered by this reply; asked again as chat round 3, question 3.*
- *Question 3: asked for no decision, and the reply gave none.*

## Chat round 3

Asked 2026-12-20T23:06:35.008Z by the audit lead; answered 2026-12-20T23:08:04.299Z by the maintainer (UTC, from the session transcript).

**The audit lead's questions** (its message's "Needs your decision" section, word for word):

> 1. **F-15:** your note covers updates from the 0.11 betas. The card's other trigger is a future stable release that changes the figure-matching tables. That re-runs the upgrade over every dance, and any "choose a version" item still waiting is settled silently between two stable devices. Separately, three places say the upgrade can't override a same-second edit, and that is false: ADR-010, a comment in `archive_service.dart` and one in `dance_repository.dart`. What should happen?
>    - (a) Leave it all struck.
>    - (b) Keep the code, but correct those three claims to say a waiting choice can be settled. That's a few lines of docs and comments.
>    - (c) Fix it before the first release after stable that changes those tables. That needs a tracking issue, which I'd only file with your OK.
>
>    I recommend **(b)**: it keeps your ruling and stops the docs saying something untrue.
> 2. **F-20:** I'd read "mobile devices in landscape" as the app's existing short-window rule in ux.md (a window under 480 px tall), applied on Android and iOS only. There the Guide button would scroll as the last rail item. Desktop and tablets would keep it pinned, as #1919 chose. Is that the scope you meant? I recommend **yes**.
> 3. **F-01's guard test, still open:** should the fix work add a test that fails when a figure's snippet key changes without a version bump? I recommend **yes**. Nothing waits on it.

**The maintainer's reply** (whole, word for word):

> 1. C
> 2. Yes
> 3. Test-only change is okay

*What it settles:*

- *Question 1: F-15, option (c) of this question, which replaces the card's strike.*
- *Question 2: F-20, the scope of the maintainer's remedy.*
- *Question 3: F-01, a test-only change: the guard test.*

## Chat round 4

Asked 2026-12-20T23:08:54.618Z by the audit lead; answered 2026-12-20T23:09:13.625Z by the maintainer (UTC, from the session transcript).

**The audit lead's questions** (its message's "Needs your decision" section, word for word):

> 1. F-15 needs a tracking issue, so the fix isn't forgotten before the figure-matching tables next change. This audit was told to file no issues, so I haven't. Should I file it now, or leave it for the session that writes the durable record? I recommend leaving it for that session, so the issue can link to the recorded decision.

**The maintainer's reply** (whole, word for word):

> leave the F-15 issue for the record session

*What it settles:*

- *Question 1: F-15's tracking issue is left to the session that writes this record.*

## Chat round 5

Asked 2026-12-20T23:44:25.697Z by the audit lead; answered 2026-12-21T00:08:25.669Z by the maintainer (UTC, from the session transcript).

**The audit lead's questions** (its message's "Needs your decision" section, word for word):

> 1. **The release-compatibility rule.** I put your 1.0.x rule (no schema, taxonomy, sync, dance link, archive or backup format changes) into every issue and brief, labelled as my call. Do you confirm it applies here? I recommend yes; none of the ten needs such a change.
> 2. **How many children at once.** I started three because the rate limit reads "allowed" (weekly limit, resets 24 Dec 07:00 UTC, not in overage), but I can't see how much of it is used. Shall I keep running three at a time? I recommend yes, unless you know you're close to the limit; otherwise I'll drop to one or two.
> 3. **The durable record.** Shall I start a docs-only child, after this first wave, to write `docs/dev/audits/2026-11-pre-release/maintainer-decisions.md` and the F-15 tracking issue? I recommend yes. It's waiting only on your go-ahead.
>
> You can answer like "1 yes, 2 yes, 3 yes".

**The maintainer's reply** (whole, word for word):

> 1. Yes - this is a hard requirement
> 2. Three is fine, four is the limit.
> 3. Yes
>
> Sessions only need to resync main as it changes if those changes are in the same files or have direct contingent dependencies on the changes files.

*What it settles:*

- *Question 1: the maintainer confirmed that the release-compatibility rule applies to the ten fix issues the audit lead had filed (#3152 to #3161) and to their sessions' briefs (no item's answer changes).*
- *Question 2: how many fix sessions run at once (no item's answer changes).*
- *Question 3: this record and F-15's tracking issue.*
- *The reply's last paragraph sets when fix sessions resync with `main` (no item's answer changes).*

*Question 3 names the record's path as `docs/dev/audits/2026-11-pre-release/maintainer-decisions.md`, the November audit's existing record; rounds 3 and 4 name it the same way in parts not quoted here. That was the audit lead's error. The maintainer's words, as the audit lead's session quoted them from an earlier message that is not reproduced here, asked for "a durable record like docs/dev/audits/2026-11-pre-release/maintainer-decisions.md"; this file is that record.*
