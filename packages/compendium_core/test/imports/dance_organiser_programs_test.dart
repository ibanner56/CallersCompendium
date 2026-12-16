import 'dart:isolate';
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';

String Function() _ids([String prefix = 'id']) {
  var n = 0;
  return () => '$prefix-${n++}';
}

/// Dance Organiser's events as programs and venues (#2807). Every value is
/// synthetic, as every Dance Organiser fixture must be.
const String _dot = '·';

Map<String, Object?> _event({
  Object? date,
  String? event = 'Club Night',
  String? org = 'Example Folk Club',
  String? venue = 'Example Hall',
  String? town = 'Exampleton',
  String? postcode = 'EX1 2MP',
  String? time = '7.30-11pm',
  String? fee = '£80',
  String? contact = 'Pat Sample',
  String? phone = '01234 567890',
  String? email = 'pat@example.com',
  String? website = 'https://example.com/club',
  String? band = 'The Example Band',
  String? programme,
}) => {
  'EDate': date ?? DateTime.utc(2026, 3, 14),
  'Event': event,
  'Org': org,
  'Venue': venue,
  'Town': town,
  'Postcode': postcode,
  'ETime': time,
  'Fee': fee,
  'Contact': contact,
  'Phone': phone,
  'Email': email,
  'WebSite': website,
  'Band': band,
  'Programme': programme,
  // Read by Dance Organiser only.
  'Prv': 'N',
};

final DateTime _today = DateTime.utc(2026, 12, 9);
final DateTime _now = DateTime.utc(2026, 12, 9, 12);

DanceOrganiserEventsBuild _build(
  List<Map<String, Object?>> rows, {
  Map<DanceOrganiserDanceKey, String> dances = const {},
  String locale = 'en_GB',
  DateTime? today,
  DanceOrganiserProgrammeLimits limits = const DanceOrganiserProgrammeLimits(),
}) => buildDanceOrganiserPrograms(
  rows,
  danceIdByKey: dances,
  today: today ?? _today,
  locale: locale,
  now: _now,
  newId: _ids(),
  limits: limits,
);

