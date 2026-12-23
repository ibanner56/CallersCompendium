import 'dart:math';

import 'package:meta/meta.dart';

import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/difficulty_level.dart';
import '../model/enums.dart';
import '../model/program.dart';
import '../model/provenance.dart';
import '../model/source_citation.dart';
import '../model/venue.dart';
import '../serialization/compendium_archive.dart';
import '../storage/repositories/custom_field_repository.dart';
import '../storage/repositories/difficulty_level_repository.dart';
import '../storage/repositories/program_repository.dart';
import '../storage/repositories/published_source_repository.dart';
import '../storage/repositories/repositories.dart';
import '../storage/repositories/tag_repository.dart';
import '../storage/repositories/venue_repository.dart';
import '../storage/shareable_text.dart';
import '../sync/sync_storage.dart';
import '../util/uuid.dart';
import 'dedupe.dart';
import 'generic_json_adapter.dart';
import 'import_pipeline.dart';
import 'program_slot_note.dart';
import 'share_metadata_import.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';
import 'venue_dedupe.dart';

/// The result of building [Program]s from a [CompendiumArchive]: the rebuilt
/// programs plus the non-fatal [ImportIssue]s raised while building them.
@immutable
class ArchiveProgramsResult {
  ArchiveProgramsResult({
    List<Program> programs = const [],
    List<ImportIssue> issues = const [],
  }) : programs = List.unmodifiable(programs),
       issues = List.unmodifiable(issues);

  final List<Program> programs;
  final List<ImportIssue> issues;
}

/// The difficulty levels a commit has written so far: those it created, and
/// the receiver's own deleted ones it restored.
class _DifficultyLevelImportLedger {
  final insertedIds = <String>[];
  final restoredIds = <String>[];
}

/// Rebuilds the [archive]'s [Program]s for insertion into the live collection,
/// resolving each slot's *original* `danceId` to a local Compendium dance id
/// via [danceIdByOriginalId].
///
/// This is a **pure builder** — no repository, no I/O — mirroring
/// [buildCcPrograms]'s philosophy so it is trivially unit-testable and stays
/// Flutter-free. The importer calls it *after* the archive's dances commit
/// (so [danceIdByOriginalId] maps each archive dance id → the dance id the
/// pipeline just minted/matched, or the existing dance a skipped re-import row
/// already points at), then persists the returned programs.
///
/// Fidelity: a program is imported as a **plan**, the way
/// [Program.duplicate] copies one (maintainer decision, 2026-10-28). The
/// sender's calling history stays theirs: status becomes
/// [ProgramStatus.draft], every slot's performed mark is cleared (including
/// the marks a Performed status stamped on its own), and the event date is
/// cleared. Everything else — title, venue, band, host caller, notes, slot
/// order, note-only slots ([ProgramSlot.text] with no dance), alternates,
/// guest callers and planned minutes — is preserved as authored, except what
/// a share file leaves out (the registry's `notInShareFiles`): pay, its
/// currency and the Perform dialect are dropped from a file that carries them
/// anyway, as one from an older build can (maintainer decision, 2026-12-23,
/// #3231). Nothing is fabricated.
///
/// **Parse-never-fails:** a slot whose referenced dance has no entry in
/// [danceIdByOriginalId] (a skipped row with no local dance, a failed record,
/// or a dance the archive omitted) degrades to a
/// text/note placeholder slot with an [ImportIssue] — never a throw, never a
/// dropped slot.
ArchiveProgramsResult buildArchivePrograms(
  CompendiumArchive archive, {
  required Map<String, String> danceIdByOriginalId,
  Map<String, String> venueIdByOriginalId = const {},
  String Function()? newId,
  String Function()? newSlotId,
  DateTime? now,
}) {
  final mintId = newId ?? uuidV4;
  final mintSlotId = newSlotId ?? uuidV4;
  final timestamp = now ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  final issues = <ImportIssue>[];
  final programs = <Program>[];

  for (final program in archive.programs) {
    final slots = <ProgramSlot>[];
    // Re-number positions densely from the program's existing (already
    // position-ordered) slots so the imported order is preserved exactly, even
    // if a source slot carried a sparse or duplicated position.
    var position = 0;
    for (final slot in program.slots) {
      String? danceId;
      String? text = slot.text;

      if (slot.danceId != null) {
        danceId = danceIdByOriginalId[slot.danceId];
        if (danceId == null) {
          // The referenced dance is not present in the committed collection;
          // keep the slot as a placeholder note rather than dropping it, and
          // always surface which reference failed — appended to any existing
          // note so the missing id is never silently lost.
          final marker = '$kUnresolvedDanceMarkerPrefix${slot.danceId})';
          text = (text == null || text.trim().isEmpty)
              ? marker
              : '$text\n\n$marker';
          issues.add(
            ImportIssue(
              severity: ImportIssueSeverity.warning,
              code: 'archive_program_unresolved_dance',
              message:
                  'Program "${program.title}" references a dance that was not '
                  'imported; kept the slot as a text placeholder.',
            ),
          );
        }
      }

      // A slot must carry a danceId or text (the model enforces this). If both
      // are absent after resolution, skip defensively rather than throw.
      if (danceId == null && (text == null || text.trim().isEmpty)) {
        issues.add(
          ImportIssue(
            severity: ImportIssueSeverity.info,
            code: 'archive_program_empty_slot',
            message: 'Skipped an empty slot in program "${program.title}".',
          ),
        );
        continue;
      }

      slots.add(
        ProgramSlot(
          id: mintSlotId(),
          position: position++,
          danceId: danceId,
          text: text,
          isPurgedDance: slot.isPurgedDance,
          isAlt: slot.isAlt,
          guestCaller: slot.guestCaller,
          walkthroughMinutes: slot.walkthroughMinutes,
          danceMinutes: slot.danceMinutes,
          // The sender's performed mark is their calling history, not the
          // receiver's; see "Fidelity" above.
        ),
      );
    }

    programs.add(
      Program(
        id: mintId(),
        title: program.title,
        // The event date is cleared, as [Program.duplicate] clears it: the
        // sender's date would put their gig into the receiver's history.
        venue: program.venue,
        venueId: _resolveVenueId(program, venueIdByOriginalId, issues),
        band: program.band,
        caller: program.caller,
        dancerLevel: program.dancerLevel,
        notes: program.notes,
        status: ProgramStatus.draft,
        hideAlternates: program.hideAlternates,
        // The times are kept, Arrive by included: the date changes between
        // events but the schedule usually does not, and a guest caller
        // receiving the program needs to know when to arrive (#2350).
        startMinute: program.startMinute,
        endMinute: program.endMinute,
        lessonMinute: program.lessonMinute,
        arrivalMinute: program.arrivalMinute,
        // Not archived: the share bundles strip `archivedAt`, and a program
        // received from someone else belongs in the receiver's list anyway.
        slots: slots,
        createdAt: timestamp,
        updatedAt: timestamp,
        // Provenance keyed on the *original* program id records where the
        // program came from. It is not a dedupe key: re-receiving the program
        // imports a new copy (see [CompendiumArchiveImporter.commit]).
        // Mirrors the dance provenance the pipeline stamps (`source: json`).
        provenance: Provenance(
          source: ProvenanceSource.json,
          externalId: program.id,
          importedAt: timestamp,
          sourceVersion: '${archive.schemaVersion}',
        ),
      ),
    );
  }

  return ArchiveProgramsResult(programs: programs, issues: issues);
}

