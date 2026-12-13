/// Persistence keys for app settings.
///
/// Live in `data/` so `data/` and `sync/` can import them without reaching up
/// into `screens/`. `screens/settings/settings_keys.dart` and
/// `settings_screen.dart` re-export this library so screen-side consumers keep
/// their imports. String values are unchanged.
library;

/// Key used to persist and load the app theme selection.
const String kAppThemeKey = 'theme_mode';

/// Key used to persist the "Require mark-performed for calling history" General
/// setting (ROADMAP G.2). Stored as a bool; absent/unset means off (`false`),
/// so a dance's calling history shows every program that contains it.
const String kRequirePerformedForHistoryKey = 'require_performed_for_history';

/// Key used to persist the "Require an event date" calling-history setting.
/// Stored as a bool; absent/unset means off (`false`), so a program counts
/// toward calling history whether or not it has an event date. When on, a
/// program with no event date counts nowhere history is read. AND-combined
/// with [kRequirePerformedForHistoryKey] and the caller scope.
const String kRequireEventDateForHistoryKey = 'require_event_date_for_history';

/// Keys for the four performance-tracking toggles. They decide which slots date
/// a recency window and which date the history order; they never change what
/// counts as called, which [kRequirePerformedForHistoryKey] and
/// [kRequireEventDateForHistoryKey] alone decide, and those two override these.
///
/// [kRecencyRequireEventDateKey]: bool, absent means on. Recency counts only
/// dated programs.
const String kRecencyRequireEventDateKey = 'recency_require_event_date';

/// Recency counts only slots marked performed. Bool; absent means "follow
/// [kRequirePerformedForHistoryKey]", and a stored value (either way) wins.
const String kRecencyRequirePerformedKey = 'recency_require_performed';

/// History order and Last called ignore undated programs. Bool; absent means
/// off.
const String kHistoryOrderIgnoreUndatedKey = 'history_order_ignore_undated';

/// History order and Last called ignore slots not marked performed. Bool;
/// absent means off.
const String kHistoryOrderIgnoreUnperformedKey =
    'history_order_ignore_unperformed';

/// Key used to persist the "Track calling history for all callers" General
/// setting (issue #583). Stored as a bool; absent/unset means off (`false`).
///
/// When OFF (the default) AND a default caller is configured
/// ([kDefaultProgramCallerKey] non-empty), a dance's calling history and counts
/// only include programs whose HOST caller matches that default caller (trim +
/// case-insensitive) **or** whose caller is NULL or blank (unattributed programs
/// are treated as the user's own; #850 supersedes the original #583 exclusion).
/// When ON — or when no default caller is set — history tracks every program
/// that contains the dance (an alternate only once marked performed). This
/// gate is AND-combined with
/// [kRequirePerformedForHistoryKey], never a replacement.
const String kTrackHistoryForAllCallersKey = 'track_history_for_all_callers';

/// Key used to persist the maximum number of repeated venues shown under a
/// dance's calling history. Values range from 0 (summary hidden) through 10;
/// absent or invalid values use the default of 3.
const String kVenueCallCountKey = 'venue_call_count';

/// Key used to persist and load the "auto-size Perform cards" preference
/// (ROADMAP G.1). Defaults to `true` (on) when unset.
const String kAutoSizePerformKey = 'auto_size_perform_cards';

/// The value [kAutoSizePerformKey] takes when unset or not a bool. One literal
/// for the Settings toggle and both Perform screens.
const bool kAutoSizePerformDefault = true;

/// Key used to persist the default-on "show an elapsed timer for an individual
/// dance in Perform" preference. Stored as a bool; absent/unset means on.
const String kShowIndividualPerformTimerKey = 'show_individual_perform_timer';

/// Key used to persist the default-on "confirm before leaving Perform"
/// preference. Stored as a bool; absent/unset or a non-bool
/// means on ([kConfirmPerformExitDefault]), so the close control and system
/// back ask before dropping the caller out of the stage view. Turning it off
/// makes them leave Perform at once — nothing is lost by leaving, since program
/// Perform keeps its place and clock either way.
const String kConfirmPerformExitKey = 'confirm_perform_exit';

/// The value [kConfirmPerformExitKey] takes when unset or not a bool.
const bool kConfirmPerformExitDefault = true;

/// Key used to persist the default-on "show per-slot caller notes in program
/// Perform" preference.
const String kShowProgramSlotCallerNotesKey = 'show_program_slot_caller_notes';

/// Key used to persist which **Keep** items start on in Perform's swap sheet
/// (#2346): one JSON object, read and written only by
/// `perform_swap_defaults.dart` in compendium_core
/// (`readPerformSwapDefaults`, `PerformSwapDefaults.toJson`). Unset means
/// every item on.
const String kPerformSwapDefaultsKey = 'perform_swap_defaults';

