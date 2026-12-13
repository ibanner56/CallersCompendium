import 'calendar_import_settings.dart' show kCalendarFeedUrlKey;
import 'calendar_startup.dart'
    show kCalendarLastResultKey, kCalendarStartupFailuresKey;
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import '../editor/editor_draft_codec.dart' show kDanceEditorDraftKeyPrefix;
import '../editor/program_editor_draft_codec.dart'
    show kProgramEditorDraftKeyPrefix;
import '../diagnostics/error_log.dart' show logCaughtError;
import 'backup_document.dart';
import 'backup_io.dart'
    show BackupExportTooLargeException, BackupSaver, kMaxBackupFileBytes;
import 'backup_reminder.dart';
import 'backup_settings_schema.dart';
import 'custom_theme.dart';
import 'custom_themes_controller.dart';
import 'dialect_library_controller.dart';
import '../update/update_config.dart' show kUpdateRetirementNoticeKey;
import 'settings_keys.dart'
    show
        kNoBackupMarkerWrittenKey,
        kSyncDeviceIdKey,
        kSyncEnabledKey,
        kSyncEndpointKey,
        kSyncExcludeImportsKey,
        kSyncIdKey,
        kSyncLastSuccessAtKey,
        kSyncLastUsedFingerprintKey,
        kSyncWifiOnlyKey;
import 'window_service.dart' show kWindowFrameKey;

/// App-side name for the denylist entry below; the storage-owned constant has
/// the same value and remains the migration source of truth. The settings
/// classification ratchet (`test/data/settings_classification_test.dart`)
/// recognises any `\w*Key` declaration and already sees the storage-owned
/// constant directly, so this duplicate is not what keeps the ratchet aware of
/// the key — it exists only to give [kBackupSettingsDenylist] a name to
/// reference below.
const String kTaxonomyV33CanonicalRebuildDoneKey =
    '__taxonomy_v33_canonical_rebuild_done__';
const String kTaxonomyV34CanonicalRebuildDoneKey =
    '__taxonomy_v34_canonical_rebuild_done__';
const String kTaxonomyV35FigureNormalizationDoneKey =
    '__taxonomy_v35_figure_normalization_done__';

/// App-side name for the one-shot modifier-container canonical/FTS rebuild
/// marker's denylist entry; the storage-owned constant remains the migration
/// source of truth. See the note above [kTaxonomyV33CanonicalRebuildDoneKey]
/// for why this duplicate exists.
const String kModifierContainerCanonicalRebuildDoneKey =
    '__modifier_container_canonical_rebuild_done__';

/// App-side name for the one-shot taxonomy v37 canonical/FTS rebuild marker's
/// denylist entry; the storage-owned constant remains the migration source of
/// truth. See the note above [kTaxonomyV33CanonicalRebuildDoneKey] for why
/// this duplicate exists.
const String kTaxonomyV37CanonicalRebuildDoneKey =
    '__taxonomy_v37_canonical_rebuild_done__';

/// App-side name for the one-shot taxonomy v38 canonical/FTS rebuild marker's
/// denylist entry; the storage-owned constant remains the migration source of
/// truth. See the note above [kTaxonomyV33CanonicalRebuildDoneKey] for why
/// this duplicate exists.
const String kTaxonomyV38CanonicalRebuildDoneKey =
    '__taxonomy_v38_canonical_rebuild_done__';

/// App-side name for the one-shot taxonomy v39 canonical/FTS rebuild marker's
/// denylist entry; the storage-owned constant remains the migration source of
/// truth. See the note above [kTaxonomyV33CanonicalRebuildDoneKey] for why
/// this duplicate exists.
const String kTaxonomyV39CanonicalRebuildDoneKey =
    '__taxonomy_v39_canonical_rebuild_done__';

/// App-side name for the one-shot ECD taxonomy canonical/FTS rebuild marker's
/// denylist entry; the storage-owned constant remains the migration source of
/// truth. See the note above [kTaxonomyV33CanonicalRebuildDoneKey] for why
/// this duplicate exists.
const String kEcdTaxonomyCanonicalRebuildDoneKey =
    '__ecd_taxonomy_canonical_rebuild_done__';

/// App-side name for the one-shot square taxonomy canonical/FTS rebuild
/// marker's denylist entry, as [kEcdTaxonomyCanonicalRebuildDoneKey] is ECD's.
const String kSquareTaxonomyCanonicalRebuildDoneKey =
    '__square_taxonomy_canonical_rebuild_done__';

/// App-side name for the one-shot ECD taxonomy v2 canonical/FTS rebuild
/// marker's denylist entry, as [kEcdTaxonomyCanonicalRebuildDoneKey] is v1's.
const String kEcdTaxonomyV2CanonicalRebuildDoneKey =
    '__ecd_taxonomy_v2_canonical_rebuild_done__';

/// App-side name for the storage-owned one-shot repair marker's denylist
/// entry; the core constant remains the migration source of truth. See the
/// note above [kTaxonomyV33CanonicalRebuildDoneKey] for why this duplicate
/// exists.
const String kCallersBoxRollAwayRoleRepairDoneKey =
    '__callersbox_roll_away_role_repair_done__';

/// App-side name for the storage-owned one-shot `roll_away` half-sashay
/// rewrite marker's denylist entry (#2736); see the note above
/// [kTaxonomyV33CanonicalRebuildDoneKey] for why this duplicate exists.
const String kRollAwayPreV41HalfSashayRepairDoneKey =
    '__roll_away_pre_v41_half_sashay_repair_done__';

/// App-side name for the storage-owned one-shot repair marker of Caller's Box
/// stay-put `roll_away` figures imported before taxonomy v41 (#2736); see the
/// note above [kTaxonomyV33CanonicalRebuildDoneKey] for why this duplicate
/// exists.
const String kCallersBoxRollAwayStayPutRepairDoneKey =
    '__callersbox_roll_away_stay_put_repair_done__';

/// App-side name for the storage-owned one-shot derived-index repair marker's
/// denylist entry (#1346). The core constant
/// ([normalisationDerivedIndexRepairDoneKey]) remains the migration source of
/// truth; see the note above [kTaxonomyV33CanonicalRebuildDoneKey] for why
/// this duplicate exists.
///
/// Denylisted for the same reason as its siblings, and with one extra
/// consequence worth naming: the repair recomputes *derived* rows from the
/// source rows in the same database. Carrying the marker into a restore would
/// tell a machine that has never run the repair that it already has.
const String kNormalisationDerivedIndexRepairDoneKey =
    '__normalisation_derived_index_repair_done__';

