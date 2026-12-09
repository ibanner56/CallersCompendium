/// Commits a planned Dance Organiser import (#2806): resolves the custom
/// field its levels go in and the published sources its collections name,
/// then hands the batch to [ImportPipeline].
library;

import 'dart:typed_data';

import '../model/custom_field.dart';
import '../model/enums.dart';
import '../model/published_source.dart';
import '../model/source_citation.dart';
import '../storage/repositories/custom_field_repository.dart';
import '../storage/repositories/published_source_repository.dart';
import '../storage/shareable_text.dart';
import 'dance_organiser_adapter.dart';
import 'dedupe.dart';
import 'import_pipeline.dart';
import 'source_adapter.dart';

/// A committed Dance Organiser import: the pipeline's [session], plus what
/// the commit created or restored besides dances, which
/// [DanceOrganiserImporter.undo] reverts.
class DanceOrganiserImportResult {
  DanceOrganiserImportResult(
    this.session, {
    this.createdFieldId,
    this.restoredFieldId,
    List<String> insertedSourceIds = const [],
    List<String> restoredSourceIds = const [],
  }) : insertedSourceIds = List.unmodifiable(insertedSourceIds),
       restoredSourceIds = List.unmodifiable(restoredSourceIds);

  final ImportSession session;

  /// The level field, when this commit created it.
  final String? createdFieldId;

  /// The level field, when this commit brought it back from Recently deleted.
  final String? restoredFieldId;

  /// Published sources this commit created for collections.
  final List<String> insertedSourceIds;

  /// Tombstoned published sources this commit restored for a collection.
  final List<String> restoredSourceIds;
}

/// Plans and writes a Dance Organiser import. Nothing is written before
/// [commit]: the plan carries a placeholder for the level field
/// ([kDanceOrganiserLevelPlaceholder]) and for each collection
/// ([kDanceOrganiserSourcePlaceholderPrefix]), which [commit] resolves first,
/// as the spreadsheet and `.USR` imports do theirs.
///
/// - **The level field** (maintainer decision 2 on #2806) is a number field
///   keyed [kDanceOrganiserLevelFieldKey]. A number field with that key is
///   reused, brought back from Recently deleted if it is there, so a
///   re-import fills the same field. If the key is held by a field of another
///   type, the field is created under `<key>_2` (or the next free suffix),
///   and the same rule finds it again next time.
/// - **A collection** is matched to a published source by title, normalised
///   and ignoring case ([naturalKeyMatchKey]), as the `.USR` import matches a
///   book: a live one is reused, a tombstoned one restored, and otherwise
///   one is created.
///
/// If the commit fails, what it created or restored is reverted before the
/// error is rethrown. [undo] reverts the dances, then removes what the
/// commit created and re-tombstones what it restored, each only when no
/// surviving dance uses it.
class DanceOrganiserImporter {
  DanceOrganiserImporter(
    this._pipeline,
    this._customFields,
    this._sources, {
    this.adapter,
  });

  final ImportPipeline _pipeline;
  final CustomFieldDefRepository _customFields;
  final PublishedSourceRepository _sources;

  /// The adapter [plan] reads a file with; only [plan] needs one.
  final DanceOrganiserAdapter? adapter;

  /// Plans the dances of a Dance Organiser file's [bytes] through the
  /// injected adapter.
  Future<ImportBatchResult> plan(Uint8List bytes) {
    final adapter = this.adapter;
    if (adapter == null) {
      throw StateError('DanceOrganiserImporter.plan needs an adapter');
    }
    return _pipeline.plan(adapter, ImportRequest(options: {'bytes': bytes}));
  }

