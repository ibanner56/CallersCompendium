import 'dart:convert';

import '../model/choreographer.dart';
import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/dance_link.dart';
import '../model/enums.dart';
import '../model/figure_source.dart';
import '../model/tunes_source.dart';
import '../model/difficulty_level.dart';
import '../model/formation.dart';
import '../model/program.dart';
import '../model/provenance.dart';
import '../model/published_source.dart';
import '../model/source_citation.dart';
import '../model/tag.dart';
import '../model/venue.dart';
import 'compendium_archive.dart';
import 'figure_codec.dart';

// Every key the `archive*ToJson` functions below write is classified in
// `tools/ci/archive_key_versions.json` by the version case that stamps it,
// and `tools/ci/check_archive_key_versions.py` fails on a key that has none:
// an older reader drops a key it does not know without a word unless the
// file's version tells it the file is newer.

/// Builds the archive-shaped body for a choreographer.
Map<String, Object?> archiveChoreographerToJson(
  Choreographer c, {
  bool includeOptionalFields = false,
}) => {
  'id': c.id,
  'name': c.name,
  if (includeOptionalFields || c.website != null) 'website': c.website,
  if (includeOptionalFields || c.notes != null) 'notes': c.notes,
  if (includeOptionalFields || c.email != null) 'email': c.email,
  if (includeOptionalFields || c.location != null) 'location': c.location,
  'deceased': c.deceased,
};

/// Builds the archive-shaped body for a published source.
Map<String, Object?> archivePublishedSourceToJson(
  PublishedSource s, {
  bool includeOptionalFields = false,
}) => {
  'id': s.id,
  'title': s.title,
  if (includeOptionalFields || s.author != null) 'author': s.author,
  if (includeOptionalFields || s.year != null) 'year': s.year,
  if (includeOptionalFields || s.url != null) 'url': s.url,
  if (includeOptionalFields || s.notes != null) 'notes': s.notes,
};

/// Builds the archive-shaped body for a tag.
Map<String, Object?> archiveTagToJson(
  Tag t, {
  bool includeOptionalFields = false,
}) => {
  'id': t.id,
  'name': t.name,
  if (includeOptionalFields || t.color != null) 'color': t.color,
};

/// Builds the archive-shaped body for a custom-field definition.
Map<String, Object?> archiveCustomFieldDefToJson(
  CustomFieldDef f, {
  required bool includeShareable,
  bool includeOptionalFields = false,
}) => {
  'id': f.id,
  'key': f.key,
  'label': f.label,
  'type': f.type.name,
  if (includeOptionalFields || f.choices != null) 'choices': f.choices,
  'showInList': f.showInList,
  'searchable': f.searchable,
  if (includeShareable) 'shareable': f.shareable,
};

/// Builds the archive-shaped body for a difficulty-level definition.
Map<String, Object?> archiveDifficultyLevelToJson(DifficultyLevel level) => {
  'id': level.id,
  'label': level.label,
  'position': level.position,
};