/// Settings keys that are NOT carried in a backup's `app.settings` map.
///
/// Four reasons a key is excluded:
/// - **structurally represented** — contra's dialect library and custom themes
///   travel in their own typed sections of the [BackupDocument], so their raw
///   settings blobs would be redundant (and could disagree with the typed
///   sections): [kCustomDialectsKey], [kActiveDialectRefKey],
///   [kActiveDialectKey], [kCustomThemesKey], [kActiveCustomThemeKey]. The
///   other dance forms' dialect libraries ([customDialectsKeyFor]) are not
///   listed: they travel in `app.settings` like any preference, checked by
///   the restore schema, and their library reads them entry by entry.
/// - **installation state / backup metadata** — geometry and backup bookkeeping
///   that
///   must not travel between machines or be rewritten by restoring an old file:
///   [kWindowFrameKey], [kLastBackupAtKey], and every one-time migration /
///   repair marker `ensureMigrated` writes. The reminder *cadence*
///   (`backup_reminder_cadence`) is deliberately not here: it is a preference
///   (off / weekly / monthly) and the reminder fires from [kLastBackupAtKey],
///   which is the value that must stay local. It was denylisted from G.5
///   (#167) until the 2026 audit found it `shareable` in the registry and
///   "must not travel" here at once; the registry's reading was kept. Fourteen of
///   those are named through app-side `k…` duplicates declared above; the
///   other fifteen are the core constants exported by `compendium_core`
///   ([derivedRebuildRequiredKey], [purgeCorruptionRepairDoneKey],
///   [sectionRuleVersionKey], [inversePairNormalisationDoneKey],
///   [starPromenadeHandRemovalDoneKey],
///   [gripSingleFileCanonicalInclusionDoneKey], [chainHandBackfillDoneKey],
///   [promenadeTurnCircleWordingCanonicalRebuildDoneKey],
///   [compactDosidoSeesawCanonicalRebuildDoneKey],
///   [customFieldIndexRepairDoneKey], [customNumberIndexRepairDoneKey],
///   [starPromenadeCenterNoteMigrationDoneKey],
///   [ecdTurnSingleFacingNoteMigrationDoneKey],
///   [ecdSetBothSidesBackfillDoneKey], [borrowedTwinUpgradeFingerprintKey])
///   named directly — the settings ratchet no longer needs a `k`-prefixed
///   twin to see a key, so a new marker need not add one. All twenty-nine
///   are `_installState` in
///   `settings_registry.dart`: a marker says a pass has run over *this*
///   database's rows, which is false on any other install.
///   [kUpdateRetirementNoticeKey] is installation state of the same kind: the
///   end-of-life date announced for the build installed *here*.
/// - **sync attachment state** — the store address this device is attached to,
///   its per-attachment routing identifier, and the markers derived from
///   addresses it has used. A backup restored onto another device must not
///   silently attach it to someone else's store or clone a routing identity,
///   so these never travel even though their transport-specific privacy
///   classes are not [EgressClass.deviceLocal]:
///   [kSyncIdKey], [kSyncDeviceIdKey], [kSyncLastUsedFingerprintKey].
/// - **sync consent and preferences** — consent given on one device is not
///   consent on another, so a restore must leave sync off (spec §6.1):
///   [kSyncEnabledKey], [kSyncEndpointKey], [kSyncWifiOnlyKey],
///   [kSyncExcludeImportsKey], [kSyncLastSuccessAtKey].
/// - **the device-backup marker flag** ([kNoBackupMarkerWrittenKey]) — says
///   this library has started beside this installation's no-backup marker,
///   which is false of the installation a backup file is restored on.
/// - **the calendar feed address** ([kCalendarFeedUrlKey], #2352) — a private
///   calendar's secret address embeds an access token, so it is kept out of
///   backup files (maintainer decision, issue draft review, 2026-11-22). After
///   a restore the caller enters it again.
const Set<String> kBackupSettingsDenylist = {
  kCalendarFeedUrlKey,
  // This installation's startup calendar runs (#2353): wrong on another.
  kCalendarLastResultKey,
  kCalendarStartupFailuresKey,
  kCustomDialectsKey,
  kActiveDialectRefKey,
  kActiveDialectKey,
  kCustomThemesKey,
  kActiveCustomThemeKey,
  kWindowFrameKey,
  kLastBackupAtKey,
  kUpdateRetirementNoticeKey,
  kTaxonomyV33CanonicalRebuildDoneKey,
  kTaxonomyV34CanonicalRebuildDoneKey,
  kModifierContainerCanonicalRebuildDoneKey,
  kTaxonomyV35FigureNormalizationDoneKey,
  kTaxonomyV37CanonicalRebuildDoneKey,
  kTaxonomyV38CanonicalRebuildDoneKey,
  kTaxonomyV39CanonicalRebuildDoneKey,
  kEcdTaxonomyCanonicalRebuildDoneKey,
  kSquareTaxonomyCanonicalRebuildDoneKey,
  kEcdTaxonomyV2CanonicalRebuildDoneKey,
  kCallersBoxRollAwayRoleRepairDoneKey,
  kRollAwayPreV41HalfSashayRepairDoneKey,
  kCallersBoxRollAwayStayPutRepairDoneKey,
  kNormalisationDerivedIndexRepairDoneKey,
  derivedRebuildRequiredKey,
  purgeCorruptionRepairDoneKey,
  sectionRuleVersionKey,
  inversePairNormalisationDoneKey,
  starPromenadeHandRemovalDoneKey,
  gripSingleFileCanonicalInclusionDoneKey,
  chainHandBackfillDoneKey,
  promenadeTurnCircleWordingCanonicalRebuildDoneKey,
  compactDosidoSeesawCanonicalRebuildDoneKey,
  customFieldIndexRepairDoneKey,
  customNumberIndexRepairDoneKey,
  starPromenadeCenterNoteMigrationDoneKey,
  ecdTurnSingleFacingNoteMigrationDoneKey,
  ecdSetBothSidesBackfillDoneKey,
  borrowedTwinUpgradeFingerprintKey,
  kSyncIdKey,
  kSyncDeviceIdKey,
  kSyncLastUsedFingerprintKey,
  kSyncEnabledKey,
  kSyncEndpointKey,
  kSyncWifiOnlyKey,
  kSyncExcludeImportsKey,
  kSyncLastSuccessAtKey,
  kNoBackupMarkerWrittenKey,
};

