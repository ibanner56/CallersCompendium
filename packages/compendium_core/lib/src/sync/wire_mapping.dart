import '../privacy/data_classification.dart';
import '../privacy/field_registry.dart';
import '../privacy/settings_registry.dart';
import 'generated_sync_allow_list.dart';
import 'sync_record_kind.dart';

/// Maps one wire path to the persisted fields that give it meaning.
///
/// Empty [sourceFields] entries are structural containers. Their descendants
/// carry the classified source fields; the container is admitted only when at
/// least one descendant is admitted.
class SyncWireField {
  const SyncWireField(this.path, this.sourceFields);

  final String path;
  final List<String> sourceFields;
}

const _danceFields = [
  SyncWireField('id', ['dances.id']),
  SyncWireField('title', ['dances.title']),
  SyncWireField('authorIds', ['dance_authors.choreographer_id']),
  SyncWireField('form', ['dances.form']),
  SyncWireField('formation', []),
  SyncWireField('formation.shape', ['dances.formation_shape']),
  SyncWireField('formation.detail', ['dances.formation_detail']),
  SyncWireField('formation.improper', ['dances.formation_improper']),
  // One leaf, any JSON object, kept as received on a dance of any form
  // (`Formation.fieldsJson`), so it depends on no other column. A build that
  // cannot read a value or key in it goes by the shape.
  SyncWireField('formation.fields', ['dances.formation_fields_json']),
  SyncWireField('progression', ['dances.progression']),
  SyncWireField('phraseStructure', ['dances.phrase_structure']),
  SyncWireField('figures', ['dances.figures_json']),
  SyncWireField('hook', ['dances.hook']),
  SyncWireField('callingNotes', ['dances.calling_notes']),
  SyncWireField('walkthrough', ['dances.walkthrough']),
  SyncWireField('meter', ['dances.meter']),
  SyncWireField('musicalKey', ['dances.musical_key']),
  SyncWireField('alternateTitles', ['dances.alternate_titles']),
  // Only an ECD dance keeps one (`formHasBarnesReference`), so its form
  // decides whether the value is sent at all.
  SyncWireField('barnesReference', ['dances.barnes_reference', 'dances.form']),
  // Likewise only an ECD dance keeps a tempo (`formHasTempo`).
  SyncWireField('tempo', ['dances.tempo', 'dances.form']),
  // And a stated beats per bar (`formHasBeatsPerBar`, #2970).
  SyncWireField('beatsPerBar', ['dances.beats_per_bar', 'dances.form']),
  SyncWireField('squareKind', ['dances.square_kind']),
  SyncWireField('repeatOrder', ['dances.repeat_order']),
  // Each text is kept only with `other`, so its value decides whether the
  // text is sent at all.
  SyncWireField('repeatOrderText', [
    'dances.repeat_order_text',
    'dances.repeat_order',
  ]),
  SyncWireField('newPartner', ['dances.new_partner']),
  SyncWireField('newPartnerText', [
    'dances.new_partner_text',
    'dances.new_partner',
  ]),
  SyncWireField('singing', ['dances.singing']),
  SyncWireField('freeForm', ['dances.free_form']),
  SyncWireField('status', ['dances.status']),
  SyncWireField('difficultyLevelId', ['dances.level_id']),
  SyncWireField('mixedLevel', ['dances.mixed_level']),
  SyncWireField('mixer', ['dances.mixer']),
  SyncWireField('rating', ['dances.rating']),
  SyncWireField('tunes', ['dances.tunes_json']),
  SyncWireField('customFields', []),
  SyncWireField('customFields.fieldId', ['custom_field_values.field_id']),
  SyncWireField('customFields.value', [
    'custom_field_values.value_text',
    'custom_field_values.value_num',
  ]),
  SyncWireField('tagIds', ['dance_tags.tag_id']),
  SyncWireField('links', []),
  SyncWireField('links.id', ['dance_links.id']),
  SyncWireField('links.kind', ['dance_links.kind']),
  SyncWireField('links.url', ['dance_links.url']),
  SyncWireField('links.targetDanceId', ['dance_links.target_dance_id']),
  SyncWireField('links.label', ['dance_links.label']),
  SyncWireField('links.transitive', ['dance_links.transitive']),
  SyncWireField('sourceCitations', []),
  SyncWireField('sourceCitations.sourceId', ['dance_sources.source_id']),
  SyncWireField('sourceCitations.page', ['dance_sources.page']),
  SyncWireField('sourceCitations.number', ['dance_sources.number']),
  SyncWireField('provenance', []),
  SyncWireField('provenance.source', ['provenance.source']),
  SyncWireField('provenance.externalId', ['provenance.external_id']),
  SyncWireField('provenance.importedAt', ['provenance.imported_at']),
  SyncWireField('provenance.permission', ['provenance.permission']),
  SyncWireField('provenance.license', ['provenance.license']),
  SyncWireField('provenance.sourceVersion', ['provenance.source_version']),
  SyncWireField('composedOn', ['dances.composed_on']),
  SyncWireField('interpreterIds', ['dance_interpreters.choreographer_id']),
  SyncWireField('interpretedOn', ['dances.interpreted_on']),
  SyncWireField('revisedOn', ['dances.revised_on']),
  SyncWireField('createdAt', ['dances.created_at']),
  SyncWireField('updatedAt', ['dances.updated_at']),
  SyncWireField('deletedAt', ['dances.deleted_at']),
];