void main() {
  group('parseDanceOrganiserProgramme', () {
    test('reads dance, note and unknown-letter items in order', () {
      final p = parseDanceOrganiserProgramme(
        '${_dot}N|Bring the fiddle'
        '${_dot}D|Example Reel|Longways duple|American'
        '${_dot}O|Interval'
        '${_dot}D|Phoenix, The|Square|American',
      );
      expect(p.complete, isTrue);
      expect(p.items.map((i) => i.kind), [
        DanceOrganiserItemKind.note,
        DanceOrganiserItemKind.dance,
        DanceOrganiserItemKind.other,
        DanceOrganiserItemKind.dance,
      ]);
      expect(p.items[1].fields, ['Example Reel', 'Longways duple', 'American']);
      expect(p.items[2].code, 'O');
      expect(p.items[2].text, 'Interval');
    });

    test('a note keeps its own | and a euro sign when the dot separates', () {
      final p = parseDanceOrganiserProgramme('${_dot}N|Fee €50 | travel extra');
      expect(p.items.single.fields.single, 'Fee €50 | travel extra');
    });

    test('reads the alternative separators Dance Organiser writes', () {
      for (final sep in ['€', '¡¤']) {
        final p = parseDanceOrganiserProgramme(
          '${sep}N|A note${sep}D|Example Reel|Longways duple|American',
        );
        expect(p.items.map((i) => i.kind), [
          DanceOrganiserItemKind.note,
          DanceOrganiserItemKind.dance,
        ], reason: sep);
      }
    });

    test('malformed items are kept as text, never dropped or thrown', () {
      final p = parseDanceOrganiserProgramme(
        'Loose text$_dot${_dot}Xyz|odd${_dot}D$_dot  ',
      );
      expect(p.items.map((i) => (i.kind, i.code, i.text)), [
        (DanceOrganiserItemKind.other, '', 'Loose text'),
        (DanceOrganiserItemKind.other, '', 'Xyz|odd'),
        (DanceOrganiserItemKind.dance, 'D', ''),
      ]);
      expect(parseDanceOrganiserProgramme(null).items, isEmpty);
      expect(parseDanceOrganiserProgramme('   ').items, isEmpty);
    });

    group('bounds', () {
      test('past maxItems the rest is left out', () {
        final text = List.filled(10, '${_dot}N|x').join();
        final p = parseDanceOrganiserProgramme(
          text,
          limits: const DanceOrganiserProgrammeLimits(maxItems: 4),
        );
        expect(p.items, hasLength(4));
        expect(p.complete, isFalse);
      });

      test('a field past maxFieldLength is cut', () {
        final p = parseDanceOrganiserProgramme(
          '${_dot}N|${'y' * 50}',
          limits: const DanceOrganiserProgrammeLimits(maxFieldLength: 10),
        );
        expect(p.items.single.fields.single, 'y' * 10);
      });

      test('past maxTextLength the rest is left out', () {
        final p = parseDanceOrganiserProgramme(
          '${_dot}N|first${_dot}N|${'z' * 100}',
          limits: const DanceOrganiserProgrammeLimits(maxTextLength: 12),
        );
        expect(p.complete, isFalse);
        expect(p.items.first.fields.single, 'first');
        expect(p.items.length, lessThanOrEqualTo(2));
      });

      test('a hostile programme is bounded by the default limits', () {
        final p = parseDanceOrganiserProgramme(
          List.filled(5000, '${_dot}D|a|b|c').join(),
        );
        expect(
          p.items,
          hasLength(DanceOrganiserProgrammeLimits.defaultMaxItems),
        );
        expect(p.complete, isFalse);
      });
    });
  });

  group('parseDanceOrganiserTime', () {
    test('reads the forms the help file shows', () {
      expect(parseDanceOrganiserTime('7.30-11pm'), (
        start: 19 * 60 + 30,
        end: 23 * 60,
      ));
      expect(parseDanceOrganiserTime('20:00 to 23:00'), (
        start: 20 * 60,
        end: 23 * 60,
      ));
      expect(parseDanceOrganiserTime('4-5pm'), (start: 16 * 60, end: 17 * 60));
      expect(parseDanceOrganiserTime('21.30 — 21:50'), (
        start: 21 * 60 + 30,
        end: 21 * 60 + 50,
      ));
      expect(parseDanceOrganiserTime('11-2pm'), (start: 11 * 60, end: 14 * 60));
      expect(parseDanceOrganiserTime('8pm'), (start: 20 * 60, end: null));
      expect(parseDanceOrganiserTime('19:30'), (
        start: 19 * 60 + 30,
        end: null,
      ));
      expect(parseDanceOrganiserTime('12am-1am'), (start: 0, end: 60));
      // An end with no am/pm follows the start's half of the day.
      expect(parseDanceOrganiserTime('7.30pm-11'), (
        start: 19 * 60 + 30,
        end: 23 * 60,
      ));
      expect(parseDanceOrganiserTime('8pm-11'), (start: 20 * 60, end: 23 * 60));
      expect(parseDanceOrganiserTime('2pm-5'), (start: 14 * 60, end: 17 * 60));
      expect(parseDanceOrganiserTime('11am-2'), (start: 11 * 60, end: 14 * 60));
      expect(parseDanceOrganiserTime('11pm-1'), (start: 23 * 60, end: 60));
      expect(parseDanceOrganiserTime('8pm-23:00'), (
        start: 20 * 60,
        end: 23 * 60,
      ));
    });

    test('does not read what it cannot read without guessing', () {
      for (final bad in [
        '8-11', // morning or evening
        '7.30',
        'evening',
        '25:00',
        '19:75',
        '13pm',
        '7-8-9pm',
        '9-12pm', // nine to noon, or nine to midnight
        '',
        null,
      ]) {
        expect(parseDanceOrganiserTime(bad), isNull, reason: '$bad');
      }
    });
  });

  group('parseDanceOrganiserFee', () {
    test('reads a symbol or a code with a plain amount', () {
      expect(parseDanceOrganiserFee('£80', locale: 'en_GB'), (
        minorUnits: 8000,
        currency: 'GBP',
      ));
      expect(parseDanceOrganiserFee('GBP 80.50', locale: 'en_GB'), (
        minorUnits: 8050,
        currency: 'GBP',
      ));
      expect(parseDanceOrganiserFee('120 usd', locale: 'en_GB'), (
        minorUnits: 12000,
        currency: 'USD',
      ));
      expect(parseDanceOrganiserFee('£1,250', locale: 'en_GB'), (
        minorUnits: 125000,
        currency: 'GBP',
      ));
    });

    test('the locale settles which dollar a \$ is', () {
      expect(parseDanceOrganiserFee(r'$100', locale: 'en_US'), (
        minorUnits: 10000,
        currency: 'USD',
      ));
      expect(parseDanceOrganiserFee(r'$100', locale: 'en-CA'), (
        minorUnits: 10000,
        currency: 'CAD',
      ));
      // No dollar is the locale's own: not guessed.
      expect(parseDanceOrganiserFee(r'$100', locale: 'en_GB'), isNull);
      expect(parseDanceOrganiserFee(r'$100', locale: 'de'), isNull);
    });

    test('the locale settles whether a comma is a decimal separator', () {
      expect(parseDanceOrganiserFee('€ 25,50', locale: 'de_DE'), (
        minorUnits: 2550,
        currency: 'EUR',
      ));
      expect(parseDanceOrganiserFee('1.250,00 EUR', locale: 'nl_NL'), (
        minorUnits: 125000,
        currency: 'EUR',
      ));
      // In English a comma only groups thousands: 25,50 is not an amount.
      expect(parseDanceOrganiserFee('€25,50', locale: 'en_GB'), isNull);
      // A pound is written with a decimal point in every language.
      expect(parseDanceOrganiserFee('£25.50', locale: 'de'), (
        minorUnits: 2550,
        currency: 'GBP',
      ));
    });

    test('anything else is left as text', () {
      for (final bad in [
        '£80 + travel',
        'Expenses',
        '80',
        'XYZW 5',
        // Three letters that are not a currency are text.
        '80 tbc',
        '50 ish',
        'NEG 100',
        '£',
        '£-5',
        '',
        null,
      ]) {
        expect(
          parseDanceOrganiserFee(bad, locale: 'en_GB'),
          isNull,
          reason: '$bad',
        );
      }
    });
  });

  group('buildDanceOrganiserPrograms', () {
    final reel = DanceOrganiserDanceKey(
      'Example Reel',
      'Longways duple',
      'American',
    );

    test('maps the event onto the program and its venue', () {
      final built = _build([_event()]);
      final e = built.events.single;
      final p = e.program;
      expect(p.title, 'Example Folk Club: Club Night');
      expect(p.eventDate, DateTime.utc(2026, 3, 14));
      // The name alone: the town is device-local on a venue record.
      expect(p.venue, 'Example Hall');
      expect(p.venueId, isNull);
      expect(p.band, 'The Example Band');
      expect((p.startMinute, p.endMinute), (19 * 60 + 30, 23 * 60));
      expect((p.payMinorUnits, p.payCurrency), (8000, 'GBP'));
      expect(p.notes, isEmpty);
      final v = e.venue!;
      expect(v.name, 'Example Hall');
      expect(v.city, 'Exampleton');
      expect(v.postalCode, 'EX1 2MP');
      expect(v.website, 'https://example.com/club');
      expect(v.sponsor, 'Example Folk Club');
      expect(v.contact1Name, 'Pat Sample');
      expect(v.contact1Phone, '01234 567890');
      expect(v.contact1Email, 'pat@example.com');
      expect(v.time, isNull);
    });

    test('an unread time always goes to the notes, and to the venue', () {
      final withVenue = _build([_event(time: 'after tea')]).events.single;
      expect(withVenue.venue!.time, 'after tea');
      expect(withVenue.program.startMinute, isNull);
      // On the program too: the venue may be text only, or match one that
      // is not written to.
      expect(withVenue.program.notes, contains('Time: after tea'));
      final noVenue = _build([
        _event(time: 'after tea', venue: ''),
      ]).events.single;
      expect(noVenue.venue, isNull);
      expect(noVenue.program.notes, contains('Time: after tea'));
    });

    test('an unread fee goes to the notes', () {
      final p = _build([_event(fee: '£80 + travel')]).events.single.program;
      expect(p.payMinorUnits, isNull);
      expect(p.notes, contains('Fee: £80 + travel'));
    });

    test('a slot links by (Title, Format, Style), then by Title alone', () {
      final square = DanceOrganiserDanceKey('Square Two', 'Square', 'American');
      final p = _build(
        [
          _event(
            programme:
                '${_dot}D|example reel|LONGWAYS DUPLE|american'
                '${_dot}D|Square Two|Big Square|General'
                '${_dot}D|Phoenix, The|Square|American'
                '${_dot}O|Interval',
          ),
        ],
        dances: {reel: 'dance-reel', square: 'dance-square'},
      ).events.single.program;
      expect(p.slots.map((s) => (s.danceId, s.text)), [
        ('dance-reel', null),
        // Format and Style differ; the title has one dance.
        ('dance-square', null),
        // Not imported: a free-text slot holding the title, article fronted.
        (null, 'The Phoenix'),
        (null, 'Interval'),
      ]);
    });

    test('a title shared by two dances is not linked by title alone', () {
      final p = _build(
        [_event(programme: '${_dot}D|Example Reel|Circle|General')],
        dances: {
          reel: 'a',
          DanceOrganiserDanceKey('Example Reel', 'Square', 'American'): 'b',
        },
      ).events.single.program;
      expect(p.slots.single.danceId, isNull);
      expect(p.slots.single.text, 'Example Reel');
    });

    test('every note goes into the notes, in order, and none means empty', () {
      final p = _build([
        _event(
          programme:
              '${_dot}N|First note${_dot}D|Example Reel|x|y'
              '${_dot}N|Second note${_dot}N|Third note',
        ),
      ]).events.single.program;
      expect(p.notes, 'First note\n\nSecond note\n\nThird note');
      final none = _build([
        _event(programme: '${_dot}D|Example Reel|x|y'),
      ]).events.single.program;
      expect(none.notes, isEmpty);
    });

    test('a past event is Performed; today, a later one and an undated one '
        'are Drafts', () {
      final built = _build([
        _event(date: DateTime.utc(2026, 12, 8)),
        _event(date: DateTime.utc(2026, 12, 9)),
        _event(date: DateTime.utc(2027, 1, 1)),
        {..._event(), 'EDate': null},
      ]);
      expect(built.events.map((e) => e.program.status), [
        ProgramStatus.performed,
        ProgramStatus.draft,
        ProgramStatus.draft,
        ProgramStatus.draft,
      ]);
      // The same event, judged on another day.
      final later = _build([
        _event(date: DateTime.utc(2027, 1, 1)),
      ], today: DateTime.utc(2027, 6, 1));
      expect(later.events.single.program.status, ProgramStatus.performed);
    });

    test('a date column read as text, dotted or dashed, is the date', () {
      final built = _build([
        {..._event(), 'EDate': '2025.03.14 00:00:00.0000000'},
        {..._event(), 'EDate': '2025-03-15'},
      ]);
      expect(built.events.map((e) => e.program.eventDate), [
        DateTime.utc(2025, 3, 14),
        DateTime.utc(2025, 3, 15),
      ]);
    });

    test('notes and the fallback title are written with the given labels', () {
      final built = buildDanceOrganiserPrograms(
        [
          _event(time: 'nach dem Tee', fee: 'Spesen'),
          _event(org: '', event: '', venue: ''),
        ],
        danceIdByKey: const {},
        today: _today,
        locale: 'de',
        now: _now,
        newId: _ids(),
        labels: const DanceOrganiserEventLabels(
          time: 'Zeit',
          fee: 'Honorar',
          untitled: 'Veranstaltung',
        ),
      );
      expect(
        built.events.first.program.notes,
        'Zeit: nach dem Tee\n\nHonorar: Spesen',
      );
      expect(built.events.last.program.title, 'Veranstaltung');
    });

    test('a programme over a bound is read in part, with a warning', () {
      final built = _build([
        _event(programme: List.filled(20, '${_dot}N|x').join()),
      ], limits: const DanceOrganiserProgrammeLimits(maxItems: 5));
      expect(
        built.issues.map((i) => i.code),
        contains(DanceOrganiserEventIssueCodes.programmeIncomplete),
      );
    });
  });

  test('past maxEvents the rest are left out, with a warning', () {
    final built = buildDanceOrganiserPrograms(
      List.generate(5, (_) => _event()),
      danceIdByKey: const {},
      today: _today,
      locale: 'en_GB',
      now: _now,
      newId: _ids(),
      maxEvents: 3,
    );
    expect(built.events, hasLength(3));
    expect(
      built.issues.map((i) => i.code),
      contains(DanceOrganiserEventIssueCodes.eventsSkipped),
    );
  });

  group('planDanceOrganiserVenues', () {
    Venue existing(String id, String name, String? city) =>
        Venue(id: id, name: name, city: city);

    test('matches an existing venue with the same name and town', () {
      final built = _build([
        _event(venue: 'example hall', town: ' EXAMPLETON '),
        _event(venue: 'New Hall', town: 'Exampleton'),
        _event(venue: 'New Hall', town: 'Exampleton'),
      ]);
      final plan = planDanceOrganiserVenues(built.events, [
        existing('v1', 'Example Hall', 'Exampleton'),
        existing('v2', 'Example Hall', 'Elsewhere'),
      ]);
      expect(plan.matchedIds, {'v1'});
      // One new venue for the two events that share it.
      expect(plan.toCreate.map((v) => v.name), ['New Hall']);
    });

    test(
      'two existing venues with the name and town are not guessed between',
      () {
        final built = _build([_event()]);
        final plan = planDanceOrganiserVenues(built.events, [
          existing('v1', 'Example Hall', 'Exampleton'),
          existing('v2', 'Example Hall', 'Exampleton'),
        ]);
        expect(plan.matchedIds, isEmpty);
        expect(plan.toCreate, hasLength(1));
      },
    );
  });

  group('DanceOrganiserImporter with events', () {
    late CompendiumDatabase db;
    late DanceRepository dances;
    late ProgramRepository programs;
    late VenueRepository venues;
    late ImportPipeline pipeline;

    setUp(() {
      db = openTestDatabase();
      dances = DanceRepository(db, contraTaxonomy);
      programs = ProgramRepository(db);
      venues = VenueRepository(db);
      pipeline = ImportPipeline(dances, ChoreographerRepository(db));
    });
    tearDown(() => db.close());

    DanceOrganiserImporter importer(
      List<Map<String, Object?>> danceRows,
      List<Map<String, Object?>> eventRows,
    ) => DanceOrganiserImporter(
      pipeline,
      CustomFieldDefRepository(db),
      PublishedSourceRepository(db),
      programStore: programs,
      venueStore: venues,
      adapter: DanceOrganiserAdapter(
        reader: (_) async =>
            DanceOrganiserDatabase(dances: danceRows, events: eventRows),
      ),
    );

    final reelRow = <String, Object?>{
      'Title': 'Example Reel',
      'Format': 'Longways duple',
      'Style': 'American',
    };
    final events = [
      _event(
        date: DateTime.utc(2026, 3, 14),
        programme:
            '${_dot}N|Hall was cold'
            '${_dot}D|Example Reel|Longways duple|American',
      ),
      _event(
        date: DateTime.utc(2027, 2, 1),
        event: 'Spring Dance',
        programme: '${_dot}D|Example Reel|Longways duple|American',
      ),
    ];

    Future<DanceOrganiserImportResult> commit(
      DanceOrganiserImporter imp, {
      bool venueRecords = true,
    }) async => imp.commit(
      await imp.plan(Uint8List.fromList([1])),
      now: _now,
      newId: _ids('c'),
      events: DanceOrganiserEvents(
        rows: events,
        today: _today,
        locale: 'en_GB',
        venueRecords: venueRecords,
      ),
    );

    test('writes the programs, linked to the dances it wrote, and a past '
        'event reaches calling history', () async {
      final r = await commit(importer([reelRow], events));
      final dance = (await dances.listAll()).single;
      final written = await programs.listAll();
      expect(written, hasLength(2));
      expect(r.performedCount, 1);
      for (final p in written) {
        expect(p.slots.single.danceId, dance.id);
      }
      final past = written.firstWhere(
        (p) => p.status == ProgramStatus.performed,
      );
      expect(past.notes, 'Hall was cold');
      expect(past.slots.single.performedAt, isNotNull);
      final history = await programs.callingHistoryForDance(
        dance.id,
        performedOnly: true,
      );
      expect(history.map((h) => h.programId), [past.id]);
      final future = written.firstWhere((p) => p.id != past.id);
      expect(future.status, ProgramStatus.draft);
      expect(future.slots.single.performedAt, isNull);
    });

    test('a file with events and no dances writes its events', () async {
      final r = await commit(importer(const [], events));
      expect(await dances.listAll(), isEmpty);
      expect(r.programs, hasLength(2));
      expect(await programs.listAll(), hasLength(2));
      for (final p in r.programs) {
        expect(p.slots.single.text, 'Example Reel');
      }
    });

    test('the programs are built on the worker it is given, which can be '
        'another isolate', () async {
      // A 20,000-event file takes over a second to build (#2807), so the app
      // builds it off the UI isolate. What crosses to the worker must be
      // sendable: the importer's repositories hold a database and are not.
      var runs = 0;
      Future<T> onWorker<T>(T Function() work) {
        runs++;
        return Isolate.run(work);
      }

      final imp = DanceOrganiserImporter(
        pipeline,
        CustomFieldDefRepository(db),
        PublishedSourceRepository(db),
        programStore: programs,
        venueStore: venues,
        runWork: onWorker,
        adapter: DanceOrganiserAdapter(
          reader: (_) async =>
              DanceOrganiserDatabase(dances: [reelRow], events: events),
        ),
      );
      final r = await imp.commit(
        await imp.plan(Uint8List.fromList([1])),
        now: _now,
        newId: uuidV4,
        events: DanceOrganiserEvents(
          rows: events,
          today: _today,
          locale: 'en_GB',
          venueRecords: true,
        ),
      );
      expect(runs, 1);
      final dance = (await dances.listAll()).single;
      expect(r.programs, hasLength(2));
      for (final p in await programs.listAll()) {
        expect(p.slots.single.danceId, dance.id);
      }
      expect(await venues.listAll(), hasLength(1));
    });

    test('one venue is created for both events, and undo removes it with '
        'the programs', () async {
      final imp = importer([reelRow], events);
      final r = await commit(imp);
      final v = (await venues.listAll()).single;
      expect(r.insertedVenueIds, [v.id]);
      expect((await programs.listAll()).map((p) => p.venueId).toSet(), {v.id});
      await imp.undo(r);
      expect(await programs.listAll(), isEmpty);
      expect(await venues.listAll(), isEmpty);
      expect(await dances.listAll(), isEmpty);
    });

    test('an existing venue with the name and town is linked and survives '
        'undo', () async {
      await venues.upsert(
        Venue(id: 'mine', name: 'Example Hall', city: 'Exampleton'),
      );
      final imp = importer([reelRow], events);
      final r = await commit(imp);
      expect(r.insertedVenueIds, isEmpty);
      expect(r.matchedVenueIds, ['mine']);
      expect((await programs.listAll()).map((p) => p.venueId).toSet(), {
        'mine',
      });
      // The match never takes the file's contact into the caller's venue.
      expect((await venues.getById('mine'))!.contact1Name, isNull);
      await imp.undo(r);
      expect((await venues.listAll()).map((v) => v.id), ['mine']);
      expect(await programs.listAll(), isEmpty);
    });

    test(
      'with venue records off, no venue (and no contact) is written',
      () async {
        final r = await commit(
          importer([reelRow], events),
          venueRecords: false,
        );
        expect(await venues.listAll(), isEmpty);
        expect(r.insertedVenueIds, isEmpty);
        final p = (await programs.listAll()).first;
        expect(p.venue, 'Example Hall');
        expect(p.venueId, isNull);
      },
    );

    test('a dance left out of the import is a free-text slot', () async {
      final imp = importer([reelRow], events);
      final batch = await imp.plan(Uint8List.fromList([1]));
      final r = await imp.commit(
        ImportBatchResult(records: const []),
        now: _now,
        newId: _ids('c'),
        events: DanceOrganiserEvents(
          rows: events,
          today: _today,
          locale: 'en_GB',
        ),
      );
      expect(batch.records, hasLength(1));
      expect(await dances.listAll(), isEmpty);
      for (final p in r.programs) {
        expect(p.slots.single.text, 'Example Reel');
        expect(p.slots.single.danceId, isNull);
      }
    });

    test('a skipped source identity cannot fall through to a committed '
        'namesake, while an unknown format still falls back', () async {
      final imp = importer([
        {...reelRow, 'Author': 'Ann Example'},
        {
          ...reelRow,
          'Author': 'Bob Sample',
          'Format': 'Square',
          'Style': 'Playford',
        },
      ], events);
      final batch = await imp.plan(Uint8List.fromList([1]));
      final r = await imp.commit(
        ImportBatchResult(records: [batch.records.first]),
        now: _now,
        newId: _ids('partial'),
        events: DanceOrganiserEvents(
          rows: [
            _event(
              programme:
                  '${_dot}D|Example Reel|Square|Playford'
                  '${_dot}D|Example Reel|Different spelling|General',
            ),
          ],
          today: _today,
          locale: 'en_GB',
          sourceDanceKeys: {
            DanceOrganiserDanceKey(
              'Example Reel',
              'Longways duple',
              'American',
            ),
            DanceOrganiserDanceKey('Example Reel', 'Square', 'Playford'),
          },
        ),
      );
      final dance = (await dances.listAll()).single;
      final slots = r.programs.single.slots;
      expect(slots.first.danceId, isNull);
      expect(slots.first.text, 'Example Reel');
      expect(slots.last.danceId, dance.id);
      final history = await programs.callingHistoryForDance(
        dance.id,
        performedOnly: true,
      );
      expect(history, hasLength(1));
    });

    test('a slot links to a dance an earlier Import and edit wrote, while '
        'it exists', () async {
      await dances.create(
        Dance(
          id: 'edited-earlier',
          title: 'Example Reel',
          createdAt: _now,
          updatedAt: _now,
        ),
      );
      final r = await importer([reelRow], events).commit(
        ImportBatchResult(records: const []),
        now: _now,
        newId: _ids('c'),
        events: DanceOrganiserEvents(
          rows: events,
          today: _today,
          locale: 'en_GB',
          earlierDanceIds: {
            DanceOrganiserDanceKey(
              'Example Reel',
              'Longways duple',
              'American',
            ): 'edited-earlier',
          },
        ),
      );
      for (final p in r.programs) {
        expect(p.slots.single.danceId, 'edited-earlier');
      }
      // Deleted since: the slot is text, and the commit still succeeds.
      final again = await importer([reelRow], events).commit(
        ImportBatchResult(records: const []),
        now: _now,
        newId: _ids('d'),
        events: DanceOrganiserEvents(
          rows: events,
          today: _today,
          locale: 'en_GB',
          earlierDanceIds: {
            DanceOrganiserDanceKey(
              'Example Reel',
              'Longways duple',
              'American',
            ): 'gone',
          },
        ),
      );
      for (final p in again.programs) {
        expect(p.slots.single.danceId, isNull);
        expect(p.slots.single.text, 'Example Reel');
      }
    });

    test(
      'a slot links to a dance in the collection that a skipped row '
      'matches, so a file imported again keeps its calling history',
      () async {
        await dances.create(
          Dance(
            id: 'already-here',
            title: 'Example Reel',
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        final key = DanceOrganiserDanceKey(
          'Example Reel',
          'Longways duple',
          'American',
        );
        final r = await importer([reelRow], events).commit(
          ImportBatchResult(records: const []),
          now: _now,
          newId: _ids('m'),
          events: DanceOrganiserEvents(
            rows: events,
            today: _today,
            locale: 'en_GB',
            matchedDanceIds: {key: 'already-here'},
          ),
        );
        for (final p in r.programs) {
          expect(p.slots.single.danceId, 'already-here');
        }
        final history = await programs.callingHistoryForDance(
          'already-here',
          performedOnly: true,
        );
        expect(history, hasLength(1));
      },
    );

    test('a commit that fails part-way through the programs takes back '
        'everything it wrote, and reports its own error', () async {
      final failing = _FailingPrograms(db);
      final imp = DanceOrganiserImporter(
        pipeline,
        CustomFieldDefRepository(db),
        PublishedSourceRepository(db),
        programStore: failing,
        venueStore: venues,
        adapter: DanceOrganiserAdapter(
          reader: (_) async =>
              DanceOrganiserDatabase(dances: [reelRow], events: events),
        ),
      );
      await expectLater(
        imp.commit(
          await imp.plan(Uint8List.fromList([1])),
          now: _now,
          newId: _ids('f'),
          events: DanceOrganiserEvents(
            rows: events,
            today: _today,
            locale: 'en_GB',
            venueRecords: true,
          ),
        ),
        throwsA(isA<StateError>().having((e) => e.message, 'message', 'boom')),
      );
      expect(failing.created, 1, reason: 'the first program was written');
      expect(await programs.listAll(), isEmpty);
      expect(await venues.listAll(), isEmpty);
      expect(await dances.listAll(), isEmpty);
    });

    test('a venue contact never reaches a sync payload', () async {
      await commit(importer([reelRow], events));
      final v = (await venues.listAll()).single;
      expect(v.contact1Email, 'pat@example.com');
      final body = syncBodyForEntity(SyncRecordKind.venue, v).toString();
      for (final value in ['Pat Sample', '01234 567890', 'pat@example.com']) {
        expect(body, isNot(contains(value)), reason: value);
      }
      expect(body, contains('Example Hall'));
    });
  });
}

/// Writes the first program, then fails: a commit's rollback must take back
/// that program, the venue and the dances before the error is reported.
class _FailingPrograms extends ProgramRepository {
  _FailingPrograms(super.db);

  int created = 0;

  @override
  Future<void> create(Program program, {LiveVenueIds? knownVenueIds}) async {
    if (created == 1) throw StateError('boom');
    await super.create(program, knownVenueIds: knownVenueIds);
    created++;
  }
}