/// Resolves [program]'s *original* archive `venueId` to the **newly-inserted**
/// venue id via [venueIdByOriginalId], mirroring the dance-slot resolution.
///
/// **OWASP dangling-reference handling:** a `venueId` that resolves to no
/// venue in the bundle (the referenced venue record was omitted, malformed and
/// skipped on decode, or the id is simply spurious in an untrusted bundle) is
/// **nulled** — never persisted as a dangling soft reference and never a throw
/// — and the drop is surfaced as a non-fatal [ImportIssue]. A `null` (or
/// already-resolved) `venueId` passes through unchanged. This is the same
/// resolve-or-null contract [ArchiveRestorer] applies on the backup/restore
/// path, and it runs *before* the program reaches [ProgramRepository], whose
/// write-time check would otherwise reject a non-existent `venueId`.
String? _resolveVenueId(
  Program program,
  Map<String, String> venueIdByOriginalId,
  List<ImportIssue> issues,
) {
  final originalVenueId = program.venueId;
  if (originalVenueId == null) return null;
  final resolved = venueIdByOriginalId[originalVenueId];
  if (resolved == null) {
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'archive_program_unresolved_venue',
        message:
            'Program "${program.title}" references a venue that was not '
            'imported; kept the program without a venue link.',
      ),
    );
  }
  return resolved;
}

/// The outcome of committing a [CompendiumArchive] import: the dance
/// [ImportSession] (dances + author choreographers) produced by the shared
/// [ImportPipeline], plus the [Program]s rebuilt from the archive and persisted
/// alongside them.
///
/// This is the single handle passed to [CompendiumArchiveImporter.undo] so a
/// whole archive import — dances **and** programs — reverts symmetrically.
/// Keeping the program bookkeeping here (rather than on the source-agnostic,
/// dance-only [ImportSession]) keeps [ImportPipeline] free of any `Program`
/// knowledge, exactly as [CcUsrImportResult] does for the `.USR` path.
class CompendiumArchiveImportResult {
  CompendiumArchiveImportResult({
    required this.danceSession,
    required List<Program> programs,
    required List<ImportIssue> programIssues,
    this.metadata,
    List<String> insertedProgramIds = const [],
    List<String> insertedVenueIds = const [],
    List<String> restoredVenueIds = const [],
    List<String> insertedDifficultyLevelIds = const [],
    List<String> restoredDifficultyLevelIds = const [],
  }) : programs = List.unmodifiable(programs),
       programIssues = List.unmodifiable(programIssues),
       insertedProgramIds = List.unmodifiable(insertedProgramIds),
       insertedVenueIds = List.unmodifiable(insertedVenueIds),
       restoredVenueIds = List.unmodifiable(restoredVenueIds),
       insertedDifficultyLevelIds = List.unmodifiable(
         insertedDifficultyLevelIds,
       ),
       restoredDifficultyLevelIds = List.unmodifiable(
         restoredDifficultyLevelIds,
       );

  /// The dance-side session (inserted dance ids, updated-dance prior states,
  /// created choreographer ids) — reverted via [ImportPipeline.undo].
  final ImportSession danceSession;

  /// Metadata written or revived before the dance pipeline. Null for legacy
  /// callers that supplied an archive importer without metadata repositories.
  final ShareMetadataImportResult? metadata;

  /// Every program this import persisted, carrying its final id. Ordered as
  /// the archive listed them. Each one is new: a shared file never updates a
  /// program the receiver already had.
  final List<Program> programs;

  /// Ids of the programs **inserted** by this import — every program it
  /// persisted. These are hard-deleted on [undo].
  final List<String> insertedProgramIds;

  /// Ids of the venues this import **inserted** (one freshly-minted id per
  /// bundled venue). Hard-deleted on [undo] once the referencing programs have
  /// been reverted, so an undone import leaves no orphaned venue behind.
  final List<String> insertedVenueIds;

  /// Ids of tombstoned venues restored by an exact provenance match. Soft-deleted
  /// again on [undo] unless a surviving program references one.
  final List<String> restoredVenueIds;

  /// Ids of the difficulty levels this import added. Removed on [undo], after
  /// the dances that use them, unless a surviving dance uses one.
  final List<String> insertedDifficultyLevelIds;

  /// Ids of the receiver's own deleted difficulty levels this import brought
  /// back, under the receiver's label and position. Deleted again on [undo]
  /// unless a surviving dance uses one.
  final List<String> restoredDifficultyLevelIds;

  /// Non-fatal issues raised while rebuilding the programs (unresolved dance
  /// references, skipped empty slots) — never fatal.
  final List<ImportIssue> programIssues;

  /// The program a caller should auto-open after a successful import: the first
  /// persisted program, or `null` when the archive carried no program.
  String? get primaryProgramId => programs.isEmpty ? null : programs.first.id;

  /// Every persisted program id, in archive order.
  List<String> get importedProgramIds => [for (final p in programs) p.id];

  int get insertedProgramCount => insertedProgramIds.length;
  int get insertedVenueCount => insertedVenueIds.length;
  int get importedMetadataCount =>
      (metadata?.tagIdByArchiveId.length ?? 0) +
      (metadata?.sourceIdByArchiveId.length ?? 0) +
      (metadata?.fieldIdByArchiveId.length ?? 0);

  /// True once [CompendiumArchiveImporter.undo] has reverted this import.
  bool get isUndone => _undone;
  bool _undone = false;
}