/// Key *prefixes* excluded from backups. Some settings-table keys are dynamic
/// (built per-entity), so they can't be named as exact denylist entries:
/// - [kDanceEditorDraftKeyPrefix] — transient, device-local dance-editor
///   autosave drafts (`editor_draft:<id>`); unsaved in-progress edits that are
///   neither user content nor preferences and must never travel in a backup.
/// - [kProgramEditorDraftKeyPrefix] — the program-editor equivalent
///   (`program_editor_draft:<id>`); same device-local, transient rationale.
/// - [syncCapabilityKeyPrefix] — each sync device's capability record
///   (`sync_capabilities:<deviceId>`, #709). Synced, but only its own device
///   may write it, apart from the tombstone written when it is removed from
///   the store: a replace restore would delete the others' records or rewrite
///   them with a newer stamp that beats their owners'.
const Set<String> kBackupSettingsDenylistPrefixes = {
  kDanceEditorDraftKeyPrefix,
  kProgramEditorDraftKeyPrefix,
  syncCapabilityKeyPrefix,
};

/// The deepest nesting of lists and maps a restored setting may have. The
/// deepest value the app writes, figures inside shorthands with containers at
/// most [kMaxContainerDepth] deep, is about a dozen levels, so this leaves a
/// wide margin while staying far below what overflows the stack.
const int kMaxBackupSettingDepth = 64;

/// Whether a settings-table [key] is eligible to travel in a backup's
/// `app.settings` map (and thus be fully replaced on restore).
///
/// The denylist ([kBackupSettingsDenylist] + [kBackupSettingsDenylistPrefixes])
/// is the single source of truth for settings that are structurally represented,
/// device-local, backup metadata, or sync security state. Everything else is by
/// definition backup-eligible content that a restore replaces.
bool isBackupEligibleSettingKey(String key) {
  if (kBackupSettingsDenylist.contains(key)) return false;
  for (final prefix in kBackupSettingsDenylistPrefixes) {
    if (key.startsWith(prefix)) return false;
  }
  return true;
}

/// Outcome of restoring a [BackupDocument] to the live app.
class BackupRestoreOutcome {
  const BackupRestoreOutcome({
    this.errors = const [],
    this.warnings = const [],
    this.applied = false,
    this.incompleteCore = false,
    this.integrityFailed = false,
    this.settingsFailed = false,
    this.newerSchema = false,
    this.missingAppSection = false,
    this.removedEventRules = 0,
  });

  final List<ArchiveError> errors;
  final List<String> warnings;

  /// How many event rules a Replace restore deleted because it removed the
  /// saved search each one used. A backup with no event-rules section (one
  /// made before event rules, or by this build while there were none) says
  /// nothing about the rules, so the restore keeps them; it does replace the
  /// saved searches, and a kept rule whose search it removed would name a
  /// search that is gone. A rule whose search was gone before the restore,
  /// or that the backup holds, is not counted or removed. Always 0 for a
  /// Merge restore, which removes no rule.
  final int removedEventRules;

  /// Whether the restore actually wrote to live data. `false` means the backup
  /// was rejected before anything was touched (a fatal envelope error such as
  /// invalid JSON or a missing/invalid `core` section, an incomplete core, or a
  /// core restore that failed and rolled back), so the live app is unchanged
  /// and no refresh is warranted.
  final bool applied;

  /// Whether the restore was refused because the backup's core did not decode
  /// completely — some entities were dropped (an unknown enum from a newer app
  /// version) or failed to decode. Distinguishes "the file isn't a valid
  /// backup" from "this is a valid but partially-unreadable backup, so a
  /// destructive replace was cancelled to protect your data" (issue #430), so
  /// the UI never reports a clean success when entities were skipped/refused.
  final bool incompleteCore;

  /// Whether the restore was refused because the backup failed its **integrity
  /// checksum** (issue #536) — corrupt or altered file, nothing applied. Lets
  /// the UI say so specifically instead of a generic "invalid file".
  final bool integrityFailed;

  /// Whether a replace was refused because the backup was written under a
  /// newer schema than this build reads ([BackupReadResult.newerSchema]) —
  /// restoring it would silently drop the fields this build doesn't know.
  final bool newerSchema;

  /// Whether a replace was refused because the backup has no `app` section
  /// ([BackupReadResult.hasAppSection]), so it cannot say what the preferences,
  /// themes and dialects should become. Nothing was written.
  final bool missingAppSection;

  /// Whether the **core** content restored and committed successfully but the
  /// subsequent **app-settings** apply step failed (issue #608).
  ///
  /// The core (dances/programs/etc.) is written in one transaction that commits
  /// first; the app-local pieces (the SharedPreferences-style `settings` table
  /// and, since #709, the user's glossary) are applied after it, so once the
  /// core has committed it CANNOT be part of a settings rollback. When the settings-apply step genuinely fails (the settings store
  /// throws / is unavailable — as opposed to a single invalid value, which #609
  /// already degrades to its default), the owner-decided behavior is to KEEP the
  /// successfully-restored core (no disproportionate pre-restore snapshot /
  /// rollback) and surface a specific, retryable error rather than silently
  /// accepting the partial state or misreporting a total failure.
  ///
  /// On this path [applied] is `true` — the core changed, so the UI should still
  /// refresh — and the UI surfaces a clean, localized, actionable message with a
  /// "retry settings" affordance that re-runs ONLY the settings apply via
  /// [BackupService.retryApplySettings]. Distinct from [hasErrors] (some
  /// entities skipped) and from an outright refusal ([applied] is `false`, where
  /// nothing was written).
  final bool settingsFailed;

  bool get hasErrors => errors.isNotEmpty;
}

/// Builds and applies whole-app backups (ROADMAP G.5).
///
/// The service is UI-free and depends only on [CompendiumRepositories]: it reads
/// core content through [ArchiveExporter] and the app-local pieces straight from
/// the `settings` table (which the dialect/theme controllers keep current on
/// every mutation) and, since #709, the user's glossary repositories, and
/// applies a restore by writing core content through [ArchiveRestorer] and the
/// app-local pieces back where they were read from.
///
/// Refreshing the live UI after a restore (reloading the dialect/theme
/// controllers and re-reading the preference notifiers) is the caller's job —
/// see the `onRestored` callback wired in `main.dart`.
class BackupService {
  BackupService(this._repos, {BackupCodecRunner? codecRunner})
    : _codecRunner = codecRunner ?? defaultBackupCodecRunner;