const _programFields = [
  SyncWireField('id', ['programs.id']),
  SyncWireField('title', ['programs.title']),
  SyncWireField('eventDate', ['programs.event_date']),
  SyncWireField('venue', ['programs.venue']),
  SyncWireField('venueId', ['programs.venue_id']),
  SyncWireField('band', ['programs.band']),
  SyncWireField('caller', ['programs.caller']),
  SyncWireField('dancerLevel', ['programs.dancer_level']),
  SyncWireField('notes', ['programs.notes']),
  SyncWireField('status', ['programs.status']),
  SyncWireField('hideAlternates', ['programs.hide_alternates']),
  SyncWireField('dialectName', ['programs.dialect_name']),
  SyncWireField('payMinorUnits', ['programs.pay_minor_units']),
  SyncWireField('payCurrency', ['programs.pay_currency']),
  SyncWireField('archivedAt', ['programs.archived_at']),
  SyncWireField('calendarEventKey', ['programs.calendar_event_key']),
  SyncWireField('startMinute', ['programs.start_minute']),
  SyncWireField('endMinute', ['programs.end_minute']),
  SyncWireField('lessonMinute', ['programs.lesson_minute']),
  SyncWireField('arrivalMinute', ['programs.arrival_minute']),
  SyncWireField('calendarEventFingerprint', [
    'programs.calendar_event_fingerprint',
  ]),
  SyncWireField('calendarWrittenAt', ['programs.calendar_written_at']),
  SyncWireField('calendarFlag', ['programs.calendar_flag']),
  SyncWireField('calendarFeedDigest', ['programs.calendar_feed_digest']),
  SyncWireField('eventRuleIds', ['programs.event_rule_ids']),
  SyncWireField('slots', []),
  SyncWireField('slots.id', ['program_slots.id']),
  SyncWireField('slots.position', ['program_slots.position']),
  SyncWireField('slots.danceId', ['program_slots.dance_id']),
  SyncWireField('slots.text', ['program_slots.text']),
  SyncWireField('slots.isPurgedDance', ['program_slots.is_purged_dance']),
  SyncWireField('slots.isAlt', ['program_slots.is_alt']),
  SyncWireField('slots.guestCaller', ['program_slots.guest_caller']),
  SyncWireField('slots.walkthroughMinutes', [
    'program_slots.walkthrough_minutes',
  ]),
  SyncWireField('slots.danceMinutes', ['program_slots.dance_minutes']),
  SyncWireField('slots.performedAt', ['program_slots.performed_at']),
  SyncWireField('slots.placeholderSearchId', [
    'program_slots.placeholder_search_id',
  ]),
  SyncWireField('provenance', []),
  SyncWireField('provenance.source', ['program_provenance.source']),
  SyncWireField('provenance.externalId', ['program_provenance.external_id']),
  SyncWireField('provenance.importedAt', ['program_provenance.imported_at']),
  SyncWireField('provenance.permission', ['program_provenance.permission']),
  SyncWireField('provenance.license', ['program_provenance.license']),
  SyncWireField('provenance.sourceVersion', [
    'program_provenance.source_version',
  ]),
  SyncWireField('createdAt', ['programs.created_at']),
  SyncWireField('updatedAt', ['programs.updated_at']),
  SyncWireField('deletedAt', ['programs.deleted_at']),
];