/// Drives a full [CompendiumArchive] import through the **existing shared import
/// commit path**: dances commit via the shared [ImportPipeline] and
/// [GenericJsonAdapter] (dedupe, provenance, author resolution, undo — the same
/// path every other import uses), and the archive's programs are then rebuilt
/// with [buildArchivePrograms] (resolving each slot's dance reference to the
/// dance id the commit just minted/matched) and persisted via
/// [ProgramRepository].
///
/// This is the receive-side counterpart to the send-side share bundle
/// (issue #298): the manual Import UI imports only the archive's dances, so
/// this importer is what restores the **program** too. It deliberately reuses
/// the one dance-commit function rather than forking a parallel flow, mirroring
/// [CallersCompanionUsrImporter]. It stays **Flutter-free** (pure Dart +
/// repositories) so it lives in the core and is trivially unit-testable; the
/// app supplies the archive JSON.
class CompendiumArchiveImporter {
  /// [repositories] must own the same database as the repositories used by
  /// [pipeline], [_programs], and [_venues], because the import invalidates
  /// sync and normalization state for that database after it writes.
  CompendiumArchiveImporter(
    this._pipeline,
    this._programs,
    this._venues, {
    required this.repositories,
    TagRepository? tags,
    PublishedSourceRepository? sources,
    CustomFieldDefRepository? customFields,
    this._difficultyLevels,
  }) : _metadata = tags == null || sources == null || customFields == null
           ? null
           : ShareMetadataImporter(
               tags: tags,
               sources: sources,
               customFields: customFields,
             );

  final ImportPipeline _pipeline;
  final ProgramRepository _programs;
  final VenueRepository _venues;
  final CompendiumRepositories repositories;
  final ShareMetadataImporter? _metadata;
  final DifficultyLevelRepository? _difficultyLevels;

  final GenericJsonAdapter _adapter = GenericJsonAdapter();

  /// Plans the dance side of the [archiveJson] non-destructively — the archive
  /// dances run through the same `discover → fetch → parse → dedupe` pipeline as
  /// every other source. The returned batch is committed with [commit].
  Future<ImportBatchResult> plan(String archiveJson) => _pipeline.plan(
    _adapter,
    ImportRequest(payload: archiveJson),
    preserveCanonicalDifficultyIds: true,
  );

  /// The metadata notes [commit] would raise for [archive], checked at plan
  /// time without writing anything, so the review can show them before the
  /// user imports (INTAKE-2): today, a custom field that goes in under a
  /// suffixed key. Empty when this importer has no metadata repositories.
  Future<List<ImportIssue>> planMetadataIssues(CompendiumArchive archive) =>
      _metadata?.preview(archive) ?? Future.value(const []);

