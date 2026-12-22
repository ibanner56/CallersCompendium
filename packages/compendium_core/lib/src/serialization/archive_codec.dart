import 'dart:convert';

import '../model/choreographer.dart';
import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/difficulty_level.dart';
import '../model/dance_link.dart';
import '../model/enums.dart';
import '../model/event_rule.dart' show normalizeEventRuleIds;
import '../model/figure.dart';
import '../model/figure_source.dart';
import '../model/tunes_source.dart';
import '../model/formation.dart';
import '../sync/canonical_json.dart';
import '../model/partial_date.dart';
import '../model/program.dart';
import '../model/provenance.dart';
import '../model/published_source.dart';
import '../model/source_citation.dart';
import '../model/tag.dart';
import '../model/venue.dart';
import '../util/argb.dart';
import '../util/text_sanitizer.dart';
import 'archive_entity_codec.dart';
import 'archive_user_figures.dart';
import 'compendium_archive.dart';
import 'figure_codec.dart';
import '../taxonomy/user_figure_use.dart';

/// Canonical JSON (de)serialization for a [CompendiumArchive] — the versioned
/// backup/exchange format (`docs/design/imports.md` §"Generic JSON (6.6)").
/// [ArchiveSerializationMode.share] is the inter-user/public exchange boundary;
/// [ArchiveSerializationMode.backup] is the owner's full-fidelity snapshot.
///
/// [encodeArchive] produces a deterministic string: entities are ordered by id
/// and keys are emitted in a stable order, so the design's round-trip identity
/// property holds — `encodeArchive(decodeArchive(s).archive) == s` for any
/// string `s` this encoder produced.
///
/// [decodeArchive] is forward-compatible: unknown keys are ignored (files
/// written by newer app versions still load), a missing `schemaVersion` is
/// treated as the current version, and a newer `schemaVersion` is read on a
/// best-effort basis with a warning rather than an error. Recoverable problems
/// never throw: a malformed entity is skipped and recorded as an
/// [ArchiveError] while the rest of the archive still loads. Content-validation
/// [ArgumentError]s are normalized at the per-entity boundary; unrelated Dart
/// [Error]s still surface.

// ---------------------------------------------------------------------------
// Encoding
// ---------------------------------------------------------------------------

/// Selects the egress contract for a serialized archive.
///
/// [share] is the default inter-user/public export mode and omits
/// non-shareable custom fields and their values. [backup] is the owner's
/// full-fidelity snapshot mode and preserves those fields, values, and their
/// sharing flags.
enum ArchiveSerializationMode { share, backup }

/// Whether [field] and its values leave the device in [mode]: always in a
/// backup, and in a share only when the field's **Include in sharing** is on
/// ([CustomFieldDef.shareable], #780).
///
/// The one rule for custom fields in every export: the archive encoder and the
/// dances CSV (#2332) both ask it, so they cannot keep two lists.
bool customFieldLeavesIn(CustomFieldDef field, ArchiveSerializationMode mode) =>
    mode == ArchiveSerializationMode.backup || field.shareable;

/// Serializes [archive] to a canonical JSON string using [mode].
String encodeArchive(
  CompendiumArchive archive, {
  ArchiveSerializationMode mode = ArchiveSerializationMode.share,
}) => jsonEncode(archiveToJson(archive, mode: mode));

/// The canonical JSON object for [archive] (unordered entities sorted by ID;
/// difficulty levels retain their configured order).
///
/// In [ArchiveSerializationMode.share], fields where
/// [CustomFieldDef.shareable] is `false` are excluded from the encoded output:
/// neither the field definition nor any dance's value for that field is
/// emitted (#780). [ArchiveSerializationMode.backup] preserves every
/// definition and value, including each definition's sharing flag.
Map<String, Object?> archiveToJson(
  CompendiumArchive archive, {
  ArchiveSerializationMode mode = ArchiveSerializationMode.share,
}) {
  // Compute the set of field IDs excluded from sharing once, then reference it
  // for both the field-def list and each dance's value list.
  final excludedFieldIds = {
    for (final f in archive.customFields)
      if (!customFieldLeavesIn(f, mode)) f.id,
  };
  // Share mode never writes `deletedTags`, and backup mode never writes
  // `userFigures`, so neither raises the stamp in the mode that omits it.
  final requiredVersion = requiredSchemaVersion(
    archive,
    includeDeletedTags: mode == ArchiveSerializationMode.backup,
    includeUserFigures: mode == ArchiveSerializationMode.share,
  );
  return {
    // Stamp at least the version the content requires so an older reader warns
    // rather than silently dropping fields, while honoring an explicitly
    // higher requested version.
    'schemaVersion': archive.schemaVersion > requiredVersion
        ? archive.schemaVersion
        : requiredVersion,
    'exportedAt': archiveIso(archive.exportedAt),
    'choreographers': [
      for (final c in _sortedById(archive.choreographers, (c) => c.id))
        archiveChoreographerToJson(c),
    ],
    'publishedSources': [
      for (final s in _sortedById(archive.publishedSources, (s) => s.id))
        archivePublishedSourceToJson(s),
    ],
    'tags': [
      for (final t in _sortedById(archive.tags, (t) => t.id))
        archiveTagToJson(t),
    ],
    // Tombstoned tags and their retained dance joins are a full-backup concern
    // only: a shared archive must not reveal what the owner deleted.
    if (mode == ArchiveSerializationMode.backup &&
        archive.deletedTags.isNotEmpty)
      'deletedTags': [
        for (final d in _sortedById(archive.deletedTags, (d) => d.tag.id))
          {
            ...archiveTagToJson(d.tag),
            'deletedAt': archiveIso(d.deletedAt),
            'danceIds': [...d.danceIds]..sort(),
          },
      ],
    // Difficulty levels are an ordered vocabulary, not an unordered entity
    // collection: position (and then id from repository reads) defines display
    // order, so preserve the caller's supplied sequence.
    if (archive.difficultyLevels.isNotEmpty)
      'difficultyLevels': [
        for (final level in archive.difficultyLevels)
          archiveDifficultyLevelToJson(level),
      ],
    'customFields': [
      for (final f in _sortedById(archive.customFields, (f) => f.id))
        if (customFieldLeavesIn(f, mode))
          archiveCustomFieldDefToJson(
            f,
            includeShareable: mode == ArchiveSerializationMode.backup,
          ),
    ],
    'dances': [
      for (final d in _sortedById(archive.dances, (d) => d.id))
        archiveDanceToJson(d, excludedFieldIds),
    ],
    'programs': [
      for (final p in _sortedById(archive.programs, (p) => p.id))
        archiveProgramToJson(p),
    ],
    // Omit the `venues` array entirely when empty so archives produced before
    // the venue entity (and any that simply have no venues) stay byte-identical
    // to the pre-v14 format and older readers are unaffected.
    if (archive.venues.isNotEmpty)
      'venues': [
        for (final v in _sortedById(archive.venues, (v) => v.id))
          archiveVenueToJson(v),
      ],
    // The user's own new figures the dances use (#1023): shared so the
    // receiver can add them. A backup carries the whole glossary in its own
    // section, so this is share mode only. Omitted when empty; when written,
    // it stamps `archiveSchemaVersionUserFigures`.
    if (mode == ArchiveSerializationMode.share &&
        archive.userFigures.isNotEmpty)
      'userFigures': [
        for (final f in _sortedById(archive.userFigures, (f) => f.id))
          archiveUserFigureToJson(f),
      ],
  };
}

