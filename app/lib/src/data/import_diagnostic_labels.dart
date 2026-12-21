import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';

/// Localized presentation of the core import diagnostics rendered directly in
/// the import review screen: per-record [ImportError]s and per-draft/per-program
/// [ImportIssue] notes.
///
/// The core adapters keep a stable discriminator on each diagnostic — an
/// [ImportIssue.code] string and an [ImportError.stage] — while their `message`
/// is an internal English diagnostic that is **not** displayed in a localized
/// UI. This mapper turns those discriminators into localized strings at the
/// presentation boundary, mirroring `import_error_labels.dart`.
///
/// Security (CWE-209): the returned strings are generic, user-safe prose. They
/// never echo raw lower-layer/parser text, file paths, or untrusted external
/// values (raw move names, pasted level/type/formation strings, JSON/HTML
/// parser output). Those live only on the diagnostic's `message`/`toString`
/// (logs) — for an unmapped code the raw detail is appended only under
/// [kDebugMode], never in a release build.

/// The [ImportIssue] codes this mapper localizes explicitly. Any other code
/// falls back to [AppLocalizations.importIssueGeneric]. Exposed for the coverage
/// test that guards against a silent English leak.
const Set<String> mappedImportIssueCodes = {
  'archive_custom_field_key_conflict',
  'archive_entries_unreadable',
  'archive_newer_schema',
  'archive_program_empty_slot',
  'archive_program_unresolved_dance',
  'archive_program_unresolved_venue',
  'archive_read_error',
  'archive_read_warning',
  'archive_related_dance_unresolved',
  'callersbox_direction_unmapped',
  'callersbox_formation_unclassified',
  'callersbox_phrase_structure_unreadable',
  'callersbox_progression_unmapped',
  'callersbox_search_tier',
  'cc_bars_meter_mixed',
  'cc_bars_meter_unstated',
  'cc_date_assumed_mdy',
  'cc_date_reduced_precision',
  'cc_missing_title',
  'cc_new_level',
  'cc_inactive_level',
  'cc_program_deleted_dance',
  'cc_program_empty_slot',
  'cc_program_unparsed_date',
  'cc_program_unresolved_dance',
  'cc_rating_out_of_range',
  'cc_unmapped_formation',
  'cc_unmapped_level',
  'cc_unmapped_progression',
  'cc_unmapped_type',
  'cc_unparsed_date',
  'cc_unparsed_rating',
  'cc_user_field_key_adjusted',
  'cc_user_field_label_missing',
  'contradb_figures_unreadable',
  'csv_becket_assumed_cw',
  'csv_value_kept_in_notes',
  'dance_organiser_events_skipped',
  'dance_organiser_events_unreadable',
  'dance_organiser_form_undecided',
  'dance_organiser_instructions_incomplete',
  'dance_organiser_programme_incomplete',
  'dance_organiser_unmapped_formation',
  'contradb_formation_unclassified',
  'contradb_html_beats_unreadable',
  'contradb_html_formation_unclassified',
  'contradb_html_missing_title',
  'contradb_html_no_figures_table',
  'contradb_move_fallback',
  'contradb_param_unmapped',
  'cc_related_dance_unresolved',
  'duplicate_external_id_in_batch',
  'usr_file_truncated',
  'usr_figures_from_dance_rows',
  'usr_phrase_groups_orphaned',
  'usr_lines_dropped',
  'usr_sets_skipped',
  'usr_related_rows_skipped',
  'usr_terms_skipped',
};

/// How many entries the import's file-level [warnings] say could not be read
/// (`archive_entries_unreadable`, #3119); 0 when none.
int unreadableEntryCountOf(List<ImportIssue> warnings) {
  var total = 0;
  for (final w in warnings) {
    if (w.code != archiveEntriesUnreadableCode) continue;
    final count = w.data['count'];
    if (count is int && count > 0) total += count;
  }
  return total;
}

/// Localized message for an [ImportIssue] surfaced in the import review.
String importIssueMessage(AppLocalizations l10n, ImportIssue issue) {
  final localized = _localizedImportIssue(l10n, issue);
  if (localized != null) return localized;
  // Unmapped code: generic, non-leaking fallback. The diagnostic English is
  // appended only in debug builds to aid development — never in release
  // (CWE-209).
  return kDebugMode
      ? '${l10n.importIssueGeneric} [${issue.code}: ${issue.message}]'
      : l10n.importIssueGeneric;
}

/// Localized name of the dance date field a date-parsing note concerns, from the
/// safe `composed`/`revised` discriminator carried on the issue. Returns `null`
/// for a missing/unrecognized field so the caller degrades to the generic
/// message rather than mislabeling the field.
String? _dateField(AppLocalizations l10n, Object? field) => switch (field) {
  'composed' => l10n.importDateFieldComposed,
  'revised' => l10n.importDateFieldRevised,
  _ => null,
};