  /// Commits a planned dance [batch] and then the [archive]'s programs.
  ///
  /// The dances commit first (real pipeline path), yielding the
  /// original-dance-id → committed-dance-id map used to FK-resolve each program
  /// slot. Programs whose slots reference a dance that was neither committed
  /// nor named in [existingDanceIdByExternalId] degrade to text placeholders +
  /// issues (never a throw — see [buildArchivePrograms]).
  ///
  /// [existingDanceIdByExternalId] maps a dance's import key
  /// ([GenericJsonAdapter.externalIdFor], the planned record's
  /// `RawRecord.externalId`) to a local dance id for rows left out of [batch]
  /// that still have a dance in the collection — chiefly a re-import row the
  /// review left at Skip, whose verdict already names the target (INTAKE-1).
  /// A program slot for such a dance links to it instead of becoming a "not
  /// imported" placeholder. The dances it names are not written.
  ///
  /// The archive's difficulty levels resolve to the receiver's own, whose label
  /// and position never change; see [_commitDifficultyLevels].
  ///
  /// [defaultTagIds] are the caller's default import tags: they are added to
  /// each dance this commit **creates**, next to the sender's own tags, as
  /// [ImportPipeline.commit] adds them. A dance it updates keeps its tags.
  ///
  /// Everything is recorded on the returned [CompendiumArchiveImportResult] so
  /// [undo] reverts dances **and** programs. Sync-state invalidation, pending
  /// deletion revalidation, and normalization run in one database transaction
  /// after the content writes. If that cleanup fails, the transaction restores
  /// every pre-import sync/normalization row and the importer compensates its
  /// in-memory content ledger before rethrowing.
  Future<CompendiumArchiveImportResult> commit(
    ImportBatchResult batch,
    CompendiumArchive archive, {
    required DateTime now,
    String Function()? newId,
    String Function()? newSlotId,
    Map<int, DedupeResolution> resolutions = const {},
    Map<String, String> existingDanceIdByExternalId = const {},
    List<String> defaultTagIds = const [],
  }) async {
    final mintId = newId ?? uuidV4;
    final insertedIds = <String>[];
    final insertedVenueIds = <String>[];
    final restoredVenueIds = <String>[];
    final difficultyLevels = _DifficultyLevelImportLedger();
    ShareMetadataImportResult? metadata;
    ImportSession? danceSession;
    try {
      final levelIdByArchiveId = await _commitDifficultyLevels(
        archive,
        only: {
          for (final dance in _dancesToWrite(batch, resolutions))
            ?dance.difficultyLevelId,
        },
        ledger: difficultyLevels,
        now: now,
      );
      metadata = await _commitMetadata(
        archive,
        now: now,
        newId: mintId,
        only: _metadataOf(_dancesToWrite(batch, resolutions)),
      );
      var commitBatch = _remapDifficultyLevels(batch, levelIdByArchiveId);
      if (metadata != null) {
        commitBatch = _remapBatch(commitBatch, metadata);
      }
      final committedDanceSession = await _pipeline.commit(
        commitBatch,
        now: now,
        newId: mintId,
        resolutions: resolutions,
        defaultTagIds: defaultTagIds,
      );
      danceSession = committedDanceSession;

      final danceIdByOriginalId = _danceIdByOriginalId(
        await _pipeline.withLiveExistingDances(
          _danceIdByExternalId(committedDanceSession),
          existingDanceIdByExternalId,
        ),
        archive,
      );

      // Programs this commit inserted, by their original archive id, so a
      // duplicate id appearing twice in a single (untrusted) archive updates
      // the row in place instead of inserting it twice. Programs the receiver
      // already had are never looked up: re-receiving a program imports a new
      // copy alongside theirs rather than overwriting their date, marks and
      // edits (maintainer decision, 2026-10-28; INTAKE-1 scenario B).
      final insertedByExternalId = <String, String>{};
      // Keyed by final program id so repeated externalIds collapse to one entry
      // carrying the final persisted state, preserving first-seen archive order.
      final persisted = <String, Program>{};
      // Venues first — a program's `venueId` soft-references a venue, so the
      // record must exist before the program is written (the repository rejects
      // a non-existent `venueId`). Each *new* bundled venue is inserted under a
      // **freshly-minted** id, never the untrusted bundle id, so an import can
      // never overwrite an existing venue. An exact match to a tombstoned
      // provenance row restores that row instead, because its unique provenance
      // key prevents minting a second copy. The original→new-or-restored remap is
      // what rebuilt programs resolve their `venueId` against (a reference to a
      // venue absent from the bundle is nulled — see [buildArchivePrograms]).
      //
      // Dedupe — two paths, in precedence order:
      //
      // 1. **Provenance-exact match (issue #899):** before any fingerprint work,
      //    an incoming venue is checked against the `(source, externalId)` map
      //    loaded from `venue_provenance`. A match means the same record was
      //    imported before from the same source — the most reliable and narrow
      //    kind of dedupe (it can never false-merge two distinct halls). This
      //    path works for shared bundles where the postal address has been
      //    redacted, because the provenance key is the bundle-original id, which
      //    always travels. On a match the program is repointed to the existing
      //    venue, exactly as in the fingerprint path.
      //
      // 2. **Content-fingerprint match (issue #456):** if no provenance match
      //    exists, the incoming venue is matched against the receiver's existing
      //    venues by [venueFingerprint]. Requires `name` + (`address1` | `city`);
      //    shared bundles (which redact the address block) produce no fingerprint
      //    and this path is skipped for them — the accepted limitation documented
      //    in `venue_dedupe.dart` and `share_venue_dedupe_seam_test.dart`.
      //    A venue an import stored has no address either (#3231), so it is
      //    looked up with the one this file gives it, when the file names it by
      //    provenance (`knownByFile` below).
      //
      // Both paths are strictly **repoint, never overwrite**: the matched venue's
      // fields are left untouched and it is NOT added to [insertedVenueIds], so
      // undo never deletes a venue the user already had.
      //
      // *Within* a single (untrusted) bundle, a repeated original id must NOT
      // leave an orphaned extra row: the id's *first* occurrence decides its
      // target (mint or dedupe) and later occurrences collapse onto it. Only an
      // id that actually **minted** a fresh row on first sight refreshes it to
      // the last-seen content (mirroring the duplicate-program-id handling
      // below); a repeat of an id that *deduped* is a no-op, so one original
      // id's later occurrence can never mutate a venue that other ids were
      // repointed to (a non-deterministic clobber for a malformed bundle). Two
      // *distinct* ids that fingerprint-equal within one bundle likewise
      // collapse to one inserted venue, because each mint is folded into the
      // fingerprint index.
      final venueIdByOriginalId = <String, String>{};
      // Original ids whose first occurrence minted a fresh venue this commit —
      // the only ids permitted to "last-seen wins" refresh their row.
      final mintingOriginalIds = <String>{};

      // Provenance map: originalVenueId → existing venue id in the local
      // collection. Loaded once; a bundle with no venues issues no DB read.
      final existingVenueByExternalId = archive.venues.isNotEmpty
          ? await _venues.externalIdToVenueId(ProvenanceSource.json)
          : const <String, String>{};
      final deletedVenueByExternalId = archive.venues.isNotEmpty
          ? await _venues.deletedExternalIdToVenueId(ProvenanceSource.json)
          : const <String, String>{};
      // Also absorb ids freshly-minted during *this* commit so a duplicate
      // externalId inside a single bundle resolves to one row, not two.
      final resolvedVenueByExternalId = Map<String, String>.from(
        existingVenueByExternalId,
      );

      // Seed the fingerprint index once from the current collection (a single
      // load — venue counts are small — never an N+1 of per-venue queries), then
      // fold in each venue this commit mints. The preload is skipped unless at
      // least one bundled venue has a strong-enough key to *possibly* match (a
      // non-null [venueFingerprint]): a bundle with no venues, or only weakly-
      // described ones, can never dedupe by fingerprint, so that SELECT would
      // be pure waste. Provenance and live-id snapshot reads may still occur.
      final canDedupe = archive.venues.any(
        (venue) => venueFingerprint(venue) != null,
      );
      final localVenues = canDedupe ? await _venues.listAll() : const <Venue>[];
      final venueIndex = VenueFingerprintIndex(localVenues);
      // The receiver's venues this file names by provenance, each as stored but
      // with the locating fields it lacks taken from the file. An import stores
      // no address, so without this a second id in the file for the same hall
      // would mint a duplicate on every re-import. The stored name and any
      // stored address still count, so a row does not match once its name or
      // its address differs from the file's. (A hall that moved but kept its
      // name still matches a row whose stored street, city and state do not say
      // otherwise: nothing here can tell.) Live rows are seeded before the loop,
      // so their place in the file does not matter; a deleted one joins when the
      // loop restores it.
      final knownByFile = VenueFingerprintIndex();
      void addKnownByFile(Venue stored, Venue incoming) {
        final located = stored.copyWith(
          address1: stored.address1 ?? incoming.address1,
          city: stored.city ?? incoming.city,
          stateProv: stored.stateProv ?? incoming.stateProv,
        );
        // The file's own entry for the row must still be the same hall, or its
        // address would be another hall's. Exact on purpose: a street or state
        // the receiver added and the file's entry lacks costs the match, as a
        // duplicate is easier to put right than a false merge.
        if (venueFingerprint(located) == venueFingerprint(incoming)) {
          knownByFile.add(stored.id, located);
        }
      }

      if (canDedupe) {
        final localById = {for (final venue in localVenues) venue.id: venue};
        final seeded = <String>{};
        for (final venue in archive.venues) {
          // The first of a repeated id decides, as in the loop below.
          if (!seeded.add(venue.id)) continue;
          final stored = localById[existingVenueByExternalId[venue.id]];
          if (stored != null) addKnownByFile(stored, venue);
        }
      }
      for (final venue in archive.venues) {
        final existingMapped = venueIdByOriginalId[venue.id];
        if (existingMapped != null) {
          // A repeated original id within this bundle. Refresh the row to the
          // last-seen content ONLY when *this* id minted it on first sight; a
          // repeat of an id that deduped (to a pre-existing venue OR to another
          // id's minted venue) is a no-op — it must never overwrite a record
          // other ids already resolved to.
          if (mintingOriginalIds.contains(venue.id)) {
            await _venues.upsert(_venueWithId(venue, existingMapped, now: now));
            venueIndex.add(existingMapped, venue);
          }

          continue;
        }

        // 1. Provenance-exact match: the same record was imported before from
        //    this source (identified by the bundle's original venue id).
        final provenanceMatchId = resolvedVenueByExternalId[venue.id];
        if (provenanceMatchId != null) {
          venueIdByOriginalId[venue.id] = provenanceMatchId;
          continue;
        }
        final deletedProvenanceMatchId = deletedVenueByExternalId[venue.id];
        if (deletedProvenanceMatchId != null) {
          // The provenance unique key prevents minting a second row for the
          // same source record. Restore the exact tombstoned venue without
          // accepting any fields from the untrusted bundle.
          await _venues.restore(deletedProvenanceMatchId, at: now);
          venueIdByOriginalId[venue.id] = deletedProvenanceMatchId;
          resolvedVenueByExternalId[venue.id] = deletedProvenanceMatchId;
          restoredVenueIds.add(deletedProvenanceMatchId);
          final restoredVenue = await _venues.getById(deletedProvenanceMatchId);
          if (restoredVenue != null) {
            venueIndex.add(deletedProvenanceMatchId, restoredVenue);
            addKnownByFile(restoredVenue, venue);
          }
          continue;
        }

        // 2. Content-fingerprint match: new venue, but looks like one the
        //    receiver already holds (e.g. same address from a .USR import).
        //    Matched on the file's address, which is then not stored.
        final matchedVenueId =
            venueIndex.matchFor(venue) ?? knownByFile.matchFor(venue);
        if (matchedVenueId != null) {
          // Dedupe: repoint the program to the existing venue. No insert, no
          // upsert, no mutation of the matched record, and — critically — not
          // added to [insertedVenueIds], so undo never deletes a venue the user
          // already had.
          venueIdByOriginalId[venue.id] = matchedVenueId;
          continue;
        }

        // 3. No match: mint a fresh record and stamp its provenance so
        //    re-importing the same bundle next time takes the exact match above.
        final mintedVenueId = mintId();
        await _venues.upsert(_venueWithId(venue, mintedVenueId, now: now));
        venueIdByOriginalId[venue.id] = mintedVenueId;
        mintingOriginalIds.add(venue.id);
        insertedVenueIds.add(mintedVenueId);
        resolvedVenueByExternalId[venue.id] = mintedVenueId;
        venueIndex.add(mintedVenueId, venue);
      }

      final built = buildArchivePrograms(
        archive,
        danceIdByOriginalId: danceIdByOriginalId,
        venueIdByOriginalId: venueIdByOriginalId,
        newId: mintId,
        newSlotId: newSlotId ?? uuidV4,
        now: now,
      );

      // Load live venue ids only if a program write needs them, and reuse the
      // immutable snapshot for every linked program instead of issuing N+1
      // existence queries.
      LiveVenueIds? liveVenueIds;
      Future<LiveVenueIds> ensureLiveVenueIds() async {
        return liveVenueIds ??= await _venues.listAllIds();
      }

      for (final program in built.programs) {
        final externalId = program.provenance?.externalId;
        final hasExternalId = externalId != null && externalId.isNotEmpty;
        final repeatOf = hasExternalId
            ? insertedByExternalId[externalId]
            : null;
        final target = repeatOf == null
            ? program
            : _rebuildProgramWithId(
                program,
                id: repeatOf,
                createdAt: persisted[repeatOf]!.createdAt,
              );
        final knownVenueIds = target.venueId == null
            ? LiveVenueIds.empty
            : await ensureLiveVenueIds();
        if (repeatOf == null) {
          await _programs.create(target, knownVenueIds: knownVenueIds);
          insertedIds.add(target.id);
          if (hasExternalId) insertedByExternalId[externalId] = target.id;
        } else {
          await _programs.update(target, knownVenueIds: knownVenueIds);
        }
        persisted[target.id] = target;
      }

      // Metadata and difficulty levels were committed only for the rows that
      // write a dance (see [_dancesToWrite]); what a row that then failed
      // needed is taken back, as the `.USR` importer drops its unused
      // definitions. Inside this try: a failure part-way is compensated with
      // the rest, from a ledger that names only what is still there.
      if (metadata != null) {
        await _metadata!.dropUnused(
          metadata,
          used: _metadataOf(
            _dancesWritten(commitBatch, committedDanceSession),
            // A created dance also gets the default import tags.
            extraTagIds: defaultTagIds,
          ),
          now: now,
        );
      }
      await _dropUnusedDifficultyLevels(
        difficultyLevels,
        used: _levelsWritten(commitBatch, committedDanceSession),
        now: now,
      );

      // This writer is merge-like: it changes only the records carried by the
      // bundle, so pending deletions for unrelated local records remain valid.
      // Baselines, aliases, review decisions, and normalization bookkeeping
      // are conclusions about the pre-import dataset and must not survive it.
      // Parts kept for a peer's newer build are not: like a restore it clears
      // none, because a record it writes is stamped newer and a body without
      // them would strip them from the peer (sync-spec §6.7).
      // Keep the cleanup transaction separate from the content ledger: on a
      // cleanup failure it rolls back these rows, then the catch block
      // compensates the already-written content.
      await repositories.transaction(() async {
        await repositories.syncLocal.clearForRestore(
          restoredRecords: const [],
          revalidatePending: false,
        );
        await repositories.resetNormalisationStateForRestore();
        await CompendiumSyncStorage(
          repositories,
        ).revalidatePendingDeletions(dropMissing: true);
        await repositories.ensureMigrated();
      }, resetMigrationOnFailure: true);

      return CompendiumArchiveImportResult(
        danceSession: committedDanceSession,
        programs: persisted.values.toList(growable: false),
        programIssues: built.issues,
        metadata: metadata,
        insertedProgramIds: insertedIds,
        insertedVenueIds: insertedVenueIds,
        restoredVenueIds: restoredVenueIds,
        insertedDifficultyLevelIds: difficultyLevels.insertedIds,
        restoredDifficultyLevelIds: difficultyLevels.restoredIds,
      );
    } catch (_) {
      // Compensate in reverse-dependency order: remove inserted programs first
      // so no program still references a venue, then remove the venues this
      // import inserted, then undo the dances.
      await _programs.hardDelete(insertedIds);
      await _venues.hardDelete(insertedVenueIds);
      for (final id in restoredVenueIds) {
        try {
          await _venues.delete(id);
        } on StateError {
          // A surviving program may have linked to the restored venue during
          // the failed import; keep it live rather than masking the original
          // failure or skipping dance rollback.
        }
      }
      if (danceSession != null) await _pipeline.undo(danceSession);
      if (metadata != null) await _metadata!.undo(metadata);
      await _undoDifficultyLevels(difficultyLevels, at: now);
      rethrow;
    }
  }

