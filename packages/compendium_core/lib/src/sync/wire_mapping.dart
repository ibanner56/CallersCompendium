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
  const SyncWireField(this.path, this.sourceFields, this.type);

  final String path;
  final List<String> sourceFields;

  /// The JSON type every build writes here. See [firstMistypedWirePath].
  final SyncWireType type;
}

/// The JSON type of the value at a wire path. A null is allowed for every
/// type: an unset field may travel as one.
enum SyncWireType {
  text,
  number,
  boolean,

  /// Text, a number or a boolean: a custom field's value.
  scalar,

  /// A list whose every item is text.
  textList,

  /// One JSON object.
  object,

  /// A list whose every item is a JSON object.
  objectList,

  /// Any JSON value: a setting's, whose shape depends on its key.
  any;

  /// Whether [value], as decoded from JSON, is null or of this type.
  bool admits(Object? value) =>
      value == null ||
      switch (this) {
        text => value is String,
        number => value is num,
        boolean => value is bool,
        scalar => value is String || value is num || value is bool,
        textList => value is List && value.every((item) => item is String),
        object => value is Map,
        objectList => value is List && value.every((item) => item is Map),
        any => true,
      };
}

const _danceFields = [
  SyncWireField('id', ['dances.id'], SyncWireType.text),
  SyncWireField('title', ['dances.title'], SyncWireType.text),
  SyncWireField('authorIds', [
    'dance_authors.choreographer_id',
  ], SyncWireType.textList),
  SyncWireField('form', ['dances.form'], SyncWireType.text),
  SyncWireField('formation', [], SyncWireType.object),
  SyncWireField('formation.shape', [
    'dances.formation_shape',
  ], SyncWireType.text),
  SyncWireField('formation.detail', [
    'dances.formation_detail',
  ], SyncWireType.text),
  SyncWireField('formation.improper', [
    'dances.formation_improper',
  ], SyncWireType.boolean),
  // One leaf, any JSON object, kept as received on a dance of any form
  // (`Formation.fieldsJson`), so it depends on no other column. A build that
  // cannot read a value or key in it goes by the shape.
  SyncWireField('formation.fields', [
    'dances.formation_fields_json',
  ], SyncWireType.object),
  SyncWireField('progression', ['dances.progression'], SyncWireType.text),
  SyncWireField('phraseStructure', [
    'dances.phrase_structure',
  ], SyncWireType.text),
  SyncWireField('figures', ['dances.figures_json'], SyncWireType.objectList),
  SyncWireField('hook', ['dances.hook'], SyncWireType.text),
  SyncWireField('callingNotes', ['dances.calling_notes'], SyncWireType.text),
  SyncWireField('walkthrough', ['dances.walkthrough'], SyncWireType.text),
  SyncWireField('meter', ['dances.meter'], SyncWireType.text),
  SyncWireField('musicalKey', ['dances.musical_key'], SyncWireType.text),
  SyncWireField('alternateTitles', [
    'dances.alternate_titles',
  ], SyncWireType.textList),
  // Only an ECD dance keeps one (`formHasBarnesReference`), so its form
  // decides whether the value is sent at all.
  SyncWireField('barnesReference', [
    'dances.barnes_reference',
    'dances.form',
  ], SyncWireType.text),
  // Likewise only an ECD dance keeps a tempo (`formHasTempo`).
  SyncWireField('tempo', ['dances.tempo', 'dances.form'], SyncWireType.number),
  // And a stated beats per bar (`formHasBeatsPerBar`, #2970).
  SyncWireField('beatsPerBar', [
    'dances.beats_per_bar',
    'dances.form',
  ], SyncWireType.number),
  SyncWireField('squareKind', ['dances.square_kind'], SyncWireType.text),
  SyncWireField('repeatOrder', ['dances.repeat_order'], SyncWireType.text),
  // Each text is kept only with `other`, so its value decides whether the
  // text is sent at all.
  SyncWireField('repeatOrderText', [
    'dances.repeat_order_text',
    'dances.repeat_order',
  ], SyncWireType.text),
  SyncWireField('newPartner', ['dances.new_partner'], SyncWireType.text),
  SyncWireField('newPartnerText', [
    'dances.new_partner_text',
    'dances.new_partner',
  ], SyncWireType.text),
  SyncWireField('singing', ['dances.singing'], SyncWireType.boolean),
  SyncWireField('freeForm', ['dances.free_form'], SyncWireType.boolean),
  SyncWireField('status', ['dances.status'], SyncWireType.text),
  SyncWireField('difficultyLevelId', ['dances.level_id'], SyncWireType.text),
  SyncWireField('mixedLevel', ['dances.mixed_level'], SyncWireType.boolean),
  SyncWireField('mixer', ['dances.mixer'], SyncWireType.boolean),
  SyncWireField('rating', ['dances.rating'], SyncWireType.number),
  SyncWireField('tunes', ['dances.tunes_json'], SyncWireType.textList),
  SyncWireField('customFields', [], SyncWireType.objectList),
  SyncWireField('customFields.fieldId', [
    'custom_field_values.field_id',
  ], SyncWireType.text),
  SyncWireField('customFields.value', [
    'custom_field_values.value_text',
    'custom_field_values.value_num',
  ], SyncWireType.scalar),
  SyncWireField('tagIds', ['dance_tags.tag_id'], SyncWireType.textList),
  SyncWireField('links', [], SyncWireType.objectList),
  SyncWireField('links.id', ['dance_links.id'], SyncWireType.text),
  SyncWireField('links.kind', ['dance_links.kind'], SyncWireType.text),
  SyncWireField('links.url', ['dance_links.url'], SyncWireType.text),
  SyncWireField('links.targetDanceId', [
    'dance_links.target_dance_id',
  ], SyncWireType.text),
  SyncWireField('links.label', ['dance_links.label'], SyncWireType.text),
  SyncWireField('links.transitive', [
    'dance_links.transitive',
  ], SyncWireType.boolean),
  SyncWireField('sourceCitations', [], SyncWireType.objectList),
  SyncWireField('sourceCitations.sourceId', [
    'dance_sources.source_id',
  ], SyncWireType.text),
  SyncWireField('sourceCitations.page', [
    'dance_sources.page',
  ], SyncWireType.text),
  SyncWireField('sourceCitations.number', [
    'dance_sources.number',
  ], SyncWireType.text),
  SyncWireField('provenance', [], SyncWireType.object),
  SyncWireField('provenance.source', ['provenance.source'], SyncWireType.text),
  SyncWireField('provenance.externalId', [
    'provenance.external_id',
  ], SyncWireType.text),
  SyncWireField('provenance.importedAt', [
    'provenance.imported_at',
  ], SyncWireType.text),
  SyncWireField('provenance.permission', [
    'provenance.permission',
  ], SyncWireType.text),
  SyncWireField('provenance.license', [
    'provenance.license',
  ], SyncWireType.text),
  SyncWireField('provenance.sourceVersion', [
    'provenance.source_version',
  ], SyncWireType.text),
  SyncWireField('composedOn', ['dances.composed_on'], SyncWireType.text),
  SyncWireField('interpreterIds', [
    'dance_interpreters.choreographer_id',
  ], SyncWireType.textList),
  SyncWireField('interpretedOn', ['dances.interpreted_on'], SyncWireType.text),
  SyncWireField('revisedOn', ['dances.revised_on'], SyncWireType.text),
  SyncWireField('createdAt', ['dances.created_at'], SyncWireType.text),
  SyncWireField('updatedAt', ['dances.updated_at'], SyncWireType.text),
  SyncWireField('deletedAt', ['dances.deleted_at'], SyncWireType.text),
];

