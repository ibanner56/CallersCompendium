import 'data_classification.dart';

/// The classification of every column the database persists, keyed by
/// `table.column` using the **SQL** names (as they appear in the schema, not
/// the Dart field names).
///
/// Adding a column without adding an entry here fails
/// `test/privacy/data_classification_coverage_test.dart`. That is the point:
/// the catalogue cannot silently fall behind the schema.
///
/// See `docs/dev/data-classification.md` for the rendered catalogue and for
/// guidance on choosing a classification.

/// Dance choreography and its structural metadata. Not about a person, and
/// shareable by design — a collection of dances is the thing users want to move
/// between devices, and the project's position is that choreography is not user
/// data.
const _choreography = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
);

/// Text the user wrote in their own glossary (#709): a compound figure's name,
/// definition, description, keywords and notes, and notes on shipped figures.
///
/// Classified by intent, as program notes ([_programNote]) and calling notes
/// ([_choreography]) are: it defines and annotates choreography, and is about
/// no person, so its subject is `none`. Residual risk, accepted as for every
/// freeform field: a user may type a name into it.
const _userGlossaryText = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  note:
      "The user's own words defining or annotating figures (#709). Classified "
      'by intent, as program notes and calling notes are: choreography '
      'reference, not about a person, so subject none (see "Freeform fields '
      'are classified by intent, not by content"). The subject is the '
      "implementer's call, following those precedents; appUser was rejected "
      'as giving no reason the text is about the user, and thirdParty as '
      'classifying by what a user might type. Shareable because the '
      'maintainer decided it travels like custom shorthands (#709, comments '
      'of 2026-08-06 and 2026-10-14): in backups, and in sync as the '
      'glossaryEntry and figureNote record kinds, once every attached device '
      'can read them (the capability gate, sync-spec §6.15).',
);

/// [_userGlossaryText], for an entry's own notes, which a share bundle leaves
/// out all the same.
const _userGlossaryNotes = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  notInShareFiles: true,
  note:
      "The user's own notes on a glossary entry (#709), classified as the "
      "entry's other text is (see user_glossary_entries.definition), for the "
      'same reasons. Shareable, so they travel in backups and sync, but a '
      'share bundle leaves them out (#1023, plan C12): it carries each of '
      "the sender's own figures its dances use, for someone else, and an "
      "entry's notes are the owner's own annotations, not part of the "
      "figure's definition. That omission is the implementer's call; "
      'carrying them was rejected as sending private annotations with a '
      'figure the recipient only needs to read the dances.',
);

/// An opaque surrogate key. Carries no meaning alone, but must travel for
/// relationships to survive a transfer.
const _key = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  isIdentity: true,
  note:
      'Opaque identifier; meaningless alone, required for relational integrity '
      'across a transfer.',
);

/// The shipped figure a note is about: a taxonomy move or alias id, the
/// note's identity. Not opaque, but public vocabulary about no one.
const _figureNoteSubject = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  isIdentity: true,
  note:
      'The id of the shipped figure (taxonomy move or alias) the note is '
      'about: public vocabulary shipped with the app, about no one. The '
      "note's identity, so it must travel for the note to reach its figure.",
);

/// A difficulty level's id: one of the fixed ids the app ships its levels
/// with, or a UUID for a level the user added. Not opaque, but about no one.
const _difficultyLevelId = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  isIdentity: true,
  note:
      'One of the fixed ids the app ships its difficulty levels with, or a '
      'UUID for a level the user added (sync-spec §4.3): about no one. The '
      "level's identity, so it must travel for dances to keep their level.",
);

/// A rebuildable index. Never transmitted: the receiving device recomputes it,
/// so sending it would be redundant as well as an extra copy to protect.
const _derivedIndex = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.derived,
  note: 'Rebuilt from authoritative columns on write; recomputed on arrival.',
);

/// A record stamp. Not about the user as a person, but about their activity;
/// must travel because ordering across devices is defined in terms of it.
/// An event rule's quantifier, count, scope and place in the caller's list
/// (#2340): how the caller plans their own programs.
const _eventRuleData = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.appUser,
  egress: EgressClass.shareable,
  note:
      'Part of an event rule (#2340): how many dances it allows and where in '
      'a program it counts, or its place in the caller\'s list. The '
      'caller\'s own planning data: syncs to their devices and is kept in '
      'backups, but left out of a shared program file and the PDF.',
);

const _recordStamp = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  note:
      'Record stamp, not author-supplied. Required for ordering across '
      'devices.',
);

/// An existence-transition stamp (`existence_at`) on every syncable kind.
///
/// A bare timestamp with no data subject: it records *when* a record last
/// crossed between existing and deleted, never who did it, from where, or on
/// which device. Classified `shareable` because the receiving device cannot
/// evaluate the existence rule at all without it — withholding it would not
/// protect anything, it would just make a deletion unresolvable and let deleted
/// records resurrect.
///
/// Deliberately its own entry rather than reusing [_recordStamp]. The two carry
/// the same three axis values today, but they answer different questions
/// (`updated_at`: which content is newer; `existence_at`: which existence
/// transition happened later) and a future change to one should not silently
/// move the other.
const _existenceStamp = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  note:
      'Existence-transition stamp. A bare timestamp with no data subject; must '
      'travel or a receiver cannot decide which of two disagreeing copies is '
      'the later existence decision, and deletions resurrect.',
);

/// Local repair bookkeeping. It identifies rows whose shareable text the
/// normalization pass could not yet rewrite — a natural key another row's
/// normalized form occupies, or a value that cannot be normalized at all; it is
/// not user content and has no meaning on another device.
const _normalisationRepairState = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.deviceScoped,
  note: 'Local collision-repair bookkeeping; never exported or synchronized.',
);

/// Device Sync protocol bookkeeping. These fields identify local state and
/// ordering, but carry no record content and have no meaning on another device.
const _syncBookkeeping = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.deviceScoped,
  note: 'Device Sync bookkeeping; never exported or synchronized.',
);