  /// Resolves the [archive] levels named in [only] to levels of the receiver's,
  /// adding or restoring what is missing, and returns each one's archive id
  /// mapped to the receiver's.
  ///
  /// The receiver's definition always wins (maintainer decision, 2026-12-23,
  /// #3231): a level is matched by id, then by label, and a match is used as
  /// it is. Its label and position never change, and a deleted match is
  /// restored under them, as the `.USR` importer restores one. The id comes
  /// first because it, not the label, is a level's identity (ADR-005), so a
  /// stock level the sender renamed lands on the receiver's stock level.
  ///
  /// A level with no match is added under its archive id, after the receiver's
  /// levels: a label from outside has no trustworthy place on their scale
  /// (ADR-005, "Rationale").
  ///
  /// [only] holds what the dances about to be written use (see
  /// [_dancesToWrite]), so a level that only a skipped or re-imported row
  /// carries is neither added nor restored.
  Future<Map<String, String>> _commitDifficultyLevels(
    CompendiumArchive archive, {
    required Set<String> only,
    required _DifficultyLevelImportLedger ledger,
    required DateTime now,
  }) async {
    if (archive.difficultyLevels.isEmpty) return const {};
    final repository = _difficultyLevels;
    if (repository == null) {
      throw StateError(
        'difficulty-level repository is required to import a shared archive',
      );
    }
    final byId = <String, ({DifficultyLevel level, bool deleted})>{};
    final byLabel = <String, ({DifficultyLevel level, bool deleted})>{};
    // The highest position there is has none after it; the two then tie.
    int after(int position) => max(position, position + 1);
    var nextPosition = 0;
    for (final item in await repository.listAllWithDeleted()) {
      byId[item.level.id] = item;
      // Two rows can share a normalised label (sync-spec §4.1's carve-out);
      // a live one is preferred.
      final key = _normalizeDifficultyLabel(item.level.label);
      final held = byLabel[key];
      if (held == null || (held.deleted && !item.deleted)) byLabel[key] = item;
      // Deleted levels count too: this import may restore one.
      nextPosition = max(nextPosition, after(item.level.position));
    }

    final idByArchiveId = <String, String>{};
    for (final level in archive.difficultyLevels) {
      if (!only.contains(level.id)) continue;
      final match =
          byId[level.id] ?? byLabel[_normalizeDifficultyLabel(level.label)];
      if (match == null) {
        final added = level.copyWith(position: nextPosition);
        await repository.upsert(added, at: now);
        ledger.insertedIds.add(added.id);
        nextPosition = after(nextPosition);
        idByArchiveId[level.id] = added.id;
        // A later level of the file with the same label uses this one.
        byLabel[_normalizeDifficultyLabel(added.label)] = (
          level: added,
          deleted: false,
        );
        continue;
      }
      final id = match.level.id;
      idByArchiveId[level.id] = id;
      if (match.deleted && !ledger.restoredIds.contains(id)) {
        await repository.restore(id, at: now);
        ledger.restoredIds.add(id);
      }
    }
    return idByArchiveId;
  }

