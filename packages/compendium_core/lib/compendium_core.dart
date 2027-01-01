/// Pure-Dart domain core for Caller's Compendium.
///
/// Contains the domain model, figure taxonomy, dialect engine, and import
/// parsers. This package must remain free of Flutter dependencies so the
/// domain layer stays portable and independently testable (ADR-001).
library;

export 'src/analysis/event_rule_picker.dart';
export 'src/analysis/event_rules.dart';
export 'src/analysis/half_calling_stats.dart';
export 'src/analysis/matrix_column_config.dart';
export 'src/analysis/perform_swap_defaults.dart';
export 'src/analysis/program_matrix.dart';
export 'src/analysis/repertoire_stats.dart';
export 'src/analysis/suggestion_rules.dart';
export 'src/analysis/suggestion_settings.dart';
export 'src/analysis/suggestions.dart';
export 'src/analysis/suggestion_worker.dart';
export 'src/csv/csv_name_list.dart';
export 'src/csv/csv_reader.dart';
export 'src/csv/csv_writer.dart';
export 'src/diagnostics/crash_log_record.dart';
export 'src/diagnostics/crash_redactor.dart';
export 'src/dialect/author_role_terms.dart';
export 'src/dialect/canonicalize.dart';
export 'src/dialect/role_canonicalizer.dart';
export 'src/dialect/dialect.dart';
export 'src/dialect/dialects_by_form.dart';
export 'src/dialect/renderer.dart';
export 'src/dialect/substitution.dart' show Substitutor;
export 'src/dialect/wording_conditions.dart';
export 'src/export/dance_card_content.dart';
export 'src/export/dance_card_fields.dart';
export 'src/export/dance_share_fields.dart';
export 'src/export/dance_text.dart';
export 'src/export/export_labels.dart';
export 'src/export/program_calendar.dart';
export 'src/export/program_text.dart';
export 'src/imports/author_tokenizer.dart' hide authorDelimiterPattern;
export 'src/imports/csv_adapter.dart';
export 'src/imports/csv_import.dart';
export 'src/imports/counted_figures.dart' show anyCountedFigure;
export 'src/imports/dance_organiser_adapter.dart';
export 'src/imports/dance_organiser_import.dart';
export 'src/imports/dance_organiser_programs.dart';
export 'src/imports/import_work_runner.dart';
export 'src/imports/rtf_text.dart';
export 'src/imports/ical_feed.dart';
export 'src/imports/callers_companion_mapping.dart';
export 'src/imports/callers_companion_programs.dart';
export 'src/imports/callers_companion_related_dances.dart';
export 'src/imports/callers_companion_usr_adapter.dart';
export 'src/imports/callers_companion_usr_archive.dart';
export 'src/imports/callers_companion_usr_import.dart';
export 'src/imports/callersbox_adapter.dart';
export 'src/imports/callersbox_figure_dialect.dart';
export 'src/imports/compendium_archive_import.dart';
export 'src/imports/callersbox_search.dart';
export 'src/imports/callers_companion_text_adapter.dart';
export 'src/imports/dance_choreography_reimport.dart';
export 'src/imports/dedupe.dart';
export 'src/imports/contradb_adapter.dart';
export 'src/imports/contradb_advanced_filter.dart';
export 'src/imports/contradb_figure_dialect.dart';
export 'src/imports/contradb_html_adapter.dart';
export 'src/imports/contradb_program.dart';
export 'src/imports/contradb_program_index.dart';
export 'src/imports/contradb_search.dart';
export 'src/imports/figure_diff.dart';
export 'src/imports/ecd_figure_parser.dart';
export 'src/imports/ecd_bars.dart';
export 'src/imports/ecd_formation.dart';
export 'src/imports/figure_parser.dart';
export 'src/imports/figure_front_end_fan_out.dart';
export 'src/imports/figure_line_text.dart';
export 'src/imports/heading_lines.dart';
export 'src/imports/repeated_passages.dart' show RepeatedPassage;
export 'src/imports/borrowed_figure_reading.dart' show leavesLineUnread;
export 'src/imports/figure_text_lines.dart';
export 'src/imports/figure_text_scrub.dart';
export 'src/imports/free_text_entry.dart'
    show
        maxFreeTextEntryLength,
        parseFreeTextFigureEntry,
        readContraFacingLine,
        shorthandTokenShadowsFigure,
        splitShorthandClauses,
        splitShorthandCount;