  final CompendiumRepositories _repos;

  /// Where the encode/decode runs: a worker isolate in production, inline in
  /// widget tests (fake async cannot pump an isolate).
  final BackupCodecRunner _codecRunner;

  /// Builds a [BackupDocument] snapshot of the current app state.
  Future<BackupDocument> buildDocument({DateTime? createdAt}) async {
    // One stamp for the envelope and the nested archive, so they agree.
    final stamp = (createdAt ?? DateTime.now()).toUtc();
    final eventRules = await _repos.eventRules.listAll();
    final core = _withCarriedRuleIds(
      await ArchiveExporter(_repos).export(exportedAt: stamp),
      {for (final rule in eventRules) rule.id},
    );
    final allSettings = await _repos.settings.all();

    final customDialects = _readDialects(allSettings[kCustomDialectsKey]);
    final activeDialectRef = allSettings[kActiveDialectRefKey];
    final customThemes = _readThemes(allSettings[kCustomThemesKey]);
    final activeThemeId = allSettings[kActiveCustomThemeKey];

    final settings = <String, Object?>{
      for (final entry in allSettings.entries)
        if (isBackupEligibleSettingKey(entry.key)) entry.key: entry.value,
    };

    return BackupDocument(
      createdAt: stamp,
      core: core,
      customDialects: customDialects,
      activeDialectRef: activeDialectRef is String ? activeDialectRef : null,
      customThemes: customThemes,
      activeCustomThemeId: activeThemeId is String ? activeThemeId : null,
      settings: settings,
      glossaryEntries: await _repos.userGlossary.listAll(),
      figureNotes: await _repos.figureNotes.listAll(),
      eventRules: eventRules,
    );
  }

  /// [core] with each program's applied rule ids cut to [carried], the rules
  /// the backup writes (#2340). It carries only live rules, so a deleted
  /// rule's id (kept on the program for its Undo) would come back on a fresh
  /// device with no rule and no tombstone, and count there as a rule still on
  /// its way for good.
  static CompendiumArchive _withCarriedRuleIds(
    CompendiumArchive core,
    Set<String> carried,
  ) {
    if (core.programs.every((p) => p.eventRuleIds.every(carried.contains))) {
      return core;
    }
    // Every field, so a field added to the archive is not dropped here.
    return CompendiumArchive(
      schemaVersion: core.schemaVersion,
      exportedAt: core.exportedAt,
      dances: core.dances,
      programs: [
        for (final program in core.programs)
          program.eventRuleIds.every(carried.contains)
              ? program
              : program.copyWith(
                  eventRuleIds: [
                    for (final id in program.eventRuleIds)
                      if (carried.contains(id)) id,
                  ],
                ),
      ],
      choreographers: core.choreographers,
      publishedSources: core.publishedSources,
      customFields: core.customFields,
      tags: core.tags,
      venues: core.venues,
      difficultyLevels: core.difficultyLevels,
      deletedTags: core.deletedTags,
      userFigures: core.userFigures,
    );
  }

  /// Builds a backup and returns it as a JSON string, encoded on a worker
  /// isolate.
  ///
  /// Throws [BackupExportTooLargeException] when the encoded UTF-8 length
  /// exceeds [maxBytes] (default [kMaxBackupFileBytes], the cap
  /// `readBackupFile` enforces on restore), so the app never writes a backup it
  /// would then refuse to read.
  Future<String> exportToJson({
    DateTime? createdAt,
    int maxBytes = kMaxBackupFileBytes,
  }) async {
    final encoded = await encodeBackupSizedOnIsolate(
      await buildDocument(createdAt: createdAt),
      runner: _codecRunner,
    );
    if (encoded.byteLength > maxBytes) {
      throw BackupExportTooLargeException(
        sizeBytes: encoded.byteLength,
        maxBytes: maxBytes,
      );
    }
    return encoded.json;
  }

  /// Records a successful backup by stamping [kLastBackupAtKey] with [at] (UTC).
  Future<void> recordBackup(DateTime at) =>
      _repos.settings.set(kLastBackupAtKey, at.toUtc().toIso8601String());

  /// Decodes [json] and applies it to the live app.
  ///
  /// Core content is restored via [ArchiveRestorer]; the app-local dialects,
  /// themes, and preference settings are written back into the `settings`
  /// table, and the user's glossary into its own tables.
  /// Tolerant throughout: decode/restore problems are collected into the
  /// returned [BackupRestoreOutcome] rather than thrown.
  ///
  /// [mode] selects the core restore strategy and, with it, how strict the
  /// pre-flight guard is:
  /// - [RestoreMode.replace] (default, used by the settings "restore backup"
  ///   flow) is **destructive** — it wipes the live collection before loading
  ///   the archive — so it is refused before touching live data unless the
  ///   backup decoded *completely*. A restore is refused when:
  ///   - the envelope is **fatal** (invalid JSON, non-object root, or a
  ///     missing/invalid `core` section), or
  ///   - the core had a per-entity decode **error**
  ///     ([BackupReadResult.coreHasErrors]), or
  ///   - the core **dropped** entities for forward-compatibility
  ///     ([BackupReadResult.coreIncomplete]) — e.g. a dance carrying an enum
  ///     value written by a newer app version.
  ///   Committing a partially-decoded or reduced archive in replace mode would
  ///   swap the user's data for an incomplete copy — exactly the loss this
  ///   guard prevents (issue #430). A replace is likewise refused when the
  ///   backup was written under a **newer schema**
  ///   ([BackupReadResult.newerSchema]; unknown fields were dropped at decode)
  ///   or has **no `app` section** ([BackupReadResult.hasAppSection]; it cannot
  ///   say what preferences, themes and dialects should become). Such a restore
  ///   returns [BackupRestoreOutcome.applied] `false` with the live app
  ///   untouched.
  /// - [RestoreMode.merge] is **additive** and stays tolerant: it applies
  ///   whatever decoded, keeping survivors and recording the rest. A newer
  ///   schema is read best-effort with a warning. Settings, themes and dialects
  ///   the backup does not describe are left as they are.
  ///
  /// A fatal envelope is refused in both modes. In replace mode, if the core
  /// restore itself fails it is rolled back atomically and this method returns
  /// `applied: false` **without** mutating app settings (dialect/theme/prefs),
  /// so a failed replace never leaves core intact but preferences overwritten.
  ///
  /// If the core commits but the SEPARATE app-settings apply then fails (the
  /// settings store throws / is unavailable — issue #608), the restored core is
  /// KEPT (it cannot share the core's transaction, so it is not rolled back) and
  /// this returns `applied: true` with [BackupRestoreOutcome.settingsFailed]
  /// `true`. The caller surfaces a retryable error and can re-run only the
  /// settings apply via [retryApplySettings]; the exception is never rethrown.
  ///
  /// [decoded], when given, is the already-decoded result of [json] (e.g. the
  /// one the restore dialog produced to summarise the file); the file is then
  /// not decoded again. It must come from decoding the same [json].
  ///
  /// [onProgress] receives `(done, total)` from the core restore once the
  /// backup has decoded (see [ArchiveRestorer.restore]); nothing is reported
  /// for the decode itself or for a refusal before the core is touched.
  Future<BackupRestoreOutcome> restoreFromJson(
    String json, {
    RestoreMode mode = RestoreMode.replace,
    BackupReadResult? decoded,
    void Function(int done, int total)? onProgress,
  }) async {
    final read =
        decoded ?? await decodeBackupOnIsolate(json, runner: _codecRunner);
    final errors = <ArchiveError>[...read.errors];
    final warnings = <String>[...read.warnings];

    // A fatal envelope has nothing safe to apply in any mode.
    if (read.fatal) {
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: false,
        integrityFailed: read.integrityFailed,
      );
    }