  Future<DanceOrganiserImportResult> commit(
    ImportBatchResult batch, {
    required DateTime now,
    required String Function() newId,
    Map<int, DedupeResolution> resolutions = const {},
    List<String> defaultTagIds = const [],
    void Function(int done, int total)? onProgress,
  }) async {
    String? createdFieldId;
    String? restoredFieldId;
    final insertedSources = <String>[];
    final restoredSources = <String>[];
    try {
      String? fieldId;
      if (_usesLevel(batch)) {
        final field = await _resolveLevelField(now: now, newId: newId);
        fieldId = field.id;
        if (field.created) createdFieldId = field.id;
        if (field.restored) restoredFieldId = field.id;
      }
      final sourceIds = await _resolveSources(
        batch,
        now: now,
        newId: newId,
        inserted: insertedSources,
        restored: restoredSources,
      );
      final rewritten = ImportBatchResult(
        records: [
          for (final plan in batch.records)
            _rewrite(plan, fieldId: fieldId, sourceIds: sourceIds),
        ],
        errors: batch.errors,
        warnings: batch.warnings,
        dedupeIndex: batch.dedupeIndex,
      );
      final session = await _pipeline.commit(
        rewritten,
        now: now,
        newId: newId,
        resolutions: resolutions,
        defaultTagIds: defaultTagIds,
        onProgress: onProgress,
      );
      return DanceOrganiserImportResult(
        session,
        createdFieldId: createdFieldId,
        restoredFieldId: restoredFieldId,
        insertedSourceIds: insertedSources,
        restoredSourceIds: restoredSources,
      );
    } on Object {
      await _revert(
        createdFieldId: createdFieldId,
        restoredFieldId: restoredFieldId,
        insertedSources: insertedSources,
        restoredSources: restoredSources,
      );
      rethrow;
    }
  }

  /// Reverts [result]: the dances, then the field and sources it created or
  /// restored that no surviving dance uses.
  Future<void> undo(DanceOrganiserImportResult result) async {
    await _pipeline.undo(result.session);
    await _revert(
      createdFieldId: result.createdFieldId,
      restoredFieldId: result.restoredFieldId,
      insertedSources: result.insertedSourceIds,
      restoredSources: result.restoredSourceIds,
    );
  }

  static bool _usesLevel(ImportBatchResult batch) => batch.records.any(
    (r) => r.draft.dance.customFields.any(
      (v) => v.fieldId == kDanceOrganiserLevelPlaceholder,
    ),
  );

  Future<({String id, bool created, bool restored})> _resolveLevelField({
    required DateTime now,
    required String Function() newId,
  }) async {
    final existing = await _customFields.listAllWithDeleted();
    final usedIds = {for (final item in existing) item.field.id};
    for (var n = 1; n < 100; n++) {
      final key = n == 1
          ? kDanceOrganiserLevelFieldKey
          : '${kDanceOrganiserLevelFieldKey}_$n';
      final folded = naturalKeyMatchKey(key);
      final holders = [
        for (final item in existing)
          if (naturalKeyMatchKey(item.field.key) == folded) item,
      ];
      if (holders.isEmpty) {
        var id = newId();
        for (var i = 0; usedIds.contains(id) && i < 100; i++) {
          id = newId();
        }
        final def = CustomFieldDef(
          id: id,
          key: key,
          label: kDanceOrganiserLevelFieldLabel,
          type: CustomFieldType.number,
        );
        final actual = await _customFields.upsert(def, at: now);
        return (id: actual, created: actual == id, restored: false);
      }
      // A number field under this key: live beats tombstoned, then the
      // smallest id, so the pick does not depend on load order.
      final numbers =
          [
            for (final item in holders)
              if (item.field.type == CustomFieldType.number) item,
          ]..sort((a, b) {
            if (a.deleted != b.deleted) return a.deleted ? 1 : -1;
            return a.field.id.compareTo(b.field.id);
          });
      if (numbers.isNotEmpty) {
        final pick = numbers.first;
        if (pick.deleted) {
          await _customFields.restore(pick.field.id, at: now);
          return (id: pick.field.id, created: false, restored: true);
        }
        return (id: pick.field.id, created: false, restored: false);
      }
    }
    throw StateError('no free key for the Dance Organiser level field');
  }

