import 'package:compendium_core/compendium_core.dart'
    show
        EventRuleOrder,
        MatrixColumnConfig,
        SavedSearch,
        TaughtLesson,
        isValidStoredPerformSwapDefaults,
        isValidStoredSuggestionSettings,
        readWordingLessonUsed,
        savedSearchKeyPrefix,
        wordingLessonKeyPrefix,
        wordingLessonUsedKeyPrefix,
        shareableTextNormalisationScopeKey;

import '../update/update_config.dart'
    show kUpdateAutoCheckKey, kUpdateBetaChannelKey, kUpdateDismissedVersionKey;
import 'aggressive_beats_update_scope.dart' show kAggressiveBeatsUpdateKey;
import 'backup_reminder.dart' show kBackupReminderCadenceKey;
import 'confirm_before_delete_scope.dart' show kConfirmBeforeDeleteKey;
import 'capitalize_figures_scope.dart' show kCapitalizeFiguresKey;
import 'figure_count_format.dart'
    show
        kFigureCountFormatContraKey,
        kFigureCountFormatEcdKey,
        kFigureCountFormatSquareKey;
import 'decimal_turns_scope.dart' show kDecimalTurnsKey;
import 'numbered_part_headings_scope.dart' show kNumberedPartHeadingsKey;
import 'show_custom_figures_scope.dart' show kShowCustomFiguresKey;
import 'calendar_import_settings.dart'
    show
        calendarImportWindowFromStored,
        kCalendarImportTitleFilterKey,
        kCalendarImportWindowMonthsKey;
import 'calendar_startup.dart'
    show
        CalendarStartupMode,
        kCalendarImportOnStartupKey,
        kCalendarStartupModeKey;
import 'calling_card_settings_scope.dart'
    show CallingCardSettings, kCallingCardSettingsKey;
import 'show_glossary_scope.dart' show kShowGlossaryKey;
import 'event_rules_scope.dart'
    show
        kEventRuleOrderKey,
        kEventRulesCheckPerformSwapKey,
        kEventRulesEnabledKey;
import 'weekends_and_series_scope.dart' show kWeekendsAndSeriesEnabledKey;
import 'suggestions_scope.dart'
    show
        kSuggestionSettingsKey,
        kSuggestionsEnabledKey,
        kSuggestionsInPerformSwapKey;
import 'display_defaults.dart'
    show
        kCanonicalDiscouragedTermsKey,
        kCanonicalFigureTextKey,
        kDefaultCollectionSortDirectionKey,
        kDefaultCollectionSortKey,
        kDefaultDanceDetailRenderingKey,
        kDefaultDanceFiguresTemplateKey,
        kDefaultModifierFiguresKey,
        kDefaultMeanwhileSideFiguresKey,
        kDefaultDanceFormKey,
        kLastUsedDanceFormKey,
        kDefaultDanceFormationShapeKey,
        kDefaultDancePhraseStructureKey,
        kDefaultDanceProgressionKey,
        kDefaultMoveParamOverridesKey,
        kDefaultProgramBandKey,
        kDefaultProgramCallerKey,
        kDefaultImportTagNamesKey,
        kDefaultProgramSortDirectionKey,
        kDefaultProgramSortKey,
        kDefaultStartingProgramKey,
        kLastUsedCollectionSortDirectionKey,
        kLastUsedCollectionSortKey,
        kLastUsedProgramSortDirectionKey,
        kLastUsedProgramSortKey,
        tryDecodeDefaultImportTagNames,
        tryDecodeStartingProgramTemplate;
import 'dialect_library_controller.dart'
    show
        kActiveDialectRefEcdKey,
        kActiveDialectRefSquareKey,
        kCustomDialectsEcdKey,
        kCustomDialectsSquareKey;
import 'formation_colors_controller.dart' show kFormationColorOverridesKey;
import 'horizontal_top_nav_scope.dart'
    show kHorizontalTopNavKey, kHorizontalTopNavSizeKey;
import 'program_templates.dart'
    show
        kProgramTemplateDefaultKey,
        kProgramTemplateKeyPrefix,
        kProgramTemplateOrderKey,
        tryDecodeProgramTemplate,
        tryDecodeProgramTemplateDefault,
        tryDecodeProgramTemplateOrder;
