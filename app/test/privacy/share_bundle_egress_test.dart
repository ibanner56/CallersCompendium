/// Egress ratchets for the program and dance share bundles (issue #853;
/// pre-release audit finding PRIV-06).
///
/// The privacy registry
/// (`packages/compendium_core/lib/src/privacy/field_registry.dart`) says which
/// columns may leave the device, and until now **nothing checked it at the
/// boundary**: the two tests under `packages/compendium_core/test/privacy/` are
/// a *coverage* ratchet ("every schema column has an entry") and a doc-render
/// test. Neither looks at what an export actually emits, which is how seven
/// venue address columns and `choreographers.deceased` — all classified
/// [EgressClass.deviceLocal] — shipped in every `.ccshare` bundle.
///
/// This test closes that gap for the share bundle, the surface that emits whole
/// entity records off-device. It derives its expectations from the registry
/// rather than from a hand-written list, so a **new** non-`shareable` column
/// cannot be added and quietly serialized: [_probes] must cover it, and the
/// export must not carry it.
///
/// Precedent: `packages/compendium_core/test/privacy/
/// data_classification_coverage_test.dart` — same shape (enumerate the real
/// artefact, diff against a declared set, fail with a paste-ready list).
///
/// There is deliberately **no exclusion list**. Every non-`shareable` column in
/// an archive-carried table must be absent from the export, with nothing carved
/// out; a field that genuinely should travel belongs in the registry as
/// `shareable`, with its reason, rather than in a carve-out here.
///
/// A second group, run first, does the same for the `shareable` columns the
/// registry marks [DataClassification.notInShareFiles]: Device Sync and
/// backups carry them, but no share bundle may. Its probes are reconciled
/// against the flag, so a newly flagged column fails here until a probe finds
/// it absent from every share bundle that carries its record: the program and
/// slot columns from the program bundle, a dance's rating and a figure's notes
/// from both (pre-release audit finding PRIV-06; decision sheet question 70).
///
/// Scope note: the six `venues.contact*` columns are opt-in, not never-share.
/// The guard exports with **no** consent granted (the default), which is the
/// state the boundary must hold unconditionally; the opt-in path is asserted
/// separately at the end.
library;

import 'dart:convert';

import 'package:compendium_app/src/export/dance_share_bundle.dart';
import 'package:compendium_app/src/export/program_pdf.dart';
import 'package:compendium_app/src/export/program_share_bundle.dart';
import 'package:compendium_app/src/export/share_sanitization.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// The database tables whose rows a [CompendiumArchive] carries verbatim.
///
/// A non-`shareable` column in any of these can reach an export, so all of them
/// are reconciled against [_probes] below. Tables outside this set (settings,
/// caches, derived indexes) have no archive representation.
const _archiveTables = {
  'programs',
  'program_slots',
  'dances',
  'choreographers',
  'venues',
  // The user's own new figures the dances use (#1023, `userFigures`). Every
  // column is `shareable`, so nothing here needs a probe; a figure's notes
  // are left out of a bundle all the same, and the notInShareFiles group
  // below has a probe for them.
  'user_glossary_entries',
};

/// How one non-`shareable` column is detected in the emitted JSON.
///
/// [entityList] is the archive's top-level array the column's row lands in, and
/// [leaked] answers "does this emitted entity still carry the field?" — which is
/// not always key presence: the codec emits `deceased` unconditionally as a
/// bool, so for that one the question is whether the value is still `true`.
class _Probe {
  const _Probe(this.entityList, this.leaked, this.populate);

  final String entityList;

  /// True when [entity] still carries this field's real value.
  final bool Function(Map<String, Object?> entity) leaked;

  /// The distinctive value the fixture stores in this field, so a probe that
  /// fires is unambiguous and a probe that cannot fire is detectable.
  final Object Function() populate;
}

