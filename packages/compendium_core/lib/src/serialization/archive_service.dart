import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/difficulty_level.dart';
import '../model/enums.dart';
import '../model/program.dart';
import '../storage/repositories/repositories.dart';
import '../storage/repositories/sync_local_repository.dart';
import '../storage/repositories/venue_repository.dart';
import '../sync/sync_record_kind.dart';
import '../sync/sync_storage.dart';
import 'compendium_archive.dart';

/// Reads the entire core-persisted collection into a [CompendiumArchive] for
/// backup or sharing (`docs/design/imports.md` §"Generic JSON (6.6)").
///
/// This is the export half of the canonical codec: it aggregates every
/// user-content entity (dances, programs, choreographers, published sources,
/// custom-field definitions, tags) via the repositories' `listAll` reads. A full
/// backup also reads the tombstoned tags and their retained dance joins, which
/// `listAll` and a dance's hydrated `tagIds` both hide (archive v7).
/// Serialize the result with `encodeArchive` from `archive_codec.dart`.
class ArchiveExporter {
  ArchiveExporter(this._repos);

  final CompendiumRepositories _repos;

  /// Builds an archive of the current dataset.
  ///
  /// [exportedAt] stamps the envelope (defaults to now, coerced to UTC).
  /// [includeDeleted] carries soft-deleted dances/programs (default `true`) so a
  /// backup is a faithful, restorable snapshot including items still within the
  /// retention window.
  ///
  /// All the reads run inside a single [CompendiumRepositories.db]
  /// transaction so the export sees one consistent snapshot of the dataset —
  /// without it, a write landing between two reads could produce a
  /// cross-entity-inconsistent archive (e.g. a dance referencing a
  /// choreographer removed by a concurrent edit), which then fails its own
  /// restore (issue #615). The restore side is already transactional; this
  /// closes the asymmetry.
  Future<CompendiumArchive> export({
    DateTime? exportedAt,
    bool includeDeleted = true,
  }) async {
    final ts = (exportedAt ?? DateTime.now()).toUtc();
    return _repos.db.transaction(() async {
      final difficultyLevels = await _repos.difficultyLevels.listAll();
      final liveLevelIds = {for (final level in difficultyLevels) level.id};
      return CompendiumArchive(
        // Full backups are vocabulary-aware even when every level has been
        // deleted, so an empty list remains authoritative on restore.
        schemaVersion: archiveSchemaVersionDifficultyLevels,
        exportedAt: ts,
        // A dance in Recently deleted does not hold its level back (the
        // maintainer's trash-policy decision, 2026-10-29), so its level may be
        // a tombstone, which this archive does not carry. It travels without a
        // level rather than as a reference the codec reports as unknown, which
        // would make the whole backup unrestorable. Its custom-field values and
        // credits on tombstoned parents are already absent from the hydrated
        // dance; the level is the one reference read raw.
        dances: [
          for (final dance in await _repos.dances.listAll(
            includeDeleted: includeDeleted,
          ))
            if (dance.isDeleted &&
                dance.difficultyLevelId != null &&
                !liveLevelIds.contains(dance.difficultyLevelId))
              dance.copyWith(clearDifficultyLevel: true)
            else
              dance,
        ],
        programs: await _repos.programs.listAll(includeDeleted: includeDeleted),
        choreographers: await _repos.choreographers.listAll(),
        publishedSources: await _repos.publishedSources.listAll(),
        customFields: await _repos.customFieldDefs.listAll(),
        tags: await _repos.tags.listAll(),
        // A tombstoned tag and its retained dance joins are not reachable
        // through `listAll` or through a dance's hydrated `tagIds`, so a
        // backup that is meant to be faithful reads them here.
        deletedTags: includeDeleted
            ? [
                for (final t
                    in await _repos.tags.listTombstonesWithRetainedJoins())
                  ArchivedDeletedTag(
                    tag: t.tag,
                    deletedAt: t.deletedAt,
                    danceIds: t.danceIds,
                  ),
              ]
            : const [],
        venues: await _repos.venues.listAll(),
        difficultyLevels: difficultyLevels,
      );
    });
  }
}