  /// Takes back the levels in [ledger] that no written dance uses ([used]):
  /// those only a row that then failed, or whose level a later row linked to
  /// the same dance replaced, needed. Each leaves the ledger as it
  /// goes, so a failure part-way leaves it naming what is still there.
  Future<void> _dropUnusedDifficultyLevels(
    _DifficultyLevelImportLedger ledger, {
    required Set<String> used,
    required DateTime now,
  }) async {
    final repository = _difficultyLevels;
    if (repository == null) return;
    for (final id in List.of(ledger.insertedIds)) {
      if (used.contains(id) || await repository.isInUse(id)) continue;
      await repository.hardDelete([id]);
      ledger.insertedIds.remove(id);
    }
    for (final id in List.of(ledger.restoredIds)) {
      if (used.contains(id) || await repository.isInUse(id)) continue;
      await repository.delete(id, at: now);
      ledger.restoredIds.remove(id);
    }
  }

  ImportBatchResult _remapDifficultyLevels(
    ImportBatchResult batch,
    Map<String, String> idRemap,
  ) {
    if (idRemap.isEmpty) return batch;
    return ImportBatchResult(
      records: [
        for (final record in batch.records)
          ImportRecordPlan(
            draft: record.draft.copyWith(
              dance: record.draft.dance.copyWith(
                difficultyLevelId:
                    switch (record.draft.dance.difficultyLevelId) {
                      final id? => idRemap[id] ?? id,
                      null => null,
                    },
              ),
            ),
            verdict: record.verdict,
          ),
      ],
      errors: batch.errors,
      dedupeIndex: batch.dedupeIndex,
    );
  }

  String _normalizeDifficultyLabel(String label) =>
      normalizeShareableText(label).trim().toLowerCase();

  Future<void> _undoDifficultyLevels(
    _DifficultyLevelImportLedger ledger, {
    required DateTime at,
  }) async {
    final repository = _difficultyLevels;
    if (repository == null) return;
    for (final id in ledger.insertedIds) {
      if (await repository.isInUse(id)) continue;
      await repository.hardDelete([id]);
    }
    for (final id in ledger.restoredIds) {
      if (await repository.isInUse(id)) continue;
      await repository.delete(id, at: at);
    }
  }

  /// The draft dances of [batch] whose records will write a dance (create,
  /// duplicate, variation or link, as [resolveCommitAction] reads each with
  /// its [resolutions] entry). A re-import writes none of a draft's tags,
  /// fields, citations or level (INTAKE-7), and a skip writes nothing, so
  /// neither needs what its draft names committed.
  Iterable<Dance> _dancesToWrite(
    ImportBatchResult batch,
    Map<int, DedupeResolution> resolutions,
  ) sync* {
    for (var i = 0; i < batch.records.length; i++) {
      final record = batch.records[i];
      final (action, _) = resolveCommitAction(record.verdict, resolutions[i]);
      if (action == CommitAction.skip || action == CommitAction.reimport) {
        continue;
      }
      yield record.draft.dance;
    }
  }

