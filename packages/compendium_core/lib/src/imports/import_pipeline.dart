import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:unorm_dart/unorm_dart.dart';

import '../model/choreographer.dart';
import '../model/dance.dart';
import '../model/dance_link.dart';
import '../model/difficulty_level.dart';
import '../model/enums.dart';
import '../model/provenance.dart';
import '../storage/figure_reparse.dart';
import '../storage/repositories/choreographer_repository.dart';
import '../storage/repositories/dance_repository.dart';
import '../storage/repositories/difficulty_level_repository.dart';
import 'callers_companion_mapping.dart';
import 'dance_choreography_reimport.dart';
import 'dedupe.dart';
import 'import_error.dart';
import 'raw_record.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';

/// The commit action chosen (or defaulted) for one record of a batch.
enum CommitAction {
  /// Insert a brand-new dance.
  create,

  /// Update an existing dance matched by exact `(source, externalId)`.
  ///
  /// Only its choreography and provenance change (see
  /// [withReimportedChoreography]), plus its title and credit when the
  /// verdict's [DedupeVerdict.alsoTitleAndCredit] is set; everything else the
  /// caller keeps on the dance stays (INTAKE-7).
  reimport,

  /// Update an existing dance the caller chose to link a fuzzy match to.
  link,

  /// Import as a new dance despite a fuzzy near-match (caller chose duplicate).
  duplicate,

  /// Do not import (explicit skip, or an unresolved ambiguous record).
  skip,

  /// Import as a new, distinct dance that is a **figure-level variation**
  /// (issue #686) of [DedupeResolution.targetDanceId] — a confident
  /// title+author match whose figures genuinely differ (see `figure_diff.dart`).
  ///
  /// Structurally this is an INSERT, exactly like [duplicate] — kept as its
  /// own action (rather than reusing [duplicate]) so it is never conflated
  /// with an ordinary caller-chosen duplicate for telemetry/undo clarity, and
  /// so [commit] can attach the optional [DedupeResolution.linkBack]
  /// `relatedDance` link pair. **Never** used for the confident+IDENTICAL
  /// case — that case still resolves to [skip] (issue #685's rule, preserved
  /// unchanged); see [commit]'s dedicated comment at the branch point.
  variation,
}

/// One record's place in a planned batch: the parsed [draft] and the dedupe
/// [verdict]. Ambiguous verdicts wait for a caller [DedupeResolution] at commit
/// time; nothing here has touched the database yet (the plan stage is
/// non-destructive).
@immutable
class ImportRecordPlan {
  const ImportRecordPlan({required this.draft, required this.verdict});

  final StructuredDraft draft;
  final DedupeVerdict verdict;
}

/// The result of planning a batch: the per-record [records] (in discovery
/// order) plus any [errors] collected from records that failed to fetch/parse.
/// A failed record never aborts the batch — the rest are still planned and
/// committable (partial-batch tolerance, `docs/design/imports.md`).
@immutable
class ImportBatchResult {
  ImportBatchResult({
    required this.records,
    List<ImportError> errors = const [],
    List<ImportIssue> warnings = const [],
    this.dedupeIndex,
  }) : errors = List.unmodifiable(errors),
       warnings = List.unmodifiable(warnings);

  final List<ImportRecordPlan> records;
  final List<ImportError> errors;

  /// Concerns about the whole file (not one record) the adapter raised during
  /// discover — see [BatchWarningSource]. The batch is still plannable; these
  /// tell the user it may be incomplete.
  final List<ImportIssue> warnings;

  /// The [DedupeIndex] snapshot [plan] used to build these [records], if any.
  /// [ImportPipeline.commit] reuses its
  /// [DedupeIndex.choreographerIdByNormalizedName] instead of reloading the
  /// full choreographer collection a second time (the same snapshot [plan]
  /// already loaded to compute dedupe author names).
  final DedupeIndex? dedupeIndex;

  bool get hasErrors => errors.isNotEmpty;
  int get plannedCount => records.length;
}

/// How one imported author name was resolved to a [Choreographer] during
/// [ImportPipeline.commit]: either matched to an existing row or created fresh.
@immutable
class AuthorResolution {
  const AuthorResolution({
    required this.name,
    required this.choreographerId,
    required this.created,
  });

  /// The raw source name (trimmed) that was resolved.
  final String name;

  /// The id of the matched-or-created [Choreographer].
  final String choreographerId;

  /// True when a new [Choreographer] row was created for this name; false when
  /// an existing row was matched (exact, normalized).
  final bool created;

  @override
  String toString() =>
      'AuthorResolution($name → $choreographerId, '
      '${created ? 'created' : 'matched'})';
}

/// The outcome for one record after [ImportPipeline.commit].
@immutable
class CommittedRecord {
  const CommittedRecord({
    required this.action,
    this.danceId,
    this.externalId,
    this.error,
    this.authorResolutions = const [],
  });

  final CommitAction action;

  /// The dance id written (for create/reimport/link/duplicate), else `null`.
  final String? danceId;

  /// The source record's stable external id (e.g. the Caller's Companion
  /// `zk_Dance_ID` value), copied from the planned draft's [RawRecord] so a
  /// caller can map `externalId → danceId` from the session alone — without
  /// re-aligning against the original batch by index. `null` when the source
  /// record carried no external id.
  final String? externalId;

  /// A commit error for this record, if it failed (the rest still commit).
  final ImportError? error;

  /// How each of the record's author names resolved (matched vs created), in
  /// order. Empty for skips, errors, or records with no author names.
  final List<AuthorResolution> authorResolutions;

  bool get succeeded => error == null;
}

/// The in-memory log of a committed import batch, kept session-scoped to
/// support undo (`docs/design/imports.md`, "commit"). Deliberately NOT a
/// persisted table: the immediate need is reverting a just-committed batch,
/// and a durable cross-session undo log's shape depends on the review-queue UX
/// (roadmap 6.3). Restore is exact — inserts are removed, updates are rolled
/// back to their captured prior state.
class ImportSession {
  ImportSession({
    required List<CommittedRecord> records,
    required List<String> insertedDanceIds,
    required List<Dance> priorStates,
    List<String> createdChoreographerIds = const [],
    List<String> revivedChoreographerIds = const [],
    List<ImportIssue> issues = const [],
  }) : records = List.unmodifiable(records),
       _insertedDanceIds = List.unmodifiable(insertedDanceIds),
       _priorStates = List.unmodifiable(priorStates),
       _createdChoreographerIds = List.unmodifiable(createdChoreographerIds),
       _revivedChoreographerIds = List.unmodifiable(revivedChoreographerIds),
       issues = List.unmodifiable(issues);

  final List<CommittedRecord> records;

  /// Non-fatal notes raised while committing: a related-dance link the batch
  /// carried was left out because its target was not imported (see
  /// [ImportPipeline.commit]).
  final List<ImportIssue> issues;
  final List<String> _insertedDanceIds;
  final List<Dance> _priorStates;
  final List<String> _createdChoreographerIds;
  final List<String> _revivedChoreographerIds;

  /// Ids of dances newly inserted by this batch.
  List<String> get insertedDanceIds => _insertedDanceIds;

  /// Prior snapshots of dances this batch updated (for rollback): one per
  /// dance, taken before the batch's *first* write to it, however many rows
  /// resolved onto it.
  List<Dance> get updatedDancePriorStates => _priorStates;

  /// Ids of [Choreographer] rows newly created while resolving author names in
  /// this batch (never pre-existing rows). Reverted on [ImportPipeline.undo],
  /// but only when no surviving dance still references them.
  List<String> get createdChoreographerIds => _createdChoreographerIds;

  /// Ids of soft-deleted [Choreographer] rows this batch brought back to life,
  /// by importing an author name a tombstone still held (schema v25 natural-key
  /// adoption — see `adoptTombstonedNaturalKey`).
  ///
  /// Kept apart from [createdChoreographerIds] because undo must treat them
  /// differently. These rows predate the import, so erasing them would destroy
  /// a record the user had merely deleted and could still restore; but leaving
  /// them live is not "reverted" either, since the import is what resurrected
  /// them. Undo therefore re-tombstones these and hard-deletes the others.
  List<String> get revivedChoreographerIds => _revivedChoreographerIds;

  int get committedCount =>
      records.where((r) => r.succeeded && r.action != CommitAction.skip).length;