import 'keep_remarks.dart' show kKeepBracketedRemarksKey;
import 'locale_scope.dart' show kLocaleKey;
import 'mark_all_sets_status_scope.dart' show kMarkAllSetsStatusKey;
import 'set_list_share_scope.dart'
    show
        kShareSetListIncludeCallerBandKey,
        kShareSetListIncludeDateVenueKey,
        kShareSetListIncludeTitleKey;
import 'reduce_motion_scope.dart' show kReduceMotionKey;
import 'repeated_dance_scope.dart' show kRepeatedDanceHandlingKey;
import 'perform_text_scale.dart' show kPerformMinScale;
import 'regional_formats.dart'
    show kDateFormatCustomPatternKey, kDateFormatKey, kFirstDayOfWeekKey;
import 'seed_service.dart' show kInitialSeedCompletedKey;
import 'settings_keys.dart';
import 'set_list_color_coding_scope.dart' show kSetListColorCodingKey;
import 'dance_side_panel_scope.dart' show kDanceSidePanelKey;
import 'show_performed_toggles_scope.dart' show kShowPerformedTogglesKey;
import 'shorthand_mappings_controller.dart'
    show
        kCompoundShorthandsKey,
        kShorthandMappingsKey,
        kUserFigureShorthandsKey;
import 'soft_delete_retention.dart' show kSoftDeleteRetentionKey;
import 'verbose_figure_rendering_scope.dart' show kVerboseFigureRenderingKey;
import 'undo_prompt_duration_scope.dart'
    show kUndoPromptSecondsKey, undoPromptSecondsFromStored;
import 'venue_call_count_scope.dart' show kVenueCallCountMax;
import 'walkthrough_snippet_library_controller.dart'
    show kWalkthroughSnippetsKey;