/// Builds the archive-shaped body for a dance.
Map<String, Object?> archiveDanceToJson(
  Dance d,
  Set<String> excludedFieldIds, {
  bool includeOptionalFields = false,
}) => {
  'id': d.id,
  'title': d.title,
  'authorIds': d.authorIds,
  'form': d.form.name,
  'formation': archiveFormationToJson(
    d.formation,
    includeOptionalFields: includeOptionalFields,
  ),
  'progression': d.progression.name,
  'phraseStructure': d.phraseStructure.raw,
  // `figures` stays a well-formed array even when the stored transcription is
  // not JSON at all — the raw text cannot go inside it without making the
  // archive itself unparseable, which is why it travels in its own string-typed
  // key below rather than here.
  'figures': switch (d.figuresSource) {
    DecodedFigures(:final figures) => [
      for (final f in figures) figureToJson(f),
    ],
    UnreadableFigures() => const <Object?>[],
  },
  // Emitted ONLY for a transcription that could not be decoded, so an archive
  // from a healthy library is byte-identical to what this encoder produced
  // before the key existed — which is what keeps the schema stamp below
  // conditional rather than universal (#1347).
  if (d.figuresSource case UnreadableFigures(:final storedJson))
    'figuresRaw': storedJson,
  'hook': d.hook,
  'callingNotes': d.callingNotes,
  'walkthrough': d.walkthrough,
  // Written only when given, so a dance without them encodes byte-identically
  // to what builds before these keys wrote: its sync body and content hash do
  // not change, and an older device keeps nothing for a newer one (sync-spec
  // §6.7). `includeOptionalFields` does not force them, for the same reason;
  // every reader takes a missing key as its default, and Device Sync fills
  // the defaults in before applying a body ([withOmittedDanceDefaults]), so
  // clearing one still reaches other devices. Stamped by
  // [archiveSchemaVersionEcdDanceFields].
  if (d.meter.isNotEmpty) 'meter': d.meter,
  if (d.musicalKey.isNotEmpty) 'musicalKey': d.musicalKey,
  if (d.alternateTitles.isNotEmpty) 'alternateTitles': d.alternateTitles,
  if (d.barnesReference.isNotEmpty) 'barnesReference': d.barnesReference,
  // Written only when stated, for the same reason as the keys above; stamped
  // by [archiveSchemaVersionDanceTempo] rather than the v8 constant, since
  // v8 has shipped without it (#2969).
  if (d.tempo != null) 'tempo': d.tempo,
  // Likewise, stamped by [archiveSchemaVersionDanceBeatsPerBar] (#2970).
  if (d.beatsPerBar != null) 'beatsPerBar': d.beatsPerBar,
  // The square fields (ADR-007 §8.1), written only when not the default for
  // the same reason as the keys above.
  if (d.squareKind != SquareKind.main) 'squareKind': d.squareKind.wireName,
  if (d.repeatOrder != SquareRepeatOrder.unstated)
    'repeatOrder': d.repeatOrder.wireName,
  if (d.repeatOrderText.isNotEmpty) 'repeatOrderText': d.repeatOrderText,
  if (d.newPartner != SquareNewPartner.unstated)
    'newPartner': d.newPartner.wireName,
  if (d.newPartnerText.isNotEmpty) 'newPartnerText': d.newPartnerText,
  if (d.singing) 'singing': true,
  if (d.freeForm != null) 'freeForm': d.freeForm,
  'status': d.status.name,
  if (includeOptionalFields || d.difficultyLevelId != null)
    'difficultyLevelId': d.difficultyLevelId,
  'mixedLevel': d.mixedLevel,
  'mixer': d.mixer,
  if (includeOptionalFields || d.rating != null) 'rating': d.rating,
  // Well-formed array even when the stored text is not JSON; the raw text
  // travels in its own string-typed key below, for the same reason
  // `figuresRaw` does.
  'tunes': switch (d.tunesSource) {
    DecodedTunes(:final tunes) => tunes,
    UnreadableTunes() => const <String>[],
  },
  if (d.tunesSource case UnreadableTunes(:final storedJson))
    'tunesRaw': storedJson,
  'customFields': [
    for (final v in d.customFields)
      if (!excludedFieldIds.contains(v.fieldId))
        archiveCustomFieldValueToJson(v, danceId: d.id),
  ],
  'tagIds': d.tagIds,
  'links': [
    for (final l in d.links)
      archiveDanceLinkToJson(l, includeOptionalFields: includeOptionalFields),
  ],
  'sourceCitations': [
    for (final s in d.sourceCitations)
      archiveSourceCitationToJson(
        s,
        includeOptionalFields: includeOptionalFields,
      ),
  ],
  if (includeOptionalFields || d.provenance != null)
    'provenance': d.provenance == null
        ? null
        : archiveProvenanceToJson(
            d.provenance!,
            includeOptionalFields: includeOptionalFields,
          ),
  if (includeOptionalFields || d.composedOn != null)
    'composedOn': d.composedOn?.serialize(),
  // Written only when set, even with [includeOptionalFields], for the reason
  // given at [omittedDanceDefaults].
  if (d.interpreterIds.isNotEmpty) 'interpreterIds': d.interpreterIds,
  if (d.interpretedOn != null) 'interpretedOn': d.interpretedOn!.serialize(),
  if (includeOptionalFields || d.revisedOn != null)
    'revisedOn': d.revisedOn?.serialize(),
  'createdAt': archiveIso(d.createdAt),
  'updatedAt': archiveIso(d.updatedAt),
  if (includeOptionalFields || d.deletedAt != null)
    'deletedAt': d.deletedAt == null ? null : archiveIso(d.deletedAt!),
};

/// The dance body keys [archiveDanceToJson] leaves out when they hold their
/// default, with that default. Each was added after Device Sync shipped
/// (ADR-006 §12, F2 and F3, and §9.2's interpreter credits; `tempo`,
/// #2969; `beatsPerBar`, #2970); omitting a
/// default keeps every other dance's body, and so its content hash, as it was.
const Map<String, Object?> omittedDanceDefaults = {
  'meter': '',
  'musicalKey': '',
  'alternateTitles': <String>[],
  'barnesReference': '',
  'tempo': null,
  'beatsPerBar': null,
  'squareKind': 'main',
  'repeatOrder': 'unstated',
  'repeatOrderText': '',
  'newPartner': 'unstated',
  'newPartnerText': '',
  'singing': false,
  'freeForm': null,
  'interpreterIds': <String>[],
  'interpretedOn': null,
};