    // Replace is destructive, so it must only run on a backup that decoded
    // completely: a per-entity decode error OR a forward-compat drop means the
    // decoded archive is not a faithful copy, and committing it would silently
    // lose data (#430). Merge is additive and tolerates both.
    if (mode == RestoreMode.replace &&
        (read.coreHasErrors || read.coreIncomplete)) {
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: false,
        incompleteCore: read.coreIncomplete,
      );
    }

    // Replace must also refuse a backup it cannot faithfully represent even
    // though every entity decoded: one written by a newer schema (unknown
    // fields were dropped, so richer live records would be swapped for reduced
    // ones), or one with no `app` section (it describes no preferences, themes
    // or dialects, so "absent" must not be read as "empty"). Merge is additive
    // and stays best-effort; its settings apply skips whatever the file omits.
    if (mode == RestoreMode.replace && read.newerSchema) {
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: false,
        newerSchema: true,
      );
    }
    if (mode == RestoreMode.replace && !read.hasAppSection) {
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: false,
        missingAppSection: true,
      );
    }

    final doc = read.document;
    final restoreResult = await ArchiveRestorer(_repos).restore(
      doc.core,
      mode: mode,
      backupCreatedAt: backupCreatedAt(doc),
      onProgress: onProgress,
      // A restored dance whose borrowed figures could not be upgraded, say:
      // the restore stands, so it is logged rather than reported as failed.
      onRecoverableError: (error, stack) =>
          logCaughtError(error, stack, source: 'backup_service.restore'),
    );
    errors.addAll(restoreResult.errors);
    warnings.addAll(restoreResult.warnings);

    // A replace restore is transactional and all-or-nothing: if it recorded any
    // error it rolled the whole thing back and the live core is untouched. Do
    // NOT mutate app settings or report success in that case — otherwise a
    // failed replace would leave core data intact while overwriting
    // dialect/theme/preferences and misreporting the restore as applied.
    if (mode == RestoreMode.replace && restoreResult.hasErrors) {
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: false,
      );
    }

    // Core is committed and durable at this point. Applying app settings is a
    // SEPARATE, non-transactional batch of writes into an independent store, so
    // a failure here (the settings store throws / is unavailable) CANNOT roll
    // the core back. Rather than let that exception propagate — which the UI
    // would mislabel as a total "restore failed" even though the core is safely
    // restored — keep the restored core and report a specific, retryable
    // settings failure (#608). A single invalid VALUE does not reach here: #609
    // validates each value inside [_applyAppSettings] and skips it to its
    // default; this guard is for a genuine failure of the apply step itself.
    //
    // Catch [Exception], NOT bare [Object]: a genuine settings-store failure is
    // an Exception (I/O / unavailable), whereas an [Error] signals a programming
    // bug that must surface loudly rather than be silently downgraded to a
    // routine "settings failed". Log the caught failure (guarded so it never
    // reaches a release build, per #617) so the failure isn't invisible.
    final tally = _AppApplyTally();
    try {
      await _applyAppSettings(
        read,
        warnings,
        errors: errors,
        mode: mode,
        tally: tally,
      );
    } on Exception catch (e, st) {
      // diagnostics: silent — settings-apply failed; outcome returned to caller (general_section._onRestoreBackup) which handles user surface.
      if (kDebugMode) {
        debugPrint('Restore: settings-apply failed after core commit: $e\n$st');
      }
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: true,
        settingsFailed: true,
        removedEventRules: tally.removedEventRules,
      );
    }

    return BackupRestoreOutcome(
      errors: errors,
      warnings: warnings,
      applied: true,
      removedEventRules: tally.removedEventRules,
    );
  }

  /// Re-applies ONLY the app-settings portion of [json] against data whose core
  /// has already been restored — the retry path for issue #608's
  /// core-restored-but-settings-failed state.
  ///
  /// The core is deliberately NOT touched: this method never runs
  /// [ArchiveRestorer], so it cannot re-wipe or re-load the (already correct)
  /// collection. It re-decodes [json] so the untrusted backup is re-validated
  /// end-to-end every time — envelope well-formedness, the SHA-256 integrity
  /// checksum (#536), and, inside [_applyAppSettings], the per-key type/range
  /// schema (#609) — before any value is written. A fatal envelope (invalid
  /// JSON / missing core / failed checksum) yields `applied: false` and nothing
  /// is applied.
  ///
  /// Idempotent: for each section the backup describes, [_applyAppSettings] is
  /// a full REPLACE of that section (for settings: it removes stale eligible
  /// keys, then re-sets each backed-up key) — except the user's glossary in a
  /// merge, or when part of it could not be read, which is only added to —
  /// and it leaves undescribed sections alone, so running it once or several
  /// times converges to the same state. This makes the retry safe to invoke
  /// repeatedly, and a settings-apply failure that recurs is reported (again)
  /// as [BackupRestoreOutcome.applied] `true` with
  /// [BackupRestoreOutcome.settingsFailed] `true` rather than thrown (an
  /// [Error], i.e. a programming bug, is deliberately NOT caught so it
  /// surfaces; the caught [Exception] is logged in debug builds).
  ///
  /// [mode] is the mode the restore being retried ran in. It is required so a
  /// retry can never delete glossary entries a merge restore would have kept.
  Future<BackupRestoreOutcome> retryApplySettings(
    String json, {
    required RestoreMode mode,
  }) async => retryApplySettingsFrom(
    await decodeBackupOnIsolate(json, runner: _codecRunner),
    mode: mode,
  );

  /// [retryApplySettings] over an already-decoded [read] (e.g. the one the
  /// restore just produced), so the retry does not decode the whole file again.
  Future<BackupRestoreOutcome> retryApplySettingsFrom(
    BackupReadResult read, {
    required RestoreMode mode,
  }) async {
    final errors = <ArchiveError>[...read.errors];
    final warnings = <String>[...read.warnings];

    // Without a well-formed envelope there is no document to apply. Nothing was
    // touched, so this is a clean refusal (applied: false), mirroring the
    // pre-core-commit refusals in [restoreFromJson].
    if (read.fatal) {
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: false,
        integrityFailed: read.integrityFailed,
      );
    }

    // The retry is part of the restore, and it may come after a sync pass has
    // run against the restored library: the coordinator was recreated when the
    // core committed, and the retry is offered until the user takes it. That
    // pass's baseline holds a peer's newer values, so writing the backup's
    // settings and glossary over it at the backup's time would read as a local
    // change that peers refuse, leaving this device diverged for good. Drop
    // the baseline again, as the core restore does (sync-spec §6.11), so the
    // next pass is a fresh attach that lets the newer copies win. Callers run
    // this inside the sync-writer lifecycle, as they do the restore.
    await _repos.syncLocal.clearBaseline();
    final tally = _AppApplyTally();
    try {
      await _applyAppSettings(
        read,
        warnings,
        errors: errors,
        mode: mode,
        tally: tally,
      );
    } on Exception catch (e, st) {
      // diagnostics: silent — settings-apply retry failed; outcome returned to caller (general_section._retrySettingsRestore) which handles user surface.
      if (kDebugMode) {
        debugPrint('Restore: settings-apply retry failed: $e\n$st');
      }
      return BackupRestoreOutcome(
        errors: errors,
        warnings: warnings,
        applied: true,
        settingsFailed: true,
        removedEventRules: tally.removedEventRules,
      );
    }

    return BackupRestoreOutcome(
      errors: errors,
      warnings: warnings,
      applied: true,
      removedEventRules: tally.removedEventRules,
    );
  }

  /// The user's own glossary (#709), when the backup describes it.
  ///
  /// One transaction, so it is applied whole or not at all. A replace restore
  /// replaces it: live entries and notes the backup does not hold are deleted
  /// softly, leaving tombstones for sync to carry. A merge restore only adds
  /// and updates, as a merge does for the collection. Either way nothing is
  /// deleted when part of the section could not be read
  /// ([BackupReadResult.glossaryComplete]), since what was lost cannot be told
  /// apart from what the backup lacks.
  ///
  /// An entry or note the repository refuses (over a bound, a payload that
  /// cannot be stored, or an id or kind sync could not carry, in a
  /// hand-edited file) is skipped, its live copy kept, and reported as an
  /// error so the restore says something was skipped.
  ///
  /// The glossary's total byte budget ([maxUserGlossaryBytes]) is *not*
  /// applied: the entries and notes go in through the repositories' restore
  /// paths, which keep every per-field check but not the total. A backup made
  /// before there was a budget, holding more than it, restores whole (it
  /// already fit the file cap), and the glossary can then be edited down but not
  /// grown. Skipping its tail instead would lose the newest entries on the one
  /// operation meant to bring data back.
  ///
  /// A backup made where the glossary was empty has no section (an empty one
  /// would end v1's byte-for-byte compatibility), so restoring it leaves the
  /// glossary here as it is rather than emptying it.
  Future<void> _applyGlossary(
    BackupReadResult read,
    List<ArchiveError> errors, {
    required RestoreMode mode,
  }) => _repos.transaction(() async {
    final doc = read.document;
    final stamp = restoreStampFor(backupCreatedAt(doc));
    final removeMissing = mode == RestoreMode.replace && read.glossaryComplete;
    if (removeMissing) {
      final keptIds = {for (final e in doc.glossaryEntries) e.id};
      for (final live in await _repos.userGlossary.listAll()) {
        if (!keptIds.contains(live.id)) {
          await _repos.userGlossary.deleteFromRestore(live.id, at: stamp);
        }
      }
      final keptNotes = {for (final n in doc.figureNotes) n.figureId};
      for (final live in await _repos.figureNotes.listAll()) {
        if (!keptNotes.contains(live.figureId)) {
          await _repos.figureNotes.deleteFromRestore(live.figureId, at: stamp);
        }
      }
    }
    for (final entry in doc.glossaryEntries) {
      try {
        await _repos.userGlossary.upsertFromRestore(
          entry,
          backupCreatedAt: stamp,
        );
      } on UserGlossaryEntryInvalid catch (e) {
        // diagnostics: silent — the skipped entry is reported in the restore outcome's errors.
        errors.add(
          ArchiveError(
            kind: ArchiveErrorKind.restore,
            entityType: 'glossaryEntry',
            entityId: entry.id,
            message:
                'glossary entry skipped: ${e.field} cannot be stored', // i18n-ignore: internal diagnostic, never shown
          ),
        );
      }
    }
    for (final note in doc.figureNotes) {
      try {
        await _repos.figureNotes.setFromRestore(
          note.figureId,
          note.notes,
          backupCreatedAt: stamp,
        );
      } on FigureNoteInvalid {
        // diagnostics: silent — the skipped note is reported in the restore outcome's errors.
        errors.add(
          ArchiveError(
            kind: ArchiveErrorKind.restore,
            entityType: 'figureNote',
            entityId: note.figureId,
            message:
                'figure note skipped: cannot be stored', // i18n-ignore: internal diagnostic, never shown
          ),
        );
      }
    }
  });

  /// The caller's event rules (#2340), when the backup describes them: as
  /// [_applyGlossary] does for the glossary, one transaction; a replace
  /// restore deletes softly the live rules the backup lacks, unless part of
  /// the section could not be read, and a merge only adds and updates. A rule
  /// the repository refuses is skipped, its live copy kept, and reported.
  ///
  /// The rules a program applies come back with the program, in the core
  /// archive. A rule a program names that the backup lacks is ignored there
  /// (the program's id list is a soft reference). So is one skipped here: its
  /// id stays on the programs, which list it as a rule not on this device,
  /// rather than being cut (#2529). That is the state [_withCarriedRuleIds]
  /// avoids when a backup is made, and it is kept here on purpose: there the
  /// rule is deleted everywhere, while a skipped rule may be one a peer holds
  /// (a newer build's bounds allow it), so cutting its id would sync the cut
  /// to that peer, and the rule can still arrive by sync. It counts toward
  /// [maxProgramEventRules] meanwhile, as any rule not here yet does. The skip
  /// is reported, and the program's Rules list offers Remove.
  ///
  /// A merge restore needs no cap on a program's rules of its own: the
  /// archive's list replaces the live one rather than joining it, and is
  /// already cut to [maxProgramEventRules] when it is read.
  Future<void> _applyEventRules(
    BackupReadResult read,
    List<ArchiveError> errors, {
    required RestoreMode mode,
  }) => _repos.transaction(() async {
    final doc = read.document;
    final stamp = restoreStampFor(backupCreatedAt(doc));
    if (mode == RestoreMode.replace && read.eventRulesComplete) {
      final keptIds = {for (final r in doc.eventRules) r.id};
      for (final live in await _repos.eventRules.listAll()) {
        if (!keptIds.contains(live.id)) {
          await _repos.eventRules.deleteFromRestore(live.id, at: stamp);
        }
      }
    }
    for (final rule in doc.eventRules) {
      try {
        await _repos.eventRules.upsertFromRestore(rule, backupCreatedAt: stamp);
      } on EventRuleInvalid catch (e) {
        // diagnostics: silent — the skipped rule is reported in the restore outcome's errors.
        errors.add(
          ArchiveError(
            kind: ArchiveErrorKind.restore,
            entityType: 'eventRule',
            entityId: rule.id,
            message:
                'event rule skipped: ${e.field} cannot be stored', // i18n-ignore: internal diagnostic, never shown
          ),
        );
      }
    }
  });

  /// The event rules a Replace restore deletes because it removes the saved
  /// search each one uses, returning how many.
  ///
  /// A backup with no `app.eventRules` section, whether made before event
  /// rules or by this build while there were none (an empty section is not
  /// written, to keep older builds' envelope), says nothing about the rules,
  /// so [_applyEventRules] does not run and the rules stay. The saved
  /// searches are settings, though, and [_applyAppSettings] replaces them: a
  /// kept rule would then name a search that is gone. So a live rule goes
  /// when its saved search is stored now ([storedKeys]) and the restore will
  /// not write it back (the backup lacks it, or holds a value the schema
  /// refuses). These rules are kept:
  /// - one whose saved search is in the backup;
  /// - one whose saved search was already gone (a peer's rule, or a search
  ///   deleted on another device): the restore did not remove it;
  /// - one the backup holds, which [_applyEventRules] writes as the backup
  ///   has it;
  /// - every rule, when the backup's rules section was read whole: it
  ///   replaces the rules itself.
  ///
  /// [_applyAppSettings] runs this in one transaction with the removal of the
  /// settings the backup lacks, so a failure part way removes neither the
  /// rules nor their searches, and a retried settings apply
  /// ([retryApplySettings]) finds and counts them all. (A backed-up search
  /// whose value the schema refuses is removed later, by the re-apply; if
  /// that fails first, its rule is gone and the retry removes the search.)
  /// Deleted softly at the backup's time, as [_applyEventRules] deletes, so
  /// the deletion syncs and a peer's newer copy still wins (SYNC-1).
  Future<int> _deleteRulesOfRemovedSearches(
    BackupReadResult read,
    Iterable<String> storedKeys,
  ) async {
    if (read.hasEventRulesSection && read.eventRulesComplete) return 0;
    final doc = read.document;
    final removed = <String>{
      for (final key in storedKeys)
        if (key.startsWith(savedSearchKeyPrefix) &&
            isBackupEligibleSettingKey(key) &&
            !(doc.settings.containsKey(key) &&
                _restoresSetting(key, doc.settings[key])))
          key.substring(savedSearchKeyPrefix.length),
    };
    if (removed.isEmpty) return 0;
    final carried = {for (final r in doc.eventRules) r.id};
    final stamp = restoreStampFor(backupCreatedAt(doc));
    return _repos.transaction(() async {
      var count = 0;
      for (final rule in await _repos.eventRules.listAll()) {
        if (carried.contains(rule.id)) continue;
        if (!removed.contains(rule.savedSearchId)) continue;
        await _repos.eventRules.deleteFromRestore(rule.id, at: stamp);
        count++;
      }
      return count;
    });
  }

  /// Whether the restore writes the backed-up setting [key] as [value]: the
  /// key is eligible, and the value is neither nested too deep nor refused
  /// by the schema. [_applyAppSettings] removes one it does not write.
  static bool _restoresSetting(String key, Object? value) =>
      isBackupEligibleSettingKey(key) &&
      !jsonNestedDeeperThan(value, kMaxBackupSettingDepth) &&
      validateBackupSettingValue(key, value) != false;

  /// Writes the backup's app-local pieces into the `settings` table so the
  /// dialect/theme controllers and preference notifiers pick them up on reload,
  /// and the user's glossary into its own tables ([_applyGlossary]).
  ///
  /// Each section the backup **describes** (`app.settings`, `app.dialects`,
  /// `app.themes` present as objects — see [BackupReadResult.hasSettingsSection]
  /// and siblings) is a **replace**: existing non-denylisted preference keys
  /// absent from the backup are removed first, so restoring an older backup
  /// can't leave stale preferences behind, and the dialect/theme libraries are
  /// rewritten. A section the file does not describe is left untouched — absent
  /// is not "empty" — so a backup lacking `app` (or one of its sections) never
  /// clears live preferences, themes or dialects, in either restore mode.
  /// Denylisted keys (device-local geometry, backup metadata, and the
  /// structurally-represented dialect/theme keys) are preserved and handled
  /// explicitly below.
  ///
  /// The event rules are the one exception to "absent is not empty": in a
  /// Replace, a rule kept because the file has no rules section is still
  /// deleted when the settings replace removes its saved search
  /// ([_deleteRulesOfRemovedSearches]), counted in [tally].
  Future<void> _applyAppSettings(
    BackupReadResult read,
    List<String> warnings, {
    required List<ArchiveError> errors,
    required RestoreMode mode,
    required _AppApplyTally tally,
  }) async {
    final doc = read.document;
    final settings = _repos.settings;
    // Every write below is stamped at the backup's creation time, not now, so
    // a setting another device changed after the backup wins at the next sync
    // instead of being overwritten on every device (SYNC-1).
    final stamp = restoreStampFor(backupCreatedAt(doc));
    Future<void> set(String key, Object? value) =>
        settings.setFromRestore(key, value, at: stamp);
    Future<void> remove(String key) =>
        settings.removeFromRestore(key, at: stamp);

    if (read.hasSettingsSection) {
      final existing = await settings.all();
      final backedUp = doc.settings.keys.toSet();
      // The rules whose saved search goes, and the settings the backup
      // lacks, saved searches among them, in one transaction: a failure part
      // way removes neither, so a retry finds them all and counts them.
      final removedRules = await settings.transaction(() async {
        final removed = mode == RestoreMode.replace
            ? await _deleteRulesOfRemovedSearches(read, existing.keys)
            : 0;
        for (final key in existing.keys) {
          if (!isBackupEligibleSettingKey(key)) continue;
          if (backedUp.contains(key)) continue;
          await remove(key);
        }
        return removed;
      });
      tally.removedEventRules += removedRules;
    }

    // Dialect library: rewrite the custom list and the active ref, plus keep the
    // legacy full-blob key in sync for any reader that still resolves the active
    // dialect from it.
    if (read.hasDialectsSection) {
      await set(kCustomDialectsKey, [
        for (final d in doc.customDialects) d.toJson(),
      ]);
      await set(kActiveDialectRefKey, doc.activeDialectRef);
      final active = Dialect.resolveByName(
        doc.activeDialectRef,
        candidates: doc.customDialects,
      );
      if (active != null) {
        await set(kActiveDialectKey, active.toJson());
      }
    }

    if (read.hasGlossarySection) {
      await _applyGlossary(read, errors, mode: mode);
    }

    if (read.hasEventRulesSection) {
      await _applyEventRules(read, errors, mode: mode);
    }

    // Custom themes: rewrite the list and the active id.
    if (read.hasThemesSection) {
      await set(kCustomThemesKey, [
        for (final t in doc.customThemes) t.toJson(),
      ]);
      await set(kActiveCustomThemeKey, doc.activeCustomThemeId);
    }

    // Preference settings: re-apply every backed-up key. The eligibility
    // predicate guards against a hand-edited or hostile backup smuggling a
    // denylisted/device-local key into `app.settings`.
    //
    // SECURITY / RESILIENCE (issue #609, OWASP input validation): the restored
    // settings blob is UNTRUSTED — its checksum proves integrity, not schema
    // validity. Each value is validated against a per-key type/range schema
    // before it is written. An invalid (wrong-type / out-of-range) value is
    // NOT persisted; instead the key is removed so its live reader falls back
    // to the safe default, and a non-fatal warning is recorded. This degrades a
    // corrupt value gracefully instead of letting it reach an unchecked cast
    // and brick startup — while every valid key still restores. Unknown
    // (forward-compatible) keys have no schema and pass through unchanged.
    //
    // A value nested deeper than [kMaxBackupSettingDepth] is invalid too,
    // whatever its key: storing it runs recursive normalisation and encoding,
    // which a crafted value tens of thousands of levels deep would overflow,
    // and a StackOverflowError is not caught as a failed restore step, so the
    // restore would stop half-applied.
    for (final entry in doc.settings.entries) {
      if (!isBackupEligibleSettingKey(entry.key)) continue;
      if (!_restoresSetting(entry.key, entry.value)) {
        await remove(entry.key);
        warnings.add(
          'Skipped an invalid value for "${entry.key}" from the backup; '
          'using its default instead.',
        );
        continue;
      }
      await set(entry.key, entry.value);
    }
  }

  List<Dialect> _readDialects(Object? raw) {
    final result = <Dialect>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map) {
          try {
            result.add(Dialect.fromJson(entry.cast<String, Object?>()));
          } on Object {
            // diagnostics: silent — skip a corrupt entry rather than losing
            // the whole library.
          }
        }
      }
    }
    return result;
  }

  List<CustomTheme> _readThemes(Object? raw) {
    final result = <CustomTheme>[];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map) {
          try {
            result.add(CustomTheme.fromJson(entry.cast<String, Object?>()));
          } on Object {
            // diagnostics: silent — skip a corrupt entry rather than losing
            // every theme.
          }
        }
      }
    }
    return result;
  }
}