  /// True once [ImportPipeline.undo] has reverted this batch.
  bool get isUndone => _undone;
  bool _undone = false;
}

/// One record mid-[ImportPipeline.plan]: fetched and parsed, but not yet
/// carrying a dedupe verdict. Verdicts are assigned in a second pass over the
/// whole batch (see [ImportPipeline.plan]) so a legacy-alias collision between
/// *distinct* current keys — two dances that only agree on a pre-namespacing
/// alias — can be caught before either is committed to a `reimport` verdict.
class _PendingPlanRecord {
  _PendingPlanRecord({
    required this.raw,
    required this.draft,
    required this.externalKey,
  });

  final RawRecord raw;
  final StructuredDraft draft;

  /// `${source.name}\u0000$externalId`, or `null` when the record carries no
  /// external id — matches [ImportPipeline.plan]'s `firstIndexByExternalKey`.
  final String? externalKey;
}

/// Drives a [SourceAdapter] through the full pipeline: `discover → fetch →
/// parse → dedupe` (planning, non-destructive) and then `commit` (per-record
/// write of dances + provenance) with session-scoped undo.
///
/// Pure framework: it performs no source I/O itself (adapters own that) and
/// holds no source-specific knowledge. The [ImportPipeline] is safe to reuse
/// across batches.
class ImportPipeline {
  ImportPipeline(this._dances, this._choreographers, {this._difficultyLevels});

  final DanceRepository _dances;
  final ChoreographerRepository _choreographers;
  final DifficultyLevelRepository? _difficultyLevels;

  /// The [DanceRepository] this pipeline commits/undoes dances through.
  ///
  /// Exposed so callers that need to read/mutate dances *after* a commit in
  /// the same transaction/DB scope (e.g. `CallersCompanionUsrImporter` wiring
  /// `relatedDance` links post-commit, issue #688) can reuse the pipeline's
  /// own repository instance instead of being separately constructed with
  /// one — which would otherwise make it possible to accidentally wire in a
  /// *different* [DanceRepository] (different DB instance/transaction) than
  /// the one the pipeline actually committed dances through.
  DanceRepository get dances => _dances;

  /// Builds a [DedupeIndex] snapshot of the current collection (title + author
  /// names + provenance key per dance). Call once before [plan]; reuse it for
  /// the batch. Also captures a normalized-name → id map of every
  /// choreographer at this snapshot (`choreographerIdByNormalizedName`) so
  /// [commit] can resolve authors without a second `listAll()` (see [commit]).
  Future<DedupeIndex> buildDedupeIndex() async {
    final authors = await _choreographers.listAll();
    final nameById = {for (final a in authors) a.id: a.name};
    final dances = await _dances.listAll();
    return DedupeIndex(
      [
        for (final d in dances)
          DedupeEntry(
            danceId: d.id,
            title: d.title,
            authorNames: [
              for (final id in d.authorIds)
                if (nameById[id] != null) nameById[id]!,
            ],
            source: d.provenance?.source,
            externalId: d.provenance?.externalId,
          ),
      ],
      choreographerIdByNormalizedName: {
        for (final a in authors) _normalizeName(a.name): a.id,
      },
    );
  }

  /// Returns [committed] (`externalId → danceId` for the records a commit
  /// wrote) extended with each entry of [existing] whose dance is still live,
  /// for linking program slots after a commit (INTAKE-1).
  ///
  /// [existing] names dances a caller resolved *outside* the commit, such as
  /// a re-import row the review left at Skip (its verdict's target). Without
  /// them a program slot for such a dance would become a "not imported"
  /// placeholder, although the dance is in the collection. An entry in [committed] wins over
  /// one in [existing] for the same key. An [existing] dance deleted since it
  /// was planned is dropped, so the slot falls back to whatever a dance that
  /// did not commit becomes for that importer (a "not imported" placeholder,
  /// or for a `.USR` set its title) rather than naming a dance that is gone.
  Future<Map<String, String>> withLiveExistingDances(
    Map<String, String> committed,
    Map<String, String> existing,
  ) async {
    final merged = Map<String, String>.of(committed);
    for (final MapEntry(:key, :value) in existing.entries) {
      if (key.isEmpty || merged.containsKey(key)) continue;
      // A single-column read, not a full hydrate: a re-import of a whole
      // `.USR` can name every dance in the collection here.
      if (await _dances.isDeletedById(value) == false) merged[key] = value;
    }
    return merged;
  }