List<T> _sortedById<T>(List<T> items, String Function(T) id) =>
    [...items]..sort((a, b) => id(a).compareTo(id(b)));

// ---------------------------------------------------------------------------
// Decoding
// ---------------------------------------------------------------------------

/// Decodes a canonical archive JSON string. Never throws for recoverable
/// problems: an unreadable root or malformed entity is reported in the result's
/// [ArchiveReadResult.errors] and the rest still loads.
ArchiveReadResult decodeArchive(String json) {
  final Object? root;
  try {
    root = jsonDecode(json);
  } on FormatException catch (e) {
    return ArchiveReadResult(
      archive: CompendiumArchive(exportedAt: _epoch),
      errors: [
        ArchiveError(
          kind: ArchiveErrorKind.read,
          entityType: 'archive',
          message: 'not valid JSON: ${e.message}',
          cause: e,
        ),
      ],
    );
  }
  if (root is! Map) {
    return ArchiveReadResult(
      archive: CompendiumArchive(exportedAt: _epoch),
      errors: const [
        ArchiveError(
          kind: ArchiveErrorKind.read,
          entityType: 'archive',
          message: 'root must be a JSON object',
        ),
      ],
    );
  }
  return archiveFromJson(root.cast<String, Object?>());
}

/// Decodes an already-parsed archive object. See [decodeArchive].
ArchiveReadResult archiveFromJson(Map<String, Object?> root) {
  final errors = <ArchiveError>[];
  final warnings = <String>[];
  // Entities skipped because of an unknown enum value (forward-compat). Tracked
  // separately from warnings so the "archive is incomplete" signal survives to
  // the replace gate and can't be lost among benign notes (issue #430).
  final dropped = <String>[];

  var schemaVersion = archiveSchemaVersion;
  final rawVersion = root['schemaVersion'];
  if (rawVersion is int) {
    schemaVersion = rawVersion;
    if (rawVersion > archiveSchemaVersion) {
      warnings.add(
        'archive schemaVersion $rawVersion is newer than supported '
        '$archiveSchemaVersion; reading known fields only',
      );
    }
  } else if (rawVersion != null) {
    warnings.add(
      'ignoring non-integer schemaVersion; assuming '
      '$archiveSchemaVersion',
    );
  }

  DateTime exportedAt = _epoch;
  final rawExportedAt = root['exportedAt'];
  if (rawExportedAt is String) {
    final parsed = DateTime.tryParse(rawExportedAt);
    if (parsed != null) {
      exportedAt = parsed.toUtc();
    } else {
      warnings.add('ignoring unparseable exportedAt "$rawExportedAt"');
    }
  } else if (rawExportedAt != null) {
    warnings.add('ignoring non-string exportedAt');
  }

  final choreographers = _decodeList(
    root['choreographers'],
    'choreographer',
    _choreographerFromJson,
    errors,
    warnings,
    dropped,
  );
  final publishedSources = _decodeList(
    root['publishedSources'],
    'publishedSource',
    _publishedSourceFromJson,
    errors,
    warnings,
    dropped,
  );
  final tags = _decodeList(
    root['tags'],
    'tag',
    _tagFromJson,
    errors,
    warnings,
    dropped,
  );
  final deletedTags = _decodeList(
    root['deletedTags'],
    'deletedTag',
    (m) => ArchivedDeletedTag(
      tag: _tagFromJson(m),
      deletedAt: _dt(m, 'deletedAt'),
      danceIds: _stringList(m, 'danceIds'),
    ),
    errors,
    warnings,
    dropped,
  );
  final customFields = _decodeList(
    root['customFields'],
    'customField',
    _customFieldDefFromJson,
    errors,
    warnings,
    dropped,
  );
  final decodedDifficultyLevels = _withoutDuplicateDifficultyLevels(
    _decodeList(
      root['difficultyLevels'],
      'difficultyLevel',
      _difficultyLevelFromJson,
      errors,
      warnings,
      dropped,
    ),
    errors,
  );
  final dances = _decodeList(
    root['dances'],
    'dance',
    _danceFromJson,
    errors,
    warnings,
    dropped,
  );
  // Keep choice custom-field VALUES in sync with the soft-clamped choice
  // OPTIONS (OWASP): a def's oversized options are truncated on import
  // (`_clampChoices`), so a dance value that matched the original long option
  // must be clamped the same way — otherwise it would no longer be one of the
  // field's options and `encodeCustomFieldValue` would reject the dance on
  // restore (silent data loss). Clamping is deterministic, so a value clamped
  // identically to its option stays valid.
  final clampedDances = _clampDanceChoiceValues(dances, customFields);
  final decodedDifficultyLevelIds = {
    for (final level in decodedDifficultyLevels) level.id,
  };
  final difficultyLevels = <DifficultyLevel>[
    ...decodedDifficultyLevels,
    if (schemaVersion < archiveSchemaVersionDifficultyLevels)
      for (final level in DifficultyLevel.shipped)
        if (decodedDifficultyLevelIds.add(level.id) &&
            clampedDances.any((dance) => dance.difficultyLevelId == level.id))
          level,
  ];
  final knownDifficultyLevelIds = <String>{
    if (schemaVersion < archiveSchemaVersionDifficultyLevels)
      ...DifficultyLevel.shippedIds,
    for (final level in difficultyLevels) level.id,
  };
  _reportUnknownDifficultyLevelReferences(
    clampedDances,
    knownDifficultyLevelIds,
    errors,
  );
  final programs = _decodeList(
    root['programs'],
    'program',
    _programFromJson,
    errors,
    warnings,
    dropped,
  );
  // Tolerate a missing/absent `venues` array (older bundles predate the venue
  // entity): `_decodeList` returns an empty list for a null field and records
  // a structured error for a present-but-malformed one, never throwing.
  final venues = _decodeList(
    root['venues'],
    'venue',
    _venueFromJson,
    errors,
    warnings,
    dropped,
  );

  // Never an error: a figure that can't be read leaves its uses as the lines
  // they carry, so the dances still import.
  final userFigures = decodeArchiveUserFigures(
    root['userFigures'],
    warnings,
    usedIds: userFigureIdsUsedBy([
      for (final dance in clampedDances)
        if (dance.figuresSource case DecodedFigures(:final figures)) ...figures,
    ]),
  );

  return ArchiveReadResult(
    archive: CompendiumArchive(
      schemaVersion: schemaVersion,
      exportedAt: exportedAt,
      dances: clampedDances,
      programs: programs,
      choreographers: choreographers,
      publishedSources: publishedSources,
      customFields: customFields,
      tags: tags,
      venues: venues,
      difficultyLevels: difficultyLevels,
      deletedTags: deletedTags,
      userFigures: userFigures,
    ),
    errors: errors,
    warnings: warnings,
    droppedEntities: dropped,
  );
}