/// Per-key type/range schema for the preference values carried in a backup's
/// `app.settings` map (issue #609).
///
/// SECURITY / RESILIENCE (OWASP input validation at the trust boundary): a
/// backup's checksum proves **integrity, not schema validity** — a corrupt,
/// truncated, hand-edited, or maliciously crafted-but-checksum-valid backup can
/// carry a wrong-typed or out-of-range value under any settings key. Restoring
/// such a value verbatim previously let it reach an unchecked cast at startup
/// and brick the app (it re-threw on every subsequent launch). This schema is
/// the allowlist/validation layer applied while re-applying restored settings:
/// only a value that matches its key's declared type/range is persisted; any
/// invalid value is dropped so the key falls back to its safe default.
///
/// A validator returns `true` when [value] is acceptable for its key. The map
/// is keyed by the settings-table key; a key that is **absent** from the map
/// has no declared schema (an unknown / forward-compatible key from a newer app
/// version) and is passed through unchecked by [validateBackupSettingValue] —
/// every live reader of these keys is already defensive (`is`-guarded / tolerant
/// `*FromStored` resolver), so an unknown key cannot brick startup, and dropping
/// it would silently lose a legitimate preference on a cross-version restore.
final Map<String, bool Function(Object?)> _backupSettingValidators = {
  // Booleans — every one of these is read through an `is bool` guard, so a
  // non-bool must be dropped (never coerced) to keep the safe default.
  for (final key in const <String>[
    kRequirePerformedForHistoryKey,
    kRequireEventDateForHistoryKey,
    kRecencyRequireEventDateKey,
    kRecencyRequirePerformedKey,
    kHistoryOrderIgnoreUndatedKey,
    kHistoryOrderIgnoreUnperformedKey,
    kTrackHistoryForAllCallersKey,
    kAutoSizePerformKey,
    kShowIndividualPerformTimerKey,
    kConfirmPerformExitKey,
    kShowProgramSlotCallerNotesKey,
    kAutoCommitProgramChangesKey,
    kPerformStageModeKey,
    // No reader in this version (Perform's canonical toggle is gone); kept so
    // a backup from an older version, which reads it, round-trips it.
    kPerformCanonicalViewKey,
    kSortIgnoreArticlesKey,
    kColourDanceThemeKey,
    kVenueEntityModeKey,
    // No reader in this version (free-text entry is always on); kept so a
    // backup from an older version, which reads it, round-trips it.
    kFreeTextEntryKey,
    kAggressiveBeatsUpdateKey,
    kKeepBracketedRemarksKey,
    kReduceMotionKey,
    kVerboseFigureRenderingKey,
    kDecimalTurnsKey,
    kCapitalizeFiguresKey,
    kNumberedPartHeadingsKey,
    kShowGlossaryKey,
    kShowCustomFiguresKey,
    kShowRepertoireDashboardKey,
    kCheckChoreographyKey,
    kSuggestionsEnabledKey,
    kSuggestionsInPerformSwapKey,
    kEventRulesEnabledKey,
    kEventRulesCheckPerformSwapKey,
    kWeekendsAndSeriesEnabledKey,
    kConfirmBeforeDeleteKey,
    kSetListColorCodingKey,
    kHorizontalTopNavKey,
    kDanceSidePanelKey,
    kShowPerformedTogglesKey,
    kShowProgramPayKey,
    kMarkAllSetsStatusKey,
    kShareSetListIncludeTitleKey,
    kShareSetListIncludeCallerBandKey,
    kShareSetListIncludeDateVenueKey,
    kUpdateAutoCheckKey,
    kUpdateBetaChannelKey,
    kMatrixExactBeatCollisionKey,
    kCanonicalFigureTextKey,
    kCanonicalDiscouragedTermsKey,
    // Three one-shot latches, written only as `true`. A non-bool would still
    // latch, but a restore is a trust boundary and nothing legitimate ever
    // writes anything else here.
    kInitialSeedCompletedKey,
    kCustomFieldSharingDisclosureKey,
    // No longer read or written by this version (its on-launch prompt was
    // retired); kept so older builds and backups that still carry it
    // round-trip it.
    kEcdConvertPromptDismissedKey,
  ])
    key: _isBool,

  // Strings — token/opaque values resolved defensively on read (theme name,
  // regional-format tokens, locale tag, dismissed version, default-entry
  // tokens, and the JSON-string-encoded figures template / move-param
  // overrides). Only the container KIND is enforced here; the resolvers reject
  // unknown tokens / malformed JSON and fall back to their own defaults.
  for (final key in const <String>[
    kAppThemeKey,
    kHorizontalTopNavSizeKey,
    // ask / mark / add; `RepeatedDanceHandling.fromStored` reads any other
    // token as add.
    kRepeatedDanceHandlingKey,
    kDateFormatKey,
    kDateFormatCustomPatternKey,
    kFirstDayOfWeekKey,
    kLocaleKey,
    kUpdateDismissedVersionKey,
    kDefaultProgramBandKey,
    kDefaultProgramCallerKey,
    kDefaultCollectionSortKey,
    kDefaultCollectionSortDirectionKey,
    kDefaultProgramSortKey,
    kDefaultProgramSortDirectionKey,
    kLastUsedCollectionSortKey,
    kLastUsedCollectionSortDirectionKey,
    kLastUsedProgramSortKey,
    kLastUsedProgramSortDirectionKey,
    kDefaultDanceDetailRenderingKey,
    kDefaultDanceFormKey,
    kLastUsedDanceFormKey,
    kDefaultDanceFormationShapeKey,
    kDefaultDancePhraseStructureKey,
    kDefaultDanceProgressionKey,
    kDefaultDanceFiguresTemplateKey,
    kDefaultMeanwhileSideFiguresKey,
    kDefaultModifierFiguresKey,
    kDefaultMoveParamOverridesKey,
    // off / weekly / monthly; `backupReminderCadenceFromStored` rejects any
    // other token and falls back to off.
    kBackupReminderCadenceKey,
    // The name of another dance form's active dialect. Contra's travels in
    // the structured `app.dialects` section instead; the other forms' travel
    // as ordinary settings, so a backup needed no new section for them.
    kActiveDialectRefEcdKey,
    kActiveDialectRefSquareKey,
    // How each form writes a figure's count (#2231);
    // `figureCountFormatFromStored` rejects a token the form does not offer.
    kFigureCountFormatContraKey,
    kFigureCountFormatSquareKey,
    kFigureCountFormatEcdKey,
  ])
    key: _isString,

  // The legacy starting-program template is a JSON string with an
  // invariant-checked semantic codec, not merely an arbitrary string.
  kDefaultStartingProgramKey: _isValidStartingProgramTemplate,
  // Program templates (#2337): the order is a list of distinct template ids,
  // the default an id or `blank`. Each template is checked by its prefix in
  // [_backupSettingPrefixValidators].
  kProgramTemplateOrderKey: _isValidProgramTemplateOrder,
  kProgramTemplateDefaultKey: _isValidProgramTemplateDefault,
  kDefaultImportTagNamesKey: _isValidDefaultImportTagNames,

  // Numbers. The in-Perform manual text scale is used for layout sizing, so a
  // non-finite (NaN/Infinity) value is rejected outright rather than flowing
  // into a size calculation. It mirrors the live reader's contract exactly
  // (`PerformA11yPrefsStore._readTextScale`): finite and at or above the enforced
  // minimum, with NO upper cap — the in-view A+ control is intentionally
  // unbounded, so a large-but-finite manual size is a legitimate low-vision
  // preference that must survive a restore.
  kPerformTextScaleKey: _isValidPerformScale,
  // Retention window is a non-negative day count (0 = "never auto-purge"). A
  // negative or non-int value is rejected so it can't silently alter purging.
  kSoftDeleteRetentionKey: _isNonNegativeInt,
  kVenueCallCountKey: _isVenueCallCount,
  // Seconds the Undo prompt stays, or 0 for "until I close it": only a value
  // Settings offers, so a restore cannot set a duration the picker cannot show.
  kUndoPromptSecondsKey: _isUndoPromptSeconds,
  // Only a window Settings offers (#2352).
  kCalendarImportWindowMonthsKey: (v) =>
      v is int && calendarImportWindowFromStored(v) == v,
  kCalendarImportTitleFilterKey: _isString,
  kCalendarImportOnStartupKey: _isBool,
  kCalendarStartupModeKey: (v) =>
      v is String && CalendarStartupMode.fromStored(v).name == v,
  // The rule picker's order (#2341): only an order Settings offers.
  kEventRuleOrderKey: (v) =>
      v is String && EventRuleOrder.fromStored(v).name == v,

  // Structured container blobs. Their controllers decode the CONTENTS
  // defensively (skipping bad entries), so here we only enforce the outer
  // container kind that each decoder expects.
  kWalkthroughSnippetsKey: _isMap,
  // Another dance form's custom dialects, a JSON list the library decodes
  // entry by entry (DialectLibraryController.load).
  kCustomDialectsEcdKey: _isList,
  kCustomDialectsSquareKey: _isList,
  kFormationColorOverridesKey: _isMap,
  // Shorthand mappings persist as a JSON list; the decoder also tolerates a raw
  // JSON string, so accept either and let it validate entries.
  kShorthandMappingsKey: _isListOrString,
  kCompoundShorthandsKey: _isListOrString,
  kUserFigureShorthandsKey: _isListOrString,
  // Collection tile fields (#767), hidden filter sections (#1419), and the
  // shared-program dance-field picker (#1434) persist as JSON lists of name
  // strings; every decoder (`decodeStored`) treats a non-List as "unset" and
  // drops non-String entries, so only the container is enforced.
  kCollectionTileVisibleFieldsKey: _isList,
  kCollectionHiddenFacetsKey: _isList,
  kProgramDanceShareFieldsKey: _isList,
  // The shareable-text normalisation scope marker (`_backupLocalState`, kept
  // in backups by #1134) is a JSON object recording the algorithm version and
  // the exact column / key scope the pass covered. `ensureMigrated` compares
  // its stored text with the live scope and re-runs the pass on any mismatch,
  // so a wrong-but-Map value costs one idempotent pass; a non-Map is dropped.
  shareableTextNormalisationScopeKey: _isMap,
  // Program-matrix column config (issue #935): a JSON object the codec must be
  // able to parse. `MatrixColumnConfig.decode` throws on a malformed blob
  // (wrong types, mis-namespaced/duplicate custom ids) and the live loader
  // falls back to the empty default via `tryDecode` — but a restore is a trust
  // boundary, so reject a wrong-shaped value here rather than persisting it and
  // relying on the reader. Only a Map that round-trips through the codec passes.
  kProgramMatrixColumnsKey: _isValidMatrixColumnConfig,
  // Calling-card settings: a JSON object whose every field the live decoder
  // would read as written. Its decoder repairs a bad field on its own, but a
  // restore is a trust boundary, so a value it would have to repair is
  // dropped here rather than persisted.
  kCallingCardSettingsKey: CallingCardSettings.isWellFormed,
  // What suggestions look for (#2343): a JSON object with a version. A
  // version-1 value must use only known choices; a newer one is kept as it
  // stands, since this build keeps it without reading it.
  kSuggestionSettingsKey: isValidStoredSuggestionSettings,
  // Which Keep items start on in Perform's swap sheet (#2346): a JSON object
  // with a version. A version-1 value must hold a bool for each item; a newer
  // one is kept as it stands, since this build keeps it without reading it.
  kPerformSwapDefaultsKey: isValidStoredPerformSwapDefaults,
};