  /// Runs discover → fetch → parse → dedupe over [request], producing a
  /// non-destructive [ImportBatchResult]. Per-record fetch/parse failures are
  /// collected as structured [ImportError]s; the rest of the batch proceeds.
  ///
  /// [index] should be a fresh [buildDedupeIndex] snapshot; if omitted, one is
  /// built automatically.
  ///
  /// With [reparse], each parsed dance's figures are read again by it before the
  /// dance is compared with the collection or reviewed
  /// ([StructuredDraft.reparsedBy]): the app reads them with what the caller has
  /// taught it (ADR-015).
  ///
  /// Parsing and deduping are CPU-bound and their awaits complete without
  /// waiting on anything, so on a large batch (a ~20,000-dance `.USR` is ~40 s
  /// of parsing, then a scan of every record against the whole collection) the
  /// loops would otherwise hold the isolate from start to finish and freeze any
  /// UI running on it. Both the parse loop and the dedupe loop therefore hand
  /// the event loop a turn every [yieldInterval] of work, sharing one slice
  /// clock; pass [Duration.zero] to yield after every record. [onProgress] is
  /// told `(processed, total)` as records are parsed, and once more with
  /// `(total, total)` when the parse loop ends; the dedupe loop reports
  /// nothing.
  Future<ImportBatchResult> plan(
    SourceAdapter adapter,
    ImportRequest request, {
    DedupeIndex? index,
    double threshold = DedupeIndex.defaultThreshold,
    bool preserveCanonicalDifficultyIds = false,
    FigureReparser? reparse,
    void Function(int processed, int total)? onProgress,
    Duration yieldInterval = const Duration(milliseconds: 25),
  }) async {
    final dedupe = index ?? await buildDedupeIndex();
    final List<DiscoveredRecord> discovered;
    try {
      discovered = await adapter.discover(request);
    } on ImportError catch (e) {
      // An adapter's own failure already carries stage, source and a typed
      // code; wrapping it would hide the code from the UI.
      return ImportBatchResult(records: const [], errors: [e]);
    } catch (e) {
      return ImportBatchResult(
        records: const [],
        errors: [
          ImportError(
            stage: ImportStage.discover,
            source: adapter.source,
            message: 'Discovery failed: $e',
            cause: e,
          ),
        ],
      );
    }
    // Read right after discover: the adapter's warnings describe this file and
    // are replaced by its next discover.
    final batchWarnings = adapter is BatchWarningSource
        ? List<ImportIssue>.of((adapter as BatchWarningSource).batchWarnings)
        : const <ImportIssue>[];

    final configuredLevels = _difficultyLevels == null
        ? null
        : await _difficultyLevels.listAll();
    final configuredById = <String, DifficultyLevel>{
      for (final level in configuredLevels ?? const <DifficultyLevel>[])
        level.id: level,
    };
    final configuredByLabel = <String, DifficultyLevel>{
      for (final level in configuredLevels ?? const <DifficultyLevel>[])
        _normalizeName(level.label): level,
    };
    final errors = <ImportError>[];
    // `(source, externalId)` → index into `pending` of the first planned
    // record carrying it. [dedupe] is a pre-batch snapshot and never learns
    // about planned records, so without this a source that lists one id twice
    // (a `.USR` FileMaker record-id fallback colliding with a real zk id, say)
    // planned both as `isNew` and committed two dances under one provenance
    // key — which a later re-import could then only ever match one of.
    final firstIndexByExternalKey = <String, int>{};
    final pending = <_PendingPlanRecord>[];
    final slice = Stopwatch()..start();
    var processed = 0;
    for (final record in discovered) {
      if (processed > 0) {
        onProgress?.call(processed, discovered.length);
        if (slice.elapsed >= yieldInterval) {
          // A real turn of the event loop, not a microtask: paint, input and
          // timers get to run.
          await Future<void>.delayed(Duration.zero);
          slice.reset();
        }
      }
      processed++;
      RawRecord raw;
      try {
        raw = await adapter.fetch(record);
      } on ImportError catch (e) {
        errors.add(e);
        continue;
      } catch (e) {
        errors.add(
          fetchError(
            adapter.source,
            'Failed to fetch record: $e',
            externalId: record.externalId,
            cause: e,
          ),
        );
        continue;
      }

      StructuredDraft draft;
      try {
        draft = adapter.parse(raw);
        if (reparse != null) draft = draft.reparsedBy(reparse);
        if (_difficultyLevels != null) {
          draft = _resolveConfiguredDifficulty(
            draft,
            configuredById,
            configuredByLabel,
            preserveCanonicalDifficultyIds: preserveCanonicalDifficultyIds,
          );
        }
      } on ImportError catch (e) {
        errors.add(e);
        continue;
      } catch (e) {
        errors.add(
          parseError(
            adapter.source,
            'Failed to parse record: $e',
            externalId: raw.externalId ?? record.externalId,
            cause: e,
          ),
        );
        continue;
      }

      final externalId = raw.externalId;
      final externalKey = externalId == null || externalId.isEmpty
          ? null
          : '${raw.source.name}\u0000$externalId';
      final firstIndex = externalKey == null
          ? null
          : firstIndexByExternalKey[externalKey];
      if (firstIndex != null) {
        // Drop the repeat and say so on the record that is kept — the dropped
        // one has no row of its own for the note to appear on.
        final first = pending[firstIndex];
        pending[firstIndex] = _PendingPlanRecord(
          raw: first.raw,
          draft: first.draft.copyWith(
            issues: [
              ...first.draft.issues,
              ImportIssue(
                severity: ImportIssueSeverity.warning,
                code: 'duplicate_external_id_in_batch',
                message:
                    'The source listed ${raw.source.name}:$externalId again '
                    'later in this batch ("${draft.dance.title}"); that '
                    'repeat was left out in favour of this record.',
              ),
            ],
          ),
          externalKey: first.externalKey,
        );
        continue;
      }

      if (externalKey != null) {
        firstIndexByExternalKey[externalKey] = pending.length;
      }
      pending.add(
        _PendingPlanRecord(raw: raw, draft: draft, externalKey: externalKey),
      );
    }
    onProgress?.call(discovered.length, discovered.length);

    // A legacy alias (the bare upstream id `GenericJsonAdapter` keyed a
    // bundled dance under before receive keys carried the upstream source) is
    // only trustworthy as a reimport target when exactly one current key in
    // this batch resolves to it. [dedupe] is a pre-batch snapshot, so two
    // dances that only share that alias — e.g. a bundle's `contradb:457` and
    // `callersbox:457` both falling back to the legacy bare `457` — would
    // otherwise each independently resolve to the same existing dance and
    // both commit as `reimport`, overwriting it twice and mapping two program
    // slots onto one dance (the data-loss case this PR fixes). Collect every
    // claim before assigning any verdict so a collision is caught regardless
    // of processing order, and regardless of which record it is discovered
    // through.
    final legacyTargetByIndex = <int, String>{};
    final claimantsByLegacyTarget = <String, Set<String>>{};
    for (var i = 0; i < pending.length; i++) {
      final raw = pending[i].raw;
      if (dedupe.findByExternalId(raw.source, raw.externalId) != null) {
        continue; // An exact current-key match never consults legacy aliases.
      }
      for (final prior in raw.priorExternalIds) {
        final legacyTarget = dedupe.findByExternalId(raw.source, prior);
        if (legacyTarget == null) continue;
        legacyTargetByIndex[i] = legacyTarget;
        (claimantsByLegacyTarget[legacyTarget] ??= {}).add(
          pending[i].externalKey ?? '#$i',
        );
        break;
      }
    }

    final records = <ImportRecordPlan>[];
    for (var i = 0; i < pending.length; i++) {
      if (i > 0 && slice.elapsed >= yieldInterval) {
        // As in the parse loop: `_dedupeAuthorNames` completes as a microtask
        // when the draft carries names, so only a real turn lets a frame paint.
        await Future<void>.delayed(Duration.zero);
        slice.reset();
      }
      final p = pending[i];
      final legacyTarget = legacyTargetByIndex[i];
      final legacyCollision =
          legacyTarget != null &&
          claimantsByLegacyTarget[legacyTarget]!.length > 1;
      try {
        final verdict = dedupe.verdictFor(
          source: p.raw.source,
          externalId: p.raw.externalId,
          // Suppressed on a collision so `verdictFor` falls through to fuzzy
          // matching instead of reimporting onto a contested legacy target.
          priorExternalIds: legacyCollision ? const [] : p.raw.priorExternalIds,
          title: p.draft.dance.title,
          authorNames: await _dedupeAuthorNames(p.draft),
          threshold: threshold,
        );
        records.add(ImportRecordPlan(draft: p.draft, verdict: verdict));
      } on ImportError catch (e) {
        errors.add(e);
      } catch (e) {
        errors.add(
          ImportError(
            stage: ImportStage.dedupe,
            source: adapter.source,
            message: 'Failed to dedupe record: $e',
            externalId: p.raw.externalId,
            cause: e,
          ),
        );
      }
    }
    return ImportBatchResult(
      records: records,
      errors: errors,
      warnings: batchWarnings,
      dedupeIndex: dedupe,
    );
  }

  StructuredDraft _resolveConfiguredDifficulty(
    StructuredDraft draft,
    Map<String, DifficultyLevel> configuredById,
    Map<String, DifficultyLevel> configuredByLabel, {
    bool preserveCanonicalDifficultyIds = false,
  }) {
    if (draft.dance.mixedLevel) return draft;
    if (preserveCanonicalDifficultyIds && draft.difficultyLevelIdIsCanonical) {
      return draft;
    }
    final sourceLabel = draft.difficultyLevelLabel;
    final id = draft.dance.difficultyLevelId;
    if (sourceLabel == null || sourceLabel.trim().isEmpty) {
      return draft;
    }
    // A level the source names but the mapper could not place: one it does
    // not recognise, or a CC combined level such as "Easy/Intermediate"
    // (#1973). Either is matched to a configured level of the same name.
    bool isUnplacedLevel(ImportIssue issue) =>
        issue.code == 'cc_unmapped_level' || issue.code == ccNewLevelIssueCode;
    final hasUnmappedLevelIssue = draft.issues.any(isUnplacedLevel);
    if (id == null) {
      if (!hasUnmappedLevelIssue) return draft;
      final configured =
          configuredByLabel[_normalizeName(sourceLabel)] ??
          configuredById.values.firstWhereOrNull(
            (level) =>
                ccLevelNameKey(level.label) == ccLevelNameKey(sourceLabel),
          );
      if (configured == null) return draft;
      return draft.copyWith(
        dance: draft.dance.copyWith(difficultyLevelId: configured.id),
        issues: [
          for (final issue in draft.issues)
            if (!isUnplacedLevel(issue)) issue,
        ],
      );
    }
    final active = configuredById[id];
    if (active != null &&
        (draft.difficultyLevelIdIsCanonical ||
            callersCompanionDifficultyLabelMatches(sourceLabel, active))) {
      return draft;
    }
    final configured = configuredByLabel[_normalizeName(sourceLabel)];
    if (configured != null) {
      return draft.copyWith(
        dance: draft.dance.copyWith(difficultyLevelId: configured.id),
        issues: [
          for (final issue in draft.issues)
            if (issue.code != 'cc_unmapped_level') issue,
        ],
      );
    }
    final issue = ImportIssue(
      severity: ImportIssueSeverity.warning,
      code: 'cc_inactive_level',
      message:
          'Level "$sourceLabel" is not an active configured difficulty; '
          'left unspecified.',
    );
    return draft.copyWith(
      dance: draft.dance.copyWith(clearDifficultyLevel: true),
      issues: [...draft.issues, issue],
    );
  }

