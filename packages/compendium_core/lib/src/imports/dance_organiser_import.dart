/// Commits a planned Dance Organiser import (#2806): resolves the custom
/// field its levels go in and the published sources its collections name,
/// then hands the batch to [ImportPipeline].
library;

import 'dart:typed_data';

import '../model/custom_field.dart';
import '../model/enums.dart';
import '../model/program.dart';
import '../model/published_source.dart';
import '../model/source_citation.dart';
import '../storage/repositories/custom_field_repository.dart';
import '../storage/repositories/program_repository.dart';
import '../storage/repositories/venue_repository.dart';
import '../storage/repositories/published_source_repository.dart';
import '../storage/shareable_text.dart';
import 'dance_organiser_adapter.dart';
import 'dance_organiser_programs.dart';
import 'dedupe.dart';
import 'import_pipeline.dart';
import 'import_work_runner.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';

/// What a commit needs to bring a file's events across as programs (#2807).
class DanceOrganiserEvents {
  DanceOrganiserEvents({
    required this.rows,
    required this.today,
    required this.locale,
    this.venueRecords = false,
    Map<DanceOrganiserDanceKey, String> earlierDanceIds = const {},
    Map<DanceOrganiserDanceKey, String> matchedDanceIds = const {},
    Set<DanceOrganiserDanceKey> sourceDanceKeys = const {},
    this.labels = const DanceOrganiserEventLabels(),
  }) : earlierDanceIds = Map.unmodifiable(earlierDanceIds),
       matchedDanceIds = Map.unmodifiable(matchedDanceIds),
       sourceDanceKeys = Set.unmodifiable(sourceDanceKeys);

  /// The file's `Events` rows ([DanceOrganiserDatabase.events]).
  final List<Map<String, Object?>> rows;

  /// The caller's local date: an event before it is Performed.
  final DateTime today;

  /// The app's locale, which reads a fee ([parseDanceOrganiserFee]).
  final String locale;

  /// Whether venues are records the programs link to (the app's
  /// venue-entity mode). Off, a program carries its venue as text only and
  /// no venue, and so no contact, is written, as the `.USR` import does.
  final bool venueRecords;

  /// Dances the review's per-row **Import and edit** wrote earlier, by their
  /// Dance Organiser identity, so slots naming them link to them.
  final Map<DanceOrganiserDanceKey, String> earlierDanceIds;

  /// Dances already in the collection that rows this commit leaves out
  /// match (a row at Skip whose one candidate is this dance), by
  /// the row's Dance Organiser identity: a file imported again for its
  /// events still links its slots, and so its calling history, to the dances
  /// the first import wrote.
  final Map<DanceOrganiserDanceKey, String> matchedDanceIds;

  /// All source identities, including rows the review leaves out of the
  /// commit batch. An unresolved exact identity must not link to a namesake.
  final Set<DanceOrganiserDanceKey> sourceDanceKeys;