const _programFields = [
  SyncWireField('id', ['programs.id'], SyncWireType.text),
  SyncWireField('title', ['programs.title'], SyncWireType.text),
  SyncWireField('eventDate', ['programs.event_date'], SyncWireType.text),
  SyncWireField('venue', ['programs.venue'], SyncWireType.text),
  SyncWireField('venueId', ['programs.venue_id'], SyncWireType.text),
  SyncWireField('band', ['programs.band'], SyncWireType.text),
  SyncWireField('caller', ['programs.caller'], SyncWireType.text),
  SyncWireField('dancerLevel', ['programs.dancer_level'], SyncWireType.text),
  SyncWireField('notes', ['programs.notes'], SyncWireType.text),
  SyncWireField('status', ['programs.status'], SyncWireType.text),
  SyncWireField('hideAlternates', [
    'programs.hide_alternates',
  ], SyncWireType.boolean),
  SyncWireField('dialectName', ['programs.dialect_name'], SyncWireType.text),
  SyncWireField('payMinorUnits', [
    'programs.pay_minor_units',
  ], SyncWireType.number),
  SyncWireField('payCurrency', ['programs.pay_currency'], SyncWireType.text),
  SyncWireField('archivedAt', ['programs.archived_at'], SyncWireType.text),
  SyncWireField('calendarEventKey', [
    'programs.calendar_event_key',
  ], SyncWireType.text),
  SyncWireField('startMinute', ['programs.start_minute'], SyncWireType.number),
  SyncWireField('endMinute', ['programs.end_minute'], SyncWireType.number),
  SyncWireField('lessonMinute', [
    'programs.lesson_minute',
  ], SyncWireType.number),
  SyncWireField('arrivalMinute', [
    'programs.arrival_minute',
  ], SyncWireType.number),
  SyncWireField('calendarEventFingerprint', [
    'programs.calendar_event_fingerprint',
  ], SyncWireType.text),
  SyncWireField('calendarWrittenAt', [
    'programs.calendar_written_at',
  ], SyncWireType.text),
  SyncWireField('calendarFlag', ['programs.calendar_flag'], SyncWireType.text),
  SyncWireField('calendarFeedDigest', [
    'programs.calendar_feed_digest',
  ], SyncWireType.text),
  SyncWireField('eventRuleIds', [
    'programs.event_rule_ids',
  ], SyncWireType.textList),
  SyncWireField('slots', [], SyncWireType.objectList),
  SyncWireField('slots.id', ['program_slots.id'], SyncWireType.text),
  SyncWireField('slots.position', [
    'program_slots.position',
  ], SyncWireType.number),
  SyncWireField('slots.danceId', ['program_slots.dance_id'], SyncWireType.text),
  SyncWireField('slots.text', ['program_slots.text'], SyncWireType.text),
  SyncWireField('slots.isPurgedDance', [
    'program_slots.is_purged_dance',
  ], SyncWireType.boolean),
  SyncWireField('slots.isAlt', ['program_slots.is_alt'], SyncWireType.boolean),
  SyncWireField('slots.guestCaller', [
    'program_slots.guest_caller',
  ], SyncWireType.text),
  SyncWireField('slots.walkthroughMinutes', [
    'program_slots.walkthrough_minutes',
  ], SyncWireType.number),
  SyncWireField('slots.danceMinutes', [
    'program_slots.dance_minutes',
  ], SyncWireType.number),
  SyncWireField('slots.performedAt', [
    'program_slots.performed_at',
  ], SyncWireType.text),
  SyncWireField('slots.placeholderSearchId', [
    'program_slots.placeholder_search_id',
  ], SyncWireType.text),
  SyncWireField('provenance', [], SyncWireType.object),
  SyncWireField('provenance.source', [
    'program_provenance.source',
  ], SyncWireType.text),
  SyncWireField('provenance.externalId', [
    'program_provenance.external_id',
  ], SyncWireType.text),
  SyncWireField('provenance.importedAt', [
    'program_provenance.imported_at',
  ], SyncWireType.text),
  SyncWireField('provenance.permission', [
    'program_provenance.permission',
  ], SyncWireType.text),
  SyncWireField('provenance.license', [
    'program_provenance.license',
  ], SyncWireType.text),
  SyncWireField('provenance.sourceVersion', [
    'program_provenance.source_version',
  ], SyncWireType.text),
  SyncWireField('createdAt', ['programs.created_at'], SyncWireType.text),
  SyncWireField('updatedAt', ['programs.updated_at'], SyncWireType.text),
  SyncWireField('deletedAt', ['programs.deleted_at'], SyncWireType.text),
];