/// The formation keys [archiveFormationToJson] leaves out when they hold their
/// default, with that default; see [omittedDanceDefaults].
const Map<String, Object?> omittedFormationDefaults = {
  'improper': false,
  'fields': null,
};

/// [body], a dance body, with each omitted default ([omittedDanceDefaults],
/// [omittedFormationDefaults]) written in where it is missing.
///
/// Device Sync applies an inbound body by overlaying it on the stored record,
/// key by key, so a key the sender left out would keep the stored value. For
/// these keys a missing key means the default, so it is filled in first and a
/// value cleared on one device is cleared on the others (sync-spec §6.7). A
/// body with no `formation` is not a whole dance body and is returned as is.
Map<String, Object?> withOmittedDanceDefaults(Map<String, Object?> body) {
  final formation = body['formation'];
  if (formation is! Map) return body;
  return {
    ...omittedDanceDefaults,
    ...body,
    'formation': {...omittedFormationDefaults, ...formation},
  };
}

Map<String, Object?> archiveFormationToJson(
  Formation f, {
  bool includeOptionalFields = false,
}) => {
  'shape': f.shape.name,
  if (includeOptionalFields || f.detail != null) 'detail': f.detail,
  // Written only when set, as `meter` and `musicalKey` are and for the same
  // reason; a reader takes a missing key as `false`, proper.
  if (f.improper) 'improper': true,
  // Likewise (ADR-009); stamped by [archiveSchemaVersionEcdFormationFields].
  if (f.fieldsJson case final fields?) 'fields': jsonDecode(fields),
};

Map<String, Object?> archiveCustomFieldValueToJson(
  CustomFieldValue v, {
  required String danceId,
}) {
  if (v.value is num && !isFiniteCustomFieldNumber(v.value)) {
    throw ArchiveEncodingException(danceId: danceId, fieldId: v.fieldId);
  }
  return {'fieldId': v.fieldId, 'value': v.value};
}

Map<String, Object?> archiveDanceLinkToJson(
  DanceLink l, {
  bool includeOptionalFields = false,
}) => {
  'id': l.id,
  'kind': l.kind.name,
  if (includeOptionalFields || l.url != null) 'url': l.url,
  if (includeOptionalFields || l.targetDanceId != null)
    'targetDanceId': l.targetDanceId,
  if (includeOptionalFields || l.label != null) 'label': l.label,
  if (includeOptionalFields || l.transitive) 'transitive': l.transitive,
};

Map<String, Object?> archiveSourceCitationToJson(
  SourceCitation s, {
  bool includeOptionalFields = false,
}) => {
  'sourceId': s.sourceId,
  if (includeOptionalFields || s.page != null) 'page': s.page,
  if (includeOptionalFields || s.number != null) 'number': s.number,
};

Map<String, Object?> archiveProvenanceToJson(
  Provenance p, {
  bool includeOptionalFields = false,
}) => {
  'source': p.source.name,
  if (includeOptionalFields || p.externalId != null) 'externalId': p.externalId,
  'importedAt': archiveIso(p.importedAt),
  if (includeOptionalFields || p.permission != null) 'permission': p.permission,
  if (includeOptionalFields || p.license != null) 'license': p.license,
  if (includeOptionalFields || p.sourceVersion != null)
    'sourceVersion': p.sourceVersion,
};

