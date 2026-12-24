import '../model/choreographer.dart';
import '../model/dance.dart';
import '../model/dance_link.dart';
import '../model/difficulty_level.dart';
import '../model/enums.dart';
import '../serialization/archive_codec.dart';
import '../serialization/compendium_archive.dart';
import 'import_error.dart';
import 'raw_record.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';

/// [ImportIssue.code] of the batch warning raised when an archive was written
/// by a newer app version than this one.
const String archiveNewerSchemaCode = 'archive_newer_schema';

/// [ImportIssue.code] of the batch warning raised when some of an archive's
/// dances or programs could not be read and were left out (#3119). Its
/// [ImportIssue.data] holds `count`, the number left out, and nothing taken
/// from the file. In memory only: nothing about it is read from or written to
/// a file.
const String archiveEntriesUnreadableCode = 'archive_entries_unreadable';

/// The entity types an import offers the caller, whose unreadable entries
/// [archiveEntriesUnreadableCode] counts.
const Set<String> _offeredEntityTypes = {'dance', 'program'};

/// A [SourceAdapter] that imports dances from our own canonical
/// [CompendiumArchive] JSON — the generic-JSON format written by
/// `encodeArchive`/`archiveToJson` (`docs/design/imports.md` §"Generic JSON
/// (6.6)"). This is the **inter-user-sharing** import path.
///
/// **Sharing unit: dances.** The import pipeline is per-record (one
/// [DiscoveredRecord] per dance), so this adapter enumerates the archive's
/// dances and imports them one at a time through the standard
/// `discover → fetch → parse → dedupe → commit` flow. Whole-collection and
/// program sharing (plus the app-local layers) are the responsibility of the
/// G.5 backup/restore/merge path (`ArchiveRestorer`) and are deliberately NOT
/// duplicated here.
///
/// Contract notes:
/// - [discover] reads the archive JSON from [ImportRequest.payload] (inline
///   text). It decodes once via [decodeArchive] and emits one record per dance.
///   Enumeration is cheap and tolerant: the codec skips a malformed dance and
///   records it in the read result, so one bad dance never fails the batch.
///   **A payload that is not a decodable archive at all** (invalid JSON, a
///   non-object root, or a missing/empty payload) throws a discover
///   [ImportError] — surfaced as a structured error by the pipeline — because
///   there is no usable import source. A *valid* archive with zero dances is
///   not an error: it yields an empty record list.
/// - [fetch] re-serializes the single dance into a minimal, self-contained
///   single-dance archive so [parse] can work from the [RawRecord] alone,
///   independent of any adapter state [discover] built.
/// - [parse] decodes that minimal archive and returns the single dance as a
///   [StructuredDraft]. Because the generic-JSON format already carries
///   structured figures, parsing never fails on figure content
///   (parse-never-fails); it throws only when the payload is not a valid record
///   of this source (undecodable / zero dances). Codec errors and warnings are
///   surfaced as non-fatal [ImportIssue]s on the draft.
class GenericJsonAdapter implements SourceAdapter, BatchWarningSource {
  GenericJsonAdapter();

  @override
  ProvenanceSource get source => ProvenanceSource.json;

  /// Dances discovered from the most recent [discover] call, keyed by their
  /// archive id, so [fetch] can re-serialize a single dance. [parse] never
  /// consults this — it works from the [RawRecord] alone.
  final Map<String, Dance> _dancesById = {};

  /// Choreographers seen during [discover], keyed by their archive id, so
  /// [fetch] can embed the ones a dance references into its self-contained
  /// single-dance payload. A received bundle credits its dances by author id,
  /// but the receiver cannot resolve the sender's ids — so [parse] turns these
  /// into author *names* on the draft, which the [ImportPipeline] resolves to
  /// (or creates) real [Choreographer] rows at commit. Without this the dance's
  /// `authorIds` would reference choreographer rows that never get created,
  /// failing the `dance_authors` foreign key and dropping the dance (#412).
  final Map<String, Choreographer> _choreographersById = {};

  /// Difficulty definitions seen during [discover], keyed by id so a
  /// per-dance payload remains self-contained for custom-level references.
  final Map<String, DifficultyLevel> _difficultyLevelsById = {};

  /// The archive schema version seen during [discover], echoed onto each
  /// [RawRecord.sourceVersion] and used to re-serialize single-dance archives.
  int _schemaVersion = archiveSchemaVersion;