const _choreographerFields = [
  SyncWireField('id', ['choreographers.id'], SyncWireType.text),
  SyncWireField('name', ['choreographers.name'], SyncWireType.text),
  SyncWireField('website', ['choreographers.website'], SyncWireType.text),
  SyncWireField('notes', ['choreographers.notes'], SyncWireType.text),
  SyncWireField('email', ['choreographers.email'], SyncWireType.text),
  SyncWireField('location', ['choreographers.location'], SyncWireType.text),
  SyncWireField('deceased', ['choreographers.deceased'], SyncWireType.boolean),
];

const _publishedSourceFields = [
  SyncWireField('id', ['published_sources.id'], SyncWireType.text),
  SyncWireField('title', ['published_sources.title'], SyncWireType.text),
  SyncWireField('author', ['published_sources.author'], SyncWireType.text),
  SyncWireField('year', ['published_sources.year'], SyncWireType.number),
  SyncWireField('url', ['published_sources.url'], SyncWireType.text),
  SyncWireField('notes', ['published_sources.notes'], SyncWireType.text),
];

const _tagFields = [
  SyncWireField('id', ['tags.id'], SyncWireType.text),
  SyncWireField('name', ['tags.name'], SyncWireType.text),
  SyncWireField('color', ['tags.color'], SyncWireType.number),
];