/// The instant a restore of a backup made at [backupCreatedAt] stamps the
/// records it writes (SYNC-1, sync-spec §6.11): the backup's creation time,
/// clamped to [now] so a backup dated in the future (a fast clock, or a
/// hand-edited file) cannot outrank edits made after the restore, nor be
/// refused by peers as implausibly future-dated (§6.9). `null` means there is
/// no earlier state being put back, and stamps [now].
///
/// [now] defaults to the clock and is open for tests. The result is UTC.
DateTime restoreStampFor(DateTime? backupCreatedAt, {DateTime? now}) {
  final clock = (now ?? DateTime.now()).toUtc();
  if (backupCreatedAt == null) return clock;
  final made = backupCreatedAt.toUtc();
  return made.isAfter(clock) ? clock : made;
}

/// Applies a [CompendiumArchive] to a live dataset — the restore/import half of
/// the canonical codec.
///
/// [RestoreMode.replace] (the backup/restore default) clears the existing
/// collection and reloads it from the archive, so the archive becomes the whole
/// dataset. This is the mode under which the design's round-trip identity
/// property holds. [RestoreMode.merge] layers the archive onto the existing
/// collection by id (insert new, update existing); fuzzy dedupe-driven conflict
/// resolution (link/duplicate/skip via `src/imports/dedupe.dart`) for
/// user-to-user sharing is layered on at ROADMAP G.5.
///
/// Safety contract differs by mode:
/// - [RestoreMode.replace] is **all-or-nothing**. The clear and the reload run
///   in one transaction, and if *any* entity fails to write, the whole
///   transaction is rolled back — including the clear — so the user's existing
///   collection is left intact rather than wiped-then-partially-restored. A
///   replace is the operation users reach for when already in trouble, so a bad
///   archive must never be able to destroy live data (issue #430). Callers are
///   expected to fully decode/validate the archive first and refuse to invoke a
///   replace on an archive that did not decode cleanly.
/// - [RestoreMode.merge] is partial-failure tolerant: a single entity that
///   fails to write is recorded in [ArchiveRestoreResult.errors] and the rest
///   still load — never a stack-trace UX.
class ArchiveRestorer {
  ArchiveRestorer(this._repos);

  final CompendiumRepositories _repos;

