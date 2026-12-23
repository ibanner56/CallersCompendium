# Findings, documentation audit (2026-12-22)

This audit read the project's prose against the code on `main` at `3ad8968f8` (22 December 2026, the day after 1.0.0) and recorded 412 findings. Each has a heading below, so "documentation audit finding S10-1" resolves here. By kind: false now, 275; stale status, 72; contradicts another document, 48; dead reference, 16; asserts behaviour that cannot be checked, 1.

**In scope:** `docs/design/`, `docs/adr/`, `docs/user/`, `docs/dev/`, `docs/beta/`, `docs/research/`, `docs/product/`, `docs/ROADMAP.md`, `README.md`, `CONTRIBUTING.md`, `SECURITY.md` and `AGENTS.md`. **Out of scope:** generated files (their sources were read instead), `packages/compendium_rubric/docs/`, the changelogs and other release-managed records, and code comments. The dated records in `docs/dev/audits/` and `docs/ROADMAP-archive.md` had their links checked but not their claims; that was the audit lead's call, because they describe the past on purpose. Documents added to `main` after that commit, such as ADR-011, `docs/dev/agents/release-run.md` and `docs/dev/agents/release-gates.md`, were not read.

**How it was done.** The documents were split into 35 sections (S01 to S35), and one agent read each section in full. A second agent then checked every finding against the code before anything was changed. Agents that had not seen the conclusions reviewed the first version of each group of fixes, except where a pull request says otherwise. The audit lead re-checked a sample.

Everything here was written by agents, severities and outcomes included. The maintainer asked for the audit but had not reviewed this record when it was written, and nothing in it is a maintainer decision. Where a fix needed a product or policy choice, the outcome names the question put to the maintainer. Keeping the record in this folder follows the earlier audits and is an agent's choice.

The fixes are in #3206 (design notes), #3207 (ADRs and research notes), #3208 (Device Sync), #3209 (developer and release docs), #3223 (user guide and beta docs) and #3227 (imports, figure taxonomy, ADR-010 and the glossary). Of the 412 findings, 368 were fixed, 38 turn on a choice that is the maintainer's, 3 have a fix prepared for a pull request of its own (`merging.md`), and 3 had no change made here. The questions were open when this was written. The maintainer answered them the same day: see [maintainer-decisions.md](maintainer-decisions.md), which also says what followed. The outcomes below keep their first wording, with the question's number added.

Line numbers are at `3ad8968f8` and are not kept current. Quotes are the lines at the cited place, so many start or stop mid-sentence. In quoted text a Markdown link is written with a space, `[text] (target)`, so that it does not resolve from here. Evidence called a "probe" came from a small throwaway script that was not kept.

## Coverage

Every in-scope line was read. The claim counts are the readers' estimates.

| Section | Read | Claims checked | Findings |
| --- | --- | --- | --- |
| S01 | README.md 1-183 (all); CONTRIBUTING.md 1-747 (all); SECURITY.md 1-68 (all); AGENTS.md 1-151 (all); docs/ROADMAP.md 1-247 (all); docs/dev/README.md 1-184 (all); docs/dev/agents/README.md 1-40 (all) | about 250 | 7 |
| S02 | docs/dev/agents/code-review.md 1-422 (all); docs/dev/agents/merging.md 1-386 (all); docs/dev/agents/verification.md 1-311 (all); docs/dev/agents/session-cost.md 1-271 (all); docs/dev/agents/triage.md 1-63 (all); docs/dev/agents/releasing.md 1-105 (all); docs/dev/agents/incidents.md 1-930 (all); docs/dev/design-review.md 1-834 (all) | about 300 | 10 |
| S03 | docs/dev/releasing.md 1-2346 (all); docs/dev/release-checklist.md 1-397 (all); docs/dev/release-notes-first-beta.md 1-58 (all); docs/dev/release-notes-recurring.md 1-82 (all) | about 330 | 21 |
| S04 | docs/dev/localization.md 1-693 (all); docs/dev/athenaeum-operations.md 1-651 (all); docs/dev/store-submission/README.md 1-236 (all); docs/dev/store-submission/app-store.md 1-242 (all); docs/dev/store-submission/google-play.md 1-268 (all); docs/dev/store-submission/listing-copy.md 1-395 (all); docs/dev/store-submission/privacy-policy.md 1-241 (all); packages/compendium_core/lib/src/privacy/field_registry.dart 1-1250 (all); packages/compendium_core/lib/src/privacy/settings_registry.dart 1-782 (all); packages/compendium_core/lib/src/privacy/data_classification.dart 1-345 (all); docs/dev/data-classification.md prose 1-235 (generated block checked through its registry source) | about 420 | 12 |
| S05 | docs/adr/001-application-stack.md 1-81 (all); docs/adr/002-distribution-and-update-channels.md 1-642 (all); docs/adr/003-linux-native-distribution-channel.md 1-178 (all); docs/adr/005-custom-dance-difficulty-vocabulary.md 1-95 (all); docs/adr/008-rubric-choreography-assistance.md 1-663 (all); docs/adr/009-ecd-formations-aligned-with-ecddb.md 1-374 (all); docs/adr/template.md 1-28 (all) | about 230 | 8 |
| S06 | docs/adr/004-device-sync-and-athenaeum.md 1-1823 (all) | about 230 | 7 |
| S07 | docs/adr/006-english-country-dance-canonical-grammar.md 1-2579 (all) | about 420 | 14 |
| S08 | docs/adr/007-square-dance-canonical-grammar.md 1-1732 (all) | about 210 | 12 |
| S09 | docs/adr/010-figures-borrowed-across-dance-forms.md 1-1489 (all); docs/design/dialect.md 1-853 (all) | about 200 | 11 |
| S10 | docs/design/domain-model.md 1-635 (all); docs/design/storage.md 1-1496 (all) | about 400 | 13 |
| S11 | docs/design/figure-taxonomy.md 1-2400 (all) | about 400 | 17 |
| S12 | docs/design/figure-taxonomy.md 2400-4733 (all); docs/design/figure-taxonomy.md 1-30 | about 350 | 6 |
| S13 | docs/design/imports.md 1-1900 | about 340 | 15 |
| S14 | docs/design/imports.md 1900-3800 (all); docs/design/imports.md 1-52 and headings; packages/compendium_core/lib/src/imports/: callersbox_figure_dialect.dart (parts), callersbox_adapter.dart (parts), figure_front_end_fan_out.dart (parts), figure_parser.dart (parts), contradb_figure_dialect.dart (parts), while_container.dart (parts), generic_json_adapter.dart, published_collection.dart, csv_adapter.dart, csv_import.dart, text_document_adapter.dart, label_lines.dart, dance_organiser_adapter.dart, dance_organiser_import.dart, dance_organiser_programs.dart, rtf_text.dart (most), figure_text_lines.dart, borrowed_figure_reading.dart; app/lib/src: published_collections/, data/import_io.dart (parts), data/title_list_import.dart, data/online_title_lookup.dart, data/csv_import_mapping.dart, data/dance_organiser_mdb_reader.dart, data/dance_organiser_events_worker.dart, data/import_work_runner.dart, screens/import_review_screen.dart (parts), screens/import_csv_mapping.dart (parts); tools/dance_organiser_fixture/ | about 330 | 15 |
| S15 | docs/design/imports.md 3780-5640 (all); docs/design/imports.md 1-52, 3340-3380, 3480-3510 (context) | about 430 | 11 |
| S16 | docs/design/search.md 1-1443 (all); docs/design/suggestions.md 1-429 (all); docs/design/callersbox-snapshot.md 1-88 (all) | about 420 | 16 |
| S17 | docs/design/tags-and-people.md 1-975 (all); docs/design/history-filters.md 1-627 (all) | about 200 | 15 |
| S18 | docs/design/bulk-selection.md 1-641 (all); docs/design/add-to-program-sheet.md 1-467 (all); docs/design/selectable-text.md 1-317 (all); docs/design/iconography.md 1-70 (all) | about 260 | 11 |
| S19 | docs/design/ux.md 1-773 (all; 111-578 twice); docs/design/ux-modernization.md 1-822 (all); docs/design/wireframes/README.md 1-50 (all); docs/research/accessibility-baseline.md 1-45; app/lib/src/widgets/dance_list_tile.dart 100-620; app/lib/src/widgets/dance_row_chip_line.dart; app/lib/src/widgets/active_criteria_row.dart; app/lib/src/widgets/search_panel_bar.dart; app/lib/src/widgets/pinned_while_room_sliver.dart; app/lib/src/widgets/facet_panel.dart (parts); app/lib/src/widgets/calling_history_scopes.dart 1-140; app/lib/src/widgets/add_to_program_list.dart; app/lib/src/widgets/add_to_program_sheet.dart 40-420; app/lib/src/screens/dance_list_screen.dart 2899-4926 (most); app/lib/src/screens/dance_detail_screen.dart 600-2075 (most); app/lib/src/widgets/figure_table.dart 60-420; app/lib/src/widgets/move_autocomplete.dart 376-830; app/lib/src/widgets/figure_list_editor.dart (most of 593-4005, 5822-5992); app/lib/src/widgets/figure_param_editors.dart 855-1080; app/lib/src/widgets/multi_select_dropdown.dart 20-260; app/lib/src/editor/figure_draft.dart (parts); app/lib/src/editor/figure_entry_controller.dart 25-53; app/lib/src/screens/dance_editor/dance_editor_form.dart 446-2445 (most); app/lib/src/screens/dance_editor/name_picker.dart; app/lib/src/screens/dance_editor/editor_fields.dart 498-570; app/lib/src/screens/dance_editor/dance_editor_controller.dart (parts); app/lib/src/screens/dance_editor_screen.dart 560-690 (parts); app/lib/src/screens/programs_list_screen.dart 60-1553; app/lib/src/widgets/program_list_tile.dart 60-240; app/lib/src/screens/combined_programs_screen.dart 40-594; app/lib/src/screens/program_summary_screen.dart 1030-1230; app/lib/src/widgets/program_template_chooser.dart; app/lib/src/screens/settings/program_templates_screen.dart 43-602; app/lib/src/screens/program_editor_screen.dart 400-545, 2699-3125, 4202-5170, 5170-5520, 5637-5726; app/lib/src/widgets/program_slot_list_editor.dart 200-1928; app/lib/src/widgets/program_event_rules.dart 50-1094; app/lib/src/search/event_rule_check.dart 97-207; app/lib/src/screens/settings/event_rules_screen.dart 43-818; app/lib/src/screens/settings/suggestion_settings_screen.dart 30-361; app/lib/src/widgets/collection_picker.dart 623-1312, 1763-2585 (most); app/lib/src/widgets/picker_suggestions.dart 60-486; app/lib/src/widgets/program_matrix_table.dart 80-2087; packages/compendium_core/lib/src/analysis/program_matrix.dart 1700-2030 (parts); packages/compendium_core/lib/src/model/program.dart (slot-group helpers); packages/compendium_core/lib/src/model/dance.dart 225-262; packages/compendium_core/lib/src/analysis/event_rules.dart 80-190; packages/compendium_core/lib/src/search/filter_compiler.dart (query canonicalization); app/lib/src/editor/editor_undo_stack.dart; packages/compendium_core/lib/src/storage/repositories/program_repository.dart (history query, restore) | about 330 | 21 |
| S20 | docs/design/sync-implementation.md 1-1848 (all) | about 230 | 16 |
| S21 | docs/design/sync-spec.md 1-1948 (all) | about 230 | 16 |
| S22 | docs/design/sync-spec.md 1-48, 1949-3990, 4596-4848, 5308-5445; server/lib/src/athenaeum_app.dart; server/lib/src/athenaeum_config.dart; server/lib/src/athenaeum_schema.dart; server/lib/src/athenaeum_store.dart 1-1100; app/lib/src/sync/sync_http_client.dart; app/lib/src/sync/sync_coordinator.dart; app/lib/src/sync/sync_controller.dart (grep); app/lib/src/data/backup_service.dart 25-275; app/lib/src/screens/settings/device_sync_section.dart 480-660; packages/compendium_core/lib/src/sync/sync_id.dart; packages/compendium_core/lib/src/sync/blob_batch_frames.dart; packages/compendium_core/lib/src/sync/sync_merge.dart; packages/compendium_core/lib/src/sync/sync_quarantine.dart; packages/compendium_core/lib/src/sync/sync_storage.dart (1028-1450, 1886-2075, 2398-2870, 3627-4135, 4233-4680, 5055-5470, 5778-5803); packages/compendium_core/lib/src/privacy/settings_registry.dart (run and part read); packages/compendium_core/lib/src/storage/repositories/reference_edit_repository.dart 325-560; packages/compendium_core/lib/src/storage/repositories/sync_local_repository.dart 431-870 (part); packages/compendium_core/lib/src/storage/tables.dart (unique keys); docs/dev/audits/2026-11-pre-release/maintainer-decisions.md (question 28) | about 230 | 10 |
| S23 | docs/design/sync-spec.md 3900-5611 (all), 1-48 and 3870-3899 for context | about 300 | 5 |
| S24 | docs/design/sync-spec.md 5612-7397 (all), 1-48, and parts of §4.1, §5-5.4, §6.2-6.3, §6.10, §6.12-6.14; server/lib/src/athenaeum_{store,app,schema,break_glass,config,disk}.dart (all); server/bin/athenaeum.dart; server/deploy/athenaeum.conf; server/deploy/smoke_test.sh (most); packages/compendium_core/lib/src/sync/{sync_id,blob_batch_frames,sync_record_kind}.dart (all), sync_codec.dart 225-380 and 560-857; app/lib/src/sync/sync_http_client.dart (all); tools/ci/check_sync_invariants.py (parts); packages/compendium_core/test/storage/normalisation_test.dart (most); server/test/athenaeum_app_test.dart (parts); test names of all sync, server and normalisation tests | about 260 | 11 |
| S25 | docs/design/sync.md 1-2000 (all), plus 2000-2060 and 2200-2250 for amendments | about 190 | 14 |
| S26 | docs/design/sync.md 1-45, 2000-4103; docs/design/sync-spec.md 4.6, 5.2-5.4, 6.1-6.3, 6.7, 6.8, 6.10-6.12 (parts); docs/adr/004-device-sync-and-athenaeum.md 1165-1300; packages/compendium_core/lib/src/sync/ sync_storage, sync_apply, sync_admission, sync_merge, sync_retained_fields, canonical_json (sync_admission whole, others in part); packages/compendium_core/lib/src/storage/ shareable_text, tables (sync tables), repositories (tag, choreographer, venue, published_source, sync_local, repositories.dart in part); packages/compendium_core/lib/src/serialization/archive_service.dart, archive_entity_codec.dart (parts); packages/compendium_core/lib/src/imports/dedupe.dart; packages/compendium_core/lib/src/privacy/field_registry.dart (part); app/lib/src/sync/ http client, network, failure, controller, coordinator (parts); app/lib/src/screens/settings/device_sync_section.dart (tile list); app/lib/src/widgets/sync_now_action.dart; server/lib/src/athenaeum_config.dart, athenaeum_app.dart (routes); packages/compendium_core/test/storage/sync_storage_test.dart (cited tests) | about 130 | 18 |
| S27 | docs/design/sync.md 1-45, 4104-5996 (all) | about 170 | 11 |
| S28 | docs/user/authoring.md 1-1670 (all) | about 400 | 9 |
| S29 | docs/user/collection.md 1-1073 (all); docs/user/custom-figures.md 1-391 (all); docs/user/glossary.md 1-431 (all) | about 430 | 4 |
| S30 | docs/user/imports.md 1-1679 (all) | about 400 | 8 |
| S31 | docs/user/programs.md 1-1243 (all); docs/user/perform.md 1-582 (all); docs/user/getting-started.md 1-264 (all) | about 520 | 4 |
| S32 | docs/user/settings.md 1-1153 (all); docs/user/dialects.md 1-573 (all); docs/user/accessibility.md 1-407 (all) | about 500 | 7 |
| S33 | docs/user/sharing.md 1-962 (all); docs/user/backup-portability.md 1-379 (all); docs/user/device-sync.md 1-618 (all); docs/user/breakglass-access-record.md 1-28 (all) | about 430 | 6 |
| S34 | docs/user/README.md 1-175 (all); docs/user/faq.md 1-426 (all); docs/user/installation.md 1-368 (all); docs/user/style-guide.md 1-446 (all); docs/user/images/README.md 1-68 (all); docs/beta/beta-guide.md 1-184 (all); docs/beta/test-charter.md 1-167 (all); docs/beta/triage-rubric.md 1-186 (all); docs/product/beta-recruitment.md 1-217 (all) | about 230 | 14 |
| S35 | docs/research/accessibility-baseline.md 1-145 (all); docs/research/callers-companion.md 1-292 (all); docs/research/callersbox.md 1-1200 (all); docs/research/contradb.md 1-141 (all); docs/research/trad-squares.md 1-76 (all) | about 230 | 17 |

## What could not be checked

Claims the readers could not settle from the repository or its public history. They were left as they are unless a finding says otherwise.

### S01

- GitHub Pages custom-domain settings (the Pages API returned 403)
- release-signing and release-manifest environment protection rules
- Google Play closed-track and TestFlight state
- GitHub issue statuses being a public preview (CONTRIBUTING.md:95)
- ContraDB authentication behaviour (docs/ROADMAP.md:230)
- 'for most committed rows a gate fails first' (docs/dev/README.md): not checked row by row, database.g.dart in particular

### S02

- code-review.md: behaviour of anthropics/claude-code-action by version (1.0.273 auto mode, 1.0.277 and 1.0.279 restore-config, docs/security.md, skip-with-success): the upstream repository was not read; only checked consistent with the workflow headers.
- code-review.md:111: whether re-running a red run from a non-human push passes the actor check (the doc itself says untested).
- session-cost.md week of 2026-11-18 to 24 usage figures, and the dated 1,429/141/286 comment counts: session usage records are not available and the counts were not re-taken at the old tree.
- incidents.md timings, memory figures, signal sweeps, and the host-exhaustion incident: dated measurements, not repeated.
- incidents.md #1314 'twenty-one commits': the PR head is not in the local clone.
- merging.md quotes of maintainer rulings given in sessions (2026-12-13, 2026-12-14): only their dates were checked against the commits that added them.
- design-review.md round-by-round history (rounds 30 to 50): the review reports are not in the repository.

### S03

- Environment reviewers, deployment branch rules, secrets and AZURE_*/PLAY_* variables (the environments, variables and Pages API paths could not be read; credentials being configured is inferred from v1.0.0's assets and notes)
- Azure, App Store Connect, Play Console and Key Vault statements, including where the next collection key is kept
- The Compendium Analect repository's publishing setup
- The production host's sudo, checkout and docker state
- macOS/Windows packaging outcomes and Finder appearance (read from scripts, not run)
- Whether AGP 9.5.3's lint still fails below JDK 21
- The accessibility and keyboard test descriptions in checklist §7 were compared with the tests' names and header comments, not by running them

### S04

- Live state of App Store Connect, Play Console, TestFlight link, tester counts and the 14-day window
- Host-specific Athenaeum facts (discard timings, Cloudflare and host behaviour)
- Apple and Google policy statements and screenshot sizes
- That DPV v2.3 has 235 pd: terms, and the National Library of Scotland notice
- Who approved each classification where a note cites a decision sheet outside this repository

### S05

- ADR-008 corpus counts (96, 131, 656 dances and compile rates): the corpus and core-set list are not in the repository
- ADR-008 maintainer decisions made in a project discussion, not on GitHub (line 16-17)
- ADR-009 statements about ECDDB's data and external sites were not re-fetched
- ADR-002 facts held in store consoles, signing accounts and repository secrets

### S06

- Historical measurements (912.8 s fuzzy dedupe, 352 KB drafts, 1.5 KB per dance, hosting cost, GPU guess times)
- The maintainer's own VM and Apache state, beyond /heartbeat answering 200
- That @ibanner56 made rulings given in unrecorded planning sessions
- Lines 1347-1460 (repair arithmetic) were checked against sync-spec 6.9 and parts of the coordinator, not re-derived from sync_quarantine.dart line by line

### S07

- External evidence counts (Heywood, UpaDouble, transcription captions, Compendium Analect, ECDDB): the sources are not in the repository.
- What the maintainer said on decision sheets, quoted here but not stored in the repository.
- Details of §9.2 points 7-11 on sync merge and import behaviour were checked only for the named symbols, limits (20 x 512, tempo 30-300, beats per bar 1-12) and schema version, not run.

### S08

- Counts and quotations from the held squares, Ralph Page syllabi, CALLERLAB documents, Caller's Box and other outside sources: the texts are not in the repository.
- Maintainer quotations in §1.1 not recorded in a cited comment (PR #2204's body was not compared).
- §3's dated counts (37 files naming contraTaxonomy, 33 under lib): a 20 November 2026 snapshot, not recounted on that commit.

### S09

- ADR-010 before/after line counts for the corpora (about L1438-1459, 8,286 lines): not re-run
- ADR-010's two-device convergence claim: its test was not run
- Renderer details in dialect.md L41-126: sampled, not checked one by one

### S10

- docs/design/storage.md 41-46: Windows locking behaviour of the relocation; the document itself says CI does not run it
- docs/design/storage.md 209-210: under 50 ms 'on tablet hardware'. CI benchmarks 20,000 dances on a runner, not a tablet
- docs/design/storage.md 382-384: that the fixtures are byte-reproducible; digests match the committed files, the generators were not rerun
- docs/design/domain-model.md 307-312: Caller's Box mirror counts; the mirror is not in the repository
- Retired v1-v39 history entries: read, but their migration code is deleted, so checked only for internal consistency

### S11

- ContraDB source citations (figure.js line numbers, 0 hits for 'courtesy'): not checked
- Caller's Box corpus counts: the mirror is not here, so they were compared only with docs/research/callersbox.md where it carries them
- Rulings attributed to the maintainer in sessions or PR descriptions
- Version-history statements about intermediate behaviour of past versions, checked for symbols and present-tense claims but not by running old commits

### S12

- Corpus counts (survey and Caller's Box line counts): the corpora are not in the checkout
- Rulings attributed to the maintainer that are recorded only in sessions or PR text (a sample on issues was checked)
- How v40 and ECD v1 builds display or reject new figures: no old build was run
- The dance-link dictionary measurements for a v3, whose script is not committed

### S13

- Corpus figures (lines 1516-1532, 1562, 1749-1755, 1879-1888, 542-544): the Caller's Box mirror is not in the repository; all but the gate count name a commit or date.
- Timings: buildCcPrograms 0.6 s / 2.2 s (1031), ~40 s and ~240 MB for a 20,000-dance .USR (1088), commit O(N^2) history.
- Facts read from a real CallersCompanion2.USR (Term rows, ALT marker, Break layout text, 162 Phrase rows): the file is kept out of the repository.
- Quoted maintainer rulings whose source is a chat or PR body not in the tree.

### S14

- Corpus counts, timings and measurements against the maintainer's Caller's Box mirror and Dance Organiser's help file: dated, and the sources are not in the repository.
- Rulings credited to the maintainer or an agent were not traced to their issue comments.
- Tag restore, share-import Undo and calling-history stamping were matched to the code by reading, not run.

### S15

- All corpus counts and measured effects (24,107-dance mirror, Hudson's libraries, 1,475 fragments, per-dance timings): the corpora are not in the repository.
- Named corpus dances (e.g. 135, 953, 4483, 8066, 19800): only their quoted wordings were probed, not the dances.
- Maintainer rulings cited from chat or plan reviews with no issue record.
- One-time startup repairs and backup-restore repairs: keys and call sites confirmed to exist, not executed.
- `~55 recognizers`: the ContraDB list now has 62 entries; left out as an approximate figure about pre-cache cost.

### S16

- All recorded timings (search.md 893-898; suggestions.md 57, 69, 413-427): measured on machines and at commits not named
- The 452-program Seattle shares (suggestions.md 131-135): the only other copy is the comment and constants in suggestions.dart; no source data in the repository
- Statements that the user or maintainer decided something in a session (search.md 598, 969, 1231; suggestions.md 241): no link to check
- ContraDB server behaviour, beyond what the repository's tests and translation script assert (not contacted)

### S17

- Convergence claims under 'What T1 found' (two-device tests exist and their names were read; not run)
- Size, model and wave estimates in the Branches tables (planning opinion)
- Historical statements about the tree at 296b594, acacb05 and 90fe5e8 (not checked out)
- reference_manager_screen.dart was only grepped, not read whole, so T3's source-manager details rest on the core code, ARB strings and settings.md

### S18

- Timing figures in bulk-selection.md (Delete 'Measured', 'Large selections'): dated measurements, not rerun
- selectable-text.md Flutter 3.47 text-joining behaviour: dated implementation note, framework source not opened
- Layout arithmetic in add-to-program-sheet.md 4.5 (260 px left, 163 px overflow, 300 px label): not rerun
- Screen-reader behaviour in selectable-text.md section 5: needs a device; the note says so itself
- N3-1..N3-6 and N4-1..N4-6 quotes matched by script against maintainer-decisions-2026-10-30.md; N5-1..N5-5 compared by eye

### S19

- Sections 1-4, read only in part: compendium_core scoring order in suggestions, matrix column and collision building for own figures, matrix PDF layout, and compound expansion (expandCompound). Their app-side callers were read; nothing was run
- ux.md: who decided what (maintainer or agent, sections 1 and 3 attributions) was not checked against issues
- ux.md: full entry of a standard dance in \<1 min without the mouse
- ux.md: \<50 ms query budget (a target, not measured here)
- ux.md: 716/246/270 px figures match the numbers asserted in app/test/dance_editor_figures_offset_test.dart; the test was not run
- ux.md: 3.12x/2.3x large-text layout statements in the Matrix and tab bullets
- ux-modernization.md: comparisons with the source IDE themes

### S20

- The deployed policy page and the live Athenaeum server: judged only from the repository copies and evidence/W16.md
- The §9 bucket 'Done when' claims are taken from the unit records marked complete; I did not run the conformance tests
- The 912.8 s / 0.64-rows dedupe measurement: only checked that spec and ADR quote the same figures
- Statements about review rounds, earlier drafts and who decided what: not checkable from the code

### S21

- Behaviour of real hardware or two devices (OS backup restore, clocks, network timing): read in code only, not run
- Performance and size figures: not re-measured
- What third-party proxies or operators log or retain

### S22

- Measured timing, memory and throughput figures in section 5's rationale and the 6.3 amendments
- dart:io trust-store and iOS/Android platform statements
- Maintainer rulings quoted from planning sessions that are not recorded in the repository
- sync_controller.dart was read in part only: the connection gate, replacement confirmation and detach clearing match the spec; the rest was not read

### S23

- The 6.10 fuzzy-tier timings and pair counts (4968-4987): the measuring harness is not in the repository's sync code; not re-run
- What builds v0.7.0 to v0.11.2-beta do on receipt of newer keys: taken from the text, old tags not checked out
- User-merge limits (4 three-way, late citation): stated as test findings; the code was read for consistency only
- Server-side deploy-order MUSTs are operational rules; only the registry-driven validation behind them was checked

### S24

- Whether each §9 test really fails against the mutation the spec names: that needs mutation runs, which this read-only pass did not do; most client vectors were matched by test name only
- The running hosted deployment (proxy settings, alerts, retention, plaintext refusal): only the committed Apache config and smoke_test.sh were checked
- Whether alerting, retention proof, break-glass and lost-ID support were exercised on the live server: no record found in the repository
- Maintainer rulings quoted with dates (for example 2026-09-22, 2026-10-02): not each traced to a source
- Behaviour of third-party proxies and clients other than Apache's documented default (nginx default, curl --hsts and redirect behaviour): from general knowledge

### S25

- Baseline manifest size '~1.4 MB at 11,500 records' and 'tens of bytes per pair ... a few megabytes' (not measured)
- Whether C6/C7 were formally passed: no record found in the repository
- History of earlier drafts and review rounds (narrative, not checkable from code)

### S26

- L4102 'The first sync of a large library is ~17 MB': no measurement in the repository to check it against (ADR-004:1136 gives the same estimate)
- L2577-2581 round-37 statement that no include-deleted read exists: dated review record, not reported although such reads exist now

### S27

- That each Testing bullet was 'mutation-proved' as described: would need the mutations rerun
- That every Testing bullet has a matching test: tests were matched by name and only a few were opened
- Live server configuration, alert delivery and proxy behaviour: known only from .github/tracking/adr-004/evidence/W16.md (2026-09-09)
- Review-round history (round numbers, who found what)

### S28

- Device behaviour of image reading: Apple Vision and Windows OCR language coverage, HEIC on Windows needing Store extensions, the iOS photo picker and iCloud download (lines 845-868); the Dart side was checked, the native handlers were not read
- Handwriting 'may come out wrong' (line 875)
- The screenshot at line 132 was not compared with the current UI
- Merge detail listing, choreography check sheet and calling-card bar units were checked by reading strings, comments and tests, not by running the app

### S29

- custom-figures.md 'A device with an older version': what earlier app builds mark Needs repair or fail to read; no older build was run or read
- glossary.md/device-sync 30-day store expiry: server-side; only compared with the guides and app strings
- Live behaviour of The Caller's Box and ContraDB (match counts, page size as the site answers it): no site was queried
- Visual layout claims (what folds into the menu at which width, scroll behaviour) were read in code, not seen running

### S30

- Lines 142-143: 'About three in ten of the dances matching a typical search': agrees with docs/research/callersbox.md:478 and callersbox_online.dart:69 (31% of one measured search), live rate not re-measured
- Lines 403-420: some Android camera apps keep a gallery copy; iCloud-only photo needs a connection (OS behaviour)
- Lines 1173-1193: where DanceOrg.mdb sits on Windows and in CrossOver; 'about 3,000 dances' in a fresh Dance Organiser install (third-party facts)
- Line 822: a typical Caller's Companion library is around 20 MB

### S31

- Store distribution (Google Play closed test, open TestFlight beta; getting-started.md:51-52): agrees with README.md:30-31, installation.md and faq.md, but the stores' live state was not checked.
- What the screenshots show: images were not compared with the current app.
- On-screen layout, legibility and OS behaviour (contrast ratio, screen staying awake, full screen covering the taskbar): checked only as code that requests them, not observed on a device.

### S32

- Screen-reader output on VoiceOver, TalkBack, Narrator, NVDA, JAWS and Orca: needs devices.
- The names macOS gives its own menu items, and OS-level behaviour of installers and temp folders: needs those systems.
- That the stage theme reaches 7:1: read from theme code and its test names; contrast was not recomputed.
- Checked only against the app's own setting descriptions and API docs, not traced through the implementation: calling-history dating and sort rules, linking earlier programs to a venue, the suggestion factors, and what a failed database reset leaves behind.

### S33

- sharing.md: how the iPhone Camera, Android camera or Google Lens treat a dance code (third-party behaviour).
- sharing.md: 'Calendar apps differ in what they do with a file they have imported before' (third-party behaviour).
- backup-portability.md 'Your device's own backup': what Android and Apple copy and restore. Only the app side was checked (no opt-out in the Android manifest; no exclusion of the app's data on iOS found).
- breakglass-access-record.md: that every break-glass action has a record here, and the details of the 2026-09-09 entry (operator statements). The claims about the server's log (names device ID and blob hashes, nulled after 30 days) are true in athenaeum_store.dart.

### S34

- Whether the v1.0.0 Windows and macOS files are really signed and notarized: the workflow signs Windows only when configured, and I did not download the artifacts
- TestFlight link, open-beta state and 'Previous Builds' list; Play Console tester count and closed-test state (external)
- Which distributions meet the GTK 3 and glibc needs, AppImageLauncher and fusermount behaviour, SmartScreen wording and macOS translocation (needs those systems)
- That uninstalling the app removes data on each phone OS, and that a 0.1.0-beta.1 backup still restores in 1.0.0 (code tolerates old envelopes; not run)
- Whether every control in the seven other screenshots matches 1.0.0: opened, not compared one by one with a running app

### S35

- All corpus counts and before/after percentages in callersbox.md: the local mirror and the harnesses are not in the repository.
- What The Caller's Box, its glossary, its search and its JSON export do or say, including quoted glossary text and permission tiers.
- ContraDB source quotes (figure.js, param.js, chooser.js), its stored-title counts and the four offsets that return HTTP 500.
- Caller's Companion facts: user count, .USR tables and row counts, the 294-line Phrase spike figures.
- The square-dance syllabi, Northern Junket, CDSS, Hume and Waterloo readings in trad-squares.md; only agreement with ADR-007 was checked, and no conflict was found.
- callersbox.md:601-607: the courtesy-turn `who` table adds to 108 of the stated 115 lines; which number is off cannot be told without the mirror.
- callersbox.md:409-414: the listed gate annotations add to 81 of the stated 82 lines; same reason.


# Findings by section

## S01-1: `docs/ROADMAP.md`, line 37

**Kind:** stale status · **Severity:** medium

**The text said:** the beta and ship-gate checkpoints are still outstanding

**Evidence:** GitHub releases API: v1.0.0 is a stable, non-prerelease release (published 2026-12-22T04:07Z) and Device Sync is in it, reachable from Settings and off by default. docs/ROADMAP.md 7.3 was ticked on 2026-12-22 (PR #3203, maintainer decision 'we're out of beta now'). A ship gate still described as ahead of a shipped stable release cannot be literally current. But no recorded maintainer ruling says C6 (beta, 'an explicit qualitative maintainer judgment' in sync-implementation.md) or C7 (ship gate) was passed or waived: I looked in docs/dev/audits/*/maintainer-decisions*.md. Either the checkpoints were met and the docs are stale, or the feature shipped as experimental with them deliberately open.

**Checked again by:** v1.0.0 is a published stable release; grepped C6/C7 and 'ship gate' across docs: all still say outstanding, and no record under docs/dev/audits rules on them.

**Outcome:** Put to the maintainer: whether Device Sync's beta and ship-gate checkpoints count as passed, now that it has shipped as experimental in 1.0.0. The text is unchanged. Answered on 22 December 2026: question 5 in [maintainer-decisions.md](maintainer-decisions.md).

## S01-2: `CONTRIBUTING.md`, line 658

**Kind:** false now · **Severity:** medium

**The text said:** fvm flutter run -d chrome       # quick web preview (not a shipping target)

**Evidence:** The app cannot be built for the web. There is no app/web directory (never one in git history), and code in app/lib imports dart:ffi-only libraries unconditionally: app/lib/src/data/recovery_copy.dart:9 and migration_guard.dart:8 import package:sqlite3/sqlite3.dart, app/lib/src/sync/sync_isolate.dart:6 imports package:drift/native.dart, app/lib/src/update/current_platform.dart:8 imports dart:ffi. Ran 'dart compile js' on a scratch file importing only package:drift/native.dart: "Error: Dart library 'dart:ffi' is not available on this platform." I did not run 'flutter run -d chrome' itself. The line dates from c9306a98a (#129).

**Checked again by:** No app/web directory in the tree or history; app/lib imports dart:ffi, package:sqlite3/sqlite3.dart and drift/native.dart unconditionally. Did not run the web build.

**Outcome:** Fixed in #3209.

## S01-3: `docs/ROADMAP.md`, line 156

**Kind:** false now · **Severity:** medium

**The text said:** a shipped, read-only definition and description for every built-in figure

**Evidence:** Probe calling figureGlossaryEntries on each taxonomy printed: contra 66 entries, 66 with a definition; ECD 60 entries, 0; square 26 entries, 0. packages/compendium_core/lib/src/taxonomy/ has contra_figure_definitions.dart only, and figure_glossary_test.dart checks contra only. ADR-006 §9.9 and docs/user/custom-figures.md:52-53 say only contra figures have definitions. The next sentence, 'A test requires every taxonomy figure to have one', is false for the same reason. True when written, before ECD and squares were listed.

**Checked again by:** Only contra_figure_definitions.dart exists; figureGlossaryEntries defaults to contraFigureDefinitions and figure_glossary_test.dart iterates contraTaxonomy only. The 0-definitions count for ECD and square is the finder's probe, not re-run.

**Outcome:** Fixed in #3209.

## S01-4: `docs/ROADMAP.md`, line 59

**Kind:** false now · **Severity:** low

**The text said:** only the publish job gets `contents: write`

**Evidence:** .github/workflows/release.yml grants contents: write to two jobs: publish_draft (line 1692) and pages (line 2368, 'push the manifest to the gh-pages branch'). No job is named publish. docs/dev/releasing.md 'Safety model' (from line 113) describes both correctly.

**Checked again by:** release.yml: contents: write appears on publish_draft and pages only.

**Outcome:** Fixed in #3209.

## S01-5: `CONTRIBUTING.md`, line 356

**Kind:** false now · **Severity:** low

**The text said:** the dependency exists only in a comment, and the two locations are ninety lines apart

**Evidence:** In packages/compendium_core/lib/src/storage/repositories/repositories.dart the hard DELETE is near line 1061 and the raw settings reads run from line 1044 to line 3359. There is no single pair of locations ninety lines apart.

**Checked again by:** grep 'FROM settings' in repositories.dart: about thirty by-key reads spread through the file.

**Outcome:** Fixed in #3209.

## S01-6: `CONTRIBUTING.md`, line 361

**Kind:** false now · **Severity:** low

**The text said:** is excluded by name in the script rather than by narrowing the detection pattern

**Evidence:** tools/ci/check_settings_marker_reads.py:82 and :119: '_SELECT_FROM_SETTINGS_RE requires SELECT, so the DELETE never matches.' _NOTED_EXCEPTIONS is only used at line 592, to fail if the named file no longer exists; it excludes nothing. The script's comments call it documentation by name.

**Checked again by:** check_settings_marker_reads.py: the pattern requires SELECT; _NOTED_EXCEPTIONS is used only to check the file still exists.

**Outcome:** Fixed in #3209.

## S01-7: `AGENTS.md`, line 75

**Kind:** contradicts another document · **Severity:** low

**The text said:** Generated files carry a `<!-- generated-by: ... -->` marker on the first line

**Evidence:** docs/dev/README.md:136-141 limits the marker to generated Markdown, and the code agrees with it: database.g.dart and generated_sync_allow_list.dart start '// GENERATED CODE - DO NOT MODIFY BY HAND', and gen-l10n output has no marker. git grep 'generated-by:' finds only docs/dev/data-classification.md as an actual generated file. An agent relying on AGENTS.md would take an unmarked l10n or bundled-guide file as hand-editable.

**Checked again by:** git grep 'generated-by:' finds one generated file, a Markdown one; docs/dev/README.md limits the marker to Markdown. AGENTS.md is 8186 of 8192 bytes; budget check passes.

**Outcome:** Fixed in #3209. The same words in `.github/skills/code-review/SKILL.md` were fixed there too.

## S02-1: `docs/dev/agents/merging.md`, line not given

**Kind:** false now · **Severity:** high

**The text said:** (Not quoted.)

**Evidence:** One statement about how pull requests are merged did not match the live settings.

**Outcome:** Put to the maintainer, with the details. Answered on 22 December 2026: question 1 in [maintainer-decisions.md](maintainer-decisions.md).

## S02-2: `docs/dev/agents/merging.md`, line 374

**Kind:** false now · **Severity:** medium

**The text said:** `main` is the only long-lived branch. The last two others are gone: `athenaeum`,

**Evidence:** `release/1.0` exists on origin (gh api branches/release%2F1.0: tip d984075d, committed 2026-12-22T18:42Z) and has already taken PRs #3198 and #3200. docs/dev/releasing.md 'Release lines' (added by #3189, 2026-12-22) gives every minor its own `release/X.Y` branch and says to keep it after it retires. The sentence dates from #2208 (2026-11-15).

**Checked again by:** release/1.0 exists on origin; releasing.md Release lines says main takes every merge and to keep retired lines.

**Outcome:** Has a fix prepared for a pull request of its own, which the maintainer merges because it changes the merge guide.

## S02-3: `docs/dev/agents/merging.md`, line 285

**Kind:** stale status · **Severity:** medium

**The text said:** **Not for a PR into `main` that changes `app/pubspec.yaml`.** The `Release PR title` workflow runs on it

**Evidence:** .github/workflows/release-pr-title.yml `on.pull_request.branches: [main, 'release/[0-9]*']` since #3189 (2026-12-22): it also runs on a PR into a release line, where every release but a minor's first beta is prepared (releasing.md step 3). merge-gate's `needs` in ci.yml does not include it, so auto-merge does not wait for it there either. As written, the exception does not cover stable, patch and re-soak preparation PRs.

**Checked again by:** release-pr-title.yml branches: [main, 'release/[0-9]*'].

**Outcome:** Has a fix prepared for a pull request of its own, which the maintainer merges because it changes the merge guide.

## S02-4: `docs/dev/agents/merging.md`, line 126

**Kind:** contradicts another document · **Severity:** medium

**The text said:** Right before merging (or enabling auto-merge), list what `main` gained and what the PR changes.

**Evidence:** The sync section (lines 109-192) assumes the base is `main`: the commands use `origin/main`, and a touching change means 'sync with `main`'. PRs into `release/X.Y` now exist (#3198, #3200 on 2026-12-22). For one, `git merge-base origin/main HEAD` is the line's fork point, so `main`'s side is everything merged since the cut, and following the rule would merge `main` into the line. docs/dev/releasing.md 'Release lines' forbids that: only promotion blockers are cherry-picked, and under 'Fork point' it says `main` work squash-merged into a line 'is caught by review, not by this'. Nothing in merging.md limits the section to PRs into `main`.

**Checked again by:** releasing.md Release lines and Fork point: main's work reaches a line only by cherry-pick.

**Outcome:** Has a fix prepared for a pull request of its own, which the maintainer merges because it changes the merge guide.

## S02-5: `docs/dev/agents/incidents.md`, line 13

**Kind:** false now · **Severity:** low

**The text said:** (twelve of nineteen total findings were suppressed)

**Evidence:** False when written. `gh api --paginate repos/ibanner56/CallersCompendium/pulls/842/reviews`: the eight Copilot rounds have Suppressed counts -,4,2,1,3,2,2,2 = 16, and inline counts 2,0,0,0,0,0,0,1 = 3; 16+3 = 19. The total and 'seven of eight' are right; the suppressed share is sixteen. First written in a05944966 (#854), after round 8.

**Checked again by:** pulls/842/reviews: suppressed 4,2,1,3,2,2,2 = 16; 3 inline; 19 total.

**Outcome:** Fixed in #3209.

## S02-6: `docs/dev/agents/incidents.md`, line 17

**Kind:** false now · **Severity:** low

**The text said:** The inline comment count held at 4 (2 findings + 2 author replies) through all eight rounds while nineteen findings accumulated

**Evidence:** pulls/842/comments: 2 Copilot comments at 07:18Z, 2 replies at 07:34Z, then a third Copilot inline comment at 17:41:20Z with round 8 ('generated 1 comment') and its reply at 17:44:31Z. So the count held at 4 through round 7 and round 8 made it 5. At the end of round 7, 16 findings had accumulated (2 inline, 14 suppressed).

**Checked again by:** pulls/842/comments timestamps: the third Copilot inline comment arrived with round 8; 16 findings by round 7.

**Outcome:** Fixed in #3209 (upheld, with the finding corrected). Shortened: the round-8 detail is not needed.

## S02-7: `docs/dev/agents/incidents.md`, line 172

**Kind:** false now · **Severity:** low

**The text said:** unnoticed for days until #745

**Evidence:** #697 merged 2026-07-31T18:48:43Z and #745 merged 2026-08-01T21:21:51Z: about 26.5 hours. The phrase was copied from issue #747's body.

**Checked again by:** #697 merged 2026-07-31T18:48Z, #745 merged 2026-08-01T21:21Z.

**Outcome:** Fixed in #3209.

## S02-8: `docs/dev/agents/session-cost.md`, line 40

**Kind:** false now · **Severity:** low

**The text said:** over thirteen commits, every one of them a net addition and every one individually justified

**Evidence:** git log --before=2026-08-15 -- AGENTS.md gives 13 commits, 1,181 to 25,589 bytes (both right), but dd8fba8d9 (2026-08-04) is +0/-32 lines, 13,472 to 11,718 bytes. Twelve of the thirteen were net additions.

**Checked again by:** Byte size of AGENTS.md at each of the 13 commits: only dd8fba8d9 shrank it (13472 to 11718).

**Outcome:** Fixed in #3209. Same claim in check_agent_context_budget.py docstring and agent-context.yml header (comments, not touched).

## S02-9: `docs/dev/agents/code-review.md`, line 357

**Kind:** false now · **Severity:** low

**The text said:** gh api repos/ibanner56/CallersCompendium/pulls/1738/reviews -q '[.[].user.login]|unique' # -> ["claude[bot]"]

**Evidence:** Both commands now print ["claude[bot]","ibanner56"] for /reviews and for /comments: the author replied to inline threads on #1738 (review entries at 2026-10-12T17:47:40Z), as code-review.md itself says replies do. The rule (the login is `claude[bot]` on both endpoints) still holds.

**Checked again by:** Ran both commands: each prints claude[bot] and ibanner56.

**Outcome:** Fixed in #3209.

## S02-10: `docs/dev/agents/code-review.md`, line 364

**Kind:** false now · **Severity:** low

**The text said:** without the suffix; the gate script reads only the REST endpoints.

**Evidence:** tools/ci/check_pr_review_gates.py: gate_threads runs THREADS_QUERY and gate_closes runs CLOSES_QUERY through GraphQL first, and use REST only when GraphQL is refused. Only the login-filtered gates (`findings`, `review`) are REST-only. merging.md 'When GraphQL is refused' describes this correctly.

**Checked again by:** check_pr_review_gates.py: gate_threads and gate_closes call fetcher.graphql; gate_findings and gate_review use REST.

**Outcome:** Fixed in #3209.

## S03-1: `docs/dev/releasing.md`, line 2143

**Kind:** false now · **Severity:** medium

**The text said:** The launcher declares no file types (`MimeType=`) and its `Exec=` takes no files: the running app has no way to receive a file from a second launch.

**Evidence:** packaging/linux/org.callerscompendium.compendiumApp.desktop has `Exec=compendium_app %f` and `MimeType=application/x-callerscompendium-share;`. packaging/linux/org.callerscompendium.compendiumApp.xml defines that type for *.ccshare. Added by f5a83f209 (#2060). tools/release/test_linux_desktop_integration.py's docstring ('The .ccshare file type (PLAT-3)') pins the opposite of the doc. Still true: the runner is G_APPLICATION_NON_UNIQUE (app/linux/runner/my_application.cc), so a double-click starts a new process with the path as an argument.

**Checked again by:** The .desktop file has MimeType and Exec=compendium_app %f; the .xml defines the type; my_application.cc is NON_UNIQUE and passes arguments to Dart.

**Outcome:** Fixed in #3209.

## S03-2: `docs/dev/releasing.md`, line 2123

**Kind:** false now · **Severity:** low

**The text said:** **Linux tar.gz** — `tar` over the release bundle, plus the launcher `org.callerscompendium.compendiumApp.desktop` and its icon (`compendium_app.png`) at the top of the extracted folder. The step fails if either, or the bundle's own `data/compendium_app.png`, is missing from the archive.

**Evidence:** release.yml, step 'Package Linux (tar.gz + AppImage)': also copies org.callerscompendium.compendiumApp.xml into the tar.gz, and the member check loop includes it. The same step installs it in the AppImage at usr/share/mime/packages/.

**Checked again by:** release.yml 'Package Linux' step copies the .xml into both downloads and checks it in the tar.gz.

**Outcome:** Fixed in #3209.

## S03-3: `docs/dev/releasing.md`, line 2028

**Kind:** false now · **Severity:** medium

**The text said:** No entitlements/capabilities are declared and none are needed.

**Evidence:** app/ios/Runner/Runner.entitlements and app/ios/ShareExtension/ShareExtension.entitlements both declare com.apple.security.application-groups = group.org.callerscompendium.compendiumApp, wired by CODE_SIGN_ENTITLEMENTS in app/ios/Runner.xcodeproj/project.pbxproj (lines 550, 619, 753, 776, 798, 821). release.yml's comment on the ShareExtension profile says the extension has 'an App Group entitlement'. A provisioning profile created without App Groups would not cover it.

**Checked again by:** Runner.entitlements and ShareExtension.entitlements both declare the App Group; project.pbxproj references both.

**Outcome:** Fixed in #3209.

## S03-4: `docs/dev/releasing.md`, line 1019

**Kind:** false now · **Severity:** medium

**The text said:** Builds before 0.6.0-beta request `https://ibanner56.github.io/CallersCompendium/…` instead

**Evidence:** `git show v0.6.0-beta:app/lib/src/update/update_config.dart` still has kUpdateManifestBaseUrl = 'https://ibanner56.github.io/CallersCompendium'; v0.7.0-beta is the first tag with https://callerscompendium.com. The change is 6ca71fe1a (#1721), 2026-10-07; v0.6.0-beta was tagged 2026-10-06. So 0.6.0-beta itself also depends on Pages 'Enforce HTTPS'.

**Checked again by:** git show v0.6.0-beta and v0.7.0-beta update_config.dart: github.io in the first, callerscompendium.com in the second.

**Outcome:** Fixed in #3209.

## S03-5: `docs/dev/releasing.md`, line 390

**Kind:** false now · **Severity:** low

**The text said:** > **`--version` takes the bare version; only `--tag` carries the `v`.** Both > tools resolve the CHANGELOG heading by splitting the version on `-`/`+` — > they do **not** strip a leading `v`. Passing `--version v0.1.0-beta` > therefore looks for a `## [v0.1.0]` section, which cannot exist, and the > error names a heading one character off from the real one.

**Evidence:** Ran `gen_release_notes.py --version v0.1.0-beta --tag v0.1.0-beta --channel beta`: '::error::release must be stable X.Y.Z/vX.Y.Z or bare beta X.Y.Z-beta/vX.Y.Z-beta with a valid no-leading-zero core'. Ran `check_changelog_promoted.py --version v0.1.0-beta`: '::error::version must be X.Y.Z or bare beta X.Y.Z-beta ...'. Both validate the grammar with a full-match regex (validate_release, _core_version) and never look for a heading. The first sentence (bare version) is still right.

**Checked again by:** Ran both tools with --version v0.1.0-beta: both reject the format.

**Outcome:** No change made here. Fixed by #3205, which was not part of this audit.

## S03-6: `docs/dev/releasing.md`, line 954

**Kind:** false now · **Severity:** low

**The text said:** `actions/attest-sbom` (keyless GitHub OIDC

**Evidence:** release.yml step 'Attest SBOM' uses `actions/attest@1e69f48a... # v4.2.2` with `sbom-path`. No workflow uses actions/attest-sbom (grep over the repository).

**Checked again by:** release.yml 'Attest SBOM' uses actions/attest v4.2.2; actions/attest-sbom is in no workflow.

**Outcome:** Fixed in #3209. gen_sbom.py docstring has the same error (code, not touched).

## S03-7: `docs/dev/releasing.md`, line 109

**Kind:** stale status · **Severity:** medium

**The text said:** The only remaining maintainer step is generating the upload keystore and adding the four CI secrets; until those exist the android leg is a clean no-op and produces no Android artifact.

**Evidence:** The step is done: every recent release carries an APK, including v1.0.0 (`gh api .../releases`: CallersCompendium-1.0.0-android-universal.apk, published 2026-12-22), and release.yml stages an APK only when the ANDROID_* secrets are configured.

**Checked again by:** v1.0.0 assets include the universal APK, which the leg stages only when the secrets are set.

**Outcome:** Fixed in #3209.

## S03-8: `docs/dev/releasing.md`, line 16

**Kind:** stale status · **Severity:** medium

**The text said:** **macOS is the > desktop exception:** the release pipeline **Developer ID-signs and notarizes** > the `.app`/`.dmg`/`.zip` (hardened runtime + `notarytool` + stapled ticket) > once the maintainer adds the Apple secrets

**Evidence:** v1.0.0's published notes end: 'Linux desktop builds are unsigned; Windows is signed via Azure Trusted Signing and macOS is Developer ID-signed & notarized' (gen_release_notes.py prints that only when both sets of credentials are configured). So macOS is no longer the exception, and the 'once ... adds' / 'Until those secrets exist' status is over. The box is also headed 'Scope of this wave'.

**Checked again by:** v1.0.0 release body: Windows signed via Azure Trusted Signing, macOS Developer ID-signed and notarized, Linux unsigned.

**Outcome:** Fixed in #3209. The 'last step to enable' headings are left: they are still the setup steps.

## S03-9: `docs/dev/releasing.md`, line 758

**Kind:** stale status · **Severity:** medium

**The text said:** - Cut `release/1.0` at `v1.0.0`, the first stable, which predates the lines, and cherry-pick the pipeline change that introduced them onto it

**Evidence:** Done on 2026-12-22: origin/release/1.0 exists, starts at v1.0.0 and carries 93c0ae537 ('... parallel release lines (#3189) (#3198)', with 'cherry picked from commit b2a9814cf'). The first bullet is done too: an active branch ruleset 'release lines' covers `release/[0-9]*`, created 2026-12-22T18:54Z. The Environments bullet could not be checked.

**Checked again by:** Ruleset 30249057 on refs/heads/release/[0-9]* read live; git log v1.0.0..release/1.0 shows #3198 with its cherry-pick line for #3189's commit.

**Outcome:** Fixed in #3209. The Environments item is unchanged: its state could not be read.

## S03-10: `docs/dev/releasing.md`, line 1701

**Kind:** false now · **Severity:** low

**The text said:** and are only available to the canonical repo's tag-triggered run — not to forks or PRs.

**Evidence:** release.yml's build job also runs on workflow_dispatch (dry run and recovery), and its signing gates do not check is_release or the event, so a dispatched run from the canonical repo gets the same secrets and signs. The same document says so at 1503-1507 and 2049 ('built + signed on both a tag push and an ordinary, input-free workflow_dispatch'). 'Not to forks or PRs' is right.

**Checked again by:** release.yml triggers on v* tags and workflow_dispatch; the signing gates do not test the event. Three copies fixed.

**Outcome:** Fixed in #3209.

## S03-11: `docs/dev/releasing.md`, line 1025

**Kind:** false now · **Severity:** low

**The text said:** (it is not ordered against the mobile store uploads (TestFlight / Google Play), which run independently after `verify`): the job needs `verify`,

**Evidence:** release.yml: publish_mobile `needs: [meta, verify, deploy_server]`, pages `needs: [meta, publish_draft, verify, deploy_server]`. Both wait on the approval-gated server deploy, as line 801-803 of this document says.

**Checked again by:** release.yml: publish_mobile and pages both list deploy_server in needs.

**Outcome:** Fixed in #3209.

## S03-12: `docs/dev/releasing.md`, line 845

**Kind:** contradicts another document · **Severity:** low

**The text said:** so without them the recovery's deploy, mobile and manifest jobs are refused.

**Evidence:** publish_mobile's `if:` requires recovery != 'true', so a recovery never runs a mobile job; lines 1879-1880 of this document say 'an existing-tag recovery skips `publish_mobile` entirely'. The code agrees with 1879.

**Checked again by:** publish_mobile's if requires recovery != 'true'; pages needs deploy_server.

**Outcome:** Fixed in #3209.

## S03-13: `docs/dev/releasing.md`, line 1440

**Kind:** false now · **Severity:** low

**The text said:** the Pages job has no `pip install` step

**Evidence:** .github/workflows/pages-site.yml step 'Install Ed25519 verification dependency' runs `python3 -m pip install --quiet cryptography==50.0.0` for the signature invariant. The renderer itself is stdlib-only.

**Checked again by:** pages-site.yml pip-installs cryptography. Dropped the detail rather than restate it.

**Outcome:** Fixed in #3209. `site/README.md` and two docstrings in `tools/site/` were fixed there too.

## S03-14: `docs/dev/releasing.md`, line 1173

**Kind:** false now · **Severity:** low

**The text said:** `publish_pages_site.sh` preserves only `.git`, `.nojekyll`, `*.json`, and `*.json.sig`

**Evidence:** tools/release/publish_pages_site.sh:84: preserve=(".git" ".nojekyll" "CNAME" "*.json" "*.json.sig"). The conclusion (.github/ is absent, so a push trigger never fires) is unaffected.

**Checked again by:** publish_pages_site.sh preserve list includes CNAME.

**Outcome:** Fixed in #3209.

## S03-15: `docs/dev/releasing.md`, line 1386

**Kind:** false now · **Severity:** low

**The text said:** They see "Published collections could not be verified… update the app" on the **Published collections** screen

**Evidence:** app/lib/l10n/app_en.arb publishedCollectionsUnverified: "Couldn't verify the published collections, so nothing was loaded. If this keeps happening, update the app."

**Checked again by:** app_en.arb publishedCollectionsUnverified.

**Outcome:** Fixed in #3209.

## S03-16: `docs/dev/releasing.md`, line 1773

**Kind:** stale status · **Severity:** low

**The text said:** AGP 9.3.x's bundled Android Lint (IntelliJ `intellij-core` 32.3.x) ships a `JavaDocParser`

**Evidence:** app/android/settings.gradle.kts:22 pins com.android.application 9.5.3. The explanation is written for a version no longer used. Whether 9.5.x's lint still needs JDK 21 was not checked; release.yml still pins JDK 21, so the instruction holds.

**Checked again by:** settings.gradle.kts pins AGP 9.5.3. Whether 9.5 still crashes on JDK 17 not tested.

**Outcome:** Fixed in #3209.

## S03-17: `docs/dev/releasing.md`, line 345

**Kind:** stale status · **Severity:** low

**The text said:** Several taxonomy changes rewrote stored figures on first launch (v26, v28, v33, v34, v35) and others only rebuilt the search index (v27, v30, v32, v37, v38)

**Evidence:** contraTaxonomyVersion is 41. packages/compendium_core/lib/src/storage/database.dart: taxonomyV39CanonicalRebuildDoneKey (v39, index rebuild only) and three v41 passes that rewrite stored figures (starPromenadeCenterNoteMigrationDoneKey, rollAwayPreV41HalfSashayRepairDoneKey, callersBoxRollAwayStayPutRepairDoneKey) are missing from the lists.

**Checked again by:** contraTaxonomyVersion is 41; database.dart has v39 and v41 markers missing from the lists. Dropped the lists; the section already points to oneTimeRepairMarkers.

**Outcome:** Fixed in #3209.

## S03-18: `docs/dev/releasing.md`, line 2067

**Kind:** false now · **Severity:** low

**The text said:** uses only standard/exempt cryptography (HTTPS for the update check, Ed25519 update-manifest signatures, and a SHA-256 integrity checksum on exported backups

**Evidence:** The list is no longer complete: PBKDF2 derives Device Sync identity verifiers (packages/compendium_core/lib/src/sync/sync_storage.dart, syncIdentityKdfIterations), the published-collection catalog has its own Ed25519 signature (kPublishedCollectionPublicKeys), and HTTPS carries Device Sync, imports and collections as well as the update check. No confidentiality cipher was found in app/lib or packages/*/lib, so the conclusion looks unchanged; the wording is an export-compliance rationale.

**Checked again by:** PBKDF2 loop (Hmac-SHA256, 600000) in sync_storage.dart; Hmac in calendar_import.dart. No confidentiality cipher found by a keyword grep.

**Outcome:** Put to the maintainer: whether the notes behind the App Store encryption answer should list every use of cryptography. Answered on 22 and 23 December 2026: question 3 in [maintainer-decisions.md](maintainer-decisions.md). The list is now complete, in `docs/dev/store-submission/README.md`.

## S03-19: `docs/dev/release-checklist.md`, line 130

**Kind:** false now · **Severity:** medium

**The text said:** a `.ccshare`/`.json` file or dance code, Caller's Box, ContraDB, a title list, a published collection, a spreadsheet (CSV), a typed-up text or Markdown file, CC .USR; the list is the user guide's `imports.md`, "Choose your import"

**Evidence:** docs/user/imports.md 'Choose your import' also lists 'A Dance Organiser database (`DanceOrg.mdb`)' (line 32), implemented in app/lib/src/data/dance_organiser_mdb_reader.dart and packages/compendium_core/lib/src/imports/dance_organiser_adapter.dart. A release gated on this list never checks undo for that importer.

**Checked again by:** docs/user/imports.md 'Choose your import' lists Dance Organiser; dance_organiser_mdb_reader.dart and dance_organiser_adapter.dart exist.

**Outcome:** Fixed in #3209.

## S03-20: `docs/dev/release-checklist.md`, line 252

**Kind:** stale status · **Severity:** low

**The text said:** > **Prospective gate.** This section is first enforced for the release tagged > **after** it merges to `main`; it does not retroactively block whatever > build is already in progress when it lands.

**Evidence:** The section merged in 8313915ea (#660) on 2026-07-30; `git tag --contains 8313915ea` lists v0.1.0-beta.6 and later tags through v1.0.0, so the gate has long been in force. The heading still reads '(Gate — prospective, see note)'.

**Checked again by:** git tag --contains 8313915ea starts at v0.1.0-beta.6.

**Outcome:** Fixed in #3209. `docs/research/accessibility-baseline.md` was fixed in #3207.

## S03-21: `docs/dev/release-checklist.md`, line 3

**Kind:** contradicts another document · **Severity:** low

**The text said:** Use one copy of this per beta tag (e.g. v0.1.0-beta).

**Evidence:** releasing.md:140 requires the checklist for every tag, and this checklist's own items cover a stable, a re-soak and a patch (§0, §1, §3, §10). The title also says 'Beta Release Checklist'. Someone cutting v1.0.1 could take it as not applying.

**Checked again by:** releasing.md requires the checklist before every tag; the checklist's own items cover stables and patches.

**Outcome:** Fixed in #3209.

## S04-1: `docs/dev/localization.md`, line 406

**Kind:** false now · **Severity:** medium

**The text said:** everywhere else (the `@@locale` value, platform metadata, the in-app selector)

**Evidence:** tools/ci/arb_translate.py: validate_locale fails when @@locale differs from the filename locale, _LOCALE_RE accepts only underscores, and apply writes the underscore form. A contributor who sets "pt-BR" fails the validator. It also contradicts the next step of the same list, which says to set @@locale to "pt_BR" or "zh_Hant".

**Checked again by:** arb_translate.py _LOCALE_RE accepts underscores only and validate compares @@locale with the filename locale.

**Outcome:** Fixed in #3209.

## S04-2: `docs/dev/localization.md`, line 586

**Kind:** false now · **Severity:** low

**The text said:** cannot be caught mechanically: 415 values in the current corpus

**Evidence:** Counted over app/lib/l10n/app_{da,de,fr,ja,nl}.arb against app_en.arb: 838 identical values (da 211, de 200, fr 186, ja 36, nl 205; 4017 keys each). `Formation` is identical in French too, not only Danish and German (e.g. app_fr.arb:5055). The figure dates from #855.

**Checked again by:** Counted: 838 identical values over five locales; Formation identical in da, de and fr.

**Outcome:** Fixed in #3209. Tool docstrings repeat 415 (code, not touched).

## S04-3: `docs/dev/localization.md`, line 74

**Kind:** false now · **Severity:** low

**The text said:** The six `backup_document.dart` `ArchiveError(message:)` literals

**Evidence:** app/lib/src/data/backup_document.dart has 10 i18n-ignore'd message string literals (lines 656, 671, 724, 739, 841, 851, 892, 910, 941, 1061) plus 4 marked pass-throughs of a `message` parameter (621, 767, 971, 1037).

**Checked again by:** backup_document.dart has ten marked literals and four marked pass-throughs.

**Outcome:** Fixed in #3209.

## S04-4: `docs/dev/localization.md`, line 95

**Kind:** false now · **Severity:** low

**The text said:** `crashLogTypeGroup`, `macosUpdateTypeGroup`, `recognitionImageTypeGroup`)

**Evidence:** The list omits importDanceOrganiserTypeGroup, which also takes its label from FileDialogLabels (app/lib/src/data/import_io.dart:529). The paragraph's closing sentence names only `JSON` and the upper-cased extension as literals, but `CSV` (import_io.dart:556, export/share_file.dart:77), `TXT, MD` (import_io.dart:579) and `iCalendar` (export/program_calendar_export.dart:31) are literals too.

**Checked again by:** grep XTypeGroup( over app/lib.

**Outcome:** Fixed in #3209 (upheld, with the finding corrected). Replaced the list with two examples instead of extending it.

## S04-5: `docs/dev/localization.md`, line 600

**Kind:** false now · **Severity:** low

**The text said:** Both limitations are asserted as tests in

**Evidence:** tools/ci/test_check_arb_translation_coverage.py has test_translation_identical_to_english_passes for limitation 1 (one pasted key). None of its test_* functions passes a locale that is a copy of the template, and no text in it mentions the copied-template case, so limitation 2 has no test of its own.

**Checked again by:** No test in test_check_arb_translation_coverage.py passes a verbatim template copy.

**Outcome:** Fixed in #3209.

## S04-6: `docs/dev/athenaeum-operations.md`, line 128

**Kind:** contradicts another document · **Severity:** medium

**The text said:** Use a Docker/host secret manager instead of the env file in production

**Evidence:** The same document's limits section says to set variables in `/root/athenaeum.env` beside the pepper and that the release deploy recreates the container with that env file. tools/release/deploy_athenaeum.sh:137 hard-codes `--env-file /root/athenaeum.env` (pinned by tools/release/test_deploy_athenaeum.py:159). An operator who follows this line loses the pepper at the next release deploy. The code agrees with the limits section.

**Checked again by:** deploy_athenaeum.sh hard-codes --env-file /root/athenaeum.env; the runbook's limits section says to use that file.

**Outcome:** Put to the maintainer: whether the server's secret key stays in an environment file, as the deploy requires, or moves to a secret manager, as the guide says. The text is unchanged. Answered on 22 December 2026: question 4 in [maintainer-decisions.md](maintainer-decisions.md).

## S04-7: `docs/dev/store-submission/README.md`, line 145

**Kind:** false now · **Severity:** medium

**The text said:** The only cryptographic code in the binary is update-signature verification

**Evidence:** The app also has: PBKDF2-SHA256 with 600,000 iterations verifying past sync identities (packages/compendium_core/lib/src/sync/sync_storage.dart:7308-7309), HMAC-SHA256 for the calendar feed digest (app/lib/src/data/calendar_import.dart _mac), signature and SHA-256 checks on published collections and update downloads (published_collection_service.dart:119, artifact_verifier.dart), and SHA-256 content hashes for sync (canonical_json.dart). All are hashing or authentication, none is confidentiality, so the exempt conclusion still seems to hold; the enumeration it rests on does not.

**Checked again by:** Same check as S03-18, plus Ed25519 verification of published collections.

**Outcome:** Put to the maintainer: whether the notes behind the App Store encryption answer should list every use of cryptography. Answered on 22 and 23 December 2026: question 3 in [maintainer-decisions.md](maintainer-decisions.md). The list is now complete, in `docs/dev/store-submission/README.md`.

## S04-8: `docs/dev/store-submission/README.md`, line 154

**Kind:** dead reference · **Severity:** low

**The text said:** `[0.1.0]` CHANGELOG entry and issue #536

**Evidence:** app/CHANGELOG.md's [0.1.0] section (from line 2163) mentions no encrypted backup, passphrase or removal, and "536" does not occur in the file as an issue reference. Issue #536 exists (closed) and is the record.

**Checked again by:** grep encrypt, passphrase and 536 in app/CHANGELOG.md: no such entry. Issue #536 records the removal.

**Outcome:** Fixed in #3209.

## S04-9: `docs/dev/data-classification.md`, line 185

**Kind:** stale status · **Severity:** medium

**The text said:** Nothing leaves the device today,

**Evidence:** Device Sync has shipped (Settings > Device Sync, opt-in; server/ and tools/release/deploy_athenaeum.sh deploy it), and the store answers declare collected Other User Content (docs/dev/store-submission/app-store.md:93-98, README.md data-collection row). The sentence dates from #779 (2 August 2026). It also contradicts this document's own egress table, which has a `protocolIdentifier` class for values sent to the sync store.

**Checked again by:** git log -S dates the sentence to #779 (2026-08-02); Device Sync has shipped and listing-copy.md declares what it sends.

**Outcome:** Put to the maintainer: whether the privacy registry should gain a column for app-store privacy answers. Fixed only the factual part (nothing leaves the device today; if sync ships). Adding a store column is the question. Answered on 22 December 2026: question 17 in [maintainer-decisions.md](maintainer-decisions.md).

## S04-10: `packages/compendium_core/lib/src/privacy/field_registry.dart`, line 361

**Kind:** dead reference · **Severity:** medium

**The text said:** 'Performer credit for a public event. CONTESTED — see the '

**Evidence:** docs/dev/data-classification.md has no performer-names section. The subject is a row of its "Decisions on record" table, which says the maintainer ruled performer names shareable, so "CONTESTED" reads as open when it is decided.

**Checked again by:** field_registry.dart _performerCredit says CONTESTED and cites a performer-names section; the doc has only a Decisions on record row that names the maintainer.

**Outcome:** Put to the maintainer: whether three explanatory notes in the privacy registry may be corrected; no classification would change. The text is unchanged. Answered on 22 December 2026: question 16 in [maintainer-decisions.md](maintainer-decisions.md).

## S04-11: `packages/compendium_core/lib/src/privacy/field_registry.dart`, line 1090

**Kind:** false now · **Severity:** low

**The text said:** 'says nothing about an individual preference. Per-key classification ' 'lives in the app package.',

**Evidence:** Per-key classification is packages/compendium_core/lib/src/privacy/settings_registry.dart (settingsClassifications); its file comment says it "Lives here rather than in the app package". docs/dev/data-classification.md "Known limitations" also places it in compendium_core.

**Checked again by:** settings_registry.dart states it lives in core rather than the app package.

**Outcome:** Put to the maintainer: whether three explanatory notes in the privacy registry may be corrected; no classification would change. The text is unchanged. Answered on 22 December 2026: question 16 in [maintainer-decisions.md](maintainer-decisions.md).

## S04-12: `packages/compendium_core/lib/src/privacy/field_registry.dart`, line 410

**Kind:** contradicts another document · **Severity:** low

**The text said:** 'Kept shareable rather than deviceLocal because deviceLocal means ' 'never serialised and would stop sync

**Evidence:** EgressClass.deviceLocal (data_classification.dart) says such data may leave "in a local backup file they control", and the app's backup serialises the venue address, venue contact and choreographer email columns, all deviceLocal. So deviceLocal does not mean never serialised; it means never synced and not in a share. The conclusion (it would stop sync) is right.

**Checked again by:** data_classification.dart: deviceLocal data may move in the user's own backup, so 'never serialised' is wrong; both notes read.

**Outcome:** Put to the maintainer: whether three explanatory notes in the privacy registry may be corrected; no classification would change. The text is unchanged. Answered on 22 December 2026: question 16 in [maintainer-decisions.md](maintainer-decisions.md).

## S05-1: `docs/adr/008-rubric-choreography-assistance.md`, line 451

**Kind:** false now · **Severity:** high

**The text said:** Core's taxonomy has three structural containers, and Rubric reads none of

**Evidence:** packages/compendium_rubric/lib/src/ops/figures/containers.dart: `FiguresInOrder` (line 93; modifier, and a sequence nested in a container) and `Meanwhile` (line 191); packages/compendium_rubric/lib/src/io/dance_json.dart 734-737 constructs them; a top-level sequence is spliced by `dancedFigures`. All three containers are read today.

**Checked again by:** containers.dart (FiguresInOrder, Meanwhile) and the _build* functions in dance_json.dart.

**Outcome:** Fixed in #3207.

## S05-2: `docs/adr/008-rubric-choreography-assistance.md`, line 496

**Kind:** false now · **Severity:** high

**The text said:** call*: each pairing is a figure of its own, defined by a maintainer ruling

**Evidence:** packages/compendium_rubric/lib/src/ops/figures/containers.dart `FiguresInOrder` doc and class (lines 60-95): a modifier ends 'exactly as if the main figure were danced and then each modifier after it *(user-ruled 2026-11-23)*'. The rule is general, with no per-pairing table, so 'Pairings without a ruling are deferred' (line 498) is also false. A flagged modifier is its own progression exactly when its main figure is (same ruling date). Also, line 494-495 says core builds two cores; packages/compendium_core/lib/src/imports/while_container.dart `_whileCoreMoves` has three (`long_lines`, `forward_and_back`, `slice`).

**Checked again by:** FiguresInOrder doc and progression getters in containers.dart; _whileCoreMoves in while_container.dart has three cores.

**Outcome:** Fixed in #3207.

## S05-3: `docs/adr/008-rubric-choreography-assistance.md`, line 487

**Kind:** false now · **Severity:** medium

**The text said:** What the model cannot express is one side **depending on where the other

**Evidence:** packages/compendium_rubric/lib/src/ops/figures/containers.dart `Meanwhile` doc lines 183-190 and code at 329-336: every `Shift` part is danced after the other parts are merged, 'from where they leave the set *(user-ruled 2026-12-01)*', via `Shift.danceTogether`. So the refusal in line 488 and 'Every side reads the same starting formation' (line 464) have an exception. Step 4 (line 471) also differs: the code refuses two parts that MOVE the same dancer to another cell, and its 'Known limit' says a dancer who ends in the starting cell and is named in two parts is not caught (agent's call).

**Checked again by:** Meanwhile doc and apply() in containers.dart.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Also added: some fixed pairings (allemande 3/4 with orbit 1/4, wave-line trade, Celtic knot) are danced as one turn of the hands four.

## S05-4: `docs/adr/008-rubric-choreography-assistance.md`, line 420

**Kind:** false now · **Severity:** high

**The text said:** dance and stronger at checking one: a dance either reaches the reference

**Evidence:** packages/compendium_rubric/lib/src/engine/compiler.dart `judgeEnd` (1117-1168) returns Compiled for three inexact ends: every dancer in the right row but up to one column off (`endsWithinOneColumn`, user-ruled 2026-11-24, warning endedColumnOffset); a couple waiting out alone at an end changed over (2026-12-08, warning endCoupleChangedOver); only 1/2 numbers different (`onlyNumbersDiffer`, user-ruled 2026-12-22, no warning). io/verification.dart line 233 maps every compiled outcome to `Works` (shown as Verified), without the warnings. Probe run: flipping one dancer's number in a duple-improper start gives an unequal formation and judgeEnd returns Compiled with no warnings; swapping two dancers' rows gives Mismatch. The one-column case is pinned by packages/compendium_rubric/test/engine/end_tolerance_test.dart (read, not run).

**Checked again by:** judgeEnd in compiler.dart (all three branches and its doc); verification.dart maps compiled to Works() with no warnings.

**Outcome:** Fixed in #3207.

## S05-5: `docs/adr/008-rubric-choreography-assistance.md`, line 326

**Kind:** false now · **Severity:** medium

**The text said:** means.** The importer's progression rule tries two placements and no more,

**Evidence:** packages/compendium_rubric/lib/src/io/callersbox_source.dart, comment in the run ladder (lines 673-691): 'each reading is tried once, seven placements in all', plus separate Swingline Stapler, numbers-only and opening-progression runs. It is still 'deliberately not a search', so the argument stands; the count does not.

**Checked again by:** The readings() ladder and its comment in callersbox_source.dart.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). No count stated, as it would drift.

## S05-6: `docs/adr/008-rubric-choreography-assistance.md`, line 380

**Kind:** false now · **Severity:** low

**The text said:** record. Rubric models duple improper and Becket contra today, and each new

**Evidence:** packages/compendium_rubric/lib/src/domain/formation_type.dart lines 13-30: nine types: dupleImproper, progressedImproper, reverseProgressionImproper, dupleProper, dupleIndecent, becketCw, becketCcw, indecentBecketCw, indecentBecketCcw. The three forms the sentence lists as missing are still missing.

**Checked again by:** FormationType enum, nine values.

**Outcome:** Fixed in #3207.

## S05-7: `docs/adr/008-rubric-choreography-assistance.md`, line 445

**Kind:** false now · **Severity:** medium

**The text said:** projection onto Rubric's grid. Quarter turns across the set are still

**Evidence:** packages/compendium_rubric/lib/src/ops/transforms.dart `quarterTurnAcrossToCorners` (1009) and `quarterTurnAcrossIntoCentre` (1103), used by ops/figures/turns.dart for an `allemande` across the set (user-ruled 2026-12-01); `quarterTurnAcrossOntoSide` (936) covers one `shoulder_round` case (agent's call, 2026-12-08). Every across-the-set quarter of `do_si_do` still refuses.

**Checked again by:** quarterTurnAcross* in transforms.dart; _requireAlongTheSet and _acrossLandings in turns.dart.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Added the diagonal landing beside the next corners; said "a few" shoulder_round cases, not two.

## S05-8: `docs/adr/008-rubric-choreography-assistance.md`, line 377

**Kind:** stale status · **Severity:** low

**The text said:** even if the app gains square dance records, as the square dance grammar

**Evidence:** `gh api repos/ibanner56/CallersCompendium/pulls/2204`: merged 2026-11-23. The app has square dances: packages/compendium_core/lib/src/model/formation.dart `squareFormationShapes`, and `SquareKind` in app/lib/src/screens/dance_editor/dance_editor_controller.dart.

**Checked again by:** gh api: PR 2204 merged 2026-11-23; squareTaxonomy is registered.

**Outcome:** Fixed in #3207.

## S06-1: `docs/adr/004-device-sync-and-athenaeum.md`, line 1698

**Kind:** false now · **Severity:** medium

**The text said:** - **A deletion can still resurrect across a long absence.** Tombstone retention

**Evidence:** The paragraph (1698-1703) says retention is 'floored at the sync window', that after a longer absence 'no tombstone survives anywhere', and that the only fix is unbounded tombstone retention. The design now HAS unbounded retention for published records. DanceRepository.purgeDeleted (packages/compendium_core/lib/src/storage/repositories/dance_repository.dart, doc comment and body) erases only unpublished rows; an expired published one goes to _markExpiredPublished: 'its deletion record stays so peers still learn of the deletion'. ProgramRepository.purgeDeleted likewise; the startup sweep (app/lib/main.dart ~2140-2190) calls only those two, so no other kind is purged. sync-spec 3.2 'A permanently deleted record stays published', amended 2026-10-30 by the maintainer (LIFE-2; docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-30.md 'R2-life2-retire' and 'B7 / LIFE-2: retention auto-purge'). A returning device's fresh attach therefore meets the tombstone and applies it (sync-spec 6.2 step 5, 6.4). No code implements a 'floor at the sync window' either: soft_delete_retention.dart offers 30, 90 or never, with no reference to whether sync is on. Resurrection remains possible only where no attached device still holds the tombstone (e.g. the deleting device has gone). I read this in code and spec; I did not run a multi-device probe.

**Checked again by:** Read DanceRepository/ProgramRepository.purgeDeleted (_markExpiredPublished) and the 2026-10-30 maintainer decision; PRs #2053, #2061.

**Outcome:** Fixed in #3208. Only dances and programs are blanked; dates 2026-10-29 and 2026-10-30.

## S06-2: `docs/adr/004-device-sync-and-athenaeum.md`, line 105

**Kind:** stale status · **Severity:** medium

**The text said:** What is **not** done is the acceptance side: **C6** (beta) and **C7** (the ship

**Evidence:** Device Sync first shipped in v0.5.0-beta (first tag containing #1328's merge 8e7cc8893, published 2026-09-25) and ran through every beta to v1.0.0, a non-prerelease release published 2026-12-22T04:07Z (21 Dec local). The beta is over (docs/ROADMAP.md 7.3 checked by #3203) and the client release C7 gates has happened. The server-first condition is now automated: release.yml's deploy_server job swaps the container before the mobile uploads and update manifest (docs/dev/athenaeum-operations.md). But C6's exit is 'an explicit qualitative maintainer judgment' (sync-implementation.md section 7; .github/tracking/adr-004/project.json C6), and I found no record of it in docs/, .github/tracking/, the maintainer-decisions files or git log. The app still labels the feature experimental (app_en.arb settingsSyncExperimentalNote), so 'passed' cannot be inferred.

**Checked again by:** gh: v1.0.0 published 2026-12-22T04:07Z, not a prerelease; git tag --contains 8e7cc8893 gives v0.5.0-beta first. No record of a C6 judgment found in docs or .github/tracking.

**Outcome:** Put to the maintainer: whether Device Sync's beta and ship-gate checkpoints count as passed, now that it has shipped as experimental in 1.0.0. The text is unchanged. Answered on 22 December 2026: question 5 in [maintainer-decisions.md](maintainer-decisions.md).

## S06-3: `docs/adr/004-device-sync-and-athenaeum.md`, line 453

**Kind:** false now · **Severity:** medium

**The text said:** > **Amended 2026-10-15 (#709).** Two kinds join them, making eleven:

**Evidence:** There are twelve. packages/compendium_core/lib/src/sync/sync_record_kind.dart: enum SyncRecordKind ends in eventRule ('The caller's event rules (#2340), gated on eventRules.v1'); storage/tables.dart class EventRules; sync-spec 4.3 'Twelve kinds produce blobs'. The ADR lists the kinds as its record model and has kept the count current by amendment, but never mentions event rules (grep -i 'event rule' on the file: no hit).

**Checked again by:** SyncRecordKind has twelve values; eventRule from #2340, merged 2026-11-24.

**Outcome:** Fixed in #3208.

## S06-4: `docs/adr/004-device-sync-and-athenaeum.md`, line 1596

**Kind:** false now · **Severity:** low

**The text said:** > **Amended 2026-10-16.** A sixth joins them: `user_figure_shorthands`, the

**Evidence:** Eight keys, not six. syncWholeCollectionSettingKeys (packages/compendium_core/lib/src/sync/sync_merge.dart) also holds custom_dialects_ecd and custom_dialects_square, added by d374af429 (#2248). sync-spec 6.3 says 'Eight settings keys' and lists them.

**Checked again by:** syncWholeCollectionSettingKeys has eight keys; #2248 added the ECD and square dialects.

**Outcome:** Fixed in #3208.

## S06-5: `docs/adr/004-device-sync-and-athenaeum.md`, line 1489

**Kind:** false now · **Severity:** low

**The text said:** made its blobs refused everywhere while the device itself was told nothing. A

**Evidence:** The sentence starting here ('A device therefore also reports when its own values sit far above every peer's') describes a check that does not exist. SyncCoordinator._recordUnreflectedPublications (app/lib/src/sync/sync_coordinator.dart) instead reports SyncReportCode.unreflectedPublication per peer, when a peer has published at least twice since this device published a record and still does not carry its hash; its doc comment says it deliberately never compares clocks. No code compares own values with peers' magnitudes: _recordClockSuspect looks only at peer values. sync-spec 6.9 was amended to the per-peer rule on 2026-10-02 (@ibanner56's ruling); the ADR was not.

**Checked again by:** unreflectedPublication is judged per peer in sync_coordinator.dart; spec 6.9 amended 2026-10-02.

**Outcome:** Fixed in #3208.

## S06-6: `docs/adr/004-device-sync-and-athenaeum.md`, line 1527

**Kind:** contradicts another document · **Severity:** low

**The text said:** **not** scoped to the store and is never cleared: it records that bytes left

**Evidence:** sync-spec 3.2 on published_records: 'It does not prove that the bytes left this device or that a peer fetched them; a failed negotiation, upload, or manifest PUT can leave an intentional over-mark.' The code agrees with the spec: the marker is written from the final manifest snapshot before blob negotiation (spec 6.3 step 7; markPublishedAll in packages/compendium_core/lib/src/storage/repositories/sync_local_repository.dart). The ADR also says every such record 'stays downloadable by every peer', which an over-marked record is not.

**Checked again by:** Spec 3.2 and the marker written from the final snapshot before negotiation.

**Outcome:** Fixed in #3208.

## S06-7: `docs/adr/004-device-sync-and-athenaeum.md`, line 433

**Kind:** contradicts another document · **Severity:** low

**The text said:** `Dances` and `Programs` carry `deletedAt` today; the sync migration adds it to the other

**Evidence:** Nine kinds minus two gives 'the other seven kinds', but the sync migration (v25) added deleted_at to six tables: settings, choreographers, tags, published_sources, custom_field_defs, venues (sync-spec 3.1; this ADR's own line 78 'eight tables' and 'six entity-level hard deletes', and line 1240). The seventh, difficulty_levels, was created later, in v34, with the columns already present (sync-spec 3.1), so nothing was converted.

**Checked again by:** Spec 3.1 tables; difficulty_levels arrived in v34 (#1221).

**Outcome:** Fixed in #3208 (upheld, with the finding corrected). Dated amendment rather than editing accepted text.

## S07-1: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 477

**Kind:** stale status · **Severity:** medium

**The text said:** Whether a beats per bar the source states, such as 4/4 counted in 2, should outrank the meter is open in

**Evidence:** Issue #2970 is closed (completed 2026-12-13, PR #2980). danceBeatsPerBar (packages/compendium_core/lib/src/model/bar_count.dart:25-37) returns the stated Dance.beatsPerBar ahead of the meter. The same bullet already says so a few lines earlier, so it contradicts itself, and §9.2 point 11 and Appendix C record it as done.

**Checked again by:** danceBeatsPerBar in bar_count.dart; issue 2970 closed 2026-12-13.

**Outcome:** Fixed in #3207.

## S07-2: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 1918

**Kind:** stale status · **Severity:** medium

**The text said:** A beats per bar that the source states may come to outrank the meter

**Evidence:** #2970 closed 2026-12-13 and #2969 closed 2026-12-13, both completed. Dance.beatsPerBar outranks the meter (bar_count.dart danceBeatsPerBar) and Dance.tempo exists (dance.dart kMinDanceTempo/kMaxDanceTempo), both in schema 43, shipped in v1.0.0. F3 calls #2970 'open' and the tempo field 'tracked'. The preceding sentence 'a meter that states one decides a bar's length' is also false when a count is stated.

**Checked again by:** bar_count.dart; issues 2969 and 2970 closed; §9.2 points 10 and 11 of the record.

**Outcome:** Fixed in #3207. Added as a dated note.

## S07-3: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 464

**Kind:** dead reference · **Severity:** low

**The text said:** changed when a stated beats per bar was added" above)

**Evidence:** PR #3057 (61d2a08c8) moved every 'What changed ...' entry from the front of the record to Appendix C, after §12. The entry is now some 1,600 lines below this pointer.

**Checked again by:** Heading list: the entries are in Appendix C. Three pointers changed.

**Outcome:** Fixed in #3207.

## S07-4: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 489

**Kind:** false now · **Severity:** low

**The text said:** Two parts of the app read each step's own timing today and would have to allow for untimed steps

**Evidence:** Both already allow for them. sequenceSpanIssue / formHasSequenceSpan (packages/compendium_core/lib/src/taxonomy/sequence_span.dart) let an ECD sequence hold a span with untimed steps, called from dance_editor_controller.dart:1425; search shares the span between untimed steps (DanceRepository._sequenceStepBeats, described in docs/design/search.md, 'those steps share what the timed ones leave of the span').

**Checked again by:** sequence_span.dart, its call in dance_editor_controller.dart, _sequenceStepBeats in dance_repository.dart, search.md.

**Outcome:** Fixed in #3207.

## S07-5: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 741

**Kind:** false now · **Severity:** medium

**The text said:** The editor offers only the places a formation has

**Evidence:** No such filter exists. FigureParamEditor.build sends ParamKind.choice straight to _dropdown(context, spec.choices) (app/lib/src/widgets/figure_param_editors.dart:167-168), so every ecdDestinations value, first to sixth place, is offered in every formation, circle and square included. formationShape reaches only offerableDancerSets (four-face-four relationships) and free-text ring size. `git log -S sixthPlace -- app/lib` finds only the dance-link dictionary, so it was never built.

**Checked again by:** ParamKind.choice in figure_param_editors.dart goes straight to _dropdown(spec.choices); ecdDestinations is one list; no ruling in docs/dev/audits or the issues.

**Outcome:** Put to the maintainer: whether the English editor should offer only the numbered places a formation has. ADR-009 also expects numbered places to come from the set size and minor set. Answered on 22 December 2026: question 21 in [maintainer-decisions.md](maintainer-decisions.md).

## S07-6: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 830

**Kind:** false now · **Severity:** low

**The text said:** `who` is offered only outside duple minor

**Evidence:** The figure editor shows `who` on ecd_circle in every formation. _buildParams / _buildSideParams in app/lib/src/widgets/figure_list_editor.dart (4136 on, 5056 on) filter only by hidesDependentParam, hidesMirrorCenter, hidesFigureEightStart, hidesBalanceField, plus contra's hey and promenade; none reads the formation, and 'dupleMinor' does not occur in app/lib/src/widgets.

**Checked again by:** figure_list_editor.dart reads the formation shape for dancer sets only; dupleMinor does not occur in app/lib/src/widgets; no ruling found.

**Outcome:** Put to the maintainer: whether an English circle should ask who is circling in a duple minor. The text is unchanged. Answered on 22 December 2026: question 22 in [maintainer-decisions.md](maintainer-decisions.md).

## S07-7: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 785

**Kind:** false now · **Severity:** medium

**The text said:** Movements in which dancers travel also accept `destination` (§6.4), and since ECD taxonomy v2 `endFacing`

**Evidence:** Probe over ecdTaxonomy.moves (57): the moves with no destination are set, honor, clap, set_and_link, balance, arch, form_short_wave, form_long_wave, forward_and_back, face, bend_line. forward_and_back travels and has neither destination nor endFacing (ecd_taxonomy.dart, its params end at goBack, beats). So 'up a double, to second place' or 'forward a double and face down' has no structured slot.

**Checked again by:** Own probe on 3ad8968f8: 11 ECD moves have no destination, the four named among them.

**Outcome:** Fixed in #3207.

## S07-8: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 859

**Kind:** false now · **Severity:** low

**The text said:** so "Lines of three forward and back" reads "Lines of three forward a double and back"

**Evidence:** Probe: parseEcdFigureLine('Lines of three forward and back') stores {formation: linesOfThree, distance: double, goBack: true} with no `where`, and FigureRenderer shows 'lines of three forward and back, a double'. 'lines of three forward a double and back' appears only when where = forward is stored.

**Checked again by:** Own probe on 3ad8968f8: the line renders "lines of three forward and back, a double".

**Outcome:** Fixed in #3207.

## S07-9: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 665

**Kind:** false now · **Severity:** medium

**The text said:** Formulas marked "*as contra*" reuse the contra renderer; Appendix A shows what those produce.

**Evidence:** ECD moves never use contra's wording. ecd_display.dart: 'Contra templates hold no optional group and never reach it'; each ecd_ move has its own renderTemplate expanded by expandEcdTemplate. Probed with the same values: contra poussette 'half poussette - robins pull neighbor back then left', ECD 'with neighbor, half poussette, robins push'; contra mad robin 'mad robin clockwise around twos, ones in front', ECD 'ones mad robin around twos ...'; contra box the gnat with balance 'partner box the gnat', ECD 'partner balance and box the gnat'; form long waves 'larks facing in, robins facing out' against 'larks form long waves'. Appendix A lists contra's renderTemplate strings, which contra's renderer overrides for several of these moves (form_short_waves displays 'form short waves - robins by the left in the center, neighbor by the right on the sides', not 'form short waves').

**Checked again by:** Own probe on 3ad8968f8: poussette, mad robin and box the gnat read differently in the two forms; ecd_display.dart says contra templates never reach it.

**Outcome:** Fixed in #3207.

## S07-10: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 2004

**Kind:** false now · **Severity:** low

**The text said:** | `balance` | `who` (neighbors), `hand` (unspecified) | `{who} balance [{hand} hand]` |

**Evidence:** Probe of contraTaxonomy.moves: balance also has formation and formationText (v41, #2809; template '{who} {move} {formation}'), which §9.7 of this record itself says. Other rows also lack params: allemande, shoulder_round, mad_robin: `center`; circle, star: `who` (everyone); poussette, figure_8: `amount`; form_long_waves: `whom2`. Rows for roll_away, forward_and_back and circular_hey were kept current to v41, so the table reads as current.

**Checked again by:** Own probe on 3ad8968f8: printed contra params against the table; balance, allemande, circle, star, figure_8 and others lack later ones.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Said the table follows acceptance and pointed to the taxonomy file, rather than adding params that would drift again.

## S07-11: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 1707

**Kind:** stale status · **Severity:** low

**The text said:** It isn't in the square taxonomy today (the agent's check)

**Evidence:** sq_grand_square is registered in square_taxonomy.dart:602 (commit 536298777, PR #3005, 2026-12-13; ADR-007 §12.6), and squares joined borrowing on 14 December (ADR-010 §9, PR #3035).

**Checked again by:** Own probe on 3ad8968f8: sq_grand_square is in squareTaxonomy; shippedBorrowingForms holds square.

**Outcome:** Fixed in #3207.

## S07-12: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 22

**Kind:** stale status · **Severity:** low

**The text said:** implemented in steps (ADR-010 §9); its figure picker landed 13 December 2026

**Evidence:** ADR-010 Status: 'Implemented (14 December 2026): every step of §9 has landed, squares joining borrowing included'.

**Checked again by:** ADR-010 Status: implemented 14 December 2026.

**Outcome:** Fixed in #3207.

## S07-13: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 569

**Kind:** false now · **Severity:** low

**The text said:** | `who2` | A second, independently named group | |

**Evidence:** Probe: no ecdTaxonomy move has a `who2` param; it is the only §6.1 name none of the 57 uses. It exists in contra (circular_hey, v37).

**Checked again by:** Own probe on 3ad8968f8: no ECD move has who2.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Kept the row and said so; contra has it on more moves than circular_hey.

## S07-14: `docs/adr/006-english-country-dance-canonical-grammar.md`, line 711

**Kind:** false now · **Severity:** low

**The text said:** cross to partner's place and fall back" reads "partners cross, to partner's place, and fall back"

**Evidence:** Probe: that line renders 'partner cross, to partner's place and fall back' (no comma before 'and': two steps join with ' and '; `partners` is worded 'partner' in the default dialect).

**Checked again by:** Own probe on 3ad8968f8: "partner cross, to partner's place and fall back" and "first corners ...".

**Outcome:** Fixed in #3207.

## S08-1: `docs/adr/007-square-dance-canonical-grammar.md`, line 1130

**Kind:** stale status · **Severity:** medium

**The text said:** **Phase 3** adds a migration that the caller runs per dance or for all of

**Evidence:** The model it copies no longer exists. Lines 1130-1132 say the square migration runs 'in ECD's steps (#2273)', and 1146 'Like ECD's conversion, it also changes the formation'. PR #3018 'Retire "Convert English dances"' (merged 2026-12-14T05:35:39Z, commit a550544ca) removed it; ADR-006 §12.1 F5 (retired note) and ADR-010 say the silent upgrade of borrowed figures (twin tables) and Re-check replaced it. grep 'Convert English dances' in app/lib and core/lib finds only a comment (dance_editor_controller.dart ~2448). #3018 did not touch ADR-007. No square twin table or square migration exists in code.

**Checked again by:** PR 3018 merged 2026-12-14; FigureCounterparts holds only contra/ECD twin tables.

**Outcome:** Fixed in #3207. The note leaves the choice for squares to phase 3.

## S08-2: `docs/adr/007-square-dance-canonical-grammar.md`, line 1164

**Kind:** false now · **Severity:** medium

**The text said:** phase 3 migration above is still what would convert them. Both still display as before, in their home form's wording (ADR-010 §4.7).

**Evidence:** They do not display as before where the caller customised the square dialect. ADR-010 §9 'the flip', Wording (lines ~1377-1387): 'A square dialect's own names for contra figures (the legacy contra figures many square dances still hold ...) are therefore no longer shown for a figure borrowed into a square dance ... This follows from §4.7 ... since a user with a customised square dialect will notice it.' docs/user/dialects.md 105-110 says the same: 'A name or wording your square dialect gives a contra move is not used for them.' The two halves of the ADR-007 sentence contradict each other.

**Checked again by:** docs/user/dialects.md, ADR-010 §4.7, withBorrowedWording in dialects_by_form.dart.

**Outcome:** Fixed in #3207. The 14 December note keeps its text; the correction is in the 22 December note.

## S08-3: `docs/adr/007-square-dance-canonical-grammar.md`, line 585

**Kind:** false now · **Severity:** medium

**The text said:** traditional count is never flagged just for differing from a club count. A count outside the list is a warning, never an error.

**Evidence:** No user ever sees this warning. Taxonomy.validateFigure (packages/compendium_core/lib/src/taxonomy/taxonomy.dart ~743-760) adds an 'atypical_beats' warning, but every production caller keeps only ValidationSeverity.error (figure_parser 310, shorthand_mappings 324, typed_figure_names 343, ecd_figure_parser 677/4554, callersbox_figure_dialect 2355/9192, free_text_entry 769/953/1502/1518/1575/1610, compound_definition 446/642, user_figure_switch 292, figure_counterparts 752). app/lib never calls validateFigure, and app/lib/src/data/validation_issue_labels.dart has no 'atypical_beats' case. So goodBeats has no effect in the app for squares (or contra).

**Checked again by:** Every validateFigure call in packages/*/lib keeps only errors (checked by command); app/lib never calls it and names neither the code nor goodBeats. No ruling found.

**Outcome:** Put to the maintainer: whether the app should warn about an unusual beat count. The text is unchanged. Answered on 22 December 2026: question 23 in [maintainer-decisions.md](maintainer-decisions.md).

## S08-4: `docs/adr/007-square-dance-canonical-grammar.md`, line 584

**Kind:** false now · **Severity:** low

**The text said:** **`goodBeats` lists every plausible count**, traditional and club

**Evidence:** Two of the ADR's own CALLERLAB counts are missing. §2 item 3 gives CALLERLAB 6 for a right and left through and 4 for a forward and back of close lines. packages/compendium_core/lib/src/taxonomy/square_taxonomy.dart: sq_right_left_through goodBeats is [8, 12] and sq_forward_and_back is [8] (its comment: 'a 4-beat forward and back still warns'). Probe with squareTaxonomy.validateFigure: right_left_through beats 6 -> warning atypical_beats 'typically 8/12 beats, not 6'; forward_and_back beats 4 -> 'typically 8 beats, not 4'. do_si_do 6 and circle 6 (the other two in §2) raise none.

**Checked again by:** Own probe on 3ad8968f8: right_left_through at 6 and forward_and_back at 4 each give atypical_beats. No ruling found.

**Outcome:** Put to the maintainer: whether two club beat counts should be added to the normal list. The text is unchanged. Answered on 22 December 2026: question 24 in [maintainer-decisions.md](maintainer-decisions.md).

## S08-5: `docs/adr/007-square-dance-canonical-grammar.md`, line 674

**Kind:** false now · **Severity:** low

**The text said:** stored as `unspecified`, never filled with a usual value: Fuerst's bare "Circle left" keeps an unspecified fraction.

**Evidence:** Two calls do fill in a usual value: in square_taxonomy.dart `_shoulderRight` (defaultValue 'right', choices right/left, no unspecified) is the shoulder of sq_do_si_do and sq_shoulder_round, so a source that names no shoulder is a right-shoulder one and 'unstated' cannot be stored. pass_by and hey do default to unspecified. (promenade's counterclockwise default is a maintainer-approved departure recorded in §12.4.) §12.1's list of departures does not mention the shoulder. Probe dump of all 21 calls confirms these are the only two shoulder params with no unspecified. The reason is not recorded; `sq_see_saw` pins shoulder: left with sq_do_si_do as its inverse pair.

**Checked again by:** Own probe on 3ad8968f8: only do_si_do and shoulder_round have a concrete shoulder.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Gave no count of exceptions.

## S08-6: `docs/adr/007-square-dance-canonical-grammar.md`, line 1098

**Kind:** false now · **Severity:** medium

**The text said:** **Caller's Companion** is the only current source that marks dances as square.

**Evidence:** Two other importers now give a dance DanceForm.square. Dance Organiser (PR #2821, merged 2026-12-09): packages/compendium_core/lib/src/imports/dance_organiser_adapter.dart danceOrganiserFormOf returns square for Style 'American' with Format 'square'/'squares' (docs/design/imports.md:3013). The spreadsheet importer reads a Type column: CsvColumnTarget.form, with app/lib/src/data/csv_import_mapping.dart `forms` mapping every DanceForm label, square included.

**Checked again by:** danceOrganiserFormOf; the forms map in csv_import_mapping.dart; PR 2821 merged 2026-12-09.

**Outcome:** Fixed in #3207.

## S08-7: `docs/adr/007-square-dance-canonical-grammar.md`, line 243

**Kind:** stale status · **Severity:** medium

**The text said:** whose picker also offers the other's figures, and §4.5, whose warning counts only square calls and figures the dance's own form has a counterpart for. Square dances are unchanged.*

**Evidence:** Superseded on 14 December 2026 by 'the flip' (#3035): shippedBorrowingForms in packages/compendium_core/lib/src/taxonomy/figure_counterparts.dart holds square, so a square dance's picker offers contra's and English figures, and an unshadowed square call in a contra or English dance is labelled, not counted. ADR-010 §4.5: 'case 1 is retired', and says validationOtherFormFiguresSquareCalls was retired. ADR-007 has the correcting note in §5.1 (line 507) and §8.4 (1156) but not here, so §3 read alone says the opposite.

**Checked again by:** shippedBorrowingForms in figure_counterparts.dart; PR 3035 merged 2026-12-14.

**Outcome:** Fixed in #3207. Also notes that sequence_span_mismatch and one-count sequences cover squares (formHasSequenceSpan, #2493).

## S08-8: `docs/adr/007-square-dance-canonical-grammar.md`, line 317

**Kind:** stale status · **Severity:** low

**The text said:** dances, since ADR-010 §4.5, only square calls and figures the dance's own form has a counterpart for)

**Evidence:** Since #3035 (14 December 2026) the rule is the same in all three forms and square calls are no longer counted as such: ADR-010 §4.5 ('Since squares joined borrowing, the cases hold in a square dance too, and case 1 is retired'); app_en.arb has only validationOtherFormFiguresShadowed ('... {danceForm} has a figure of its own for each').

**Checked again by:** ADR-010 §4.5; app_en.arb has only the "figure of its own for each" wording.

**Outcome:** Fixed in #3207.

## S08-9: `docs/adr/007-square-dance-canonical-grammar.md`, line 1553

**Kind:** false now · **Severity:** medium

**The text said:** registry stores it as the `face` figure before it, which takes no beats, so the call stays 32.

**Evidence:** The registered call is 16 beats, 8 for a half: square_taxonomy.dart sq_grand_square `beats: _beats(16)`, paramBeats {half: 8, full: 16}. The counts bullet eleven lines below says so and says 'the first version of this section, which gave the whole call as one figure' is superseded (maintainer's ruling, 13 December 2026, #3008). This clause is a leftover of that first version (#3005).

**Checked again by:** Own probe on 3ad8968f8: sq_grand_square default beats 16; §12.6 counts bullet.

**Outcome:** Fixed in #3207.

## S08-10: `docs/adr/007-square-dance-canonical-grammar.md`, line 827

**Kind:** false now · **Severity:** low

**The text said:** Backtrack) take their traditional entries, with the CALLERLAB name as an alias where it differs.

**Evidence:** Only four of them have an alias in squareTaxonomy.aliases: sq_allemande_left, sq_allemande_right, sq_u_turn_back, sq_backtrack (plus sq_see_saw). 'Pass Thru', 'Dosado' and 'Right and Left Thru' differ from the display names but are searchKeywords on the entry, not aliases ('pass thru', 'dosado', 'right and left thru'); 'Arm Turns' and 'Lead Right' have neither. The label therefore sits on the entry. §12.1's nine departures do not list this. Effect: the name-only reader does not read 'dosado' or 'right and left thru' (probe: readSquareCallName returns null for 'dosado').

**Checked again by:** Own probe on 3ad8968f8: five aliases; pass thru, dosado, right and left thru are keywords; readSquareCallName returns null for all three.

**Outcome:** Fixed in #3207.

## S08-11: `docs/adr/007-square-dance-canonical-grammar.md`, line 480

**Kind:** stale status · **Severity:** low

**The text said:** The report has no list of extra pairs today, so phase 1 adds one for these (this ADR author's proposal).

**Evidence:** Landed: listedFigurePairs in packages/compendium_core/lib/src/taxonomy/figure_counterparts.dart (289-300) holds ('allemande','sq_hand_turn') and ('balance_the_ring','sq_balance'), the two examples §5.1 says the report 'still misses', and tools/ci/report_figure_namesakes.py reads listedFigurePairs and lists twins and listed pairs. ADR-010 §4.6 says these are 'the extra pairs ADR-007 §5.1 asks for'.

**Checked again by:** listedFigurePairs in figure_counterparts.dart; report_figure_namesakes.py reads it.

**Outcome:** Fixed in #3207.

## S08-12: `docs/adr/007-square-dance-canonical-grammar.md`, line 1590

**Kind:** false now · **Severity:** low

**The text said:** The source lines below are short quotations of the cited dances. The encodings are this ADR's.

**Evidence:** The encodings use spellings §12.1, §12.2 and §12.4 replaced, and nothing in the appendix says so (§12.1 gives precedence over 'the tables above' only). Probe, squareTaxonomy.validateFigure: sq_circle fraction=threeQuarters and size=4 -> two invalid_param_value errors (threeQuarter, 'four'); sq_promenade variant=couples -> invalid; A.2's sq_promenade direction=right -> invalid (now counterclockwise/clockwise, §12.4); sq_circle_to_a_line -> unknown_move (phase 2 has not landed). `order=HHSS` is stored as repeatOrder.

**Checked again by:** Own probe on 3ad8968f8: the appendix values fail validateFigure and the as-built spellings pass.

**Outcome:** Fixed in #3207.

## S09-1: `docs/design/dialect.md`, line 180

**Kind:** false now · **Severity:** medium

**The text said:** with each figure the dance borrows from the other of contra and English named and worded by that form's dialect

**Evidence:** packages/compendium_core/lib/src/taxonomy/figure_counterparts.dart:314 shippedBorrowingForms = {contra, ecd, square} since #3035 (14 Dec 2026). Probe: DialectsByForm.wordingFor(square) returned contra's custom name for mad_robin and English's for ecd_siding, not square's own entry.

**Checked again by:** shippedBorrowingForms in taxonomy/figure_counterparts.dart holds contra, ecd and square (#3035).

**Outcome:** Fixed in #3206.

## S09-2: `docs/design/dialect.md`, line 224

**Kind:** false now · **Severity:** medium

**The text said:** except that an `ecd_` figure in a program whose dances are all contra reads in contra's `wordingFor` (ADR-010 §4.7).

**Evidence:** app/lib/src/data/matrix_column_dialect.dart, matrixColumnDialect: for any single form that borrows the figure (shippedCounterparts.isBorrowed) it returns dialects.wordingFor(single). All three forms borrow, so the exception also covers ecd_ figures in all-square programs and sq_ figures in all-contra or all-English programs. The later sentence 'in square's dialect when they are all squares' is likewise wrong for a borrowed contra figure, which reads in square's wordingFor (contra name, square role terms); only a figure squares have a counterpart for reads in square's forForm.

**Checked again by:** Read matrixColumnDialect: any single borrowing form gives wordingFor(form); the square sentence was wrong for a borrowed contra figure too.

**Outcome:** Fixed in #3206.

## S09-3: `docs/design/dialect.md`, line 545

**Kind:** false now · **Severity:** medium

**The text said:** Print/export lets the user choose canonical or active dialect; exports embed which dialect was applied.

**Evidence:** Dance exports in app/lib/src/screens/dance_detail_screen.dart (about 706-741, 812-860) and the program export menu pass the active dialect's wordingForDance; there is no choice of dialect. Greps of app/lib and app_en.arb found no string or export code that writes a dialect's name. docs/user/sharing.md:44 and :71-77 say exports always use the active dialect and ignore the Canonical switch, which matches the code. The sentence dates from the first design (0cac94a82, 10 Jul 2026).

**Checked again by:** Export call sites (program_pdf, calling_card_pdf, dances_csv, program_export_menu, dance_detail_screen) take wordingForDance; grep found no export code that writes a dialect name. docs/user/sharing.md agrees.

**Outcome:** Fixed in #3206.

## S09-4: `docs/design/dialect.md`, line 552

**Kind:** false now · **Severity:** medium

**The text said:** it inverse-maps the user's dialect terms and known synonyms/legacy terms (gypsy → shoulder round) back to canonical vocabulary

**Evidence:** packages/compendium_core/lib/src/dialect/canonicalize.dart canonicalizeText (L121) rewrites role terms only. Probe under Larks/Robins: canonicalizeText('gypsy your partner') returned it unchanged; canonicalizeGlossaryText('gypsy') gave 'shoulder round'. The gypsy rewrite is in scrubFigureText (imports, typed figure text) and the glossary variant. Move and dancer substitutions are not reversed in prose. The same document later says 'canonicalizeText is roles-only'.

**Checked again by:** canonicalizeText only runs the role rewriter; the gypsy rewrite is in _scrubFigureTextUncached and the glossary Substitutor.

**Outcome:** Fixed in #3206.

## S09-5: `docs/design/dialect.md`, line 822

**Kind:** false now · **Severity:** low

**The text said:** Round-trip safety: `canonicalize(render(x)) == x` for all taxonomy terms in every shipped preset — property-tested.

**Evidence:** packages/compendium_core/test/dialect/canonicalize_test.dart, group 'round-trip property', checks only role1, role2, role1s and role2s, in larks/robins, leads/follows and two custom dialects. Move and dancer names are not reversed by canonicalizeText.

**Checked again by:** canonicalize_test.dart 'round-trip property' covers role1, role2, role1s and role2s only.

**Outcome:** Fixed in #3206.

## S09-6: `docs/design/dialect.md`, line 585

**Kind:** false now · **Severity:** low

**The text said:** Last of all, a courtesy turn naming a second dancer in the display's wording

**Evidence:** packages/compendium_core/lib/src/imports/free_text_entry.dart L1145-1167: after _displayedCourtesyTurn the reader also tries _displayedTradeTheWave, _displayedForwardAndBack, _displayedStarburst and _displayedHeyForThree, so it is not last.

**Checked again by:** free_text_entry.dart tries trade the wave, forward and back, starburst and hey for three after the courtesy turn.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). S09-7 (Dance Organiser) stays an open question; the text does not settle it.

## S09-7: `docs/design/dialect.md`, line 587

**Kind:** false now · **Severity:** low

**The text said:** Imports read none of these, so an imported line still leaves a courtesy turn's `whom` out unless a source states it

**Evidence:** packages/compendium_core/lib/src/imports/dance_organiser_adapter.dart:772 reads each clause with parseFreeTextFigureEntry, the typed-entry reader that holds all of these (added eeaa07bb7, 9 Dec 2026, #2821). Probe: that function reads 'partner courtesy turn larks' as courtesy_turn with whom role1s.

**Checked again by:** dance_organiser_adapter.dart reads each sentence with parseFreeTextFigureEntry, which holds these readers; the #2121 record says imports leave whom out unless a source states it. imports.md and figure-taxonomy.md already say it uses typed entry.

**Outcome:** Put to the maintainer: whether Dance Organiser imports should record the second dancer that a courtesy turn line names. #3206 narrowed the sentence about import grammars. Answered on 22 December 2026: question 20 in [maintainer-decisions.md](maintainer-decisions.md).

## S09-8: `docs/design/dialect.md`, line 830

**Kind:** stale status · **Severity:** low

**The text said:** v17 remains a no-op step so v18+ keep their numbering.

**Evidence:** packages/compendium_core/lib/src/storage/database.dart: kMinSupportedSchemaVersion = 40, and its doc says the onUpgrade steps below it 'have been deleted'. No v17 step exists; a file below v40 is refused.

**Checked again by:** kMinSupportedSchemaVersion is 40 and the steps below it are gone from database.dart.

**Outcome:** Fixed in #3206.

## S09-9: `docs/adr/010-figures-borrowed-across-dance-forms.md`, line 350

**Kind:** false now · **Severity:** low

**The text said:** four square pairs too (the end of §9)

**Evidence:** packages/compendium_core/lib/src/taxonomy/figure_counterparts.dart:289 listedFigurePairs holds five pairs with a square call; the fifth, ('sq_pass_by', 'ecd_pass_through'), came with #3037. The first four landed in #3030, before the flip (#3035), so 'shipped with the flip' is loose as well.

**Checked again by:** listedFigurePairs: five square pairs; ADR section 9 already records the fifth. Dated amendment.

**Outcome:** Fixed in #3227.

## S09-10: `docs/adr/010-figures-borrowed-across-dance-forms.md`, line 1069

**Kind:** stale status · **Severity:** low

**The text said:** (no release tag contains ffda2a86c, and releases are built only from tags)

**Evidence:** git tag --contains ffda2a86c lists v1.0.0-beta and v1.0.0. Both also contain fc5bfedc5 (version 2), checked with git merge-base --is-ancestor, so the conclusion that no distributed build held version 1 still stands.

**Checked again by:** git tag --contains and merge-base --is-ancestor for both commits. Dated amendment; conclusion holds.

**Outcome:** Fixed in #3227.

## S09-11: `docs/adr/010-figures-borrowed-across-dance-forms.md`, line 800

**Kind:** false now · **Severity:** low

**The text said:** a SHA-256 of a canonical rendering of every table's entries and mappings)

**Evidence:** packages/compendium_core/lib/src/taxonomy/borrowed_twin_upgrade.dart:218 twinTablesFingerprint hashes id, carried, stated, fill, declines and keeps, but not FigureTwin.facesDancer or seeded, which predate it (dd1ce01f6, #2977). Probe: dropping both from the courtesy_turn twin left the fingerprint unchanged. A release that changes only those fields would not rerun the pass. Whether either field alters what the upgrade writes was not traced.

**Checked again by:** twinTablesFingerprint hashes id, carried, stated, fill, declines, keeps; not facesDancer or seeded.

**Outcome:** Put to the maintainer: whether two more parts of the figure twin tables should make the app re-check saved dances after an update. The ADR text is unchanged. Answered on 22 December 2026: question 25 in [maintainer-decisions.md](maintainer-decisions.md).

## S10-1: `docs/design/storage.md`, line 821

**Kind:** false now · **Severity:** high

**The text said:** `.ccshare` export. Device Sync carries them as the `glossaryEntry` and

**Evidence:** Lines 819-821 say both glossary tables travel in app.glossary, 'not in the core archive, and never in a `.ccshare` export'. Since #1804/#1885 a share file carries the definitions of the user's own figures its dances use: app/lib/src/export/dance_share_bundle.dart:89 and program_share_bundle.dart:266 pass userFigures: userFiguresForShare(...) into the core CompendiumArchive, and compendium_archive.dart archiveSchemaVersionUserFigures = 8 stamps it. Only customFigure entries go, without notes (share_sanitization.dart userFiguresForShare). Compounds, terms and figure notes still never go.

**Checked again by:** Share writer exports userFigures without notes (#1804); the privacy registry records it with notInShareFiles, so the doc was behind, not the boundary.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). The v40 version-history text was kept and a dated amendment added.

## S10-2: `docs/design/domain-model.md`, line 627

**Kind:** false now · **Severity:** medium

**The text said:** Device Sync (once every attached device can read them), not by archives.

**Evidence:** Same defect as the storage.md v40 entry: a share-mode archive carries the customFigure entries its dances use (dance_share_bundle.dart:89, program_share_bundle.dart:266, archiveSchemaVersionUserFigures). True for compounds, terms and FigureNotes.

**Checked again by:** Same check as S10-1; the core archive section and the share-file export were read.

**Outcome:** Fixed in #3206.

## S10-3: `docs/design/storage.md`, line 1203

**Kind:** stale status · **Severity:** medium

**The text said:** survives, unused. The user removes it in the Library managers (N2-T2 and

**Evidence:** Lines 1203-1205 say the Library managers 'have not shipped yet; until then only a tag's Undo path deletes a reference row in the app'. They exist and shipped in v1.0.0: app/lib/src/screens/tag_manager_screen.dart and reference_manager_screen.dart, over ReferenceEditRepository (rename, merge, deleteTag, deleteUnused). The same file describes them at 1256-1277 and domain-model.md:330 calls the Authors manager live; tags-and-people.md marks T1-T4 built 2026-10-30.

**Checked again by:** Tags, Authors and Sources managers exist and delete unused entries.

**Outcome:** Fixed in #3206.

## S10-4: `docs/design/storage.md`, line 1485

**Kind:** false now · **Severity:** medium

**The text said:** a terminal `AppBootstrap` screen. Every one offers **Copy details** and a link

**Evidence:** The below-floor screen has no Releases link on any platform. app/lib/src/widgets/app_bootstrap.dart: _BelowFloorRecoveryScreen ends in _CopyDetailsButton and _ReportProblemLinks only; the Releases link is in _TerminalHelpActions, used by the other three. Instead it offers Get \<bridge tag> (that release's own page) on Windows, macOS and Linux, and 'Share a copy of your data' plus 'How to update it on a computer' on Android and iOS. The class doc comment says the same.

**Checked again by:** Terminal screens in the bootstrap code: _BelowFloorRecoveryScreen has no Releases link.

**Outcome:** Fixed in #3206.

## S10-5: `docs/design/storage.md`, line 1190

**Kind:** false now · **Severity:** medium

**The text said:** - The `hardDelete` / `permanent: true` paths, used only to roll back a

**Evidence:** 'Deletion is a tombstone, with two named exceptions' and 'used only to roll back a just-committed import' are both false. (a) settings.remove(key, permanent: true) erases editor drafts and device-local keys: dance_editor_controller.dart:1178,1343,1901,2043; program_editor_screen.dart:1648,1706,1753,1827; sync_controller.dart:1155,1416-1419; update_controller.dart:831,862. SettingsRepository.remove's doc states that rule. (b) The retention purge and Permanently delete erase an unpublished dance or program outright, as this file says at 1292-1306; neither is listed as an exception.

**Checked again by:** Read the callers of hardDelete / permanent: true, settings remove and the purge.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). The count of four was wrong. I added two that were not in the review: Replace restore and the natural-key row delete.

## S10-6: `docs/design/storage.md`, line 1198

**Kind:** false now · **Severity:** low

**The text said:** - `DanceRepository`'s orphaned-reference GC (#462), which runs inside the

**Evidence:** It says the GC runs inside the retention purge. DanceRepository.hardDelete also runs it by default (gcOrphanedRefs = true, dance_repository.dart:3056-3112), and so does blanking a published dance (_blank).

**Checked again by:** The reference GC runs when a dance is erased or blanked, not only in the retention purge.

**Outcome:** Fixed in #3206.

## S10-7: `docs/design/storage.md`, line 1301

**Kind:** stale status · **Severity:** low

**The text said:** six kinds that became soft-deletable in v25 have no retention sweep yet:

**Evidence:** Lines 1301-1303 say these tombstones accumulate 'until Device Sync, which owns retention, adds one'. Device Sync has shipped and added none: app/lib/main.dart ~2138-2190 sweeps dances and programs only, and a grep for retention under packages/compendium_core/lib/src/sync finds no sweep. The count is also stale: difficulty levels, glossary entries, figure notes and event rules have the same shape and no sweep either.

**Checked again by:** Only dances and programs have a retention sweep; none exists for the other syncable kinds.

**Outcome:** Fixed in #3206.

## S10-8: `docs/design/storage.md`, line 1155

**Kind:** contradicts another document · **Severity:** low

**The text said:** and the user's glossary entries and figure notes —

**Evidence:** 'Every syncable kind' lists eleven. SyncRecordKind has twelve: eventRule is missing, and EventRules in tables.dart has updated_at/deleted_at/existence_at. domain-model.md:18-22 lists twelve and agrees with the code. Line 1157-1158 likewise omits that event_rules was created with the triple in v42.

**Checked again by:** SyncRecordKind has 12 kinds, eventRule included; event_rules created with the triple in v42.

**Outcome:** Fixed in #3206.

## S10-9: `docs/design/storage.md`, line 230

**Kind:** false now · **Severity:** low

**The text said:** - `figures_json.schemaVersion` migrates lazily on read + bulk on upgrade.

**Evidence:** Nothing migrates by this field. figureSchemaVersion is 1 and has never been bumped (model/figure.dart:6). _figureFromJson only type-checks the value and copies it (figure_codec.dart:136-139); its one other use is unsupportedFigurePath refusing a newer one from a peer. Stored figures are rewritten by marker-gated ensureMigrated passes such as \_\_taxonomy_v35_figure_normalization_done\_\_, which do not look at it.

**Checked again by:** figureSchemaVersion is 1 and no read path migrates by it; unsupportedFigurePath refuses a newer one.

**Outcome:** Fixed in #3206.

## S10-10: `docs/design/domain-model.md`, line 524

**Kind:** false now · **Severity:** medium

**The text said:** - Figure `move` must exist in the taxonomy for `dance.form` (or be `custom`);

**Evidence:** Listed under 'Invariants (enforced in the core package)'. It is not enforced on a stored dance: Taxonomy.validateFigure returns an unknown_move issue, and its callers are importers, shorthands and compound definitions; grep finds no call in storage/, sync/, model/ or serialization/. A synced or restored unknown move is stored, kept and shown by its raw ID, which figure-taxonomy.md:2075, 3738 and 3861 state as the intended behaviour for older devices.

**Checked again by:** Validation runs in importers, shorthands and compound definitions; the dance repository stores an unknown move.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). The first fix claimed too much.

## S10-11: `docs/design/domain-model.md`, line 382

**Kind:** stale status · **Severity:** low

**The text said:** a first-class dance-level enum is separate (ROADMAP 4b.1) and a different

**Evidence:** The dance level has not been an enum since schema v34 (#1200): it is the user-editable DifficultyLevel vocabulary, as this document says at 316-326 ('replacing the fixed enum').

**Checked again by:** DifficultyLevel and difficultyLevelId exist in the model.

**Outcome:** Fixed in #3206.

## S10-12: `docs/design/domain-model.md`, line 582

**Kind:** false now · **Severity:** low

**The text said:** landed (ROADMAP Phase 4b is complete)** and are now part of the model above;

**Evidence:** Several of the fields listed below it are not in the model above: the Dance table has no row for rating, composedOn/revisedOn, mixedLevel or source citations, and line 329 gives Choreographer as id, name, website?, notes? without email, location or deceased. All exist in code (model/dance.dart, model/choreographer.dart).

**Checked again by:** Compared the Dance and Choreographer classes with the tables; the missing fields were added.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). Pointer changed in version-history entries too; their facts are untouched.

## S10-13: `docs/design/domain-model.md`, line 38

**Kind:** false now · **Severity:** low

**The text said:** Program ||--o| Event : "performed at"

**Evidence:** There is no Event entity: no such class under packages/compendium_core/lib/src/model and no such table in storage/tables.dart, and the document has no Event section. A program carries eventDate itself and links a Venue through venueId; Venue, which is a real entity, is missing from the diagram.

**Checked again by:** Program has venueId; there is no Event entity.

**Outcome:** Fixed in #3206.

## S11-1: `docs/design/figure-taxonomy.md`, line 56

**Kind:** false now · **Severity:** medium

**The text said:** the user's own figures and terms, shorthand and

**Evidence:** Glossary entries have had a dance form since fac4bdcd5 (#2308); this sentence dates from 033c3b289 (#2278). app/lib/src/screens/glossary/compound_editor_screen.dart:213 `_taxonomy => shippedTaxonomies.forForm(_danceForm)`; app/lib/src/glossary/custom_figures.dart:66 `forForm(glossaryEntryDanceForm(payload))`; stored compounds decode with `shippedTaxonomies.anyForm` (custom_figures.dart:124, dance_editor_controller.dart:592, shorthand_mappings_screen.dart:339). Still contra only: Settings defaults (defaults_section.dart) and single-figure shorthands (shorthand_mappings_controller.dart:42, shorthand_mapping_editor_screen.dart:312).

**Checked again by:** compound_editor_screen _danceForm/_taxonomy; decodeCompoundDefinition callers use anyForm; defaults_section and shorthand editor/controller use contraTaxonomy.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Kept "Settings defaults" and said "figure shorthand": those shorthands may hold several rows, so "single-figure" was wrong. Shorthands for a combination read with anyForm; only built-in-figure shorthands and Settings defaults use contra's.

## S11-2: `docs/design/figure-taxonomy.md`, line 35

**Kind:** false now · **Severity:** medium

**The text said:** turn:  {type: rotation, default: 1.0}       # in full turns; 0.25 steps

**Evidence:** Probe of contraTaxonomy.moves['allemande']: params who, hand, travel (default 1.5), beats, center; no `turn` (renamed `travel` in v35; default 1.5 since v38); template `{who} {move} {hand} {travel}`; searchKeywords []. The YAML example (L30-40) also gives `who` as dancerPair (it is dancerSet), the template `{who} allemande {hand} {turn}`, and keywords [allemande, almond].

**Checked again by:** Dart probe dumping the shipped taxonomies and rendering sample figures: allemande params, defaults, template, empty keywords.

**Outcome:** Fixed in #3227.

## S11-3: `docs/design/figure-taxonomy.md`, line 154

**Kind:** false now · **Severity:** low

**The text said:** ECD v2: `ecd_shoulder_round.shoulder`)

**Evidence:** `ecdMirrorSideParams` in packages/compendium_core/lib/src/taxonomy/mirror_figures.dart, confirmed by a dump of ecdTaxonomy: `mirror` is also a choice of ecd_siding.shoulder, ecd_back_to_back.shoulder, ecd_hand_turn.hand and ecd_arm_turn.hand.

**Checked again by:** ecdMirrorSideParams and probe: five ECD moves take mirror, all v2. Pointed at the map instead of listing them.

**Outcome:** Fixed in #3227.

## S11-4: `docs/design/figure-taxonomy.md`, line 157

**Kind:** false now · **Severity:** low

**The text said:** `circle.places` and `star.places` may also be `unspecified`, which renders nothing (v39).

**Evidence:** Taxonomy dump: `cast.places` also lists `unspecified` (v40), and `grand_chain.places` also lowers the maximum, to 3 (v41), so `zig_zag.places` is not the only example.

**Checked again by:** Dart probe dumping the shipped taxonomies and rendering sample figures: cast.places unspecified (already in v0.11.2-beta, v40); grand_chain max 3.

**Outcome:** Fixed in #3227. ECD places params accept unspecified too.

## S11-5: `docs/design/figure-taxonomy.md`, line 184

**Kind:** false now · **Severity:** low

**The text said:** circular hey (alias: square hey; v36, not in ContraDB)

**Evidence:** contra_taxonomy.dart:2103: 'square hey' is a searchKeyword of circular_hey, not an alias (the nine aliases are listed by contraTaxonomy.aliases). The list, annotated up to v41, also names 'ocean wave' (form_an_ocean_wave was removed in v14; probe returns null) and omits current moves courtesy_turn, two_hand_turn, turn_as_couples, star_through and pass_the_ocean. The taxonomy has 58 moves, against the heading's ~47.

**Checked again by:** Dart probe dumping the shipped taxonomies and rendering sample figures: square hey is a keyword; compared every display name with the list; versions from the history.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). No move count restated: it would drift. V36 entry given a dated note: square hey was always a search keyword.

## S11-6: `docs/design/figure-taxonomy.md`, line 229

**Kind:** dead reference · **Severity:** low

**The text said:** `contradb-taxonomy-extract.md`.

**Evidence:** grep of the repository finds no such file; this line is the only mention.

**Checked again by:** No such file in the tree; docs/research/contradb.md exists.

**Outcome:** Fixed in #3227.

## S11-7: `docs/design/figure-taxonomy.md`, line 248

**Kind:** false now · **Severity:** medium

**The text said:** `gate.face` (up/down/in/out) is a dedicated `choice`

**Evidence:** v35 renamed the params (history entry at L1770), but the present-tense Implementation status section never says so. Probe: gate has `endFacing` and `travel`, no `face`; form_long_waves has `whomHand`, no `hand`; orbit has `direction`/`travel`, not `turn`/`amount`; mad_robin's template uses `{travel}`; chain's is `{who} {hand} {move} {where}`; circle has `direction`, no `turn`.

**Checked again by:** Taxonomy._v35ParamRenames and probe.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). One note at the head of the 2.4a list; present-tense uses outside it corrected. Dated bullets not rewritten. L707 keeps the old name with "(whomHand since v35)". Figure-8 `where` corrected in the param-vocabulary status.

## S11-8: `docs/design/figure-taxonomy.md`, line 321

**Kind:** false now · **Severity:** low

**The text said:** **outcome clarifier** — "— drop off on the other side" — is added in

**Evidence:** Render probe: revolving_door displays 'revolving door - robins take right hands and drop off partner on other side', which the base renderer writes with the params; `_summarySuffix` in packages/compendium_core/lib/src/dialect/renderer.dart returns '' for revolving_door.

**Checked again by:** Render probe and _summarySuffix. Appended a note.

**Outcome:** Fixed in #3227.

## S11-9: `docs/design/figure-taxonomy.md`, line 390

**Kind:** false now · **Severity:** medium

**The text said:** "single file promenade across" / "single file circle clockwise N places" for the

**Evidence:** Render probe of circle{singleFile: true, direction: left, places: 4}: display 'single file circle left 4 places'; canonical 'single file promenade left 4 places (circle, clockwise)' (v30 wording).

**Checked again by:** Render probe, display and canonical; v30 entry. Appended a note.

**Outcome:** Fixed in #3227.

## S11-10: `docs/design/figure-taxonomy.md`, line 495

**Kind:** stale status · **Severity:** medium

**The text said:** neighbors/shadows, phantoms and trail buddies are still left unmapped, and

**Evidence:** 4a5bc4872 (#2949, v41): `tcbPassPerson` in packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart:7030 maps `TB` through `trailBuddyDancerSet`, and `tcbPassPeople` maps N5, O and ON. docs/design/imports.md:1426 and 1450 say so: TB declines only when the dance states no formation.

**Checked again by:** tcbPassPeople, tcbPassPerson, imports.md pass codes.

**Outcome:** Fixed in #3227. Original sentence restored with a dated note; trailBuddyDancerSet is also null for FormationShape.other. The v41 entry's "four- or three-face-four" got a dated correction too.

## S11-11: `docs/design/figure-taxonomy.md`, line 518

**Kind:** contradicts another document · **Severity:** low

**The text said:** by the right, women facing in* — on ~1,500 corpus lines; ContraDB's

**Evidence:** This document gives ~1,350 for the same fact at L1190. docs/research/callersbox.md's census agrees with ~1,500: 858 + 568 + 64 + 13 = 1,503 lines with a '\<role> face in' detail.

**Checked again by:** research/callersbox.md census: 858+568+64+13=1,503. Appended to the v21 entry, original number kept.

**Outcome:** Fixed in #3227.

## S11-12: `docs/design/figure-taxonomy.md`, line 645

**Kind:** stale status · **Severity:** low

**The text said:** genuinely distinct moves and merging them is not obviously correct.

**Evidence:** v35 merged them: `pull_by` is the move, and `pull_by_dancers` and `pull_by_direction` are aliases of it (contraTaxonomy.aliases).

**Checked again by:** contraTaxonomy.aliases: both point at pull_by. Appended a note.

**Outcome:** Fixed in #3227.

## S11-13: `docs/design/figure-taxonomy.md`, line 672

**Kind:** false now · **Severity:** high

**The text said:** | `direction` | `spinDirection` | `clockwise` | 10 lines state one; all 10 say `clockwise` |

**Evidence:** contra_taxonomy.dart:827: courtesy_turn.direction defaults to 'counterclockwise', and its comment says v37 changed it. The v37 entry (L1816-1830) says v23's 'clockwise by construction' reading 'was wrong'. The display now silences counterclockwise and states clockwise. This section repeats the withdrawn reading at L672, L713-715 and L735-741 with no amendment.

**Checked again by:** Dart probe dumping the shipped taxonomies and rendering sample figures: default counterclockwise; clockwise shown, counterclockwise silent; v37 entry.

**Outcome:** Fixed in #3227. Dated v23 text kept; corrections appended in the section and in the history entry.

## S11-14: `docs/design/figure-taxonomy.md`, line 772

**Kind:** false now · **Severity:** low

**The text said:** `inversePairNormalisationDoneKey` pass, NOT the version bump — nothing reads

**Evidence:** packages/compendium_core/lib/src/taxonomy/taxonomy.dart:701: `validateFigure` puts the version in its unknown_move message ('$label (v$version)'). The intended point, that no migration or rebuild keys off it, holds.

**Checked again by:** Taxonomy.validateFigure prints the version (probe); no other reader found.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Fixed in the version-history introduction, the present-tense statement; the dated v25 bullet at L772 keeps its text, since its point (no rebuild) holds. The introduction now covers the v25 to v27 entries that say nothing reads the version.

## S11-15: `docs/design/figure-taxonomy.md`, line 912

**Kind:** false now · **Severity:** low

**The text said:** - FTS indexing uses canonical rendered text + searchKeywords (incl. legacy

**Evidence:** packages/compendium_core/lib/src/storage/repositories/dance_repository.dart:1448-1561 indexes only `renderCanonical` text in figures_text. Keywords act on the query: `FilterCompiler._searchWords` rewrites a move name or keyword through `moveKeywordSpans` (search/filter_compiler.dart). The stated result, that 'gypsy' finds shoulder round, holds.

**Checked again by:** dance_repository indexes renderCanonical only; FilterCompiler._searchWords rewrites keywords in the query.

**Outcome:** Fixed in #3227.

## S11-16: `docs/design/figure-taxonomy.md`, line 92

**Kind:** false now · **Severity:** medium

**The text said:** search matches the id a figure is stored under, so a search for the move

**Evidence:** packages/compendium_core/lib/src/search/filter_compiler.dart ~1272-1290, `aliasesNamedByParams` (111fe09b1, #2944): a figure leaf whose params name an alias's pins also matches that alias, so do_si_do with shoulder left finds see_saw and balance with formation ring finds balance_the_ring. Listed aliases with one pin (long_lines, pass_by) are excepted.

**Checked again by:** aliasesNamedByParams in alias_pins.dart.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Added the exception the finding's fix left out: a one-pin alias listed as a move (long lines, pass by) is not reached.

## S11-17: `docs/design/figure-taxonomy.md`, line 9

**Kind:** false now · **Severity:** low

**The text said:** > **Section index.** This document is ~255 KB — read the section you

**Evidence:** wc -c: 330,556 bytes. Line counts by heading: Structure 124 (index says 115), Implementation status 687 (683), Version history 3,667 (3,095), Open questions 9 (10).

**Checked again by:** A throwaway script that recounts the index, and wc.

**Outcome:** Fixed in #3227.

## S12-1: `docs/design/figure-taxonomy.md`, line 2810

**Kind:** false now · **Severity:** medium

**The text said:** rubric (`packages/compendium_rubric`) defers a weave of more than one

**Evidence:** packages/compendium_rubric/lib/src/io/dance_json.dart:878-909 (_buildZigZag) compiles a plain two-place weave (as the progression); it defers half a place, under 1, over 2, and two places with an ender. Changed by #3187 (3ba2df2fe, 2026-12-21); this text dates from #2880 (2026-12-11).

**Checked again by:** rubric _buildZigZag and ZigZag. Appended a note.

**Outcome:** Fixed in #3227. L2855 "a longer weave" is still true of three or more places; left. The rubric also defers an unflagged two-place weave and one in a dance that progresses once (dance_json.dart); note corrected.

## S12-2: `docs/design/figure-taxonomy.md`, line 4325

**Kind:** false now · **Severity:** medium

**The text said:** A contra forward and back in `headCouples` formation now converts to

**Evidence:** Ran upgradeBorrowedTwinFigure (and shippedCounterparts.fullTwin) on contra forward_and_back with formation headCouples and sideCouples, form ecd: null for both (linesOfFour does convert). The conversion was "Convert English dances" re-reading the displayed words, retired in #3018 (2026-12-13), after this entry (#2928, 2026-12-12). Such a figure now stays a borrowed contra figure (docs/design/imports.md, 'Converting English dances ... (retired)').

**Checked again by:** Probe: fullTwin is null for headCouples and sideCouples; imports.md retired section. Appended a note.

**Outcome:** Fixed in #3227.

## S12-3: `docs/design/figure-taxonomy.md`, line 3387

**Kind:** false now · **Severity:** medium

**The text said:** while stated, and join the snippet signature and the figure diff key only

**Evidence:** True of the words, but the entry (3380-3388, carrying over #2808's 'keep both keys and no signature version bump is owed', 3250-3252) leaves the reader believing a stored balance kept its snippet key. It did not: v41's template became `{who} {move} {formation}`, so figureSnippetSignature gives `balance(formation=unspecified,who=neighbors)` where the v0.11.2-beta template gives `balance(who=neighbors)`, with the signature version still 2. (New key run on current code; old key read from the v0.11.2-beta template, not run.) Known: issue #3161 (closed 2026-12-21), where the maintainer ruled F-01 not a defect, and test/snippet/snippet_key_pin_test.dart now pins the keys.

**Checked again by:** figureSnippetSignature probe; v0.11.2-beta templates; #3161; pre-stable audit F-01.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). balance_the_ring keeps its key, so the note excepts it. Dated notes on balance, roll_away and ecd_balance.

## S12-4: `docs/design/figure-taxonomy.md`, line 4691

**Kind:** stale status · **Severity:** medium

**The text said:** ECD taxonomy changes open on 2026-12-12 (#2850, #2861, #2862, #2864, #2873,

**Evidence:** gh api: all six issues closed 2026-12-13, and ECD v2 shipped in v1.0.0. The section's own 'Reconsider' trigger has therefore been met and the text does not say so; danceLinkVersion is still 2.

**Checked again by:** Issues API: all six closed (13 Dec UTC); ECD v2 in v1.0.0-beta and v1.0.0; danceLinkVersion is 2.

**Outcome:** Put to the maintainer: whether to re-measure a more compact dance link format, now that its trigger is met. Added only a dated factual note; the trigger text is unchanged pending the answer. Answered on 22 December 2026: question 26 in [maintainer-decisions.md](maintainer-decisions.md).

## S12-5: `docs/design/figure-taxonomy.md`, line 4728

**Kind:** stale status · **Severity:** medium

**The text said:** 2. Whether TCB's richer hey notation (per-pass lists like `(WR;PL;MR;N2L~)`)

**Evidence:** Answered by shipped code: callersbox_figure_dialect.dart (hey pass-list recognizer) decodes it. Run: `Hey 1/2 (WR;PL;MR;N2L~)` gives hey{length: half, pass1: role2s, shoulder: right, pass2: partners} with note 'last pass partial'; a code it cannot account for falls back to custom text.

**Checked again by:** Probe: pass lists decode onto hey, partial last pass becomes a note, unreadable list is custom; rubric startingFormation covers Becket.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Item 2 marked settled, "not losslessly". Item 3 left: it states its own answer and imports have exceptions a "settled" label would hide. Item 1 narrowed to duple contra sets.

## S12-6: `docs/design/figure-taxonomy.md`, line 4484

**Kind:** stale status · **Severity:** low

**The text said:** shoulder. ECD v2 has not shipped, so the v2 rebuild

**Evidence:** git show v1.0.0: ecdTaxonomyVersion = 2; the release shipped 2026-12-21. Written in the present tense, it now reads as permission to amend v2.

**Checked again by:** Version constants and rebuild markers at the release tags.

**Outcome:** Fixed in #3227. Parentheticals on the three flat statements; one sentence in the history introduction covers the entries that say "unreleased".

## S13-1: `docs/design/imports.md`, line 7

**Kind:** false now · **Severity:** low

**The text said:** This document is ~265 KB

**Evidence:** wc: 393,815 bytes, 5640 lines. Heading distances (awk on ^##): Author resolution 468 lines (index says 404), Sources 5106 (4577), CallersBox 242 (222), Caller's Companion 462 (433), ContraDB 77 (72), Pass-list 434 (428), Generic JSON 139 (117), spreadsheet 248 (235), Dance Organiser 311 (304), Shared parser 1775 (1612), Balance-a-wave 508 (380), Error handling 15 (16). Nine ### sections are not listed at all: lines 1737, 1896, 1967, 2047, 2115, 2166, 2214, 2251, 2292, although the index says to keep it current when a section is added.

**Checked again by:** A throwaway script that recounts the index: 0 wrong after the edits; the size figure was dropped.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Size dropped; counts recomputed; the nine rows plus five unlisted subsections of Author resolution added (31 rows, 0 wrong).

## S13-2: `docs/design/imports.md`, line 46

**Kind:** false now · **Severity:** medium

**The text said:** per-dance parse quality score (% structured vs unrecognized figures), side-by-side raw vs parsed.

**Evidence:** app/lib/src/screens/import_review_screen.dart `_buildRow`/`_qualityChip` (about 5795-5990): a row shows a count chip (arb `importReviewStructured`, '{structured}/{total} structured'), title, author, formation, source, issues and actions. No raw source text is shown beside the parse; `FigureDiffView` compares an existing dance with the incoming one, not raw with parsed. docs/dev/audits/2026-10-behavior/reports/INTAKE.md INTAKE-11 found the same claim false in the user guide and batch-plan.md:433 removed it there. The choice list also omits 'variation' (#686).

**Checked again by:** _buildRow, _buildMetadata, _qualityChip and _ActionKind in import_review_screen.dart.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Requirement kept with a dated As shipped note; variation added to the choices here, in the dedupe row and in the interactive-path bullet.

## S13-3: `docs/design/imports.md`, line 103

**Kind:** contradicts another document · **Severity:** medium

**The text said:** The **raw, unsplit** field is always retained verbatim in

**Evidence:** The same file, line 42, and the code agree the payload is in memory only: packages/compendium_core/lib/src/imports/raw_record.dart, and `provenance.raw_payload` was dropped at schema v21 (#781). Nothing keeps the unsplit author string after the import, so 'nothing is lost for re-import/diff' is untrue of a stored dance.

**Checked again by:** raw_record.dart, provenance.dart, schema v21 comments in tables.dart.

**Outcome:** Fixed in #3227.

## S13-4: `docs/design/imports.md`, line 181

**Kind:** contradicts another document · **Severity:** low

**The text said:** from normalized (never empty) title to the entries carrying it, built once at

**Evidence:** dedupe.dart: since #1976 the exact map is keyed by every `dedupeTitleKeys` key of an entry (as written, article fronted, date tail removed) and confidence needs one shared key, not `nTitle == eTitle` (lines 182-183). Line 168-172 and the stage table (line 45) describe the key overlap correctly.

**Checked again by:** DedupeIndex constructor and _byNormalizedTitle in dedupe.dart.

**Outcome:** Fixed in #3227.

## S13-5: `docs/design/imports.md`, line 201

**Kind:** contradicts another document · **Severity:** medium

**The text said:** - **Non-interactive path defaults to skip (Option 2, locked).**

**Evidence:** program_import_online_resolver.dart `_attemptSource` (about 330-395): a confident match with identical figures is skipped or reused, but one with differing figures is imported as a variation (#686); only figures that cannot be read decline. contradb_program_import.dart (about 200-207) does the same (audit Q-3, 2026-11-05). Lines 478-511 of this file say so. So 'a hard skip rather than importing a fresh dance' is no longer true for either caller.

**Checked again by:** _attemptSource in program_import_online_resolver.dart; _resolveDance in contradb_program_import.dart.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Locked decision text kept; dated As shipped note appended.

## S13-6: `docs/design/imports.md`, line 229

**Kind:** false now · **Severity:** low

**The text said:** take the first confident candidate (the maintainer, on #3135: "program

**Evidence:** app/lib/src/data/online_search.dart:708 `confidentIdenticalMatchId`, used by the ContraDB program import, checks every confident candidate for one with identical figures ('Every confident candidate, not just the first'). Only the variation target, and the title-list path (program_import_online_resolver.dart:335 `firstWhere((c) => c.confident)`), take the first.

**Checked again by:** confidentIdenticalMatchId in online_search.dart and its caller.

**Outcome:** Fixed in #3227.

## S13-7: `docs/design/imports.md`, line 253

**Kind:** stale status · **Severity:** medium

**The text said:** #686 will layer a richer resolution (a figure-diff "variation?" prompt) on

**Evidence:** #686 closed as done 2026-07-31 (gh api). Shipped: `DedupeResolutionKind.variation` in dedupe.dart, figure_diff.dart, `_buildVariationBlock` in import_review_screen.dart. Line 206 of this file already describes 'the #686 comparison'.

**Checked again by:** gh: 686 closed 2026-07-31; DedupeResolutionKind.variation.

**Outcome:** Fixed in #3227.

## S13-8: `docs/design/imports.md`, line 530

**Kind:** false now · **Severity:** low

**The text said:** matching against taxonomy `searchKeywords`, parameter extraction for the

**Evidence:** figure_parser.dart and callersbox_figure_dialect.dart never read `searchKeywords`; their recognizers are hand-written phrase and token matchers. In lib/src the field is used by search/filter_compiler.dart, dialect/canonicalize.dart and, in imports/, only figure_front_end_fan_out.dart:490 (spotting move names in leftover note text).

**Checked again by:** No searchKeywords use in either file; only fan-out, canonicalizers, search and glossary read it.

**Outcome:** Fixed in #3227.

## S13-9: `docs/design/imports.md`, line 553

**Kind:** false now · **Severity:** medium

**The text said:** Long-tail/complex notation (per-pass hey lists) falls to unrecognized figures

**Evidence:** Probe through CallersBoxAdapter: '(8) Hey 1/2 (WR;NL;MR;PL)' -> hey {length: half, pass1: role2s, shoulder: right, pass2: neighbors}. The hey pass-list decoder (`_hey`, `tcbPassPeople`) is described at lines 1420 and 1645. The sentence's 'target: >=80% ... in first release' is also past: 1.0.0 shipped 2026-12-21.

**Checked again by:** Probe: Hey 1/2 (WR;NL;MR;PL) reads; Hey (P6R;WL) and one with Ph1L stay custom.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Target sentence left: it is a design target, not a claim it was met.

## S13-10: `docs/design/imports.md`, line 732

**Kind:** false now · **Severity:** medium

**The text said:** emitted half-structured (e.g. `(12) Grand partner flutterwheel:`, whose

**Evidence:** Probe through CallersBoxAdapter: '(12) Grand partner flutterwheel:' over '(4) Women star right 1/2' and '(8) Partner star promenade 1/2 (WR)' -> sequence titled 'Grand partner flutterwheel' of star {who: role2s, hand: right, places: 2} and star_promenade. Both children structure since taxonomy v41 gave a star a `who` (#3022); the comment in test/imports/grand_right_and_left_flutterwheel_test.dart:557-563 says the same.

**Checked again by:** Test "ANY unstructurable child keeps the block whole-custom" pins the replacement example and says the old one structures since v41.

**Outcome:** Fixed in #3227.

## S13-11: `docs/design/imports.md`, line 1017

**Kind:** false now · **Severity:** medium

**The text said:** and on `undo` removed (restored ones tombstoned again) unless a dance,

**Evidence:** The rule 'tombstoned ones included' was superseded on 2026-10-30 by commit 97c94c691 (#2062, B8), after the maintainer's trash-policy decision of 2026-10-29 (option b). DifficultyLevelRepository.isInUse counts live dances only ('the trash does not protect what its records use'), and callers_companion_usr_import.dart `_removeUnusedLevel` says 'A dance in Recently deleted does not count as a use'; `hardDelete` tombstones, rather than erases, a level a trashed dance still names. The doc line dates from b67249543, 2026-10-29.

**Checked again by:** DifficultyLevelRepository.referenceCount and hardDelete; _removeUnusedLevel; storage.md records the maintainer decision.

**Outcome:** Fixed in #3227.

## S13-12: `docs/design/imports.md`, line 1156

**Kind:** stale status · **Severity:** low

**The text said:** with a warning; duplicate keys are grouped. (`Elements` is not ingested yet —

**Evidence:** #563 closed as completed 2026-07-30: the spike's recommendation in docs/research/callers-companion.md:192-197 is 'DEFER - close #563 as a decision, ship no' durable feature. `Elements` is still not read (`_ccTableNames`), but no work is pending.

**Checked again by:** _ccTableNames has no Elements; gh 563 closed; spike recommendation in callers-companion.md.

**Outcome:** Fixed in #3227. Says "recommended against", since the record is a spike recommendation.

## S13-13: `docs/design/imports.md`, line 1219

**Kind:** stale status · **Severity:** low

**The text said:** - Follow-ups: approximating dialect from `Elements`/button phrasing (#563).

**Evidence:** Same as above: #563 closed 2026-07-30, decided against; docs/research/callers-companion.md:192-197.

**Checked again by:** As S13-12.

**Outcome:** Fixed in #3227.

## S13-14: `docs/design/imports.md`, line 1546

**Kind:** false now · **Severity:** medium

**The text said:** | `turn` (amount) | — | stated |

**Evidence:** contraTaxonomy.moves['gate'].params.keys (probe) = [who, whom, pair, direction, travel, endFacing, beats]. taxonomy.dart:613 records the rename: 'gate': {'turn': 'travel', 'face': 'endFacing'} (v35, #1252). Line 1547's `face` slot and the 'so `face` stays `unspecified`' in line 1557 use the old name too.

**Checked again by:** Probe of contraTaxonomy gate params; _v35ParamRenames in taxonomy.dart.

**Outcome:** Fixed in #3227.

## S13-15: `docs/design/imports.md`, line 1788

**Kind:** stale status · **Severity:** low

**The text said:** with a group, #2809 is open for a balance's, and a star's or circle's has

**Evidence:** #2809 closed 2026-12-12 (gh api); taxonomy v41 gave `balance` a `formation` param (ring, star, diamond, facingStar, cloverleaf, longLines, custom), and `star` and `circle` a `who`. Behaviour is unchanged: probes '(4) In a wave of four, neighbor balance', '(4) In long lines, balance the ring', '(8) As couples, star left 1' and '(8) In lines of three, circle left 1' all stay custom.

**Checked again by:** _tcbFormationPrefix and its comment; probes: In a wave of four / In lines of three / As couples + balance stay custom, In long lines, balance and In a ring, balance read.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). The proposed text missed that whole-set prefixes do read.

## S14-1: `docs/design/imports.md`, line 3384

**Kind:** false now · **Severity:** medium

**The text said:** - `tcbFigureFrontEnd` registers **forty-five** pre-recognizers:

**Evidence:** packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart, tcbFigureFrontEnd.preRecognizers: a probe printing tcbFigureFrontEnd.preRecognizers.length gives 58. Missing from the doc's list: _tcbEitherOr, _tcbBalanceShapeGroups, _tcbModified, _tcbFormationPrefix, _tcbCentreWaveOfRole, _tcbTriangleRightLeftThrough, _tcbGrandChainTail, _tcbCoupleHeyForThree, _tcbPullByTurning, _tcbMadRobinAround, _tcbSliceQualifier, _balanceCustomShapeAnnotation, _mirrorSplitAnnotation. Count last edited by 75f0acb7b. The doc says the list is 'derived from the code rather than from memory'.

**Checked again by:** Probe: 58.

**Outcome:** Fixed in #3227. List and count replaced by a pointer; order reasoning is in the code comments.

## S14-2: `docs/design/imports.md`, line 3401

**Kind:** false now · **Severity:** medium

**The text said:** All but six are the

**Evidence:** FigureMatch.customFallback() is returned by eight registered pre-recognizers in packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart: the six the doc names plus _tcbEitherOr (line 3110, a `//` line it cannot read) and _mirrorSplitAnnotation (line 4585, a mirror annotation whose centre and split pairs are not inverse).

**Checked again by:** Every customFallback() site mapped to its function: eight entries.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). No count stated. The proposed five names were wrong: the 2026-12-08 five are _tcbDiagonalPrefix, _tcbNumberedCorner, _tcbGroupForwardAndBack, _tcbMoveUpOrDown, _tcbCouplePassThrough, which the paragraph itself goes on to describe; now "Five more".

## S14-3: `docs/design/imports.md`, line 3636

**Kind:** contradicts another document · **Severity:** low

**The text said:** as the five TCB ones listed above do,

**Evidence:** Contradicts line 3401 ('All but six') in the same section; the code has eight (see S14-2).

**Checked again by:** As S14-2.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). No count stated.

## S14-4: `docs/design/imports.md`, line 3377

**Kind:** dead reference · **Severity:** low

**The text said:** `_squareThroughPassList` or `_sideRunAnnotation`, whose runs only *add* params.

**Evidence:** No symbol _sideRunAnnotation in the repository; it is _decodeSideRunAnnotation (packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart:6499), as line 3401 itself spells it.

**Checked again by:** grep: only _decodeSideRunAnnotation exists.

**Outcome:** Fixed in #3227.

## S14-5: `docs/design/imports.md`, line 3378

**Kind:** false now · **Severity:** low

**The text said:** still imports as a `square_through`; only the

**Evidence:** Probe through parseFigureLines with tcbFigureFrontEnd: `Square through 2 (Ph1R;Ph2L)` gives square_through{places: 2} with note `Ph1R;Ph2L`. The detail is kept as the note, not dropped (typed entry and Re-check too).

**Checked again by:** Probe: note Ph1R;Ph2L kept.

**Outcome:** Fixed in #3227.

## S14-6: `docs/design/imports.md`, line 3325

**Kind:** false now · **Severity:** medium

**The text said:** Sides are never themselves containers: this importer-specific path emits

**Evidence:** parseMeanwhileSide (packages/compendium_core/lib/src/imports/while_container.dart:80-110) returns tcbNamedModifier, a `while` modifier container, for a Caller's Box side. Probe: `Women swing || Slice right; men give-and-take neighbor N2` imports as meanwhile[swing, modifier[slice, give_and_take]]. Lines 1998-1999 of this document describe that reading.

**Checked again by:** parseMeanwhileSide, tcbNamedModifier, withBorrowedSides; probe.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). A second exception found: a borrowed side may be one container (withBorrowedSides).

## S14-7: `docs/design/imports.md`, line 3312

**Kind:** contradicts another document · **Severity:** low

**The text said:** build a `meanwhile` container from the two sides.

**Evidence:** parseContraDbFigureLine (packages/compendium_core/lib/src/imports/contradb_figure_dialect.dart) returns whileModifierContainer(...) ?? Figure.meanwhile(...). Probe: ContraDB `long lines forward while ladles roll away neighbors` gives a `modifier` container. Lines 3336-3341 already say so for the re-parse.

**Checked again by:** whileModifierContainer; probe gives a modifier.

**Outcome:** Fixed in #3227.

## S14-8: `docs/design/imports.md`, line 3773

**Kind:** false now · **Severity:** medium

**The text said:** Every free-text source routed through `parseFigureLine`

**Evidence:** True of the imports, not of typed entry or Re-check, which also go through parseFigureLine. Probe: `Star left 1 & 1/8`, `Neighbor allemande left 7/8` and `Circle left 2/3` round with the amount as note on import, but parseFreeTextFigureEntry and reparseImportGapFigures leave all three custom: the leftover rule (#1971; _noteIsLeftover, figure_front_end_fan_out.dart) rejects a note that holds a turn amount, which is the note the rounding writes. Line 1882-1884 states the leftover rule but not this effect. (The comment on _leavesAmountUnread in the same file calls the rounded note legitimate.)

**Checked again by:** Probes: import, fan-out and CC keep the rounded reading; typed entry and Re-check stay custom. demoteNoteTails call sites.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Also applies to Dance Organiser (uses parseFreeTextFigureEntry) and CC comma pieces, so "the importers" was too broad.

## S14-9: `docs/design/imports.md`, line 3676

**Kind:** stale status · **Severity:** low

**The text said:** - All four free-text adapters (CallersBox, ContraDB-HTML, CC-text, CC-`.USR`)

**Evidence:** The spreadsheet import (and the text/Markdown one through it) and the Dance Organiser import also read free-text figures with this parser: packages/compendium_core/lib/src/imports/csv_adapter.dart and dance_organiser_adapter.dart (_readInstructions calls parseFreeTextFigureEntry), as sections 6-8 of this document say.

**Checked again by:** csv_adapter.dart and dance_organiser_adapter.dart parse calls.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). Limited to a contra dance's lines, since English dances use the ECD grammar.

## S14-10: `docs/design/imports.md`, line 3667

**Kind:** false now · **Severity:** low

**The text said:** Roughly 28 `verbatim` uses survive

**Evidence:** `grep -rin verbatim --include=*.dart --include=*.md . | grep -v CHANGELOG` gives 548 lines, 80 of them in the core's imports/*.dart. `git grep -ci verbatim a768bff8b -- '*.dart'`, the commit that added the sentence, already gives 275 lines, so its scope is unknown.

**Checked again by:** grep count.

**Outcome:** Fixed in #3227.

## S14-11: `docs/design/imports.md`, line 3669

**Kind:** dead reference · **Severity:** low

**The text said:** `figure_parser.dart`'s

**Evidence:** The quoted sentence ('P6+ and P-n … decline the whole line to custom') and its map are now in packages/compendium_core/lib/src/taxonomy/dance_vocabulary.dart:48-50; figure_parser.dart no longer has it (grep).

**Checked again by:** dance_vocabulary.dart holds the sentence.

**Outcome:** Fixed in #3227.

## S14-12: `docs/design/imports.md`, line 2306

**Kind:** false now · **Severity:** low

**The text said:** formation, `trailBuddies` in a four- or three-face-four dance and

**Evidence:** taxonomy/dance_formation_context.dart, fourFaceFourShapes = {fourFaceFour, threeFaceThree}. There is no three-face-four shape.

**Checked again by:** fourFaceFourShapes in dance_formation_context.dart.

**Outcome:** Fixed in #3227. Both instances, and the O wording beside the first.

## S14-13: `docs/design/imports.md`, line 2497

**Kind:** false now · **Severity:** low

**The text said:** Unknown metadata is tolerated, but unsupported schema majors, minimum-reader

**Evidence:** app/lib/src/published_collections/published_collection_manifest.dart:195: a manifest whose minor is above supportedSchemaMinor (0) throws with requiresNewerApp. A collection author who reads this would expect a minor bump to be safe for older clients.

**Checked again by:** PublishedCollectionManifest.parse.

**Outcome:** Fixed in #3227.

## S14-14: `docs/design/imports.md`, line 3014

**Kind:** false now · **Severity:** low

**The text said:** the shapes Dance Organiser names (duple, triple, Becket, Sicilian circle, circle mixer, a square, "N couples", longways)

**Evidence:** _contraFormationOf in packages/compendium_core/lib/src/imports/dance_organiser_adapter.dart also maps `4 facing 4`, `3 facing 3` and `Scatter mixer`, and danceOrganiserFormationOf a plain `Circle` in an English or square dance. By the doc's 'anything else … an `other` formation' these would be `other`.

**Checked again by:** _contraFormationOf and a probe of danceOrganiserFormationOf for each form.

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). A plain Circle is read only in a square dance; in an English one it becomes other.

## S14-15: `docs/design/imports.md`, line 3172

**Kind:** false now · **Severity:** low

**The text said:** Past a programme bound the rest is left out

**Evidence:** packages/compendium_core/lib/src/imports/dance_organiser_programs.dart: only maxItems and maxTextLength set complete=false. A field (a note, say) over maxFieldLength (5,000) is cut in _item's clean() with no issue raised, so no `dance_organiser_programme_incomplete` note appears.

**Checked again by:** parse and clean() in dance_organiser_programs.dart.

**Outcome:** Fixed in #3227.

## S15-1: `docs/design/imports.md`, line 4062

**Kind:** contradicts another document · **Severity:** medium

**The text said:** **"arky"** (7 lines — reversed roles, unmodeled, and dropping the word would lose real choreography)

**Evidence:** Probe through CallersBoxAdapter: `(4) Partner arky courtesy turn` => courtesy_turn{who: partners} with note `role2 on the left, role1 on the right`, not custom. packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart `_tcbArky` (~line 3849, a tcbFigureFrontEnd pre-recognizer). The doc's own earlier paragraph (~line 3503) says `_tcbArky` reads it (maintainer, 2026-12-10); the code agrees with that one. (The shared grammar alone still leaves it custom.)

**Checked again by:** Probe through CallersBoxAdapter and the shared grammar.

**Outcome:** Fixed in #3227.

## S15-2: `docs/design/imports.md`, line 4066

**Kind:** false now · **Severity:** medium

**The text said:** `P1/P2/P4 partner`, `next corner`, `bottom couple`; `opposite neighbor` and `fives` map since taxonomy v41

**Evidence:** Probe through CallersBoxAdapter: `P1 partner courtesy turn` => who partners; `P2 partner courtesy turn` => who nextPartners; `P4 partner courtesy turn` => who fourthPartners, all structured. packages/compendium_core/lib/src/taxonomy/dance_vocabulary.dart dancerWords p1..p5 (taxonomy v24, #732). `phantom partner`, `next corner`, `bottom couple` do stay custom.

**Checked again by:** Probes of P1 to P5, phantom partner, next corner, bottom couple.

**Outcome:** Fixed in #3227.

## S15-3: `docs/design/imports.md`, line 4471

**Kind:** stale status · **Severity:** medium

**The text said:** **Out (→ custom for now, tracked on #295):** cast off, ECD figures outside the contra taxonomy,

**Evidence:** Issue #295 closed 2026-08-02, so nothing is tracked there. Cast off is read since taxonomy v40 (#770, closed 2026-11-19): probe `Ones cast off` => cast{who: ones, direction: down, places: 1}, and this section's own 'Cast (taxonomy v40, #770)' paragraph describes it. ECD figures: a line the contra grammar leaves unread is re-read with the English grammar and borrowed (ADR-010 4.4): probe `ones set to N2` in a contra dance => ecd_set{who:[ones], whom: nextNeighbors}.

**Checked again by:** gh 295 and 770 closed; probes: Ones cast off, ones set to N2.

**Outcome:** Fixed in #3227.

## S15-4: `docs/design/imports.md`, line 3919

**Kind:** false now · **Severity:** medium

**The text said:** qualifiers now populate `promenade.turn` instead of causing the complete

**Evidence:** Probe: `Promenade clockwise around major set` => promenade{direction: clockwise}. packages/compendium_core/lib/src/taxonomy/contra_taxonomy.dart 'promenade' has params who/where/singleFile/destination/direction/beats and no `turn`; taxonomy v35 (#1104, #1198) renamed the keys. The same section at line 3855 already says `promenade{singleFile, where: along, direction, destination}`.

**Checked again by:** Probe of params on each move; _v35ParamRenames.

**Outcome:** Fixed in #3227. All five places.

## S15-5: `docs/design/imports.md`, line 4156

**Kind:** dead reference · **Severity:** low

**The text said:** `_sideRunAnnotation` closes that

**Evidence:** No symbol `_sideRunAnnotation` in the code: it is `_decodeSideRunAnnotation` (packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart, last entry of tcbFigureFrontEnd.preRecognizers), renamed in 1888a5695 (#1089).

**Checked again by:** As S14-4.

**Outcome:** Fixed in #3227.

## S15-6: `docs/design/imports.md`, line 4317

**Kind:** false now · **Severity:** medium

**The text said:** A hand the move has no slot for (a swing) is dropped, as Fold 1 drops it.

**Evidence:** Probes: Caller's Companion `(8) Partner L-hand balance, swing` => swing{prefix: balance} with note `left hand`; Caller's Box `Partner balance (LH)` / `Partner swing` => swing with note `left hand`. packages/compendium_core/lib/src/imports/callersbox_adapter.dart `balanceHandNote` (~4319: 'keeps a balance's stated hand when the move it folds into cannot hold it ... Shared with Caller's Companion's comma split', #2810) and `_foldBalanceIntoMove`.

**Checked again by:** balanceHandNote; probes through CC and Caller's Box.

**Outcome:** Fixed in #3227.

## S15-7: `docs/design/imports.md`, line 4460

**Kind:** false now · **Severity:** low

**The text said:** *Stays verbatim (never approximated):* an unmapped people code (1 corpus line, a `c` square-corner prefix)

**Evidence:** Square-corner codes map since taxonomy v38 (`tcbPassPeople` c1/c2/c3 in packages/compendium_core/lib/src/imports/callersbox_figure_dialect.dart). Probe: `Neighbor star promenade 1/2 (c1R)` => star_promenade{center: firstCorners, centerHand: right}, no note. The one corpus line's exact code is not in the repo, so whether that line itself now reads was not checked.

**Checked again by:** tcbPassPeople c1 to c3; probe (c1R).

**Outcome:** Fixed in #3227.

## S15-8: `docs/design/imports.md`, line 5335

**Kind:** contradicts another document · **Severity:** medium

**The text said:** people codes with no taxonomy slot (`C2`, `1CC` and `2CC`,

**Evidence:** Probe through CallersBoxAdapter: `(4) Balance wave of four (C2R,WL)` => form_short_waves{sides: opposites, center: role2s, centerHand: left, balance: true}. tcbPassPeople maps c2 -> opposites (v38). Line 3868 of the same file says so ('since taxonomy v38 a square corner decodes, so `(C2R,WL)` folds with `opposites`'). `(NR,1CCL)` and `TB` without a formation do stay custom.

**Checked again by:** Probe: (C2R,WL) reads; (NR,1CCL), TB without a formation and ? stay custom.

**Outcome:** Fixed in #3227.

## S15-9: `docs/design/imports.md`, line 5228

**Kind:** false now · **Severity:** low

**The text said:** `form_long_waves{balance, whom: <pair>, hand: <H>, who: <role>}`

**Evidence:** The param is `whomHand`: probe `Balance long wave (NR, women face in)` => form_long_waves{who: role2s, whom: neighbors, whomHand: right, balance: true}. contra_taxonomy.dart form_long_waves; renamed at v35. The table's own row for `(1<H>)` four lines below uses `whomHand`.

**Checked again by:** Probe: whomHand.

**Outcome:** Fixed in #3227.

## S15-10: `docs/design/imports.md`, line 5460

**Kind:** false now · **Severity:** medium

**The text said:** (1R)), nor into a wave whose stated sides or facing it contradicts: it stays text, as before.

**Evidence:** The paragraph's two own examples become figures. Probes: `(4) Form long wave in center` / `(4) Balance long wave (twos face in)` => form_a_long_wave + form_long_waves{who: twos, balance: true}; `(4) Pass the ocean` / `(4) Balance long wave (1R)` => pass_the_ocean + form_long_waves{whom: ones, whomHand: right, who: unspecified, balance: true}. Not folded, but promoted (`_promoteBalanceWaveLines`). packages/compendium_core/test/imports/callersbox_wave_balance_codes_test.dart:128 says the balance 'keeps its own line (read as its own figure, or text)'. A facing contradicting a preceding form_long_waves does stay text (probed); `Form wave of four with N` / `Balance wave of four (SRNL,1R)` is also promoted.

**Checked again by:** Probes: both examples promoted; long-wave balances that disagree with form_long_waves stay text; a disagreeing wave of four after pass the ocean is promoted.

**Outcome:** Fixed in #3227.

## S15-11: `docs/design/imports.md`, line 7

**Kind:** false now · **Severity:** low

**The text said:** > **Section index.** This document is ~265 KB

**Evidence:** wc -c: 393,815 bytes (~385 KB). Index sizes for the sections in this range are stale too: 'Shared free-text figure parser - 1612 lines' is 1,775 (3343-5117) and 'Balance-a-wave lines - 380 lines' is 508 (5118-5625). No tool in tools/ mentions the section-index marker.

**Checked again by:** As S13-1.

**Outcome:** Fixed in #3227.

## S16-1: `docs/design/search.md`, line 195

**Kind:** false now · **Severity:** medium

**The text said:** The parameters with no ContraDB counterpart, pinned by

**Evidence:** packages/compendium_core/test/imports/contradb_advanced_params_test.dart:155 'the params left out are exactly the documented ones' pins an exact map; the doc's list omits allemande.center, balance.formation/formationText, balance_the_ring.formation/formationText/hand/who, circle.who, contra_corners.fraction, do_si_do.center, figure_8.amount/double, long_lines.formation/formationText, mad_robin.center, pass_by.center/passType/where, pass_through.center/passType/who, petronella.direction/places/twoPerson/who, poussette.amount, pull_by.center, rory_o_more.twoPlaces, see_saw.center, shoulder_round.center, star.who, star_promenade.who.

**Checked again by:** Read taxonomy parameters and the test that pins them and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-2: `docs/design/search.md`, line 382

**Kind:** false now · **Severity:** medium

**The text said:** | `AuthorFilter(cid)` | `id IN (SELECT dance_id FROM dance_authors WHERE choreographer_id = ?)` |

**Evidence:** packages/compendium_core/lib/src/search/filter_compiler.dart:468-505 AuthorFilter joins choreographers with c.deleted_at IS NULL, SourceFilter has ps.deleted_at IS NULL, SourceIdFilter joins published_sources with ps.deleted_at IS NULL; _level (:1169-1191) compiles eq to `level_id IN (SELECT id FROM difficulty_levels WHERE id = ? AND deleted_at IS NULL)` and filters deleted_at on both sides of lte/gte. The doc's own line 436 says the custom-field guard matches 'the author, source, tag and level leaves above', which the table does not show.

**Checked again by:** Read AuthorFilter SQL in filter_compiler.dart (joins choreographers) and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-3: `docs/design/search.md`, line 463

**Kind:** false now · **Severity:** medium

**The text said:** A figure leaf compiles to an `EXISTS` over the dance's `dance_figures` rows:

**Evidence:** packages/compendium_core/lib/src/search/filter_compiler.dart:1201-1207 _figureIn emits `id IN (SELECT f.dance_id FROM dance_figures f WHERE ...)` (`id NOT IN` for FigureNot), and _then (:1209-1241) emits `id IN (SELECT a.dance_id FROM dance_figures a JOIN dance_figures b ON a.dance_id = b.dance_id ...)`. Neither contains EXISTS or a `= dances.id` correlation. The comment above _figureIn (:1192-1200) calls it 'the index-driven equivalent of the design's correlated `EXISTS`', chosen because a correlated EXISTS cannot use the (move, section) index. The doc's own FigureNot case (:511-516) already shows the `id NOT IN` form.

**Checked again by:** Read figure leaves compile to id IN subqueries and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-4: `docs/design/search.md`, line 642

**Kind:** false now · **Severity:** low

**The text said:** DESC (recently added / edited, each with a title COLLATE NOCASE tiebreak,

**Evidence:** packages/compendium_core/lib/src/search/filter_compiler.dart:435-450 _orderBy also orders `composedOn` ('composed_on IS NULL, composed_on, title') and `rating` ('rating IS NULL, rating, title') in SQL; the paragraph claims to list 'every SQL-expressible sort' and omits both, though line 1442 of the same doc names SearchSort.composedOn.

**Checked again by:** Read _orderBy in filter_compiler.dart.

**Outcome:** Fixed in #3206.

## S16-5: `docs/design/search.md`, line 291

**Kind:** false now · **Severity:** low

**The text said:** CalledFilter(bool called, {String? callerFilter, bool performedOnly = false,

**Evidence:** packages/compendium_core/lib/src/search/filter.dart:308 CalledFilter also takes `CallingHistoryTracking tracking = CallingHistoryTracking.defaults`; the AST listing omits it, though line 397 describes its effect.

**Checked again by:** Read CalledFilter constructor and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-6: `docs/design/search.md`, line 276

**Kind:** false now · **Severity:** low

**The text said:** FullTextFilter(String query, [FullTextScope scope = omni])

**Evidence:** filter.dart:66 `const FullTextFilter(this.query, {this.scope = FullTextScope.omni})`: scope is a named parameter, not an optional positional one.

**Checked again by:** Read FullTextFilter constructor and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-7: `docs/design/search.md`, line 381

**Kind:** false now · **Severity:** low

**The text said:** | `FullTextFilter(q)` | `id IN (SELECT dance_id FROM dance_fts WHERE dance_fts MATCH ?)` |

**Evidence:** packages/compendium_core/lib/src/search/filter_compiler.dart:612-640 _compileFullText splits the query into words and ANDs one predicate per word, each choosing `dance_fts` (1-2 characters) or `dance_substring_fts` (3+), with extra branches for meter, key, titles and interpreters. The single MATCH shown is no longer what any longer word compiles to; later sections of the same doc describe the real form.

**Checked again by:** Read full-text compile, one predicate per word over dance_fts or dance_substring_fts and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-8: `docs/design/search.md`, line 449

**Kind:** false now · **Severity:** low

**The text said:** | `contains` | `v.value_text LIKE '%' || ? || '%'` |

**Evidence:** packages/compendium_core/lib/src/search/filter_compiler.dart:1130-1131 binds escapeLikePattern(value) and emits `v.value_text LIKE '%' || ? || '%' ESCAPE '\'`; the row omits the escaping that the SourceFilter and TunesFilter rows do show.

**Checked again by:** Read custom-field contains SQL and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-9: `docs/design/search.md`, line 1421

**Kind:** contradicts another document · **Severity:** low

**The text said:** The choice is session state, like every facet selection; nothing persists it.

**Evidence:** A saved search persists it: search.md:1035 and :1045 say `tagsMatchAll` is stored, and SavedSearchSpec encodes the facets with it (packages/compendium_core/lib/src/search/saved_search.dart). The code agrees with lines 1035/1045.

**Checked again by:** Read the facet search state and what is persisted and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-10: `docs/design/search.md`, line 1045

**Kind:** false now · **Severity:** low

**The text said:** `tagsMatchAll` and the sort **direction** are stored, though the panel does not persist them on its own

**Evidence:** True of tagsMatchAll, false of the direction: app/lib/src/screens/dance_list_screen.dart _persistLastUsedSort (~:953) writes kLastUsedCollectionSortDirectionKey each time the Collection's sort is changed, and app/lib/src/search/collection_opening_sort.dart:38-40 reads it back.

**Checked again by:** Read what the saved search and the panel store and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-11: `docs/design/search.md`, line 1370

**Kind:** false now · **Severity:** medium

**The text said:** lives beside the storage tests; runs on the same CI matrix as [ci.yml]

**Evidence:** The harness is packages/compendium_core/benchmark/search_benchmark.dart, not beside the storage tests. It runs in .github/workflows/_checks.yml:546-548 ('Benchmark compendium_core search (20k dances)') in a job on ubuntu-latest only (:524); ci.yml's only matrix is the Build job (:184), which does not run it. The fail threshold is `failMedianMs = 50.0` (search_benchmark.dart:30), exactly the target, so line 1367-1369's 'fail threshold set with margin, e.g. alert well before 50 ms' is not what was built.

**Checked again by:** Read _checks.yml core-tests on ubuntu-latest runs the benchmark; failMedianMs is 50.0 and compared it with the text.

**Outcome:** Fixed in #3206.

## S16-12: `docs/design/search.md`, line 895

**Kind:** asserts behaviour that cannot be checked · **Severity:** medium

**The text said:** All fields `swing` took 3.1 ms before the accent folding and 8.9 ms with it.

**Evidence:** The benchmark's `swing` query matches no dance, so the figures do not time a search that finds anything. search_benchmark.dart's _seed fills `dance_fts` only (:368) and never `dance_substring_fts`, which every word of three or more characters reads; and it never sets `dance_figures.group_idx` (:353), so all figures are one group and its `Then` query cannot match either. I ran a copy with 500 dances that printed hit counts: swing 0 (both sorts), do-si-do 0, rock-'n'-roll 0, Then 0; accented `mineur` 25, figure leaf 30; it still printed 'Benchmark passed'.

**Checked again by:** By reading: _seed in search_benchmark.dart never fills dance_substring_fts or sets dance_figures.group_idx, while words of three or more characters read only the trigram table and Then compares groups. My attempt to rerun with hit counts failed (missing native sqlite asset), so the zero counts are the finder's run.

**Outcome:** Put to the maintainer: whether to fix the search benchmark's test data and measure again. A caveat was added to `search.md`. The hit counts come from one run of a copy of the benchmark that prints them; the second check was by reading only. Answered on 22 December 2026: question 35 in [maintainer-decisions.md](maintainer-decisions.md).

## S16-13: `docs/design/suggestions.md`, line 226

**Kind:** false now · **Severity:** low

**The text said:** The order there is pinned against the #2343 scorer (`suggestions_end_regression_test.dart`, printed before #2344 changed anything).

**Evidence:** packages/compendium_core/test/analysis/suggestions_end_regression_test.dart:15-18: 'Reprinted once since, on purpose, when formation balance moved to typical contra shares ... only formation reasons, and the scores and places they move, changed.' The pin is no longer the #2343 scorer's output.

**Checked again by:** suggestions_end_regression_test.dart and its history.

**Outcome:** Fixed in #3206.

## S16-14: `docs/design/suggestions.md`, line 115

**Kind:** false now · **Severity:** low

**The text said:** - **Variety** builds the candidate's matrix row with `buildMatrixRow` (the same

**Evidence:** packages/compendium_core/lib/src/analysis/suggestions.dart:826 calls buildMatrixRowFromFigures; buildMatrixRow (program_matrix.dart:1048) takes a whole Dance, which the scorer never holds, and has no caller in the lib folders. The scorer also calls ProgramMatrix.collidingNeighborRowIndices (:848), not isCollisionOnMove, which is a wrapper over it.

**Checked again by:** The scorer calls buildMatrixRowFromFigures and collidingNeighborRowIndices.

**Outcome:** Fixed in #3206.

## S16-15: `docs/design/suggestions.md`, line 38

**Kind:** false now · **Severity:** low

**The text said:** the builder's pickers never open in it, and it lasts until another sort is chosen or the picker closes.

**Evidence:** In the builder's picker, loading a saved search from the search field's dropdown also ends Suggested: collection_picker.dart _applyMenuState (:1372) -> _applyPanelState (:535) -> _leaveSuggested() (:563), and with openSuggested false nothing restores it. Turning Suggestions off ends it too (:639).

**Checked again by:** Picker sort state: loading a saved search or turning Suggestions off also ends it.

**Outcome:** Fixed in #3206.

## S16-16: `docs/design/callersbox-snapshot.md`, line 3

**Kind:** dead reference · **Severity:** low

**The text said:** see ROADMAP 6.2/6.3

**Evidence:** docs/ROADMAP.md has no item 6.2, 6.3 or 1.13; all are in docs/ROADMAP-archive.md (:40, :390, :391), where 6.2/6.3 are struck through as Cut.

**Checked again by:** The items are in docs/ROADMAP-archive.md, not ROADMAP.md.

**Outcome:** Fixed in #3206.

## S17-1: `docs/design/tags-and-people.md`, line 33

**Kind:** stale status · **Severity:** medium

**The text said:** **Out of scope.** D-11 is still open, so nothing here places a Save or New

**Evidence:** D-11 (Save, New, record name placement) was settled and shipped: docs/design/ux.md:722 'Where Save, New and the record's name go (maintainer decision D-11 of the October 2026 UX audit...)'; docs/dev/audits/2026-10-behavior/closeout-2026-11-06.md:26 lists #2132 as 'the Save, New and record-name rule written into ux.md (UX6-2, D-11)'; #2132 closed 2026-11-06.

**Checked again by:** D-11 is answered in maintainer-decisions-2026-10-30.md and its rule is in ux.md; same claim fixed in all four notes.

**Outcome:** Fixed in #3206.

## S17-2: `docs/design/tags-and-people.md`, line 44

**Kind:** false now · **Severity:** medium

**The text said:** | Rename in the app | nowhere |

**Evidence:** The table is headed 'How it works today' and its author cells/GC row were updated for T3/T4, but the rest still describes the tree before T2/T3. Now: tags rename, merge, delete in app/lib/src/screens/tag_manager_screen.dart `_actionsFor`, `_rename`, `_mergeInto`, `_delete`; authors and sources rename, merge and delete-when-unused in app/lib/src/screens/reference_manager_screen.dart (`showLibraryRenameDialog`, `showLibraryMergePicker`) and core `ReferenceEditRepository.rename/merge/deleteTag/deleteUnused`. So the Rename row (tags 'nowhere'), Delete row (line 45: 'only an Undo of batch tagging...', authors and sources 'nowhere') and Merge row (line 46: 'only the sync review queue', sources 'nowhere') are all false.

**Checked again by:** Tags, Authors and Sources managers offer rename, delete and merge.

**Outcome:** Fixed in #3206.

## S17-3: `docs/design/tags-and-people.md`, line 43

**Kind:** false now · **Severity:** medium

**The text said:** | Join | `dance_tags` (`DanceTags`) | `dance_authors`, ordered (`DanceAuthors`) |

**Evidence:** Since #2251 (2026-11-19) a choreographer is cited through two joins: `dance_authors` and `dance_interpreters`. `rewriteLocalReferences` (packages/compendium_core/lib/src/storage/reference_rewrite.dart, choreographer case) moves both; `ReferenceEditRepository._joinColumns` returns both for `ReferenceKind.author`; `ChoreographerRepository.delete` counts both; `_garbageCollectOrphanedRefs` tests both. The note never mentions interpreter credits.

**Checked again by:** DanceInterpreters table exists (#2251) and merge re-points it.

**Outcome:** Fixed in #3206.

## S17-4: `docs/design/tags-and-people.md`, line 112

**Kind:** dead reference · **Severity:** low

**The text said:** throw `DuplicateNaturalKeyError` (`raiseExistenceAbove` in `existence.dart`).

**Evidence:** `raiseExistenceAbove` (existence.dart) only advances `existence_at` past a held tombstone; it neither checks names nor throws DuplicateNaturalKeyError. The rename-onto-a-tombstone refusal is raised by `resolveNaturalKeyCollision` (called from `TagRepository._write` for `collidingEdit`) and documented in `adoptTombstonedNaturalKey`'s 'Adoption applies to creation, never to a rename'. Likely a wrong symbol chosen when line numbers were converted (#2751).

**Checked again by:** resolveNaturalKeyCollision in duplicate_natural_key.dart throws; raiseExistenceAbove only stamps.

**Outcome:** Fixed in #3206.

## S17-5: `docs/design/tags-and-people.md`, line 445

**Kind:** false now · **Severity:** low

**The text said:** No UI deletes an in-use tag today, so nothing depends on the current behaviour yet.

**Evidence:** The Tags manager deletes in-use tags: tag_manager_screen.dart `_delete` -> tag_edits.dart `deleteTag` -> `ReferenceEditRepository.deleteTag`, which strips the joins; the snack is 'Deleted "{name}" from {count} dances' (tagManagerDeletedSnack).

**Checked again by:** tag_manager_screen.dart deletes an in-use tag.

**Outcome:** Fixed in #3206.

## S17-6: `docs/design/tags-and-people.md`, line 497

**Kind:** false now · **Severity:** low

**The text said:** **Rename** in the details dialog stops refusing a taken name. Today a collision shows `danceEditorChoreographerDuplicate` and saves nothing

**Evidence:** T3 built the merge offer: `editAuthorDetails` (app/lib/src/widgets/author_details_flow.dart) looks up live holders with `nameMatches` and calls `offerAuthorMerge`. `danceEditorChoreographerDuplicate` is now only a safety net in `_editChoreographer` ('A net: ... reached only if `upsert` raises it some other way'). Contradicts line 44 of the same note.

**Checked again by:** author_details_flow.dart offers the merge dialog on a taken name.

**Outcome:** Fixed in #3206.

## S17-7: `docs/design/tags-and-people.md`, line 804

**Kind:** stale status · **Severity:** medium

**The text said:** A step-1 collision can still arise on a peer that holds the loser's deletion pending. That is the open risk described under [Merge] (#merge).

**Evidence:** The risk is closed. The same note's 'What T1 found' (lines 392-404) and sync-spec.md §6.6 'User merges' rule 6 say step 1 waits, without queueing, while the holder is leaving the name; pinned by app/test/sync/sync_user_merge_two_device_test.dart (e.g. 'Undo of a merge reaches a peer that held the deletion', 'a rename onto a name a tombstone holds reaches a peer still holding ...').

**Checked again by:** sync-spec 6.6 "User merges" rule 6 and the T1 result in the same note.

**Outcome:** Fixed in #3206.

## S17-8: `docs/design/tags-and-people.md`, line 900

**Kind:** false now · **Severity:** low

**The text said:** `TagRepository`, `ChoreographerRepository` and `PublishedSourceRepository` gain `rename`, `mergeInto` and an in-use-aware `delete` (tags only), each returning an undo token, plus the matching `undo`.

**Evidence:** T1 is marked built, but the shape is not what was built: one class, `ReferenceEditRepository` (packages/compendium_core/lib/src/storage/repositories/reference_edit_repository.dart), has `rename`, `merge`, `deleteTag`, `deleteUnused`, `undo`; its doc comment says 'One class for the three kinds, not three copies in their repositories'. No `mergeInto` exists in the tree. Unlike T2/T3, the note has no line saying T1 departed from its scope.

**Checked again by:** ReferenceEditRepository has rename, merge, deleteTag, deleteUnused and undo.

**Outcome:** Fixed in #3206.

## S17-9: `docs/design/history-filters.md`, line 397

**Kind:** false now · **Severity:** medium

**The text said:** - The `CollectionPicker` mount in `settings/defaults_section.dart` has no program and passes nothing.

**Evidence:** `grep -rn 'CollectionPicker(' app/lib/src` finds no mount in defaults_section.dart; the settings mount is app/lib/src/screens/settings/program_templates_screen.dart:1131 (moved by #2398, 2026-11-23).

**Checked again by:** CollectionPicker mount is in program_templates_screen.dart since #2398.

**Outcome:** Fixed in #3206.

## S17-10: `docs/design/history-filters.md`, line 399

**Kind:** stale status · **Severity:** medium

**The text said:** (#2022) and U7 (#2033) have merged; F11 (#2040) is open.

**Evidence:** `gh api .../pulls/2040 --jq .merged_at` = 2026-10-30T02:17:23Z. H3 is the one unbuilt branch, so a reader is told it is still blocked when F10, F11 and U7 have all merged.

**Checked again by:** GitHub shows #2022, #2033 and #2040 merged; H3 itself is unbuilt (no lastCalled tile field).

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). The dated snapshot line in the same note was left.

## S17-11: `docs/design/history-filters.md`, line 408

**Kind:** false now · **Severity:** medium

**The text said:** A dance whose only counted calls have neither an event date nor a performed stamp shows **undated** instead of a date.

**Evidence:** The chip is specified to use the recency scope's date, and the 2026-11-05 amendment (lines 261-272) changed which slots have one. `CallingHistoryTracking.recencyRequireEventDate` defaults to true and `callingHistoryRecencyDateSql` returns NULL for any slot in an undated program, performed or not; with the setting off, `updated_at` is used, so no such slot is undated. H3 is unbuilt, so this is the spec its builder would follow.

**Checked again by:** Recency-date rule with Recency only counts dated programs (default on). The same drift in the sort paragraph was fixed.

**Outcome:** Fixed in #3206.

## S17-12: `docs/design/history-filters.md`, line 91

**Kind:** false now · **Severity:** low

**The text said:** **the performed rule:** `performed_at IS NOT NULL`. It has no shared helper and is written inline in `filter_compiler.dart`, `program_repository.dart` and `dance_repository.dart`;

**Evidence:** `callingHistoryCountedSlotClause` (calling_history_scope.dart) now composes the performed, alternate, event-date and caller rules; used by ProgramRepository (program_repository.dart:1829) and RepertoireRepository (repertoire_repository.dart:287, 326). Inline copies do remain: filter_compiler.dart:205, program_repository.dart:2002 (called venues), dance_repository.dart:4574 (Last-called sort).

**Checked again by:** callingHistoryCountedSlotClause applies the rule; three places still write it inline.

**Outcome:** Fixed in #3206.

## S17-13: `docs/design/history-filters.md`, line 315

**Kind:** false now · **Severity:** low

**The text said:** Today no test compares `callingHistoryDisplayDate` with either of the others. H1 adds a lockstep test

**Evidence:** H1 is built and the test exists: app/test/screens/calling_history_section_test.dart:1182 'callingHistoryDisplayDate picks the same date as effectiveDate, for every combination of dates'.

**Checked again by:** The lockstep test is in calling_history_section_test.dart.

**Outcome:** Fixed in #3206.

## S17-14: `docs/design/history-filters.md`, line 191

**Kind:** false now · **Severity:** low

**The text said:** (since then the same setup also registers `cc_fold`, which an All fields or Author search calls; see [search.md] (search.md))

**Evidence:** filter_compiler.dart: `_alternateTitleMatch` ('The Title scope and All fields both read it') and `_musicValueMatch` (the Meter and Key filters) also call `searchFoldSqlFunction`; database_setup.dart's comment says 'an All fields, Title or Author search'.

**Checked again by:** cc_fold is also used by the Title search and the Meter and Key filters.

**Outcome:** Fixed in #3206.

## S17-15: `docs/design/history-filters.md`, line 44

**Kind:** false now · **Severity:** low

**The text said:** The app cannot express either today:

**Evidence:** Contradicted by the H1/H2 updates above it. `CalledFilter` (filter.dart) has `venue`, `since`, `currentProgramId`, `tracking`; the Filters panel has **At venue** and **Within** (app/lib/src/widgets/calling_history_scopes.dart). The bullets at 47-54 are present tense ('has only `called`...', 'It has no venue or date scope', 'offers only a Called / Not called pair').

**Checked again by:** H1 and H2 added the venue and date scope and the Filters panel controls.

**Outcome:** Fixed in #3206.

## S18-1: `docs/design/bulk-selection.md`, line 30

**Kind:** stale status · **Severity:** medium

**The text said:** Save, New and header placement belong to D-11, which is still open.

**Evidence:** D-11 was decided 2026-10-30 ~14:20 UTC (docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-30.md, heading 'D-11 / UX6-2', partly superseded 2026-11-18). #2132 (closed 2026-11-06) wrote the rule into docs/design/ux.md, 'Where Save, New and the record's name go'; #2235 (closed 2026-11-19) moved Save to the top bar.

**Checked again by:** See S17-1.

**Outcome:** Fixed in #3206.

## S18-2: `docs/design/bulk-selection.md`, line 77

**Kind:** false now · **Severity:** medium

**The text said:** **Delete exists only per row.**

**Evidence:** Under 'What exists today'. app/lib/src/screens/dance_list_screen.dart: _batchDelete (line 2262) and _BatchMoreAction.delete exist since #2083, as this note's own Status line and 'Built in S3' say. Neighbouring paragraphs in the section were moved to the past tense ('used to'); this one was not.

**Checked again by:** _batchDelete exists in dance_list_screen.dart (#2083).

**Outcome:** Fixed in #3206.

## S18-3: `docs/design/bulk-selection.md`, line 46

**Kind:** false now · **Severity:** medium

**The text said:** then Add tags, Remove tags and Set level as icons, and a ⋮ menu holding Set rating, Add tunes, Clear tunes and Edit custom field.

**Evidence:** Under 'What exists today'. app/lib/src/screens/dance_list_screen.dart _buildSelectionBar: the bar has Select all first (when it fits), then the three icons; the ⋮ menu holds Set rating, Set status | Add tunes, Clear tunes, Edit custom field | Print calling cards (setting on), Export as CSV | Delete (enum _BatchMoreAction, line 264).

**Checked again by:** _buildSelectionBar and its menu; export and print leave selection mode open.

**Outcome:** Fixed in #3206.

## S18-4: `docs/design/bulk-selection.md`, line 362

**Kind:** dead reference · **Severity:** low

**The text said:** The Collection already filters on it (`CollectionSort.lastCalled` in `packages/compendium_core/lib/src/search/collection_sort.dart`)

**Evidence:** CollectionSort.lastCalled is a sort key for calling history; collection_sort.dart contains no 'status'. The status filter is FacetSelections.statuses (packages/compendium_core/lib/src/search/collection_search_state.dart:19, compiled to StatusFilter at :599), shown by facet_panel.dart key 'facet-row-status'.

**Checked again by:** The status filter is FacetSelections.statuses.

**Outcome:** Fixed in #3206.

## S18-5: `docs/design/bulk-selection.md`, line 396

**Kind:** false now · **Severity:** medium

**The text said:** The picker and the create dialog are private to the dance editor (`screens/dance_editor_screen.dart`, around `_createSource`; the citations editor is `screens/dance_editor/dance_editor_form.dart`), so a reusable picker has to be extracted first.

**Evidence:** The create dialog is the public PublishedSourceDetailsDialog (app/lib/src/widgets/published_source_details_dialog.dart), used by dance_editor_screen.dart:1272,1296 and reference_manager_screen.dart:305. The citations editor is the public SourceCitationsEditor in screens/dance_editor/source_citations_editor.dart (dance_editor_form.dart only hosts it). Only the add-source autocomplete, _AddSourceAutocomplete in that file, is private. An S6 implementer would extract the wrong thing from the wrong file.

**Checked again by:** PublishedSourceDetailsDialog is public; _AddSourceAutocomplete is private in source_citations_editor.dart.

**Outcome:** Fixed in #3206.

## S18-6: `docs/design/bulk-selection.md`, line 259

**Kind:** stale status · **Severity:** low

**The text said:** B9 is about to add reference revival to that same method

**Evidence:** B9 merged as #2076 (closed 2026-10-30); DanceRepository.restore/_restoreAll call _reviveReferences.

**Checked again by:** B9 (#2076) merged; dance restore revives references.

**Outcome:** Fixed in #3206.

## S18-7: `docs/design/bulk-selection.md`, line 641

**Kind:** false now · **Severity:** low

**The text said:** with the grouped menu (up to 9 entries and three dividers)

**Evidence:** app/lib/src/screens/dance_list_screen.dart _buildSelectionBar itemBuilder already builds 8 entries with 3 dividers (rating, status | 3 tunes/custom | cards, CSV | delete), plus Select all and a fourth divider when it does not fit. With S5 and S6 that is 10 entries and 4 dividers, or 11 and 5. The count predates the Export group (#2332) described at line 462.

**Checked again by:** Counted the menu as built (9 entries, 4 dividers) and with S5 and S6 (11, 5).

**Outcome:** Fixed in #3206.

## S18-8: `docs/design/add-to-program-sheet.md`, line 18

**Kind:** false now · **Severity:** medium

**The text said:** The sheet that opens from a dance's row menu and from the dance detail screen lists every program in one flat list. It has no search, no status, no sign that a program already holds the dance, and no "new program" button once any program exists.

**Evidence:** AddToProgramList (app/lib/src/widgets/add_to_program_list.dart) groups open/Performed, shows status, a search field above 8 programs and the 'In this program' marker; _buildCreateRow in add_to_program_sheet.dart is always pinned (#2071, #2080). The Status line says it is all built and section 1 was retitled to the past; the Summary was not.

**Checked again by:** The sheet has search, status, membership and New program (#2071, #2080), and reads venues when one is linked.

**Outcome:** Fixed in #3206.

## S18-9: `docs/design/selectable-text.md`, line 17

**Kind:** false now · **Severity:** medium

**The text said:** The dance detail, the program summary and Perform draw their text with plain `Text`, which a pointer cannot select.

**Evidence:** On desktop the dance detail body is wrapped in SelectableContent (dance_detail_screen.dart:1076), which returns a SelectionArea (widgets/selectable_content.dart:48). Built as S1, as the Status line says. The program summary and Perform are unchanged.

**Checked again by:** SelectableContent wraps the detail body; the summary and Perform still use plain Text.

**Outcome:** Fixed in #3206.

## S18-10: `docs/design/selectable-text.md`, line 236

**Kind:** dead reference · **Severity:** low

**The text said:** Wrap the `ListView` in `_buildBody` (`dance_detail_screen.dart`).

**Evidence:** _buildBody no longer holds a ListView: it returns _layOutBody(...), which builds one ListView, or a figures pane and a side pane (two ListViews) on wide windows. SelectableContent wraps the whole _buildBody result (line 1076). The FAB clearance padding is also in _layOutBody.

**Checked again by:** The ListViews and FAB clearance are in _layOutBody; the wrap is around the result of _buildBody.

**Outcome:** Fixed in #3206.

## S18-11: `docs/design/iconography.md`, line 20

**Kind:** false now · **Severity:** medium

**The text said:** the small facet avatars on Collection rows (formation, level, mixed-level, rating, tags)

**Evidence:** Since #3095 (closed 2026-12-17) DanceListTile writes formation, level, mixed level and rating as one plain text line (_detailLine, app/lib/src/widgets/dance_list_tile.dart) with no icons, except the rating, which has a FILLED Icons.star. Icon avatars remain only on the ×N chip (campaign_outlined), tag chips (label_outline) and the unreadable-figures chip (report_problem_outlined), plus the leading form avatar.

**Checked again by:** DanceListTile chips and rating star; Perform header, program summary and facet panel level icons.

**Outcome:** Fixed in #3206.

## S19-1: `docs/design/ux-modernization.md`, line 538

**Kind:** false now · **Severity:** medium

**The text said:** **Gallery choice is app-chrome only and cannot weaken Perform mode.** The `perform*` tokens in `AppThemeExtension` are fixed to the ≥7:1 high-contrast values (§1b/§2) regardless of the active `ColorScheme`, so selecting a low-contrast gallery theme leaves Perform legibility untouched.

**Evidence:** app/lib/src/screens/perform_card.dart:1053-1067 PerformStageTheme.build: `if (!enabled) return child;` else `Theme(data: AppTheme.highContrast)`. With the in-view stage toggle off (persisted, PerformA11yPrefs.stageMode, default true) Perform wears the selected app theme, gallery or custom. The perform* tokens are read by no widget outside app/lib/src/theme/ (grep). docs/user/perform.md:117-120 ("tap to use app theme") agrees with the code.

**Checked again by:** PerformStageTheme wraps in AppTheme.highContrast only while the stage theme is on (default).

**Outcome:** Fixed in #3206.

## S19-2: `docs/design/ux.md`, line 581

**Kind:** false now · **Severity:** medium

**The text said:** huge type (user-set size/weight/spacing, no upper bound)

**Evidence:** Only size is adjustable: app/lib/src/screens/perform_a11y_prefs.dart PerformA11yPrefs has just textScale and stageMode; no weight or line-spacing control or setting exists (read both Perform screens, perform_card.dart, the settings search index).

**Checked again by:** PerformA11yPrefs holds textScale and stageMode only.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). The first fix read as if the requirement had been dropped.

## S19-3: `docs/design/ux-modernization.md`, line 159

**Kind:** false now · **Severity:** medium

**The text said:** Perform mode uses its own scale (Atkinson Bold, ~28px floor, **no upper bound**, user-adjustable size/weight/line-spacing).

**Evidence:** app/lib/src/theme/app_typography.dart:165-182: performSectionHeader 28 px, performBody 24 px w400, multiplied by the user scale (data/perform_text_scale.dart: default 1.8, minimum 1.0). PerformA11yPrefs stores only size and stage theme. Also contradicts lines 154-155 of the same file ("Perform body 400").

**Checked again by:** Perform type scale: Atkinson w400, 24 px body, 28 px section headers.

**Outcome:** Fixed in #3206.

## S19-4: `docs/design/ux.md`, line 664

**Kind:** false now · **Severity:** medium

**The text said:** Undo/soft-delete everywhere (restore within 30 days)

**Evidence:** app/lib/src/data/soft_delete_retention.dart: kSoftDeleteRetentionDefaultDays = 30, options 30, 90 and never. Recently deleted exists only for dances and programs (recently_deleted_screen.dart danceRecentlyDeletedConfig / programRecentlyDeletedConfig); no other kind of item appears there (tags, venues and so on have only the Undo prompt, or nothing).

**Checked again by:** Recently deleted holds dances and programs only; retention is a setting, default 30 days.

**Outcome:** Fixed in #3206 (upheld, with the finding corrected). Kept 'Undo/soft-delete everywhere' because other notes quote it.

## S19-5: `docs/design/ux-modernization.md`, line 11

**Kind:** stale status · **Severity:** medium

**The text said:** §0's summary and §8 describe the app as it was when this was drafted.

**Evidence:** More sections than §0 and §8 describe the pre-build app in the present tense: §3 first paragraph (line 270, Roboto only a raw asset), §4 (lines 299-315, "`settings_screen.dart` currently hosts only the dialect `RadioGroup`", `_onDialectChanged`, which no longer exists) and all of §5 (line 686 tile "is today a plain ListTile", 690 facet panel "today", 719 "there is **no** shared InputDecorationTheme", though component_themes.dart defines one and §1d describes it). Several §5 deltas were not built as written: row titles are Atkinson titleMedium, not Fraunces (app_typography.dart:82); the advanced query builder is an inline panel, not a right-hand sheet (dance_list_screen.dart:4408); the matrix star marks the program debut and a flag the first figure (program_matrix_table.dart:1191-1203, reversed from line 739-740); Settings is a navigation destination, not an app-bar action (line 756; app_shell.dart _navDestinations).

**Checked again by:** Compared sections 3 to 8 with the app and ux.md.

**Outcome:** Fixed in #3206.

## S19-6: `docs/design/ux.md`, line 116

**Kind:** false now · **Severity:** low

**The text said:** ×N first (it opens the calling-history explanation)

**Evidence:** app/lib/src/widgets/dance_list_tile.dart:269-288: the ×N is a plain Chip in a Tooltip (hover, or long press where the row has no long-press action of its own); it has no tap action. showCallingHistoryExplanation is called only from screens/dance_detail/calling_history_section.dart.

**Checked again by:** The chip has a tooltip and semantics label and no tap action.

**Outcome:** Fixed in #3206.

## S19-7: `docs/design/ux.md`, line 658

**Kind:** false now · **Severity:** low

**The text said:** Custom field definitions; appearance (theme gallery

**Evidence:** §6 Settings: the custom fields manager opens from the Collection's menu, not Settings (CustomFieldsScreen is constructed only in dance_list_screen.dart:3737 and collection_shell.dart:861). Appearance has no text-scale setting either: no settings section or settings search entry has one; the app follows the system text size, and only Perform has its own (A-/A+).

**Checked again by:** No text-scale setting; custom fields open from the Collection menu.

**Outcome:** Fixed in #3206.

## S19-8: `docs/design/ux-modernization.md`, line 445

**Kind:** false now · **Severity:** low

**The text said:** | Cutie Pro | dark | `#231F20` |

**Evidence:** app/lib/src/theme/palette_schemes.dart GalleryPalettes.cutiePro: surface Color(0xFF181818)

**Checked again by:** Theme registry value is #181818.

**Outcome:** Fixed in #3206.

## S19-9: `docs/design/ux-modernization.md`, line 446

**Kind:** false now · **Severity:** low

**The text said:** | Pink as Heck | dark | `#2D1E2F` |

**Evidence:** app/lib/src/theme/palette_schemes.dart GalleryPalettes.pinkAsHeck: surface Color(0xFF2B111B)

**Checked again by:** Theme registry value is #2B111B.

**Outcome:** Fixed in #3206.

## S19-10: `docs/design/ux-modernization.md`, line 260

**Kind:** false now · **Severity:** low

**The text said:** `dialectAccent` → tertiary hue as a leading border/underline on dialect-scoped terms, always with a small "dialect" badge.

**Evidence:** The only reader of dialectAccent is app/lib/src/widgets/lingo_text_editing_controller.dart:63,108, as the underline colour of recognized terms while editing. No "dialect" badge or leading border exists.

**Checked again by:** LingoTextEditingController draws the underline; no badge exists.

**Outcome:** Fixed in #3206.

## S19-11: `docs/design/ux-modernization.md`, line 584

**Kind:** stale status · **Severity:** low

**The text said:** - **Solarized** — a precise, **MIT-licensed** palette (Ethan Schoonover); we may reproduce its exact values and credit it (in an in-app "About themes" note and in `docs/`).

**Evidence:** Solarized Dark and Light were both removed from the gallery (this file, "Default redesign + gallery re-curation"); grep finds no Solarized palette and no "About themes" note in app/lib.

**Checked again by:** No Solarized theme in the registry and no About themes note.

**Outcome:** Fixed in #3206.

## S19-12: `docs/design/wireframes/README.md`, line 46

**Kind:** stale status · **Severity:** medium

**The text said:** its remaining work is theming only, per `ux-modernization.md` §5. Each wireframe's implementation issue will still carry

**Evidence:** Every screen shown has shipped (v1.0.0) and ux-modernization.md says "Status: built". The README says the wireframes "lock layout, content, and interaction", yet they now differ from the app: 6-perform.svg says "also swipe" (ux.md §5: no swipe) and user-set weight/spacing (S19-2); 7-settings.svg shows snapshot URLs, Custom fields and Text scale (cut or elsewhere, ux.md §6). The matrix marks the first figure with a flag (Icons.flag_outlined, program_matrix_table.dart:1198), not ▸.

**Checked again by:** Compared the SVGs with the app: swipe, snapshot URLs, custom fields, text scale and the first-figure marker are stale.

**Outcome:** Fixed in #3206.

## S19-13: `docs/design/ux-modernization.md`, line 198

**Kind:** false now · **Severity:** low

**The text said:** three `const ColorScheme`s (light / dark / high-contrast)

**Evidence:** app/lib/src/theme/color_schemes.dart: four, light (26), dark (67), softDark (109), highContrast (148)

**Checked again by:** app theme code defines four ColorSchemes, soft dark included.

**Outcome:** Fixed in #3206.

## S19-14: `docs/design/ux-modernization.md`, line 552

**Kind:** false now · **Severity:** low

**The text said:** **System · Default (Hearth) · Light · Dark**

**Evidence:** The default palette is Blue Hour (§1a, and the re-cut note in §4A) and the section heading is "Default" (app_en.arb). The section is written as the current gallery (line 568 "keeps the sections and order above").

**Checked again by:** The default palette is Blue Hour.

**Outcome:** Fixed in #3206.

## S19-15: `docs/design/ux.md`, line 222

**Kind:** false now · **Severity:** low

**The text said:** - Side panel/tabs: calling notes, links

**Evidence:** app/lib/src/screens/dance_detail_screen.dart _layOutBody (1802): these sections follow the figures in one column; with Settings ▸ Appearance ▸ "Dance details beside the figures" on and a pane at least AppBreakpoints.sidePanel wide they sit in a second pane. There are no tabs.

**Checked again by:** dance detail layout: below the figures, or side panes (#2231).

**Outcome:** Fixed in #3206.

## S19-16: `docs/design/ux.md`, line 216

**Kind:** false now · **Severity:** low

**The text said:** Toggle: canonical ⇄ dialect view.

**Evidence:** app/lib/src/screens/dance_detail_screen.dart:1539 builds the switch only `if (_canonicalFigureTextEnabled && !isCanonicalDialect)`. The setting (Settings ▸ Dialect ▸ Canonical figure text) defaults to off (app/lib/src/data/display_defaults.dart:415, 465), so a default install shows no toggle.

**Checked again by:** The switch needs Canonical figure text on and a non-Canonical dialect.

**Outcome:** Fixed in #3206.

## S19-17: `docs/design/ux.md`, line 209

**Kind:** false now · **Severity:** low

**The text said:** status banner (deprecated/broken)

**Evidence:** app/lib/src/screens/dance_detail_screen.dart:1428 shows _StatusBanner for every status other than active (`dance.status != DanceStatus.active`), so Draft and Variation get one too.

**Checked again by:** The banner shows for any status but Active.

**Outcome:** Fixed in #3206.

## S19-18: `docs/design/ux.md`, line 211

**Kind:** false now · **Severity:** low

**The text said:** progression ¶ marker

**Evidence:** app/lib/src/widgets/figure_table.dart:263-275 draws progressionIcon (Icons.repeat, app/lib/src/search/facet_labels.dart:47) with a "Progression" tooltip. The pilcrow survives only in the text and PDF exports (compendium_core export/dance_text.dart:357, export/calling_card_pdf.dart:690, export/program_figure_widgets.dart:172).

**Checked again by:** The screen draws an icon; exports print the pilcrow.

**Outcome:** Fixed in #3206.

## S19-19: `docs/design/ux.md`, line 240

**Kind:** false now · **Severity:** low

**The text said:** running beat count per section shown continuously

**Evidence:** app/lib/src/widgets/figure_list_editor.dart:1185-1207 sums the beats of all rows into one totalBeats, and _BeatSummary (built at 1471, class at 5822) shows one total for the whole dance, "Total: N / M beats" (bars for an English dance), with an over/under line when it differs. Sections appear only as labels on rows; no per-section count is built. Phrase overflow does warn inline (WarningsCard).

**Checked again by:** The editor shows one total for the dance against its phrase structure.

**Outcome:** Fixed in #3206.

## S19-20: `docs/design/ux.md`, line 447

**Kind:** false now · **Severity:** low

**The text said:** lists every reason as "Raises it" / "Lowers it" with an arrow icon

**Evidence:** app/lib/src/widgets/picker_suggestions.dart:440-485 _WhyRow: the visible row is an up or down arrow, the reason and the factor name. "Raises it: …" / "Lowers it: …" (app_en.arb:20121, 20130) are the screen-reader label only. A reason that did not move the ranking gets an info icon and neither label.

**Checked again by:** The Why? dialog has arrows or an info icon; the words are semantics labels.

**Outcome:** Fixed in #3206.

## S19-21: `docs/design/ux.md`, line 448

**Kind:** stale status · **Severity:** low

**The text said:** Settings ▸ Experimental ▸ Suggestions holds the toggle and **What suggestions look for**

**Evidence:** app/lib/src/screens/settings/suggestion_settings_screen.dart:56-65: while suggestions are on the section also holds "Use in Perform's Swap this dance" (off by default), which makes Perform's swap sheet open in the Suggested order (perform_swap_sheet.dart:322, collection_picker.dart:649).

**Checked again by:** The Perform swap toggle is in the Suggestions settings, off by default.

**Outcome:** Fixed in #3206.

## S20-1: `docs/design/sync-implementation.md`, line 21

**Kind:** stale status · **Severity:** high

**The text said:** What remains is the checkpoint side, not the build: **C6** (beta) and **C7** (the ship gate) are outstanding.

**Evidence:** Tag v1.0.0 published 2026-12-22T04:07:28Z, prerelease=false (gh api releases/tags/v1.0.0), and its tree has SettingsSection.deviceSync, so Device Sync is in a public stable release. It first shipped in v0.5.0-beta (Sept 2026). C7's other conditions have evidence: .github/tracking/adr-004/evidence/W16.md records the server deployed and exercised on 2026-09-09 before any compatible client. But C6's exit is 'an explicit qualitative maintainer judgment' and I found no record of that judgment (searched docs, .github/tracking, docs/dev/audits, git log). So either both gates passed with the release and nobody recorded it, or Device Sync shipped as Experimental with the gates open. README.md:76 and docs/user/device-sync.md:8 still call it experimental.

**Checked again by:** gh: v1.0.0 published 2026-12-22T04:07Z, not a prerelease; git tag --contains 8e7cc8893 gives v0.5.0-beta first. No record of a C6 judgment found in docs or .github/tracking.

**Outcome:** Put to the maintainer: whether Device Sync's beta and ship-gate checkpoints count as passed, now that it has shipped as experimental in 1.0.0. The text is unchanged. Answered on 22 December 2026: question 5 in [maintainer-decisions.md](maintainer-decisions.md).

## S20-2: `docs/design/sync-implementation.md`, line 1136

**Kind:** false now · **Severity:** medium

**The text said:** The policy's §9 moves the effective date whenever the policy changes: after #2164 and #2173 changed its text, the maintainer moved it to **November 12, 2026**, so September 21 is the beta's historical date, not the one C7 checks for.

**Evidence:** docs/dev/store-submission/privacy-policy.md:18 and site/privacy/index.html:59 both read 'Effective date: December 7, 2026'; last changed by #2782 (78db5c275, 2026-12-07). The paragraph implies November 12 is the current date C7 checks.

**Checked again by:** privacy-policy.md carries December 7, 2026. The text no longer names a current date.

**Outcome:** Fixed in #3208.

## S20-3: `docs/design/sync-implementation.md`, line 1732

**Kind:** false now · **Severity:** medium

**The text said:** Every implementable section of the spec is owned. This table is the check on the plan, and a section appearing twice or not at all is a defect in this document.

**Evidence:** sync-spec.md:5308 '### 6.15 Capability gate' (added by #1770, b7ba4f5d1, 2026-10-14; implemented in sync_capabilities.dart and sync_coordinator.dart) is in neither the table (which ends at §6.14) nor any unit card. By the sentence's own rule that is a defect. The §9 bucket table has the same gap: spec §9 now also has the buckets Configuration egress, Per-peer reflection, Kept peer manifests, Unchanged publication, Detach clean-up and the two /v1/blobs/batch server buckets (sync-spec.md:6742-7274), none listed at 1772-1788 although 1770 says 'Ownership is now explicit'.

**Checked again by:** Section table ends at 6.14; 6.15 came with #1770.

**Outcome:** Fixed in #3208.

## S20-4: `docs/design/sync-implementation.md`, line 1603

**Kind:** false now · **Severity:** medium

**The text said:** which fails the build on a Drift or raw-SQL join through a soft-deletable parent with no `deleted_at IS NULL` predicate. C0 is green on both halves.

**Evidence:** The gate only knows the parents in two hand-kept lists, SOFT_SQL_TABLES / SOFT_DRIFT_TABLES (tools/ci/check_sync_invariants.py:37-63): ten tables. difficulty_levels (deleted_at since v34, tables.dart:215) and event_rules (tables.dart:1051) are soft-deletable and missing. Probe: _raw_join_violations on an unfiltered 'JOIN difficulty_levels' and 'JOIN event_rules' returned no violation and 0 candidates; the same join on tags was flagged. innerJoin(db.difficultyLevels...) likewise returned nothing. No production read is wrong today: with both added in memory, a full scan reported no join violation (it did report three typed-write style violations in event_rule_repository.dart).

**Checked again by:** Read SOFT_SQL_TABLES and SOFT_DRIFT_TABLES; two tables with deleted_at are missing. Gate itself passes.

**Outcome:** Fixed in #3208. The check's table list also misses two tables; that was not filed as an issue when this was written, and was put to the maintainer. Answered on 22 December 2026: question 36 in [maintainer-decisions.md](maintainer-decisions.md).

## S20-5: `docs/design/sync-implementation.md`, line 963

**Kind:** false now · **Severity:** medium

**The text said:** Other current or future reasons remain visible as retained/unsupported rows with no mutating action.

**Evidence:** The passage (959-964) lists three actionable reasons, then says this. Since #1527 (d5c1f49ad, 2026-10-02) syncConflictChoiceReason is actionable: keep either version, or combine (SyncConflictDecision, sync_review.dart; app/lib/src/screens/sync_conflict_sheet.dart; spec §6.6 'Conflict choices'). syncConflictChoiceCopyReason and syncConflictDecidedAgainstReason are never listed at all (SyncReviewQueueResolver.list, sync_review_resolver.dart:55-64).

**Checked again by:** SyncReviewQueueResolver.list and sync_conflict_sheet.dart (#1527).

**Outcome:** Fixed in #3208.

## S20-6: `docs/design/sync-implementation.md`, line 1723

**Kind:** contradicts another document · **Severity:** medium

**The text said:** **None of these is detectable by CI today**, and S3 is the one worth building a detector for

**Evidence:** Three hazards in the same list are checked by CI: check_sync_invariants.py fails on a second normalizeSyncId definition or a sync unit not importing it (W5/W10 hazard) and on a second or renamed normalizeTitle (W8 hazard); packages/compendium_core/test/storage/normalisation_structure_test.dart is the W18 write-path routing guard. The section itself says so at 1686-1696 and 1705-1715, and W17's card at 1057-1062 says they landed. S3 still has no registry-diff detector, but the release workflow's deploy_server job deploys the hosted server ahead of publish_mobile and pages (docs/dev/release-checklist.md:183).

**Checked again by:** check_sync_invariants.py, normalisation_structure_test.dart, deploy_server job in release.yml.

**Outcome:** Fixed in #3208.

## S20-7: `docs/design/sync-implementation.md`, line 663

**Kind:** contradicts another document · **Severity:** medium

**The text said:** This unit's job is corrective: the shipped helper composes the two transforms in the order §4.6 rules out, so the backfill must be *re-run*

**Evidence:** normalizeShareableText is nfc(sanitizeShareableText(value)) (packages/compendium_core/lib/src/storage/shareable_text.dart), the order §4.6 requires, since #1137 (merged 2026-09-01). The same card says so at 326-333. The present tense tells a reader that the shipped helper is still wrong and a backfill is owed.

**Checked again by:** normalizeShareableText is nfc(sanitize(...)) since #1137.

**Outcome:** Fixed in #3208.

## S20-8: `docs/design/sync-implementation.md`, line 725

**Kind:** contradicts another document · **Severity:** low

**The text said:** ADR-004 and spec §3.3 specify both classes; neither is in the Dart enum, deliberately, because a member with no registry entry is a member no ratchet exercises.

**Evidence:** EgressClass has protocolIdentifier and storeAddress (packages/compendium_core/lib/src/privacy/data_classification.dart), with entries sync_id and sync_device_id in settings_registry.dart:276 and :297. sync-spec.md:747 already says both 'are represented by the Dart EgressClass enum'.

**Checked again by:** EgressClass has both members, with entries in settings_registry.dart.

**Outcome:** Fixed in #3208.

## S20-9: `docs/design/sync-implementation.md`, line 497

**Kind:** false now · **Severity:** low

**The text said:** *Write the unfiltered lookup first — it does not exist, and the accessor you will reach for is wrong.* Telling a tombstone from a hard-deleted row needs a read that ignores `deleted_at`, and all three in-scope repositories filter

**Evidence:** The lookup exists: _retireMissingNormalisationSkips and _retryRecordedNaturalKeys (storage/repositories/repositories.dart) read rows by id with no deleted_at filter. There are four in-scope repositories, not three: DifficultyLevelRepository.getById filters too (difficulty_level_repository.dart:101) and naturalKeyNormalisationColumns (database.dart:586) has four entries. Line 264 of this document already says 'all four'.

**Checked again by:** _retireMissingNormalisationSkips and DifficultyLevelRepository.getById read.

**Outcome:** Fixed in #3208.

## S20-10: `docs/design/sync-implementation.md`, line 584

**Kind:** contradicts another document · **Severity:** low

**The text said:** Note that the source does not exist yet: the registry's identifiers are inline string literals used as map keys, and the carve-out has a call site in each of the three repositories

**Evidence:** NormalisationSkipColumn and naturalKeyNormalisationColumns exist in storage/database.dart (issue #1348, PR #1390). recordNormalisationSkipAt is called from four natural-key repositories (choreographer, tag, custom field, difficulty level) plus settings_repository.dart. Lines 309-313 of this document already say it is built.

**Checked again by:** NormalisationSkipColumn and naturalKeyNormalisationColumns in database.dart.

**Outcome:** Fixed in #3208.

## S20-11: `docs/design/sync-implementation.md`, line 590

**Kind:** false now · **Severity:** low

**The text said:** `runDerivedRebuild` is the only whole-library rebuild routine there is (the other, #1023's `reindexDancesUsingUserFigure`, serves only the dances using one figure of your own)

**Evidence:** reindexDancesUsingUserFigure is no longer 'the other' one: DanceRepository also has reindexDancesHoldingCustomFields (#2037, dance_repository.dart:2067) and reindexDerived over an apply batch's affected dances (#1920). 'Only whole-library' itself is still true.

**Checked again by:** dance_repository.dart defines the other two reindex methods.

**Outcome:** Fixed in #3208.

## S20-12: `docs/design/sync-implementation.md`, line 1012

**Kind:** false now · **Severity:** low

**The text said:** a source scan asserting that no certificate-validation escape hatch exists anywhere in the client — `badCertificateCallback`, `SecurityContext` construction, `setTrustedCertificates` and equivalents

**Evidence:** CERTIFICATE_PATTERNS in tools/ci/check_sync_invariants.py matches an assignment to .badCertificateCallback, SecurityContext(withTrustedRoots: false), and setTrustedCertificates(Bytes). Probe: 'SecurityContext()', 'SecurityContext(withTrustedRoots: true)' and SecureSocket.connect(..., onBadCertificate: (c) => true) all returned no violation. onBadCertificate is an equivalent hatch. The scan's roots are also app/lib and packages/*/lib, wider than the lib/src sourceRoots this card names.

**Checked again by:** Probed CERTIFICATE_PATTERNS: onBadCertificate, SecurityContext() not matched.

**Outcome:** Fixed in #3208. The check's table list also misses two tables; that was not filed as an issue when this was written, and was put to the maintainer. Answered on 22 December 2026: question 36 in [maintainer-decisions.md](maintainer-decisions.md).

## S20-13: `docs/design/sync-implementation.md`, line 1573

**Kind:** stale status · **Severity:** low

**The text said:** #1115 has already amended both published policy documents with the required Device Sync disclosures. The remaining release-time obligation is to bump their effective date before beta content first leaves a device; C7 re-checks that date for the public release.

**Evidence:** The bump was done by #1330 (merged 2026-09-21) for v0.5.0-beta, as lines 50 and 1131-1132 record, and the date has moved since (December 7, 2026). The public release shipped on 2026-12-21.

**Checked again by:** #1115 and #1330 merged; #1330 on 2026-09-21.

**Outcome:** Fixed in #3208.

## S20-14: `docs/design/sync-implementation.md`, line 1195

**Kind:** false now · **Severity:** low

**The text said:** `applyCompendiumSqliteSetup` (WAL, a busy timeout and the `cc_venue_key` SQL function)

**Evidence:** applyCompendiumSqliteSetup (storage/database_setup.dart) registers two SQL functions, cc_venue_key and cc_fold; the second came with accent-insensitive search (#2306).

**Checked again by:** applyCompendiumSqliteSetup registers cc_fold too.

**Outcome:** Fixed in #3208. `docs/design/storage.md` was fixed in #3206.

## S20-15: `docs/design/sync-implementation.md`, line 106

**Kind:** false now · **Severity:** low

**The text said:** **The two non-content-addressed JSON shapes** — `GET /v1/store` and `POST /v1/blobs/missing` (§5.2). These are the endpoints nothing *forced* into a schema

**Evidence:** There are now four: POST /v1/blobs/batch takes a JSON {hashes} request (#1734) and PUT /v1/blobs/batch answers JSON {results: [...]} (#1747); see sync-spec.md:2121 §5.2 and athenaeum_app.dart _blobBatchRoute / _blobBatchUploadRoute. Both are client-server contracts of exactly this kind, plus the shared frame format in blob_batch_frames.dart.

**Checked again by:** Spec 5.2 lists both batch routes; blob_batch_frames.dart exists.

**Outcome:** Fixed in #3208.

## S20-16: `docs/design/sync-implementation.md`, line 1802

**Kind:** false now · **Severity:** low

**The text said:** An earlier draft of this document said "the ADR anticipated seven issues"; it does not, and the word "seven" appears nowhere in it.

**Evidence:** docs/adr/004-device-sync-and-athenaeum.md:434 reads 'the other seven kinds'. True when written (a85e01b7d has no match); false since #1328. The point (no seven issues) still holds.

**Checked again by:** ADR-004 contains the word seven.

**Outcome:** Fixed in #3208.

## S21-1: `docs/design/sync-spec.md`, line 469

**Kind:** contradicts another document · **Severity:** medium

**The text said:** carries no user data by construction: `sync_device_id` is the only such value

**Evidence:** packages/compendium_core/lib/src/privacy/field_registry.dart 183-204 classifies peer_manifests.peer_id and peer_manifests.etag as EgressClass.protocolIdentifier too. This spec's own section 3.2 (about lines 263 and 280-288) says the same. docs/design/sync.md:532 records the widened definition (maintainer's decision 2026-10-14, #1757). Code agrees with 3.2 and sync.md. Rule 1 (line 475, 'be generated locally from a cryptographically secure source') cannot hold for an etag, which the server issues, or for a peer's id; rule 3's 'minted locally' describes only this device's own id.

**Checked again by:** field_registry.dart classifies peer_manifests.peer_id and etag as protocolIdentifier; decision of 2026-10-14 recorded in sync.md (#1757).

**Outcome:** Fixed in #3208.

## S21-2: `docs/design/sync-spec.md`, line 477

**Kind:** contradicts another document · **Severity:** medium

**The text said:** 2. never be serialised into a record blob, exactly as the other four

**Evidence:** Section 6.15 (line 5330) defines the shareable settings record `sync_capabilities:<deviceId>`: the device id is in the record's `id`, so it is in the blob and in a manifest key. packages/compendium_core/lib/src/privacy/settings_registry.dart ~724-735 classifies it shareable and its note admits 'The device id in the key is the same protocolIdentifier'. Probe: classifySettingsKey('sync_capabilities:abc').egress = shareable. The code follows 6.15; the absolute rule here was not amended.

**Checked again by:** sync_capabilities: prefix is shareable in settings_registry.dart and spec 6.15 puts the device ID in the key.

**Outcome:** Put to the maintainer: whether the privacy rule may name one exception, for the capability record whose name holds a device ID. The text is unchanged. Answered on 22 December 2026: question 9 in [maintainer-decisions.md](maintainer-decisions.md).

## S21-3: `docs/design/sync-spec.md`, line 131

**Kind:** false now · **Severity:** medium

**The text said:** are batch wrappers over the same hatch. Two of those kinds (`venue`,

**Evidence:** All six named kinds produce blobs: setting, choreographer, publishedSource, customFieldDef, tag and venue are all in SyncRecordKind (packages/compendium_core/lib/src/sync/sync_record_kind.dart, 12 kinds) and in section 4.3's kind list. The hatch list is also incomplete: UserGlossaryRepository.delete takes `permanent` (user_glossary_repository.dart:441); PublishedSourceRepository.hardDelete (:285) and CustomFieldDefRepository.hardDelete (custom_field_repository.dart:655) exist; DifficultyLevelRepository has no `permanent` parameter, its hardDelete (:287) is its own implementation.

**Checked again by:** Read the delete(permanent) and hardDelete methods of each repository.

**Outcome:** Fixed in #3208.

## S21-4: `docs/design/sync-spec.md`, line 137

**Kind:** false now · **Severity:** low

**The text said:** `dance_authors`, `dance_tags`, `dance_sources` and `custom_field_values` are

**Evidence:** packages/compendium_core/lib/src/storage/tables.dart 280-296: dance_interpreters also references Choreographers ON DELETE CASCADE (#2251, 2026-11-19, schema v42). ChoreographerRepository.delete already checks it, so code is right and the MUST rule's list is short.

**Checked again by:** tables.dart DanceInterpreters cascades on choreographers.

**Outcome:** Fixed in #3208.

## S21-5: `docs/design/sync-spec.md`, line 147

**Kind:** false now · **Severity:** low

**The text said:** | `venues` (soft reference, no FK) | retained **live**

**Evidence:** packages/compendium_core/lib/src/storage/repositories/venue_repository.dart 269-312: VenueRepository.delete(id, permanent: true) counts live programs only, then erases an unpublished venue that a tombstoned program still names. Only VenueRepository.hardDelete applies the retention rule. Latent: grep of app/lib and packages/*/lib finds no caller passing permanent to venues.delete.

**Checked again by:** VenueRepository.delete(permanent: true) counts live programs only; no production caller passes permanent to it.

**Outcome:** Put to the maintainer: whether to fix an unused code path that would erase a venue a program in the trash still names, or narrow the spec. The text is unchanged. Answered on 22 December 2026: question 12 in [maintainer-decisions.md](maintainer-decisions.md).

## S21-6: `docs/design/sync-spec.md`, line 182

**Kind:** stale status · **Severity:** low

**The text said:** - **Guarded by the marker** — import undo, on dances, choreographers, programs

**Evidence:** Import undo now also removes tags, custom fields, published sources, difficulty levels and glossary entries, from more files: packages/compendium_core/lib/src/imports/dance_organiser_import.dart:296,595,602; csv_import.dart:126,131; share_metadata_import.dart:267-362; and in app/lib/src: data/calendar_import.dart:679, screens/calendar_import_screen.dart:243, plaintext_program_import_screen.dart:502, contradb_program_import_screen.dart:530, glossary/cc_term_import.dart:125, glossary/user_figure_import.dart:31. The 'safe by construction' bullet is short too: update_controller.dart:831 and sync_controller.dart:1155 permanently remove other non-shareable keys.

**Checked again by:** Grepped hardDelete and permanent callers across imports and app.

**Outcome:** Fixed in #3208.

## S21-7: `docs/design/sync-spec.md`, line 454

**Kind:** stale status · **Severity:** low

**The text said:** `review_queue` requires a new review surface: `import_review_screen.dart`

**Evidence:** The surface shipped: app/lib/src/screens/sync_review_screen.dart.

**Checked again by:** app/lib/src/screens/sync_review_screen.dart exists.

**Outcome:** Fixed in #3208.

## S21-8: `docs/design/sync-spec.md`, line 606

**Kind:** contradicts another document · **Severity:** low

**The text said:** 5. **every entry** of this device's server-side manifest — kind, id and hash —

**Evidence:** app/lib/src/sync/sync_controller.dart _runDetachCleanup first applies withoutWithdrawnSyncSettings(own), so the four keys in sync_withdrawn_settings.dart are not judged. Section 6.7's amendment of 2026-10-29 (about line 4334) says so and agrees with the code; this condition was not updated.

**Checked again by:** sync_controller.dart applies withoutWithdrawnSyncSettings before judging the entries.

**Outcome:** Fixed in #3208.

## S21-9: `docs/design/sync-spec.md`, line 748

**Kind:** stale status · **Severity:** low

**The text said:** `EgressClass` enum. Their first registry entries land with **W5**:

**Evidence:** Both shipped: packages/compendium_core/lib/src/privacy/settings_registry.dart:276 (sync_id) and :297 (sync_device_id).

**Checked again by:** Both entries are in settings_registry.dart.

**Outcome:** Fixed in #3208.

## S21-10: `docs/design/sync-spec.md`, line 756

**Kind:** false now · **Severity:** low

**The text said:** and the codec emits bare camelCase, so a generated mapping is required, and it

**Evidence:** packages/compendium_core/lib/src/sync/wire_mapping.dart: `syncWireFields` is declared by hand and proven by test/sync/wire_mapping_test.dart (its doc comment says so; #1367, 2026-09-22). Only generated_sync_allow_list.dart is generated, from it, by tool/generate_sync_allow_list.dart. docs/design/sync.md:4406-4407 describes that split and agrees with the code.

**Checked again by:** syncWireFields is hand declared; generate_sync_allow_list.dart generates only the allow-list.

**Outcome:** Fixed in #3208. Requirement restored, with a dated as-shipped note. The behaviour itself was also put to the maintainer. Answered on 22 December 2026: question 11 in [maintainer-decisions.md](maintainer-decisions.md).

## S21-11: `docs/design/sync-spec.md`, line 1153

**Kind:** false now · **Severity:** low

**The text said:** `DataClassification` carries `term`, `subject`, `egress` and `note`

**Evidence:** packages/compendium_core/lib/src/privacy/data_classification.dart: DataClassification also has `isIdentity` and `notInShareFiles`; `_normalisationColumns` excludes identity by `isIdentity` as well as by $primaryKey.

**Checked again by:** Read DataClassification.

**Outcome:** Fixed in #3208.

## S21-12: `docs/design/sync-spec.md`, line 1204

**Kind:** false now · **Severity:** low

**The text said:** has since been widened to any `…Key` declaration and every marker is classified

**Evidence:** packages/compendium_core/lib/src/privacy/settings_registry.dart:600 classifies \_\_shareable_text_normalisation_scope\_\_, the marker this paragraph is about, as _backupLocalState = deviceLocal (since #1134, 2026-09-01). Probe: classifySettingsKey(...).egress = deviceLocal. docs/dev/data-classification.md:564 agrees. It is still never serialised.

**Checked again by:** Marker classified deviceLocal in settings_registry.dart.

**Outcome:** Fixed in #3208.

## S21-13: `docs/design/sync-spec.md`, line 1251

**Kind:** stale status · **Severity:** medium

**The text said:** not filter `deleted_at`, and no such lookup exists today.** This is a new query,

**Evidence:** packages/compendium_core/lib/src/storage/repositories/repositories.dart: _retireMissingNormalisationSkips and _retryRecordedNaturalKeys read by id with no deleted_at filter (3adcf8305, #1370; the sentence dates from 4fcdd4f93, #1119). 'All three in-scope repositories' is also stale: DifficultyLevelRepository.getById (:101) filters too, making four. 'The one place it is implemented' (line 1268) is false: ProgramRepository.getById (program_repository.dart:1181) takes includeDeleted as well.

**Checked again by:** repositories.dart lookups read; both getById methods with includeDeleted read.

**Outcome:** Fixed in #3208.

## S21-14: `docs/design/sync-spec.md`, line 1530

**Kind:** false now · **Severity:** low

**The text said:** emitted: a `shareable` float column can hold NaN or ±Infinity — `SQLite` REAL

**Evidence:** Probe with Python sqlite3 on a REAL column: NaN is stored as NULL; inf and -inf are stored as real. The rejection rule itself is right (sync/canonical_json.dart:141 refuses both).

**Checked again by:** Python sqlite3 probe: NaN stored as NULL, inf stored as real.

**Outcome:** Fixed in #3208.

## S21-15: `docs/design/sync-spec.md`, line 1738

**Kind:** false now · **Severity:** medium

**The text said:** **A device MUST NOT publish a dance whose stored transcription it cannot

**Evidence:** packages/compendium_core/lib/src/sync/sync_storage.dart (662-663, 1289, 2996, 3371, 6915) also withholds a dance whose stored tune list cannot be decoded (UnreadableTunes); `tunesRaw`, like `figuresRaw`, is an archive key and not a shareable wire field (archive_entity_codec.dart; b2510de6c, #1391, 2026-09-24, the day after this text). Line 4755 already says 'figures or tunes'. A second implementation following 4.3 alone would publish an empty tune list. Rule short, code stricter; #1391 shows the intent.

**Checked again by:** sync_storage.dart withholds unreadable tunes (#1391).

**Outcome:** Fixed in #3208.

## S21-16: `docs/design/sync-spec.md`, line 1858

**Kind:** false now · **Severity:** medium

**The text said:** embedding controls, `U+200B` ZWSP, `U+2028`/`U+2029`, the word-joiner block, the

**Evidence:** packages/compendium_core/lib/src/util/text_sanitizer.dart _isDisallowed strips more than this list. Probe of sanitizeImportedText: U+FEFF, U+206A, U+FFF9, U+FFFE, U+FDD0, U+110BD and U+E0041 are all removed and none is listed. The list reads as complete, and 4.6 makes this transform part of byte agreement, so an implementation built from it would hash such text differently.

**Checked again by:** Read _isDisallowed in text_sanitizer.dart.

**Outcome:** Fixed in #3208.

## S22-1: `docs/design/sync-spec.md`, line 2945

**Kind:** false now · **Severity:** medium

**The text said:** 6. Persist the epoch and the resulting manifest as the new baseline, advancing

**Evidence:** The client does not persist the epoch or baseline at step 6. app/lib/src/sync/sync_coordinator.dart 2505-2578 (fresh-attach branch) only builds `baselineEntries`, uploads blobs, then calls `_runPass(continuation: true, continuationEpoch:, deferredBaseline: baselineEntries)`; `store.replaceBaseline` is called once, at ~2969, at the end of that continuation, after the manifest PUT. The doc comment on `clearEpochState` (418-422) says so on purpose: 'A fresh attach persists its epoch only with [replaceBaseline] after the union, dedupe, blob publication, and resulting manifest are complete.' Step 7 (line 2962, 'the one step 6 just persisted') repeats the claim. Observable difference: when the continuation fails, the code leaves no epoch, so the next pass is another fresh attach (local creations are not protected by the 6.4 guard); under the spec it would be a steady pass. Spec side dates from a85e01b7d (2026-08-31); code side from 8e7cc8893 (2026-09-21, the Device Sync merge). No ruling found in docs/dev/audits or in later spec amendments (searched 6.9, 6.10, 6.12, 9); spec line 3221 'A fresh attach stopped this way stays unfinished and is resumed by the next pass' agrees with the code's direction for a different failure.

**Checked again by:** replaceBaseline is called once, at the end of the continuation pass; the clearEpochState doc says so on purpose.

**Outcome:** Put to the maintainer: whether the spec should follow the app on when a joining device records its agreement. The text is unchanged. Answered on 22 December 2026: question 7 in [maintainer-decisions.md](maintainer-decisions.md).

## S22-2: `docs/design/sync-spec.md`, line 2947

**Kind:** false now · **Severity:** medium

**The text said:** and repair run **after** this, never during the union.

**Evidence:** The client runs both during a fresh attach's union. sync_coordinator.dart `_runPass` ~2302-2356 calls `repairSyncCandidate` over every local record and applies the repairs before the merge, with no `freshAttach` guard, and ~2393-2442 removes quarantined records from the local side, the peer maps and the plan before calling `_mergeEngine.plan(freshAttach: ...)`. On a fresh attach `clearEpochState` (1896-1900) has just emptied the baseline, so repair takes the no-baseline branch (sync_quarantine.dart 118-125): a future-dated local record whose body matches no peer is stamped peer+1 tick and wins the union. That is the outcome docs/design/sync.md 3296-3300 gives as the reason for the order ('so a wipe never presents a record to the missing-entry rule looking like one that was never agreed'). The spec also disagrees with itself on the quarantine half: 6.9 (line 4694 on) says a quarantined record 'MUST be excluded from the merge table and from a fresh attach's union', which is what the code does. The test 'fresh-attaches before repairing a pre-W9 dance baseline' (app/test/sync/sync_coordinator_test.dart:1435) covers the legacy-hash case only and asserts the peer's stamp was written, not the order. No ruling found.

**Checked again by:** _runPass runs repair before the union with no fresh-attach guard; quarantined records are left out of the union.

**Outcome:** Put to the maintainer: whether the spec should follow the app and repair records with impossible dates before a device joins, not after. Answered on 22 December 2026 and confirmed on 23 December: question 8 in [maintainer-decisions.md](maintainer-decisions.md).

## S22-3: `docs/design/sync-spec.md`, line 2824

**Kind:** false now · **Severity:** medium

**The text said:** Every settings key Device Sync introduces is `deviceScoped` and MUST NOT sync,

**Evidence:** There is a third exception. `sync_capabilities:<deviceId>` is a settings key Device Sync introduced (6.15, #709), it is classified `shareable` by prefix (packages/compendium_core/lib/src/privacy/settings_registry.dart:724-727, printed from `settingsPrefixClassifications`), and syncing it is its purpose. Section 6.15 says 'It is an ordinary `shareable` setting', and line 3072 lists it as shareable, so 6.1's 'with two exceptions' and 'both are forbidden from every blob' no longer cover the set. The rest of the paragraph holds: `sync_device_id` is protocolIdentifier, `sync_id` storeAddress, the other sync keys deviceScoped, and all are excluded from backups (the prefix through `kBackupSettingsDenylistPrefixes`).

**Checked again by:** classifySettingsKey: sync_capabilities: prefix is shareable.

**Outcome:** Fixed in #3208.

## S22-4: `docs/design/sync-spec.md`, line 2844

**Kind:** false now · **Severity:** low

**The text said:** `deviceScoped` (`window_frame` and `last_backup_at`) are denylisted. The

**Evidence:** Printed the registry: 41 exact keys are `deviceScoped`, not these two plus the sync keys. Others are `calendar_last_result`, `calendar_startup_failures`, `update_retirement_notice`, `no_backup_marker_written` and 29 one-time migration markers, plus the prefixes `editor_draft:` and `program_editor_draft:`. kBackupSettingsDenylist and kBackupSettingsDenylistPrefixes (app/lib/src/data/backup_service.dart:183-252) do exclude them, so the paragraph's conclusion stands; only the parenthetical is stale.

**Checked again by:** Counted 41 deviceScoped settings keys in the registry.

**Outcome:** Fixed in #3208.

## S22-5: `docs/design/sync-spec.md`, line 3063

**Kind:** false now · **Severity:** low

**The text said:** The last row exists because the two preceding ones are otherwise both

**Evidence:** The row meant is 'absent from baseline / absent from baseline -> resolve as changed/changed'. Three rows were added after it, and line 3035 calls those 'The last three rows', so 'the last row' now points at a different rule.

**Checked again by:** Read the merge table.

**Outcome:** Fixed in #3208.

## S22-6: `docs/design/sync-spec.md`, line 3069

**Kind:** stale status · **Severity:** low

**The text said:** before the next pass reach exactly this state, and 64 settings keys are

**Evidence:** Printed `settingsClassifications`: 102 exact keys are `shareable` on 3ad8968f8. The three `shareable` prefixes named are still exactly the set. The sentence carries 'counted 2026-10-15', so it was a dated count, but it is written in the present tense and nothing keeps it current.

**Checked again by:** Registry count is 102; number removed.

**Outcome:** Fixed in #3208.

## S22-7: `docs/design/sync-spec.md`, line 3127

**Kind:** stale status · **Severity:** low

**The text said:** (2026-10-11), and is the owner's to keep or reverse there.

**Evidence:** PR #1729 merged 2026-10-11T20:53:45Z (gh api pulls/1729), so there is nothing left to keep or reverse 'there'. The exception is live in SyncMergeEngine (invisible tie settled by lowest hash), and the maintainer's 2026-12-13 decision quoted in the next paragraph builds on it.

**Checked again by:** gh: PR #1729 merged 2026-10-11.

**Outcome:** Fixed in #3208.

## S22-8: `docs/design/sync-spec.md`, line 3188

**Kind:** dead reference · **Severity:** low

**The text said:** were. A manifest is peer-supplied, and §9 of the ADR makes two people

**Evidence:** docs/adr/004-device-sync-and-athenaeum.md has no numbered sections, so there is no §9 (listed every ##/### heading). The statement itself is true: the ADR's *Identity* section (line 313) allows two people to share a collection, and *Harder, and knowingly accepted* (line 1177) says 'Sharing is not collaboration. Two people on one sync ID works'.

**Checked again by:** ADR-004 has the heading and the bullet now cited; it has no section 9.

**Outcome:** Fixed in #3208.

## S22-9: `docs/design/sync-spec.md`, line 3398

**Kind:** contradicts another document · **Severity:** medium

**The text said:** design chooses a winner without reporting it.** A conflicting `updatedAt` is

**Evidence:** Contradicts 6.2 step 5 and 6.3 as amended 2026-10-02 and 2026-10-11; the code agrees with those. sync_merge.dart plans a live equal-`updatedAt` tie as `SyncMergeAction.review`, queued in `review_queue` by `refreshConflictReviews` (sync_storage.dart 1886 on); it raises an `equalUpdatedAt` report only when the tied copies are all tombstones. And a tie that differs in nothing the user is shown is settled by lowest content hash with no report, so existence is no longer 'the one place'.

**Checked again by:** sync_merge.dart queues live ties, reports tombstone ties, settles invisible ones by lowest hash.

**Outcome:** Fixed in #3208.

## S22-10: `docs/design/sync-spec.md`, line 3523

**Kind:** contradicts another document · **Severity:** low

**The text said:** divergence that is **reported** under §6.3 and never silently resolved.

**Evidence:** Same amendment as the 6.4 finding. 6.3 now queues an equal-`updatedAt` live tie for the user's choice, reports only all-tombstone ties, and settles silently (lowest hash) a tie that differs in nothing the user is shown. So condition 2's 'reported ... never silently resolved' and lines 3545-3546 ('surfaces as an equal-`updatedAt` `changed`/`changed` report under §6.3') and 3563 ('shown to surface as a §6.3 report') describe the pre-2026-10-02 rule. The safety argument still holds for the normalisation pass wherever the divergence is visible, since it surfaces as a queued choice.

**Checked again by:** As S22-9.

**Outcome:** Fixed in #3208. "never silently resolved" restored, with a dated as-shipped note.

## S23-1: `docs/design/sync-spec.md`, line 4593

**Kind:** false now · **Severity:** high

**The text said:** Fresh attach MUST run the revive-on-citation rule; without it an attaching device can land holding a record that cites a tombstone.

**Evidence:** No sync path revives a tombstoned record because an incoming record cites it. packages/compendium_core/lib/src/sync/sync_storage.dart `_missingDanceReference` (6288-) and the caller at 5712-5760 skip the live dance with `SyncReportCode.unresolvedReference` when its level/choreographer/tag/source is a tombstone in the batch or locally. The storage test 'does not retain a parent when an inbound tombstone invalidates its join' (packages/compendium_core/test/storage/sync_storage_test.dart ~3420-3465) pins it: a choreographer tombstone plus a live dance crediting it leaves the tombstone applied, the dance absent, one unresolvedReference report. So the harm the sentence names cannot happen, but by refusing the dance, not reviving: when a peer holds a deletion pending (advertising the tombstone, section 6.8) an attaching device never gets the citing dance while the hold lasts. grep for revive-on/reviv.*cit in the core sync and app sync code finds nothing. The rule is not defined in sync-spec.md either; only docs/design/sync.md ~2043-2047 and 2141-2147 define it. The spec's own limit at 3998-4003 describes the refusing behaviour. Not run as a probe; read from code and the test. No ruling found in docs/dev/audits/*/maintainer-decisions*.md.

**Checked again by:** Core and app sync code has no revive; _missingDanceReference skips the dance with unresolvedReference, and a test pins it. Read, not run.

**Outcome:** Put to the maintainer: whether an arriving dance that uses a deleted tag or author should bring it back, as the design says, or be left out and reported, as the app does. The text is unchanged. Answered on 22 December 2026: question 6 in [maintainer-decisions.md](maintainer-decisions.md).

## S23-2: `docs/design/sync-spec.md`, line 5040

**Kind:** false now · **Severity:** low

**The text said:** Every record the restore writes whose backed-up form carries no `updatedAt` — the reference kinds, settings, glossary entries and figure notes — MUST take *T* as its `updatedAt`.

**Evidence:** The list was written 2026-11-11 (#2175) and event rules were added to backups on 2026-11-24 (#2521). `BackupService._applyEventRules` (app/lib/src/data/backup_service.dart ~870-903) writes rules with `eventRules.upsertFromRestore(rule, backupCreatedAt: stamp)` and deletes the ones the backup lacks with `deleteFromRestore(id, at: stamp)`; the rule model carries no updatedAt. The code follows the general rule, but the three enumerations in this section read as complete and leave the kind out.

**Checked again by:** backup_service.dart stamps event rules at backup time and deletes those of removed searches.

**Outcome:** Fixed in #3208. Both event-rule deletion paths described.

## S23-3: `docs/design/sync-spec.md`, line 4975

**Kind:** stale status · **Severity:** low

**The text said:** Roughly 93% of that is `DedupeIndex.fuzzyMatches` re-normalizing every indexed title and author set on every call

**Evidence:** Written 2026-09-22 (e982bbbc4, #1372) in the present tense. Since 2026-10-03 (46dd647e1, #1559) `DedupeIndex` normalizes each entry once, in its constructor (packages/compendium_core/lib/src/imports/dedupe.dart 364-399, `_normalized`), so the repetition described, and the 912.8 s figure that includes it, no longer describe the code. The conclusion (quadratic, about 70 s, no fuzzy tier) stands. The measurements were not re-run.

**Checked again by:** DedupeIndex normalizes at construction since #1559.

**Outcome:** Fixed in #3208.

## S23-4: `docs/design/sync-spec.md`, line 4092

**Kind:** false now · **Severity:** low

**The text said:** the alternatives either library retained for a signature are all kept

**Evidence:** `WalkthroughSnippetLibrary._normalizeConflicts` (packages/compendium_core/lib/src/snippet/snippet_library.dart 163-183) keeps the first `kMaxSnippetConflictValues` (32, line 16) distinct values per signature, sorted. The combine in packages/compendium_core/lib/src/sync/sync_conflict_compare.dart 625-633 unions both libraries' conflicts and builds the result through that constructor, so a union of more than 32 for one signature drops the rest silently. The refusal at 4095-4098 checks the snippet count only. Needs two libraries with over 32 distinct alternatives for one signature between them; read from code, not run. The cap is deliberate: the combine's own comment (sync_conflict_compare.dart ~622) says 'the library dedupes, sorts and caps them'.

**Checked again by:** kMaxSnippetConflictValues is 32.

**Outcome:** Fixed in #3208. "all kept" restored, limit given as a dated known limit. The behaviour itself was also put to the maintainer. Answered on 22 December 2026: question 10 in [maintainer-decisions.md](maintainer-decisions.md).

## S23-5: `docs/design/sync-spec.md`, line 4599

**Kind:** false now · **Severity:** low

**The text said:** MUST be refused as malformed and reported: one record skipped, batch intact, local state unchanged.

**Evidence:** An implausibly future-dated peer blob is reported with `SyncReportCode.quarantinedRecord`, not `malformedRecord`: packages/compendium_core/lib/src/sync/sync_apply.dart 243 and app/lib/src/sync/sync_coordinator.dart 3366 (`_addPeerQuarantineReports`), whose comments say it is deliberately not `malformedRecord`. The rest of 6.9 uses 'malformed' for the `malformedRecord` code and names every other code, so a reader takes the wrong one here; `quarantinedRecord` appears nowhere under docs/. Refusal, batch and once-per-session behaviour match.

**Checked again by:** SyncReportCode.quarantinedRecord is what the code reports.

**Outcome:** Fixed in #3208. "refused as malformed" restored, with a dated as-shipped note.

## S24-1: `docs/design/sync-spec.md`, line 6426

**Kind:** false now · **Severity:** medium

**The text said:** [sync.md §Testing] (sync.md) is a superset: it carries the same tests annotated

**Evidence:** §9 has grown past sync.md's Testing section. `sed -n 4618,5363p docs/design/sync.md` (## Testing up to ## Resolved since first draft) piped to grep -c returns 0 for each of: 304, If-None-Match, Retry-After, blobs/missing, protocolIdentifier, storeAddress, whole-collection, reflect, metered, plaintext, badCertificate, floor, 501, hint, creation cap. I also listed every bullet heading in that section. So these §9 paragraphs have no counterpart there: Per-peer reflection, Kept peer manifests, Unchanged publication, Detach clean-up, Large-body requests in flight, free-space floor, per-address creation cap, plaintext refusal, certificate and metered-trigger vectors, partial-venue hint, §6.14 obligations. The sentence dates from a85e01b7d (2026-08-31).

**Checked again by:** Grepped the section 9 vectors in sync.md Testing; many are absent.

**Outcome:** Fixed in #3208.

## S24-2: `docs/design/sync-spec.md`, line 6657

**Kind:** stale status · **Severity:** medium

**The text said:** #1018 fixed that read; nothing yet stops the next one.

**Evidence:** tools/ci/check_sync_invariants.py (shipped by #1118, closed 2026-08-28) fails the build on any Drift or raw-SQL join through a soft-deletable parent without a deleted_at IS NULL predicate (module docstring lines 9-10; violations 'soft-delete-join' at ~447-477 and ~606). It runs in .github/workflows/_checks.yml:242-244 and tools/preflight.py:727-728. Its own tests are in tools/ci/test_check_sync_invariants.py (test_raw_soft_delete_join_requires_parent_filter, test_drift_soft_delete_join_requires_parent_filter). docs/design/sync-implementation.md, checkpoint C0 row, says 'That is now enforced. #1118 shipped ...'.

**Checked again by:** check_sync_invariants.py run and read; it covers only the tables it lists.

**Outcome:** Fixed in #3208 (upheld, with the finding corrected). Wording qualified for that. The two missing tables are named in the spec.

## S24-3: `docs/design/sync-spec.md`, line 7326

**Kind:** contradicts another document · **Severity:** medium

**The text said:** on the order of one expected finding per year against 500 stores from a hundred attacking addresses, and ten times that from a thousand.

**Evidence:** Same document §8: 'roughly **7** expected findings a year, and a thousand addresses give **72**' for the same 2^40, 500 stores, 100/1,000 addresses. Recomputed: 500 x 1.58e8 x 100 / 2^40 = 7.18; x1000 addresses = 71.8. The code agrees with §8: the general per-IP rate is 5 a second (server limits, pinned by the test 'shipped request-rate limits are the ones spec §5.4 states' in server/test/athenaeum_app_test.dart). §10 still carries the pre-2026-10-12 60-a-minute result (1.4).

**Checked again by:** Section 8 and the ADR amendment give the same figures.

**Outcome:** Fixed in #3208.

## S24-4: `docs/design/sync-spec.md`, line 7369

**Kind:** stale status · **Severity:** medium

**The text said:** - A privacy-policy amendment is a blocking prerequisite of shipping.

**Evidence:** Listed under '## 10. Deferred ... recorded as known', but it is done: #1115 (001e20fa2, 2026-08-28) and #1330 (b09663573, 2026-09-21) amended the policy, and docs/dev/store-submission/privacy-policy.md now covers Device Sync, the operator's plaintext access, break-glass logging and diagnostics retention. sync-implementation.md line 50 lists #1115, #1330 as W15. Sync has shipped since v0.5.0-beta and in v1.0.0.

**Checked again by:** #1115 and #1330 merged.

**Outcome:** Fixed in #3208.

## S24-5: `docs/design/sync-spec.md`, line 7367

**Kind:** stale status · **Severity:** low

**The text said:** - Alerting, retention proof, break-glass authorisation and lost-ID support are operational prerequisites of shipping, not of implementation.

**Evidence:** Reads as open prerequisites of a ship that has happened (v0.5.0-beta onward; v1.0.0 on 2026-12-21). The repository now has each procedure in docs/dev/athenaeum-operations.md: alert forwarder and alert kinds (~134-161, ~532-551), a retention exercise and a 'Lost ID' entry (~609), break-glass, and a line at ~648 to record the results. Whether each was actually exercised on the live server (sync-implementation.md W16 'Done when') is not recorded anywhere I could find in the repository, so I could not check it.

**Checked again by:** evidence/W16.md records all four exercises.

**Outcome:** Fixed in #3208 (upheld, with the finding corrected). No question needed: the reader said no record existed, but there is one.

## S24-6: `docs/design/sync-spec.md`, line 6416

**Kind:** false now · **Severity:** medium

**The text said:** A conforming implementation MUST cover at least the following.

**Evidence:** Measured against this repository's own tests, some §9 vectors have none. The code satisfies every one of these on reading; only the tests are missing. Searched all of server/test, server/deploy/smoke_test.sh, app/test/sync and packages/compendium_core/test. SERVER: (a) a {deviceId} outside ^[A-Za-z0-9_-]{1,64}$ rejected on GET/PUT/DELETE: nothing sends one (every /v1/manifests/ path in server/test uses a valid id; 'invalid device' and validateDeviceId appear in no test; code: AthenaeumStore.validateDeviceId, athenaeum_app.dart:554-558). (b) DELETE /v1/manifests/{id} 204 when no manifest ever existed, 404 when no store: the only two DELETE calls (athenaeum_manifest_refs_test.dart:212, athenaeum_server_limits_test.dart:515) delete an existing manifest. (c) server PUT of a manifest with unknown v, or a v:1 manifest with an extra top-level key, gives 400: only the unknown record kind is tested at the server (athenaeum_app_test.dart:879); a newer v is tested in the codec alone. (d) a malformed hash inside a POST /v1/blobs/missing body: only /v1/blobs/batch has it (athenaeum_blob_batch_test.dart:308-326). (e) POST /v1/blobs/missing for a hash only another store holds: only the GET half is tested (athenaeum_app_test.dart:836). CORE: (f) I1's exception proved over two databases: no such test; tools/ci/check_sync_invariants.py accepts a 'sync-invariant-exception: content-derived' comment, which is the 'claimed by declaration' mutation §9 names. (g) normalisation_skips surviving an epoch reset and a detach: sync_local_repository_test.dart never mentions the table. (h) a hard-deleted row's skip entry retired and a soft-deleted row's kept, and a live row blocked only by a tombstone: normalisation_test.dart has no tombstoned natural-key fixture. (i) a tag and a choreographer with one name both normalised: no such fixture.

**Checked again by:** Grepped and read the server and core tests for each of the nine cases; did not mutate.

**Outcome:** No change made here. The document is right; nine conformance vectors have no test. The gaps were not filed as issues when this was written, and were put to the maintainer. Answered on 22 December 2026: question 37 in [maintainer-decisions.md](maintainer-decisions.md).

## S24-7: `docs/design/sync-spec.md`, line 6121

**Kind:** false now · **Severity:** low

**The text said:** is bounded well under 0.1% of the output space

**Evidence:** generateSyncIdFromRandom (packages/compendium_core/lib/src/sync/sync_id.dart) re-rolls any phrase below the warning floor, and estimateSyncIdStrengthBits scores each distinct word once (`words.toSet()`, line 170), so a phrase with a repeated word is re-rolled too: 3 x 12.93 = 38.77 bits. Probe: 'abacus-abacus-abdomen-abdominal' gives 38.774, below the warning; 'password-abacus-abdomen-abdominal' gives 38.774, below. Over the 7,772 words the generator uses, P(a repeat) = 0.0772% and P(contains password) = 0.0515%, together about 0.13%. The paragraph names only the rank-table cause and nothing in §8 mentions repeated words. Security effect is nil (under 0.002 bits).

**Checked again by:** Recomputed: repeats 0.077%, password 0.051%, together 0.13%.

**Outcome:** Fixed in #3208.

## S24-8: `docs/design/sync-spec.md`, line 6070

**Kind:** false now · **Severity:** low

**The text said:** guarantee that the other four requirements provide.

**Evidence:** The table in the same section has six rows and is introduced by 'MUST satisfy all six of the following'. HSTS sits inside row 5, so the requirements other than HSTS number six (row 5's refusal included), not four. sync-implementation.md W16 also says 'six proxy conformance requirements'.

**Checked again by:** The table has six requirements.

**Outcome:** Fixed in #3208.

## S24-9: `docs/design/sync-spec.md`, line 6913

**Kind:** dead reference · **Severity:** low

**The text said:** this device appears in §7.1's `devices` list

**Evidence:** §7.1 (Storage) describes tables and has no `devices` list. The list is a field of the GET /v1/store response, defined in §5.2 ('| `devices` | Device ids with a manifest in this store ...'). The property itself is right.

**Checked again by:** devices is defined in 5.2.

**Outcome:** Fixed in #3208.

## S24-10: `docs/design/sync-spec.md`, line 5995

**Kind:** false now · **Severity:** low

**The text said:** Apache's `LimitRequestBody` is unlimited and enforces nothing.

**Evidence:** httpd.apache.org/docs/2.4/mod/core.html, LimitRequestBody: 'Default: LimitRequestBody 1073741824. Compatibility: In Apache HTTP Server 2.4.53 and earlier, the default value was 0 (unlimited).' The advice (set it explicitly; server/deploy/athenaeum.conf:53 sets 33554432) still holds.

**Checked again by:** Apache httpd docs: default 1073741824, unlimited before 2.4.54.

**Outcome:** Fixed in #3208.

## S24-11: `docs/design/sync-spec.md`, line 6476

**Kind:** false now · **Severity:** low

**The text said:** as all three in-scope repositories' `getById` do

**Evidence:** §4.1 counts four in-scope natural-key tables (choreographers, tags, custom_field_defs, difficulty_levels). DifficultyLevelRepository.getById (difficulty_level_repository.dart:101, added by #1221, 2026-09-09) filters deleted_at like the other three.

**Checked again by:** DifficultyLevelRepository.getById filters deleted_at.

**Outcome:** Fixed in #3208.

## S25-1: `docs/design/sync.md`, line 1128

**Kind:** contradicts another document · **Severity:** high

**The text said:** stamp `peer + 1 tick` when it does not, since only a local write can have poisoned it, so a difference from the baseline means this device edited and that edit must survive.

**Evidence:** packages/compendium_core/lib/src/sync/sync_quarantine.dart repairSyncCandidate/_bodyAgreesWithLocal: with a non-null baseline, updatedAt is rebuilt ONLY when local AND an in-window peer both match the baseline comparison hash; `else if (baseline != null)` leaves the stamp alone, so the record stays quarantined. peer+1 tick runs only when baseline == null. Spec agrees with the code: sync-spec.md §6.9 table ('with a non-null baseline but no agreeing in-window peer, remain quarantined') and the paragraph after it. Test: sync_quarantine_test.dart 'repair protects a local edit from a stale baseline peer' expects completed false. Probe: edited-since-baseline -> completed=false, updatedAt stays 2036; local matches baseline but peer moved on -> also completed=false (sync.md says adopt verbatim); all agree -> completed.

**Checked again by:** Read repairSyncCandidate and _bodyAgreesWithLocal; spec 6.9 agrees.

**Outcome:** Fixed in #3208.

## S25-2: `docs/design/sync.md`, line 611

**Kind:** false now · **Severity:** medium

**The text said:** So `device_id` never appears in a blob, appears in manifest envelopes and

**Evidence:** sync_capabilities.dart: syncCapabilityRecordKey(deviceId) = 'sync_capabilities:\<deviceId>', an ordinary `setting` record, whose key is the blob envelope's `id`. settings_registry.dart settingsPrefixClassifications classifies the prefix `shareable`; its note says 'The device id in the key is the same protocolIdentifier every manifest already carries'. Written before every pass and synced to all peers (sync-spec §6.15 'Advertising'; #709). So this device's id does travel inside a record blob.

**Checked again by:** sync_capabilities: prefix is shareable in settings_registry.dart and spec 6.15 puts the device ID in the key.

**Outcome:** Put to the maintainer: whether the privacy rule may name one exception, for the capability record whose name holds a device ID. The text is unchanged. Answered on 22 December 2026: question 9 in [maintainer-decisions.md](maintainer-decisions.md).

## S25-3: `docs/design/sync.md`, line 618

**Kind:** false now · **Severity:** medium

**The text said:** Every settings key Device Sync introduces is `deviceScoped`, with two exceptions

**Evidence:** `sync_capabilities:<deviceId>` is a settings key Device Sync introduced (#709); settings_registry.dart settingsPrefixClassifications gives it EgressClass.shareable and it is synced between devices by design (sync-spec §6.15: 'It is an ordinary `shareable` setting, classified by prefix').

**Checked again by:** As S22-3.

**Outcome:** Fixed in #3208.

## S25-4: `docs/design/sync.md`, line 1844

**Kind:** false now · **Severity:** medium

**The text said:** goes to the user's choice between the whole sets rather than to last-writer-wins

**Evidence:** The user can also combine both sets: sync_review.dart ('combineTakingOther ... combine both versions of a whole-collection'), l10n `syncConflictCombineBoth` = 'Combine both'. ADR-004 'Settings whose value is a whole collection collide as a unit', amendment 2026-10-05: 'That remaining limitation is withdrawn (@ibanner56's ruling): the user may also **combine both**'.

**Checked again by:** Spec 6.6 Conflict choices.

**Outcome:** Fixed in #3208.

## S25-5: `docs/design/sync.md`, line 1893

**Kind:** contradicts another document · **Severity:** medium

**The text said:** it is **nine tables and twenty-three columns**

**Evidence:** The sync migration was schema v25 (#901, 2026-08-11): eight tables, twenty columns. ADR-004:77 and :1242, sync-spec.md:61 and sync-implementation.md:151/:1603 all say so. `difficulty_levels` did not exist then: added by a6e4ced63 (#1221, 2026-09-09) in schema v34, which created it with its three columns (sync-spec §3.1 lists it separately). #1221 is also the commit that wrote 'nine tables and twenty-three' here.

**Checked again by:** Spec 3.1 and database.dart createTable steps; storage.md gives v42 for event_rules.

**Outcome:** Fixed in #3208.

## S25-6: `docs/design/sync.md`, line 274

**Kind:** false now · **Severity:** medium

**The text said:** - **Local references** — `dance_authors`, `dance_tags`, `custom_field_values`, `dance_sources`.

**Evidence:** storage/reference_rewrite.dart rewriteLocalReferences also moves `dance_interpreters` for a choreographer, and the rewrite covers difficulty and dance references (docs' own line 163 says so for levels). sync_storage.dart _adoptCollision then calls savedSearches.moveReferences, and _remapInboundSavedSearch remaps inbound saved searches (sync-spec §6.6 'The remap', amended 2026-11-27). An implementer following this list drops interpreter credits: `dance_interpreters.choreographer_id` is ON DELETE CASCADE (tables.dart).

**Checked again by:** tables.dart and spec 6.6.

**Outcome:** Fixed in #3208.

## S25-7: `docs/design/sync.md`, line 661

**Kind:** false now · **Severity:** medium

**The text said:** **Three of these are scoped to the store identity**, and `id_aliases` and `review_queue` are additionally scoped to the epoch

**Evidence:** The state table above it has no row for `retained_sync_fields` although the next paragraph lists it as one of 'the sync bookkeeping tables above', and the lifecycle text accounts for neither it nor `peer_manifests`. Registry: retained_sync_fields.kind/record_id/whole_record deviceScoped, .payload `shareable` + thirdParty (field_registry.dart _syncRetainedPayload). SyncLocalTransaction.clearBaseline deletes baseline_state, baseline_entries, peer_manifests, id_aliases, review_queue; clearOnDetach adds pending_deletions; retained_sync_fields survives reset, detach and restore (sync-spec §3.2 Lifecycle: 'record content, not store state: it MUST survive an epoch reset and a detach'). So four tables beside the baseline are store-scoped, and the exceptions are three (`published_records`, `normalisation_skips`, `retained_sync_fields`), not two. The missing row is also a second `shareable` payload the table hides.

**Checked again by:** clearBaseline and clearOnDetach read; field registry entries for retained_sync_fields.

**Outcome:** Fixed in #3208.

## S25-8: `docs/design/sync.md`, line 22

**Kind:** stale status · **Severity:** medium

**The text said:** The beta (C6) and ship-gate (C7) checkpoints are still outstanding.

**Evidence:** v1.0.0 stable was released 21 Dec 2026 (tag v1.0.0) with Device Sync reachable, after a public beta series (tags v0.9.x-beta, v1.0.0-beta); 3ad8968f8 (#3203) closed the roadmap's beta item. C7 is 'Ship gate ... server deployed ahead of the client release' (sync-implementation.md:1610), so the release it gates has happened. No record in docs/dev/audits or .github/tracking/adr-004 says C6/C7 were passed.

**Checked again by:** gh: v1.0.0 published 2026-12-22T04:07Z, not a prerelease; git tag --contains 8e7cc8893 gives v0.5.0-beta first. No record of a C6 judgment found in docs or .github/tracking.

**Outcome:** Put to the maintainer: whether Device Sync's beta and ship-gate checkpoints count as passed, now that it has shipped as experimental in 1.0.0. The text is unchanged. Answered on 22 December 2026: question 5 in [maintainer-decisions.md](maintainer-decisions.md).

## S25-9: `docs/design/sync.md`, line 1809

**Kind:** false now · **Severity:** low

**The text said:** it is stored per record on all eleven syncable kinds

**Evidence:** Twelve kinds: sync_record_kind.dart SyncRecordKind has 12 values, `eventRule` included; tables.dart EventRules has existenceAt; 12 tables carry the column. This document's own 'Twelve kinds produce blobs' and sync-spec.md:1653 agree.

**Checked again by:** As S06-3; the count is dropped.

**Outcome:** Fixed in #3208.

## S25-10: `docs/design/sync.md`, line 1813

**Kind:** stale status · **Severity:** low

**The text said:** Because nothing has shipped, this lands in envelope `v: 1` rather than bumping the version — there is no deployed client that could receive a blob without it.

**Evidence:** Device Sync has shipped (engine merged by #1328, 2026-09-21; v1.0.0 on 2026-12-21). sync_codec.dart syncWireVersion doc: 'Bump only when the current value has shipped in a release.' A reader could take this as leave to change v:1 in place.

**Checked again by:** CONTRIBUTING.md Versioned formats; v1.0.0 has shipped.

**Outcome:** Fixed in #3208.

## S25-11: `docs/design/sync.md`, line 1050

**Kind:** stale status · **Severity:** low

**The text said:** This is stated as a check to implement rather than assumed: `_dtOrNull` validates only ISO-8601 parseability

**Evidence:** The check is implemented: sync_quarantine.dart syncQuarantineWindow = 24h and SyncQuarantineClassifier; sync_coordinator.dart _addPeerQuarantineReports / filterSyncQuarantinedCandidates apply it to every peer's records. `_dtOrNull` (archive_codec.dart:1255) is still as described, so only 'a check to implement' and 'no date range check exists today' are stale.

**Checked again by:** SyncQuarantineClassifier in sync_quarantine.dart.

**Outcome:** Fixed in #3208.

## S25-12: `docs/design/sync.md`, line 690

**Kind:** stale status · **Severity:** low

**The text said:** Telling those two apart needs a read that ignores `deleted_at`, which does not exist in any of the three repositories today

**Evidence:** The lookup exists: repositories.dart _retireMissingNormalisationSkips reads `SELECT 1 FROM <table> WHERE <pk> = ?` with no deleted_at filter and retires only absent rows. The scope is no longer three tables either: database.dart naturalKeyNormalisationColumns names four (difficulty_levels.label added), plus settings.value_json and any JSON column that cannot be canonicalised (recordNormalisationSkip doc, three reasons).

**Checked again by:** As S20-9.

**Outcome:** Fixed in #3208.

## S25-13: `docs/design/sync.md`, line 993

**Kind:** dead reference · **Severity:** low

**The text said:** the v23 fixture confirms it empirically: `dances.updated_at` for 2026-01-01T00:00:00Z is the integer `1767225600`

**Evidence:** No v23 database fixture is in the tree (`git ls-files | grep fixture`: only v40.sqlite, v41.sqlite and below_floor_v39.sqlite; v23 survives only as drift_schema_v23.json, which holds no rows). kMinSupportedSchemaVersion = 40. The fact holds: v41.sqlite dances.updated_at is 1795176000, seconds.

**Checked again by:** git ls-files: only v40 and v41 fixtures remain.

**Outcome:** Fixed in #3208.

## S25-14: `docs/design/sync.md`, line 86

**Kind:** stale status · **Severity:** low

**The text said:** because a future prefix classified `shareable` would otherwise resolve to nothing and be dropped from sync

**Evidence:** No longer hypothetical: settings_registry.dart settingsPrefixClassifications holds three `shareable` prefixes: `program_template:` (#2337), `saved_search:` (#2325), `sync_capabilities:` (#709).

**Checked again by:** Three shareable prefixes in the registry.

**Outcome:** Fixed in #3208.

## S26-1: `docs/design/sync.md`, line 2141

**Kind:** false now · **Severity:** high

**The text said:** **Fresh attach runs the revive-on-citation rule too.**

**Evidence:** The rule is not implemented on either path. packages/compendium_core/lib/src/sync/sync_storage.dart validateInboundReferences (~5712) sets allowTombstonedReferences only for a record that is itself a tombstone; for a live dance _missingDanceReference (~6288-6560) demands a live target, else reports unresolvedReference and the record is not applied. The only revival code there cancels a pending deletion when a peer's live copy wins (~5764); the only pending_deletions writers are _storePendingDeletion (~6165, an inbound tombstone held by a citation) and the identity remap (~4714, 4742). Existing test in packages/compendium_core/test/storage/sync_storage_test.dart 'does not retain a parent when an inbound tombstone invalidates its join' (3410) applies a tombstoned choreographer and a dance citing it in one batch and expects: tombstone applied, dance NOT stored, unresolvedReference; 'does not resolve references to tombstoned inbound parents' (3187) agrees. Read, not run (the native sqlite asset is not available to a bare probe). git log -S found no decision dropping the rule.

**Checked again by:** Core and app sync code has no revive; _missingDanceReference skips the dance with unresolvedReference, and a test pins it. Read, not run.

**Outcome:** Put to the maintainer: whether an arriving dance that uses a deleted tag or author should bring it back, as the design says, or be left out and reported, as the app does. The text is unchanged. Answered on 22 December 2026: question 6 in [maintainer-decisions.md](maintainer-decisions.md).

## S26-2: `docs/design/sync.md`, line 3976

**Kind:** contradicts another document · **Severity:** medium

**The text said:** So **before overlaying, the receiver drops any inbound key not classified

**Evidence:** sync-spec.md 6.7 (~4296): 'A field the receiver does not sync is kept, not dropped and not applied', stored in retained_sync_fields and shared back; ADR-004 amendment of 2026-10-12, decided by the maintainer. The code agrees with the spec: sync/sync_retained_fields.dart partitionInboundRecordBody; probe put a venue contact1Email into the retained part. Still never applied, so the security property stands.

**Checked again by:** partitionInboundRecordBody read; spec 6.7.

**Outcome:** Fixed in #3208.

## S26-3: `docs/design/sync.md`, line 3992

**Kind:** contradicts another document · **Severity:** medium

**The text said:** `settingsClassifications` and **refuse anything not `shareable`**, independently

**Evidence:** Same spec 6.7 rule: a setting this build does not sync is kept whole, not refused. Probe: partitionInboundRecordBody for update_auto_check returns wholeRecord true; sync_storage.dart ~6150 stores it with wholeRecord: true and applies nothing. Keys in syncWithdrawnSettingKeys are dropped.

**Checked again by:** isRetainableSettingKey refuses the two transport keys; withdrawn settings are dropped.

**Outcome:** Fixed in #3208.

## S26-4: `docs/design/sync.md`, line 3342

**Kind:** contradicts another document · **Severity:** medium

**The text said:** Everything else that the existing `DedupeIndex` flags is **deferred for review**.

**Evidence:** sync-spec.md 6.10 'Why there is no fuzzy tier (amended 2026-09-22)': the requirement was removed by decision; ADR-004:604 carries the same amendment. Code agrees: sync/sync_merge.dart planFreshAttachDedupe groups on exact normalizeTitle only; same title with different choreography goes to review.

**Checked again by:** Spec 6.10 records the removal (#1355).

**Outcome:** Fixed in #3208.

## S26-5: `docs/design/sync.md`, line 2316

**Kind:** false now · **Severity:** medium

**The text said:** keep §4.1 alive: it composes NFC and sanitisation in the order §4.6 rules out,

**Evidence:** storage/shareable_text.dart normalizeShareableText returns nfc(sanitizeShareableText(value)), the order 4.6 requires, corrected by #1137 (closed 2026-09-01). The one-time pass also shipped (repositories.dart _normaliseShareableTextIfNeeded, ~1341). sync-spec 4.6 itself says #1137 corrected the order.

**Checked again by:** #1137; _normaliseShareableTextIfNeeded.

**Outcome:** Fixed in #3208.

## S26-6: `docs/design/sync.md`, line 3385

**Kind:** false now · **Severity:** medium

**The text said:** There is no `review_queue` table in `tables.dart` today.

**Evidence:** storage/tables.dart:927 class ReviewQueue has exactly the columns listed at 3395; app sync_review_screen.dart and sync_conflict_sheet.dart are the review surface.

**Checked again by:** review_queue table and sync_review_screen.dart exist; no document links the old heading.

**Outcome:** Fixed in #3208.

## S26-7: `docs/design/sync.md`, line 4099

**Kind:** false now · **Severity:** medium

**The text said:** with a tap-through to the setting, so the data-usage decision is made once and

**Evidence:** app/lib/src/widgets/sync_now_action.dart (~149, 185) shows a snackbar with text only; app_en.arb commonSyncMeteredBlocked: 'Turn that setting off in Settings to sync now.' In Settings, device_sync_section.dart _routeToWifiSetting (360) scrolls to the tile. No snackbar action exists. sync-spec 6.12 (5116-5117, 7192-7193) also says a manual attempt on a metered connection 'routes to the setting', which only the Settings entry point does.

**Checked again by:** sync_now_action.dart shows a text-only snackbar; only the Settings section scrolls to the switch.

**Outcome:** Put to the maintainer: whether the toolbar message about a metered connection should link to the setting. The text is unchanged. Answered on 22 December 2026: question 13 in [maintainer-decisions.md](maintainer-decisions.md).

## S26-8: `docs/design/sync.md`, line 3600

**Kind:** false now · **Severity:** low

**The text said:** This rule is only universally applicable because of the record model: all

**Evidence:** 'all eleven syncable kinds' (3600-3601): SyncRecordKind has twelve values since eventRule (#2340); this document's glossary (lines 40, 108-110) already lists it.

**Checked again by:** As S25-9.

**Outcome:** Fixed in #3208.

## S26-9: `docs/design/sync.md`, line 2978

**Kind:** false now · **Severity:** low

**The text said:** not lexicographic, and there is no SHA-256 anywhere in `packages/`. "Reuse the

**Evidence:** sync/canonical_json.dart:24 sha256Hex; also used in imports/ical_feed.dart. The layer this paragraph calls 'entirely new code' has shipped.

**Checked again by:** sha256Hex in canonical_json.dart.

**Outcome:** Fixed in #3208.

## S26-10: `docs/design/sync.md`, line 3527

**Kind:** false now · **Severity:** low

**The text said:** devices that each set `theme_mode` create the same id independently; 47 of

**Evidence:** Probe over settingsClassifications: 102 exact keys have egress shareable and 88 carry the _preference classification, plus three shareable prefix entries.

**Checked again by:** As S22-6.

**Outcome:** Fixed in #3208.

## S26-11: `docs/design/sync.md`, line 3701

**Kind:** false now · **Severity:** medium

**The text said:** `upsert`/`create` — `ChoreographerRepository.upsert` is a bare

**Evidence:** serialization/archive_service.dart ArchiveRestorer passes at: causalAt (restoreStampFor(backupCreatedAt), 176) and calls syncLocal.clearForRestore (218, 230), which drops the baseline, then revalidates pending deletions. ChoreographerRepository.upsert now refuses collisions, adopts tombstones and stamps existence. The same section's 'What a restore stamps' (3762) contradicts this paragraph.

**Checked again by:** ArchiveRestorer calls clearForRestore in its transaction.

**Outcome:** Fixed in #3208.

## S26-12: `docs/design/sync.md`, line 3316

**Kind:** false now · **Severity:** medium

**The text said:** 2. the shared `choreographyFingerprint` contract — form, formation,

**Evidence:** imports/dedupe.dart _choreographyFields (11-34) also has mixer, figuresRaw and tunesRaw, and _formationFingerprint ignores improper. Dances differing only in mixer are not merged.

**Checked again by:** _choreographyFields read.

**Outcome:** Fixed in #3208.

## S26-13: `docs/design/sync.md`, line 3364

**Kind:** false now · **Severity:** low

**The text said:** caught by the punctuation rule, which turns it into a **space**. `résumé` folds

**Evidence:** imports/dedupe.dart _foldDiacritics runs nfc() first (886-889; #1024, closed 2026-08-22). Probe: normalizeTitle of NFD résumé returns 'resume', not 're sume'.

**Checked again by:** #1024 normalises inside the fold.

**Outcome:** Fixed in #3208.

## S26-14: `docs/design/sync.md`, line 3216

**Kind:** contradicts another document · **Severity:** medium

**The text said:** `422` should never occur in normal operation. It fires only when a client bug

**Evidence:** This document's 4057-4061 and sync-spec 6.12 say a 422 in practice means the app is newer than the server; ADR-004 amended the same way 2026-10-02. Code agrees: app/lib/src/sync/sync_failure.dart SyncFailureCause.rejected.

**Checked again by:** Spec 7.2 and sync-implementation S3.

**Outcome:** Fixed in #3208.

## S26-15: `docs/design/sync.md`, line 3233

**Kind:** false now · **Severity:** low

**The text said:** endpoint URL, the sync ID, paired-device count and last-sync status in one place.

**Evidence:** app/lib/src/screens/settings/device_sync_section.dart, read to the end of its tile list: endpoint, phrase, last-sync status and an 'Other devices' tile with a fixed subtitle; no device count.

**Checked again by:** No device count in the Device Sync settings section.

**Outcome:** Fixed in #3208.

## S26-16: `docs/design/sync.md`, line 2004

**Kind:** false now · **Severity:** low

**The text said:** **`TagRepository.delete` relies on the FK cascade** to clear `dance_tags` — its

**Evidence:** storage/repositories/tag_repository.dart delete doc (462-470): the default path tombstones and deliberately leaves dance_tags in place, and reads filter the tag out; ReferenceEditRepository.deleteTag strips the joins on a user delete.

**Checked again by:** TagRepository.delete doc and tombstone path read.

**Outcome:** Fixed in #3208.

## S26-17: `docs/design/sync.md`, line 2229

**Kind:** contradicts another document · **Severity:** low

**The text said:** 1. **It is the only schema change in the whole programme.** Getting it out of the

**Evidence:** Contradicted by this document's 3396-3397 ('a schema change beyond the sync migration') and ADR-004's Consequences, which limits it to 'the only change to the schema of tables that have already shipped' and counts six new sync-local tables; retained_sync_fields came later (v39).

**Checked again by:** Spec 3.2 tables are new.

**Outcome:** Fixed in #3208.

## S26-18: `docs/design/sync.md`, line 2056

**Kind:** dead reference · **Severity:** low

**The text said:** device indefinitely, and the user is not told why. See the Consequences section.

**Evidence:** grep 'Consequences' in sync.md and sync-spec.md: only this line. The section is in docs/adr/004-device-sync-and-athenaeum.md:1165.

**Checked again by:** ADR-004 has a Consequences heading; link checker passes.

**Outcome:** Fixed in #3208.

## S27-1: `docs/design/sync.md`, line 5399

**Kind:** stale status · **Severity:** high

**The text said:** Nothing below is resolved; what has changed is that filing them no longer presumes an agreement that had not been given.

**Evidence:** v1.0.0 has shipped and most of what follows is resolved. Boot invariant: server/lib/src/athenaeum_config.dart AthenaeumConfig.fromEnvironment throws when no pepper is configured (test 'refuses to build a config when no pepper is configured', server/test/athenaeum_config_test.dart:35). Quota and sweeper alerts: server/lib/src/athenaeum_app.dart emits quota_exhaustion, capacity_exhaustion and sweep_failure, mailed by server/deploy/athenaeum-alert-email. Retention: test 'sweep removes stores past the rolling disuse TTL' (server/test/athenaeum_store_test.dart:492) and the live exercise recorded 2026-09-09 in .github/tracking/adr-004/evidence/W16.md. Break-glass approval process: docs/dev/athenaeum-operations.md:52. Lost ID: docs/dev/athenaeum-operations.md:609 and docs/user/faq.md 'I've lost my sync phrase.'. Still open: 422/409 alerting (S27-2), log bypassable, pepper rotation, steady-state dance dedupe. I did not find a server-side version-skew signal; docs/dev/athenaeum-operations.md handles it by release order.

**Checked again by:** Checked each prerequisite: store sweep test, pepper length check, alert kinds, operations guide, W16 evidence, FAQ.

**Outcome:** Fixed in #3208.

## S27-2: `docs/design/sync.md`, line 5467

**Kind:** contradicts another document · **Severity:** medium

**The text said:** - **`422` has nowhere to be loud.** The design calls it a loud failure; on the client it surfaces, on the server nothing pages anyone.

**Evidence:** The sentence is still true, but the heading says 'real before shipping' and the product shipped. The only alert kinds in server/lib/src/athenaeum_app.dart are quota_exhaustion, capacity_exhaustion and sweep_failure, and server/deploy/athenaeum-alert-email forwards only those three. A 422 is only recorded in diagnostic_events (_recordFailure / _logBlobFailure). No alert exists for a 422 or 409 rate. Issue #794, which proposed these, was closed 2026-08-03 as prematurely filed, with its content moved into this section. I found no recorded decision to ship without them.

**Checked again by:** Only quota_exhaustion, capacity_exhaustion and sweep_failure alerts exist.

**Outcome:** Put to the maintainer: whether the server should send an alert when it refuses many uploads. The fact that it is open is now stated; whether to build it is a question. Answered on 22 December 2026: question 14 in [maintainer-decisions.md](maintainer-decisions.md).

## S27-3: `docs/design/sync.md`, line 4673

**Kind:** false now · **Severity:** high

**The text said:** - **Inbound apply rejects present non-shareable keys** — a hand-built blob carrying `contact1Email` (the **wire** spelling, which is the point) is stripped by the receiver, not merely by the server.

**Evidence:** Since #1732 (2026-10-11) a field this build knows but keeps private is not stripped: partitionInboundRecordBody (packages/compendium_core/lib/src/sync/sync_retained_fields.dart) puts it in the retained part, stored in retained_sync_fields and merged back into bodies the device publishes. It never reaches the private column. Probe run: a venue body with contact1Email gave known={name}, retained={contact1Email}, and mergeRetainedFields returned both. Tests: 'a field this build knows but keeps private' (test/sync/sync_retained_fields_test.dart:104) and 'a field this build keeps private is kept, not written into its own private column' (test/storage/sync_retained_fields_storage_test.dart:140). Recorded as the maintainer's decision in sync-spec.md section 6.7 (about lines 4300-4309).

**Checked again by:** As S26-2.

**Outcome:** Fixed in #3208.

## S27-4: `docs/design/sync.md`, line 4676

**Kind:** false now · **Severity:** medium

**The text said:** - **A peer cannot push a non-shareable setting** — applying a `setting` blob for `update_auto_check` is refused client-side.

**Evidence:** partitionInboundRecordBody for a setting with settingsKey update_auto_check returned refusedPath=null, whole=true (probe run): the record is kept whole and unapplied in retained_sync_fields, not refused. update_auto_check is backup-only local state (packages/compendium_core/lib/src/privacy/settings_registry.dart:560), so the peer's value never takes effect. The protection holds; the described mechanism and assertion do not. A search for update_auto_check found it in no file under packages/compendium_core/test or app/test/sync.

**Checked again by:** As S26-3.

**Outcome:** Fixed in #3208.

## S27-5: `docs/design/sync.md`, line 4646

**Kind:** false now · **Severity:** high

**The text said:** - **A fresh-attach tie is reported, not swallowed** — two devices attach holding the same id with different bodies and identical `updatedAt`; assert neither body is applied over the other, that both devices report the divergence, and that a following steady pass reports it again.

**Evidence:** By the maintainer's 2026-10-02 ruling a live tie the user can tell apart is queued in review_queue for a choice, and converges once someone decides. packages/compendium_core/lib/src/sync/sync_merge.dart _resolve returns _Resolution.review for it; only ties between tombstones (and ties in fields a newer build syncs) are still reported. Test 'an equal-time peer tie is queued for the user and does not advance the baseline' (app/test/sync/sync_coordinator_test.dart:5408). ADR-004 (amended 2026-10-02, about line 405) and sync-spec.md section 10 (about line 7330) agree with the code.

**Checked again by:** As S22-9.

**Outcome:** Fixed in #3208.

## S27-6: `docs/design/sync.md`, line 4561

**Kind:** false now · **Severity:** medium

**The text said:** `decodeArchive` catches `on Exception` and deliberately lets Dart `Error`s escape, on the reasoning that an `Error` signals a bug.

**Evidence:** packages/compendium_core/lib/src/serialization/archive_codec.dart _decodeList (line 559) now wraps ArgumentError as ArchiveContentValidationException and records it as a skipped entry. Added by #1300 (commit 3fbf735cb, 2026-09-18). PartialDate.parse still throws ArgumentError for all five listed inputs (probe run), but they no longer escape decodeArchive.

**Checked again by:** archive_codec.dart records ArgumentError since #1300.

**Outcome:** Fixed in #3208.

## S27-7: `docs/design/sync.md`, line 4556

**Kind:** false now · **Severity:** medium

**The text said:** Text arriving from a peer is passed through `sanitizeImportedText`, exactly as imported text is.

**Evidence:** admitSyncInboundCandidate (packages/compendium_core/lib/src/sync/sync_admission.dart) refuses a peer body that sanitising or normalising would change, with SyncReportCode.nonCanonicalWireBody; it does not clean it as import does. sync-spec.md section 6.9 forbids silent repair, and this document's own lines 5537-5545 explain why the receiver must not rewrite text.

**Checked again by:** admitSyncInboundCandidate refuses with nonCanonicalWireBody.

**Outcome:** Fixed in #3208.

## S27-8: `docs/design/sync.md`, line 4168

**Kind:** contradicts another document · **Severity:** medium

**The text said:** CREATE TABLE manifests ( id_key TEXT NOT NULL, device_id TEXT NOT NULL, etag TEXT NOT NULL, written_at INTEGER NOT NULL, body BLOB NOT NULL, PRIMARY KEY (id_key, device_id) );

**Evidence:** server/lib/src/athenaeum_schema.dart athenaeumTableSchemas has epoch in manifests and blob_refs and in both primary keys, uploaded_at in blob_refs, and the further tables manifest_refs, indexed_manifests, deletion_jobs and blob_deletion_jobs. sync-spec.md:5647-5677 agrees with the code on the first three points. This document's own text (4130-4133, 5761-5784, and the uploaded_at test at 5338) also relies on the missing columns.

**Checked again by:** Compared with spec 7.1; block replaced by a pointer.

**Outcome:** Fixed in #3208.

## S27-9: `docs/design/sync.md`, line 4581

**Kind:** stale status · **Severity:** medium

**The text said:** found and fixed once in the ContraDB search path (#765), still open in the update-manifest fetcher (#784)

**Evidence:** #784 closed 2026-08-04. app/lib/src/update/update_fetcher.dart sets followRedirects = false (line 162) and re-checks isAllowedArtifactHost on every hop (lines 154, 176).

**Checked again by:** update_fetcher.dart validates each hop (#784).

**Outcome:** Fixed in #3208.

## S27-10: `docs/design/sync.md`, line 4416

**Kind:** false now · **Severity:** low

**The text said:** Two `shareable` registry keys are **never emitted at all** — `dance_authors.position` and `dance_sources.position`, whose ordering rides implicitly in the array order.

**Evidence:** The exception list in packages/compendium_core/lib/src/sync/wire_mapping.dart (about lines 322-327) also has dance_interpreters.position, classified _choreography like the other two in field_registry.dart:922.

**Checked again by:** Three join tables carry position.

**Outcome:** Fixed in #3208.

## S27-11: `docs/design/sync.md`, line 4554

**Kind:** contradicts another document · **Severity:** low

**The text said:** | Request rate | per-IP and per-store | Brute force. |

**Evidence:** The same document (5937-5963) and sync-spec.md sections 5.4 and 8 say the request limits do not bound guessing: a refused guess is still answered, and the bound rests on identifier entropy alone.

**Checked again by:** Spec 8.

**Outcome:** Fixed in #3208.

## S28-1: `docs/user/authoring.md`, line 134

**Kind:** false now · **Severity:** high

**The text said:** The box stays open after each figure so you can keep going: type, Enter, type,

**Evidence:** app/lib/src/widgets/figure_list_editor.dart _addFigure (line 719): with Free-text entry off (the default) it calls widget.onAdd() and opens one structured row; the box that stays open is the free-text composer, opened only when _freeTextEnabled. The Finish adding button (danceEditorFreeTextFinish, line 1578, _finishFreeText) and the blank-Enter close are only in that composer. Choosing a move (_selectMove) opens no further row; the next one needs Add figure again or Ctrl/Cmd-Enter (_commitAndOpenNext, line 677). Lines 139-143 (Save adds the typed line, the draft keeps it) are the composer's pending line too: with Free-text entry off, a Move box is settled by PendingMoveTextController, which applies only exact names (the guide's own lines 160-167 say so) and is not in the draft. The section describes the default flow (line 67 sends Free-text readers elsewhere), so a reader on default settings looks for a button that is not there.

**Checked again by:** figure_list_editor.dart _addFigure, _commitAndOpenNext and the free-text composer: Finish adding and the stay-open box exist only with Free-text entry on.

**Outcome:** Fixed in #3223. Moved both paragraphs under Free-text entry; the default flow now says how to go on.

## S28-2: `docs/user/authoring.md`, line 1001

**Kind:** contradicts another document · **Severity:** medium

**The text said:** set and turn single, Partner R shoulder round, circle left half way), never

**Evidence:** Ran parseFreeTextFigureEntry with danceForm ecd: 'star through' -> star_through (contra), 'give and take' -> give_and_take (contra). packages/compendium_core/lib/src/imports/free_text_entry.dart parseFreeTextFigureEntry reads a line English can't read with the lending forms' grammars, contra then square. The same guide says so at lines 918-926 ('`star through` in an English dance gives the contra one'); the code agrees with that passage. 'never as contra moves; anything it can't read exactly is kept as you typed it' predates borrowing (#2270).

**Checked again by:** Ran parseFreeTextFigureEntry in an English dance: star through and give and take come back as contra moves.

**Outcome:** Fixed in #3223.

## S28-3: `docs/user/authoring.md`, line 1024

**Kind:** false now · **Severity:** medium

**The text said:** - In rights and lefts or a circular hey, passes in brackets such as

**Evidence:** packages/compendium_core/lib/src/imports/ecd_figure_parser.dart _withPassList: 'if (changes is! int || changes != passes.length) return unread'. Ran it: 'rights and lefts (PR, NL, PR, NL)' and 'circular hey (PR, NL, PR, NL)' set nothing and keep the passes as the note; '4 changes of rights and lefts (PR, NL, PR, NL)' gives 'starting with partner by the right'. Changed by #3043 (2ea65473c, 16 Dec 2026), which updated docs/design/imports.md but not the guide.

**Checked again by:** Read _withPassList and ran it: the pass list is applied only with a matching stated count, otherwise kept as the note.

**Outcome:** Fixed in #3223.

## S28-4: `docs/user/authoring.md`, line 1134

**Kind:** false now · **Severity:** medium

**The text said:** If any part can't be read as a

**Evidence:** Ran parseFreeTextFigureEntry in a contra dance: 'circle left; foo bar' -> one circle with note 'foo bar'; 'neighbors swing; bananas' -> swing with note 'bananas'; 'ladies chain; smile at your partner' -> chain with that note. Not one unrecognized figure. The claim holds for an unread first part, for lists of three or more parts ('circle left; turn alone; foo bar' -> custom), for English ('set; foo bar' -> custom) and square dances, and for a list with a shorthand (lines 1210-1212).

**Checked again by:** Ran it in contra, English and square dances. 'circle left; smile' becomes a note, but 'swing; bananas' and 'half hey; smile' stay unrecognized.

**Outcome:** Fixed in #3223 (upheld, with the finding corrected). The proposed wording was too absolute; the guide now says it can become a note.

## S28-5: `docs/user/authoring.md`, line 184

**Kind:** false now · **Severity:** low

**The text said:** [progresses] (./glossary.md#progression) on. Moves that can carry the

**Evidence:** app/lib/src/widgets/figure_list_editor.dart _buildProgressionToggle (line 4328) shows the same switch, labelled only 'Progression', on every top-level figure whatever its move; the row menu's Mark progression is likewise unconditional. MoveDef and the taxonomies have no such property (grep 'progress' in packages/compendium_core/lib/src/taxonomy finds only the progressedPlace destination and copy code), and no l10n string says a move can carry the progression.

**Checked again by:** _buildProgressionToggle is called unconditionally in all four figure editors.

**Outcome:** Fixed in #3223. Deleted the sentence.

## S28-6: `docs/user/authoring.md`, line 188

**Kind:** false now · **Severity:** medium

**The text said:** A figure 8 or a poussette can go a quarter, half, three quarter or full way,

**Evidence:** Lines 188-211 describe contra's figures as if they were every type's. packages/compendium_core/lib/src/taxonomy/ecd_taxonomy.dart: ecd_figure_eight and ecd_poussette take fraction quarter/half/threeQuarter/full/unspecified, with no 'other' and no amount (dumped by probe), so an English dance offers no 'other amount…'. ecd_forward_and_back's formation is only linesOfThree/Four/Five/Six and inARing, with no custom (line 1192); sq_forward_and_back has only who, goBack and beats. Pass type and the who/direction required before saving (requiredOnEntry) exist only on contra's pass_through (contra_taxonomy.dart 614-650); English and square pass through have neither. The next paragraph (balance) does tell the types apart, and lines 88-89 say an English dance's pass through is its own figure.

**Checked again by:** Dumped the parameters of the three forms: other/amount, custom formation and requiredOnEntry exist only on the contra figures.

**Outcome:** Fixed in #3223.

## S28-7: `docs/user/authoring.md`, line 454

**Kind:** false now · **Severity:** low

**The text said:** a square dance shows five more fields here:

**Evidence:** app/lib/src/screens/dance_editor/dance_editor_form.dart _squareFields line 1276: 'if (controller.squareKind == SquareKind.main)' guards the Singing call control, so a Break or Patter shows four fields.

**Checked again by:** _squareFields shows Singing call only when the kind is main.

**Outcome:** Fixed in #3223.

## S28-8: `docs/user/authoring.md`, line 947

**Kind:** false now · **Severity:** low

**The text said:** Any move's own name typed on its own works, whatever your dialect: hey, mad

**Evidence:** Ran every shipped move and listed alias name through parseFreeTextFigureEntry in its own form. All contra and square names read; three English names do not: 'hand turn', 'face' and 'bending the line' become unrecognized figures in an English dance. So does `hey`, the sentence's first example, in an English dance (the English figure is named 'hey for three').

**Checked again by:** Ran every form's own move names through the parser: hand turn, face and bending the line are not read in English.

**Outcome:** Fixed in #3223. The parser does not read "bending the line" when it is typed; the guide says "most". Not filed as an issue when this was written.

## S28-9: `docs/user/authoring.md`, line 478

**Kind:** false now · **Severity:** low

**The text said:** you. Every type of dance has the same fields in it: the rows, the **Meter**,

**Evidence:** app/lib/src/screens/dance_editor/dance_editor_form.dart line 1691: 'if (!freeForm && (!named || controller.phraseFocusNode.hasFocus))' hides the Phrase structure text field once an English dance's phrases are named. The guide says only that named phrases take the rows' place (501-502), and at 527-528 offers typing names into the field with no word that it goes away once they are named.

**Checked again by:** dance_editor_form.dart hides phrase-field once phrases are named.

**Outcome:** Fixed in #3223.

## S29-1: `docs/user/glossary.md`, line 238

**Kind:** contradicts another document · **Severity:** medium

**The text said:** A [backup] (#backup-and-restore) and [Device Sync] (#device-sync) copy the whole library.

**Evidence:** The entry defines the library as collection, programs and settings. A backup carries all of it, Device Sync does not: field_registry.dart classes choreographers.email/location/deceased as EgressClass.deviceLocal, venue address and contact fields are not synced (l10n venueEditorPartialSyncHint: 'This venue's address and contact fields below stay on this device'), and docs/user/device-sync.md 'What stays on each device' lists several settings too (App language, Reduce motion, Perform stage theme and text size, calendar address, update settings). The code agrees with device-sync.md.

**Checked again by:** docs/user/device-sync.md "What stays on each device".

**Outcome:** Fixed in #3227 (upheld, with the finding corrected). "a few details and settings", not "private details", which that page does not say. The entry now also states the backup's device-specific exceptions and Skip unused imported dances, from backup-portability.md and device-sync.md.

## S29-2: `docs/user/custom-figures.md`, line 294

**Kind:** false now · **Severity:** low

**The text said:** (Where the app's figure is an English one and yours is English too, such as *Swing* or *Circle*, yours is marked **Rename needed** instead.)

**Evidence:** app/lib/src/screens/glossary/custom_figure_detail.dart ~606-616: for any figure not made for contra, ownFigures = shippedTaxonomies.ownTaxonomy(nameForm), and no switch is offered when that form's own figures have the name. That covers square as well as English: a probe of the square ownTaxonomy listed 21 calls including sq_swing, sq_circle and sq_do_si_do. A square figure of yours named Swing is marked Rename needed with no two choices, which the sentence says happens only for English.

**Checked again by:** custom_figure_detail.dart: ownFigures is the figure's own form for English and square alike.

**Outcome:** Fixed in #3223.

## S29-3: `docs/user/glossary.md`, line 319

**Kind:** contradicts another document · **Severity:** low

**The text said:** Its beats are the total of its figures', and must fit in the phrase it starts in.

**Evidence:** True for contra only. An English or square sequence can state its own length: app/lib/src/widgets/figure_list_editor.dart _buildSequenceSpan (~3380-3445) shows 'Bars for all' (English) or 'Beats for all' (square), and its steps may then have no timing of their own. docs/user/authoring.md ('Bars for a whole sequence', ~1476-1503) says the same.

**Checked again by:** sequence_span.dart; sequenceExceedsPhrase applies to stated lengths too; authoring.md.

**Outcome:** Fixed in #3227.

## S29-4: `docs/user/custom-figures.md`, line 311

**Kind:** false now · **Severity:** low

**The text said:** A line that holds a value or a group of dancers the app's figure doesn't have keeps its wording as plain text; the confirmation says so.

**Evidence:** custom_figure_detail.dart 316-334: the confirmation adds userFigureSwitchConfirmKeepsWording only when figure.form is ecd and it has a dancerSet/dancerPair parameter, and the string speaks only of 'a group of dancers that {name} doesn't have'. A line kept as text because of a value (for example an option since removed from your figure) is not mentioned, nor is any such line for a contra or square figure.

**Checked again by:** custom_figure_detail.dart keepsWording is ECD-only and needs a dancer parameter.

**Outcome:** Fixed in #3223.

## S30-1: `docs/user/imports.md`, line 557

**Kind:** false now · **Severity:** medium

**The text said:** 3. Choose the file with **Choose a CSV file…**, then **Continue**.

**Evidence:** app/lib/src/screens/import_review_screen.dart ~4784-4788: the input step's button (key import-continue) is labelled l10n.importReviewReviewButton, 'Review import' in app_en.arb, for every source. 'Continue' (importCsvContinue, key csv-continue) exists only on the later mapping step, so there is no Continue to press at step 3.

**Checked again by:** import_review_screen.dart: the import-continue button is labelled importReviewReviewButton, "Review import".

**Outcome:** Fixed in #3223.

## S30-2: `docs/user/imports.md`, line 742

**Kind:** false now · **Severity:** medium

**The text said:** 3. Choose the file with **Choose a text or Markdown file…**, then **Continue**.

**Evidence:** Same as S30-1: the button on the input step reads 'Review import' (importReviewReviewButton).

**Checked again by:** import_review_screen.dart: the import-continue button is labelled importReviewReviewButton, "Review import".

**Outcome:** Fixed in #3223.

## S30-3: `docs/user/imports.md`, line 158

**Kind:** false now · **Severity:** medium

**The text said:** If you paste an address the app recognizes, it selects the matching source for you.

**Evidence:** app/lib/src/screens/import_review_screen.dart: picking a source in the dropdown sets _sourceManuallySelected = true (~4420), and the URL field's onChanged then skips detectSourceForUrl (~4640-4643; the field's doc comment ~360-364 says a manual choice always wins). Step 2 of this same list tells the reader to choose the source, so by step 3 a pasted address no longer switches it; a wrong choice is refused at Fetch.

**Checked again by:** _sourceManuallySelected stops detectSourceForUrl after a manual pick.

**Outcome:** Fixed in #3223. Fixed both places.

## S30-4: `docs/user/imports.md`, line 1444

**Kind:** false now · **Severity:** low

**The text said:** (tick **Also link back to "…" as a related dance** to link the two)

**Evidence:** app/lib/src/screens/import_review_screen.dart line 304: _RowChoice.linkBack defaults to true, so the box is already ticked when the variation choice is made (DedupeResolution.variation in dedupe.dart also documents 'defaults on'). A reader who 'ticks' it turns the link off.

**Checked again by:** _RowChoice.linkBack defaults to true.

**Outcome:** Fixed in #3223.

## S30-5: `docs/user/imports.md`, line 1361

**Kind:** false now · **Severity:** low

**The text said:** **Import and edit** on its row imports that one dance straight away and opens it in the editor.

**Evidence:** app/lib/src/screens/import_review_screen.dart: the button is built only when _effectiveSharedBundle == null (~5865) and _editRow returns early for a shared bundle (~2622), so no row of a shared program or a file carrying a bundle has it; it is also disabled while the row is at Skip (~5875). Lines 1319-1321 say the screen 'works the same whichever source you pick'.

**Checked again by:** The button is absent for a shared bundle, for ambiguous title candidates, and disabled at Skip.

**Outcome:** Fixed in #3223 (upheld, with the finding corrected). Worded generally, because a shared program is not the only case.

## S30-6: `docs/user/imports.md`, line 217

**Kind:** false now · **Severity:** low

**The text said:** *That URL points to a network location that cannot be imported from.*

**Evidence:** app/lib/l10n/app_en.arb importErrorBlockedHost: 'That URL points to a network location the app can't import from. Check the URL and try again.' The quoted message no longer exists.

**Checked again by:** app_en.arb importErrorBlockedHost.

**Outcome:** Fixed in #3223.

## S30-7: `docs/user/imports.md`, line 1635

**Kind:** false now · **Severity:** low

**The text said:** - **From a list of titles** you already have written down: see

**Evidence:** app/lib/l10n/app_en.arb: the Import program menu's items are 'From title list' (importFromTitleList), 'From ContraDB' (importFromContraDb) and 'From calendar' (importFromCalendar). The three bullets sit under 'These live in the **Import program** menu' in the bold this guide uses for labels, but no item reads that way.

**Checked again by:** app_en.arb importFromTitleList, importFromContraDb, importFromCalendar.

**Outcome:** Fixed in #3223.

## S30-8: `docs/user/imports.md`, line 297

**Kind:** false now · **Severity:** medium

**The text said:** The app records the collection's name and version on each dance, so you can always see where it came from.

**Evidence:** What is stored is the catalog id and version, not the name: PublishedCollectionAdapter.fetch (packages/compendium_core/lib/src/imports/published_collection.dart:282-283) sets externalId '\<collectionId>/\<danceId>' and sourceVersion. Neither is shown: the dance page's _ProvenanceLine (app/lib/src/screens/dance_detail_screen.dart ~2019-2032) prints only 'via Published collections' and the license, and no file in app/lib/src outside l10n reads provenance.sourceVersion. A reader with two collections cannot see which one a dance came from.

**Checked again by:** _ProvenanceLine shows only the source label and license; sourceVersion is read nowhere in app/lib/src.

**Outcome:** Fixed in #3223. Dropped the recording claim rather than restating it.

## S31-1: `docs/user/perform.md`, line 352

**Kind:** false now · **Severity:** low

**The text said:** changed elsewhere since Perform opened. Perform now shows the latest version,

**Evidence:** app/lib/l10n/app_en.arb:9967 performProgramChangedElsewhere = "This program had changed elsewhere since Perform mode opened. Perform mode now shows the latest version, with your change." (shown by _showNewerProgram in app/lib/src/screens/perform_program_screen.dart). The guide presents the sentence in italics as the app's message (lines 351-353) but drops 'mode' twice.

**Checked again by:** app_en.arb performProgramChangedElsewhere.

**Outcome:** Fixed in #3223.

## S31-2: `docs/user/programs.md`, line 856

**Kind:** false now · **Severity:** low

**The text said:** **Show phrase labels** (the text-fields button)

**Evidence:** app/lib/src/screens/program_editor_screen.dart:4797-4808: icon Icons.category_outlined, selectedIcon Icons.text_fields, isSelected _showMatrixPhrases (false at line 645). While the button says 'Show phrase labels' it shows the shapes icon; the text-fields icon appears only once labels are on, when the tooltip is 'Show presence glyphs' (app_en.arb programsMatrixHidePhrasesSemantic). Same in app/lib/src/screens/combined_programs_screen.dart (combined-matrix-toggle-phrases).

**Checked again by:** program_editor_screen.dart: category_outlined icon while off, text_fields while on, and the tooltip changes.

**Outcome:** Fixed in #3223.

## S31-3: `docs/user/programs.md`, line 553

**Kind:** false now · **Severity:** low

**The text said:** - Four optional times under **More details**; see [Times] (#times).

**Evidence:** _buildMoreDetails in app/lib/src/screens/program_editor_screen.dart:5853-5998: the collapsed More details panel holds Venue, Band, Caller, Dancer level, Times, Notes, Pay, Status, Perform dialect and Hide alternates. The list (lines 547-577) says 'under More details' only for the times and Pay, so by contrast it places Venue, Notes, Band, Status and the rest outside the panel, where a reader will not find them. Only the title and event date are outside. Misleading by implication, not a literally false sentence.

**Checked again by:** _buildMoreDetails in program_editor_screen.dart holds every listed field but the date.

**Outcome:** Fixed in #3223.

## S31-4: `docs/user/getting-started.md`, line 103

**Kind:** false now · **Severity:** low

**The text said:** search box at the top of **Collection** or **Programs**.

**Evidence:** With the bottom bar, Programs has no search box: app/lib/src/screens/programs_list_screen.dart:959-965 shows a search IconButton (programs-search), which opens a programs-only quick search (AppShellState._searchPrograms -> openSearch(programsOnly: true)). docs/user/collection.md:1037-1041 describes it correctly ('the search button at the top of Programs').

**Checked again by:** programs_list_screen.dart: a search button, not a box.

**Outcome:** Fixed in #3223.

## S32-1: `docs/user/settings.md`, line 418

**Kind:** false now · **Severity:** medium

**The text said:** **Arrive by** is never shared.

**Evidence:** Only the set-list text and PDF leave it out. A program share file carries it: compendium_archive_import.dart:187 (and its comment, 'Arrive by included ... a guest caller receiving the program needs to know when to arrive (#2350)'); app/test/export/share_private_fields_test.dart:93 expects arrivalMinute to survive sharing; field_registry.dart programs.arrival_minute is shareable, with a note that share files carry it and that the .ics event notes carry it too (maintainer ruling 2026-11-22, #2350).

**Checked again by:** program_text.dart and program_pdf.dart omit it; field registry marks programs.arrival_minute shareable; programs.md already says a program file carries it.

**Outcome:** Fixed in #3223.

## S32-2: `docs/user/settings.md`, line 47

**Kind:** false now · **Severity:** low

**The text said:** An entry below says when a setting belongs to this device only.

**Evidence:** The Device Sync entries (settings.md:879-885) don't say it, yet all three are device-scoped: sync_enabled, sync_wifi_only and sync_exclude_imports, 'never syncs or travels in a backup' (docs/dev/data-classification.md:683,685,689, generated from field_registry.dart).

**Checked again by:** data-classification.md: all three sync settings are device-scoped and not restored from a backup.

**Outcome:** Fixed in #3223.

## S32-3: `docs/user/settings.md`, line 553

**Kind:** false now · **Severity:** low

**The text said:** "Checked at startup 22 Nov: 2 new events"

**Evidence:** calendar_settings_tiles.dart _lastResultText formats the date with formatEventDate, which always includes a year and is all-number by default (regional_formats.dart; custom patterns need a year too). '22 Nov' cannot be shown. settings.md:100-101 itself says System default always shows the year in all-number form.

**Checked again by:** _lastResultText uses formatEventDate, which includes the year.

**Outcome:** Fixed in #3223.

## S32-4: `docs/user/settings.md`, line 588

**Kind:** false now · **Severity:** low

**The text said:** On a phone the cards sit in two columns (one at larger text sizes).

**Evidence:** theme_screen.dart _CardWrap: only built-in cards use themeCardWidth with two columns; custom cards pass allowTwoColumns: false ('it never shares a phone row').

**Checked again by:** theme_screen.dart passes allowTwoColumns: false for custom cards.

**Outcome:** Fixed in #3223.

## S32-5: `docs/user/settings.md`, line 1133

**Kind:** false now · **Severity:** low

**The text said:** **View licenses** — the full license texts:

**Evidence:** The list that follows reads as complete but omits two bundled-code licenses registered in app/lib/src/licenses.dart:99-104: mdb-reader (MIT) and iconv-lite (MIT), both used by the Dance Organiser importer.

**Checked again by:** licenses.dart _bundledCodeLicenses registers mdb-reader and iconv-lite.

**Outcome:** Fixed in #3223.

## S32-6: `docs/user/accessibility.md`, line 269

**Kind:** false now · **Severity:** low

**The text said:** The settings lists you can reorder — matrix columns, difficulty levels and custom-field choices — have the same

**Evidence:** The list reads as complete, but ReorderMoveButtons is also used by program templates and their slots (screens/settings/program_templates_screen.dart) and event rules (screens/settings/event_rules_screen.dart).

**Checked again by:** ReorderMoveButtons is used in five settings screens.

**Outcome:** Fixed in #3223 (upheld, with the finding corrected). Turned the list into examples so it cannot drift.

## S32-7: `docs/user/accessibility.md`, line 288

**Kind:** false now · **Severity:** low

**The text said:** A field with a long list (a dozen entries or more, such as months, days, numbers and currencies)

**Evidence:** AppDropdownField.filterable defaults to false (app_dropdown_field.dart:91), and these long lists never set it, or turn it off, so typing doesn't narrow them even on a computer: the dance editor's Formation (dance_editor_form.dart:1448; probe: 18 contra and 12 English shapes), the dialect editor's 'Add a dancer term…' (dialect_editor_screen.dart:1883 filterable: false; ParamVocab.dancerSets has 42), and a figure's detail drop-downs in the Collection's Advanced search (advanced_query_builder.dart:1339). The exceptions the paragraph lists are touch-only and don't name these.

**Checked again by:** filterable is unset or false on Formation, the dialect dancer-term picker and the advanced query parameter fields.

**Outcome:** Fixed in #3223.

## S33-1: `docs/user/sharing.md`, line 166

**Kind:** false now · **Severity:** medium

**The text said:** Codes are now packed tighter than in Caller's Compendium 0.11, so a longer dance fits in a code, and more dances keep the logo. A caller still on 0.11 can't open the new codes:

**Evidence:** The new code format (link version 2) shipped in v0.11.2-beta, published 2026-12-12, not in 1.0. `git show v0.11.2-beta:app/lib/src/export/dance_code.dart` has `danceLinkPrefix = 'ccdance://2/'` and `danceLinkVersion = 2`; v0.11.0-beta and v0.11.1-beta have version 1. A caller on 0.11.2 therefore makes and opens the new codes. app/CHANGELOG.md:333 (under 0.11.2) says it correctly: 'A caller on 0.11.1 or earlier can't open the new codes'. The guide's sentence was already in the v0.11.2-beta tag (docs/user/sharing.md:160).

**Checked again by:** Tags v0.11.1-beta (link version 1, no checksum) and v0.11.2-beta (version 2, checksum).

**Outcome:** Fixed in #3223. Same error in imports.md on the link check, fixed too.

## S33-2: `docs/user/sharing.md`, line 303

**Kind:** contradicts another document · **Severity:** low

**The text said:** **the plain numbered set-list line shows only the authors' names and the meter and key**

**Evidence:** The set-list line also carries the tempo and 'Counted in'. `tuneDetailsLabel` (app/lib/src/search/facet_labels.dart:110-127) joins meter, counted-in, key and tempo, and `ProgramExportMenu._tuneDetailsFor` (app/lib/src/widgets/program_export_menu.dart) passes it to both `programToPlainText` and `buildProgramPdf`. The same page says so at lines 191-195 and 200-202; the code agrees with those.

**Checked again by:** tuneDetailsLabel joins meter, counted-in, key and tempo.

**Outcome:** Fixed in #3223.

## S33-3: `docs/user/device-sync.md`, line 45

**Kind:** false now · **Severity:** medium

**The text said:** - Part of each [venue] (./glossary.md#venue): its name, event name, website, schedule, sponsor, price and notes.

**Evidence:** A venue's Time syncs too and is missing from this list, which is under 'what syncs' and reads as complete ('Part of each venue: ...'). The venue entry in packages/compendium_core/lib/src/sync/generated_sync_allow_list.dart:157 includes 'time', and wire_mapping.dart:212 has SyncWireField('time', ['venues.time']). The editor shows Time as a field separate from schedule (`venueEditorTimeLabel`). 'What stays on each device' does not name it either, so the page gives no answer for it.

**Checked again by:** venues.time is shareable in the field registry and is in the sync allow-list and wire mapping. I found no recorded ruling on listing it.

**Outcome:** Put to the maintainer: whether the guide's list of what syncs should include a venue's Time. The text is unchanged. Answered on 22 December 2026: question 18 in [maintainer-decisions.md](maintainer-decisions.md).

## S33-4: `docs/user/device-sync.md`, line 469

**Kind:** false now · **Severity:** medium

**The text said:** If the store this device syncs with has gone, the app tells you **This store is no longer there**.

**Evidence:** The dialog is shown only by `_maybeShowReplacementDialog` in app/lib/src/screens/settings/device_sync_section.dart:156, i.e. while Settings > Device Sync is open. `grep replacementPending app/lib` finds no other UI reader of `SyncController.replacementPending`. Elsewhere, an automatic sync that finds the store gone shows nothing, and the toolbar Sync now button gives only a snackbar with different words ('This store may have expired from inactivity or been removed.', app_en.arb:1456). A caller whose store expired is not told until they open that page, although syncing has stopped. The behaviour may itself be unintended, hence decision: either the guide says where the message appears, or the app should show it more widely.

**Checked again by:** The dialog is raised only from device_sync_section.dart; sync-spec requires an explanation but not where. The status line and Sync now message are separate.

**Outcome:** Put to the maintainer: where the app or the guide should say that an online store has gone. The text is unchanged. Answered on 22 December 2026: question 31 in [maintainer-decisions.md](maintainer-decisions.md).

## S33-5: `docs/user/backup-portability.md`, line 165

**Kind:** false now · **Severity:** low

**The text said:** only optional extras (custom dialects and themes, and any of your own figures, terms or notes the app can't store) can be skipped

**Evidence:** Event rules can be skipped as well and count toward the 'problems skipped' message. `BackupService._applyEventRules` (app/lib/src/data/backup_service.dart) catches `EventRuleInvalid`, skips the rule and adds a restore error; backup_document.dart:1025-1061 likewise drops an unreadable rule as a non-fatal error. Rare in practice (a damaged, hand-edited or newer file).

**Checked again by:** BackupService._applyEventRules skips an invalid rule and records an error.

**Outcome:** Fixed in #3223.

## S33-6: `docs/user/sharing.md`, line 200

**Kind:** contradicts another document · **Severity:** low

**The text said:** - **Set list only** — titles, event details, slot notes, the author, and the meter, key and tempo, with the beats an English dance is counted in (the default).

**Evidence:** The program's own Notes are printed at the end of every set list, text and PDF, and no switch leaves them out: `programToPlainText` (packages/compendium_core/lib/src/export/program_text.dart, `if (_has(program.notes))`) and `buildProgramPdf` (app/lib/src/export/program_pdf.dart, the `labels.notes` block). This page never says so, though it does for the CSV (line 487) and lists 'program notes' among what a calendar file leaves out (line 563). imports.md:1306 warns that program notes 'can appear in set lists'. Against this finding: programs.md:549 counts Notes among a program's 'event details', so the sentence is not strictly false; the risk is a caller sharing private notes unaware.

**Checked again by:** program_text.dart and program_pdf.dart both print program.notes; programs.md counts Notes among event details.

**Outcome:** Put to the maintainer: whether the sharing guide should say outright that a program's Notes print on every shared set list. The text is unchanged. Answered on 22 December 2026: question 19 in [maintainer-decisions.md](maintainer-decisions.md).

## S34-1: `docs/user/faq.md`, line 136

**Kind:** false now · **Severity:** medium

**The text said:** - **Device Sync**: see [Device Sync] (./device-sync.md).

**Evidence:** The list (line 123: 'Under **Settings ▸ Experimental**. Each one is off until you turn it on there') includes Device Sync. ExperimentalSection.build (app/lib/src/screens/settings/experimental_section.dart) renders only Repertoire, Check choreography, Suggestions, Event rules, Weekends and series, Calling cards and Developer options. Device Sync is its own section: SettingsSection.deviceSync in settings_section.dart, moved by cfbbce113 (2026-12-13, #3020). The same FAQ says Settings ▸ Device Sync at line 114.

**Checked again by:** experimental_section.dart has no Device Sync tile; settings.md gives it its own section.

**Outcome:** Fixed in #3223.

## S34-2: `docs/beta/triage-rubric.md`, line 154

**Kind:** stale status · **Severity:** medium

**The text said:** - `stable` — apply to work that will be delivered after the beta and is not guaranteed to ship before `v1.0.0`.

**Evidence:** v1.0.0 was published 2026-12-22T04:07Z (gh api releases/latest), so nothing can now ship 'before v1.0.0' and 'the post-beta milestone' (line 157) has begun. A maintainer following the rubric today cannot apply the label meaningfully. Three open issues carry it: #2356, #1423, #491.

**Checked again by:** GitHub API: v1.0.0 is published and #2356, #1423, #491 carry the label; labels.yml has the same wording.

**Outcome:** Put to the maintainer: what should happen to the `stable` issue label. The text is unchanged. Answered on 22 December 2026: question 33 in [maintainer-decisions.md](maintainer-decisions.md).

## S34-3: `docs/beta/triage-rubric.md`, line 114

**Kind:** stale status · **Severity:** low

**The text said:** (During the beta this is common, since fixes queue up between builds.)

**Evidence:** The beta before v1.0.0 is over (ROADMAP 7.3 ticked by #3203; v1.0.0 published). Fixes still queue between releases, so the reason survives but the time frame does not.

**Checked again by:** ROADMAP 7.3 is ticked and v1.0.0 is out.

**Outcome:** Fixed in #3223.

## S34-4: `docs/beta/beta-guide.md`, line 18

**Kind:** contradicts another document · **Severity:** low

**The text said:** The beta program is how we make sure new versions hold up everywhere

**Evidence:** docs/ROADMAP.md 7.3 (#3203, 2026-12-22) records 'With the app out of beta, this item is finished'; the maintainer's words quoted in #3203's body: 'no, we're out of beta now'. The guide presents a running beta program. #3203's body says leaving the guide, signup form and CONTRIBUTING unchanged was the authoring session's call, not the maintainer's. Substance (minor versions get a beta first) agrees with ROADMAP; only the framing differs.

**Checked again by:** PR #3203 body: maintainer "no, we're out of beta now"; leaving the guide unchanged was the session's call.

**Outcome:** Put to the maintainer: whether a beta program continues for each new version. The text is unchanged. Answered on 22 December 2026: question 32 in [maintainer-decisions.md](maintainer-decisions.md).

## S34-5: `docs/product/beta-recruitment.md`, line 27

**Kind:** stale status · **Severity:** low

**The text said:** **Android testers who'll join the Google Play closed test are a priority**

**Evidence:** docs/dev/store-submission/google-play.md:16-24 and 5b: the required 12 testers 'are recruited', and their 14 days run 2026-12-08 to 2026-12-22. The recruiting need this plan calls a priority that would 'directly unblock' wider release is met according to that document; what remains is the clock and the production-access application. (Whether the count held is only visible in Play Console.)

**Checked again by:** google-play.md 5b: 12 testers recruited, 14 days complete 2026-12-22 if the count held.

**Outcome:** Put to the maintainer: whether recruiting should still put Android testers first. The text is unchanged. Answered on 22 December 2026: question 34 in [maintainer-decisions.md](maintainer-decisions.md).

## S34-6: `docs/user/images/README.md`, line 21

**Kind:** false now · **Severity:** medium

**The text said:** They show the finished app's layout and content

**Evidence:** Viewed docs/user/images/settings-dialect.png: its section list is General, Collection, Program, Glossary & custom figures, Appearance, Dialect, Defaults, Updates, Diagnostics, Experimental, About. The app's list (enum SettingsSection, 'Declaration order is sidebar order') has Device Sync after Defaults and puts Experimental before Diagnostics. The shot was last retaken in 02d87a068 (#3019, 2026-12-13); cfbbce113 (#3020, same day) then added the Device Sync section. I also opened the other seven and saw no such mismatch, but did not compare them control by control with the code.

**Checked again by:** Opened the image: its section list has no Device Sync and puts Diagnostics before Experimental; settings.md lists Device Sync, then Updates, Experimental, Diagnostics.

**Outcome:** No change made here. The screenshot needs to be retaken. Not filed as an issue when this was written.

## S34-7: `docs/user/style-guide.md`, line 398

**Kind:** false now · **Severity:** low

**The text said:** GitHub would silently number them, the in-app reader would jump to the last one

**Evidence:** _AnchoredHeadingBuilder in app/lib/src/screens/user_guide/user_guide_doc_view.dart (_slugUses) gives repeats '-1', '-2' suffixes 'the way GitHub does', so #slug lands on the first; user_guide_search.dart's GuideOutline does the same. Present since 8fdff999d (#701), the commit that added the sentence. The rule itself stands: render_user_docs.py --check fails on duplicates.

**Checked again by:** _slugUses in user_guide_doc_view.dart numbers repeats, so the plain slug is the first heading.

**Outcome:** Fixed in #3223.

## S34-8: `docs/user/style-guide.md`, line 214

**Kind:** false now · **Severity:** low

**The text said:** Kept on purpose, because the space is short and they are fixed labels or names: the settings headings "Backup & restore", "Dance details & shorthands",

**Evidence:** The list of permitted '&' labels omits the Settings section title 'Glossary & custom figures' (app_en.arb settingsGlossaryTitle), which app/test/l10n/one_name_each_test.dart symbolAllowed lists first as 'fixed heading'. By the guide's wording that title breaks the rule.

**Checked again by:** one_name_each_test.dart symbolAllowed includes settingsGlossaryTitle.

**Outcome:** Fixed in #3223.

## S34-9: `docs/user/installation.md`, line 207

**Kind:** false now · **Severity:** low

**The text said:** are signed with **different keys**, so Android treats them as two > separate apps.

**Evidence:** app/android/app/build.gradle.kts:35 has one applicationId, org.callerscompendium.compendiumApp, with no flavor or suffix, for both the .apk and the Play .aab. Android therefore sees the same app with a mismatched signature and refuses the second install; they cannot sit side by side as 'two separate apps' would. The next note (0.1.0-beta.1, applicationId org.callerscompendium.compendium_app) is the case that really does install beside. docs/user/faq.md:275 has it right (Android won't install one over the other). The steps given (uninstall, then install) are correct.

**Checked again by:** build.gradle.kts has one applicationId.

**Outcome:** Fixed in #3223.

## S34-10: `docs/user/faq.md`, line 195

**Kind:** contradicts another document · **Severity:** low

**The text said:** (the App Store or TestFlight on iOS, or Google Play on Android)

**Evidence:** There is no App Store listing: docs/user/installation.md:231 'It isn't listed on the App Store'; install_kind.dart kTestFlightUrl comment 'no App Store listing exists yet'. The code agrees with installation.md.

**Checked again by:** installation.md says there is no App Store listing.

**Outcome:** Fixed in #3223.

## S34-11: `docs/user/faq.md`, line 201

**Kind:** false now · **Severity:** low

**The text said:** On desktop it can download and install the update for you, except on a portable copy

**Evidence:** On Linux handoffArtifactToOs only opens the containing folder with xdg-open and returns HandoffResult.revealed; 'never mark executable and never launch' (app/lib/src/update/artifact_handoff.dart). On macOS it opens the disk image and the user drags the app across. No platform is installed 'for you' except by the Windows installer. installation.md:314-327 describes this correctly.

**Checked again by:** artifact_handoff.dart: opens on macOS, starts on Windows, reveals on Linux.

**Outcome:** Fixed in #3223.

## S34-12: `docs/user/faq.md`, line 170

**Kind:** false now · **Severity:** low

**The text said:** A program also offers **Share program and dances**, which

**Evidence:** On Linux the item is labelled 'Save program file…' instead: program_export_menu.dart shows exportSaveProgramBundle when isBundleShareUnsupported(). docs/user/sharing.md:341 says so; the FAQ gives the other label with no platform note.

**Checked again by:** app_en.arb exportSaveProgramBundle, and sharing.md on Linux.

**Outcome:** Fixed in #3223.

## S34-13: `docs/user/installation.md`, line 51

**Kind:** stale status · **Severity:** low

**The text said:** If every release is marked that way, choose the one at the top.

**Evidence:** v1.0.0 is a published, non-prerelease release and is what releases/latest returns, so the every-release-is-a-pre-release case can no longer occur.

**Checked again by:** GitHub API releases/latest is v1.0.0, not a prerelease.

**Outcome:** Fixed in #3223.

## S34-14: `docs/beta/test-charter.md`, line 62

**Kind:** false now · **Severity:** low

**The text said:** Can you > move to the next and previous figure without looking down or fumbling?

**Evidence:** Perform mode has no figure stepping. The only next/previous controls move between program slots (app_en.arb performPreviousSlot/performNextSlot; perform_program_screen.dart), and perform_dance_screen.dart has none; every figure is on one card. grep for 'next figure|current figure|figureIndex' in app/lib/src/screens/perform_*.dart finds nothing. A tester would look for a control that isn't there.

**Checked again by:** Searched the perform_*.dart screens for next-figure and figure-index names: no hits.

**Outcome:** Fixed in #3223. Same mistake in the triage rubric's worked example, fixed too.

## S35-1: `docs/research/callersbox.md`, line 532

**Kind:** stale status · **Severity:** medium

**The text said:** updated total and per-bucket breakdown is tracked in issue #872.

**Evidence:** Issue #872 is closed (completed, 2026-08-09T00:22:10Z, "A dancer-qualified wave balance ... imports twice"). It was the folding bug, fixed by #890; it has no comments, and this document contains no re-run census. Nothing found tracks the re-run.

**Checked again by:** gh api: issue 872 closed 2026-08-09; no re-run in the document.

**Outcome:** Fixed in #3207.

## S35-2: `docs/research/callersbox.md`, line 538

**Kind:** false now · **Severity:** medium

**The text said:** the other sizes stay custom

**Evidence:** Probe: real CallersBoxAdapter on synthetic Permission:full records (throwaway scripts). `(4) Balance wave of three (NR,WL)`, `... five ...`, `... six ...`, `... eight` each import as balance{who: everyone, formation: custom, formationText: "wave of three" etc.}, the bracket kept as the note; only `wave of seven` stays custom. `Balance circular wave` (line 540 row, "stays custom") likewise gives balance{formation: custom, formationText: circular wave}; `Balance wave across` stays custom. Since taxonomy v41 (#2809; commit 50538fd48, 2026-12-12): _balanceCustomShapeAnnotation; documented in docs/design/imports.md "A balance in a shape no wave models" (~5250-5257). The same row was already updated for #3023, so it reads as current. Also "wave of two -> balance by its pair" holds for P/P2/P3/O/TB codes only; `(NR)` and `(N2R)` stay custom, as imports.md ~5442 says.

**Checked again by:** Own probe on 3ad8968f8: ran each wave size and the circular waves through CallersBoxAdapter.

**Outcome:** Fixed in #3207.

## S35-3: `docs/research/callersbox.md`, line 639

**Kind:** false now · **Severity:** medium

**The text said:** all-or-nothing: the `; face down` clause structures to nothing, so the whole line stays `custom` and the cardinal never reaches a slot.

**Evidence:** Probe: real CallersBoxAdapter on synthetic Permission:full records (throwaway scripts). `(4) Ones courtesy turn; face down` imports as courtesy_turn{who: ones} note "face down"; `(4) Partner courtesy turn (power turn); face out` as courtesy_turn{who: partners} note "power turn; face out". Neither is custom. `; face N3` fills endFacing: thirdNeighbors. The courtesy_turn.endFacing comment in contra_taxonomy.dart (~838) says the clause is the note, and tcbWithEndFacing (2026-12-12) fills the slot only from a dancer. Only `Partner courtesy turn 2; face clockwise ...` stays custom, as the stated amount keeps it whole. The closing warning (lines 641-642, "if the `;` handling is ever loosened, cardinals would start arriving at a dancer-valued param") is spent: it was loosened and cardinals do not arrive.

**Checked again by:** Own probe on 3ad8968f8: "; face down" and "; face out" become notes, "; face N3" fills endFacing.

**Outcome:** Fixed in #3207.

## S35-4: `docs/research/callersbox.md`, line 654

**Kind:** false now · **Severity:** medium

**The text said:** 7 lines say **"arky"** (roles reversed — unmodeled here, and ContraDB has no such concept either).

**Evidence:** Probe: real CallersBoxAdapter on synthetic Permission:full records (throwaway scripts). Under the heading "Wordings that stay `custom`": `(4) Neighbor arky courtesy turn` now imports as courtesy_turn{who: neighbors} note "role2 on the left, role1 on the right"; `Arky neighbor courtesy turn`, `(arky)` and `[Arky]` also structure with a note (_tcbArky, commit 794ed9030, #2848, 2026-12-10). Also `P1 partner`, `P2 partner` and `P4 partner courtesy turn` (listed at 657-658 as names "the vocabulary deliberately does not map") now give who: partners / nextPartners / fourthPartners: tcbPassPeople maps P0-P5 (taxonomy v24, #732), as line 199 of this document says. The passage was updated for `opposite neighbor` and `fives` (#2907) but not for these. Still custom, as stated: phantom partner, next corner, bottom couple, rotation amounts, a chain or promenade with its courtesy turn.

**Checked again by:** Own probe on 3ad8968f8: arky and P1/P2/P4 partner lines structure; phantom partner, next corner, bottom couple and amounts stay custom.

**Outcome:** Fixed in #3207.

## S35-5: `docs/research/callersbox.md`, line 286

**Kind:** false now · **Severity:** low

**The text said:** child that does not structure, so they correctly stay whole-custom.

**Evidence:** Probe: real CallersBoxAdapter on synthetic Permission:full records (throwaway scripts). `(4) Women star right 1/2` now structures as star{who: role2s, hand: right, places: 2}, and a synthetic `(12) Grand partner flutterwheel:` block with that child imports as a sequence titled "Grand partner flutterwheel". The two real corpus blocks were not available, so their other children are untested; the stated reason is false in any case.

**Checked again by:** Own probe on 3ad8968f8: "Women star right 1/2" is a star, and a synthetic block with it imports as a sequence.

**Outcome:** Fixed in #3207. The real corpus blocks were not available, and the text says they were not re-measured.

## S35-6: `docs/research/callersbox.md`, line 717

**Kind:** false now · **Severity:** low

**The text said:** `… form long wave [with phantoms]` x1 (`[…]` is stripped for recognition, so this one line loses its bracket exactly as a standalone `Form long wave [with phantoms]` line already does — noted for #729's audit).

**Evidence:** Probe: real CallersBoxAdapter on synthetic Permission:full records (throwaway scripts). No form tried loses its bracket now. `(4) Form long wave [with phantoms]` and `(4) Women walk forward; form long wave [with phantoms]` stay custom with the full text; `(4) Men walk forward; form long wave in center [with phantoms]` is form_a_long_wave with note "with phantoms".

**Checked again by:** Own probe on 3ad8968f8: three "with phantoms" lines keep their words.

**Outcome:** Fixed in #3207.

## S35-7: `docs/research/callersbox.md`, line 632

**Kind:** dead reference · **Severity:** low

**The text said:** down domain swing.endFacing and gate.face use.

**Evidence:** The gate param in contra_taxonomy.dart (~1409) is `endFacing`; the move has no `face` param. The same document uses other retired param names in the present tense: line 777 "`form_a_long_wave` has no `dir` param at all, and `form_short_waves` does" (now `axis`, contra_taxonomy.dart ~2290) and line 812 `pass_through{dir: across}` (now `where`, ~624). Commit 3f655d376 (2026-09-10, taxonomy v35) introduced endFacing and axis. The argument itself (travel vs wave orientation) still holds.

**Checked again by:** contra_taxonomy.dart: gate.endFacing, form_short_waves.axis, pass_through.where.

**Outcome:** Fixed in #3207.

## S35-8: `docs/research/callersbox.md`, line 503

**Kind:** stale status · **Severity:** medium

**The text said:** **Conclusions for roadmap 6.2 / 1.13:**

**Evidence:** The bullets tell the reader to contact the Caller's Box volunteers "before building the public snapshot" and what the snapshot must carry. That work is cut: docs/ROADMAP-archive.md:390 ("6.2 ... hosted snapshot - Cut: superseded by direct in-app import ... we will not ingest a full snapshot or host it for download"), :40 (1.13 superseded) and docs/design/callersbox-snapshot.md:3 ("Superseded (2026-07)"). This document never says so.

**Checked again by:** ROADMAP-archive 6.2/6.3 and callersbox-snapshot.md both say superseded or cut.

**Outcome:** Fixed in #3207.

## S35-9: `docs/research/callersbox.md`, line 1154

**Kind:** stale status · **Severity:** low

**The text said:** - Fraction of dances at each permission tier (only a crawl or the maintainers can answer).

**Evidence:** The document largely answers its own open questions. Lines 832-834: 12,001 of 16,874 fetched dances are `full` (about 71%); lines 695-697: 11,499 of 20,516 in the mirror. Lines 1158-1159 ask how much of the corpus parses, "needs a prototype parser ... (Phase 1.8 input)"; roadmap 1.8 is done (ROADMAP-archive:35) and line 1185 gives 78.94% of figures on all `full` dances at 5af19a1b.

**Checked again by:** The document's own counts.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Gave both counts of `full` (12,001 of 16,874 crawled; 11,499 of 20,516 in the mirror), as they differ: 71% and 56%.

## S35-10: `docs/research/callersbox.md`, line 11

**Kind:** false now · **Severity:** low

**The text said:** This document is ~55 KB — read the section you

**Evidence:** wc -c gives 72,557 bytes. The index omits three `###` sections: "Title punctuation and query encoding" (431), "Results-page markers and paging" (459) and "Figure-line census: cast" (1048, 104 lines). Line counts computed by script against the index: Record format 48 (44), Notation 329 (306), Grand right and left 192 (180), Search 70 (42), Permissions 657 (523), Wave-balance 73 (66), courtesy turn 88 (83), walk forward 145 (127), Coverage 41 (39). No gate maintains it: grep for section-index in tools/ and .github/ finds nothing.

**Checked again by:** Recomputed the index by script.

**Outcome:** Fixed in #3207 (upheld, with the finding corrected). Removed the KB size. All missing headings added, the small Example one included.

## S35-11: `docs/research/callersbox.md`, line 519

**Kind:** contradicts another document · **Severity:** medium

**The text said:** **24,107 files**, of which 20,516 carry redistributable figures.

**Evidence:** Lines 695-699 of the same document: 20,516 is the number of parseable records; "Only the **11,499** `full` ones carry figures at all", the other 9,017 are "metadata-only stubs with zero figures". Lines 905-907 repeat it. callersbox_adapter.dart documents the same rule (~86: `Permission: full` imports figures normally). So the figure was wrong when written, and it overstates what authors have permitted.

**Checked again by:** The denominator note and the #744 section of the same document.

**Outcome:** Fixed in #3207.

## S35-12: `docs/research/callersbox.md`, line 265

**Kind:** contradicts another document · **Severity:** low

**The text said:** **555** involve only the current-partner `P1` mapping.

**Evidence:** The table directly above (lines 260-262): 555 is the newly structured count for lines with a `P1` token at all; lines with `P1` and no other in-range `P` are 548 (916 - 368).

**Checked again by:** The table directly above the sentence.

**Outcome:** Fixed in #3207.

## S35-13: `docs/research/callersbox.md`, line 354

**Kind:** contradicts another document · **Severity:** low

**The text said:** (517 returned data — the rest are the documented ~16.5% id gaps)

**Evidence:** 383 of 900 is 42.6%, not 16.5%, so id gaps at the documented rate (line 39) cannot be the whole remainder. A likely cause, not verified, is that 517 counts dances whose figures are public (about 71% of dances, line 834). The sample cannot be rebuilt.

**Checked again by:** Arithmetic: 383 of 900 is 42.6%.

**Outcome:** Fixed in #3207.

## S35-14: `docs/research/accessibility-baseline.md`, line 144

**Kind:** false now · **Severity:** medium

**The text said:** app-chrome i18n is out of scope for v1 but must not be architecturally precluded.

**Evidence:** v1.0.0 ships the UI in six languages: app/lib/l10n has app_en, app_de, app_fr, app_ja, app_da and app_nl .arb; docs/ROADMAP.md "UI localization / multi-language - shipped (see G.8)".

**Checked again by:** app/lib/l10n holds six languages; ROADMAP says shipped.

**Outcome:** Fixed in #3207.

## S35-15: `docs/research/accessibility-baseline.md`, line 142

**Kind:** stale status · **Severity:** low

**The text said:** - Validate WCAG2ICT mapping once the stack is chosen (some criteria shift). - Decide printing/PDF export accessibility (tagged PDF?) in Phase 4 design.

**Evidence:** The stack is chosen (ADR-001, Flutter) and Phase 4 is complete (docs/ROADMAP-archive.md), so both triggers have passed. A grep of docs/ for tagged PDF and PDF/UA finds only this line, and ADR-001 does not mention WCAG2ICT. I found no record of either being done or decided.

**Checked again by:** grep of docs for WCAG2ICT and tagged PDF, and an issue search: no record of either.

**Outcome:** Put to the maintainer: whether two overdue accessibility to-dos are still wanted. The text is unchanged. Answered on 22 December 2026: question 30 in [maintainer-decisions.md](maintainer-decisions.md).

## S35-16: `docs/research/accessibility-baseline.md`, line 136

**Kind:** stale status · **Severity:** medium

**The text said:** advisory items are expected to graduate into the gate as the beta program matures (see "Recruit at least one AT-using tester" in Process requirements, above).

**Evidence:** The beta program item is closed (docs/ROADMAP.md 7.3, [x], maintainer decision 22 December 2026) and v1.0.0 is out, while docs/dev/release-checklist.md:340 still lists the NVDA, Narrator and Orca passes as "Deferred (advisory, not gating)". The stated trigger has passed with nothing graduated. A grep of docs/beta and docs/product for screen reader / assistive finds nothing, and ROADMAP 7.3 names no such tester, so line 108 has no recorded outcome.

**Checked again by:** ROADMAP 7.3 is ticked; release-checklist.md still lists NVDA, Narrator and Orca as advisory. No ruling found.

**Outcome:** Put to the maintainer: whether Windows and Linux screen-reader checks become required for a release. The text is unchanged. Answered on 22 December 2026: question 29 in [maintainer-decisions.md](maintainer-decisions.md).

## S35-17: `docs/research/accessibility-baseline.md`, line 32

**Kind:** false now · **Severity:** low

**The text said:** User-adjustable font, weight, line spacing in performance mode

**Evidence:** This is one of the "**required** in performance mode" rows. Perform offers text size only (A-/A+ and auto-size: docs/user/perform.md 117-140; ROADMAP-archive ~330 lists the persisted Perform preferences as text scale, stage mode and canonical view). A grep of app_en.arb found no control for typeface, weight or line spacing; the font strings are the About page's credits. Bold follows the OS setting (MediaQuery.boldTextOf in perform_program_screen.dart ~2450). The baseline says implementation must conform, and I found nothing recording the gap.

**Checked again by:** app_en.arb has no typeface, weight or line-spacing control; no ruling or issue found.

**Outcome:** Put to the maintainer: whether changing the font, its weight and the line spacing in Perform is still a requirement. The requirement stays, now marked not built as of 1.0.0. Whether to keep it is still the question. Answered on 22 December 2026: question 28 in [maintainer-decisions.md](maintainer-decisions.md).