/// Registry column -> how to detect it in the export. Reconciled against the
/// registry below, so it cannot fall behind.
final Map<String, _Probe> _probes = {
  'choreographers.email': _Probe(
    'choreographers',
    (e) => e.containsKey('email'),
    () => 'leak-choreographer-email@example.com',
  ),
  'choreographers.location': _Probe(
    'choreographers',
    (e) => e.containsKey('location'),
    () => 'LEAK_CHOREOGRAPHER_LOCATION',
  ),
  // Non-nullable bool, emitted unconditionally by the codec: redaction means
  // `false`, so the key's presence is not the leak — a `true` value is.
  'choreographers.deceased': _Probe(
    'choreographers',
    (e) => e['deceased'] == true,
    () => true,
  ),
  'venues.address1': _Probe(
    'venues',
    (e) => e.containsKey('address1'),
    () => 'LEAK_VENUE_ADDRESS1',
  ),
  'venues.address2': _Probe(
    'venues',
    (e) => e.containsKey('address2'),
    () => 'LEAK_VENUE_ADDRESS2',
  ),
  'venues.city': _Probe(
    'venues',
    (e) => e.containsKey('city'),
    () => 'LEAK_VENUE_CITY',
  ),
  'venues.state_prov': _Probe(
    'venues',
    (e) => e.containsKey('stateProv'),
    () => 'LEAK_VENUE_STATEPROV',
  ),
  'venues.country': _Probe(
    'venues',
    (e) => e.containsKey('country'),
    () => 'LEAK_VENUE_COUNTRY',
  ),
  'venues.postal_code': _Probe(
    'venues',
    (e) => e.containsKey('postalCode'),
    () => 'LEAK_VENUE_POSTALCODE',
  ),
  'venues.plus4': _Probe(
    'venues',
    (e) => e.containsKey('plus4'),
    () => 'LEAK_VENUE_PLUS4',
  ),
  'venues.contact1_name': _Probe(
    'venues',
    (e) => e.containsKey('contact1Name'),
    () => 'LEAK_VENUE_CONTACT1NAME',
  ),
  'venues.contact1_phone': _Probe(
    'venues',
    (e) => e.containsKey('contact1Phone'),
    () => 'LEAK_VENUE_CONTACT1PHONE',
  ),
  'venues.contact1_email': _Probe(
    'venues',
    (e) => e.containsKey('contact1Email'),
    () => 'leak-venue-contact1@example.com',
  ),
  'venues.contact2_name': _Probe(
    'venues',
    (e) => e.containsKey('contact2Name'),
    () => 'LEAK_VENUE_CONTACT2NAME',
  ),
  'venues.contact2_phone': _Probe(
    'venues',
    (e) => e.containsKey('contact2Phone'),
    () => 'LEAK_VENUE_CONTACT2PHONE',
  ),
  'venues.contact2_email': _Probe(
    'venues',
    (e) => e.containsKey('contact2Email'),
    () => 'leak-venue-contact2@example.com',
  ),
};

/// Every non-`shareable` column the archive can carry, straight from the
/// registry.
Set<String> _nonShareableArchiveColumns() => {
  for (final entry in fieldClassifications.entries)
    if (_archiveTables.contains(entry.key.split('.').first) &&
        entry.value.egress != EgressClass.shareable)
      entry.key,
};

String _p(String column) => _probes[column]!.populate() as String;

final _now = DateTime.utc(2026, 1, 1);

/// A venue with **every** non-`shareable` column populated with a distinctive
/// value, alongside the shareable descriptive fields that must survive.
final _venue = Venue(
  id: 'v1',
  name: 'Grange Hall',
  address1: _p('venues.address1'),
  address2: _p('venues.address2'),
  city: _p('venues.city'),
  stateProv: _p('venues.state_prov'),
  country: _p('venues.country'),
  postalCode: _p('venues.postal_code'),
  plus4: _p('venues.plus4'),
  website: 'https://grange.example',
  sponsor: 'Capital City Grange',
  eventName: 'Second Saturday Contra',
  time: '8pm',
  genericSchedule: '2nd Saturdays',
  price: r'$12',
  notes: 'Enter by the side door.',
  contact1Name: _p('venues.contact1_name'),
  contact1Phone: _p('venues.contact1_phone'),
  contact1Email: _p('venues.contact1_email'),
  contact2Name: _p('venues.contact2_name'),
  contact2Phone: _p('venues.contact2_phone'),
  contact2Email: _p('venues.contact2_email'),
);