DifficultyLevel _difficultyLevelFromJson(Map<String, Object?> m) {
  final id = _str(m, 'id');
  if (id.trim().isEmpty) {
    throw const FormatException('difficulty level "id" must be non-empty');
  }
  final label = _str(m, 'label');
  if (label.trim().isEmpty) {
    throw const FormatException('difficulty level "label" must be non-empty');
  }
  final position = _int(m, 'position');
  if (position < 0) {
    throw const FormatException(
      'difficulty level "position" must not be negative',
    );
  }
  return DifficultyLevel(id: id, label: label, position: position);
}

List<DifficultyLevel> _withoutDuplicateDifficultyLevels(
  List<DifficultyLevel> levels,
  List<ArchiveError> errors,
) {
  final seen = <String>{};
  final unique = <DifficultyLevel>[];
  for (final level in levels) {
    if (seen.add(level.id)) {
      unique.add(level);
      continue;
    }
    errors.add(
      ArchiveError(
        kind: ArchiveErrorKind.read,
        entityType: 'difficultyLevel',
        entityId: level.id,
        message: 'duplicate id; later entry skipped',
      ),
    );
  }
  return unique;
}

void _reportUnknownDifficultyLevelReferences(
  List<Dance> dances,
  Set<String> knownLevelIds,
  List<ArchiveError> errors,
) {
  for (final dance in dances) {
    final levelId = dance.difficultyLevelId;
    if (levelId == null || knownLevelIds.contains(levelId)) continue;
    errors.add(
      ArchiveError(
        kind: ArchiveErrorKind.read,
        entityType: 'dance',
        entityId: dance.id,
        message: 'references unknown difficulty level "$levelId"',
      ),
    );
  }
}

/// Soft-clamps each dance's `choice` custom-field values to
/// [kMaxCustomFieldChoiceLength], matching how [_clampChoices] truncated the
/// corresponding field options, so an imported value stays a member of its
/// field's (clamped) option set. Only `choice`-typed fields are touched; other
/// value types are validated by shape, not against an option list, so they need
/// no clamping here. Returns the input list unchanged when nothing needs it.
List<Dance> _clampDanceChoiceValues(
  List<Dance> dances,
  List<CustomFieldDef> defs,
) {
  final choiceFieldIds = {
    for (final d in defs)
      if (d.type == CustomFieldType.choice) d.id,
  };
  if (choiceFieldIds.isEmpty) return dances;

  bool needsClamp(CustomFieldValue v) =>
      choiceFieldIds.contains(v.fieldId) &&
      v.value is String &&
      (v.value as String).length > kMaxCustomFieldChoiceLength;

  // Nothing to do when no choice value actually exceeds the bound — return the
  // input list unchanged (no allocation), matching this function's contract.
  if (!dances.any((d) => d.customFields.any(needsClamp))) return dances;

  return [
    for (final dance in dances)
      if (dance.customFields.any(needsClamp))
        dance.copyWith(
          customFields: [
            for (final v in dance.customFields)
              if (needsClamp(v))
                CustomFieldValue(
                  fieldId: v.fieldId,
                  value: (v.value as String).substring(
                    0,
                    kMaxCustomFieldChoiceLength,
                  ),
                )
              else
                v,
          ],
        )
      else
        dance,
  ];
}

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