  /// Commits a planned [batch], writing each dance and its provenance row.
  /// Records are independent: one that fails is reported in its
  /// [CommittedRecord.error] and leaves no dance and no author writes behind
  /// (see `_rollbackRecordDances` and `_rollbackRecordAuthors`); the rest still
  /// commit. The batch as a whole is not one transaction — [undo] reverts the
  /// records that did commit. [resolutions] resolves ambiguous records, keyed
  /// by their index into `batch.records`; an ambiguous record with no
  /// resolution is skipped (never guessed). New/duplicate inserts get a fresh
  /// id from [newId]; re-imports/links update the matched dance, preserving its
  /// `createdAt`. A re-import writes only the draft's choreography and
  /// provenance onto it ([withReimportedChoreography]), and its title and
  /// credit too when [DedupeVerdict.alsoTitleAndCredit] is set; a link writes
  /// the whole draft.
  ///
  /// [defaultTagIds] are added to every dance this commit **creates**
  /// (create / duplicate / variation), after any tags the draft already
  /// carries. Re-imports and links update an existing dance and never receive
  /// them. The default is empty so callers that must not tag (program-driven
  /// creation, archive restore) are unaffected by construction. Callers pass
  /// only ids of live tags: a tombstoned id would attach a join row that
  /// `DanceRepository` hides, and an erased one fails that record's write.
  ///
  /// [onProgress] is told `(done, total)` after each record has been handled
  /// (written, skipped or failed), and once more with `(total, total)` when the
  /// loop ends.
  ///
  /// A draft's links come from the source's id space (a shared file carries the
  /// sender's link ids), so they are never written as given. Every link gets a
  /// fresh id from [newId]. A `relatedDance` link names its target by the
  /// target's external id in this source ([GenericJsonAdapter] and
  /// [PublishedCollectionAdapter] rewrite the file's dance id to it), and is
  /// held back until every record has been written. It is then added to its
  /// dance with its target resolved: to the dance the record of this batch
  /// with that external id was written as, else to a live dance already
  /// received from this source under that external id, else to a live dance
  /// whose id it is (a file this library wrote). A link
  /// whose target resolves to neither is left out with an
  /// `archive_related_dance_unresolved` note in [ImportSession.issues]. The
  /// link is written by a second update of a dance this batch already wrote,
  /// so [undo] reverts it with that dance.
  ///
  /// Returns an [ImportSession] recording what was written so the batch can be
  /// [undo]ne.
  Future<ImportSession> commit(
    ImportBatchResult batch, {
    required DateTime now,
    required String Function() newId,
    Map<int, DedupeResolution> resolutions = const {},
    List<String> defaultTagIds = const [],
    void Function(int done, int total)? onProgress,
  }) async {
    final committed = <CommittedRecord>[];
    final insertedIds = <String>[];
    final priorStates = <Dance>[];
    // Ids whose pre-import state is already in `priorStates`. Two rows can
    // resolve onto one target in a batch (both linked to it, or one linked and
    // one a variation with link-back); the second read then sees the first
    // write, and restoring that "prior" on undo left the dance at an
    // intermediate state. Capture once per target, as the program ledger in
    // `CompendiumArchiveImporter.commit` (`priorCapturedFor`) does.
    final priorCapturedFor = <String>{};

    // Batch-scoped author resolution state. Seeded from the current
    // choreographers (normalized name → id) so imported names match existing
    // rows; newly-created ids are added live so two dances crediting the same
    // new author in one batch resolve to ONE created row (batch de-dup).
    //
    // [batch.dedupeIndex] (built by [plan]/[buildDedupeIndex]) already carries
    // this same snapshot — reuse it instead of a second `listAll()`. Only
    // reload when [batch] has no snapshot attached (e.g. a hand-built
    // [ImportBatchResult] in a test).
    final nameToId = <String, String>{
      ...?batch.dedupeIndex?.choreographerIdByNormalizedName,
    };
    if (batch.dedupeIndex == null) {
      for (final c in await _choreographers.listAll()) {
        nameToId[_normalizeName(c.name)] = c.id;
      }
    }
    final createdChoreographerIds = <String>[];
    final revivedChoreographerIds = <String>[];
    // Each written dance's held-back related links, and each written record's
    // external id → the id it was written as (see the doc above).
    final heldRelatedLinks =
        <String, ({ProvenanceSource source, List<DanceLink> links})>{};
    final writtenIdByExternalId = <String, String>{};

    final total = batch.records.length;
    for (var i = 0; i < total; i++) {
      final plan = batch.records[i];
      final resolution = resolutions[i];
      final (action, targetId) = resolveCommitAction(plan.verdict, resolution);

      if (action == CommitAction.skip) {
        committed.add(
          CommittedRecord(
            action: CommitAction.skip,
            externalId: plan.draft.raw.externalId,
          ),
        );
        onProgress?.call(i + 1, total);
        continue;
      }

      // What this record adds to the batch-wide author state, so a failure can
      // take back exactly its own writes (see the `catch` below).
      final createdBefore = createdChoreographerIds.length;
      final revivedBefore = revivedChoreographerIds.length;
      final priorBefore = priorStates.length;
      // The new dance this record created, if any. A default variation writes
      // twice (the new dance, then the reciprocal link on its target), so the
      // second write can fail after the first has landed.
      String? createdDanceId;

      try {
        final writesNewDance =
            action == CommitAction.create ||
            action == CommitAction.duplicate ||
            action == CommitAction.variation;
        // reimport / link update the matched dance in place, so the target must
        // still exist. Checked BEFORE authors are resolved: a vanished target
        // (hard-deleted since planning) otherwise skips the record only after
        // `_resolveAuthors` has already written its choreographers.
        Dance? prior;
        if (!writesNewDance) {
          prior = await _dances.getById(targetId!, includeDeleted: true);
          if (prior == null) {
            committed.add(
              CommittedRecord(
                action: action,
                externalId: plan.draft.raw.externalId,
                error: commitError(
                  plan.draft.raw.source,
                  'Target dance "$targetId" no longer exists',
                  externalId: plan.draft.raw.externalId,
                ),
              ),
            );
            onProgress?.call(i + 1, total);
            continue;
          }
        }

        // Resolve the record's author names to Choreographer ids, creating rows
        // as needed. Done before the write so both create and link paths get
        // real authorIds. A link REPLACES authors wholesale (consistent with its
        // overwrite of dance content). A re-import keeps the dance's authors
        // (INTAKE-7), so it resolves none: a row minted for it would credit no
        // dance. A re-import that also takes the title and credit resolves
        // them as a link does.
        final takesCredit =
            action != CommitAction.reimport || plan.verdict.alsoTitleAndCredit;
        final authorResolutions = !takesCredit
            ? const <AuthorResolution>[]
            : await _resolveAuthors(
                plan.draft.authorNames,
                nameToId: nameToId,
                newId: newId,
                createdChoreographerIds: createdChoreographerIds,
                revivedChoreographerIds: revivedChoreographerIds,
              );
        // Only override authorIds when the draft actually carried author NAMES
        // to resolve (the free-text adapters). Drafts that ship canonical
        // authorIds directly and no names (e.g. the generic archive/JSON
        // adapter) keep their own ids — `null` makes `_rebuildWithIdentity`
        // fall back to `src.authorIds`, avoiding data loss.
        final authorIds = plan.draft.authorNames.isEmpty
            ? null
            : [for (final r in authorResolutions) r.choreographerId];
        // Interpreters resolve the same way, but only for a dance this commit
        // writes whole: a re-import never changes them (see
        // [withReimportedChoreography]). They come from names alone, never
        // from the draft's own `interpreterIds`, which are the sender's.
        final interpreterIds = action == CommitAction.reimport
            ? const <String>[]
            : [
                for (final r in await _resolveAuthors(
                  plan.draft.interpreterNames,
                  nameToId: nameToId,
                  newId: newId,
                  createdChoreographerIds: createdChoreographerIds,
                  revivedChoreographerIds: revivedChoreographerIds,
                ))
                  r.choreographerId,
              ];

        final prov = _provenanceFrom(plan.draft, now);
        if (writesNewDance) {
          final id = newId();
          final (draftDance: incoming, :relatedLinks) = _withFreshLinks(
            plan.draft.dance,
            newId,
          );
          // #686: a `.variation` commit with `linkBack` (the default) attaches
          // a `relatedDance` link to the target BEFORE `_rebuildWithIdentity`
          // — that helper copies `src.links` verbatim, so this is the one
          // place the new dance's link list can be extended at creation time
          // (no second write needed on the new-dance side).
          var draftDance = incoming;
          if (defaultTagIds.isNotEmpty) {
            draftDance = draftDance.copyWith(
              tagIds: [
                ...{...draftDance.tagIds, ...defaultTagIds},
              ],
            );
          }
          final wantsLinkBack =
              action == CommitAction.variation &&
              (resolution?.linkBack ?? false);
          if (wantsLinkBack) {
            draftDance = draftDance.copyWith(
              links: [
                ...draftDance.links,
                DanceLink(
                  id: newId(),
                  kind: LinkKind.relatedDance,
                  // `wantsLinkBack` is only true for `CommitAction.variation`,
                  // which `resolveCommitAction` only ever produces alongside a
                  // non-null `resolution.targetDanceId` (`targetId` here) —
                  // `DedupeResolution.variation` requires one. The `!`
                  // documents that invariant rather than silently accepting
                  // a `String?` that could never actually be null here.
                  targetDanceId: targetId!,
                ),
              ],
            );
          }
          final dance = _rebuildWithIdentity(
            draftDance,
            id: id,
            authorIds: authorIds,
            interpreterIds: interpreterIds,
            createdAt: now,
            updatedAt: now,
            provenance: prov,
          );
          await _dances.create(dance);
          createdDanceId = id;
          insertedIds.add(id);
          if (wantsLinkBack) {
            // Symmetric reciprocal link on the TARGET side, so the
            // relationship is visible from either dance's detail screen.
            // The prior state is captured BEFORE mutation and recorded into
            // `priorStates` (the same bookkeeping the link/reimport branch
            // below uses) so `undo()` reverts BOTH sides: the new dance via
            // `insertedDanceIds`/`hardDelete`, and this reciprocal edit via
            // `updatedDancePriorStates`. A missing target (deleted mid-batch)
            // is tolerated — the new dance still imports, just without the
            // back-link.
            final target = await _dances.getById(
              targetId!,
              includeDeleted: true,
            );
            if (target != null) {
              if (priorCapturedFor.add(target.id)) priorStates.add(target);
              await _dances.update(
                target.copyWith(
                  links: [
                    ...target.links,
                    DanceLink(
                      id: newId(),
                      kind: LinkKind.relatedDance,
                      targetDanceId: id,
                    ),
                  ],
                  updatedAt: now,
                ),
              );
            }
          }
          if (plan.draft.raw.externalId case final externalId?) {
            writtenIdByExternalId[externalId] = id;
          }
          if (relatedLinks.isNotEmpty) {
            heldRelatedLinks[id] = (
              source: plan.draft.raw.source,
              links: relatedLinks,
            );
          }
          committed.add(
            CommittedRecord(
              action: action,
              danceId: id,
              externalId: plan.draft.raw.externalId,
              authorResolutions: authorResolutions,
            ),
          );
        } else if (action == CommitAction.reimport) {
          // A re-import refreshes only the choreography (figures, formation,
          // progression, and the form, meter, key and phrase structure they
          // need; see
          // [withReimportedChoreography]) and the provenance, from every
          // source: the caller's
          // own title, notes, rating, tags, links, authors and custom fields
          // are never overwritten (maintainer decisions, 2026-10-29 and
          // 2026-10-30, INTAKE-7). The draft's links are not written either,
          // so none are held back for it. The row's "Also update title and
          // credit" choice adds those two (maintainer decision, 2026-10-30).
          final id = targetId!;
          // Non-null: a missing target `continue`d before authors were resolved.
          final existing = prior!;
          if (priorCapturedFor.add(id)) priorStates.add(existing);
          await _dances.update(
            withReimportedChoreography(
              existing,
              // Only credit resolved here. Unlike a create or a link, a draft
              // with no names does not fall back to its own `authorIds`: those
              // are the sender's ids, and none of them may name a choreographer
              // in this library. No resolved credit keeps the dance's.
              plan.draft.dance.copyWith(authorIds: authorIds ?? const []),
              updatedAt: now,
              // A record that records no provenance leaves the dance's own,
              // as an edit by hand does.
              provenance: prov ?? existing.provenance,
              alsoTitleAndCredit: plan.verdict.alsoTitleAndCredit,
            ),
          );
          if (plan.draft.raw.externalId case final externalId?) {
            writtenIdByExternalId[externalId] = id;
          }
          committed.add(
            CommittedRecord(
              action: action,
              danceId: id,
              externalId: plan.draft.raw.externalId,
              authorResolutions: authorResolutions,
            ),
          );
        } else {
          // link: update the matched dance in place, replacing its content.
          final id = targetId!;
          // Non-null: a missing target `continue`d before authors were resolved.
          final existing = prior!;
          if (priorCapturedFor.add(id)) priorStates.add(existing);
          final (draftDance: incoming, :relatedLinks) = _withFreshLinks(
            plan.draft.dance,
            newId,
          );
          final dance = _rebuildWithIdentity(
            incoming,
            id: id,
            authorIds: authorIds,
            interpreterIds: interpreterIds,
            createdAt: existing.createdAt,
            updatedAt: now,
            provenance: prov ?? existing.provenance,
            keepFrom: existing,
          );
          await _dances.update(dance);
          if (plan.draft.raw.externalId case final externalId?) {
            writtenIdByExternalId[externalId] = id;
          }
          if (relatedLinks.isNotEmpty) {
            heldRelatedLinks[id] = (
              source: plan.draft.raw.source,
              links: relatedLinks,
            );
          }
          committed.add(
            CommittedRecord(
              action: action,
              danceId: id,
              externalId: plan.draft.raw.externalId,
              authorResolutions: authorResolutions,
            ),
          );
        }
      } catch (e) {
        // Dance writes first: the created dance credits this record's authors,
        // so the repository would refuse to delete them while it stands.
        await _rollbackRecordDances(
          createdDanceId: createdDanceId,
          insertedIds: insertedIds,
          priorStates: priorStates,
          priorCapturedFor: priorCapturedFor,
          priorFrom: priorBefore,
        );
        await _rollbackRecordAuthors(
          nameToId: nameToId,
          createdChoreographerIds: createdChoreographerIds,
          revivedChoreographerIds: revivedChoreographerIds,
          createdFrom: createdBefore,
          revivedFrom: revivedBefore,
        );
        committed.add(
          CommittedRecord(
            action: action,
            externalId: plan.draft.raw.externalId,
            error: commitError(
              plan.draft.raw.source,
              'Commit failed: $e',
              externalId: plan.draft.raw.externalId,
              cause: e,
            ),
          ),
        );
      }
      onProgress?.call(i + 1, total);
    }
    final issues = await _addHeldRelatedLinks(
      heldRelatedLinks,
      writtenIdByExternalId: writtenIdByExternalId,
      newId: newId,
      now: now,
    );
    onProgress?.call(total, total);

    return ImportSession(
      records: committed,
      insertedDanceIds: insertedIds,
      priorStates: priorStates,
      createdChoreographerIds: createdChoreographerIds,
      revivedChoreographerIds: revivedChoreographerIds,
      issues: issues,
    );
  }