/// Another device's per-attachment id, as the store lists it. Kept only so the
/// manifest cached under it can be asked for again by `If-None-Match`.
const _syncPeerDeviceId = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.protocolIdentifier,
  note:
      "A peer's random per-attachment routing id, read from the store's "
      'device list and sent back to the same store in a manifest request '
      'path. It names no person and carries no user data, and it is never '
      "adopted as this device's own id. Kept only beside that peer's cached "
      'manifest; never backed up, exported or synchronized.',
);

/// The `ETag` a peer manifest was served with. The protocol sends it back in
/// `If-None-Match`, so it is not `deviceScoped`, whose "any route" is absolute.
const _syncPeerManifestEtag = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.protocolIdentifier,
  note:
      "The server's content hash of a peer manifest: an opaque validator the "
      'protocol returns, in If-None-Match, only to the server that issued it. '
      'It carries no user data — it is a hash of a body that server already '
      'holds — and it is never adopted as anything of this device\'s. Not '
      'deviceScoped, because that class is never transmitted by any route; a '
      'value the protocol must put on the wire takes this class instead '
      '(EgressClass.deviceScoped). Never backed up, exported or synchronized.',
);

/// A peer's last verified manifest, kept so a restart need not fetch it again.
const _syncPeerManifestBody = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.deviceScoped,
  note:
      "Record ids and content hashes another device published, as this device "
      "verified them, and that device's per-attachment id. It is never sent "
      'anywhere: it is the cached copy of what the server already serves. '
      'Never backed up, exported or synchronized.',
);

/// An opaque pending sync candidate. Its serialized record may contain
/// third-party data, but it is held locally until a user resolves the review.
const _syncCandidatePayload = DataClassification(
  term: DpvTerm.unclassifiedPersonal,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceScoped,
  note:
      'Opaque serialized sync candidate may contain third-party record content; '
      'held locally until review and never synchronized as queue state.',
);

/// An opaque tombstone payload that is intentionally retransmitted by sync.
const _syncTombstonePayload = DataClassification(
  term: DpvTerm.unclassifiedPersonal,
  subject: DataSubject.thirdParty,
  egress: EgressClass.shareable,
  note:
      'Opaque serialized tombstone may contain third-party record content; '
      'shareable because pending deletion retransmits it to sync peers.',
);

/// What a device keeps of a peer's record for a newer version of the app, and
/// shares back unchanged (spec §6.7).
///
/// Classified the most cautious way that can still travel: its content is
/// unknown to this build by definition — a field a newer version added, or one
/// it reclassified to share — so it may hold anything a record can, including
/// third-party data, and it must reach the sync store because sharing it back
/// is its whole purpose. Decided by Isaac (maintainer) in planning this
/// change: "if it was synced up, it can be synced down". It never leaves by
/// any other route: it is not part of a backup or an export.
const _syncRetainedPayload = DataClassification(
  term: DpvTerm.unclassifiedPersonal,
  subject: DataSubject.thirdParty,
  egress: EgressClass.shareable,
  note:
      'Opaque record content a newer app version added; unknown to this build, '
      'so it may contain third-party data. Shareable only because it is '
      'shared back to the sync store it came from, verbatim (maintainer '
      'decision, sync-spec §6.7); never backed up or exported.',
);

/// A soft-delete tombstone (`deleted_at`) on a syncable kind.
///
/// Same reasoning as `dances.deleted_at`, which has carried it since long
/// before Device Sync: absence never means deletion, so the tombstone itself
/// has to travel or a device that has not synced recently will resurrect
/// something the user deleted elsewhere. No data subject — it says a record
/// stopped existing, not anything about a person.
const _tombstone = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  note:
      'Soft-delete tombstone; see dances.deleted_at. Must travel, or a peer '
      'that has not synced recently resurrects a deleted record. Added to this '
      'kind.',
);

/// [_tombstone] for the user's glossary (#709), which sync carries behind the
/// capability gate.
const _glossaryTombstone = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  note:
      'Soft-delete tombstone; see dances.deleted_at. Sync carries it, held '
      'back with the live rows until every attached device can read the '
      'glossary (sync-spec §6.15); backups export live rows only.',
);

/// A freeform note attached to a person, place or source record.
///
/// Still classified as personal data — the field is unbounded and a user may
/// well have typed a phone number into it — but **shareable**: the maintainer
/// ruled these are the user's own words about their own collection, and that a
/// collection which loses its notes on transfer has lost something the user
/// cares about.
///
/// This pair is the registry design working as intended: category and egress
/// are independent axes, so a field can be personal data *and* travel, with the
/// reason recorded rather than implied.
///
/// Residual risk, accepted knowingly: a user who wrote "ask for Bob, 555-1234"
/// into a venue note will have that text travel with the note.
const _freeformNote = DataClassification(
  term: DpvTerm.unclassifiedPersonal,
  subject: DataSubject.thirdParty,
  egress: EgressClass.shareable,
  note:
      'Unbounded freeform text attached to a person, place or source. Personal '
      'data by category, shareable by decision (maintainer ruling: this is the '
      "user's own commentary on their own collection). May incidentally "
      'contain contact details the user typed there.',
);

/// Freeform text on a program or one of its slots: the evening's running notes
/// and a slot's own text (a break, a waltz, a reminder to the caller).
///
/// Same three axis values as [_choreography], and deliberately **not**
/// [_freeformNote], although the two are the same shape of unbounded text.
/// The registry classifies freeform fields by the field's *intent*, not by
/// what a user might type into it (`docs/dev/data-classification.md`, "Known
/// limitations": "Freeform fields are classified by intent, not by content").
/// A [_freeformNote] hangs off a person, place or source record and inherits
/// that record's subject; a program note hangs off an event plan, and its
/// intent is running order and choreography. Where a program does name a
/// third party — its caller, band, or a slot's guest caller — those are their
/// own columns, classified [_performerCredit]. The 2026 external audit read
/// the shape and asked why these two were not `thirdParty`; this note is the
/// answer. Maintainer decision: keep the by-intent classification.
const _programNote = DataClassification(
  term: DpvTerm.nonPersonal,
  subject: DataSubject.none,
  egress: EgressClass.shareable,
  note:
      'Freeform text attached to an event plan, not to a person, place or '
      'source, so it does not take _freeformNote\'s third-party subject. '
      'Classified by intent (running order, choreography), not by what a user '
      'might type — see "Freeform fields are classified by intent, not by '
      'content" in docs/dev/data-classification.md. Names on a program belong '
      'in programs.caller, programs.band and program_slots.guest_caller, which '
      'are third-party performer credits. Maintainer decision (2026 audit).',
);