  /// The words the programs' notes and fallback title are written with.
  final DanceOrganiserEventLabels labels;
}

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
    List<Program> programs = const [],
    List<String> insertedVenueIds = const [],
    List<String> matchedVenueIds = const [],
    List<ImportIssue> programIssues = const [],
  }) : insertedSourceIds = List.unmodifiable(insertedSourceIds),
       restoredSourceIds = List.unmodifiable(restoredSourceIds),
       programs = List.unmodifiable(programs),
       insertedVenueIds = List.unmodifiable(insertedVenueIds),
       matchedVenueIds = List.unmodifiable(matchedVenueIds),
       programIssues = List.unmodifiable(programIssues);

  final ImportSession session;

  /// The level field, when this commit created it.
  final String? createdFieldId;

  /// The level field, when this commit brought it back from Recently deleted.
  final String? restoredFieldId;

  /// Published sources this commit created for collections.
  final List<String> insertedSourceIds;

  /// Tombstoned published sources this commit restored for a collection.
  final List<String> restoredSourceIds;

  /// The programs this commit created from the file's events (#2807).
  final List<Program> programs;

  /// Venues this commit created; [DanceOrganiserImporter.undo] removes them.
  final List<String> insertedVenueIds;

  /// Existing venues the programs link to; undo leaves them.
  final List<String> matchedVenueIds;

  /// Notes from building the programs (a programme over a bound).
  final List<ImportIssue> programIssues;

  /// Count of the programs created as Performed (dated before the import).
  int get performedCount =>
      programs.where((p) => p.status == ProgramStatus.performed).length;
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
    this.programStore,
    this.venueStore,
    this.runWork = runImportWorkInline,
  });

  /// Where the events' programs are built ([buildDanceOrganiserPrograms]):
  /// a file at [kDanceOrganiserMaxEvents] takes over a second, so the app
  /// builds them off the UI isolate. The writes stay here. The commit's
  /// `newId` runs there too, so with another isolate it must not depend on
  /// state shared with this one (a counter would mint the same ids twice);
  /// the app's `uuidV4` does not.
  final ImportWorkRunner runWork;

  /// Where an import with events writes its programs (#2807); required for
  /// one, unused otherwise.
  final ProgramRepository? programStore;

  /// Where an import with events writes its venues; as [programStore].
  final VenueRepository? venueStore;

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
    DanceOrganiserEvents? events,
  }) async {
    if (events != null && (programStore == null || venueStore == null)) {
      throw StateError('importing events needs program and venue stores');
    }
    ImportSession? session;
    final insertedProgramIds = <String>[];
    final insertedVenueIds = <String>[];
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
      final committed = session = await _pipeline.commit(
        rewritten,
        now: now,
        newId: newId,
        resolutions: resolutions,
        defaultTagIds: defaultTagIds,
        onProgress: onProgress,
      );
      var programs = const <Program>[];
      var matchedVenueIds = const <String>[];
      var programIssues = const <ImportIssue>[];
      if (events != null) {
        final written = await _writeEvents(
          batch,
          committed,
          events,
          now: now,
          newId: newId,
          insertedProgramIds: insertedProgramIds,
          insertedVenueIds: insertedVenueIds,
        );
        programs = written.programs;
        matchedVenueIds = written.matched;
        programIssues = written.issues;
      }
      return DanceOrganiserImportResult(
        committed,
        createdFieldId: createdFieldId,
        restoredFieldId: restoredFieldId,
        insertedSourceIds: insertedSources,
        restoredSourceIds: restoredSources,
        programs: programs,
        insertedVenueIds: insertedVenueIds,
        matchedVenueIds: matchedVenueIds,
        programIssues: programIssues,
      );
    } on Object {
      // Take back what was written, newest first: the programs and venues,
      // then the dances, then the field and sources below. Each step runs
      // whatever the one before did, so one failure does not leave the rest
      // written; the commit's own error is the one rethrown.
      await _quietly(() async => programStore?.hardDelete(insertedProgramIds));
      await _quietly(() async => venueStore?.hardDelete(insertedVenueIds));
      final written = session;
      if (written != null) await _quietly(() => _pipeline.undo(written));
      await _quietly(
        () => _revert(
          createdFieldId: createdFieldId,
          restoredFieldId: restoredFieldId,
          insertedSources: insertedSources,
          restoredSources: restoredSources,
        ),
      );
      rethrow;
    }
  }

  /// Reverts [result]: the dances, then the field and sources it created or
  /// restored that no surviving dance uses.
  Future<void> undo(DanceOrganiserImportResult result) async {
    // The programs first: a venue a surviving program names is not removed
    // (VenueRepository.hardDelete), so they must go before their venues.
    // Venues this import only matched are not touched.
    await programStore?.hardDelete([for (final p in result.programs) p.id]);
    await venueStore?.hardDelete(result.insertedVenueIds);
    await _pipeline.undo(result.session);
    await _revert(
      createdFieldId: result.createdFieldId,
      restoredFieldId: result.restoredFieldId,
      insertedSources: result.insertedSourceIds,
      restoredSources: result.restoredSourceIds,
    );
  }

  /// Builds the events' programs, links each slot to the dance this commit
  /// (or an earlier **Import and edit**) wrote for its Dance Organiser
  /// identity, resolves the venues when they are records, and writes the
  /// programs. Records each write in [insertedProgramIds] and
  /// [insertedVenueIds] as it happens, so a failure part-way is taken back.
  Future<
    ({List<Program> programs, List<String> matched, List<ImportIssue> issues})
  >
  _writeEvents(
    ImportBatchResult batch,
    ImportSession session,
    DanceOrganiserEvents events, {
    required DateTime now,
    required String Function() newId,
    required List<String> insertedProgramIds,
    required List<String> insertedVenueIds,
  }) async {
    // An earlier Import and edit's dance links only while it still exists:
    // the caller may have deleted it since, and a slot naming a missing
    // dance would fail the whole write.
    // Matched before earlier ones, which this commit's own override in
    // turn, below.
    final danceIdByKey = <DanceOrganiserDanceKey, String>{
      for (final e in [
        ...events.matchedDanceIds.entries,
        ...events.earlierDanceIds.entries,
      ])
        if (await _pipeline.dances.getById(e.value) != null) e.key: e.value,
    };
    for (
      var i = 0;
      i < batch.records.length && i < session.records.length;
      i++
    ) {
      final record = session.records[i];
      final id = record.danceId;
      if (!record.succeeded ||
          record.action == CommitAction.skip ||
          id == null) {
        continue;
      }
      final who = danceOrganiserIdentityOf(batch.records[i].draft.raw);
      if (who == null) continue;
      danceIdByKey[DanceOrganiserDanceKey(who.title, who.format, who.style)] =
          id;
    }
    final built = await _buildPrograms(
      runWork,
      events.rows,
      danceIdByKey: danceIdByKey,
      unresolvedDanceKeys: {
        ...events.sourceDanceKeys,
        ...events.matchedDanceIds.keys,
        ...events.earlierDanceIds.keys,
        for (final record in batch.records)
          if (danceOrganiserIdentityOf(record.draft.raw) case final who?)
            DanceOrganiserDanceKey(who.title, who.format, who.style),
      }.difference(danceIdByKey.keys.toSet()),
      today: events.today,
      locale: events.locale,
      now: now,
      newId: newId,
      labels: events.labels,
    );
    final venueIdByKey = <String, String>{};
    var matched = const <String>[];
    if (events.venueRecords) {
      final plan = planDanceOrganiserVenues(
        built.events,
        await venueStore!.listAll(),
      );
      venueIdByKey.addAll(plan.existingIdByKey);
      matched = plan.matchedIds.toList();
      for (final venue in plan.toCreate) {
        await venueStore!.upsert(venue, at: now);
        insertedVenueIds.add(venue.id);
        venueIdByKey[danceOrganiserVenueKey(venue)!] = venue.id;
      }
    }
    final programs = <Program>[];
    for (final event in built.events) {
      final key = event.venue == null
          ? null
          : danceOrganiserVenueKey(event.venue!);
      final venueId = key == null ? null : venueIdByKey[key];
      final program = venueId == null
          ? event.program
          : event.program.copyWith(venueId: venueId);
      await programStore!.create(program);
      insertedProgramIds.add(program.id);
      programs.add(program);
    }
    return (programs: programs, matched: matched, issues: built.issues);
  }

  /// Builds the programs on [runWork]. Static, so the work it hands over
  /// holds only its arguments and never this importer's repositories, which
  /// cannot be sent to another isolate.
  static Future<DanceOrganiserEventsBuild> _buildPrograms(
    ImportWorkRunner runWork,
    List<Map<String, Object?>> rows, {
    required Map<DanceOrganiserDanceKey, String> danceIdByKey,
    required Set<DanceOrganiserDanceKey> unresolvedDanceKeys,
    required DateTime today,
    required String locale,
    required DateTime now,
    required String Function() newId,
    required DanceOrganiserEventLabels labels,
  }) => runWork(
    () => buildDanceOrganiserPrograms(
      rows,
      danceIdByKey: danceIdByKey,
      unresolvedDanceKeys: unresolvedDanceKeys,
      today: today,
      locale: locale,
      now: now,
      newId: newId,
      labels: labels,
    ),
  );

  /// Runs one step of a failed commit's rollback, swallowing its own error
  /// so the next step still runs and the commit's error is the one reported.
  static Future<void> _quietly(Future<void> Function() step) async {
    try {
      await step();
    } on Object {
      // The rollback goes on; the commit's own error is rethrown by caller.
    }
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