  /// [dance] with a fresh id from [newId] on every link but its `relatedDance`
  /// ones, which are removed and returned for [_addHeldRelatedLinks].
  ({Dance draftDance, List<DanceLink> relatedLinks}) _withFreshLinks(
    Dance dance,
    String Function() newId,
  ) {
    if (dance.links.isEmpty) {
      return (draftDance: dance, relatedLinks: const []);
    }
    return (
      draftDance: dance.copyWith(
        links: [
          for (final link in dance.links)
            if (link.kind != LinkKind.relatedDance)
              DanceLink(
                id: newId(),
                kind: link.kind,
                url: link.url,
                label: link.label,
              ),
        ],
      ),
      relatedLinks: [
        for (final link in dance.links)
          if (link.kind == LinkKind.relatedDance) link,
      ],
    );
  }

  /// Adds each dance's [held] related links once the whole batch is written, so
  /// a target imported by a later record resolves (see [commit]). Every dance
  /// in [held] was written by this batch and is already in its undo ledger.
  ///
  /// A link is skipped when it would point the dance at itself or repeat a
  /// target it already links to (a variation's link-back). A failed write keeps
  /// the dance as the batch wrote it and notes each link it lost, since the
  /// record itself did import.
  Future<List<ImportIssue>> _addHeldRelatedLinks(
    Map<String, ({ProvenanceSource source, List<DanceLink> links})> held, {
    required Map<String, String> writtenIdByExternalId,
    required String Function() newId,
    required DateTime now,
  }) async {
    final issues = <ImportIssue>[];
    if (held.isEmpty) return issues;
    // Read after the batch's writes, so it is current whatever snapshot the
    // caller planned with (a review screen rebuilds its batch without one).
    final index = await buildDedupeIndex();
    ImportIssue unresolved(String danceId) => ImportIssue(
      severity: ImportIssueSeverity.warning,
      code: 'archive_related_dance_unresolved',
      message:
          'Dance "$danceId" had a related-dance link to a dance that was not '
          'imported; the link was left out.',
    );
    for (final MapEntry(key: danceId, value: (:source, :links))
        in held.entries) {
      final dance = await _dances.getById(danceId);
      if (dance == null) {
        issues.addAll([for (final _ in links) unresolved(danceId)]);
        continue;
      }
      final linkedTargets = {
        for (final link in dance.links)
          if (link.kind == LinkKind.relatedDance) link.targetDanceId,
      };
      final added = <DanceLink>[];
      for (final link in links) {
        final targetKey = link.targetDanceId!;
        final target =
            writtenIdByExternalId[targetKey] ??
            index.findByExternalId(source, targetKey) ??
            // The key is the dance's own id when it had no provenance, so a
            // file this library wrote (its own export, or its dance shared and
            // sent back) names a dance still here. A sender's id or a
            // namespaced key matches no other library's dance.
            (await _dances.getById(targetKey))?.id;
        if (target == null) {
          issues.add(unresolved(danceId));
          continue;
        }
        if (target == danceId || !linkedTargets.add(target)) continue;
        added.add(
          DanceLink(
            id: newId(),
            kind: LinkKind.relatedDance,
            targetDanceId: target,
            label: link.label,
            transitive: link.transitive,
          ),
        );
      }
      if (added.isEmpty) continue;
      try {
        await _dances.update(
          dance.copyWith(links: [...dance.links, ...added], updatedAt: now),
        );
      } catch (_) {
        // diagnostics: the lost links are reported as notes below.
        issues.addAll([for (final _ in added) unresolved(danceId)]);
      }
    }
    return issues;
  }