bool _isBool(Object? v) => v is bool;
bool _isString(Object? v) => v is String;
bool _isValidDefaultImportTagNames(Object? v) =>
    tryDecodeDefaultImportTagNames(v) != null;

bool _isValidStartingProgramTemplate(Object? v) =>
    tryDecodeStartingProgramTemplate(v) != null;
bool _isValidProgramTemplateOrder(Object? v) =>
    tryDecodeProgramTemplateOrder(v) != null;
bool _isValidProgramTemplateDefault(Object? v) =>
    tryDecodeProgramTemplateDefault(v) != null;

/// Validators for settings keys built at runtime from a prefix and an id, as
/// [_backupSettingValidators] is for exact keys. A key matches the longest
/// prefix it starts with; the validator gets the whole key, so it can check
/// the id too.
final Map<String, bool Function(String key, Object? value)>
_backupSettingPrefixValidators = {
  // One program template per key (#2337): the strict template decoder, which
  // also rejects an id that cannot name a template, a slot rule (#2338)
  // outside a version 2 or 3 value, and event-rule ids (#2342) outside a
  // version 3 value or not exactly as the encoder writes them.
  kProgramTemplateKeyPrefix: (key, value) =>
      tryDecodeProgramTemplate(
        key.substring(kProgramTemplateKeyPrefix.length),
        value,
      ) !=
      null,
  // One saved search per key (#2325): read with the codec that wrote it, as it
  // will be stored, which never throws and rejects an empty id, so a crafted
  // backup cannot restore a value the app would then have to defend against.
  savedSearchKeyPrefix: (key, value) => SavedSearch.decodeAsStored(
    key.substring(savedSearchKeyPrefix.length),
    value,
  ).isOk,
  // One lesson per key (ADR-015), read the same way. One that a newer build may
  // have written is accepted unread: this device can hold it from a peer, and
  // refusing it would delete it here and, by sync, there. The repository lists
  // it as unreadable.
  wordingLessonKeyPrefix: (key, value) {
    final read = TaughtLesson.decodeAsStored(
      key.substring(wordingLessonKeyPrefix.length),
      value,
    );
    return read.isOk || read.mayBeNewer;
  },
  // The day each of those last read a line on.
  wordingLessonUsedKeyPrefix: (key, value) =>
      key.substring(wordingLessonUsedKeyPrefix.length).trim().isNotEmpty &&
      readWordingLessonUsed(value) != null,
};
bool _isNonNegativeInt(Object? v) => v is int && v >= 0;
bool _isUndoPromptSeconds(Object? v) =>
    v is int && undoPromptSecondsFromStored(v) == v;