  /// Restores [archive] into the live repositories.
  ///
  /// [onProgress], when given, is called with `(done, total)` as entities are
  /// written: first `(0, total)` once the work is counted, then once after each
  /// entity (or retained-join pass) so `done` climbs by one to `total`. It is
  /// advisory (a progress bar): `done` also advances past an entity that failed
  /// or was skipped, and a replace that rolls back still ends at `total`.
  ///
  /// [backupCreatedAt] is when the backup being restored was made. When given,
  /// every record this restore stamps — the kinds whose archived form carries
  /// no timestamps (difficulty levels, published sources, choreographers,
  /// tags, custom-field defs, venues), a tombstoned tag, and the transitions a
  /// merge applies to existing dances and programs — is stamped there instead
  /// of now. Dances and programs carry their own `updatedAt` and keep it
  /// either way. That makes a restore on a syncing device lose, at the next
  /// sync, to anything another device changed after the backup, as a restored
  /// dance already does, instead of overwriting it on every device (SYNC-1;
  /// sync-spec §6.11). A stamp later than now is clamped to now, so a backup
  /// from a fast clock or a hand-edited file cannot outrank this device's
  /// next edit. Omit it to stamp now, as a write that is not a restore of
  /// earlier state (a sample-library seed) should.
  ///
  /// [onRecoverableError] is told of a failure after the restore has
  /// committed that does not undo it: a restored dance whose borrowed figures
  /// could not be upgraded (ADR-010 §4.6), or a failure of the startup
  /// migration run afterwards that it reports rather than throws. Neither is
  /// an [ArchiveError], since the restore itself succeeded.
  Future<ArchiveRestoreResult> restore(
    CompendiumArchive archive, {
    RestoreMode mode = RestoreMode.replace,
    DateTime? backupCreatedAt,
    void Function(int done, int total)? onProgress,
    void Function(Object error, StackTrace stack)? onRecoverableError,
  }) async {
    final errors = <ArchiveError>[];
    final causalAt = restoreStampFor(backupCreatedAt);
    // Distinguishes an intentional abort-to-rollback (replace mode saw a write
    // error) from an unexpected transaction failure, without depending on how
    // the database layer re-surfaces the thrown sentinel.
    var abortedForRollback = false;
    var committed = false;
    // The dances written, for the borrowed-figure upgrade after the commit.
    final restoredDanceIds = <String>{};
    // Those whose same-second choice was waiting before the restore: it
    // clears the review queue, so the upgrade cannot see them there.
    var awaitingChoice = const <String>{};
    try {
      await _repos.db.transaction(() async {
        // Dances can reference each other (relatedDance links), so intra-batch
        // insert order — and even reference cycles — would otherwise trip
        // foreign keys. Deferring FK enforcement to commit time lets us load the
        // batch in a fixed order and only requires the final state to be
        // consistent.
        await _repos.db.customStatement('PRAGMA defer_foreign_keys = ON');
        awaitingChoice = await _repos.dances.idsAwaitingConflictChoice();
        if (mode == RestoreMode.replace) {
          // Validate-by-attempt, then commit-or-rollback: clear and reload in
          // the same transaction, but if the reload recorded any per-entity
          // failure, abort so the clear is rolled back too. This guarantees a
          // replace never leaves the user with wiped data and a half-applied
          // archive — either the whole archive writes, or live data is intact.
          await _clearAll();
          final restoredRecords = await _load(
            archive,
            errors,
            causalAt: causalAt,
            onProgress: onProgress,
          );
          if (errors.isNotEmpty) {
            abortedForRollback = true;
            throw const _RestoreAborted();
          }
          restoredDanceIds.addAll(_danceIdsOf(restoredRecords));
          // The parts kept for a peer's newer build are not cleared with the
          // library: a record restored here is stamped at the backup's
          // creation time, still newer than a peer's copy that has not changed since,
          // so a body without them would win and strip them from the peer. Rows of
          // records the backup lacks are dropped by the next snapshot
          // (sync-spec §3.2, §6.7). A row still due for a record that was in
          // the trash is not exempt: its kept value replaces the backup's at
          // the next open, the cost §6.7 accepts for a trash restore.
          await _repos.syncLocal.clearForRestore(
            restoredRecords: restoredRecords,
            revalidatePending: true,
          );
        } else {
          final restoredRecords = await _load(
            archive,
            errors,
            causalAt: causalAt,
            onProgress: onProgress,
          );
          restoredDanceIds.addAll(_danceIdsOf(restoredRecords));
          await _repos.syncLocal.clearForRestore(
            restoredRecords: restoredRecords,
            revalidatePending: false,
          );
        }
        await _repos.resetNormalisationStateForRestore();
        await CompendiumSyncStorage(
          _repos,
        ).revalidatePendingDeletionsInTransaction(dropMissing: true);
      });
      committed = true;
    } on Exception catch (e) {
      if (!abortedForRollback) {
        // Deferred foreign-key checks and other integrity constraints only fire
        // at commit time, outside the per-entity `_guard`. Convert any such
        // failure into an archive-level structured error so callers always get
        // a result rather than a stack trace. The transaction has rolled back,
        // so (in replace mode) live data is preserved.
        errors.add(
          ArchiveError(
            kind: ArchiveErrorKind.restore,
            entityType: 'archive',
            message: 'archive could not be restored',
            cause: e,
          ),
        );
      }
    }
    if (committed) {
      // The dances were written as the archive holds them, under their own
      // `updatedAt` (`upgradeBorrowedTwins: false` in [_load]), so a borrowed
      // figure a twin maps fully is upgraded now, as an edit that syncs
      // (ADR-010 §4.6). Its stamp is one tick past the dance's own, as every
      // automatic upgrade's is, so anything another device changed in that
      // dance in a later second than the archived body's, before the backup
      // or after, still wins, unless stamped in the same second as the
      // upgrade, when the two tie (sync-spec §6.3 settles the tie only if
      // they are one dance once upgraded). An edit stamped in the archived
      // body's own second would lose to the upgrade, so a dance whose choice
      // between two such versions was waiting when the restore began is left
      // as the archive holds it: the next sync pass that reads the other
      // device's copy asks again if the two still tie. Only this upgrade
      // leaves it out; another that runs before that pass finds nothing
      // queued, and can still settle the tie. The dance is upgraded at its
      // next save, or after a sync pass that applies a dance while no choice
      // waits. Such an edit this device had not been asked about still loses
      // (the maintainer accepted both limits, #3163). A dance the upgrade
      // cannot write keeps the archive's figures, reported to
      // [onRecoverableError], and is upgraded at its next save or after the
      // next sync pass that applies a dance.
      final upgradable = restoredDanceIds.difference(awaitingChoice);
      if (upgradable.isNotEmpty) {
        await _repos.dances.upgradeBorrowedTwinsInStore(
          danceIds: upgradable,
          onDanceFailed: (_, error, stack) =>
              onRecoverableError?.call(error, stack),
        );
      }
      // The reset above deliberately invalidates the previous sweep marker.
      // Run the complete-library pass after the restore transaction commits so
      // direct ArchiveRestorer callers get the same NFC guarantee as backups.
      await _repos.ensureMigrated(onRecoverableError: onRecoverableError);
    }
    return ArchiveRestoreResult(errors: errors);
  }

