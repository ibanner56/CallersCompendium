# Maintainer decisions, documentation audit (2026-12-22)

The documentation audit put 39 questions to the maintainer on a decision sheet, a private page in the audit lead's session. The maintainer (ibanner56) answered every one on 22 December 2026, between 23:28 and 23:37 UTC. The findings behind the questions are in [findings.md](findings.md). To cite an answer here, write "documentation audit, question 6".

Each entry gives the question, its background, the options and the recommendation as the sheet put them, word for word, except question 1, whose details are private. Those are an agent's words: "I" is the audit lead and "you" the maintainer. The maintainer's words are only the option chosen and the note, quoted where there is one. *Differs from the recommendation* marks an answer that does. The **What followed** lines are the agent's, written when this record was added; those updated later give the date. Keeping the record beside the findings follows the earlier audits.

## Merging and releases

### 1. One statement in the merge guide

The question concerned documentation audit finding S02-1. Its details are not recorded here.

**Answer:** no option chosen. Note: "Drop this finding".

**What followed:** Nothing was changed.

### 2. Before merging into a release branch such as release/1.0, should a session check what has changed on that branch, as it does for main?

GitHub doesn’t require the branch to be current in either case. Your recorded rule mentions only main.

- (a) Yes, check against the release branch *(recommended)*
- (b) No, only for main

**Answer:** (a) Yes, check against the release branch.

**What followed:** The merge guide, `docs/dev/agents/merging.md`, is changed by #3234.

### 3. May the notes behind the App Store encryption answer list every use of cryptography?

They leave out checking signatures on published collections, and one-way hashing for sync IDs and calendar feeds. None of it hides data, so the answer to Apple looks unchanged. It would change three documents.

- (a) Yes, complete the list *(recommended)*
- (b) Leave the wording
- (c) Get advice first

**Answer:** (c) Get advice first. *Differs from the recommendation.* Note: "These are cryptographic operations but not encryption".