/// Decodes a JSON list field into models, skipping (and recording) any entry
/// that is not an object or fails to decode. A missing/non-list field yields an
/// empty list.
///
/// Two skip kinds, deliberately distinguished:
/// - an entry with an **unknown enum value** (a field written by a newer app
///   version) is skipped and recorded in both [warnings] (human-readable) and
///   [droppedEntities] (the structural "archive is incomplete" signal the
///   replace gate consumes) — it is forward-compat, not corruption, so it must
///   never escalate to an error, but it must also never be silently lost;
/// - any other decode failure is recorded in [errors].
List<T> _decodeList<T>(
  Object? raw,
  String entityType,
  T Function(Map<String, Object?>) decode,
  List<ArchiveError> errors,
  List<String> warnings,
  List<String> droppedEntities,
) {
  if (raw == null) return const [];
  if (raw is! List) {
    errors.add(
      ArchiveError(
        kind: ArchiveErrorKind.read,
        entityType: entityType,
        message: 'expected a JSON array; ignoring',
      ),
    );
    return const [];
  }
  final result = <T>[];
  for (final entry in raw) {
    if (entry is! Map) {
      errors.add(
        ArchiveError(
          kind: ArchiveErrorKind.read,
          entityType: entityType,
          message: 'entry is not a JSON object; skipped',
          entrySkipped: true,
        ),
      );
      continue;
    }
    final map = entry.cast<String, Object?>();
    try {
      try {
        result.add(decode(map));
      } on ArgumentError catch (e) {
        throw ArchiveContentValidationException(e);
      }
    } on _UnknownEnumValueException catch (e) {
      // Forward-compatible skip: a newer app version wrote an enum value this
      // build doesn't recognize. Drop just this entity rather than recording an
      // error — a replace restore treats decode errors as fatal (to protect
      // live data), and a merely newer file must not trip that. The rest of the
      // archive still loads. Record it in BOTH warnings (for display) and
      // droppedEntities (so the replace gate knows the archive is incomplete
      // and refuses to wipe live data for a lossy restore).
      final id = map['id'] is String ? map['id'] as String : null;
      final ref = '$entityType${id == null ? '' : ' ($id)'}';
      droppedEntities.add(ref);
      warnings.add('$ref skipped: $e');
    } on ArchiveContentValidationException catch (e) {
      errors.add(
        ArchiveError(
          kind: ArchiveErrorKind.read,
          entityType: entityType,
          entityId: map['id'] is String ? map['id'] as String : null,
          message: 'could not be read: ${e.cause}',
          cause: e.cause,
          entrySkipped: true,
        ),
      );
    } on Exception catch (e) {
      // Other Exceptions, such as FormatException from malformed input, are
      // recorded as data-quality errors. Unrelated Dart Errors still surface.
      errors.add(
        ArchiveError(
          kind: ArchiveErrorKind.read,
          entityType: entityType,
          entityId: map['id'] is String ? map['id'] as String : null,
          message: 'could not be read: $e',
          cause: e,
          entrySkipped: true,
        ),
      );
    }
  }
  return result;
}

Choreographer _choreographerFromJson(Map<String, Object?> m) => Choreographer(
  id: _str(m, 'id'),
  name: _str(m, 'name'),
  website: _strOrNull(m, 'website'),
  notes: _strOrNull(m, 'notes'),
  email: _strOrNull(m, 'email'),
  location: _strOrNull(m, 'location'),
  deceased: _boolOr(m, 'deceased', false),
);

PublishedSource _publishedSourceFromJson(Map<String, Object?> m) =>
    PublishedSource(
      id: _str(m, 'id'),
      title: _str(m, 'title'),
      author: _strOrNull(m, 'author'),
      year: _intOrNull(m, 'year'),
      url: _strOrNull(m, 'url'),
      notes: _strOrNull(m, 'notes'),
    );

Tag _tagFromJson(Map<String, Object?> m) => Tag(
  id: _str(m, 'id'),
  name: _str(m, 'name'),
  // Untrusted: an archive can carry any JSON value here, and a tag colour is
  // painted (#786). Normalized rather than rejected, so a malformed colour
  // costs the tag its tint and not the tag itself.
  color: normalizeArgb(m['color']),
);

CustomFieldDef _customFieldDefFromJson(Map<String, Object?> m) {
  final type = _enumByName(CustomFieldType.values, _str(m, 'type'), 'type');
  // Soft length bound (OWASP): choice options are untrusted short text from an
  // external archive, so each is clamped (never rejected) to the shared
  // interactive bound, then de-duplicated after clamping in case two long
  // values collapse onto the same prefix. `_stringListOrNull` already sanitizes
  // invisible/bidi spoofing characters; there is no HTML/XSS render path (see
  // text_sanitizer). Empty entries (e.g. a value that was only control chars,
  // now stripped) are dropped so they can't smuggle a blank option in.
  final choices = _clampChoices(_stringListOrNull(m, 'choices'));
  // A choice field with no usable options can't be constructed (the model
  // requires ≥1). Raise a FormatException here so the diagnostic is specific
  // and this one field is skipped and recorded.
  if (type == CustomFieldType.choice && (choices == null || choices.isEmpty)) {
    throw const FormatException('choice field has no usable options');
  }
  return CustomFieldDef(
    id: _str(m, 'id'),
    key: _str(m, 'key'),
    label: _str(m, 'label'),
    type: type,
    choices: choices,
    showInList: _boolOr(m, 'showInList', false),
    searchable: _boolOr(m, 'searchable', true),
    shareable: _boolOr(m, 'shareable', true),
  );
}

/// Soft-clamps each imported choice option to [kMaxCustomFieldChoiceLength],
/// drops blank options, and removes duplicates (keeping first occurrence),
/// preserving order. Returns `null` for a `null` input (a non-choice field
/// carries no options).
List<String>? _clampChoices(List<String>? choices) {
  if (choices == null) return null;
  final seen = <String>{};
  final out = <String>[];
  for (final c in choices) {
    if (c.isEmpty) continue;
    final clamped = c.length <= kMaxCustomFieldChoiceLength
        ? c
        : c.substring(0, kMaxCustomFieldChoiceLength);
    if (seen.add(clamped)) out.add(clamped);
  }
  return out;
}

/// A dance's `alternateTitles`, bounded as untrusted input is by
/// [normalizeAlternateTitles]: each title cut to [kMaxAlternateTitleLength],
/// blanks and repeats dropped, the first [kMaxAlternateTitles] kept. A missing
/// key holds none.
List<String> _alternateTitlesFromJson(Map<String, Object?> m) =>
    normalizeAlternateTitles(_stringList(m, 'alternateTitles'));