/// Key used to persist the opt-in "auto-commit program-editor changes"
/// preference. Defaults to `false`, preserving explicit-save behavior until
/// the caller enables background commits.
const String kAutoCommitProgramChangesKey = 'auto_commit_program_changes';

/// Key used to persist the in-Perform manual text scale (issue #449). Stored as
/// a number; absent/invalid means the built-in default (`kPerformDefaultScale`),
/// so a low-vision caller's manual size survives relaunch instead of resetting.
const String kPerformTextScaleKey = 'perform_text_scale';

/// Key used to persist the in-Perform dark-stage high-contrast theme toggle
/// (issue #449). Stored as a bool; absent/unset means on (`true`), matching the
/// stage-mode-on-by-default behaviour (`docs/design/ux.md` §5).
const String kPerformStageModeKey = 'perform_stage_mode';

/// Key that persisted the in-Perform "show canonical role/move tokens" toggle
/// (issue #449). Perform no longer has that toggle — Canonical is a choice in
/// its dialect quick-switch — and no longer reads or writes this key, so a
/// stored `true` cannot strand a caller in canonical wording. The key stays
/// declared, classified and in the backup schema so archives and sync peers
/// from older versions, which still write it, keep round-tripping it.
const String kPerformCanonicalViewKey = 'perform_canonical_view';

/// Key used to persist the "Ignore leading articles when sorting" setting
/// (Settings ▸ Collection ▸ Dances). Stored as a bool; absent/unset means on (`true`), so the dance
/// list alphabetizes titles with a leading article ("the"/"a"/"an") ignored.
const String kSortIgnoreArticlesKey = 'sort_ignore_articles';

/// Key used to persist the "colour-named dances tint the theme" easter egg
/// (issue #307). Stored as a bool; absent/unset means off (`false`), so the
/// feature is strictly opt-in.
const String kColourDanceThemeKey = 'colour_dance_theme';

/// Key used to persist the "venue entity mode" General setting. Stored as a
/// bool; absent/unset means off (`false`), so programs use the simple free-text
/// venue field by default. When on, the program editor swaps that field for a
/// picker over reusable [Venue] records (address/contacts/schedule). The toggle
/// is entry/display-mode only: `Program.venue` and `Program.venueId` persist
/// independently so flipping it is lossless in both directions.
const String kVenueEntityModeKey = 'venue_entity_mode';

/// Key used to persist the "Free-text entry" dance-authoring toggle (issue
/// #419). Stored as a bool; absent/unset means off (`false`), so free-text
/// entry is strictly opt-in. When on, adding a NEW figure opens a single
/// free-text field (routed through the shared core parser) instead of a blank
/// structured draft. An existing figure still opens structured, but Enter on
/// Move-box text that matches no move replaces it with the parsed line, and a
/// new dance with no saved starting template begins empty (#1177).
const String kFreeTextEntryKey = 'free_text_entry';

/// Idempotency latch for the one-time disclosure shown when a user creates
/// their first custom field, informing them that custom field values travel
/// with the collection in exports and shares (issue #780). Presence of the key
/// (see [SettingsRepository.contains]) is the latch — set once, on the first
/// successful field save, and never consulted for its value.
const String kCustomFieldSharingDisclosureKey =
    'custom_fields.sharing.disclosed';

/// Opt-out latch (a bool) for the retired on-launch prompt that offered to
/// convert dances tagged "ECD" to English dances. No longer read or written by
/// this version; the key stays in the backup settings schema and the privacy
/// registry so older builds and backups that still carry it round-trip it.
const String kEcdConvertPromptDismissedKey = 'ecd_convert_prompt_dismissed';

/// Key used to persist the set of [CollectionTileField]s the user wants shown
/// on each collection dance row (issue #767). Stored as a JSON list of field
/// name strings; absent/unset means all fields are visible, so existing users
/// see no change until they adjust the preference.
const String kCollectionTileVisibleFieldsKey = 'collection_tile_visible_fields';

/// Key used to persist the set of [DanceShareField]s included when a
/// program/dance is shared, copied, or exported to PDF (issue #1434). Stored
/// as a JSON list of field name strings; absent/unset means the default set,
/// [DanceShareField.allExceptTunes]: every field the renderers emitted
/// unconditionally before this preference existed, plus `music` (meter, key
/// and Barnes), with `tunes`, `hook` and `sources` opt-in. A saved list keeps
/// only what it names, so a field added after it was saved stays off.
const String kProgramDanceShareFieldsKey = 'program_dance_share_fields';

/// Key used to persist the filter sections the user has hidden from the
/// Collection page's Filters panel and the dance picker (issue #1419). Stored as
/// a JSON list of opaque section-id strings (see `CollectionFacetIds` and
/// `customFieldFacetId`). Unlike [kCollectionTileVisibleFieldsKey] this lists
/// what is **hidden**, so unset, empty or unreadable means every filter is
/// shown and a filter added later is visible by default.
const String kCollectionHiddenFacetsKey = 'collection_hidden_facets';