  /// Writes every archive entity in foreign-key-safe order: the entities a
  /// dance references (published sources, choreographers, tags, custom-field
  /// defs, difficulty levels) first, then dances, then venues, then programs (whose slots
  /// reference dances and whose `venueId` references a venue).
  ///
  /// Choreographers, tags, and custom-field defs are upserted via methods that
  /// perform natural-key adoption: if a local tombstone holds the same UNIQUE
  /// name/key as the incoming entity, the upsert revives that tombstone under
  /// its *existing* id and returns that id rather than the archived one. The
  /// maps built here (`choreoRemap`, `tagRemap`, `fieldRemap`) capture those
  /// remapped ids and [_applyRemap] applies them to each dance before the dance
  /// is inserted, so a dance's `authorIds`, `tagIds`, and `customFieldValue`
  /// field ids all point at the ids that actually exist in the database.
  ///
  /// If an upsert fails (its id never enters the remap map), any dance that
  /// references the failed entity receives the un-remapped archived id. The
  /// blast radius differs by reference kind:
  /// - **`authorIds` / `interpreterIds` / `tagIds`** — `dance_authors`,
  ///   `dance_interpreters` and `dance_tags` carry
  ///   real foreign keys. With `PRAGMA defer_foreign_keys = ON` those checks
  ///   are deferred to commit time, so the dance insert succeeds and `_guard`
  ///   records nothing, but the transaction commit fails and the entire restore
  ///   is rolled back.
  /// - **`customFields` field ids** — validated inside `DanceRepository` at
  ///   write time as "unknown custom field", which surfaces as an Exception,
  ///   caught by `_guard`. Only that dance is recorded as an error; the rest of
  ///   the restore continues (in merge mode) or aborts (in replace mode).
  ///
  /// Both outcomes are correct: a dangling reference is never silently
  /// persisted.
  Future<Set<SyncRecordAddress>> _load(
    CompendiumArchive archive,
    List<ArchiveError> errors, {
    required DateTime causalAt,
    void Function(int done, int total)? onProgress,
  }) async {
    final restoredRecords = <SyncRecordAddress>{};
    // archiveId -> writtenId for the three entity kinds that dance references.
    // An entry is only added on success; a failed upsert leaves no entry.
    final choreoRemap = <String, String>{};
    final tagRemap = <String, String>{};
    final fieldRemap = <String, String>{};

    // Archives before v3 did not carry the vocabulary. Seed only the fixed
    // shipped IDs that are absent so a legacy enum-name dance reference remains
    // restorable without overwriting local labels, order, or tombstones during
    // a merge. A v3 archive is authoritative, including an intentionally empty
    // vocabulary after a replace.
    final seededLevels = <DifficultyLevel>[];
    if (archive.schemaVersion < archiveSchemaVersionDifficultyLevels) {
      final existingLevels = await _repos.difficultyLevels.listAllWithDeleted();
      final existingIds = {for (final row in existingLevels) row.level.id};
      for (final level in DifficultyLevel.shipped) {
        if (!existingIds.contains(level.id)) seededLevels.add(level);
      }
    }
    final levelsToLoad =
        archive.schemaVersion >= archiveSchemaVersionDifficultyLevels
        ? archive.difficultyLevels
        : const <DifficultyLevel>[];

    // One step per `_guard` site below; a tombstoned tag has two (its row, then
    // its retained-join pass, which counts even when skipped).
    final total =
        seededLevels.length +
        levelsToLoad.length +
        archive.publishedSources.length +
        archive.choreographers.length +
        archive.tags.length +
        archive.deletedTags.length * 2 +
        archive.customFields.length +
        archive.dances.length +
        archive.venues.length +
        archive.programs.length;
    var done = 0;
    void step() => onProgress?.call(++done, total);
    onProgress?.call(0, total);

    for (final level in seededLevels) {
      final errorsBefore = errors.length;
      await _guard('difficultyLevel', level.id, errors, () async {
        await _repos.difficultyLevels.upsert(level, at: causalAt);
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((
          kind: SyncRecordKind.difficultyLevel,
          recordId: level.id,
        ));
      }
      step();
    }
    for (final level in levelsToLoad) {
      final errorsBefore = errors.length;
      await _guard('difficultyLevel', level.id, errors, () async {
        await _repos.difficultyLevels.upsert(level, at: causalAt);
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((
          kind: SyncRecordKind.difficultyLevel,
          recordId: level.id,
        ));
      }
      step();
    }
    for (final s in archive.publishedSources) {
      final errorsBefore = errors.length;
      await _guard('publishedSource', s.id, errors, () async {
        // publishedSources.upsert returns Future<void> — it contains no
        // adoptTombstonedNaturalKey calls, so its id can never change. No
        // remap needed; the discard is structural, not an oversight.
        await _repos.publishedSources.upsert(s, at: causalAt);
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((
          kind: SyncRecordKind.publishedSource,
          recordId: s.id,
        ));
      }
      step();
    }
    for (final c in archive.choreographers) {
      final errorsBefore = errors.length;
      await _guard('choreographer', c.id, errors, () async {
        final writtenId = await _repos.choreographers.upsert(c, at: causalAt);
        choreoRemap[c.id] = writtenId;
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((
          kind: SyncRecordKind.choreographer,
          recordId: choreoRemap[c.id] ?? c.id,
        ));
      }
      step();
    }
    for (final t in archive.tags) {
      final errorsBefore = errors.length;
      await _guard('tag', t.id, errors, () async {
        final writtenId = await _repos.tags.upsert(t, at: causalAt);
        tagRemap[t.id] = writtenId;
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((
          kind: SyncRecordKind.tag,
          recordId: tagRemap[t.id] ?? t.id,
        ));
      }
      step();
    }
    // Tombstoned tags (v7). Written after the live tags so a name a live tag
    // holds wins, and before dances so a dance never meets a missing tag.
    final deletedTagIds = <String, String>{};
    for (final d in archive.deletedTags) {
      final errorsBefore = errors.length;
      await _guard('deletedTag', d.tag.id, errors, () async {
        final writtenId = await _repos.tags.restoreArchivedTombstone(
          d.tag,
          at: causalAt,
        );
        if (writtenId != null) deletedTagIds[d.tag.id] = writtenId;
      });
      if (errors.length == errorsBefore && deletedTagIds[d.tag.id] != null) {
        restoredRecords.add((
          kind: SyncRecordKind.tag,
          recordId: deletedTagIds[d.tag.id]!,
        ));
      }
      step();
    }
    for (final f in archive.customFields) {
      final errorsBefore = errors.length;
      await _guard('customField', f.id, errors, () async {
        final writtenId = await _repos.customFieldDefs.upsert(f, at: causalAt);
        fieldRemap[f.id] = writtenId;
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((
          kind: SyncRecordKind.customFieldDef,
          recordId: fieldRemap[f.id] ?? f.id,
        ));
      }
      step();
    }
    for (final d in archive.dances) {
      final errorsBefore = errors.length;
      await _guard('dance', d.id, errors, () async {
        final existingDeleted = await _repos.dances.isDeletedById(d.id);
        final wasTombstoned = existingDeleted == true && d.deletedAt == null;
        final wasLive = existingDeleted == false && d.deletedAt != null;
        final existing = wasTombstoned || wasLive
            ? await _repos.dances.getById(d.id, includeDeleted: true)
            : null;
        if (wasTombstoned) {
          // The archive's own dance overwrites this row next, so the
          // references the tombstone holds must not be revived with it.
          await _repos.dances.restore(
            d.id,
            at: causalAt,
            clearPending: false,
            reviveReferences: false,
          );
        }
        Future<void> compensate() async {
          if (existing != null) {
            // Put back as it was, under its own stamp: no upgrade.
            await _repos.dances.create(existing, upgradeBorrowedTwins: false);
            if (wasTombstoned) {
              await _repos.dances.softDelete(d.id, at: causalAt);
            }
          }
        }

        try {
          final restoredDance = _repairRestoredLegacyFigures(
            _applyRemap(d, choreoRemap, tagRemap, fieldRemap),
          );
          // As the archive holds it, under the archive's `updatedAt`: an
          // upgrade here would change the body under that old stamp
          // (sync-spec §6.5, I1). [restore] upgrades after the commit.
          await _repos.dances.create(
            wasLive
                ? restoredDance.copyWith(clearDeletedAt: true)
                : restoredDance,
            upgradeBorrowedTwins: false,
          );
          if (wasLive) {
            await _repos.dances.softDelete(d.id, at: causalAt);
          }
        } on ArgumentError {
          // Malformed content is an Error, but it still needs to undo a
          // tombstone revival before _guard records the restore failure.
          await compensate();
          rethrow;
        } on Exception {
          await compensate();
          rethrow;
        }
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((kind: SyncRecordKind.dance, recordId: d.id));
      }
      step();
    }
    // Retained joins to the tombstoned tags, now that the dances exist. A tag
    // that was skipped (a live tag holds its id or name) gets none.
    for (final d in archive.deletedTags) {
      final tagId = deletedTagIds[d.tag.id];
      if (tagId != null && d.danceIds.isNotEmpty) {
        await _guard('deletedTag', d.tag.id, errors, () async {
          await _repos.tags.restoreRetainedJoins(tagId, d.danceIds);
        });
      }
      step();
    }
    // Venues before programs: a program's `venueId` soft-references a venue, so
    // the referenced record must land first for the link to resolve.
    for (final v in archive.venues) {
      final errorsBefore = errors.length;
      await _guard('venue', v.id, errors, () async {
        await _repos.venues.upsert(v, at: causalAt);
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((kind: SyncRecordKind.venue, recordId: v.id));
      }
      step();
    }
    // Load the set of known venue ids **once** for the whole programs phase:
    // both the dangling-ref resolve-or-null below and the repository's
    // write-time integrity guard validate against this single snapshot, so
    // restoring N venue-linked programs issues one venue query instead of 2·N
    // (a per-program existence read here plus another inside each write).
    // Sound because restore only inserts venues (above) and never deletes one
    // mid-batch, so the snapshot cannot go stale under us.
    final knownVenueIds = await _repos.venues.listAllIds();
    for (final p in archive.programs) {
      final errorsBefore = errors.length;
      await _guard('program', p.id, errors, () async {
        final existingDeleted = await _repos.programs.isDeletedById(p.id);
        final wasTombstoned = existingDeleted == true && p.deletedAt == null;
        final wasLive = existingDeleted == false && p.deletedAt != null;
        final existing = wasTombstoned || wasLive
            ? await _repos.programs.getById(p.id, includeDeleted: true)
            : null;
        if (wasTombstoned) {
          // As for dances above: the archive's program overwrites this row,
          // so the venue the tombstone names must not be revived with it.
          await _repos.programs.restore(
            p.id,
            at: causalAt,
            clearPending: false,
            reviveReferences: false,
          );
        }
        Future<void> compensate() async {
          if (existing != null) {
            await _repos.programs.create(existing);
            if (wasTombstoned) {
              await _repos.programs.softDelete(p.id, at: causalAt);
            }
          }
        }

        try {
          await _repos.programs.create(
            wasLive
                ? _withResolvedVenue(
                    p.copyWith(clearDeletedAt: true),
                    knownVenueIds,
                  )
                : _withResolvedVenue(p, knownVenueIds),
            knownVenueIds: knownVenueIds,
          );
          if (wasLive) {
            await _repos.programs.softDelete(p.id, at: causalAt);
          }
        } on ArgumentError {
          // Malformed content is an Error, but it still needs to undo a
          // tombstone revival before _guard records the restore failure.
          await compensate();
          rethrow;
        } on Exception {
          await compensate();
          rethrow;
        }
      });
      if (errors.length == errorsBefore) {
        restoredRecords.add((kind: SyncRecordKind.program, recordId: p.id));
      }
      step();
    }
    return restoredRecords;
  }

  /// Applies the same conservative legacy repairs used by the startup sweeps
  /// to incoming dances before their derived rows are created. A restored
  /// backup may arrive after the one-time completion markers were set.
  ///
  /// Every dance has a star promenade's center moved from the note an older
  /// build wrote into its params (taxonomy v41, #2789), as the startup pass
  /// guarded by `starPromenadeCenterNoteMigrationDoneKey` does, since that
  /// pass is not scoped to a source either, and an ECD turn single's end
  /// facing moved from its note likewise (ECD v2, #2861,
  /// `ecdTurnSingleFacingNoteMigrationDoneKey`). Every `ecd_set` that does not
  /// state `bothSides` has it written as true (ECD taxonomy v2, #2850), as
  /// the pass guarded by `ecdSetBothSidesBackfillDoneKey` does. A CallersBox
  /// dance also has its roll away repaired: the roller assignment (#1192) and
  /// the stay put read since taxonomy v41 (#2736).
  Dance _repairRestoredLegacyFigures(Dance dance) {
    final migrated = _repos.dances.backfillEcdSetBothSidesPublic(
      _repos.dances.migrateEcdTurnSingleFacingNotesPublic(
        _repos.dances.migrateStarPromenadeCenterNotesPublic(dance),
      ),
    );
    if (migrated.provenance?.source != ProvenanceSource.callersbox) {
      return migrated;
    }
    final dances = _repos.dances;
    return dances.repairCallersBoxStayPutRollAwayPublic(
      dances.repairLegacyCallersBoxRollAwayPublic(migrated),
    );
  }

  /// Remaps a dance's entity references from archived ids to the ids that were
  /// actually written by the upserts.
  ///
  /// When natural-key adoption occurs (a tombstoned choreographer/tag/field def
  /// already holds the incoming entity's UNIQUE name/key), the upsert revives
  /// the tombstoned row under its existing id and returns that id. The archived
  /// id referenced by the dance would then dangle. This method substitutes the
  /// written id wherever the archived id appears, for all three reference kinds:
  /// [Dance.authorIds] and [Dance.interpreterIds], [Dance.tagIds], and
  /// [Dance.customFields] field ids.
  ///
  /// A reference whose archived id is absent from the map (because its upsert
  /// failed and was recorded by [_guard]) is left as-is; the subsequent
  /// [DanceRepository.create] call will surface the dangling reference as its
  /// own [_guard]-caught error.
  Dance _applyRemap(
    Dance d,
    Map<String, String> choreoRemap,
    Map<String, String> tagRemap,
    Map<String, String> fieldRemap,
  ) {
    if (choreoRemap.isEmpty && tagRemap.isEmpty && fieldRemap.isEmpty) return d;
    return d.copyWith(
      authorIds: d.authorIds.map((id) => choreoRemap[id] ?? id).toList(),
      interpreterIds: d.interpreterIds
          .map((id) => choreoRemap[id] ?? id)
          .toList(),
      tagIds: d.tagIds.map((id) => tagRemap[id] ?? id).toList(),
      customFields: d.customFields
          .map(
            (v) => CustomFieldValue(
              fieldId: fieldRemap[v.fieldId] ?? v.fieldId,
              value: v.value,
            ),
          )
          .toList(),
    );
  }

  /// Guards against a **dangling** `venueId` from an untrusted bundle: if the
  /// program references a venue absent from [knownVenueIds] (the venues present
  /// after the archive's own venues were loaded, plus any pre-existing ones),
  /// the link is cleared before the program is written. `venueId` is a soft
  /// reference (no DB foreign key), so a dangling value would not fail at
  /// commit — but leaving one silently in place is exactly what the
  /// OWASP-aligned import contract forbids, so it is nulled rather than
  /// persisted as an unresolvable reference. A resolvable (or already-null)
  /// `venueId` is left untouched.
  Program _withResolvedVenue(Program p, LiveVenueIds knownVenueIds) {
    final venueId = p.venueId;
    if (venueId == null) return p;
    return knownVenueIds.contains(venueId) ? p : p.copyWith(clearVenueId: true);
  }

  /// Removes every user-content row (and its derived indexes) so a
  /// [RestoreMode.replace] loads into a clean database. Deletes join/derived
  /// tables before their parents to respect foreign keys, and clears the
  /// non-FK-linked FTS5 virtual tables explicitly.
  ///
  /// Published-collection import history goes too: the archive does not carry
  /// it, it has no foreign key to cascade through, and left in place it kept
  /// the catalog claiming "Imported v3" over a dataset that no longer held the
  /// collection.
  Future<void> _clearAll() async {
    final db = _repos.db;
    for (final table in const ['dance_fts', 'dance_substring_fts']) {
      await db.customStatement('DELETE FROM $table');
    }
    await db.delete(db.danceFigures).go();
    await db.delete(db.danceAuthors).go();
    await db.delete(db.danceInterpreters).go();
    await db.delete(db.danceTags).go();
    await db.delete(db.danceLinks).go();
    await db.delete(db.danceSources).go();
    await db.delete(db.customFieldValues).go();
    await db.delete(db.provenance).go();
    await db.delete(db.programSlots).go();
    await db.delete(db.dances).go();
    await db.delete(db.difficultyLevels).go();
    await db.delete(db.programs).go();
    await db.delete(db.customFieldDefs).go();
    await db.delete(db.tags).go();
    await db.delete(db.choreographers).go();
    await db.delete(db.publishedSources).go();
    await db.delete(db.venues).go();
    await db.delete(db.collectionImportEvents).go();
  }

  Future<void> _guard(
    String entityType,
    String entityId,
    List<ArchiveError> errors,
    Future<void> Function() op,
  ) async {
    try {
      try {
        await op();
      } on ArgumentError catch (e) {
        throw ArchiveContentValidationException(e);
      }
    } on ArchiveContentValidationException catch (e) {
      errors.add(
        ArchiveError(
          kind: ArchiveErrorKind.restore,
          entityType: entityType,
          entityId: entityId,
          message: 'could not be restored',
          cause: e.cause,
        ),
      );
    } on Exception catch (e) {
      // Other Exceptions are expected per-entity failures. Keep the
      // user-facing message stable (no engine-specific SQL leaking in); the raw
      // exception is preserved in `cause` for diagnostics. Unrelated Dart
      // Errors still surface.
      errors.add(
        ArchiveError(
          kind: ArchiveErrorKind.restore,
          entityType: entityType,
          entityId: entityId,
          message: 'could not be restored',
          cause: e,
        ),
      );
    }
  }
}

/// Internal signal used to roll back a [RestoreMode.replace] transaction when
/// the reload recorded a per-entity failure. It carries no data — the failures
/// are already collected in the caller's `errors` list — and only exists to
/// abort the transaction so the preceding `_clearAll()` is undone.
class _RestoreAborted implements Exception {
  const _RestoreAborted();
}

Iterable<String> _danceIdsOf(Set<SyncRecordAddress> records) => [
  for (final record in records)
    if (record.kind == SyncRecordKind.dance) record.recordId,
];