String? _localizedImportIssue(AppLocalizations l10n, ImportIssue issue) {
  final data = issue.data;
  switch (issue.code) {
    case 'archive_program_empty_slot':
    case 'cc_program_empty_slot':
      return l10n.importIssueProgramEmptySlot;
    case 'archive_program_unresolved_dance':
    case 'cc_program_unresolved_dance':
      return l10n.importIssueProgramUnresolvedDance;
    case 'cc_program_deleted_dance':
      return l10n.importIssueProgramDeletedDance;
    case 'archive_program_unresolved_venue':
      return l10n.importIssueProgramUnresolvedVenue;
    case 'archive_read_error':
      return l10n.importIssueArchiveReadError;
    case 'archive_read_warning':
      return l10n.importIssueArchiveReadWarning;
    case 'archive_newer_schema':
      return l10n.importIssueArchiveNewerSchema;
    case 'archive_entries_unreadable':
      // Only the count: the entries' own text could echo the file (CWE-209).
      final count = data['count'];
      return count is int && count > 0
          ? l10n.importIssueArchiveEntriesUnreadable(count)
          : null;
    case 'archive_custom_field_key_conflict':
      // Both values are the receiver's own: their field's label, and their
      // key plus a number. A clash between two of the file's own fields
      // carries neither, so the file's text is never shown.
      final label = data['label'];
      final key = data['key'];
      return label is String && key is String
          ? l10n.importIssueArchiveCustomFieldKeyConflict(label, key)
          : l10n.importIssueArchiveCustomFieldKeyConflictGeneric;
    case 'usr_file_truncated':
      return l10n.importIssueUsrFileTruncated;
    case 'usr_figures_from_dance_rows':
      return l10n.importIssueUsrFiguresFromDanceRows;
    case 'usr_phrase_groups_orphaned':
      return l10n.importIssueUsrPhraseGroupsOrphaned;
    case 'usr_lines_dropped':
      return l10n.importIssueUsrLinesDropped;
    case 'usr_sets_skipped':
      return l10n.importIssueUsrSetsSkipped;
    case 'usr_related_rows_skipped':
      return l10n.importIssueUsrRelatedRowsSkipped;
    case 'usr_terms_skipped':
      return l10n.importIssueUsrTermsSkipped;
    case 'callersbox_direction_unmapped':
      return l10n.importIssueDirectionUnmapped;
    case 'csv_becket_assumed_cw':
      return l10n.importIssueBecketAssumedClockwise;
    case 'csv_value_kept_in_notes':
      return switch (data['column']) {
        final int column when column > 0 =>
          l10n.importIssueCsvValueKeptInNotesColumn(column),
        _ => l10n.importIssueCsvValueKeptInNotes,
      };
    case 'callersbox_formation_unclassified':
    case 'contradb_formation_unclassified':
    case 'contradb_html_formation_unclassified':
      return l10n.importIssueFormationUnclassified;
    case 'callersbox_phrase_structure_unreadable':
      return l10n.importIssuePhraseStructureUnreadable;
    case 'callersbox_progression_unmapped':
      return l10n.importIssueProgressionUnmapped;
    case 'callersbox_search_tier':
      return l10n.importIssueMetadataOnlyStub;
    case 'cc_date_assumed_mdy':
      final field = _dateField(l10n, data['field']);
      return field == null ? null : l10n.importIssueDateAssumedMdy(field);
    case 'cc_date_reduced_precision':
      final year = data['year'];
      final field = _dateField(l10n, data['field']);
      // Fall back to the generic message rather than render "year 0" or
      // mislabel the field when the recovered year / field is absent/ill-typed.
      return (year is int && field != null)
          ? l10n.importIssueDateReducedPrecision(year, field)
          : null;
    case 'cc_missing_title':
    case 'contradb_html_missing_title':
      return l10n.importIssueMissingTitle;
    case 'cc_program_unparsed_date':
      return l10n.importIssueProgramUnparsedDate;
    case 'cc_rating_out_of_range':
      return l10n.importIssueRatingOutOfRange;
    case 'cc_unmapped_formation':
    case 'dance_organiser_unmapped_formation':
      return l10n.importIssueUnmappedFormation;
    case 'dance_organiser_form_undecided':
      return l10n.importIssueDanceOrganiserFormUndecided;
    case 'dance_organiser_instructions_incomplete':
      return l10n.importIssueDanceOrganiserInstructionsIncomplete;
    case 'dance_organiser_programme_incomplete':
      return l10n.importIssueDanceOrganiserProgrammeIncomplete;
    case 'dance_organiser_events_skipped':
      return l10n.importIssueDanceOrganiserEventsSkipped;
    case 'dance_organiser_events_unreadable':
      return l10n.importIssueDanceOrganiserEventsUnreadable;
    case 'cc_unmapped_level':
    case 'cc_inactive_level':
      return l10n.importIssueUnmappedLevel;
    case 'cc_new_level':
      final level = data['level'];
      return level is String ? l10n.importIssueNewLevel(level) : null;
    case 'cc_unmapped_progression':
      return l10n.importIssueUnmappedProgression;
    case 'cc_unmapped_type':
      return l10n.importIssueUnmappedType;
    case 'cc_bars_meter_mixed':
      return l10n.importIssueBarsMeterMixed;
    case 'cc_bars_meter_unstated':
      return l10n.importIssueBarsMeterUnstated;
    case 'cc_unparsed_date':
      final field = _dateField(l10n, data['field']);
      return field == null ? null : l10n.importIssueUnparsedDate(field);
    case 'cc_unparsed_rating':
      return l10n.importIssueUnparsedRating;
    case 'cc_user_field_key_adjusted':
      return l10n.importIssueCcUserFieldKeyAdjusted;
    case 'cc_user_field_label_missing':
      return l10n.importIssueCcUserFieldLabelMissing;
    case 'contradb_figures_unreadable':
      return l10n.importIssueFiguresUnreadable;
    case 'contradb_html_beats_unreadable':
      return l10n.importIssueBeatsUnreadable;
    case 'contradb_html_no_figures_table':
      return l10n.importIssueNoFiguresTable;
    case 'contradb_move_fallback':
      // Both variants (malformed figure / unknown move) carry the safe 0-based
      // figure index; surface it as a 1-based position. The untrusted source
      // move name is never shown.
      return issue.figureIndex == null
          ? l10n.importIssueMoveFallback
          : l10n.importIssueMoveFallbackAt(issue.figureIndex! + 1);
    case 'contradb_param_unmapped':
      // Two variants share this code: a named-parameter conversion failure
      // (carries a safe taxonomy parameter name) and a positional-count
      // overflow (carries safe counts). The untrusted source move name and raw
      // value are never surfaced.
      if (data['param'] is String) {
        return l10n.importIssueParamValueUnmapped(data['param'] as String);
      }
      if (data['provided'] is int && data['mapped'] is int) {
        return l10n.importIssueParamCountUnmapped(
          data['provided'] as int,
          data['mapped'] as int,
        );
      }
      return l10n.importIssueParamUnmapped;
    case 'archive_related_dance_unresolved':
    case 'cc_related_dance_unresolved':
      return l10n.importIssueRelatedDanceUnresolved;
    case 'duplicate_external_id_in_batch':
      return l10n.importIssueDuplicateExternalIdInBatch;
    default:
      return null;
  }
}