  Future<Map<String, String>> _resolveSources(
    ImportBatchResult batch, {
    required DateTime now,
    required String Function() newId,
    required List<String> inserted,
    required List<String> restored,
  }) async {
    final titles = <String>{
      for (final record in batch.records)
        for (final citation in record.draft.dance.sourceCitations)
          ?danceOrganiserSourceTitleOf(citation.sourceId),
    };
    if (titles.isEmpty) return const {};
    final existing = await _sources.listAllWithDeleted();
    final idByTitle = <String, String>{};
    final idByKey = <String, String>{};
    for (final title in titles) {
      final key = naturalKeyMatchKey(title);
      if (idByKey[key] case final id?) {
        idByTitle[title] = id;
        continue;
      }
      final matches =
          [
            for (final item in existing)
              if (naturalKeyMatchKey(item.source.title) == key) item,
          ]..sort((a, b) {
            if (a.deleted != b.deleted) return a.deleted ? 1 : -1;
            final aExact = a.source.title == title;
            if (aExact != (b.source.title == title)) return aExact ? -1 : 1;
            return a.source.id.compareTo(b.source.id);
          });
      if (matches.isNotEmpty) {
        final match = matches.first;
        if (match.deleted) {
          await _sources.restore(match.source.id, at: now);
          restored.add(match.source.id);
        }
        idByTitle[title] = idByKey[key] = match.source.id;
        continue;
      }
      final id = newId();
      await _sources.upsert(
        PublishedSource(id: id, title: title),
        at: now,
      );
      inserted.add(id);
      idByTitle[title] = idByKey[key] = id;
    }
    return idByTitle;
  }

  static ImportRecordPlan _rewrite(
    ImportRecordPlan plan, {
    required String? fieldId,
    required Map<String, String> sourceIds,
  }) {
    final dance = plan.draft.dance;
    final hasLevel = dance.customFields.any(
      (v) => v.fieldId == kDanceOrganiserLevelPlaceholder,
    );
    final hasSource = dance.sourceCitations.any(
      (c) => danceOrganiserSourceTitleOf(c.sourceId) != null,
    );
    if (!hasLevel && !hasSource) return plan;
    return ImportRecordPlan(
      draft: plan.draft.copyWith(
        dance: dance.copyWith(
          customFields: [
            for (final v in dance.customFields)
              if (v.fieldId == kDanceOrganiserLevelPlaceholder)
                CustomFieldValue(fieldId: fieldId!, value: v.value)
              else
                v,
          ],
          sourceCitations: [
            for (final c in dance.sourceCitations)
              switch (danceOrganiserSourceTitleOf(c.sourceId)) {
                final title? => SourceCitation(
                  sourceId: sourceIds[title]!,
                  page: c.page,
                  number: c.number,
                ),
                null => c,
              },
          ],
        ),
      ),
      verdict: plan.verdict,
    );
  }

  Future<void> _revert({
    required String? createdFieldId,
    required String? restoredFieldId,
    required List<String> insertedSources,
    required List<String> restoredSources,
  }) async {
    if (createdFieldId != null &&
        !await _customFields.isInUse(createdFieldId)) {
      await _customFields.hardDelete([createdFieldId]);
    }
    if (restoredFieldId != null &&
        !await _customFields.isInUse(restoredFieldId)) {
      await _customFields.delete(restoredFieldId);
    }
    for (final id in insertedSources) {
      await _removeUnusedSource(id, permanent: true);
    }
    for (final id in restoredSources) {
      await _removeUnusedSource(id, permanent: false);
    }
  }

  Future<void> _removeUnusedSource(String id, {required bool permanent}) async {
    try {
      await _sources.delete(id, permanent: permanent);
    } on StateError {
      // Still cited by a live dance.
    }
  }
}