export 'src/imports/fmp/fmp_reader.dart';
export 'src/imports/generic_json_adapter.dart';
export 'src/imports/import_error.dart';
export 'src/imports/import_pipeline.dart';
export 'src/imports/label_lines.dart';
export 'src/imports/learned_wordings.dart';
export 'src/imports/lesson_entries.dart';
export 'src/imports/published_collection.dart';
export 'src/imports/text_document_adapter.dart';
export 'src/imports/insert_call_shorthands.dart';
export 'src/imports/program_import_marker.dart';
export 'src/imports/program_slot_note.dart';
export 'src/imports/raw_record.dart';
export 'src/imports/reparse_custom_figures.dart';
export 'src/imports/compound_shorthands.dart';
export 'src/imports/user_figure_import.dart';
export 'src/imports/user_figure_shorthands.dart';
export 'src/imports/shorthand_mappings.dart';
export 'src/imports/share_metadata_import.dart';
export 'src/imports/source_adapter.dart';
export 'src/imports/structured_draft.dart';
export 'src/imports/taught_lesson.dart';
export 'src/imports/title_article.dart';
export 'src/imports/title_punctuation.dart';
export 'src/imports/unread_sides.dart';
export 'src/imports/venue_dedupe.dart';
export 'src/imports/while_container.dart';
export 'src/model/bar_count.dart';
export 'src/model/bar_timing.dart';
export 'src/model/choreographer.dart';
export 'src/model/collection_import_event.dart';
export 'src/model/custom_field.dart';
export 'src/model/dance.dart';
export 'src/model/difficulty_level.dart';
export 'src/model/user_glossary.dart';
export 'src/model/dance_link.dart';
export 'src/model/ecd_formation_fields.dart';
export 'src/model/enums.dart';
export 'src/model/event_rule.dart';
export 'src/model/figure.dart';
export 'src/model/figure_line.dart';
export 'src/model/part_headings.dart';
export 'src/model/step_marks.dart';
export 'src/model/figure_source.dart';
export 'src/model/tunes_source.dart';
export 'src/model/formation.dart';
export 'src/model/partial_date.dart';
export 'src/model/phrase_structure.dart';
export 'src/model/program.dart';
export 'src/model/provenance.dart';
export 'src/model/published_source.dart';
export 'src/model/source_citation.dart';
export 'src/model/tag.dart';
export 'src/model/tune_place.dart';
export 'src/model/venue.dart';
export 'src/privacy/data_classification.dart';
export 'src/privacy/field_registry.dart';
export 'src/privacy/settings_registry.dart';
export 'src/search/search_sort.dart';
export 'src/taxonomy/figure_param_domain.dart';
export 'src/search/builder_nodes.dart';
export 'src/search/collection_facet_ids.dart';
export 'src/search/collection_search_state.dart';
export 'src/search/collection_sort.dart';
export 'src/search/collection_panel_state.dart';
export 'src/search/saved_search.dart';
export 'src/search/saved_search_resolver.dart';
export 'src/search/saved_search_text.dart';
export 'src/search/search_clock.dart';
export 'src/search/swap_keep.dart';
export 'src/search/title_match.dart';
export 'src/search/title_sort_key.dart';
export 'src/search/filter.dart';
export 'src/storage/calling_history_scope.dart'
    show CallingHistoryTracking, normalizeCallingHistoryCaller;