/// Key used to persist the Programs "flag exact beat overlap only" setting
/// (issue #962). Stored as a `bool`; **unset means on** (`true`) — the product
/// default this issue changed the matrix's same-figure collision check to. A
/// dance's programming matrix flags a same-figure collision with a
/// strictly-adjacent dance only when the move's beat SPAN actually overlaps,
/// rather than merely starting in the same named phrase (A1/A2/B1/B2…). When
/// `false`, the matrix falls back to the original (#582) phrase-bucket check.
const String kMatrixExactBeatCollisionKey = 'matrix_exact_beat_collision';

/// Key used to persist the app-wide program-matrix **column configuration**
/// (issue #935) — hidden/reordered/renamed built-in columns plus user-defined
/// parameterized/compound columns. Stored as the JSON object produced by
/// `MatrixColumnConfig.toJson()`; absent/unset (or any value the codec rejects)
/// means the empty config, which reproduces today's default matrix exactly.
///
/// A working preference: it describes how the user likes their matrix laid out,
/// the same on any device they own, so it is classified `_preference` and
/// **travels in local backups** — validated on restore against the codec (see
/// `backup_settings_schema.dart`) so a malformed blob can never reach the app.
const String kProgramMatrixColumnsKey = 'program_matrix_columns';

/// Key used to persist the address of the store this device syncs with
/// (`EgressClass.storeAddress`). It is generated or entered locally, never
/// adopted from a peer, and never included in backup files or sync record
/// content.
const String kSyncIdKey = 'sync_id';

/// The Athenaeum server this installation pairs and syncs with, chosen in the
/// pairing form. Absent means not paired. Device-local, never synced
/// (a synced endpoint would let one device silently redirect another) and
/// never in a backup file.
const String kSyncEndpointKey = 'sync_endpoint';

/// Key used to persist the current attachment's Device Sync routing
/// identifier. It is minted locally for each attachment, erased when the device
/// detaches, and never adopted from a peer or included in backup files. A
/// device backup copies it with the database; on Android and iOS start-up
/// erases a copy restored from a backup this build or a later one took
/// (`restored_copy_check.dart`, spec §3.3).
const String kSyncDeviceIdKey = 'sync_device_id';

/// Device-local set of salted, slow verifiers for every store address this
/// device has completed a publication against. Salted and slow so the marker
/// cannot be turned back into the address it stands for. It is never included
/// in backup files or sync record content.
const String kSyncLastUsedFingerprintKey = 'sync_last_used_fingerprint';

/// Whether the user has turned Device Sync on. Absent means off. This is
/// per-installation consent: it never syncs and never travels in a backup
/// file, so restoring one never turns sync on (spec §6.1). A device backup
/// copies it with the database; on Android and iOS start-up turns it off in a
/// library it recognises as restored from one (`restored_copy_check.dart`,
/// spec §3.3).
const String kSyncEnabledKey = 'sync_enabled';

/// `true` once this library has started on an Android or iOS build that keeps
/// a marker file outside device backup (`restored_copy_check.dart`, spec §3.3).
/// Absent means no such build has started with this library yet: a fresh
/// install, or the first start after updating to one. The flag present and the
/// marker missing is how a library restored from a device backup is told
/// apart, so it is written only after the marker. Device-scoped: never synced
/// and never in a backup file. A device backup copies it with the database,
/// which is the point.
const String kNoBackupMarkerWrittenKey = 'no_backup_marker_written';

/// *Sync only on Wi-Fi*. Absent means on (spec §6.12). Device-local, never
/// synced and never in a backup file.
const String kSyncWifiOnlyKey = 'sync_wifi_only';

/// Per-device upload-budget toggle for imported dances (spec §6.1). Absent
/// means off. Device-local, never synced and never in a backup file.
const String kSyncExcludeImportsKey = 'sync_exclude_imports';

/// UTC ISO-8601 time of this installation's last completed sync pass, shown on
/// the status surface and used for the approaching-expiry warning. Device-local,
/// never synced and never in a backup file.
const String kSyncLastSuccessAtKey = 'sync_last_success_at';

/// Key used to persist the Experimental "Repertoire" switch (#2357). Stored as
/// a bool; absent/unset means off (`false`), so Collection's More actions menu
/// offers no Repertoire item.
const String kShowRepertoireDashboardKey = 'show_repertoire_dashboard';

/// Key used to persist the Experimental "Check choreography" switch (#1031,
/// ADR-008 §5.6). Stored as a bool; absent/unset means off (`false`), so
/// neither a contra dance's details nor the editor show a choreography check.
const String kCheckChoreographyKey = 'check_choreography';

/// Key used to persist the "Show pay" Programs setting (issue #2355). Stored as
/// a bool; absent/unset means on (`true`), so the program editor's Pay field
/// and the summary's pay line show. Off hides both; it is display-only and
/// never clears or changes a program's stored pay.
const String kShowProgramPayKey = 'show_program_pay';