bool _isVenueCallCount(Object? v) =>
    v is int && v >= 0 && v <= kVenueCallCountMax;
bool _isValidPerformScale(Object? v) =>
    v is num && v.isFinite && v >= kPerformMinScale;
bool _isMap(Object? v) => v is Map;
bool _isList(Object? v) => v is List;
bool _isListOrString(Object? v) => v is List || v is String;

/// Accepts a program-matrix column config only when it is a JSON object the
/// codec can fully parse (`MatrixColumnConfig.tryDecode` returns non-null),
/// dropping any malformed or wrong-typed blob so it never reaches the throwing
/// decode path at restore.
bool _isValidMatrixColumnConfig(Object? v) =>
    v is Map && MatrixColumnConfig.tryDecode(v) != null;

/// Validates a restored settings [value] for [key] against the backup schema.
///
/// Returns `true`/`false` when [key] has a declared schema (valid vs. reject),
/// or `null` when [key] is unknown to the schema — the caller passes such
/// forward-compatible keys through unchanged (see [_backupSettingValidators]).
/// Never throws: the whole point is that no restored value can abort the apply.
bool? validateBackupSettingValue(String key, Object? value) {
  final validator = _backupSettingValidators[key];
  if (validator != null) return validator(value);
  String? prefix;
  for (final candidate in _backupSettingPrefixValidators.keys) {
    if (key.startsWith(candidate) &&
        (prefix == null || candidate.length > prefix.length)) {
      prefix = candidate;
    }
  }
  if (prefix == null) return null;
  return _backupSettingPrefixValidators[prefix]!(key, value);
}