**What followed:** The agent looked for advice. US export guidance ([Cryptography for data confidentiality](https://www.bis.gov/learn-support/encryption-controls/cryptography-for-data-confidentiality)) treats checking signatures, authentication and integrity as something other than encryption for confidentiality, which agrees with the note. It found nothing from Apple about hashing or signatures. Asked again on 23 December 2026, the maintainer agreed to complete the list ("Sure"). Making the list turned up two uses the agent had not mentioned, and both are encryption: HTTPS uses the TLS library built into Flutter, not the operating system's as ADR-004 said, and importing a Dance Organiser file decrypts its header with RC4 and a published key. Told of both the same day, the maintainer agreed to publish the full list and correct ADR-004, leaving the answer to Apple unchanged while getting advice on it. The list is in `docs/dev/store-submission/README.md`, and `releasing.md` and `app-store.md` point to it.

### 4. Where should the sync server’s secret key live?

The server guide says to use a secret manager. The release deploy always reads the key from a file only the administrator can open. Someone following the guide would lose the setting at the next deploy.

- (a) Keep the file, and correct the guide *(recommended)*
- (b) Move to a secret manager, and change the deploy script

**Answer:** (a) Keep the file, and correct the guide.

**What followed:** `docs/dev/athenaeum-operations.md` now says to keep the file.

## Device Sync

### 5. Device Sync shipped in 1.0.0 as an experimental option. Were its beta checkpoint and its final checkpoint passed?

Five documents still call both outstanding, and I found no record that you signed them off. The beta one ends with your own judgement.

- (a) Still open; Device Sync stays experimental until they pass *(recommended)*
- (b) Both passed (put the date in the note)
- (c) Both waived

**Answer:** (a) Still open; Device Sync stays experimental until they pass.

**What followed:** ADR-004 records the answer. The other documents already called both checkpoints outstanding.

### 6. A dance arrives that uses a tag or author deleted on this device. What should happen?

The design says the deleted item comes back. The app leaves the dance out and reports it, until the item exists again. Neither way leaves a dance pointing at something deleted.

- (a) Keep what the app does, and correct the design *(recommended)*
- (b) Build what the design says

**Answer:** (a) Keep what the app does, and correct the design.

**What followed:** `sync.md` and `sync-spec.md` §6.8 now describe what the app does.

### 7. When a device joins a store, when should it record that it has joined?

The design says before its first upload; the app does so only after that upload succeeds. If joining fails part-way, the app simply starts again.

- (a) Change the design to match the app *(recommended)*
- (b) Change the app

**Answer:** (a) Change the design to match the app.

**What followed:** `sync.md` and `sync-spec.md` §6.2 now describe the app's order.

### 8. Should records with impossible dates be repaired before or after joining a store?

The design says after; the app does it before. I found no record of anyone choosing the earlier order.

- (a) Before: change the design to match the app *(recommended)*
- (b) After: change the app

**Answer:** (a) Before: change the design to match the app.

**What followed:** `sync.md` and `sync-spec.md` §6.2 now describe the app's order. They also state an effect the sheet did not mention: a record with an impossible date, on a device that was only out of date, can win over the other devices' newer version when the device joins or rejoins a store. Told of that effect, the maintainer confirmed on 23 December 2026 ("Yes") that the repair stays before joining.

### 9. May the privacy rule name one exception for device IDs?

The rule says a device ID never appears in shared records. Each device shares one record, listing what it can read, and the record’s name contains its ID. Other devices never take the ID as their own.

- (a) Yes, name the exception *(recommended)*
- (b) No, change the record so it doesn’t contain the ID

**Answer:** no option chosen. Note: "Ignore and drop".

**What followed:** Nothing was changed. The two documents still give the rule without the exception.

### 10. Combining two devices’ walkthrough snippets keeps at most 32 versions for one figure and drops the rest silently. What should it do?

The design says all are kept, and it refuses other combinations that would lose entries.

- (a) Warn, or refuse the combination *(recommended)*
- (b) Accept the limit and write it into the design

**Answer:** (a) Warn, or refuse the combination.

**What followed:** #3253 made the app refuse such a combination, which was the agent's choice of the two. The agent then told the maintainer what refusing costs: the user has to keep one device's snippets and lose any that are only on the other. It asked whether to warn and allow instead. The maintainer agreed on 23 December 2026 ("Sure"), so **Combine both** now warns and can still be chosen. Sync spec §6.6 has the rule.

### 11. Is a hand-written, tested list of synced fields acceptable?

The design says the list matching database columns to synced fields must be generated. It is written by hand, and tests check that every field is covered and matched correctly.

- (a) Yes, change the requirement *(recommended)*
- (b) No, generate it

**Answer:** (a) Yes, change the requirement.

**What followed:** `sync-spec.md` now allows a hand-written mapping that tests prove.

### 12. One unused code path would permanently delete a venue that a program in the trash still names. What should happen to it?

The design says such a venue is never erased. Nothing calls this path today.

- (a) Fix or remove the path *(recommended)*
- (b) Narrow the design

**Answer:** (a) Fix or remove the path.

**What followed:** The work goes in a pull request of its own, after this record.

### 13. When sync waits because the connection is metered, should the toolbar message link to the setting?

The design says it does. The link exists only in Settings; elsewhere the message just names the setting.

- (a) Leave it, and correct the design *(recommended)*
- (b) Add the link

**Answer:** (a) Leave it, and correct the design.

**What followed:** `sync.md` and `sync-spec.md` §6.12 now describe the app's message.

### 14. Should the server email you when it refuses many uploads?

It emails you about full storage and failed clean-ups, but not this. A run of refusals is the first sign that an app version is sending something wrong.

- (a) Yes, when server work next comes up *(recommended)*
- (b) No, accept going without

**Answer:** (b) No, accept going without. *Differs from the recommendation.*

**What followed:** `sync.md` records that going without is accepted.

### 15. Should deletion markers for tags, authors, venues and similar items ever be cleaned up?

Dances and programs are cleaned up after 30 days. The markers for other kinds stay for good. They are small.

- (a) Keep them, and say so in the design *(recommended)*
- (b) Plan a clean-up

**Answer:** (a) Keep them, and say so in the design.

**What followed:** `sync.md` now says they are kept. It also corrects the background above: dances and programs are cleaned up after 30 days only by default, and one that Device Sync has published keeps its deletion marker.

## Privacy wording

### 16. May three explanatory notes in the privacy catalogue be corrected?

One calls performer names contested although you ruled on them, one names the wrong home for the settings list, and one says device-only data is never saved to a file although your own backups include it. No field’s classification would change.

- (a) Yes, correct all three *(recommended)*
- (b) Leave them

**Answer:** (a) Yes, correct all three.

**What followed:** Corrected in `field_registry.dart`, and the generated catalogue with it. The note on `programs.pay_minor_units` and `.github/instructions/privacy-registry.instructions.md` made the same false claim about device-only data. The question did not name them; correcting them too was the agent's call. No classification changed.

### 17. Should the privacy catalogue gain a column for app-store privacy answers?

The document said to reconsider once sync shipped. The answers already have a home in the store listing document.

- (a) No, keep them there *(recommended)*
- (b) Yes, add the column

**Answer:** (a) No, keep them there.

**What followed:** `docs/dev/data-classification.md` records the answer.

### 18. Should the guide’s list of what syncs include a venue’s Time?

Device Sync copies it, as it does the schedule and price. The list leaves it out.

- (a) Yes, add it to the list *(recommended)*
- (b) No, stop syncing it (a code change)

**Answer:** (a) Yes, add it to the list.

**What followed:** Added to the Device Sync guide.

### 19. Should the sharing guide say outright that a program’s own Notes print at the end of every shared set list and PDF?

It says only “event details”. There is no switch to leave notes out, so someone could share private notes without knowing.

- (a) Yes, say so *(recommended)*
- (b) No, the current wording is enough
- (c) Say so, and add a switch

**Answer:** (a) Yes, say so.

**What followed:** The sharing guide says so.

## Dances and figures

### 20. Should Dance Organiser imports record the second dancer in a line like “partner courtesy turn larks”?

You decided that imports leave that dancer out unless the source states it. This importer records the larks, because the line names them.

- (a) Yes; say so in the design *(recommended)*
- (b) No; change the import

**Answer:** (a) Yes; say so in the design.

**What followed:** `docs/design/dialect.md` says so.

### 21. Should the English editor offer only the numbered places a formation has?

The record says so. The editor offers first to sixth place everywhere. A planned design works out places from the set size, so a limit fits better there.

- (a) Leave the editor, and correct the record *(recommended)*
- (b) Build the limit now

**Answer:** (a) Leave the editor, and correct the record.

**What followed:** ADR-006 is amended.

### 22. Should an English circle ask who is circling in a duple minor?

The record says no; the editor asks everywhere. It is optional, and hiding it could hide a value an import stored.

- (a) Keep asking, and correct the record *(recommended)*
- (b) Hide it

**Answer:** (a) Keep asking, and correct the record.

**What followed:** ADR-006 is amended.

### 23. Should the app warn about an unusual beat count for a figure?

The square dance record says it does, but the app never shows the warning, for squares or contra. A survey counted over 20,000 of them on imported dances.

- (a) Don’t show it, and say so in the record *(recommended)*
- (b) Show it in the dance editor

**Answer:** (a) Don’t show it, and say so in the record.

**What followed:** ADR-007 and `figure-taxonomy.md` say so.

### 24. Add two club beat counts to the normal list: 6 for right and left through, 4 for forward and back?

The square dance record gives both and says club counts should not be flagged. Users would see no difference today.

- (a) Add them *(recommended)*
- (b) Leave them out, and say so

**Answer:** (b) Leave them out, and say so. *Differs from the recommendation.*

**What followed:** ADR-007 says so.

### 25. Should two more parts of the contra-to-English rules make the app re-check saved dances after an update?

They are values the editor fills in itself, and which dancer a turn ends facing. Nothing is wrong today, but a release that changed only these would leave some dances with the old result.

- (a) Yes, the next time those tables change *(recommended)*
- (b) No, record the two exceptions

**Answer:** (a) Yes, the next time those tables change.

**What followed:** ADR-010 records it for the next change to those tables. No code was changed.

### 26. Should anyone re-measure a more compact dance link?

The notes said to think again once six English changes landed, and they have. A new format would stop older app versions from opening new links.

- (a) Drop the reminder *(recommended)*
- (b) Re-measure first

**Answer:** (a) Drop the reminder.

**What followed:** The reminder is gone from `figure-taxonomy.md`.

### 27. Typing “star left 1 & 1/8” leaves the line as text, but importing it rounds the amount with a note. Should typing do the same?

Your rounding rule was for amounts the app can’t store. Typed lines and Re-check treat the rounding note as text left unread. Found while checking the import design.

- (a) Yes, round when typed too *(recommended)*
- (b) No, leave it as text

**Answer:** (b) No, leave it as text. *Differs from the recommendation.*

**What followed:** No code was changed. `docs/design/imports.md` records the choice.

## Accessibility

### 28. Is changing the font, its weight and the line spacing in Perform still a requirement?

The accessibility page requires it. Perform changes only the text size, and bold follows the device setting. I found no request for the rest.

- (a) Narrow it to text size, with bold from the device *(recommended)*
- (b) Keep it, marked as not met

**Answer:** (a) Narrow it to text size, with bold from the device.

**What followed:** The accessibility page is narrowed.

### 29. Should Windows and Linux screen-reader checks become required for a release?

The plan was to require them as the beta matured. They are still optional, and requiring them needs testers and equipment.

- (a) Keep them optional after 1.0 *(recommended)*
- (b) Require them (name the release in the note)
- (c) Leave undecided, and record that

**Answer:** (a) Keep them optional after 1.0.

**What followed:** The accessibility page says so.

### 30. Are two overdue accessibility to-dos still wanted?

They are checking how the web accessibility rules apply to an app like this, and deciding whether exported PDFs should carry the structure screen readers use.

- (a) Keep both, marked not done as of 1.0.0 *(recommended)*
- (b) Drop both
- (c) Keep one (say which)

**Answer:** (a) Keep both, marked not done as of 1.0.0.

**What followed:** The accessibility page marks both as not done and still wanted.

## Guide, beta and labels

### 31. Where should the app say that an online store has gone?

The full message with its three choices appears only while Settings, Device Sync is open. The guide reads as if the app tells you anywhere, so a caller whose sync has stopped may not notice.

- (a) Say in the guide where it appears
- (b) Have the app show it more widely
- (c) Both, guide first *(recommended)*

**Answer:** (a) Say in the guide where it appears. *Differs from the recommendation.*

**What followed:** The Device Sync guide says where the message appears.

### 32. Does a beta program continue for each new version?

You closed the beta item, and the roadmap says minor versions still get a beta first. The beta guide still speaks of the beta program.

- (a) Yes; add one sentence saying so *(recommended)*
- (b) No; reword the guide and the label
- (c) Leave it

**Answer:** (a) Yes; add one sentence saying so.

**What followed:** The beta guide has the sentence.

### 33. What should happen to the “stable” issue label?

It means “after the beta, maybe not before 1.0.0”, so it can’t be applied any more. Three open issues carry it: 2356, 1423 and 491.

- (a) Retire it, after relabelling those three *(recommended)*
- (b) Keep it for history
- (c) Give it a new meaning

**Answer:** (a) Retire it, after relabelling those three.

**What followed:** The label is off the two of those issues that were still open (#2356 and #491; #1423 had closed). `.github/labels.yml` and the triage guide call it retired. Keeping it on closed issues, rather than deleting it, is the agent's call.

### 34. Should recruiting still put Android testers first?

Google’s requirement of 12 testers for 14 days should be complete by now, but only Play Console shows whether the count held.

- (a) Wait for Play Console, then drop it *(recommended)*
- (b) Drop it now
- (c) Keep it

**Answer:** (b) Drop it now. *Differs from the recommendation.*

**What followed:** `docs/product/beta-recruitment.md` no longer puts them first.

## Follow-up work I haven’t started

### 35. Fix the search speed check?

Six of its ten searches find nothing, because its test data lacks the word index and other values, so a real slowdown could pass. Re-measured times may come close to its 50 ms limit.

- (a) Fix the data, fail when a search finds nothing, and re-measure *(recommended)*
- (b) Leave it, with the caveat now in the design

**Answer:** (b) Leave it, with the caveat now in the design. *Differs from the recommendation.*

**What followed:** Nothing was changed. `docs/design/search.md` already carries the caveat.

### 36. Extend the automatic check for deleted sync items to two tables it misses?

It skips custom difficulty levels and event rules. It also misses one way of switching off certificate checks. I know of no bug that either is hiding.

- (a) Yes *(recommended)*
- (b) No

**Answer:** (a) Yes.

**What followed:** The work goes in a pull request of its own, after this record.

### 37. Write tests for the nine sync behaviours the design requires but nothing tests?

Examples: a malformed device ID in a server address, and a tag and an author with the same name. I found the gaps by searching, not by breaking the code.

- (a) Yes, in one pull request *(recommended)*
- (b) File an issue for later
- (c) No

**Answer:** (a) Yes, in one pull request.

**What followed:** The work goes in a pull request of its own, after this record.

### 38. Fix the out-of-date code comments the audit came across?

About a dozen, in release scripts, import code and the figure list. Comments were outside this audit.

- (a) Yes, in one pull request *(recommended)*
- (b) No

**Answer:** (a) Yes, in one pull request.

**What followed:** The work goes in a pull request of its own, after this record.

### 39. How should long documents show section sizes?

Their contents lists give a line count per section, and 25 of 62 counts were wrong. An exact check would fail on most edits.

- (a) Drop the counts and keep the lists *(recommended)*
- (b) Check them with a tolerance
- (c) Leave them as they are

**Answer:** (a) Drop the counts and keep the lists.

**What followed:** The counts are gone from the four documents that had them.