  /// Auto-resolves the **ambiguous** records of [batch] for an automated,
  /// non-interactive receive path (e.g. an incoming shared bundle) where no user
  /// is present to adjudicate. Each ambiguous record is resolved to either:
  ///
  /// - [DedupeResolution.link] to an existing dance — **only** on a *confident*
  ///   match, so no duplicate is created and a referencing program slot resolves
  ///   to the dance the receiver already has; or
  /// - [DedupeResolution.duplicate] — import the record as a new dance so the
  ///   slot always resolves to the received copy.
  ///
  /// It **never** skips and **never** links on a weak match. A match is
  /// *confident* only when the candidate's title shares a [dedupeTitleKeys]
  /// key with the incoming title (its [normalizeTitle] as written, with a
  /// trailing article fronted, #1976, or without a padded date: an exact gate — not merely a fuzzy
  /// near-match) **and** one of:
  ///   - the choreography body is equal (form, formation, progression, phrase
  ///     structure, figures, hook, calling notes, level, mixed-level, tunes),
  ///     compared author-independently; or
  ///   - both sides declare author names whose normalized sets are equal.
  ///
  /// The receiver cannot resolve the sender's author ids, so [authorNamesOf]
  /// supplies the incoming display author names (e.g. from the shared archive's
  /// choreographers); candidate author names are read from this collection.
  ///
  /// Returns a resolutions map keyed by index into `batch.records`, suitable to
  /// pass straight to [commit]. Non-ambiguous records (new/reimport) get no
  /// entry — their handling is unchanged. This is a resolution **strategy**, not
  /// source-specific: only callers that opt in (the archive/share receive path)
  /// use it, so the manual review flow and manual-import ambiguity are untouched.
  ///
  /// Bounded: O(records × candidates), with one dance read per candidate. The
  /// in-memory content comparison is tried first; a choreographer-name read is
  /// performed only when content did not already match **and** the incoming
  /// dance declares author names (to evaluate the author signal). The dedupe
  /// candidate list is already threshold-bounded, so there is no pathological
  /// blow-up on a large or hostile batch.
  Future<Map<int, DedupeResolution>> autoResolveAmbiguous(
    ImportBatchResult batch, {
    required List<String> Function(Dance draftDance) authorNamesOf,
  }) async {
    final resolutions = <int, DedupeResolution>{};
    for (var i = 0; i < batch.records.length; i++) {
      final plan = batch.records[i];
      if (!plan.verdict.isAmbiguous) continue;

      final incoming = plan.draft.dance;
      // Matched on the dedupe index's keys (#1976).
      final incomingKeys = dedupeTitleKeys(incoming.title);
      if (incomingKeys.isEmpty) {
        // A title that folds to nothing (non-Latin, punctuation-only) carries
        // no identity signal, so the exact-title gate below would pass on
        // '' == '' against every other such dance and the content check could
        // then link two unrelated ones. Never link; import as its own dance.
        resolutions[i] = DedupeResolution.duplicate();
        continue;
      }
      final incomingAuthors = _normalizedAuthorSet(authorNamesOf(incoming));

      String? linkTarget;
      for (final candidate in plan.verdict.candidates) {
        final existing = await _dances.getById(candidate.danceId);
        if (existing == null) continue;
        // Exact-title gate on shared [dedupeTitleKeys] keys: a fuzzy-but-inexact
        // title is never confident (that is the "two different dances share a
        // title" trap).
        if (!dedupeTitleKeys(existing.title).any(incomingKeys.contains)) {
          continue;
        }
        // Try the cheap in-memory content comparison first: a canonical
        // choreography match is confident on its own and short-circuits before
        // any author lookup. Only when content differs AND the incoming dance
        // declares authors do we spend a choreographer read on the author
        // signal.
        var confident = _choreographyMatches(incoming, existing);
        if (!confident && incomingAuthors.isNotEmpty) {
          final existingAuthors = _normalizedAuthorSet(
            await _authorNamesFor(existing),
          );
          confident =
              existingAuthors.isNotEmpty &&
              _setEquals(incomingAuthors, existingAuthors);
        }
        if (confident) {
          linkTarget = candidate.danceId;
          break;
        }
      }

      resolutions[i] = linkTarget == null
          ? DedupeResolution.duplicate()
          : DedupeResolution.link(linkTarget);
    }
    return resolutions;
  }

  /// Reverts a committed [session]: hard-deletes every inserted dance, restores
  /// every updated dance to its captured prior state, removes every
  /// choreographer this batch created, and returns to its tombstone every
  /// soft-deleted choreographer this batch resurrected — each only when no
  /// surviving dance still references it (respecting the repository's
  /// referenced-guard). Idempotent — a second call is a no-op.
  ///
  /// A pre-existing *live* choreographer is never touched. One that was
  /// **tombstoned** is a different case and was previously missed: since schema
  /// v25 an imported author name whose tombstone still holds it is adopted
  /// rather than created (`adoptTombstonedNaturalKey`), and the upsert clears
  /// `deleted_at`, so the import revives it. Undoing left it live — the author
  /// reappeared permanently after a rolled-back import — and worse, the revival
  /// had stamped `existence_at` strictly *past* the user's deletion, which is
  /// the value existence is ordered by, so the resurrection would outrank that
  /// deletion on every peer.
  ///
  /// The choreographer removal asks for a **hard** delete (`permanent: true`),
  /// not the tombstone `ChoreographerRepository.delete` writes by default since
  /// schema v25 (#898). A rollback is erasing an import that is being treated
  /// as never having happened, so leaving a tombstone would advertise the
  /// deletion of an author no other device ever saw.
  ///
  /// The repository may still decline to erase, and the caller wants it to:
  /// since issue #1357 it downgrades to a tombstone when the row was already
  /// published, or when a `dance_authors` row still credits it — which after
  /// the live guard means a *tombstoned* dance credits it. Erasing then would
  /// cascade that dance's author credit away for good, which costs more than
  /// the unwanted tombstone does. The choreographer leaves every live view
  /// either way, which is all this rollback needs of it.
  Future<void> undo(ImportSession session) async {
    if (session.isUndone) return;
    // Opt out of hardDelete's orphan-ref GC (#462): undo is a faithful rollback
    // to the pre-import state, so pre-existing choreographers/sources must be
    // left untouched. We instead remove only the rows this import *created*,
    // below, respecting the repository's referenced-guard.
    await _dances.hardDelete(session.insertedDanceIds, gcOrphanedRefs: false);
    for (final prior in session.updatedDancePriorStates) {
      // Put back exactly as it was, bytes and stamp: the undo returns the
      // dance to its earlier state, so its borrowed figures are not upgraded
      // here (that would change the body under the old stamp, sync-spec §6.5,
      // I1), nor afterwards; its next save, or the upgrade after the next
      // sync pass that applies a dance, does (ADR-010 §4.6).
      await _dances.update(prior, upgradeBorrowedTwins: false);
    }
    // Deleting inserted dances cascades away their dance_authors rows, and the
    // rolled-back updates drop any references they added, so a created
    // choreographer is now typically unreferenced. Guard anyway: skip any that
    // a surviving dance still credits (the repo throws in that case).
    for (final id in session.createdChoreographerIds) {
      try {
        // `permanent`: undo erases an import that is being treated as never
        // having happened, so a tombstone would advertise the deletion of a
        // choreographer no other device ever saw. Mirrors the `hardDelete`
        // used for the dances above.
        await _choreographers.delete(id, permanent: true);
      } on StateError {
        // Still referenced by a surviving dance — leave it in place.
      }
    }
    // Rows the import RESURRECTED rather than created: put the tombstone back.
    // Deliberately NOT `permanent` — unlike a created row, this one predates the
    // import and the user may still want to restore it, so undo must return it
    // to the state it was in (deleted) rather than erase it. The fresh stamp is
    // causal, so it also outranks the revival it is undoing.
    for (final id in session.revivedChoreographerIds) {
      try {
        await _choreographers.delete(id);
      } on StateError {
        // Still referenced by a surviving dance — leave it live rather than
        // orphan that dance's credit.
      }
    }
    session._undone = true;
  }