/// Localized message for a per-record [ImportError] surfaced in the import
/// review. Keyed on the typed [ImportError.code] first, falling back to the
/// [ImportError.stage] discriminator for [ImportErrorCode.unknown]; the raw
/// `message` (which may wrap opaque parser text or echo user content) is never
/// rendered — it stays on the error for logging only (CWE-209).
String importRecordErrorMessage(
  AppLocalizations l10n,
  ImportError error,
) => switch (error.code) {
  ImportErrorCode.emptyFile => l10n.importRecordErrorEmptyFile,
  ImportErrorCode.notJson => l10n.importRecordErrorNotJson,
  ImportErrorCode.notCompendiumArchive =>
    l10n.importRecordErrorNotCompendiumArchive,
  ImportErrorCode.notCallersBoxDance =>
    l10n.importRecordErrorNotCallersBoxDance,
  ImportErrorCode.notContraDbDance => l10n.importRecordErrorNotContraDbDance,
  ImportErrorCode.notUsrDatabase => l10n.importRecordErrorNotUsrDatabase,
  ImportErrorCode.fileTooLarge => l10n.importRecordErrorFileTooLarge,
  ImportErrorCode.noDanceAtId => l10n.importRecordErrorNoDanceAtId,
  ImportErrorCode.notAccessDatabase => l10n.importRecordErrorNotAccessDatabase,
  ImportErrorCode.encryptedDatabase => l10n.importRecordErrorEncryptedDatabase,
  ImportErrorCode.notDanceOrganiserDatabase =>
    l10n.importRecordErrorNotDanceOrganiserDatabase,
  ImportErrorCode.unknown => switch (error.stage) {
    ImportStage.discover => l10n.importRecordErrorDiscover,
    ImportStage.fetch => l10n.importRecordErrorFetch,
    ImportStage.parse => l10n.importRecordErrorParse,
    ImportStage.dedupe => l10n.importRecordErrorDedupe,
    ImportStage.commit => l10n.importRecordErrorCommit,
  },
};