export 'src/storage/duplicate_natural_key.dart' show DuplicateNaturalKeyError;
export 'src/storage/figure_reparse.dart';
export 'src/storage/shareable_text.dart';
export 'src/storage/owed_repairs.dart';
export 'src/search/ecd_set_filter.dart';
export 'src/search/filter_compiler.dart';
export 'src/search/fts_query.dart';
export 'src/search/search_enrichment.dart';
export 'src/search/search_fold.dart';
export 'src/serialization/archive_codec.dart';
export 'src/serialization/archive_user_figures.dart';
export 'src/serialization/archive_service.dart';
export 'src/serialization/compendium_archive.dart';
export 'src/serialization/figure_codec.dart';
export 'src/sync/blob_batch_frames.dart';
export 'src/sync/canonical_json.dart';
export 'src/sync/sync_record_kind.dart';
export 'src/sync/sync_codec.dart';
export 'src/sync/sync_id.dart'
    show
        SyncId,
        deriveSyncIdKey,
        decodeSyncCredential,
        encodeSyncCredential,
        estimateSyncIdStrengthBits,
        generateSyncId,
        isValidSyncId,
        normalizeSyncId,
        syncIdMaxCodePoints,
        syncIdMaxWordCodePoints,
        syncIdStrengthWarningBits,
        syncIdWordCount,
        validateSyncId;
export 'src/sync/sync_merge.dart';
export 'src/sync/sync_quarantine.dart';
export 'src/sync/sync_reconciliation.dart';
export 'src/sync/sync_report.dart';
export 'src/sync/sync_retained_fields.dart';
export 'src/sync/sync_withdrawn_settings.dart';
export 'src/sync/sync_apply.dart';
export 'src/sync/sync_capabilities.dart';
export 'src/sync/sync_admission.dart';
export 'src/sync/sync_review.dart';
export 'src/sync/sync_conflict_compare.dart';
export 'src/sync/sync_review_resolver.dart';
export 'src/sync/sync_storage.dart';
export 'src/sync/sync_text_limits.dart';
export 'src/sync/server/sync_id_server.dart';
export 'src/sync/wire_mapping.dart';
export 'src/snippet/snippet_library.dart';
export 'src/snippet/snippet_signature.dart';
export 'src/snippet/walkthrough_assembler.dart';
export 'src/storage/database.dart'
    show
        CompendiumDatabase,
        derivedRebuildRequiredKey,
        inversePairNormalisationDoneKey,
        purgeCorruptionRepairDoneKey,
        sectionRuleVersionKey,
        starPromenadeHandRemovalDoneKey,
        gripSingleFileCanonicalInclusionDoneKey,
        chainHandBackfillDoneKey,
        promenadeTurnCircleWordingCanonicalRebuildDoneKey,
        compactDosidoSeesawCanonicalRebuildDoneKey,
        taxonomyV33CanonicalRebuildDoneKey,
        taxonomyV34CanonicalRebuildDoneKey,
        taxonomyV35FigureNormalizationDoneKey,
        taxonomyV37CanonicalRebuildDoneKey,
        taxonomyV38CanonicalRebuildDoneKey,
        taxonomyV39CanonicalRebuildDoneKey,
        ecdTaxonomyCanonicalRebuildDoneKey,
        squareTaxonomyCanonicalRebuildDoneKey,
        ecdTaxonomyV2CanonicalRebuildDoneKey,
        callersBoxRollAwayRoleRepairDoneKey,
        starPromenadeCenterNoteMigrationDoneKey,
        ecdTurnSingleFacingNoteMigrationDoneKey,
        ecdSetBothSidesBackfillDoneKey,
        rollAwayPreV41HalfSashayRepairDoneKey,
        callersBoxRollAwayStayPutRepairDoneKey,
        shareableTextNormalisationScopeKey,
        borrowedTwinUpgradeFingerprintKey,
        normalisationDerivedIndexRepairDoneKey,
        customFieldIndexRepairDoneKey,
        customNumberIndexRepairDoneKey,
        kSectionRuleVersion,
        kCompendiumSchemaVersion,
        kMinSupportedSchemaVersion;
export 'src/storage/database_setup.dart'
    show applyCompendiumSqliteSetup, compendiumSqliteBusyTimeoutMs;