  /// Normalizes an author name for matching: NFC-composes, trims, collapses
  /// internal whitespace, and lowercases. Deliberately conservative —
  /// punctuation is preserved (never stripped) so distinct people (e.g.
  /// "O'More" vs "OMore") are not merged. A wrong merge (miscrediting a dance)
  /// is worse than a near-duplicate row.
  String _normalizeName(String name) =>
      nfc(name).trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  /// Takes back the dance writes one failed record made, so a record that
  /// fails leaves no dance behind either.
  ///
  /// The only dance write that can precede a failure is a variation's new
  /// dance ([createdDanceId]), when the reciprocal update on its target throws;
  /// it is erased like [undo] erases inserted dances. Every other dance write is
  /// the record's last, so a throw means it did not land. The prior state this
  /// record captured (from index [priorFrom]) is dropped with it: its update
  /// never landed, and leaving it would have [undo] rewrite an unchanged
  /// target — or, were a later record to link the same target, skip capturing
  /// the state that later write really replaced. If the erase itself fails the
  /// dance stays in [insertedIds], so [undo] still owns it.
  Future<void> _rollbackRecordDances({
    required String? createdDanceId,
    required List<String> insertedIds,
    required List<Dance> priorStates,
    required Set<String> priorCapturedFor,
    required int priorFrom,
  }) async {
    for (final prior in priorStates.sublist(priorFrom)) {
      priorCapturedFor.remove(prior.id);
    }
    priorStates.removeRange(priorFrom, priorStates.length);
    if (createdDanceId == null) return;
    try {
      await _dances.hardDelete([createdDanceId], gcOrphanedRefs: false);
      insertedIds.remove(createdDanceId);
    } catch (_) {
      // Best effort, as for authors: the record's own error is the one worth
      // reporting, and the dance left behind stays tracked for `undo`.
    }
  }

  /// Takes back the author writes one failed record made, so a record that
  /// fails leaves no choreographer rows behind (`_resolveAuthors` commits each
  /// upsert on its own, before the dance write that can still fail).
  ///
  /// Only ids appended at or after [createdFrom] / [revivedFrom] are touched:
  /// authors an earlier record created, or that already existed, stay. Mirrors
  /// [undo]'s per-row treatment (created → permanent delete, revived → back to
  /// a tombstone) and, like it, leaves a row a surviving dance still credits.
  /// A rolled-back id must also leave [nameToId] and the session lists, or a
  /// later record crediting the same name would resolve to a row that no longer
  /// exists. A row that could not be removed stays in all three, so `undo`
  /// still owns it.
  Future<void> _rollbackRecordAuthors({
    required Map<String, String> nameToId,
    required List<String> createdChoreographerIds,
    required List<String> revivedChoreographerIds,
    required int createdFrom,
    required int revivedFrom,
  }) async {
    Future<void> rollBack(
      List<String> ids,
      int from, {
      required bool permanent,
    }) async {
      final removed = <String>{};
      for (final id in ids.sublist(from)) {
        try {
          await _choreographers.delete(id, permanent: permanent);
          removed.add(id);
        } on StateError {
          // Still referenced by a surviving dance — leave it in place.
        } catch (_) {
          // Cleanup is best effort: the record's own error is the one worth
          // reporting, and a row left behind stays tracked for `undo`.
        }
      }
      if (removed.isEmpty) return;
      nameToId.removeWhere((_, id) => removed.contains(id));
      // Preserve the order of the ids that stay (the list tail is this record's).
      final kept = [
        for (final id in ids.sublist(from))
          if (!removed.contains(id)) id,
      ];
      ids.removeRange(from, ids.length);
      ids.addAll(kept);
    }

    await rollBack(createdChoreographerIds, createdFrom, permanent: true);
    await rollBack(revivedChoreographerIds, revivedFrom, permanent: false);
  }

  /// Resolves [names] to [Choreographer] ids: matches an existing row by
  /// normalized name, else creates a new row (name only) via [newId] + upsert.
  /// Blank/whitespace-only names are dropped. Duplicate names within one
  /// record collapse to a single authorship entry. Newly-created ids are added
  /// to [nameToId] (batch de-dup) and [createdChoreographerIds] (undo); ids that
  /// came back from a tombstone go to [revivedChoreographerIds] instead, which
  /// undo reverts differently.
  Future<List<AuthorResolution>> _resolveAuthors(
    List<String> names, {
    required Map<String, String> nameToId,
    required String Function() newId,
    required List<String> createdChoreographerIds,
    required List<String> revivedChoreographerIds,
  }) async {
    final resolutions = <AuthorResolution>[];
    final seenNorms = <String>{};
    for (final rawName in names) {
      final name = rawName.trim();
      if (name.isEmpty) continue;
      final norm = _normalizeName(name);
      if (!seenNorms.add(norm)) continue;

      final existingId = nameToId[norm];
      if (existingId != null) {
        resolutions.add(
          AuthorResolution(
            name: name,
            choreographerId: existingId,
            created: false,
          ),
        );
        continue;
      }
      // `upsert` returns the id the row actually occupies. Since v25 that can
      // differ from the minted one: a tombstone holding this name is adopted
      // rather than colliding, so the write lands on the tombstone's id. Using
      // the minted id here would wire every imported dance to a row that does
      // not exist — `dance_authors.choreographer_id` is a real FK, so the insert
      // fails — and would put a phantom id into `createdChoreographerIds`, which
      // drives import undo, leaving the adopted row revived and unowned.
      final mintedId = newId();
      final id = await _choreographers.upsert(
        Choreographer(id: mintedId, name: name),
      );
      nameToId[norm] = id;
      // Only ids this import genuinely created are undoable. An adopted
      // tombstone predates the import, so hard-deleting it on undo would
      // destroy a record the user had merely deleted and could still restore.
      if (id == mintedId) {
        createdChoreographerIds.add(id);
      } else {
        // Adopted a tombstone, so the import brought a deleted author back.
        // Undo must re-tombstone it rather than erase it or leave it live.
        revivedChoreographerIds.add(id);
      }
      resolutions.add(
        AuthorResolution(
          name: name,
          choreographerId: id,
          created: id == mintedId,
        ),
      );
    }
    return resolutions;
  }

  /// The normalized author-name set for a match comparison (blanks dropped),
  /// using the same [normalizeAuthor] the deduper uses so names match the way
  /// fuzzy matching does.
  Set<String> _normalizedAuthorSet(Iterable<String> names) =>
      names.map(normalizeAuthor).where((n) => n.isNotEmpty).toSet();