const _choreographerFields = [
  SyncWireField('id', ['choreographers.id']),
  SyncWireField('name', ['choreographers.name']),
  SyncWireField('website', ['choreographers.website']),
  SyncWireField('notes', ['choreographers.notes']),
  SyncWireField('email', ['choreographers.email']),
  SyncWireField('location', ['choreographers.location']),
  SyncWireField('deceased', ['choreographers.deceased']),
];

const _publishedSourceFields = [
  SyncWireField('id', ['published_sources.id']),
  SyncWireField('title', ['published_sources.title']),
  SyncWireField('author', ['published_sources.author']),
  SyncWireField('year', ['published_sources.year']),
  SyncWireField('url', ['published_sources.url']),
  SyncWireField('notes', ['published_sources.notes']),
];

const _tagFields = [
  SyncWireField('id', ['tags.id']),
  SyncWireField('name', ['tags.name']),
  SyncWireField('color', ['tags.color']),
];

const _customFieldDefFields = [
  SyncWireField('id', ['custom_field_defs.id']),
  SyncWireField('key', ['custom_field_defs.key']),
  SyncWireField('label', ['custom_field_defs.label']),
  SyncWireField('type', ['custom_field_defs.type']),
  SyncWireField('choices', ['custom_field_defs.choices_json']),
  SyncWireField('showInList', ['custom_field_defs.show_in_list']),
  SyncWireField('searchable', ['custom_field_defs.searchable']),
  SyncWireField('shareable', ['custom_field_defs.shareable']),
];

const _difficultyLevelFields = [
  SyncWireField('id', ['difficulty_levels.id']),
  SyncWireField('label', ['difficulty_levels.label']),
  SyncWireField('position', ['difficulty_levels.position']),
];

const _venueFields = [
  SyncWireField('id', ['venues.id']),
  SyncWireField('name', ['venues.name']),
  SyncWireField('address1', ['venues.address1']),
  SyncWireField('address2', ['venues.address2']),
  SyncWireField('city', ['venues.city']),
  SyncWireField('stateProv', ['venues.state_prov']),
  SyncWireField('country', ['venues.country']),
  SyncWireField('postalCode', ['venues.postal_code']),
  SyncWireField('plus4', ['venues.plus4']),
  SyncWireField('website', ['venues.website']),
  SyncWireField('sponsor', ['venues.sponsor']),
  SyncWireField('eventName', ['venues.event_name']),
  SyncWireField('time', ['venues.time']),
  SyncWireField('genericSchedule', ['venues.generic_schedule']),
  SyncWireField('price', ['venues.price']),
  SyncWireField('notes', ['venues.notes']),
  SyncWireField('contact1Name', ['venues.contact1_name']),
  SyncWireField('contact1Phone', ['venues.contact1_phone']),
  SyncWireField('contact1Email', ['venues.contact1_email']),
  SyncWireField('contact2Name', ['venues.contact2_name']),
  SyncWireField('contact2Phone', ['venues.contact2_phone']),
  SyncWireField('contact2Email', ['venues.contact2_email']),
  SyncWireField('provenance', []),
  SyncWireField('provenance.source', ['venue_provenance.source']),
  SyncWireField('provenance.externalId', ['venue_provenance.external_id']),
  SyncWireField('provenance.importedAt', ['venue_provenance.imported_at']),
  SyncWireField('provenance.permission', ['venue_provenance.permission']),
  SyncWireField('provenance.license', ['venue_provenance.license']),
  SyncWireField('provenance.sourceVersion', [
    'venue_provenance.source_version',
  ]),
];