// Only the pure pieces of the timestamp and existence modules are public: the
// timestamp rules, the ticks they are pinned to, and the unix-seconds
// conversion, all of which the tests exercise directly.
//
// The SQL writers (`applyUpsertExistence`, `stampExistenceTransition`,
// `raiseExistenceAbove`, `adoptTombstonedNaturalKey`, `seedExistenceIfMissing`)
// are deliberately NOT exported. They take a [CompendiumDatabase] and mutate rows in place, so
// exporting them would offer callers a way around the repository layer — and
// "all access through repositories" is the storage design's central rule
// (docs/design/storage.md), not a convention. Every existence stamp has to go
// through the repository that also maintains the row's other invariants, so
// keep these internal to `lib/src/storage/`.
export 'src/storage/existence.dart' show existenceStampTick, nextExistenceStamp;
export 'src/storage/permanent_deletion.dart';
export 'src/model/stored_timestamp.dart'
    show nextStoredTimestamp, storedTimestampTick, unixSeconds;
export 'src/storage/repositories/choreographer_repository.dart';
export 'src/storage/repositories/collection_import_event_repository.dart';
export 'src/storage/repositories/custom_field_repository.dart'
    show
        CustomFieldDefRepository,
        CustomFieldInUseException,
        decodeCustomFieldValue,
        encodeCustomFieldValue;
export 'src/storage/repositories/dance_repository.dart';
export 'src/storage/repositories/difficulty_level_errors.dart';
export 'src/storage/repositories/difficulty_level_repository.dart';
export 'src/storage/repositories/user_glossary_repository.dart';
export 'src/storage/repositories/event_rule_repository.dart';
export 'src/storage/repositories/program_repository.dart';
export 'src/storage/repositories/published_source_repository.dart';
export 'src/storage/repositories/reference_edit_repository.dart';
export 'src/storage/repositories/repertoire_repository.dart';
export 'src/storage/repositories/repositories.dart';
export 'src/storage/repositories/saved_search_repository.dart';
export 'src/storage/repositories/settings_repository.dart';
export 'src/storage/repositories/sync_local_repository.dart';
export 'src/storage/repositories/tag_repository.dart';
export 'src/storage/repositories/venue_repository.dart';
export 'src/storage/repositories/wording_lesson_repository.dart';
export 'src/taxonomy/cast_vocabulary.dart';
export 'src/taxonomy/compound_definition.dart';
export 'src/taxonomy/container_destination.dart';
export 'src/taxonomy/contra_taxonomy.dart';
export 'src/taxonomy/borrowed_twin_upgrade.dart';
export 'src/taxonomy/figure_as_stored.dart';
export 'src/taxonomy/figure_counterparts.dart';
export 'src/taxonomy/form_figures.dart';
export 'src/taxonomy/sequence_span.dart';
export 'src/taxonomy/ecd_taxonomy.dart';
export 'src/taxonomy/square_taxonomy.dart';
export 'src/taxonomy/figure_glossary.dart';
export 'src/taxonomy/gate_facing.dart';
export 'src/taxonomy/mirror_figures.dart';
export 'src/taxonomy/glossary_names.dart';
export 'src/taxonomy/move_def.dart';
export 'src/taxonomy/dance_formation_context.dart';
export 'src/taxonomy/offerable_dancer_sets.dart';
export 'src/taxonomy/param_change_rules.dart';
export 'src/taxonomy/param_opposites.dart';
export 'src/taxonomy/param_types.dart';
export 'src/taxonomy/taxonomy.dart';
export 'src/taxonomy/taxonomy_registry.dart';
export 'src/taxonomy/user_figure_definition.dart';
export 'src/taxonomy/user_figure_seed.dart';
export 'src/taxonomy/user_figure_switch.dart';
export 'src/taxonomy/user_figure_use.dart';
export 'src/util/argb.dart';
export 'src/util/colour_name_seed.dart';
export 'src/util/inline_emphasis.dart';
export 'src/util/json_depth.dart';
export 'src/util/pay_format.dart';
export 'src/util/text_sanitizer.dart';
export 'src/util/uuid.dart';
export 'src/validation/validation.dart';