Dance _danceFromJson(Map<String, Object?> m) => Dance(
  id: _str(m, 'id'),
  title: _str(m, 'title'),
  alternateTitles: _alternateTitlesFromJson(m),
  authorIds: _stringList(m, 'authorIds'),
  form: _enumByNameOr(DanceForm.values, m['form'], DanceForm.contra, 'form'),
  formation: _formationFromJson(m['formation']),
  progression: _enumByNameOr(
    Progression.values,
    m['progression'],
    Progression.single,
    'progression',
  ),
  phraseStructure: _strOr(m, 'phraseStructure', ''),
  // A v5 archive carries the undecodable transcription verbatim in
  // `figuresRaw`; reconstruct the case rather than the empty `figures` array
  // that accompanies it. An older archive has no such key and is unaffected.
  figuresSource: m['figuresRaw'] is String
      ? UnreadableFigures(m['figuresRaw']! as String)
      : null,
  figures: m['figuresRaw'] is String
      ? const []
      : _figuresFromJson(m['figures']),
  hook: _strOr(m, 'hook', ''),
  callingNotes: _strOr(m, 'callingNotes', ''),
  // Soft length bound (OWASP): the walkthrough is untrusted long free text from
  // an external archive, so clamp rather than reject — an oversized value is
  // truncated (never fails the import), consistent with this codec's
  // partial-failure tolerance. (`_strOr` already sanitizes invisible/bidi
  // spoofing characters; there is no HTML/XSS render path — see text_sanitizer.)
  walkthrough: _clampLength(
    _strOr(m, 'walkthrough', ''),
    kMaxWalkthroughLength,
  ),
  // Short untrusted labels: clamped like the walkthrough, never rejected.
  meter: _clampLength(_strOr(m, 'meter', ''), kMaxMusicLabelLength),
  musicalKey: _clampLength(_strOr(m, 'musicalKey', ''), kMaxMusicLabelLength),
  // Bounded by the [Dance] constructor, as every dance is.
  barnesReference: _strOr(m, 'barnesReference', ''),
  // A whole number or nothing, like the rating; the [Dance] constructor reads
  // one outside 30..300, or on a dance that is not English, as no tempo.
  tempo: _intOrNull(m, 'tempo'),
  // Likewise; the constructor reads one outside 1..12, or on a dance that is
  // not English, as none (#2970).
  beatsPerBar: _intOrNull(m, 'beatsPerBar'),
  // The square fields (ADR-007 §8.1). An unknown value (a newer build's)
  // reads as the default rather than failing the dance; the texts are
  // bounded by the [Dance] constructor.
  squareKind:
      SquareKind.fromWireName(_strOrNull(m, 'squareKind')) ?? SquareKind.main,
  repeatOrder:
      SquareRepeatOrder.fromWireName(_strOrNull(m, 'repeatOrder')) ??
      SquareRepeatOrder.unstated,
  repeatOrderText: _strOr(m, 'repeatOrderText', ''),
  newPartner:
      SquareNewPartner.fromWireName(_strOrNull(m, 'newPartner')) ??
      SquareNewPartner.unstated,
  newPartnerText: _strOr(m, 'newPartnerText', ''),
  singing: _boolOr(m, 'singing', false),
  freeForm: _boolOrNull(m, 'freeForm'),
  status: _enumByNameOr(
    DanceStatus.values,
    m['status'],
    DanceStatus.active,
    'status',
  ),
  difficultyLevelId: _difficultyLevelIdFromJson(m),
  mixedLevel: _boolOr(m, 'mixedLevel', false),
  mixer: _boolOr(m, 'mixer', false),
  rating: _intOrNull(m, 'rating'),
  // A v6 archive carries an undecodable tune list verbatim in `tunesRaw`;
  // reconstruct the case rather than the empty `tunes` array beside it.
  tunesSource: m['tunesRaw'] is String
      ? UnreadableTunes(m['tunesRaw']! as String)
      : null,
  tunes: m['tunesRaw'] is String ? const [] : _stringList(m, 'tunes'),
  customFields: _customFieldValuesFromJson(m['customFields']),
  tagIds: _stringList(m, 'tagIds'),
  links: _danceLinksFromJson(m['links']),
  sourceCitations: _sourceCitationsFromJson(m['sourceCitations']),
  provenance: m['provenance'] == null
      ? null
      : _provenanceFromJson(_asMap(m['provenance'], 'provenance')),
  composedOn: _partialDateOrNull(m, 'composedOn'),
  interpreterIds: _stringList(m, 'interpreterIds'),
  interpretedOn: _partialDateOrNull(m, 'interpretedOn'),
  revisedOn: _partialDateOrNull(m, 'revisedOn'),
  createdAt: _dt(m, 'createdAt'),
  updatedAt: _dt(m, 'updatedAt'),
  deletedAt: _dtOrNull(m, 'deletedAt'),
);

String? _difficultyLevelIdFromJson(Map<String, Object?> m) {
  final id = _strOrNull(m, 'difficultyLevelId');
  if (id != null) return id;
  final legacyLevel = _strOrNull(m, 'level');
  if (legacyLevel == null) return null;
  return switch (legacyLevel) {
    'beginner' => DifficultyLevel.beginnerId,
    'intermediate' => DifficultyLevel.intermediateId,
    'advanced' => DifficultyLevel.advancedId,
    _ => throw _UnknownEnumValueException('level', legacyLevel),
  };
}

Formation _formationFromJson(Object? raw) {
  if (raw == null) return const Formation(FormationShape.dupleImproper);
  final m = _asMap(raw, 'formation');
  return Formation(
    _enumByName(FormationShape.values, _str(m, 'shape'), 'shape'),
    detail: _strOrNull(m, 'detail'),
    improper: _boolOr(m, 'improper', false),
    // Kept as received; one this build cannot read leaves the shape to speak.
    fieldsJson: m['fields'] is Map ? canonicalJson(m['fields']) : null,
  );
}

List<Figure> _figuresFromJson(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) throw FormatException('"figures" must be an array');
  return [
    for (final e in raw)
      if (e is Map)
        figureFromJson(_sanitizeFigureJson(e.cast<String, Object?>()))
      else
        throw FormatException('figure entries must be objects: $e'),
  ];
}