  bool _setEquals(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  /// Whether two dances share the same **choreography body**, compared
  /// author-independently (author identity is a separate signal). Ignores
  /// identity, provenance, timestamps, and device-local id collections
  /// (authorIds, tags, custom fields, links, citations) so a bundle received
  /// on another device still matches by its intrinsic content.
  bool _choreographyMatches(Dance a, Dance b) =>
      const DeepCollectionEquality().equals(
        choreographyFingerprintForDance(a),
        choreographyFingerprintForDance(b),
      );

  /// The provenance row a commit writes for [draft], or `null` when its record
  /// records none ([RawRecord.recordsProvenance], #2329).
  Provenance? _provenanceFrom(StructuredDraft draft, DateTime now) {
    final raw = draft.raw;
    if (!raw.recordsProvenance) return null;
    return Provenance(
      source: raw.source,
      externalId: raw.externalId,
      importedAt: now,
      permission: raw.permission,
      license: raw.license,
      sourceVersion: raw.sourceVersion,
    );
  }

  Future<List<String>> _authorNamesFor(Dance dance) async {
    final names = <String>[];
    for (final id in dance.authorIds) {
      final c = await _choreographers.getById(id);
      if (c != null) names.add(c.name);
    }
    return names;
  }

  /// The author-name signal for plan-time dedupe. Free-text imports carry their
  /// authors as raw [StructuredDraft.authorNames] (their `dance.authorIds` are
  /// empty until commit), so prefer those; fall back to names resolved from any
  /// pre-set ids (e.g. the generic adapter that already ships authorIds).
  Future<List<String>> _dedupeAuthorNames(StructuredDraft draft) async {
    if (draft.authorNames.isNotEmpty) return draft.authorNames;
    return _authorNamesFor(draft.dance);
  }

  /// Rebuilds [src] under a different identity/timestamps/provenance. Used to
  /// reassign an import's id (fresh insert) or re-target it onto an existing
  /// dance (link) without the caller having to reconstruct every
  /// field. All content fields are carried over verbatim, except [authorIds]
  /// which may be overridden with the pipeline's resolved ids. When
  /// [authorIds] is null the draft's own ids are kept — free-text adapters
  /// resolve names at commit and pass the resolved list, while adapters that
  /// ship canonical ids directly (e.g. the generic archive/JSON adapter) pass
  /// null to preserve them. [interpreterIds] are always the pipeline's
  /// resolved ids, never [src]'s. [keepFrom] is the dance being linked over:
  /// its custom-field values for fields [src] does not carry survive, and so
  /// do its rating, interpreters, interpretation date, other titles, Barnes
  /// reference, tempo, meter, key and square fields when [src] carries none,
  /// and its English formation fields while they still describe [src]'s.
  Dance _rebuildWithIdentity(
    Dance src, {
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    List<String>? authorIds,
    required List<String> interpreterIds,
    Provenance? provenance,
    Dance? keepFrom,
  }) => Dance(
    id: id,
    title: src.title,
    // A source that names no other title, or no Barnes reference, must not
    // erase the ones the linked-over dance holds, as for [rating].
    alternateTitles: src.alternateTitles.isNotEmpty
        ? src.alternateTitles
        : keepFrom?.alternateTitles ?? const [],
    authorIds: authorIds ?? src.authorIds,
    form: src.form,
    // As for [tempo]: a source that says no more than the shape does must not
    // erase what the linked-over dance states beyond it (ADR-009).
    formation: keepFrom == null || src.form != keepFrom.form
        ? src.formation
        : src.formation.keepingFieldsOf(keepFrom.formation),
    progression: src.progression,
    phraseStructure: src.phraseStructure.raw,
    // Carried through whole, so a re-identified dance keeps a transcription
    // that could not be decoded instead of silently becoming figureless.
    figuresSource: src.figuresSource,
    hook: src.hook,
    callingNotes: src.callingNotes,
    walkthrough: src.walkthrough,
    // A meter or key too: most sources carry none (the native archive, the
    // Caller's Companion mapping and a CSV with those columns do), and an
    // English dance that states no beats per bar counts its typed bar ranges
    // by its meter. A meter kept this way stays though the linked-over
    // dance's stated beats per bar does not (below), so where [src] states
    // none, the kept meter counts the bars.
    meter: src.meter.isNotEmpty ? src.meter : keepFrom?.meter ?? '',
    musicalKey: src.musicalKey.isNotEmpty
        ? src.musicalKey
        : keepFrom?.musicalKey ?? '',
    barnesReference: src.barnesReference.isNotEmpty
        ? src.barnesReference
        : keepFrom?.barnesReference ?? '',
    // A tempo likewise: a source that states none keeps the linked-over
    // dance's (the constructor still clears it if [src] is not English).
    tempo: src.tempo ?? keepFrom?.tempo,
    // A stated beats per bar is not kept that way (#2970): it decides how the
    // phrase structure counts its bars, and the structure is always [src]'s,
    // so a count kept from the linked-over dance could disagree with it.
    beatsPerBar: src.beatsPerBar,
    // The square fields (ADR-007 §8.1) likewise: only the native archive and
    // a Caller's Companion square's repeat order carry any, so a source left
    // at the default keeps what the linked-over dance holds. The texts go
    // with their values.
    squareKind: src.squareKind != SquareKind.main
        ? src.squareKind
        : keepFrom?.squareKind ?? SquareKind.main,
    repeatOrder: src.repeatOrder != SquareRepeatOrder.unstated
        ? src.repeatOrder
        : keepFrom?.repeatOrder ?? SquareRepeatOrder.unstated,
    repeatOrderText: src.repeatOrder != SquareRepeatOrder.unstated
        ? src.repeatOrderText
        : keepFrom?.repeatOrderText ?? '',
    newPartner: src.newPartner != SquareNewPartner.unstated
        ? src.newPartner
        : keepFrom?.newPartner ?? SquareNewPartner.unstated,
    newPartnerText: src.newPartner != SquareNewPartner.unstated
        ? src.newPartnerText
        : keepFrom?.newPartnerText ?? '',
    singing: src.singing || (keepFrom?.singing ?? false),
    // A source that leaves it to the kind keeps the caller's own setting.
    freeForm: src.freeForm ?? keepFrom?.freeForm,
    status: src.status,
    difficultyLevelId: src.difficultyLevelId,
    mixedLevel: src.mixedLevel,
    mixer: src.mixer,
    // A source that carries no rating (share files, Caller's Box) must not
    // erase the one the person gave the dance: on a link the incoming rating
    // wins when present, otherwise the linked-over dance's is kept.
    rating: src.rating ?? keepFrom?.rating,
    // Carried through whole, so a re-identified dance keeps a tune list
    // that could not be decoded instead of silently becoming empty.
    tunesSource: src.tunesSource,
    // A source that carries no custom fields (every adapter but the native
    // archive and the CC user fields) must not erase the ones the person added
    // to the dance since: `DanceRepository.update` deletes every stored value
    // and rewrites only what the dance carries. On a link the draft's value
    // wins for a field it carries; every other stored value is kept.
    customFields: [
      ...src.customFields,
      if (keepFrom != null)
        for (final value in keepFrom.customFields)
          if (!src.customFields.any((v) => v.fieldId == value.fieldId)) value,
    ],
    tagIds: src.tagIds,
    links: src.links,
    sourceCitations: src.sourceCitations,
    provenance: provenance,
    composedOn: src.composedOn,
    // A source that names no interpreter must not erase the ones the
    // linked-over dance credits, as for [rating].
    interpreterIds: interpreterIds.isNotEmpty
        ? interpreterIds
        : keepFrom?.interpreterIds ?? const [],
    interpretedOn: src.interpretedOn ?? keepFrom?.interpretedOn,
    revisedOn: src.revisedOn,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

/// The action [ImportPipeline.commit] takes for a record with [verdict], and
/// the dance it targets: a resolution is read only for an ambiguous verdict,
/// and an ambiguous record without one is skipped. Public so a caller that
/// must prepare for the commit (the archive importer's metadata) can tell which
/// records will write a dance.
(CommitAction, String?) resolveCommitAction(
  DedupeVerdict verdict,
  DedupeResolution? resolution,
) {
  switch (verdict.kind) {
    case DedupeKind.isNew:
      return (CommitAction.create, null);
    case DedupeKind.reimport:
      return (CommitAction.reimport, verdict.targetDanceId);
    case DedupeKind.ambiguous:
      if (resolution == null) return (CommitAction.skip, null);
      switch (resolution.kind) {
        case DedupeResolutionKind.link:
          return (CommitAction.link, resolution.targetDanceId);
        case DedupeResolutionKind.duplicate:
          return (CommitAction.duplicate, null);
        case DedupeResolutionKind.skip:
          return (CommitAction.skip, null);
        case DedupeResolutionKind.variation:
          return (CommitAction.variation, resolution.targetDanceId);
      }
  }
}