  List<ImportIssue> _batchWarnings = const [];

  /// File-level warnings from the most recent [discover]: an
  /// `archive_newer_schema` warning when the archive was written by a newer
  /// app version, whose extra fields this version drops, and an
  /// [archiveEntriesUnreadableCode] warning when some of its dances or
  /// programs could not be read (#3119); empty otherwise.
  @override
  List<ImportIssue> get batchWarnings => _batchWarnings;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    // Reset discovery state up front so a failed attempt never leaves stale
    // records fetchable from a prior successful discover on this instance.
    _dancesById.clear();
    _choreographersById.clear();
    _difficultyLevelsById.clear();
    _schemaVersion = archiveSchemaVersion;
    _batchWarnings = const [];

    final payload = request.payload;
    if (payload == null || payload.trim().isEmpty) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.emptyFile,
        message: 'No archive payload provided to import.',
      );
    }

    final result = decodeArchive(payload);
    // A root-level read error means the payload is not a decodable archive at
    // all (invalid JSON or a non-object root); there is nothing to import.
    final rootError = _rootReadError(result);
    if (rootError != null) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.notCompendiumArchive,
        message:
            'Payload is not a decodable Compendium archive: '
            '${rootError.message}',
      );
    }

    _dancesById.addEntries(result.archive.dances.map((d) => MapEntry(d.id, d)));
    _choreographersById.addEntries(
      result.archive.choreographers.map((c) => MapEntry(c.id, c)),
    );
    _difficultyLevelsById.addEntries(
      result.archive.difficultyLevels.map((l) => MapEntry(l.id, l)),
    );
    _schemaVersion = result.archive.schemaVersion;
    final unreadable = unreadableEntryCount(result);
    _batchWarnings = [
      if (_schemaVersion > archiveSchemaVersion)
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: archiveNewerSchemaCode,
          message:
              'archive schemaVersion $_schemaVersion is newer than supported '
              '$archiveSchemaVersion; fields added by the newer version are '
              'left out',
        ),
      if (unreadable > 0)
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: archiveEntriesUnreadableCode,
          message: '$unreadable dance or program entries could not be read',
          data: {'count': unreadable},
        ),
    ];

    return [
      for (final dance in result.archive.dances)
        DiscoveredRecord(
          source: source,
          externalId: externalIdFor(dance),
          label: dance.title,
          locator: {'danceId': dance.id},
        ),
    ];
  }

  /// The `(json, externalId)` key a bundled [dance] is received under.
  ///
  /// A bundle preserves each dance's upstream provenance — where the *sender*
  /// got it — and upstream sources hand out overlapping small integer ids
  /// (ContraDB and The Caller's Box both do), so the bare upstream id made
  /// ContraDB #457 and The Caller's Box #457 one key: inside a bundle the
  /// original-id correlation then pointed a program slot at the wrong dance.
  /// The upstream id is therefore namespaced by its source (`contradb:457`).
  /// An upstream that is itself `json` — the sender received the dance from a
  /// bundle — already carries a key in this space and passes through
  /// unchanged, so a re-shared dance still matches the copy received directly.
  /// A dance with no upstream id is keyed on its archive id.
  ///
  /// [CompendiumArchiveImporter] correlates the archive's original dance ids
  /// with committed records through this same function; the two must agree.
  static String externalIdFor(Dance dance) {
    final provenance = dance.provenance;
    final upstreamId = provenance?.externalId;
    if (provenance == null || upstreamId == null || upstreamId.isEmpty) {
      return dance.id;
    }
    if (provenance.source == ProvenanceSource.json) return upstreamId;
    return '${provenance.source.name}:$upstreamId';
  }

  /// The key [externalIdFor] produced before the source namespace existed —
  /// the bare upstream id — when it differs from the current key; `null`
  /// otherwise. Fed to [RawRecord.priorExternalIds] so a library that received
  /// the dance under the old key re-imports it instead of gaining a duplicate.
  static String? legacyExternalIdFor(Dance dance) {
    final upstreamId = dance.provenance?.externalId;
    if (upstreamId == null || upstreamId.isEmpty) return null;
    return externalIdFor(dance) == upstreamId ? null : upstreamId;
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    final rawDanceId = record.locator['danceId'];
    if (rawDanceId is! String) {
      throw fetchError(
        source,
        'Record locator is missing a valid "danceId"; re-run discover.',
        externalId: record.externalId,
      );
    }
    final dance = _dancesById[rawDanceId];
    if (dance == null) {
      throw fetchError(
        source,
        'Dance "$rawDanceId" is no longer available to fetch; re-run discover.',
        externalId: record.externalId,
      );
    }

    final legacyExternalId = legacyExternalIdFor(dance);
    return RawRecord(
      source: source,
      externalId: record.externalId,
      priorExternalIds: legacyExternalId == null
          ? const []
          : [legacyExternalId],
      sourceVersion: '$_schemaVersion',
      payload: _encodeSingleDance(
        _withRelatedTargetsByExternalId(dance),
        _referencedChoreographers(dance),
        _referencedDifficultyLevels(dance),
        _schemaVersion,
      ),
      contentType: 'application/json',
    );
  }

  /// [dance] with each `relatedDance` link's target, a dance id of the
  /// sender's, rewritten to that dance's [externalIdFor] key when the archive
  /// carries it. That key is what the target is committed and received under,
  /// so [ImportPipeline.commit] can resolve the link to the target's receiver
  /// id, including when the target is a row the user skipped because they
  /// already have it. A target the archive does not carry keeps the sender's
  /// id, which is also its key when it had no upstream provenance.
  Dance _withRelatedTargetsByExternalId(Dance dance) {
    if (!dance.links.any((l) => l.kind == LinkKind.relatedDance)) return dance;
    return dance.copyWith(
      links: [
        for (final link in dance.links)
          if (_dancesById[link.targetDanceId] case final target?)
            DanceLink(
              id: link.id,
              kind: link.kind,
              targetDanceId: externalIdFor(target),
              label: link.label,
              transitive: link.transitive,
            )
          else
            link,
      ],
    );
  }

  /// The choreographers this [dance] credits — the ones whose ids appear in its
  /// `authorIds` or `interpreterIds`, deduped by id, skipping ids that were not present in the
  /// discovered archive (best-effort — an unresolved author id is simply
  /// dropped, never fatal). The single-dance payload carries ONLY these, keeping
  /// it minimal and leaking no unrelated authors. ([parse] recovers names in
  /// `authorIds` order directly from the decoded dance, so the order of this
  /// list — which [encodeArchive] canonicalizes by id anyway — is irrelevant.)
  List<Choreographer> _referencedChoreographers(Dance dance) {
    final referenced = <Choreographer>[];
    final seen = <String>{};
    for (final id in [...dance.authorIds, ...dance.interpreterIds]) {
      if (!seen.add(id)) continue;
      final choreographer = _choreographersById[id];
      if (choreographer != null) referenced.add(choreographer);
    }
    return referenced;
  }

  List<DifficultyLevel> _referencedDifficultyLevels(Dance dance) {
    final id = dance.difficultyLevelId;
    final level = id == null ? null : _difficultyLevelsById[id];
    return level == null ? const [] : [level];
  }

  /// Prefix of the codec's newer-schema warning (`archive_codec.dart`).
  static const String _newerSchemaPrefix = 'archive schemaVersion ';

  static bool _isNewerSchema(RawRecord raw) =>
      (int.tryParse(raw.sourceVersion ?? '') ?? 0) > archiveSchemaVersion;

  @override
  StructuredDraft parse(RawRecord raw) {
    final result = decodeArchive(raw.payload);
    final rootError = _rootReadError(result);
    if (rootError != null) {
      throw parseError(
        source,
        'Payload is not a decodable Compendium archive: ${rootError.message}',
        externalId: raw.externalId,
      );
    }
    final dances = result.archive.dances;
    if (dances.isEmpty) {
      throw parseError(
        source,
        'Payload does not contain a decodable dance.',
        externalId: raw.externalId,
      );
    }
    if (dances.length > 1) {
      throw parseError(
        source,
        'Payload contains ${dances.length} dances; expected exactly one.',
        externalId: raw.externalId,
      );
    }

    final issues = <ImportIssue>[
      for (final e in result.errors)
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'archive_read_error',
          // Full context (entityType/entityId) so a skipped entity is
          // actionable when several are dropped.
          message: e.toString(),
        ),
      for (final w in result.warnings)
        // The newer-version note is raised once for the whole file as a batch
        // warning; repeating it on every dance would bury the real per-row
        // notes.
        if (!(_isNewerSchema(raw) && w.startsWith(_newerSchemaPrefix)))
          ImportIssue(
            severity: ImportIssueSeverity.info,
            code: 'archive_read_warning',
            message: w,
          ),
    ];

    // Recover author display names from the payload's own choreographers (a
    // received bundle credits by author id, but the receiver cannot resolve the
    // sender's ids). Names are emitted in the dance's `authorIds` order, deduped
    // by id, skipping ids with no choreographer and blank/whitespace-only names
    // (the archive is untrusted input; a blank name would throw in the
    // Choreographer model, and parse must never fail a dance). The pipeline
    // resolves each name to an existing row or creates one at commit.
    final dance = dances.single;
    final nameById = {
      for (final c in result.archive.choreographers) c.id: c.name,
    };
    List<String> namesOf(List<String> ids) {
      final names = <String>[];
      final seen = <String>{};
      for (final id in ids) {
        if (!seen.add(id)) continue;
        final name = nameById[id]?.trim();
        if (name != null && name.isNotEmpty) names.add(name);
      }
      return names;
    }

    final authorNames = namesOf(dance.authorIds);
    // Interpreters the same way; the pipeline resolves them as it does authors.
    final interpreterNames = namesOf(dance.interpreterIds);
    DifficultyLevel? difficultyLevel;
    for (final level in result.archive.difficultyLevels) {
      if (level.id == dance.difficultyLevelId) {
        difficultyLevel = level;
        break;
      }
    }

    // The draft carries no provenance — the pipeline attaches it at commit,
    // derived from `raw` (including the externalId that keys exact dedupe).
    return StructuredDraft(
      dance: _asReceived(dance),
      raw: raw,
      issues: issues,
      authorNames: authorNames,
      interpreterNames: interpreterNames,
      difficultyLevelLabel: difficultyLevel?.label,
      difficultyLevelIdIsCanonical: difficultyLevel != null,
    );
  }

  /// How many of [result]'s dances and programs were left out of the decoded
  /// archive: entries that are not objects or could not be read
  /// ([ArchiveError.entrySkipped]), and entries dropped for a value a newer
  /// version wrote ([ArchiveReadResult.droppedEntities], `dance (id)`). A
  /// problem noted on an entry that was still read, such as an unknown level
  /// reference, is not counted.
  static int unreadableEntryCount(ArchiveReadResult result) {
    bool offered(String ref) => _offeredEntityTypes.any(
      (type) => ref == type || ref.startsWith('$type ('),
    );
    return result.errors
            .where(
              (e) =>
                  e.entrySkipped && _offeredEntityTypes.contains(e.entityType),
            )
            .length +
        result.droppedEntities.where(offered).length;
  }

  /// The archive-level read error (the payload is not a decodable archive at
  /// all), or `null` when the root decoded to a JSON object.
  static ArchiveError? _rootReadError(ArchiveReadResult result) {
    for (final e in result.errors) {
      if (e.entityType == 'archive' && e.kind == ArchiveErrorKind.read) {
        return e;
      }
    }
    return null;
  }

  /// Encodes [dance] as a minimal, self-contained single-dance archive so the
  /// payload is fully decodable by [parse] on its own. [choreographers] are the
  /// dance's referenced authors, carried alongside so [parse] can recover their
  /// display names (the pipeline resolves names to ids at commit).
  static String _encodeSingleDance(
    Dance dance,
    List<Choreographer> choreographers,
    List<DifficultyLevel> difficultyLevels,
    int schemaVersion,
  ) => encodeArchive(
    CompendiumArchive(
      schemaVersion: schemaVersion,
      exportedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      dances: [dance],
      choreographers: choreographers,
      difficultyLevels: difficultyLevels,
    ),
    mode: ArchiveSerializationMode.share,
  );

  /// Strips from an imported dance:
  /// - any embedded provenance: the pipeline owns it and re-derives it from the
  ///   [RawRecord] at commit time;
  /// - its star rating: a share file leaves the sender's out, so one an older
  ///   build put in a file is not taken as the receiver's (maintainer decision,
  ///   2026-12-23, #3231).
  static Dance _asReceived(Dance dance) =>
      dance.provenance == null && dance.rating == null
      ? dance
      : dance.copyWith(clearProvenance: true, clearRating: true);
}