/// Sanitizes the free-text fields of a raw figure JSON object before it is
/// decoded, so an imported archive/.ccshare cannot store a custom figure whose
/// display text (`params['text']`) or `note` carries control/bidi/format
/// spoofing characters (issue #444). The structural `move` key and non-string
/// params (e.g. numeric `beats`) are left untouched.
///
/// For a structural container (any of [containerMoves]) this **recurses** into
/// each nested child in `params['figures']` so a nested child cannot smuggle
/// unsanitized free text past the one-level scrub, and enforces the structural
/// caps defensively against untrusted recursive input (OWASP): the child count
/// is clamped to the kind's [maxContainerChildren] and recursion is bounded by
/// [kMaxContainerDepth], with any pathologically deep remainder dropped.
/// Parse-never-fails: it clamps/scrubs, it never throws.
Map<String, Object?> _sanitizeFigureJson(
  Map<String, Object?> m, [
  int depth = 0,
]) {
  final out = Map<String, Object?>.of(m);
  final note = out['note'];
  if (note is String) out['note'] = sanitizeImportedText(note);
  // Per-dance walkthrough snippet override (#411): same untrusted free-text
  // discipline as `note` — strip control/bidi/format spoofing here; the figure
  // codec additionally soft-clamps its length on decode.
  final override = out['walkthroughOverride'];
  if (override is String) {
    out['walkthroughOverride'] = sanitizeImportedText(override);
  }
  final wordingOverride = out['wordingOverride'];
  if (wordingOverride is String) {
    out['wordingOverride'] = sanitizeImportedText(wordingOverride);
  }
  final params = out['params'];
  if (params is Map) {
    final sanitizedParams = <String, Object?>{
      for (final entry in params.entries)
        entry.key.toString(): entry.value is String
            ? sanitizeImportedText(entry.value as String)
            : entry.value,
    };
    // A use of a figure of your own (#1023) carries its arguments one level
    // down: scrub their text too, and keep only scalar values.
    final args = sanitizedParams[userFigureArgsKey];
    if (out['move'] == customMove && args is Map) {
      sanitizedParams[userFigureArgsKey] = <String, Object?>{
        for (final entry in args.entries)
          if (entry.value == null ||
              entry.value is num ||
              entry.value is bool ||
              entry.value is String)
            entry.key.toString(): entry.value is String
                ? sanitizeImportedText(
                    entry.value as String,
                    allowLineBreaks: false,
                  )
                : entry.value,
      };
    }
    // Recurse into nested structural children (untrusted recursive structure):
    // scrub each child's free text, cap the child count, and bound depth so a
    // deeply-nested payload cannot exhaust the stack. `figures` is reserved for
    // the structural container moves; a future taxonomy move that happens to
    // use a `figures` param must not be rewritten.
    final sides = sanitizedParams['figures'];
    final move = out['move'];
    if (move is String && isContainerMove(move) && sides is List) {
      if (depth >= kMaxContainerDepth) {
        sanitizedParams['figures'] = const <Object?>[];
      } else {
        final scrubbed = <Object?>[];
        for (final side in sides) {
          if (scrubbed.length >= maxContainerChildren(move)) break;
          if (side is Map) {
            scrubbed.add(
              _sanitizeFigureJson(side.cast<String, Object?>(), depth + 1),
            );
          }
          // non-object junk is dropped, never fabricated
        }
        sanitizedParams['figures'] = scrubbed;
      }
    }
    out['params'] = sanitizedParams;
  }
  return out;
}

List<CustomFieldValue> _customFieldValuesFromJson(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) throw FormatException('"customFields" must be an array');
  return [
    for (final e in raw)
      CustomFieldValue(
        fieldId: _str(_asMap(e, 'customField'), 'fieldId'),
        value: _requireValue(_asMap(e, 'customField')),
      ),
  ];
}

Object _requireValue(Map<String, Object?> m) {
  final v = m['value'];
  if (v == null) throw FormatException('custom field value is missing "value"');
  return v;
}

List<DanceLink> _danceLinksFromJson(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) throw FormatException('"links" must be an array');
  return [
    for (final e in raw)
      () {
        final m = _asMap(e, 'link');
        return DanceLink(
          id: _str(m, 'id'),
          kind: _enumByName(LinkKind.values, _str(m, 'kind'), 'kind'),
          url: _strOrNull(m, 'url'),
          targetDanceId: _strOrNull(m, 'targetDanceId'),
          label: _strOrNull(m, 'label'),
          transitive: _boolOr(m, 'transitive', false),
        );
      }(),
  ];
}

List<SourceCitation> _sourceCitationsFromJson(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) throw FormatException('"sourceCitations" must be an array');
  return [
    for (final e in raw)
      () {
        final m = _asMap(e, 'sourceCitation');
        return SourceCitation(
          sourceId: _str(m, 'sourceId'),
          page: _strOrNull(m, 'page'),
          number: _strOrNull(m, 'number'),
        );
      }(),
  ];
}

/// Soft bound on a restored [Provenance.externalId] (OWASP): it's a short
/// source-native id, so a value this long from an untrusted archive is
/// clamped rather than trusted verbatim or rejected — consistent with this
/// codec's other soft-clamped free-text fields (see [_clampLength]).
const int kMaxExternalIdLength = 200;

Provenance _provenanceFromJson(Map<String, Object?> m) {
  final externalId = _strOrNull(m, 'externalId');
  return Provenance(
    source: _enumByName(ProvenanceSource.values, _str(m, 'source'), 'source'),
    externalId: externalId == null
        ? null
        : _clampLength(externalId, kMaxExternalIdLength),
    importedAt: _dt(m, 'importedAt'),
    permission: _strOrNull(m, 'permission'),
    license: _strOrNull(m, 'license'),
    sourceVersion: _strOrNull(m, 'sourceVersion'),
  );
}