/// What [BackupService._applyAppSettings] did that its outcome reports, kept
/// in a holder so a failure part way still reports what was done before it.
class _AppApplyTally {
  int removedEventRules = 0;
}

/// When the backup in [doc] was made: its envelope's `createdAt`, or, for a
/// file that lacks a usable one, its core archive's `exportedAt` (the writer
/// puts the same instant in both). A file with neither decodes both as the
/// Unix epoch, which is returned: a restore of it then loses to every other
/// device's copy at the next sync, the safe direction when nothing says how
/// old the backup is.
DateTime backupCreatedAt(BackupDocument doc) =>
    doc.createdAt.millisecondsSinceEpoch != 0
    ? doc.createdAt
    : doc.core.exportedAt;

/// Suggested filename for an exported backup, dated in the device's local time
/// (the day the user took it, not the UTC day) so backups sort and are easy to
/// tell apart, e.g. `callers-compendium-backup-2026-07-15.json`.
String backupFileName(DateTime when) {
  final d = when.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return 'callers-compendium-backup-${d.year}-${two(d.month)}-${two(d.day)}.json';
}

/// Builds the whole-app backup, hands it to [saver], and stamps the last-backup
/// time on success. Shared by Settings › General, the overdue-backup reminder
/// banner and the Device Sync pairing offer so all three run the identical
/// export.
///
/// Returns `false` (nothing stamped) when the user cancelled the save dialog or
/// dismissed the share sheet. Throws on failure
/// ([BackupExportTooLargeException] included); each caller owns its progress
/// UI, error logging and snackbar.
Future<bool> exportBackupNow(
  CompendiumRepositories repos,
  BackupSaver saver,
  DateTime now,
) async {
  final service = BackupService(repos);
  final json = await service.exportToJson(createdAt: now);
  final delivered = await saver(json, backupFileName(now));
  if (!delivered) return false;
  await service.recordBackup(now);
  return true;
}