// The user's glossary (#709). `payload` is the stored payload text and
// `keywords` the decoded keyword list; see `sync_glossary_body.dart`.
const _glossaryEntryFields = [
  SyncWireField('id', ['user_glossary_entries.id']),
  SyncWireField('kind', ['user_glossary_entries.kind']),
  SyncWireField('name', ['user_glossary_entries.name']),
  SyncWireField('definition', ['user_glossary_entries.definition']),
  SyncWireField('description', ['user_glossary_entries.description']),
  SyncWireField('keywords', ['user_glossary_entries.keywords_json']),
  SyncWireField('notes', ['user_glossary_entries.notes']),
  SyncWireField('payload', ['user_glossary_entries.payload_json']),
  SyncWireField('createdAt', ['user_glossary_entries.created_at']),
];

// A note's record id is the shipped figure's id.
const _figureNoteFields = [
  SyncWireField('id', ['figure_notes.figure_id']),
  SyncWireField('notes', ['figure_notes.notes']),
];

// The caller's event rules (#2340); see `sync_event_rule_body.dart`.
const _eventRuleFields = [
  SyncWireField('id', ['event_rules.id']),
  SyncWireField('savedSearchId', ['event_rules.saved_search_id']),
  SyncWireField('quantifier', ['event_rules.quantifier']),
  SyncWireField('count', ['event_rules.count']),
  SyncWireField('scope', ['event_rules.scope']),
  SyncWireField('nickname', ['event_rules.nickname']),
  SyncWireField('position', ['event_rules.position']),
];

const _settingFields = [
  SyncWireField('id', ['settings.key']),
  SyncWireField('value', ['settings.value_json']),
  SyncWireField('updatedAt', ['settings.updated_at']),
  SyncWireField('deletedAt', ['settings.deleted_at']),
  SyncWireField('existenceAt', ['settings.existence_at']),
];

/// The complete relation between wire paths and registry fields.
///
/// Hand-written, but not taken on trust: `test/sync/wire_mapping_test.dart`
/// proves every pairing behaviourally, as spec §3.3 requires. It varies one
/// registry column at a time and requires exactly the wire paths declared for
/// it to change, so an entry naming the wrong column fails — including a swap
/// between two columns of the same type, and including one that would put a
/// device-local field on the wire.
const Map<SyncRecordKind, List<SyncWireField>> syncWireFields = {
  SyncRecordKind.dance: _danceFields,
  SyncRecordKind.program: _programFields,
  SyncRecordKind.choreographer: _choreographerFields,
  SyncRecordKind.tag: _tagFields,
  SyncRecordKind.publishedSource: _publishedSourceFields,
  SyncRecordKind.customFieldDef: _customFieldDefFields,
  SyncRecordKind.difficultyLevel: _difficultyLevelFields,
  SyncRecordKind.venue: _venueFields,
  SyncRecordKind.setting: _settingFields,
  SyncRecordKind.glossaryEntry: _glossaryEntryFields,
  SyncRecordKind.figureNote: _figureNoteFields,
  SyncRecordKind.eventRule: _eventRuleFields,
};

/// [incoming], the known part of a peer's [kind] record, laid over [current],
/// this device's copy (sync-spec §6.7).
///
/// Only a structural container of [syncWireFields], such as a dance's
/// `formation`, is overlaid key by key: a key it does not carry keeps this
/// device's value. A path with source fields of its own is one value, so an
/// object there (`formation.fields`, a setting's `value`) replaces the stored
/// one. Overlaying it would keep the keys the peer removed, and leave a copy
/// no device ever wrote under the peer's `updatedAt`.
Map<String, Object?> overlaySyncBody(
  SyncRecordKind kind,
  Map<String, Object?> current,
  Map<String, Object?> incoming,
) => _overlayAt(kind, '', current, incoming);

Map<String, Object?> _overlayAt(
  SyncRecordKind kind,
  String prefix,
  Map<String, Object?> current,
  Map<String, Object?> incoming,
) {
  final merged = {...current};
  for (final MapEntry(:key, :value) in incoming.entries) {
    final path = '$prefix$key';
    final previous = current[key];
    merged[key] =
        value is Map && previous is Map && _isWireContainer(kind, path)
        ? _overlayAt(
            kind,
            '$path.',
            Map<String, Object?>.from(previous),
            Map<String, Object?>.from(value),
          )
        : value;
  }
  return merged;
}