/// Builds the archive-shaped body for a program.
Map<String, Object?> archiveProgramToJson(
  Program p, {
  bool includeOptionalFields = false,
}) => {
  'id': p.id,
  'title': p.title,
  if (includeOptionalFields || p.eventDate != null)
    'eventDate': p.eventDate == null ? null : archiveIso(p.eventDate!),
  if (includeOptionalFields || p.venue != null) 'venue': p.venue,
  if (includeOptionalFields || p.venueId != null) 'venueId': p.venueId,
  if (includeOptionalFields || p.band != null) 'band': p.band,
  if (includeOptionalFields || p.caller != null) 'caller': p.caller,
  if (includeOptionalFields || p.dancerLevel != null)
    'dancerLevel': p.dancerLevel,
  'notes': p.notes,
  'status': p.status.name,
  if (includeOptionalFields || p.hideAlternates)
    'hideAlternates': p.hideAlternates,
  // Emitted only when set, in every mode — unlike `venueId` above. Sync bodies
  // pass includeOptionalFields, and a null-valued key there would change the
  // wire hash of every program that has no dialect. Device Sync reads a
  // missing key as empty ([withOmittedProgramDefaults]), so clearing it still
  // reaches other devices; the same holds for every key below written only
  // when set.
  if (p.dialectName != null) 'dialectName': p.dialectName,
  // Same rule, same reason: only when set, so a program without pay keeps its
  // wire hash. The two keys travel together. Neither raises the archive
  // version; a backup carrying them is stamped by the app's backup envelope
  // instead (`requiredBackupVersion`), and a share file not at all (#1885).
  if (p.payMinorUnits != null) 'payMinorUnits': p.payMinorUnits,
  if (p.payCurrency != null) 'payCurrency': p.payCurrency,
  // Only when set, for the same wire-hash reason. Stamped by the backup
  // envelope (`requiredBackupVersion`), like pay; share files never carry it,
  // because the share bundles strip it (`sanitizeProgramForShare`).
  if (p.archivedAt != null) 'archivedAt': archiveIso(p.archivedAt!),
  // Only when set, for the same wire-hash reason, and stamped by the backup
  // envelope like archivedAt. Share files never carry it: the share bundles
  // strip it (`sanitizeProgramForShare`).
  if (p.calendarEventKey != null) 'calendarEventKey': p.calendarEventKey,
  // The times (#2350): only when set, for the same wire-hash reason. Each is
  // minutes after midnight, and stays an integer for good (sync-spec §6.9).
  // Stamped by the core archive version (`archiveSchemaVersionProgramTimes`),
  // which share files carry too, so an older reader warns or refuses rather
  // than dropping them.
  if (p.startMinute != null) 'startMinute': p.startMinute,
  if (p.endMinute != null) 'endMinute': p.endMinute,
  if (p.lessonMinute != null) 'lessonMinute': p.lessonMinute,
  if (p.arrivalMinute != null) 'arrivalMinute': p.arrivalMinute,
  // The calendar import's change tracking (#2354): only when set, stamped by
  // the backup envelope, stripped from share files, like the key.
  if (p.calendarEventFingerprint != null)
    'calendarEventFingerprint': p.calendarEventFingerprint,
  if (p.calendarWrittenAt != null)
    'calendarWrittenAt': archiveIso(p.calendarWrittenAt!),
  if (p.calendarFlag != null) 'calendarFlag': p.calendarFlag,
  // Which calendar it came from (pre-release audit finding E1-01): only when
  // set, stamped by the backup envelope, stripped from share files, like the
  // key.
  if (p.calendarFeedDigest != null) 'calendarFeedDigest': p.calendarFeedDigest,
  // The applied event rules (#2340): only when there are any, for the same
  // wire-hash reason, and stamped by the core archive version
  // (`archiveSchemaVersionEventRules`). Share files never carry them: the
  // share bundles strip them (`sanitizeProgramForShare`).
  if (p.eventRuleIds.isNotEmpty) 'eventRuleIds': p.eventRuleIds,
  'slots': [
    for (final s in p.slots)
      archiveProgramSlotToJson(s, includeOptionalFields: includeOptionalFields),
  ],
  if (includeOptionalFields || p.provenance != null)
    'provenance': p.provenance == null
        ? null
        : archiveProvenanceToJson(
            p.provenance!,
            includeOptionalFields: includeOptionalFields,
          ),
  'createdAt': archiveIso(p.createdAt),
  'updatedAt': archiveIso(p.updatedAt),
  if (includeOptionalFields || p.deletedAt != null)
    'deletedAt': p.deletedAt == null ? null : archiveIso(p.deletedAt!),
};

Map<String, Object?> archiveProgramSlotToJson(
  ProgramSlot s, {
  bool includeOptionalFields = false,
}) => {
  'id': s.id,
  'position': s.position,
  if (includeOptionalFields || s.danceId != null) 'danceId': s.danceId,
  if (includeOptionalFields || s.text != null) 'text': s.text,
  if (includeOptionalFields || s.isPurgedDance != null)
    'isPurgedDance': s.isPurgedDance,
  'isAlt': s.isAlt,
  if (includeOptionalFields || s.guestCaller != null)
    'guestCaller': s.guestCaller,
  if (includeOptionalFields || s.walkthroughMinutes != null)
    'walkthroughMinutes': s.walkthroughMinutes,
  if (includeOptionalFields || s.danceMinutes != null)
    'danceMinutes': s.danceMinutes,
  if (includeOptionalFields || s.performedAt != null)
    'performedAt': s.performedAt == null ? null : archiveIso(s.performedAt!),
  // An unfilled placeholder's saved search (#2338): only when set, in every
  // mode, so a slot without one keeps its wire hash. Stamped by the backup
  // envelope (`requiredBackupVersion`); share files never carry it, because
  // the share bundles strip it (`sanitizeProgramForShare`).
  if (s.placeholderSearchId != null)
    'placeholderSearchId': s.placeholderSearchId,
};