/// A performer credit for a public event. Personal data about a third party,
/// classified [EgressClass.shareable] because an event\'s billing is already
/// public and a program without its caller and band is close to meaningless.
///
/// The maintainer ruled performer names shareable: see "Decisions on record" in
/// `docs/dev/data-classification.md`.
const _performerCredit = DataClassification(
  term: DpvTerm.name,
  subject: DataSubject.thirdParty,
  egress: EgressClass.shareable,
  note:
      'Performer credit for a public event. Shareable by maintainer decision: '
      'see "Decisions on record" in docs/dev/data-classification.md.',
);

/// Classification for every persisted column. See the file doc comment.
final Map<String, DataClassification> fieldClassifications = {
  // ---------------------------------------------------------------- dances --
  'dances.id': _key,
  'dances.title': _choreography,
  'dances.form': _choreography,
  'dances.formation_shape': _choreography,
  'dances.formation_detail': _choreography,
  'dances.formation_improper': _choreography,
  'dances.formation_fields_json': _choreography,
  'dances.progression': _choreography,
  'dances.phrase_structure': _choreography,
  'dances.figures_json': _choreography,
  'dances.hook': _choreography,
  'dances.calling_notes': _choreography,
  'dances.walkthrough': _choreography,
  'dances.meter': _choreography,
  'dances.musical_key': _choreography,
  'dances.alternate_titles': _choreography,
  'dances.barnes_reference': _choreography,
  'dances.tempo': _choreography,
  'dances.beats_per_bar': _choreography,
  'dances.square_kind': _choreography,
  'dances.repeat_order': _choreography,
  'dances.repeat_order_text': _choreography,
  'dances.new_partner': _choreography,
  'dances.new_partner_text': _choreography,
  'dances.singing': _choreography,
  'dances.free_form': _choreography,
  'dances.status': _choreography,
  'dances.level_id': _key,
  'dances.mixed_level': _choreography,
  'dances.mixer': _choreography,
  'dances.rating': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        "The caller's own curatorial star rating (1..5) of the dance: their "
        'opinion, not choreography, so the subject is the app user. Egress: '
        'own devices and backups yes, share files no. The app omits it from '
        'every dance and program share file (maintainer decision '
        'R2-out2-export, 2026-10-30), but Device Sync and Backup keep it. '
        'The one output the user sends on that carries it is the dances CSV '
        'export, which includes it by maintainer decision (#2332). '
        'Kept shareable rather than deviceLocal because deviceLocal data '
        'never syncs, although backups may include it, and the maintainer wants '
        'the rating to keep syncing; the share-file strip lives in the share bundle builders '
        '(sanitizeDanceForShare), not in the archive codec. Sync can still '
        'reach another person when a store is shared (ADR-004 storeAddress), '
        'so "travels in sync" is not "stays on my devices".',
  ),
  'dances.tunes_json': _choreography,
  'dances.composed_on': _choreography,
  'dances.interpreted_on': _choreography,
  'dances.revised_on': _choreography,
  'dances.created_at': _recordStamp,
  'dances.updated_at': _recordStamp,
  'dances.deleted_at': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'Soft-delete tombstone. Must travel, or a device that has not synced '
        'recently will resurrect a dance the user deleted elsewhere.',
  ),
  'dances.existence_at': _existenceStamp,

  // --------------------------------------------------- user_glossary_entries --
  // The user's own glossary (#709). Travels: the maintainer decided these
  // sync and back up like custom shorthands
  // (https://github.com/ibanner56/CallersCompendium/issues/709#issuecomment-5198798303,
  // https://github.com/ibanner56/CallersCompendium/issues/709#issuecomment-6177064546).
  // Synced as the glossaryEntry and figureNote record kinds, once every
  // attached device can read them (the capability gate, sync-spec §6.15).
  'user_glossary_entries.id': _key,
  'user_glossary_entries.kind': _choreography,
  'user_glossary_entries.name': _userGlossaryText,
  'user_glossary_entries.definition': _userGlossaryText,
  'user_glossary_entries.description': _userGlossaryText,
  'user_glossary_entries.keywords_json': _userGlossaryText,
  'user_glossary_entries.notes': _userGlossaryNotes,
  'user_glossary_entries.payload_json': const DataClassification(
    term: DpvTerm.unclassifiedPersonal,
    subject: DataSubject.thirdParty,
    egress: EgressClass.shareable,
    note:
        'The kind\'s payload: a compound\'s figures and parameters; a '
        'figure of your own\'s parameters, choice and flag labels, defaults '
        'and wording templates (#2996); or a term\'s dance form and source citation '
        '(#1023). Each kind also keeps keys a newer build wrote. The source '
        'citation, which a Caller\'s Companion import brings in (its '
        '`Source`, such as "Give and Take - Larry Jennings"), credits a '
        'published work and often its author by name: a choreographer or '
        'writer who never touches this app, so the column\'s subject is '
        'thirdParty, as published_sources.author\'s is. Its category is '
        'unclassified personal data, as published_sources.notes\' is, not a '
        'name: a citation is free text that mixes a title with an author. '
        'The rest of the payload is choreography about no person. '
        'Shareable, as that published credit is: public by definition, and '
        'the entry travels as the glossary text does. This is the '
        'implementer\'s call; keeping subject none was rejected because the '
        'glossary text\'s rule (classified by intent) gives the citation an '
        'intent to credit a person, and a column of its own for one optional '
        'string was rejected as out of proportion.',
  ),
  'user_glossary_entries.created_at': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'When the entry was first created; never moved by an edit. Travels so '
        'every device agrees which of two entries sharing a name is the newer '
        'one, the one flagged for rename (#709 consolidated spec, decision '
        '6). Judging "newer" by creation time, so that an edit cannot change '
        'which one is flagged, is the implementer\'s choice.',
  ),
  'user_glossary_entries.updated_at': _recordStamp,
  'user_glossary_entries.deleted_at': _glossaryTombstone,
  'user_glossary_entries.existence_at': _existenceStamp,

  // ------------------------------------------------------------ figure_notes --
  'figure_notes.figure_id': _figureNoteSubject,
  'figure_notes.notes': _userGlossaryText,
  'figure_notes.updated_at': _recordStamp,
  'figure_notes.deleted_at': _glossaryTombstone,
  'figure_notes.existence_at': _existenceStamp,

  // ------------------------------------------------------------- event_rules --
  // The caller's event rules (#2340). The id is an opaque key; every other
  // column is the caller's own planning data, classified as the issue
  // proposed and the maintainer approved (issue review, 2026-11-22).
  'event_rules.id': _key,
  'event_rules.saved_search_id': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    note:
        'Which of the caller\'s saved searches (#2325) an event rule (#2340) '
        'counts: an id, never a copy of the search. A saved search may name '
        'a choreographer (AuthorFilter); that is the saved search\'s own '
        'classification (saved_search: prefix), and the rule only references '
        'it. The caller\'s own planning data: syncs to their devices and '
        'is kept in backups, but left out of a shared program file and the '
        'PDF, which carry no rule data.',
  ),
  'event_rules.quantifier': _eventRuleData,
  'event_rules.count': _eventRuleData,
  'event_rules.scope': _eventRuleData,
  'event_rules.nickname': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    note:
        'The nickname the caller gave one of their event rules (#2341), or '
        'NULL: a short name shown above the rule\'s sentence and matched by '
        'the rule picker\'s search. Free text the caller writes about their '
        'own planning, classified as the issue proposed and the maintainer '
        'approved (issue review, 2026-11-22): egress as the rest of '
        'event_rules, so it syncs and is kept in backups, but is left out of '
        'a shared program file and the PDF.',
  ),
  'event_rules.position': _eventRuleData,
  'event_rules.updated_at': _recordStamp,
  'event_rules.deleted_at': _tombstone,
  'event_rules.existence_at': _existenceStamp,

  // ------------------------------------------------------ difficulty_levels --
  'difficulty_levels.id': _difficultyLevelId,
  'difficulty_levels.label': _choreography,
  'difficulty_levels.position': _choreography,
  'difficulty_levels.updated_at': _recordStamp,
  'difficulty_levels.deleted_at': _tombstone,
  'difficulty_levels.existence_at': _existenceStamp,

  // -------------------------------------------------------- choreographers --
  'choreographers.id': _key,
  'choreographers.name': const DataClassification(
    term: DpvTerm.name,
    subject: DataSubject.thirdParty,
    egress: EgressClass.shareable,
    note:
        'Personal data about a third party, shareable deliberately: '
        'authorship credit is the reason the field exists, and it is already '
        'published wherever the dance is published. Publication is why we may '
        'carry it, not a reason it stops being personal data — the same '
        'position library catalogues take on author names. See "Decisions on '
        'record" in docs/dev/data-classification.md for the citation.',
  ),
  'choreographers.website': const DataClassification(
    term: DpvTerm.websiteUrl,
    subject: DataSubject.thirdParty,
    egress: EgressClass.shareable,
    note: 'A public page the author chose to publish.',
  ),
  'choreographers.notes': _freeformNote,
  'choreographers.email': const DataClassification(
    term: DpvTerm.emailAddress,
    subject: DataSubject.thirdParty,
    egress: EgressClass.deviceLocal,
    note:
        'Private contact data for someone who does not use this app. This '
        'registry replaces the prose rule that lived on Choreographer.email.',
  ),
  'choreographers.location': const DataClassification(
    term: DpvTerm.locality,
    subject: DataSubject.thirdParty,
    egress: EgressClass.deviceLocal,
    note: 'Freeform locality, e.g. "Portland, OR".',
  ),
  'choreographers.deceased': const DataClassification(
    term: DpvTerm.deceasedFlag,
    subject: DataSubject.thirdParty,
    egress: EgressClass.deviceLocal,
    note: 'Personal data about someone who cannot exercise any rights over it.',
  ),
  'choreographers.updated_at': _recordStamp,
  'choreographers.deleted_at': _tombstone,
  'choreographers.existence_at': _existenceStamp,

  // ---------------------------------------------------------------- venues --
  // Split deliberately: a hall's identity is public, its address book is not.
  'venues.id': _key,
  'venues.name': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'A hall or grange — an organisation, not a person. Shareable so a '
        'program keeps a readable venue after a transfer.',
  ),
  'venues.website': const DataClassification(
    term: DpvTerm.websiteUrl,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note: "The venue's own public page.",
  ),
  'venues.event_name': _choreography,
  'venues.generic_schedule': _choreography,
  'venues.time': _choreography,
  'venues.price': _choreography,
  'venues.sponsor': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'An organisation underwriting a series — part of the venue\'s public '
        'identity (maintainer ruling). Free text, so it can hold a personal '
        'name, but unlike a custom field its meaning is fixed and known.',
  ),
  'venues.address1': _contactStreet,
  'venues.address2': _contactStreet,
  'venues.city': _contactCity,
  'venues.state_prov': _contactRegion,
  'venues.country': _contactCountry,
  'venues.postal_code': _contactPostal,
  'venues.plus4': _contactPostal,
  'venues.notes': _freeformNote,
  'venues.contact1_name': _contactName,
  'venues.contact1_phone': _contactPhone,
  'venues.contact1_email': _contactEmail,
  'venues.contact2_name': _contactName,
  'venues.contact2_phone': _contactPhone,
  'venues.contact2_email': _contactEmail,
  'venues.updated_at': _recordStamp,
  'venues.deleted_at': _tombstone,
  'venues.existence_at': _existenceStamp,

  // -------------------------------------------------------------- programs --
  'programs.id': _key,
  'programs.title': _choreography,
  'programs.event_date': _choreography,
  'programs.venue': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note: 'Free-text venue label, not an address. Coexists with venue_id.',
  ),
  'programs.venue_id': _key,
  'programs.band': _performerCredit,
  'programs.caller': _performerCredit,
  'programs.dancer_level': _choreography,
  'programs.notes': _programNote,
  'programs.status': _choreography,
  'programs.hide_alternates': _choreography,
  'programs.dialect_name': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'Name of a dialect from the caller\'s own library (user-authored '
        'text, like custom_dialects and active_dialect_ref, which are '
        'classified the same way). It names the caller\'s wording choice, '
        'not a venue contact or choreographer, so the subject is the app '
        'user. A soft by-name reference: a name that does not resolve on '
        'another device silently falls back to that device\'s app dialect. '
        'Egress: own devices and backups yes, share files no (the app omits '
        'it from program share files, maintainer decision R2-out2-export, '
        '2026-10-30; sanitizeProgramForShare). Kept shareable because '
        'deviceLocal would stop sync.',
  ),
  'programs.pay_minor_units': const DataClassification(
    term: DpvTerm.income,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'What the caller is paid for the program (DPV pd:Income). The '
        'subject is the app user: it is their own earnings, not a fact about '
        'the venue, band or any other third party. Egress: own devices and '
        'backups yes, share files no. It follows the caller to their other '
        'devices (Device Sync) and into their own archive and backup, but '
        'the app omits it from program share files and Export JSON '
        '(maintainer decision R2-out2-export, 2026-10-30; '
        'sanitizeProgramForShare). It is never part of the shared set-list '
        'text or PDF. Besides the backup, the one export that carries it is '
        'the programs CSV export (#2333; sanitizeProgramForCsv), by ruling 2 '
        '(maintainer, feature triage, 2026-11-22), and only while the caller '
        'shows pay (show_program_pay, #2355). Kept shareable rather than '
        'deviceLocal because deviceLocal data never syncs, although backups '
        'may include it, and the pay must keep syncing. Sync can '
        'still reach another person when a store is shared (ADR-004 '
        'storeAddress), so "travels in sync" is not "stays on my devices".',
  ),
  'programs.pay_currency': const DataClassification(
    term: DpvTerm.income,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'ISO 4217 code that programs.pay_minor_units is denominated in; '
        'meaningless without it, so it carries the same classification, '
        'including the share-file omission (sanitizeProgramForShare) and '
        'the programs CSV export that carries it (#2333).',
  ),
  // When the public event happens (#2350), like programs.event_date: the
  // dance's start and end, and the beginner lesson before it.
  'programs.start_minute': _choreography,
  'programs.end_minute': _choreography,
  'programs.lesson_minute': _choreography,
  'programs.arrival_minute': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    note:
        'When the caller needs to be at the hall for the program (#2350), as '
        'minutes after midnight. Unlike the other three times it is about '
        'the caller, not the public event, so the subject is the app user; '
        'it is a time of day, not a location, so non-personal. Egress: '
        'Device Sync and backups carry it, and so do program share files, '
        'because a guest caller receiving the program needs it too (issue '
        'drafting call, approved with #2350). The set-list text and the PDF '
        'leave it out: they are made for other people, and the maintainer '
        'ruled that Arrive by stays out of the PDF but in the caller\'s own '
        'calendar export (2026-11-22, #2350), whose event notes carry it.',
  ),
  'programs.created_at': _recordStamp,
  'programs.updated_at': _recordStamp,
  'programs.deleted_at': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note: 'Soft-delete tombstone; see dances.deleted_at.',
  ),
  'programs.existence_at': _existenceStamp,
  'programs.archived_at': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'When the caller archived the program (schema v42); NULL means not '
        'archived. A lifecycle stamp like programs.deleted_at, classified the '
        'same way: it says when the program left the list, not anything about '
        'a person. Egress: own devices and backups yes, share files no (the '
        'maintainer chose "sync and backups keep it, share files drop it" '
        'when archiving was added, 2026-11-18, recorded in #2218; '
        'sanitizeProgramForShare), so a '
        'recipient always gets an unarchived program. Kept shareable because '
        'deviceLocal would stop sync.',
  ),
  'programs.calendar_event_key': const DataClassification(
    term: DpvTerm.unclassifiedPersonal,
    subject: DataSubject.thirdParty,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'The calendar event a program was imported from (#2352, schema v42): '
        'a SHA-256 digest of the event\'s UID and recurrence id, never the '
        'UID itself; NULL for a program not imported from a calendar. Possibly '
        'personal and third-party because UIDs are minted by whoever\'s '
        'calendar software created the event: most are opaque, but some '
        'generators build them from an email address or host name, and a '
        'digest of such a value is pseudonymous, still personal data. Storing '
        'the digest means the address itself is never stored. Shareable so '
        'Device Sync carries it and the caller\'s other devices do not offer '
        'the same event again; kept in the caller\'s own backups; stripped '
        'from share files (sanitizeProgramForShare), like pay, since a '
        'recipient has no use for it. Classification proposed by Claude and '
        'approved with the issue (maintainer, issue review, 2026-11-22).',
  ),
  'programs.calendar_event_fingerprint': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'What the calendar import last wrote from an event (#2354, schema '
        'v42): truncated hashes of its title, date, venue label (the stored '
        'venue), '
        'and start and end times, all of which are already stored on the '
        'program. Shareable '
        'so another device applies the same untouched test; stripped from '
        'share files (sanitizeProgramForShare), since a recipient has no such '
        'calendar. Classification proposed by Claude and approved with the '
        'issue (maintainer, issue review, 2026-11-22).',
  ),
  'programs.calendar_written_at': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'The updated_at the calendar import last wrote (#2354, schema v42), '
        'classified like the record stamps: it says when, not who. Shareable '
        'so another device applies the same untouched test; stripped from '
        'share files (sanitizeProgramForShare).',
  ),
  'programs.event_rule_ids': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'The event rules (#2340) the caller applied to this program, as a '
        'JSON array of event_rules ids. The caller\'s own planning data, '
        'classified as the issue proposed and the maintainer approved (issue '
        'review, 2026-11-22): syncs as a top-level field of the program '
        'record and is kept in backups, but stripped from a shared program '
        'file (sanitizeProgramForShare) and never in the PDF.',
  ),
  'programs.calendar_flag': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'Why the calendar flags the program (#2354, schema v42): cancelled, '
        'missing, or NULL. A label about the program, not a person. Shareable '
        'so the flag shows on every device; stripped from share files '
        '(sanitizeProgramForShare), since a recipient has no such calendar. '
        'Classified like choreography fields, as the issue proposed and the '
        'maintainer approved (issue review, 2026-11-22).',
  ),
  'programs.calendar_feed_digest': const DataClassification(
    term: DpvTerm.unclassifiedPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'Which calendar the program was imported from (pre-release audit '
        'finding E1-01, schema v42), so an import compares a program only '
        'with its own calendar and never labels one from another calendar '
        'cancelled or missing; NULL for a program not imported from a '
        'calendar, which is never compared. The value is a 128-bit salt drawn '
        'at random for each program and the first 128 bits of HMAC-SHA256, '
        'keyed with that salt, of the calendar address in a normal form '
        '(trimmed, webcal:// read as https://, scheme and host lower-cased, '
        'as Uri reads it; the path keeps its case), in hex; the import recomputes it with the '
        'program\'s own salt over the address it fetched and compares. '
        'Threat: the address is a secret (a private calendar\'s address holds '
        'an access token, which is why calendar_feed_url stays on the device '
        'and out of backups), and this column goes where the address does '
        'not: the sync server, which holds bodies as sent, the caller\'s other '
        'devices, anyone the caller gives the sync ID to (a co-caller sharing '
        'the library), and backup files. From it, nobody can recover the address or '
        'its token, or tell that two programs, or two libraries, came from '
        'the same calendar, because each program\'s salt differs. Someone who '
        'holds it and already knows or guesses an exact address, in practice '
        'a public calendar\'s, can confirm that a program came from that '
        'calendar, one program at a time; the program\'s own title, date and '
        'venue usually say as much. Personal data about the app user for that '
        'reason: it is linkable to their calendar by whoever has the address. '
        'Shareable so Device Sync carries it and every device judges alike; '
        'kept in the caller\'s own backups; stripped from share files and the '
        'programs CSV with the event key (sanitizeProgramForCsv), since a '
        'recipient has no such calendar. Rejected: a plain or library-wide '
        'hash, which would link programs and libraries; and an HMAC keyed by '
        'the sync ID, the one value a library\'s devices share, which is no '
        'secret by the maintainer\'s ruling (sync_id), reaches the server with '
        'every request, does not exist on a device that does not sync, and '
        'would change with the store, silently switching the judgement off. '
        'The column is the maintainer\'s decision (audit decision sheet, '
        'question 7); the construction and this classification were proposed '
        'by Claude and approved by the maintainer (audit decision sheet, '
        'question 49, 2026-11-28).',
  ),

  // --------------------------------------------------------- program_slots --
  'program_slots.id': _key,
  'program_slots.program_id': _key,
  'program_slots.position': _choreography,
  'program_slots.dance_id': _key,
  'program_slots.text': _programNote,
  'program_slots.is_purged_dance': _choreography,
  'program_slots.is_alt': _choreography,
  'program_slots.guest_caller': _performerCredit,
  'program_slots.walkthrough_minutes': _choreography,
  'program_slots.dance_minutes': _choreography,
  'program_slots.performed_at': _choreography,
  'program_slots.placeholder_search_id': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.shareable,
    notInShareFiles: true,
    note:
        'The saved search an unfilled placeholder slot is to be filled from '
        '(#2338, schema v42): the id of one of the caller\'s own saved '
        'searches (a saved_search: settings value), NULL on every other slot. '
        'The caller\'s own configuration, so the subject is the app user; an '
        'id, not a person, so non-personal. Shareable so Device Sync carries '
        'it and Fill works on the caller\'s other devices, and kept in their '
        'backups. Dropped from a shared program file '
        '(sanitizeProgramForShare) and absent from the set-list text and the '
        'PDF, which carry only the slot\'s label, because the recipient '
        'cannot hold the caller\'s saved searches. Classification proposed by '
        'Claude and approved with the issue (maintainer, issue review, '
        '2026-11-22).',
  ),

  // ----------------------------------------------------- published_sources --
  'published_sources.id': _key,
  'published_sources.title': _choreography,
  'published_sources.author': const DataClassification(
    term: DpvTerm.name,
    subject: DataSubject.thirdParty,
    egress: EgressClass.shareable,
    note: 'Published authorship credit; public by definition.',
  ),
  'published_sources.year': _choreography,
  'published_sources.url': const DataClassification(
    term: DpvTerm.websiteUrl,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'published_sources.notes': _freeformNote,
  'published_sources.updated_at': _recordStamp,
  'published_sources.deleted_at': _tombstone,
  'published_sources.existence_at': _existenceStamp,

  // ---------------------------------------------------------- joins, tags --
  'dance_authors.dance_id': _key,
  'dance_authors.choreographer_id': _key,
  'dance_authors.position': _choreography,
  'dance_interpreters.dance_id': _key,
  'dance_interpreters.choreographer_id': _key,
  'dance_interpreters.position': _choreography,
  'dance_tags.dance_id': _key,
  'dance_tags.tag_id': _key,
  'tags.id': _key,
  'tags.name': _choreography,
  'tags.color': _choreography,
  'tags.updated_at': _recordStamp,
  'tags.deleted_at': _tombstone,
  'tags.existence_at': _existenceStamp,
  'dance_sources.dance_id': _key,
  'dance_sources.source_id': _key,
  'dance_sources.page': _choreography,
  'dance_sources.number': _choreography,
  'dance_sources.position': _choreography,
  'dance_links.id': _key,
  'dance_links.dance_id': _key,
  'dance_links.kind': _choreography,
  'dance_links.transitive': _choreography,
  'dance_links.url': const DataClassification(
    term: DpvTerm.websiteUrl,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note: 'Citation or video link attached to a dance.',
  ),
  'dance_links.target_dance_id': _key,
  'dance_links.label': _choreography,

  // --------------------------------------------------------- custom fields --
  'custom_field_defs.id': _key,
  'custom_field_defs.key': _choreography,
  'custom_field_defs.label': _choreography,
  'custom_field_defs.type': _choreography,
  'custom_field_defs.choices_json': _choreography,
  'custom_field_defs.show_in_list': _choreography,
  'custom_field_defs.searchable': _choreography,
  'custom_field_defs.shareable': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'Per-field flag: whether this field and its values may travel in a '
        'shared archive. Classified shareable because the flag is carried on '
        'the defs that *are* emitted in share mode and is preserved in the '
        "owner's full-fidelity backup mode. Share mode omits definitions whose "
        'flag is false and their values; backup mode includes both so restore '
        'can reproduce the setting. This is the only field that directly '
        'controls egress of another field (custom_field_values.value_text). '
        'Added in #780; backup preservation fixed in #1037.',
  ),
  'custom_field_defs.updated_at': _recordStamp,
  'custom_field_defs.deleted_at': _tombstone,
  'custom_field_defs.existence_at': _existenceStamp,
  'custom_field_values.dance_id': _key,
  'custom_field_values.field_id': _key,
  'custom_field_values.value_text': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'Holds either unbounded free text or a user-defined choice value, for '
        'a field the user invented and named. Shareable by maintainer ruling: '
        'custom fields are core collection data. Egress in share mode is '
        'conditional on the field definition\'s shareable flag '
        '(custom_field_defs.shareable, added in #780): when shareable = false, '
        'neither this field def nor its values are emitted. Full-fidelity backup '
        'mode preserves the field and values regardless of that flag so restore '
        'does not lose owner data (fixed in #1037). The one-time disclosure '
        'notice on field creation (obligation 1) and the per-field exclusion '
        'control (obligation 2) were both implemented in #780.',
  ),
  'custom_field_values.value_num': _choreography,

  // ---------------------------------------------------------- derived index --
  'dance_figures.dance_id': _derivedIndex,
  'dance_figures.idx': _derivedIndex,
  'dance_figures.group_idx': _derivedIndex,
  'dance_figures.move': _derivedIndex,
  'dance_figures.beats': _derivedIndex,
  'dance_figures.progression': _derivedIndex,
  'dance_figures.params_json': _derivedIndex,
  'dance_figures.canonical_text': _derivedIndex,
  'dance_figures.section': _derivedIndex,

  // The FTS5 full-text index. Not a drift-typed table (created as raw SQL in
  // database.dart), so the coverage test reads its columns back with
  // pragma_table_info. Every column is a projection of shareable dance content
  // — but it is rebuilt wholesale on arrival, so none of it is transmitted.
  'dance_fts.dance_id': _derivedIndex,
  'dance_fts.title': _derivedIndex,
  'dance_fts.authors': _derivedIndex,
  'dance_fts.hook': _derivedIndex,
  'dance_fts.notes': _derivedIndex,
  'dance_fts.figures_text': _derivedIndex,
  'dance_fts.custom_values': _derivedIndex,
  'dance_fts.sources': _derivedIndex,
  'dance_substring_fts.dance_id': _derivedIndex,
  'dance_substring_fts.title': _derivedIndex,
  'dance_substring_fts.authors': _derivedIndex,
  'dance_substring_fts.hook': _derivedIndex,
  'dance_substring_fts.notes': _derivedIndex,
  'dance_substring_fts.figures_text': _derivedIndex,
  'dance_substring_fts.custom_values': _derivedIndex,
  'dance_substring_fts.sources': _derivedIndex,

  // ------------------------------------------------------------ provenance --
  'provenance.dance_id': _key,
  'provenance.source': _choreography,
  'provenance.external_id': _choreography,
  'provenance.imported_at': _recordStamp,
  'provenance.permission': _choreography,
  'provenance.license': _choreography,
  'provenance.source_version': _choreography,
  'program_provenance.program_id': _key,
  'program_provenance.source': _choreography,
  'program_provenance.external_id': _choreography,
  'program_provenance.imported_at': _recordStamp,
  'program_provenance.permission': _choreography,
  'program_provenance.license': _choreography,
  'program_provenance.source_version': _choreography,
  'venue_provenance.venue_id': _key,
  'venue_provenance.source': _choreography,
  'venue_provenance.external_id': _choreography,
  'venue_provenance.imported_at': _recordStamp,
  'venue_provenance.permission': _choreography,
  'venue_provenance.license': _choreography,
  'venue_provenance.source_version': _choreography,
  // Import history is device-local because it reveals which published
  // collections the app user chose to keep, rather than collection content.
  'collection_import_events.collection_id': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.deviceLocal,
    note:
        'Published collection import history reveals the app user’s interests; '
        'it is not collection content and must remain on this device.',
  ),
  'collection_import_events.version': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.deviceLocal,
    note:
        'Published collection import history reveals the app user’s interests; '
        'it is not collection content and must remain on this device.',
  ),
  'collection_import_events.archive_digest': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.deviceLocal,
    note:
        'The digest identifies the specific published archive the app user '
        'imported and is retained only as local import history.',
  ),
  'collection_import_events.imported_at': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.deviceLocal,
    note:
        'The timestamp records the app user’s import activity and is retained '
        'only as local import history.',
  ),

  // ------------------------------------------------------- settings, cache --
  'settings.key': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'The settings table is a key/value store; classifying the column '
        'says nothing about an individual preference. Per-key classification '
        'lives in settings_registry.dart, beside this file.',
  ),
  'settings.value_json': const DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.appUser,
    egress: EgressClass.deviceLocal,
    note:
        'Opaque JSON whose meaning depends on the key. Device-local at this '
        'layer so a blanket sync of the settings table cannot happen by '
        'accident; per-key rules decide what actually travels.',
  ),
  // The three sync stamps, added in #898. Classified `shareable` even though
  // `value_json` beside them is `deviceLocal`, and the difference is the point:
  // `value_json`'s device-local class is what stops the settings *table* being
  // synced wholesale, while the per-key classification in
  // `settings_registry.dart` decides which keys travel at all. For a key that
  // does travel, these three are ordinary record metadata that must accompany
  // it — a setting blob without its `updated_at` cannot be merged, and one
  // without `deleted_at`/`existence_at` cannot express that the user cleared
  // the preference, which is the whole reason `SettingsRepository.remove`
  // stopped being a hard delete. None of the three carries the value, so
  // classifying them shareable discloses only that a key changed or went away
  // at some instant, for a key the per-key gate has already admitted.
  'settings.updated_at': _recordStamp,
  'settings.deleted_at': _tombstone,
  'settings.existence_at': _existenceStamp,
  'normalisation_skips.table_name': _normalisationRepairState,
  'normalisation_skips.column_name': _normalisationRepairState,
  'normalisation_skips.record_id': _normalisationRepairState,
  'baseline_state.id': _syncBookkeeping,
  'baseline_state.epoch': _syncBookkeeping,
  'baseline_state.published_manifest_hash': _syncBookkeeping,
  'baseline_state.published_verified_at': _syncBookkeeping,
  'baseline_entries.kind': _syncBookkeeping,
  'baseline_entries.record_id': _syncBookkeeping,
  'baseline_entries.wire_hash': _syncBookkeeping,
  'baseline_entries.body_hash': _syncBookkeeping,
  'id_aliases.kind': _syncBookkeeping,
  'id_aliases.losing_id': _syncBookkeeping,
  'id_aliases.surviving_id': _syncBookkeeping,
  'pending_deletions.kind': _syncBookkeeping,
  'pending_deletions.record_id': _syncBookkeeping,
  'pending_deletions.tombstoned_at': _syncBookkeeping,
  'pending_deletions.tombstone_hash': _syncBookkeeping,
  'pending_deletions.tombstone_blob': _syncTombstonePayload,
  'retained_sync_fields.kind': _syncBookkeeping,
  'retained_sync_fields.record_id': _syncBookkeeping,
  'retained_sync_fields.whole_record': _syncBookkeeping,
  'retained_sync_fields.payload': _syncRetainedPayload,
  'peer_manifests.peer_id': _syncPeerDeviceId,
  'peer_manifests.epoch': _syncBookkeeping,
  'peer_manifests.etag': _syncPeerManifestEtag,
  'peer_manifests.body': _syncPeerManifestBody,
  'review_queue.kind': _syncBookkeeping,
  'review_queue.record_id': _syncBookkeeping,
  'review_queue.counterpart_id': _syncBookkeeping,
  'review_queue.reason': _syncBookkeeping,
  'review_queue.candidate_blob': _syncCandidatePayload,
  'review_queue.candidate_hash': _syncBookkeeping,
  'review_queue.local_hash': _syncBookkeeping,
  'review_queue.queued_at': _syncBookkeeping,
  'published_records.kind': _syncBookkeeping,
  'published_records.record_id': _syncBookkeeping,
};