bool _isWireContainer(SyncRecordKind kind, String path) => syncWireFields[kind]!
    .any((field) => field.path == path && field.sourceFields.isEmpty);

/// Shareable source fields represented by metadata outside an archive body or by
/// an inline parent relationship. These are reviewed exceptions to the
/// source-field-to-body-path relation.
const Set<String> syncWireMappingExceptions = {
  // The glossary's stamps travel on the envelope, as every kind's do (#709).
  'user_glossary_entries.updated_at',
  'user_glossary_entries.deleted_at',
  'user_glossary_entries.existence_at',
  'figure_notes.updated_at',
  'figure_notes.deleted_at',
  'figure_notes.existence_at',
  'event_rules.updated_at',
  'event_rules.deleted_at',
  'event_rules.existence_at',
  'dances.existence_at',
  'choreographers.updated_at',
  'choreographers.deleted_at',
  'choreographers.existence_at',
  'venues.updated_at',
  'venues.deleted_at',
  'venues.existence_at',
  'programs.existence_at',
  'program_slots.program_id',
  'published_sources.updated_at',
  'published_sources.deleted_at',
  'published_sources.existence_at',
  'dance_authors.dance_id',
  'dance_authors.position',
  'dance_interpreters.dance_id',
  'dance_interpreters.position',
  'dance_tags.dance_id',
  'dance_sources.dance_id',
  'dance_sources.position',
  'dance_links.dance_id',
  'custom_field_defs.updated_at',
  'custom_field_defs.deleted_at',
  'custom_field_defs.existence_at',
  'difficulty_levels.updated_at',
  'difficulty_levels.deleted_at',
  'difficulty_levels.existence_at',
  'custom_field_values.dance_id',
  'provenance.dance_id',
  'program_provenance.program_id',
  'venue_provenance.venue_id',
  // Tombstones are record content stored outside ordinary archive bodies and
  // retransmitted verbatim.
  'pending_deletions.tombstone_blob',
  // Kept parts of a newer version's record, put back into the body verbatim
  // (spec §6.7); they have no path of their own.
  'retained_sync_fields.payload',
  'tags.updated_at',
  'tags.deleted_at',
  'tags.existence_at',
};

/// Whether [source] is classified as data that may travel by Device Sync.
bool isShareableSourceField(String source) =>
    fieldClassifications[source]?.egress == EgressClass.shareable;

/// Whether a wire path is admitted by the generated allow-list.
bool isShareableWirePath(
  SyncRecordKind kind,
  String path, {
  String? settingsKey,
}) => _isShareableWireSegments(kind, path.split('.'), settingsKey: settingsKey);

/// Returns the registry fields represented by a wire path.
List<String> sourceFieldsForWirePath(SyncRecordKind kind, String path) {
  for (final field in syncWireFields[kind]!) {
    if (field.path == path) return field.sourceFields;
  }
  return const [];
}

/// Returns whether [path] is a structural ancestor of an admitted path.
bool hasShareableWireDescendant(SyncRecordKind kind, String path) =>
    _hasShareableWireDescendant(kind, path.split('.'));

/// The result W11 can map to a `422` without accepting or rewriting input.
class SyncBodyValidation {
  const SyncBodyValidation.valid() : invalidPath = null;

  const SyncBodyValidation.invalid(this.invalidPath);

  final String? invalidPath;

  bool get isValid => invalidPath == null;
}

/// Projects an archive-shaped body down to shareable fields for W3.
Map<String, Object?> projectShareableRecordBody(
  SyncRecordKind kind,
  Map<String, Object?> body, {
  String? settingsKey,
  Set<String> allowedCustomFieldIds = const {},
}) {
  if (kind == SyncRecordKind.customFieldDef && body['shareable'] == false) {
    return {};
  }
  final projected = _projectValue(
    kind,
    '',
    body,
    settingsKey: settingsKey,
    allowedCustomFieldIds: allowedCustomFieldIds,
  );
  return Map<String, Object?>.from(projected as Map);
}