  /// The draft dances [session] wrote from [batch] (created, or replaced by a
  /// link), leaving out what [_dancesToWrite] leaves out and any record that
  /// failed. [ImportPipeline.commit] reports one record per record of [batch],
  /// in order.
  Iterable<Dance> _dancesWritten(
    ImportBatchResult batch,
    ImportSession session,
  ) sync* {
    for (var i = 0; i < session.records.length; i++) {
      if (_wroteDance(session.records[i])) yield batch.records[i].draft.dance;
    }
  }

  /// Whether [record] wrote its draft's tags, fields, citations and level.
  bool _wroteDance(CommittedRecord record) =>
      record.succeeded &&
      record.action != CommitAction.skip &&
      record.action != CommitAction.reimport;

  /// The levels the dances [session] wrote from [batch] end at. Two rows can
  /// link to one dance, which then has the later row's level.
  Set<String> _levelsWritten(ImportBatchResult batch, ImportSession session) {
    final levelIdByDanceId = <String, String?>{};
    for (var i = 0; i < session.records.length; i++) {
      final record = session.records[i];
      final danceId = record.danceId;
      if (danceId == null || !_wroteDance(record)) continue;
      levelIdByDanceId[danceId] =
          batch.records[i].draft.dance.difficultyLevelId;
    }
    return {...levelIdByDanceId.values.nonNulls};
  }

  /// The archive tag, custom-field and source ids [dances] carry.
  ({Set<String> tags, Set<String> fields, Set<String> sources}) _metadataOf(
    Iterable<Dance> dances, {
    List<String> extraTagIds = const [],
  }) {
    final tags = <String>{...extraTagIds};
    final fields = <String>{};
    final sources = <String>{};
    for (final dance in dances) {
      tags.addAll(dance.tagIds);
      fields.addAll([for (final value in dance.customFields) value.fieldId]);
      sources.addAll([
        for (final citation in dance.sourceCitations) citation.sourceId,
      ]);
    }
    return (tags: tags, fields: fields, sources: sources);
  }

  Future<ShareMetadataImportResult?> _commitMetadata(
    CompendiumArchive archive, {
    required DateTime now,
    required String Function() newId,
    ({Set<String> tags, Set<String> fields, Set<String> sources})? only,
  }) {
    final hasMetadata =
        archive.tags.isNotEmpty ||
        archive.publishedSources.isNotEmpty ||
        archive.customFields.isNotEmpty;
    if (!hasMetadata) return Future.value(null);
    final importer = _metadata;
    if (importer == null) {
      throw StateError(
        'metadata repositories are required to import a shared archive',
      );
    }
    return importer.commit(archive, now: now, newId: newId, only: only);
  }

  ImportBatchResult _remapBatch(
    ImportBatchResult batch,
    ShareMetadataImportResult metadata,
  ) {
    return ImportBatchResult(
      records: [
        for (final record in batch.records)
          ImportRecordPlan(
            draft: StructuredDraft(
              dance: _remapDance(record.draft.dance, metadata),
              raw: record.draft.raw,
              quality: record.draft.quality,
              issues: record.draft.issues,
              authorNames: record.draft.authorNames,
              interpreterNames: record.draft.interpreterNames,
              difficultyLevelLabel: record.draft.difficultyLevelLabel,
              difficultyLevelIdIsCanonical:
                  record.draft.difficultyLevelIdIsCanonical,
            ),
            verdict: record.verdict,
          ),
      ],
      errors: batch.errors,
      dedupeIndex: batch.dedupeIndex,
    );
  }

  Dance _remapDance(Dance dance, ShareMetadataImportResult metadata) =>
      dance.copyWith(
        tagIds: [for (final id in dance.tagIds) ?metadata.tagIdByArchiveId[id]],
        sourceCitations: [
          for (final citation in dance.sourceCitations)
            if (metadata.sourceIdByArchiveId[citation.sourceId]
                case final mapped?)
              SourceCitation(
                sourceId: mapped,
                page: citation.page,
                number: citation.number,
              ),
        ],
        customFields: [
          for (final value in dance.customFields)
            if (metadata.fieldIdByArchiveId[value.fieldId] case final mapped?)
              CustomFieldValue(fieldId: mapped, value: value.value),
        ],
      );

  /// Convenience end-to-end import of an [archiveJson] payload: [plan]s the
  /// dances, then automatically resolves any **ambiguous** dedupe verdicts for
  /// this frictionless, non-interactive receive path and [commit]s.
  ///
  /// Unlike the manual review flow (which calls [plan]/[commit] separately and
  /// lets the user adjudicate), a received bundle has no user present, so an
  /// ambiguous incoming dance must never be silently skipped — that is exactly
  /// what left every referencing program slot as a `Dance not imported (…)`
  /// placeholder. Instead, [ImportPipeline.autoResolveAmbiguous] **links** each
  /// ambiguous dance to an existing one on a *confident* match (reusing the
  /// dance the receiver already has) or **duplicates** it as a new dance
  /// otherwise, so the program slot always resolves. Exact `(source,
  /// externalId)` re-imports and brand-new dances are unaffected.
  ///
  /// The receiver cannot resolve the sender's author ids, so incoming author
  /// names are read from the bundle's own [CompendiumArchive.choreographers].
  Future<CompendiumArchiveImportResult> import(
    String archiveJson,
    CompendiumArchive archive, {
    required DateTime now,
    String Function()? newId,
    String Function()? newSlotId,
  }) async {
    final batch = await plan(archiveJson);
    final authorNameById = <String, String>{
      for (final c in archive.choreographers) c.id: c.name,
    };
    final resolutions = await _pipeline.autoResolveAmbiguous(
      batch,
      authorNamesOf: (dance) => [
        for (final id in dance.authorIds)
          if (authorNameById[id] != null) authorNameById[id]!,
      ],
    );
    return commit(
      batch,
      archive,
      now: now,
      newId: newId,
      newSlotId: newSlotId,
      resolutions: resolutions,
    );
  }