const _customFieldDefFields = [
  SyncWireField('id', ['custom_field_defs.id'], SyncWireType.text),
  SyncWireField('key', ['custom_field_defs.key'], SyncWireType.text),
  SyncWireField('label', ['custom_field_defs.label'], SyncWireType.text),
  SyncWireField('type', ['custom_field_defs.type'], SyncWireType.text),
  SyncWireField('choices', [
    'custom_field_defs.choices_json',
  ], SyncWireType.textList),
  SyncWireField('showInList', [
    'custom_field_defs.show_in_list',
  ], SyncWireType.boolean),
  SyncWireField('searchable', [
    'custom_field_defs.searchable',
  ], SyncWireType.boolean),
  SyncWireField('shareable', [
    'custom_field_defs.shareable',
  ], SyncWireType.boolean),
];

const _difficultyLevelFields = [
  SyncWireField('id', ['difficulty_levels.id'], SyncWireType.text),
  SyncWireField('label', ['difficulty_levels.label'], SyncWireType.text),
  SyncWireField('position', [
    'difficulty_levels.position',
  ], SyncWireType.number),
];

const _venueFields = [
  SyncWireField('id', ['venues.id'], SyncWireType.text),
  SyncWireField('name', ['venues.name'], SyncWireType.text),
  SyncWireField('address1', ['venues.address1'], SyncWireType.text),
  SyncWireField('address2', ['venues.address2'], SyncWireType.text),
  SyncWireField('city', ['venues.city'], SyncWireType.text),
  SyncWireField('stateProv', ['venues.state_prov'], SyncWireType.text),
  SyncWireField('country', ['venues.country'], SyncWireType.text),
  SyncWireField('postalCode', ['venues.postal_code'], SyncWireType.text),
  SyncWireField('plus4', ['venues.plus4'], SyncWireType.text),
  SyncWireField('website', ['venues.website'], SyncWireType.text),
  SyncWireField('sponsor', ['venues.sponsor'], SyncWireType.text),
  SyncWireField('eventName', ['venues.event_name'], SyncWireType.text),
  SyncWireField('time', ['venues.time'], SyncWireType.text),
  SyncWireField('genericSchedule', [
    'venues.generic_schedule',
  ], SyncWireType.text),
  SyncWireField('price', ['venues.price'], SyncWireType.text),
  SyncWireField('notes', ['venues.notes'], SyncWireType.text),
  SyncWireField('contact1Name', ['venues.contact1_name'], SyncWireType.text),
  SyncWireField('contact1Phone', ['venues.contact1_phone'], SyncWireType.text),
  SyncWireField('contact1Email', ['venues.contact1_email'], SyncWireType.text),
  SyncWireField('contact2Name', ['venues.contact2_name'], SyncWireType.text),
  SyncWireField('contact2Phone', ['venues.contact2_phone'], SyncWireType.text),
  SyncWireField('contact2Email', ['venues.contact2_email'], SyncWireType.text),
  SyncWireField('provenance', [], SyncWireType.object),
  SyncWireField('provenance.source', [
    'venue_provenance.source',
  ], SyncWireType.text),
  SyncWireField('provenance.externalId', [
    'venue_provenance.external_id',
  ], SyncWireType.text),
  SyncWireField('provenance.importedAt', [
    'venue_provenance.imported_at',
  ], SyncWireType.text),
  SyncWireField('provenance.permission', [
    'venue_provenance.permission',
  ], SyncWireType.text),
  SyncWireField('provenance.license', [
    'venue_provenance.license',
  ], SyncWireType.text),
  SyncWireField('provenance.sourceVersion', [
    'venue_provenance.source_version',
  ], SyncWireType.text),
];