Object? _projectValue(
  SyncRecordKind kind,
  String path,
  Object? value, {
  String? settingsKey,
  Set<String> allowedCustomFieldIds = const {},
}) {
  final hasPath = path.isNotEmpty;
  final isShareable =
      hasPath && isShareableWirePath(kind, path, settingsKey: settingsKey);
  final hasDescendants = hasPath && hasShareableWireDescendant(kind, path);
  if (hasPath && !isShareable && !hasDescendants) {
    return _omitted;
  }
  if (value == null && (isShareable || hasDescendants)) return null;

  if (!hasDescendants && hasPath) return value;

  if (value is Map) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) continue;
      final childPath = path.isEmpty
          ? entry.key as String
          : '$path.${entry.key}';
      final projected = _projectValue(
        kind,
        childPath,
        entry.value,
        settingsKey: settingsKey,
        allowedCustomFieldIds: allowedCustomFieldIds,
      );
      if (!identical(projected, _omitted)) {
        result[entry.key as String] = projected;
      }
    }
    return result;
  }
  if (value is List) {
    if (kind == SyncRecordKind.dance && path == 'customFields') {
      value = [
        for (final item in value)
          if (item is Map && allowedCustomFieldIds.contains(item['fieldId']))
            item,
      ];
    }
    return [
      for (final item in value)
        _projectValue(
          kind,
          path,
          item,
          settingsKey: settingsKey,
          allowedCustomFieldIds: allowedCustomFieldIds,
        ),
    ];
  }
  return _omitted;
}

/// Validates every key in a received body without modifying it.
SyncBodyValidation validateShareableRecordBody(
  SyncRecordKind kind,
  Map<String, Object?> body, {
  String? settingsKey,
}) {
  final invalid = _firstInvalid(kind, const [], body, settingsKey: settingsKey);
  return invalid == null
      ? const SyncBodyValidation.valid()
      : SyncBodyValidation.invalid(invalid);
}

String? _firstInvalid(
  SyncRecordKind kind,
  List<String> segments,
  Object? value, {
  String? settingsKey,
}) {
  final path = segments.join('.');
  final hasPath = segments.isNotEmpty;
  final isShareable =
      hasPath &&
      _isShareableWireSegments(kind, segments, settingsKey: settingsKey);
  final hasDescendants = hasPath && _hasShareableWireDescendant(kind, segments);
  if (hasPath && !isShareable && !hasDescendants) {
    return path;
  }
  if (hasPath && isShareable && !hasDescendants) return null;
  if (value is Map) {
    for (final entry in value.entries) {
      if (entry.key is! String) return path;
      final childSegments = [...segments, entry.key as String];
      final invalid = _firstInvalid(
        kind,
        childSegments,
        entry.value,
        settingsKey: settingsKey,
      );
      if (invalid != null) return invalid;
    }
  } else if (value is List) {
    for (final item in value) {
      final invalid = _firstInvalid(
        kind,
        segments,
        item,
        settingsKey: settingsKey,
      );
      if (invalid != null) return invalid;
    }
  }
  return null;
}

bool _isShareableWireSegments(
  SyncRecordKind kind,
  List<String> segments, {
  String? settingsKey,
}) {
  if (kind == SyncRecordKind.setting &&
      _sameSegments(segments, const ['value']) &&
      settingsKey != null) {
    return classifySettingsKey(settingsKey)?.egress == EgressClass.shareable;
  }
  return generatedShareableWirePaths[kind]?.any(
        (candidate) => _sameSegments(candidate.split('.'), segments),
      ) ??
      false;
}

bool _hasShareableWireDescendant(SyncRecordKind kind, List<String> segments) =>
    generatedShareableWirePaths[kind]?.any((candidate) {
      final candidateSegments = candidate.split('.');
      return candidateSegments.length > segments.length &&
          _startsWithSegments(candidateSegments, segments);
    }) ??
    false;

bool _sameSegments(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}

bool _startsWithSegments(List<String> value, List<String> prefix) {
  if (prefix.length > value.length) return false;
  for (var index = 0; index < prefix.length; index++) {
    if (value[index] != prefix[index]) return false;
  }
  return true;
}

const _omitted = Object();