final _choreographer = Choreographer(
  id: 'c1',
  name: 'Ada Caller',
  website: 'https://ada.example',
  notes: 'Writes lovely becket flips.',
  email: _p('choreographers.email'),
  location: _p('choreographers.location'),
  deceased: true,
);

/// A user-defined field marked "not shareable" and a value for it. Unlike the
/// registry columns above this is user data the *user* classified, so it has no
/// probe; it is checked by its own test below.
const _privateFieldValue = 'leak-custom-field-value';
final _privateField = CustomFieldDef(
  id: 'f-private',
  key: 'secret',
  label: 'Secret',
  type: CustomFieldType.text,
  shareable: false,
);

final _dance = Dance(
  id: 'd1',
  title: "Rory O'More",
  authorIds: const ['c1'],
  figures: [
    Figure(move: 'swing', params: const {'beats': 16, 'who': 'partners'}),
  ],
  sourceCitations: const [],
  customFields: [
    CustomFieldValue(fieldId: 'f-private', value: _privateFieldValue),
  ],
  createdAt: _now,
  updatedAt: _now,
);

final _program = Program(
  id: 'p1',
  title: 'Friday Contra',
  eventDate: DateTime.utc(2026, 3, 9),
  venue: 'Town Hall',
  venueId: 'v1',
  band: 'The Ripplers',
  caller: 'Isaac',
  dancerLevel: 'All',
  notes: 'Bring water.',
  slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
  createdAt: _now,
  updatedAt: _now,
);

String _export({Set<VenueContactField> includeVenueContact = const {}}) =>
    buildProgramShareBundle(
      _program,
      blankedDanceSlotText: 'Deleted dance',
      danceFor: (id) => id == 'd1' ? _dance : null,
      choreographerFor: (id) => id == 'c1' ? _choreographer : null,
      tagFor: (_) => null,
      publishedSourceFor: (_) => null,
      customFieldFor: (id) => id == 'f-private' ? _privateField : null,
      venueFor: (id) => id == 'v1' ? _venue : null,
      includeVenueContact: includeVenueContact,
      now: _now,
    );

List<Map<String, Object?>> _entities(String json, String list) {
  final root = jsonDecode(json) as Map<String, Object?>;
  final entries = (root[list] as List?) ?? const [];
  return [for (final e in entries) (e as Map).cast<String, Object?>()];
}

/// How one flagged column is detected in a share bundle, and whether the
/// fixture sets it. 'each probe fires on the unsanitised records' checks the
/// probe itself against an archive written without the share strips.
class _ShareFileProbe {
  const _ShareFileProbe(this.entityList, this.leaked, this.isSet);

  /// The archive's top-level array the column's row lands in.
  final String entityList;

  /// True when [entity] still carries the field.
  final bool Function(Map<String, Object?> entity) leaked;

  /// True when the unsanitised fixture holds a value for the field.
  final bool Function() isSet;
}

bool _hasKey(Map<String, Object?> entity, String key) =>
    entity.containsKey(key) && entity[key] != null;

/// A program with every flagged column set, holding a placeholder slot and a
/// dance slot.
final _flaggedProgram = Program(
  id: 'p2',
  title: 'Saturday Contra',
  dialectName: 'LEAK_DIALECT',
  payMinorUnits: 98765,
  payCurrency: 'USD',
  archivedAt: DateTime.utc(2025, 12, 31),
  calendarEventKey: 'e1' * 32,
  calendarEventFingerprint: 'LEAK_FINGERPRINT',
  calendarWrittenAt: DateTime.utc(2025, 12, 30),
  calendarFlag: 'cancelled',
  calendarFeedDigest: 'f2' * 32,
  eventRuleIds: const ['rule-id-leak'],
  slots: [
    ProgramSlot(id: 's1', position: 0, danceId: 'd2'),
    ProgramSlot(
      id: 's2',
      position: 1,
      text: 'Easy opener',
      placeholderSearchId: 'search-id-leak',
    ),
  ],
  createdAt: _now,
  updatedAt: _now,
);