  /// Reverts a committed [result]: hard-deletes the **inserted** programs (slots
  /// cascade) — every program a shared-file import persists is a new one —
  /// then removes the **inserted** venues, **before**
  /// delegating to [ImportPipeline.undo] for the dances, authors and
  /// updated-dance rollbacks. Idempotent — a second call is a no-op.
  ///
  /// Venue removal goes through [VenueRepository.hardDelete], the same call the
  /// commit-failure path above makes, because that is where the erasure
  /// retention rule lives (sync-spec §3.1): after a successful import a
  /// surviving user program may have linked to an imported venue, so an
  /// unconditional erase would orphan that program's `venueId`. `hardDelete`
  /// retains a venue **any** surviving program row still names, tombstoned
  /// programs included, and tombstones an already-published one. Inserted
  /// programs are removed first, so a venue referenced solely by this import is
  /// reclaimed. `VenueRepository.delete` is deliberately *not* used: it only
  /// tombstones, and its guard counts live programs only (issue #1328).
  ///
  /// [now] is an optional clock seam for deterministic callers; production
  /// undo timestamps default to the current UTC time.
  Future<void> undo(
    CompendiumArchiveImportResult result, {
    DateTime Function()? now,
  }) async {
    if (result.isUndone) return;
    final undoAt = (now?.call() ?? DateTime.now()).toUtc();
    await _programs.hardDelete(result.insertedProgramIds);
    // Erasing for the same reason the dances/programs above are hard-deleted:
    // a rollback must leave nothing behind to publish. `hardDelete` owns both
    // exceptions to that — a published venue is tombstoned instead, and a venue
    // any surviving program row still names (tombstoned ones included) is left
    // untouched rather than orphaning that reference.
    await _venues.hardDelete(result.insertedVenueIds);
    for (final id in result.restoredVenueIds) {
      try {
        await _venues.delete(id);
      } on StateError {
        // A surviving program may have linked to the restored venue after the
        // import; keep it live rather than orphaning that reference.
      }
    }
    await _pipeline.undo(result.danceSession);
    if (result.metadata != null) {
      await _metadata!.undo(result.metadata!);
    }
    await _undoDifficultyLevels(
      _DifficultyLevelImportLedger()
        ..insertedIds.addAll(result.insertedDifficultyLevelIds)
        ..restoredIds.addAll(result.restoredDifficultyLevelIds),
      at: undoAt,
    );
    result._undone = true;
  }

  /// The `externalId → danceId` map of the records [session] wrote. Records
  /// that were skipped or failed contribute nothing.
  Map<String, String> _danceIdByExternalId(ImportSession session) {
    final committedByExternalId = <String, String>{};
    for (final record in session.records) {
      final danceId = record.danceId;
      final externalId = record.externalId;
      if (!record.succeeded || danceId == null) continue;
      if (externalId == null || externalId.isEmpty) continue;
      // Unique per batch: `ImportPipeline.plan` drops a repeated
      // `(source, externalId)` before it can be committed twice.
      committedByExternalId[externalId] = danceId;
    }
    return committedByExternalId;
  }

  /// Builds the *original*-archive-dance-id → Compendium-dance-id map.
  ///
  /// [GenericJsonAdapter] keys each record's `externalId` with
  /// [GenericJsonAdapter.externalIdFor], so this correlates the archive's
  /// dances (by that same key) with [danceIdByExternalId] — the dances the
  /// commit minted or matched, plus those the caller resolved outside it (see
  /// [commit]) — to recover the association from the archive's *original*
  /// dance id. A dance with no entry contributes nothing, so a slot
  /// referencing it degrades gracefully.
  Map<String, String> _danceIdByOriginalId(
    Map<String, String> danceIdByExternalId,
    CompendiumArchive archive,
  ) {
    final byOriginalId = <String, String>{};
    for (final dance in archive.dances) {
      final key = GenericJsonAdapter.externalIdFor(dance);
      final resolved = danceIdByExternalId[key];
      if (resolved != null) byOriginalId[dance.id] = resolved;
    }
    return byOriginalId;
  }

  /// Rebuilds [src] under the [id] and [createdAt] of the program this commit
  /// already inserted for the same original archive id, keeping every other
  /// field from the later occurrence, so a malformed archive that repeats a
  /// program id yields one program carrying its last-seen content.
  Program _rebuildProgramWithId(
    Program src, {
    required String id,
    required DateTime createdAt,
  }) => Program(
    id: id,
    title: src.title,
    eventDate: src.eventDate,
    venue: src.venue,
    venueId: src.venueId,
    band: src.band,
    caller: src.caller,
    dancerLevel: src.dancerLevel,
    notes: src.notes,
    status: src.status,
    hideAlternates: src.hideAlternates,
    dialectName: src.dialectName,
    payMinorUnits: src.payMinorUnits,
    payCurrency: src.payCurrency,
    startMinute: src.startMinute,
    endMinute: src.endMinute,
    lessonMinute: src.lessonMinute,
    arrivalMinute: src.arrivalMinute,
    slots: src.slots,
    createdAt: createdAt,
    updatedAt: src.updatedAt,
    provenance: src.provenance,
  );

  /// Rebuilds [src] under a freshly-minted [id] so an imported venue is a new
  /// record that never overwrites one the receiver already holds. [Venue.copyWith]
  /// intentionally cannot change the identity, so every field is copied here —
  /// mirroring [_rebuildProgramWithId]. Keep in sync with the [Venue] fields.
  ///
  /// All but the seven address fields: a share file leaves them out, so one an
  /// older build put in a file is not stored (maintainer decision, 2026-12-23,
  /// #3231). The contact people are kept, since a sender includes them only on
  /// purpose (the same decision).
  ///
  /// Stamps import provenance keyed on [src]'s *original* bundle id (`src.id`
  /// before the remap), so re-importing the same bundle next time finds this
  /// venue by exact `(source, externalId)` match rather than minting a
  /// duplicate. [now] is the import timestamp and must be UTC.
  Venue _venueWithId(Venue src, String id, {required DateTime now}) => Venue(
    id: id,
    name: src.name,
    website: src.website,
    sponsor: src.sponsor,
    eventName: src.eventName,
    time: src.time,
    genericSchedule: src.genericSchedule,
    price: src.price,
    notes: src.notes,
    contact1Name: src.contact1Name,
    contact1Phone: src.contact1Phone,
    contact1Email: src.contact1Email,
    contact2Name: src.contact2Name,
    contact2Phone: src.contact2Phone,
    contact2Email: src.contact2Email,
    provenance: Provenance(
      source: ProvenanceSource.json,
      externalId: src.id,
      importedAt: now,
    ),
  );
}