Program _programFromJson(Map<String, Object?> m) => Program(
  id: _str(m, 'id'),
  title: _str(m, 'title'),
  eventDate: _dtOrNull(m, 'eventDate'),
  venue: _strOrNull(m, 'venue'),
  venueId: _strOrNull(m, 'venueId'),
  band: _strOrNull(m, 'band'),
  caller: _strOrNull(m, 'caller'),
  dancerLevel: _strOrNull(m, 'dancerLevel'),
  notes: _strOr(m, 'notes', ''),
  status: _enumByNameOr(
    ProgramStatus.values,
    m['status'],
    ProgramStatus.draft,
    'status',
  ),
  hideAlternates: _boolOr(m, 'hideAlternates', false),
  // Not clamped: the dialect library imposes no name cap, so truncating would
  // rewrite a valid reference into a different name (and could split a
  // surrogate pair, which canonical sync JSON rejects).
  dialectName: _strOrNull(m, 'dialectName'),
  payMinorUnits: _payMinorUnitsOrNull(m),
  payCurrency: _payCurrencyOrNull(m),
  startMinute: _minuteOfDayOrNull(m, 'startMinute'),
  endMinute: _minuteOfDayOrNull(m, 'endMinute'),
  lessonMinute: _minuteOfDayOrNull(m, 'lessonMinute'),
  arrivalMinute: _minuteOfDayOrNull(m, 'arrivalMinute'),
  slots: _programSlotsFromJson(m['slots']),
  provenance: m['provenance'] == null
      ? null
      : _provenanceFromJson(_asMap(m['provenance'], 'provenance')),
  createdAt: _dt(m, 'createdAt'),
  updatedAt: _dt(m, 'updatedAt'),
  deletedAt: _dtOrNull(m, 'deletedAt'),
  archivedAt: _dtOrNull(m, 'archivedAt'),
  calendarEventKey: _calendarEventKeyOrNull(m),
  calendarEventFingerprint: _boundedStringOrNull(m, 'calendarEventFingerprint'),
  calendarWrittenAt: _dtOrNull(m, 'calendarWrittenAt'),
  calendarFlag: _boundedStringOrNull(m, 'calendarFlag'),
  calendarFeedDigest: _calendarFeedDigestOrNull(m),
  eventRuleIds: _eventRuleIdsFromJson(m['eventRuleIds']),
);

/// A program's applied event rules (#2340), read leniently: anything that is
/// not a list of short strings reads as none, never refusing the program.
List<String> _eventRuleIdsFromJson(Object? raw) => normalizeEventRuleIds(
  raw is List
      ? raw.where((id) => id is String && id.length <= 128)
      : const <Object?>[],
);

/// A short machine-written string (#2354), read leniently: anything that is
/// not a string of at most 128 code units is dropped, never refusing the
/// program. An unknown `calendarFlag` value survives, so a newer build's flag
/// reads as a generic one here rather than failing the record.
String? _boundedStringOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is! String || v.isEmpty || v.length > 128) return null;
  return v;
}

/// A program's calendar event key (#2352): 64 lower-case hex digits, the
/// SHA-256 digest `calendarEventKey` writes. Anything else is dropped rather
/// than refusing the program: the key only stops a calendar import offering
/// the event again, so losing a malformed one costs at most a repeat offer.
String? _calendarEventKeyOrNull(Map<String, Object?> m) {
  final v = m['calendarEventKey'];
  if (v is! String || !_calendarEventKeyPattern.hasMatch(v)) return null;
  return v;
}

/// Which calendar a program came from (pre-release audit finding E1-01): 64
/// lower-case hex digits, a salt and a digest, as the app's
/// `CalendarFeedSource` writes them. Anything else is dropped rather than
/// refusing the program: a program with no digest is never compared with a
/// calendar, so losing a malformed one only stops the import labelling it.
String? _calendarFeedDigestOrNull(Map<String, Object?> m) {
  final v = m['calendarFeedDigest'];
  if (v is! String || !_calendarEventKeyPattern.hasMatch(v)) return null;
  return v;
}

final _calendarEventKeyPattern = RegExp(r'^[0-9a-f]{64}$');

List<ProgramSlot> _programSlotsFromJson(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) throw FormatException('"slots" must be an array');
  return [
    for (final e in raw)
      () {
        final m = _asMap(e, 'slot');
        final danceId = _strOrNull(m, 'danceId');
        final text = _strOrNull(m, 'text');
        final isPurgedDance = _boolOrNull(m, 'isPurgedDance');
        if (isPurgedDance == true && (danceId != null || text == null)) {
          throw const FormatException(
            'purged dance slot must have text and no danceId',
          );
        }
        return ProgramSlot(
          id: _str(m, 'id'),
          position: _int(m, 'position'),
          danceId: danceId,
          text: text,
          isPurgedDance: isPurgedDance,
          isAlt: _boolOr(m, 'isAlt', false),
          guestCaller: _strOrNull(m, 'guestCaller'),
          walkthroughMinutes: _intOrNull(m, 'walkthroughMinutes'),
          danceMinutes:
              _intOrNull(m, 'danceMinutes') ?? _intOrNull(m, 'plannedMinutes'),
          performedAt: _dtOrNull(m, 'performedAt'),
          // Read leniently (#2338): a malformed reference costs only the
          // Fill action, so it is dropped rather than refusing the program,
          // and the slot keeps its label as text.
          placeholderSearchId: _boundedStringOrNull(m, 'placeholderSearchId'),
        );
      }(),
  ];
}