/// A figure of the caller's own, with notes, that [_ratedDance] uses.
final _ownFigure = UserGlossaryEntry(
  id: 'uf1',
  kindName: UserGlossaryEntryKind.customFigure.name,
  name: 'Own figure',
  definition: 'A figure.',
  description: 'Of my own.',
  notes: 'LEAK_FIGURE_NOTES',
  payload: const {
    'form': 'contra',
    'template': '{move}',
    'defaultBeats': 8,
    'params': <Object?>[],
  },
  createdAt: _now,
);

final _ratedDance = Dance(
  id: 'd2',
  title: 'Petronella',
  rating: 4,
  figures: [userFigureUseFigure(id: 'uf1', args: const {}, text: 'Own figure')],
  createdAt: _now,
  updatedAt: _now,
);

/// Registry column -> how to find it in a share bundle. Reconciled against
/// [DataClassification.notInShareFiles] below, so it cannot fall behind.
final Map<String, _ShareFileProbe> _shareFileProbes = {
  'programs.dialect_name': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'dialectName'),
    () => _flaggedProgram.dialectName != null,
  ),
  'programs.pay_minor_units': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'payMinorUnits'),
    () => _flaggedProgram.payMinorUnits != null,
  ),
  'programs.pay_currency': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'payCurrency'),
    () => _flaggedProgram.payCurrency != null,
  ),
  'programs.archived_at': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'archivedAt'),
    () => _flaggedProgram.archivedAt != null,
  ),
  'programs.calendar_event_key': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'calendarEventKey'),
    () => _flaggedProgram.calendarEventKey != null,
  ),
  'programs.calendar_event_fingerprint': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'calendarEventFingerprint'),
    () => _flaggedProgram.calendarEventFingerprint != null,
  ),
  'programs.calendar_written_at': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'calendarWrittenAt'),
    () => _flaggedProgram.calendarWrittenAt != null,
  ),
  'programs.calendar_flag': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'calendarFlag'),
    () => _flaggedProgram.calendarFlag != null,
  ),
  'programs.calendar_feed_digest': _ShareFileProbe(
    'programs',
    (e) => _hasKey(e, 'calendarFeedDigest'),
    () => _flaggedProgram.calendarFeedDigest != null,
  ),
  'programs.event_rule_ids': _ShareFileProbe(
    'programs',
    (e) => (e['eventRuleIds'] as List?)?.isNotEmpty ?? false,
    () => _flaggedProgram.eventRuleIds.isNotEmpty,
  ),
  // A slot is written inside its program.
  'program_slots.placeholder_search_id': _ShareFileProbe(
    'programs',
    (e) => [
      for (final slot in (e['slots'] as List?) ?? const [])
        (slot as Map).cast<String, Object?>(),
    ].any((slot) => _hasKey(slot, 'placeholderSearchId')),
    () => _flaggedProgram.slots.any((s) => s.placeholderSearchId != null),
  ),
  'dances.rating': _ShareFileProbe(
    'dances',
    (e) => _hasKey(e, 'rating'),
    () => _ratedDance.rating != null,
  ),
  'user_glossary_entries.notes': _ShareFileProbe(
    'userFigures',
    (e) => _hasKey(e, 'notes'),
    () => _ownFigure.notes != null,
  ),
};

/// Every column the registry leaves out of share files.
Set<String> _notInShareFileColumns() => {
  for (final entry in fieldClassifications.entries)
    if (entry.value.notInShareFiles) entry.key,
};

String _flaggedProgramBundle() => buildProgramShareBundle(
  _flaggedProgram,
  blankedDanceSlotText: 'Deleted dance',
  danceFor: (id) => id == 'd2' ? _ratedDance : null,
  choreographerFor: (_) => null,
  tagFor: (_) => null,
  publishedSourceFor: (_) => null,
  customFieldFor: (_) => null,
  venueFor: (_) => null,
  userFigureFor: (id) => id == 'uf1' ? _ownFigure : null,
  now: _now,
);