/// Tables with at least one column classified as Device Sync bookkeeping.
///
/// Writes to these tables are the sync engine's own state, not user edits, so
/// they must never schedule a sync pass. "Any column", not "every column":
/// `pending_deletions` and `review_queue` also hold payload columns with their
/// own classification. Derived by identity with the private classification, so
/// a table gains or loses membership by changing the registry alone.
final Set<String> syncBookkeepingTables = {
  for (final entry in fieldClassifications.entries)
    if (identical(entry.value, _syncBookkeeping))
      entry.key.substring(0, entry.key.indexOf('.')),
};

/// Shared by the five postal-address constants below (seven `venues` columns).
const _venueAddressNote =
    'A venue\'s postal address, classified third-party like the venue\'s '
    'contacts: the people it identifies never use this app and cannot consent '
    'to a transfer. Never reaches Device Sync or other project-operated '
    'infrastructure, which carries only fields classified shareable. A program '
    'share file, Export JSON or PDF always clears it, with no opt-in '
    '(sanitizeVenueForShare, after issue #853 found shares carrying it). One '
    'narrower exception, decided by the maintainer (issue draft review, '
    '2026-11-22, #2351): in the calendar (.ics) export only, the address goes '
    'into the event location when the user ticks "Include the venue\'s '
    'address" for that one export. It is unticked by default and nothing is '
    'remembered for the next export. The tick is the user\'s consent, not the '
    'venue\'s, which is why the subject stays third-party. Otherwise only the '
    'owner\'s own full backup holds it.';