/// Decodes an untrusted venue object from a shared/imported bundle. Every field
/// is type-checked (`_str`/`_strOrNull` throw a [FormatException] for a
/// non-string value); a missing/extra field is tolerated (nullable fields
/// default to null, unknown keys are ignored). The blank-name case is rejected
/// *here* with a [FormatException] so [_decodeList] records a specific
/// per-entity [ArchiveError] and skips it. Other constructor validation
/// [ArgumentError]s are normalized by [_decodeList] at the archive boundary.
Venue _venueFromJson(Map<String, Object?> m) {
  final name = _str(m, 'name');
  if (name.trim().isEmpty) {
    throw const FormatException('venue "name" must be non-empty');
  }
  return Venue(
    id: _str(m, 'id'),
    name: name,
    address1: _strOrNull(m, 'address1'),
    address2: _strOrNull(m, 'address2'),
    city: _strOrNull(m, 'city'),
    stateProv: _strOrNull(m, 'stateProv'),
    country: _strOrNull(m, 'country'),
    postalCode: _strOrNull(m, 'postalCode'),
    plus4: _strOrNull(m, 'plus4'),
    website: _strOrNull(m, 'website'),
    sponsor: _strOrNull(m, 'sponsor'),
    eventName: _strOrNull(m, 'eventName'),
    time: _strOrNull(m, 'time'),
    genericSchedule: _strOrNull(m, 'genericSchedule'),
    price: _strOrNull(m, 'price'),
    notes: _strOrNull(m, 'notes'),
    contact1Name: _strOrNull(m, 'contact1Name'),
    contact1Phone: _strOrNull(m, 'contact1Phone'),
    contact1Email: _strOrNull(m, 'contact1Email'),
    contact2Name: _strOrNull(m, 'contact2Name'),
    contact2Phone: _strOrNull(m, 'contact2Phone'),
    contact2Email: _strOrNull(m, 'contact2Email'),
    provenance: m['provenance'] == null
        ? null
        : _provenanceFromJson(_asMap(m['provenance'], 'provenance')),
  );
}

// ---------------------------------------------------------------------------
// Typed field accessors (throw FormatException; caught per-entity on decode)
// ---------------------------------------------------------------------------

Map<String, Object?> _asMap(Object? v, String what) {
  if (v is! Map) throw FormatException('$what must be a JSON object');
  return v.cast<String, Object?>();
}

String _str(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is! String) throw FormatException('missing or non-string "$key"');
  return sanitizeImportedText(v);
}

String _strOr(Map<String, Object?> m, String key, String fallback) {
  final v = m[key];
  if (v == null) return fallback;
  if (v is! String) throw FormatException('"$key" must be a string');
  return sanitizeImportedText(v);
}

String? _strOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! String) throw FormatException('"$key" must be a string');
  return sanitizeImportedText(v);
}

/// Soft length bound for untrusted long free text (OWASP): returns [value]
/// unchanged when within [max] UTF-16 code units, otherwise truncates it to
/// [max]. Truncating (rather than rejecting) keeps an oversized field from
/// failing an otherwise-valid import, consistent with the codec's
/// partial-failure tolerance.
String _clampLength(String value, int max) =>
    value.length <= max ? value : value.substring(0, max);

int _int(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is! int) throw FormatException('missing or non-integer "$key"');
  return v;
}

/// `payMinorUnits`, which must be a non-negative integer and present only
/// together with `payCurrency` (the [Program] invariant), so a body that breaks
/// it is rejected as malformed rather than reaching the constructor.
int? _payMinorUnitsOrNull(Map<String, Object?> m) {
  final v = _intOrNull(m, 'payMinorUnits');
  if (v != null && v < 0) {
    throw const FormatException('"payMinorUnits" must not be negative');
  }
  if ((v == null) != (m['payCurrency'] == null)) {
    throw const FormatException(
      '"payMinorUnits" and "payCurrency" must appear together',
    );
  }
  return v;
}

/// A program time ([key]): minutes after midnight, an integer from 0 to 1439
/// (the [Program] invariant), so a body that breaks it is rejected as
/// malformed rather than reaching the constructor.
int? _minuteOfDayOrNull(Map<String, Object?> m, String key) {
  final v = _intOrNull(m, key);
  if (v != null && !Program.isValidMinuteOfDay(v)) {
    throw FormatException('"$key" must be 0-1439');
  }
  return v;
}

String? _payCurrencyOrNull(Map<String, Object?> m) {
  final v = _strOrNull(m, 'payCurrency');
  if (v != null && !Program.isValidPayCurrency(v)) {
    throw const FormatException(
      '"payCurrency" must be three uppercase letters (ISO 4217)',
    );
  }
  return v;
}

int? _intOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! int) throw FormatException('"$key" must be an integer');
  return v;
}

bool _boolOr(Map<String, Object?> m, String key, bool fallback) {
  final v = m[key];
  if (v == null) return fallback;
  if (v is! bool) throw FormatException('"$key" must be a boolean');
  return v;
}

bool? _boolOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! bool) throw FormatException('"$key" must be a boolean');
  return v;
}

List<String> _stringList(Map<String, Object?> m, String key) =>
    _stringListOrNull(m, key) ?? const [];

List<String>? _stringListOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! List) throw FormatException('"$key" must be an array');
  return [
    for (final e in v)
      if (e is String)
        sanitizeImportedText(e)
      else
        throw FormatException('"$key" must be strings'),
  ];
}

DateTime _dt(Map<String, Object?> m, String key) {
  final parsed = _dtOrNull(m, key);
  if (parsed == null) throw FormatException('missing datetime "$key"');
  return parsed;
}

DateTime? _dtOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! String) throw FormatException('"$key" must be an ISO-8601 string');
  final parsed = DateTime.tryParse(v);
  if (parsed == null) throw FormatException('"$key" is not a valid datetime');
  return parsed.toUtc();
}

PartialDate? _partialDateOrNull(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! String) throw FormatException('"$key" must be a string');
  return PartialDate.parse(v);
}

/// Thrown by [_enumByName] when a serialized enum value isn't one this build
/// knows. Kept distinct from [FormatException] so the decoder can treat an
/// unrecognized enum as a *forward-compatible skip-with-warning* (drop just the
/// offending entity and record a warning) rather than a data-corruption error.
///
/// This matters for a replace restore: a genuine decode *error* aborts the
/// restore to protect the user's live collection, but a value written by a
/// newer app version must not — it should degrade to dropping one entity while
/// the rest of the archive still restores.
class _UnknownEnumValueException implements Exception {
  const _UnknownEnumValueException(this.field, this.name);

  final String field;
  final String name;

  @override
  String toString() => 'unknown $field: "$name"';
}

T _enumByName<T extends Enum>(List<T> values, String name, String field) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  throw _UnknownEnumValueException(field, name);
}

T _enumByNameOr<T extends Enum>(
  List<T> values,
  Object? raw,
  T fallback,
  String field,
) {
  if (raw == null) return fallback;
  if (raw is! String) throw FormatException('"$field" must be a string');
  return _enumByName(values, raw, field);
}