String _ratedDanceBundle() => buildDanceShareBundle(
  _ratedDance,
  now: _now,
  choreographerFor: (_) => null,
  tagFor: (_) => null,
  publishedSourceFor: (_) => null,
  customFieldFor: (_) => null,
  userFigureFor: (id) => id == 'uf1' ? _ownFigure : null,
);

void main() {
  group('share files leave out every notInShareFiles column', () {
    test('every flagged column has a probe', () {
      final missing =
          _notInShareFileColumns()
              .difference(_shareFileProbes.keys.toSet())
              .toList()
            ..sort();
      expect(
        missing,
        isEmpty,
        reason:
            'These columns are marked notInShareFiles in the privacy '
            'registry, but this test does not know how to look for them in a '
            'share bundle, so nothing would stop them being shared. Add a '
            '_ShareFileProbe for each, set it in the fixture, and strip it in '
            'share_sanitization.dart:\n  ${missing.join('\n  ')}',
      );
    });

    test('no probe describes a column that is no longer flagged', () {
      final stale =
          _shareFileProbes.keys
              .toSet()
              .difference(_notInShareFileColumns())
              .toList()
            ..sort();
      expect(
        stale,
        isEmpty,
        reason:
            'These probes no longer match a notInShareFiles registry column. '
            'Delete them, or restore the flag:\n  ${stale.join('\n  ')}',
      );
    });

    test('the fixture sets every probed column', () {
      final unset = [
        for (final MapEntry(:key, :value) in _shareFileProbes.entries)
          if (!value.isSet()) key,
      ]..sort();
      expect(
        unset,
        isEmpty,
        reason:
            'The fixture leaves these probed columns unset, so their probes '
            'can never fire:\n  ${unset.join('\n  ')}',
      );
    });

    test('each probe fires on the unsanitised records', () {
      // A probe that names the wrong JSON key would pass everything else here.
      // Written without the share sanitizers, every flagged column must show.
      // A figure's notes are the exception: archiveUserFigureToJson never
      // writes them in any mode, so there is no unsanitised form to look in.
      const notWrittenByAnyArchive = {'user_glossary_entries.notes'};
      final raw = encodeArchive(
        CompendiumArchive(
          exportedAt: _now,
          programs: [_flaggedProgram],
          dances: [_ratedDance],
          userFigures: [_ownFigure],
        ),
        mode: ArchiveSerializationMode.share,
      );
      final silent = [
        for (final MapEntry(:key, :value) in _shareFileProbes.entries)
          if (!notWrittenByAnyArchive.contains(key) &&
              !_entities(raw, value.entityList).any(value.leaked))
            key,
      ]..sort();
      expect(
        silent,
        isEmpty,
        reason:
            'These probes do not find their column even in an archive '
            'written without the share strips, so they could never fail:\n  '
            '${silent.join('\n  ')}',
      );
    });

    test('each bundle carries the records the probes look in', () {
      // Not satisfiable by sharing nothing: the program bundle holds the
      // program, its dance and the dance's own figure; the dance bundle holds
      // the dance and its figure.
      final program = _flaggedProgramBundle();
      expect(_entities(program, 'programs').single['id'], 'p2');
      expect(_entities(program, 'dances').single['id'], 'd2');
      expect(_entities(program, 'userFigures').single['id'], 'uf1');
      final dance = _ratedDanceBundle();
      expect(_entities(dance, 'dances').single['id'], 'd2');
      expect(_entities(dance, 'userFigures').single['id'], 'uf1');
    });

    test('neither share bundle carries a flagged column', () {
      final leaked = <String>{};
      for (final (name, json) in [
        ('program bundle', _flaggedProgramBundle()),
        ('dance bundle', _ratedDanceBundle()),
      ]) {
        _shareFileProbes.forEach((column, probe) {
          for (final entity in _entities(json, probe.entityList)) {
            if (probe.leaked(entity)) leaked.add('$column  // $name');
          }
        });
      }
      expect(
        leaked.toList()..sort(),
        isEmpty,
        reason:
            'These columns are marked notInShareFiles in the privacy '
            'registry, but a share bundle carried them. Strip them in '
            'app/lib/src/export/share_sanitization.dart, not in the archive '
            'codec\'s backup or sync paths (a figure\'s notes are left out by '
            'the share-only archiveUserFigureToJson):\n  '
            '${leaked.join('\n  ')}',
      );
    });
  });

  group('share-bundle egress ratchet', () {
    test('every non-shareable archive column has a probe', () {
      final missing =
          _nonShareableArchiveColumns()
              .difference(_probes.keys.toSet())
              .toList()
            ..sort();
      expect(
        missing,
        isEmpty,
        reason:
            'These columns are classified non-shareable in the privacy '
            'registry, but this test does not know how to look for them in an '
            'export, so nothing would stop them being serialized. Add a '
            '_Probe for each:\n  ${missing.join('\n  ')}',
      );
    });

    test('no probe describes a column that is shareable or gone', () {
      final stale =
          _probes.keys
              .toSet()
              .difference(_nonShareableArchiveColumns())
              .toList()
            ..sort();
      expect(
        stale,
        isEmpty,
        reason:
            'These probes no longer match a non-shareable registry column — '
            'either the column was reclassified or removed. Delete the stale '
            'probes so this test keeps describing the real boundary:\n  '
            '${stale.join('\n  ')}',
      );
    });

    test('the fixture populates every probed column', () {
      // Without this, a probe could pass merely because the fixture never set
      // the field, and the guard below would read as rigorous while being
      // structurally incapable of failing. Assert against the UNSANITIZED
      // records — what the export would emit with the guards removed.
      final unsanitized = <String, Map<String, Object?>>{
        'choreographers': {
          'email': _choreographer.email,
          'location': _choreographer.location,
          'deceased': _choreographer.deceased,
        },
        'venues': {
          'address1': _venue.address1,
          'address2': _venue.address2,
          'city': _venue.city,
          'stateProv': _venue.stateProv,
          'country': _venue.country,
          'postalCode': _venue.postalCode,
          'plus4': _venue.plus4,
          'contact1Name': _venue.contact1Name,
          'contact1Phone': _venue.contact1Phone,
          'contact1Email': _venue.contact1Email,
          'contact2Name': _venue.contact2Name,
          'contact2Phone': _venue.contact2Phone,
          'contact2Email': _venue.contact2Email,
        },
      };

      final unset = <String>[];
      _probes.forEach((column, probe) {
        // Mirror the codec's omit-nulls behaviour so `leaked` sees the same
        // shape it would see in a real export.
        final asEmitted = {
          for (final e in unsanitized[probe.entityList]!.entries)
            if (e.value != null) e.key: e.value,
        };
        if (!probe.leaked(asEmitted)) unset.add(column);
      });

      expect(
        unset..sort(),
        isEmpty,
        reason:
            'The fixture leaves these probed columns unset, so their probes '
            'can never fire and the guard below is vacuous for them:\n  '
            '${unset.join('\n  ')}',
      );
    });

    test('no non-shareable column survives into the exported JSON', () {
      final json = _export();
      final leaked = <String>[];
      _probes.forEach((column, probe) {
        for (final entity in _entities(json, probe.entityList)) {
          if (probe.leaked(entity)) leaked.add(column);
        }
      });

      expect(
        leaked..sort(),
        isEmpty,
        reason:
            'These columns are classified non-shareable in the privacy '
            'registry but the share bundle emitted them. Redact them in the '
            'share sanitizers (app/lib/src/export/share_sanitization.dart) — '
            'NOT in archive_codec.dart, which also serializes the user\'s own '
            'backup:\n  ${leaked.join('\n  ')}',
      );
    });

    test('no non-shareable venue column survives into the program PDF', () {
      final text = programPdfVenueText(
        Program(
          id: 'p1',
          title: 'Friday Contra',
          venueId: 'v1',
          createdAt: _now,
          updatedAt: _now,
        ),
        {'v1': _venue},
        const ProgramExportLabels(),
      );
      final printed = [?text.headerLabel, ...text.blockLines].join('\n');

      final leaked = [
        for (final column in _probes.keys)
          if (column.startsWith('venues.') && printed.contains(_p(column)))
            column,
      ];
      expect(
        leaked..sort(),
        isEmpty,
        reason:
            'These venue columns are classified non-shareable in the privacy '
            'registry but the program PDF printed them. buildProgramPdf must '
            'run the venue through sanitizeVenueForShare:\n  '
            '${leaked.join('\n  ')}',
      );
      // Not satisfiable by printing nothing.
      expect(printed, contains('Grange Hall'));
    });

    test('a non-shareable custom field never reaches the program bundle', () {
      final json = _export();

      expect(json, isNot(contains(_privateFieldValue)));
      expect(_entities(json, 'customFields'), isEmpty);
      expect(_entities(json, 'dances').single['customFields'], isEmpty);
    });

    test('shareable fields still survive the redaction', () {
      // The guard above must not be satisfiable by exporting nothing.
      final json = _export();

      final venue = _entities(json, 'venues').single;
      expect(venue['id'], 'v1');
      expect(venue['name'], 'Grange Hall');
      expect(venue['website'], 'https://grange.example');
      expect(venue['sponsor'], 'Capital City Grange');
      expect(venue['eventName'], 'Second Saturday Contra');
      expect(venue['time'], '8pm');
      expect(venue['genericSchedule'], '2nd Saturdays');
      expect(venue['price'], r'$12');
      expect(venue['notes'], 'Enter by the side door.');

      final choreographer = _entities(json, 'choreographers').single;
      expect(choreographer['name'], 'Ada Caller');
      expect(choreographer['website'], 'https://ada.example');
      expect(choreographer['notes'], 'Writes lovely becket flips.');

      expect(_entities(json, 'dances').single['title'], "Rory O'More");
      expect(_entities(json, 'programs').single['title'], 'Friday Contra');
    });

    test('an opted-in contact field survives, and only that one', () {
      final json = _export(
        includeVenueContact: {VenueContactField.contact1Email},
      );
      final venue = _entities(json, 'venues').single;

      expect(venue['contact1Email'], 'leak-venue-contact1@example.com');
      // Consent is per-field: opting one in must not open the others, and must
      // not reopen the address block, which has no opt-in at all.
      expect(venue.containsKey('contact1Name'), isFalse);
      expect(venue.containsKey('contact1Phone'), isFalse);
      expect(venue.containsKey('contact2Email'), isFalse);
      expect(venue.containsKey('address1'), isFalse);
      expect(venue.containsKey('city'), isFalse);
    });

    // The opt-in is the one route by which a deviceLocal column reaches
    // another person, which the class's own definition does not allow. The
    // exception is recorded in each released column's registry note rather
    // than as a new egress class (flows-9), so a column an opt-in can release
    // must say so there — including one a future opt-in adds.
    test('every column the consent dialog can release records the '
        'exception in its registry note', () {
      final json = _export(
        includeVenueContact: VenueContactField.values.toSet(),
      );
      final released = <String>[];
      _probes.forEach((column, probe) {
        for (final entity in _entities(json, probe.entityList)) {
          if (probe.leaked(entity)) released.add(column);
        }
      });
      released.sort();

      expect(released, hasLength(VenueContactField.values.length));
      final unrecorded = [
        for (final column in released)
          if (!(fieldClassifications[column]?.note ?? '').contains(
            'explicit consent',
          ))
            column,
      ];
      expect(
        unrecorded,
        isEmpty,
        reason:
            'These non-shareable columns can leave in a share to another '
            'person when the user opts them in, but their registry note '
            '(packages/compendium_core/lib/src/privacy/field_registry.dart) '
            'does not record that "explicit consent" exception:\n  '
            '${unrecorded.join('\n  ')}',
      );
    });
  });
}