// The user's glossary (#709). `payload` is the stored payload text and
// `keywords` the decoded keyword list; see `sync_glossary_body.dart`.
const _glossaryEntryFields = [
  SyncWireField('id', ['user_glossary_entries.id'], SyncWireType.text),
  SyncWireField('kind', ['user_glossary_entries.kind'], SyncWireType.text),
  SyncWireField('name', ['user_glossary_entries.name'], SyncWireType.text),
  SyncWireField('definition', [
    'user_glossary_entries.definition',
  ], SyncWireType.text),
  SyncWireField('description', [
    'user_glossary_entries.description',
  ], SyncWireType.text),
  SyncWireField('keywords', [
    'user_glossary_entries.keywords_json',
  ], SyncWireType.textList),
  SyncWireField('notes', ['user_glossary_entries.notes'], SyncWireType.text),
  SyncWireField('payload', [
    'user_glossary_entries.payload_json',
  ], SyncWireType.text),
  SyncWireField('createdAt', [
    'user_glossary_entries.created_at',
  ], SyncWireType.text),
];

// A note's record id is the shipped figure's id.
const _figureNoteFields = [
  SyncWireField('id', ['figure_notes.figure_id'], SyncWireType.text),
  SyncWireField('notes', ['figure_notes.notes'], SyncWireType.text),
];

// The caller's event rules (#2340); see `sync_event_rule_body.dart`.
const _eventRuleFields = [
  SyncWireField('id', ['event_rules.id'], SyncWireType.text),
  SyncWireField('savedSearchId', [
    'event_rules.saved_search_id',
  ], SyncWireType.text),
  SyncWireField('quantifier', ['event_rules.quantifier'], SyncWireType.text),
  SyncWireField('count', ['event_rules.count'], SyncWireType.number),
  SyncWireField('scope', ['event_rules.scope'], SyncWireType.text),
  SyncWireField('nickname', ['event_rules.nickname'], SyncWireType.text),
  SyncWireField('position', ['event_rules.position'], SyncWireType.number),
];

const _settingFields = [
  SyncWireField('id', ['settings.key'], SyncWireType.text),
  SyncWireField('value', ['settings.value_json'], SyncWireType.any),
  SyncWireField('updatedAt', ['settings.updated_at'], SyncWireType.text),
  SyncWireField('deletedAt', ['settings.deleted_at'], SyncWireType.text),
  SyncWireField('existenceAt', ['settings.existence_at'], SyncWireType.text),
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

/// The first path in [body] whose value is not the JSON type [syncWireFields]
/// declares for it, or null when there is none.
///
/// A path the mapping does not name is skipped: refusing those is
/// [validateShareableRecordBody]'s job. What an object holds is checked only
/// where the mapping names paths inside it, so the inside of a dance's
/// `figures`, of `formation.fields` and of a setting's `value` is not.
///
/// Only the server calls this (sync-spec §7.2). A client reads a peer's body
/// through its entity decoders instead.
String? firstMistypedWirePath(SyncRecordKind kind, Map<String, Object?> body) =>
    _firstMistyped(kind, '', body);

String? _firstMistyped(
  SyncRecordKind kind,
  String prefix,
  Map<Object?, Object?> object,
) {
  for (final MapEntry(:key, :value) in object.entries) {
    final path = '$prefix$key';
    final field = _wireFieldsByPath[kind]![path];
    if (field == null) continue;
    if (!field.type.admits(value)) return path;
    if (!_isWireContainer(kind, path)) continue;
    for (final child in value is List ? value : [value]) {
      if (child is! Map) continue;
      final mistyped = _firstMistyped(kind, '$path.', child);
      if (mistyped != null) return mistyped;
    }
  }
  return null;
}

final Map<SyncRecordKind, Map<String, SyncWireField>> _wireFieldsByPath = {
  for (final MapEntry(:key, :value) in syncWireFields.entries)
    key: {for (final field in value) field.path: field},
};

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