/// The program body keys [archiveProgramToJson] leaves out when they are
/// empty, with that empty value. `dialectName`, `payMinorUnits` and
/// `payCurrency` were written this way before v0.10.0-beta; the rest were
/// added after it. Omitting an empty value keeps every other program's body,
/// and so its content hash, as it was.
const Map<String, Object?> omittedProgramDefaults = {
  'dialectName': null,
  'payMinorUnits': null,
  'payCurrency': null,
  'archivedAt': null,
  'calendarEventKey': null,
  'startMinute': null,
  'endMinute': null,
  'lessonMinute': null,
  'arrivalMinute': null,
  'calendarEventFingerprint': null,
  'calendarWrittenAt': null,
  'calendarFlag': null,
  'calendarFeedDigest': null,
  'eventRuleIds': <String>[],
};

/// [body], a program body, with each omitted empty value
/// ([omittedProgramDefaults]) written in where it is missing.
///
/// Device Sync applies an inbound body by overlaying it on the stored record,
/// key by key, so a key the sender left out would keep the stored value: an
/// un-archived program would stay archived on the receiver. For these keys a
/// missing key means empty, so it is filled in first and a value cleared on
/// one device is cleared on the others (sync-spec §4.1, §6.7). A build since
/// v0.7.0 that does not know a key keeps it aside and sends it back when it
/// edits the program, so its edit does not clear the key here; an older build
/// reports such a record as malformed and keeps the copy it had, so an edit
/// made there does clear it. A body with no `slots` list is not a whole
/// program body and is returned as is.
Map<String, Object?> withOmittedProgramDefaults(Map<String, Object?> body) {
  if (body['slots'] is! List) return body;
  return {...omittedProgramDefaults, ...body};
}

/// Builds the archive-shaped body for a venue.
Map<String, Object?> archiveVenueToJson(
  Venue v, {
  bool includeOptionalFields = false,
}) => {
  'id': v.id,
  'name': v.name,
  if (includeOptionalFields || v.address1 != null) 'address1': v.address1,
  if (includeOptionalFields || v.address2 != null) 'address2': v.address2,
  if (includeOptionalFields || v.city != null) 'city': v.city,
  if (includeOptionalFields || v.stateProv != null) 'stateProv': v.stateProv,
  if (includeOptionalFields || v.country != null) 'country': v.country,
  if (includeOptionalFields || v.postalCode != null) 'postalCode': v.postalCode,
  if (includeOptionalFields || v.plus4 != null) 'plus4': v.plus4,
  if (includeOptionalFields || v.website != null) 'website': v.website,
  if (includeOptionalFields || v.sponsor != null) 'sponsor': v.sponsor,
  if (includeOptionalFields || v.eventName != null) 'eventName': v.eventName,
  if (includeOptionalFields || v.time != null) 'time': v.time,
  if (includeOptionalFields || v.genericSchedule != null)
    'genericSchedule': v.genericSchedule,
  if (includeOptionalFields || v.price != null) 'price': v.price,
  if (includeOptionalFields || v.notes != null) 'notes': v.notes,
  if (includeOptionalFields || v.contact1Name != null)
    'contact1Name': v.contact1Name,
  if (includeOptionalFields || v.contact1Phone != null)
    'contact1Phone': v.contact1Phone,
  if (includeOptionalFields || v.contact1Email != null)
    'contact1Email': v.contact1Email,
  if (includeOptionalFields || v.contact2Name != null)
    'contact2Name': v.contact2Name,
  if (includeOptionalFields || v.contact2Phone != null)
    'contact2Phone': v.contact2Phone,
  if (includeOptionalFields || v.contact2Email != null)
    'contact2Email': v.contact2Email,
  if (includeOptionalFields || v.provenance != null)
    'provenance': v.provenance == null
        ? null
        : archiveProvenanceToJson(
            v.provenance!,
            includeOptionalFields: includeOptionalFields,
          ),
};

String archiveIso(DateTime dt) => dt.toUtc().toIso8601String();