const _contactStreet = DataClassification(
  term: DpvTerm.street,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueAddressNote,
);
const _contactCity = DataClassification(
  term: DpvTerm.city,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueAddressNote,
);
const _contactRegion = DataClassification(
  term: DpvTerm.region,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueAddressNote,
);
const _contactCountry = DataClassification(
  term: DpvTerm.country,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueAddressNote,
);
const _contactPostal = DataClassification(
  term: DpvTerm.postalCode,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueAddressNote,
);

/// Shared by the six `venues.contact*` columns: one of the two recorded
/// exceptions to [EgressClass.deviceLocal], kept as a note rather than a new egress class
/// (post-audit finding flows-9; the maintainer stated no preference, and the
/// note was the sweep's call because it changes no behaviour).
const _venueContactConsentNote =
    'One exception to device-local: when the user exports or shares a program '
    '(PDF, JSON or .ccshare) whose venue has contacts, a dialog lists each '
    'populated contact field unticked, and only the fields ticked there go to '
    'the recipient, with the user\'s explicit consent for that one export '
    '(sanitizeVenueForShare). Nothing is remembered for the next export, and '
    'the field still never reaches Device Sync or other project-operated '
    'infrastructure. Allowed because a program handed to another organiser '
    'is often unusable without the hall contact, and only the user knows '
    'whether that person expects to be passed on. The tick is the user\'s '
    'consent, not the contact\'s, which is why the subject stays third-party '
    'and nothing is ticked by default.';

const _contactName = DataClassification(
  term: DpvTerm.name,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueContactConsentNote,
);
const _contactPhone = DataClassification(
  term: DpvTerm.telephoneNumber,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueContactConsentNote,
);
const _contactEmail = DataClassification(
  term: DpvTerm.emailAddress,
  subject: DataSubject.thirdParty,
  egress: EgressClass.deviceLocal,
  note: _venueContactConsentNote,
);
