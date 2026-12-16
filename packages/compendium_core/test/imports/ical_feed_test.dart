import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// A calendar document from [events] (each a list of content lines), joined
/// with CRLF unless [lf].
String _cal(
  List<List<String>> events, {
  bool lf = false,
  List<String> extra = const [],
}) {
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Test//EN',
    ...extra,
    for (final e in events) ...['BEGIN:VEVENT', ...e, 'END:VEVENT'],
    'END:VCALENDAR',
  ];
  return lines.join(lf ? '\n' : '\r\n') + (lf ? '\n' : '\r\n');
}

/// What [body] returns, run in an isolate of its own. Fails the test if
/// [body] throws, if the isolate ends without a result, or if it has not
/// finished by [deadline]; the isolate is stopped either way, so a body that
/// would run on does not hold the run.
Future<T> _finishesWithin<T>(Duration deadline, T Function() body) async {
  final port = ReceivePort();
  Isolate? isolate;
  try {
    isolate = await Isolate.spawn(
      (SendPort reply) {
        try {
          reply.send((value: body(), error: null));
        } catch (e, s) {
          reply.send((value: null, error: '$e\n$s'));
        }
      },
      port.sendPort,
      // An isolate that ends without replying sends null.
      onExit: port.sendPort,
    );
    final reply = await port.first.timeout(
      deadline,
      onTimeout: () => fail('still running after $deadline'),
    );
    if (reply == null) fail('ended without a result');
    final (:value, :error) = reply as ({T? value, String? error});
    if (error != null) fail(error);
    return value as T;
  } finally {
    isolate?.kill(priority: Isolate.immediate);
    port.close();
  }
}

void main() {
  // The injected "today": not the real date, so a version reading the wall
  // clock fails these tests.
  final today = DateTime(2030, 6, 15);
  DateTime utcDay(int y, int m, int d) => DateTime.utc(y, m, d);

  CalendarImportPlan plan(
    String body, {
    int windowMonths = 6,
    String? titleFilter,
    DateTime Function(DateTime utc)? toLocal,
    DateTime? on,
  }) => planCalendarImport(
    parseICalFeed(body),
    today: on ?? today,
    windowMonths: windowMonths,
    titleFilter: titleFilter,
    toLocal: toLocal ?? (u) => u,
  );

  List<DateTime> dates(CalendarImportPlan p) => [
    for (final c in p.candidates) c.date,
  ];

  group('parsing', () {
    test('unfolds folded lines, with CRLF or bare LF', () {
      for (final lf in [false, true]) {
        final feed = parseICalFeed(
          _cal([
            [
              'UID:a',
              'DTSTART;VALUE=DATE:20300620',
              'SUMMARY:Friday ',
              ' Contra',
              '\tDance',
            ],
          ], lf: lf),
        );
        expect(feed.events.single.summary, 'Friday ContraDance');
      }
    });

    test('unescapes TEXT values', () {
      final feed = parseICalFeed(
        _cal([
          [r'UID:a', 'DTSTART:20300620', r'SUMMARY:A\, B\; C\\D\nE'],
        ]),
      );
      expect(feed.events.single.summary, 'A, B; C\\D\nE');
    });

    test('reads DATE, floating, Z and TZID DATE-TIMEs', () {
      final feed = parseICalFeed(
        _cal([
          ['UID:d', 'DTSTART;VALUE=DATE:20300620'],
          ['UID:f', 'DTSTART:20300620T190000'],
          ['UID:z', 'DTSTART:20300620T020000Z'],
          ['UID:t', 'DTSTART;TZID="America/New_York":20300620T190000'],
        ]),
      );
      final byUid = {for (final e in feed.events) e.uid: e.start};
      expect(byUid['d']!.isDate, isTrue);
      expect(byUid['f']!.text, '20300620T190000');
      expect(byUid['z']!.isUtc, isTrue);
      expect(byUid['t']!.text, '20300620T190000');
      expect(byUid['t']!.isUtc, isFalse);
    });

    test('a body that is not a calendar throws NotACalendarException', () {
      expect(
        () => parseICalFeed('<!doctype html><html><body>Sign in</body></html>'),
        throwsA(isA<NotACalendarException>()),
      );
      expect(() => parseICalFeed(''), throwsA(isA<NotACalendarException>()));
    });

    test('skips and counts events with no UID', () {
      final feed = parseICalFeed(
        _cal([
          ['DTSTART:20300620', 'SUMMARY:No uid'],
          ['UID:a', 'DTSTART:20300620'],
        ]),
      );
      expect(feed.events.map((e) => e.uid), ['a']);
      expect(feed.skippedNoUid, 1);
      expect(
        plan(
          _cal([
            ['DTSTART:20300620'],
          ]),
        ).skippedNoUid,
        1,
      );
    });

    test('reads only top-level VEVENTs: not VTODO, VTIMEZONE or a VALARM '
        "property", () {
      final feed = parseICalFeed(
        _cal(
          [
            [
              'UID:a',
              'DTSTART:20300620',
              'SUMMARY:Gig',
              'BEGIN:VALARM',
              'SUMMARY:Alarm text',
              'END:VALARM',
            ],
          ],
          extra: [
            'BEGIN:VTIMEZONE',
            'TZID:X',
            'BEGIN:STANDARD',
            'DTSTART:19701101T020000',
            'END:STANDARD',
            'END:VTIMEZONE',
            'BEGIN:VTODO',
            'UID:todo',
            'DTSTART:20300620',
            'END:VTODO',
          ],
        ),
      );
      expect(feed.events.map((e) => e.uid), ['a']);
      expect(feed.events.single.summary, 'Gig');
    });

    test('stops at the event cap and says so', () {
      final feed = parseICalFeed(
        _cal([
          for (var i = 0; i < 5; i++) ['UID:e$i', 'DTSTART:20300620'],
        ]),
        maxEvents: 3,
      );
      expect(feed.events, hasLength(3));
      expect(feed.truncated, isTrue);
      expect(
        parseICalFeed(
          _cal([
            ['UID:a', 'DTSTART:20300620'],
          ]),
        ).truncated,
        isFalse,
      );
    });
  });

  group('which single events are offered', () {
    test('today is offered, yesterday is not, the last day of the window is, '
        'the day after is not', () {
      final p = plan(
        _cal([
          ['UID:today', 'DTSTART;VALUE=DATE:20300615'],
          ['UID:yesterday', 'DTSTART;VALUE=DATE:20300614'],
          ['UID:last', 'DTSTART;VALUE=DATE:20301215'],
          ['UID:after', 'DTSTART;VALUE=DATE:20301216'],
        ]),
      );
      expect(dates(p), [utcDay(2030, 6, 15), utcDay(2030, 12, 15)]);
    });

    test('the window can be 3 or 12 months', () {
      final body = _cal([
        ['UID:a', 'DTSTART:20300915'],
        ['UID:b', 'DTSTART:20300916'],
        ['UID:c', 'DTSTART:20310615'],
      ]);
      expect(dates(plan(body, windowMonths: 3)), [utcDay(2030, 9, 15)]);
      expect(dates(plan(body, windowMonths: 12)), hasLength(3));
    });

    test('STATUS:CANCELLED is not offered', () {
      final p = plan(
        _cal([
          ['UID:a', 'DTSTART:20300620', 'STATUS:CANCELLED'],
          ['UID:b', 'DTSTART:20300620', 'STATUS:CONFIRMED'],
        ]),
      );
      expect(p.candidates, hasLength(1));
    });

    test('the title filter ignores case', () {
      final p = plan(
        _cal([
          ['UID:a', 'DTSTART:20300620', 'SUMMARY:Contra at Glen Echo'],
          ['UID:b', 'DTSTART:20300620', 'SUMMARY:Dentist'],
        ]),
        titleFilter: 'CONTRA',
      );
      expect(p.candidates.single.title, 'Contra at Glen Echo');
    });
  });

  group('dates and time zones', () {
    final body = _cal([
      ['UID:z', 'DTSTART:20300620T020000Z'],
      ['UID:t', 'DTSTART;TZID=Asia/Tokyo:20300620T020000'],
    ]);
    DateTime Function(DateTime) offset(int hours) =>
        (u) => u.add(Duration(hours: hours));

    test('02:00Z is the previous local date at UTC-8, the same at UTC+9', () {
      final west = plan(body, toLocal: offset(-8));
      final east = plan(body, toLocal: offset(9));
      String keyOf(String uid) => calendarEventKey(uid, '');
      DateTime dateOf(CalendarImportPlan p, String uid) =>
          p.candidates.singleWhere((c) => c.eventKey == keyOf(uid)).date;
      expect(dateOf(west, 'z'), utcDay(2030, 6, 19));
      expect(dateOf(east, 'z'), utcDay(2030, 6, 20));
      // A TZID value keeps its written date under both.
      expect(dateOf(west, 't'), utcDay(2030, 6, 20));
      expect(dateOf(east, 't'), utcDay(2030, 6, 20));
    });
  });

  group('times of day (#2423)', () {
    CalendarImportCandidate one(
      List<String> event, {
      DateTime Function(DateTime utc)? toLocal,
    }) => plan(_cal([event]), toLocal: toLocal).candidates.single;
    (int?, int?) minutes(CalendarImportCandidate c) =>
        (c.startMinute, c.endMinute);
    DateTime Function(DateTime) offset(int hours) =>
        (u) => u.add(Duration(hours: hours));

    test('a floating start and end are taken as written', () {
      final c = one([
        'UID:a',
        'DTSTART:20300620T193000',
        'DTEND:20300620T223000',
      ]);
      expect(minutes(c), (1170, 1350));
    });

    test('a TZID time is taken as written, under any reader zone', () {
      for (final hours in [-8, 0, 9]) {
        final c = one([
          'UID:t',
          'DTSTART;TZID=America/New_York:20300620T193000',
          'DTEND;TZID=America/New_York:20300620T223000',
        ], toLocal: offset(hours));
        expect(minutes(c), (1170, 1350), reason: 'UTC$hours');
        expect(c.date, utcDay(2030, 6, 20));
      }
    });

    test(
      'a Z time is converted to the reader\'s local time, with its date',
      () {
        // 02:30Z-05:30Z: 18:30-21:30 the previous day at UTC-8.
        final west = one([
          'UID:z',
          'DTSTART:20300621T023000Z',
          'DTEND:20300621T053000Z',
        ], toLocal: offset(-8));
        expect(west.date, utcDay(2030, 6, 20));
        expect(minutes(west), (1110, 1290));
        // The same event at UTC+9: 11:30-14:30 on the 21st.
        final east = one([
          'UID:z',
          'DTSTART:20300621T023000Z',
          'DTEND:20300621T053000Z',
        ], toLocal: offset(9));
        expect(east.date, utcDay(2030, 6, 21));
        expect(minutes(east), (690, 870));
      },
    );

    test('an end after midnight is earlier than the start', () {
      final c = one([
        'UID:n',
        'DTSTART:20300620T210000',
        'DTEND:20300621T010000',
      ]);
      expect(minutes(c), (1260, 60));
    });

    test('an event of no length, or a day or more, keeps only its start', () {
      for (final end in [
        '20300620T193000', // no time at all
        '20300621T193000', // exactly a day
        '20300622T200000', // two days
      ]) {
        final c = one(['UID:l', 'DTSTART:20300620T193000', 'DTEND:$end']);
        expect(minutes(c), (1170, null), reason: end);
      }
    });

    test('DURATION gives the same end as DTEND; a day or more gives none', () {
      expect(
        minutes(one(['UID:d', 'DTSTART:20300620T193000', 'DURATION:PT3H'])),
        (1170, 1350),
      );
      expect(
        minutes(one(['UID:d', 'DTSTART:20300620T193000', 'DURATION:PT2H45M'])),
        (1170, 1335),
      );
      expect(
        minutes(one(['UID:d', 'DTSTART:20300620T230000', 'DURATION:PT2H'])),
        (1380, 60),
      );
      for (final d in ['P1D', 'P1W', 'PT24H', 'nonsense', '-PT1H', 'PT']) {
        expect(
          minutes(one(['UID:d', 'DTSTART:20300620T193000', 'DURATION:$d'])),
          (1170, null),
          reason: d,
        );
      }
    });

    // A New York reader: EDT (UTC-4) until 06:00Z on 3 November 2030, then
    // EST (UTC-5).
    DateTime newYork(DateTime u) => u.add(
      Duration(hours: u.isBefore(DateTime.utc(2030, 11, 3, 6)) ? -4 : -5),
    );

    test('a Z event across a daylight-saving change ends at the right local '
        'time, from DTEND or DURATION alike', () {
      // 04:00Z-07:00Z: 00:00 EDT to 02:00 EST, three real hours.
      final viaEnd = plan(
        _cal([
          ['UID:e', 'DTSTART:20301103T040000Z', 'DTEND:20301103T070000Z'],
        ]),
        toLocal: newYork,
        on: DateTime(2030, 11, 1),
      ).candidates.single;
      final viaDuration = plan(
        _cal([
          ['UID:e', 'DTSTART:20301103T040000Z', 'DURATION:PT3H'],
        ]),
        toLocal: newYork,
        on: DateTime(2030, 11, 1),
      ).candidates.single;
      expect(minutes(viaEnd), (0, 120));
      expect(minutes(viaDuration), (0, 120));
    });

    test(
      'a Z series carries its real length, not its first wall-clock span',
      () {
        // First occurrence 04:00Z-07:00Z on 3 Nov spans the change; the next
        // (10 Nov, EST) is 23:00-02:00 local, three hours.
        final p = plan(
          _cal([
            [
              'UID:s',
              'DTSTART:20301103T040000Z',
              'DTEND:20301103T070000Z',
              'RRULE:FREQ=WEEKLY;COUNT=2',
            ],
          ]),
          toLocal: newYork,
          on: DateTime(2030, 11, 1),
        );
        expect(
          [for (final c in p.candidates) (c.date, c.startMinute, c.endMinute)],
          [(utcDay(2030, 11, 3), 0, 120), (utcDay(2030, 11, 9), 1380, 120)],
        );
      },
    );

    test('a Z start with DURATION, away from any change', () {
      expect(
        minutes(
          one([
            'UID:zd',
            'DTSTART:20300621T023000Z',
            'DURATION:PT3H',
          ], toLocal: offset(-8)),
        ),
        (1110, 1290),
      );
    });

    test('an end before the start, or inside the start\'s own minute, keeps '
        'only the start', () {
      for (final end in ['20300620T183000', '20300620T193030']) {
        expect(
          minutes(one(['UID:b', 'DTSTART:20300620T193000', 'DTEND:$end'])),
          (1170, null),
          reason: end,
        );
      }
    });

    test('a DATE end on a timed start keeps only the start', () {
      expect(
        minutes(
          one([
            'UID:m',
            'DTSTART:20300620T193000',
            'DTEND;VALUE=DATE:20300621',
          ]),
        ),
        (1170, null),
      );
    });

    test('an override with no DTEND has no end: it does not take the '
        'series\'', () {
      final p = plan(
        _cal([
          [
            'UID:o',
            'DTSTART:20300615T193000',
            'DTEND:20300615T223000',
            'RRULE:FREQ=WEEKLY;COUNT=2',
          ],
          ['UID:o', 'RECURRENCE-ID:20300622T193000', 'DTSTART:20300622T200000'],
        ]),
      );
      expect(p.candidates.last.date, utcDay(2030, 6, 22));
      expect(minutes(p.candidates.last), (1200, null));
    });

    test('two events on one date are listed in start order, an all-day one '
        'first', () {
      final p = plan(
        _cal([
          ['UID:late', 'DTSTART:20300620T210000', 'SUMMARY:Late'],
          ['UID:all', 'DTSTART;VALUE=DATE:20300620', 'SUMMARY:All day'],
          ['UID:early', 'DTSTART:20300620T190000', 'SUMMARY:Early'],
        ]),
      );
      expect(
        [for (final c in p.candidates) c.title],
        ['All day', 'Early', 'Late'],
      );
    });

    test('a start with no end or duration keeps only its start', () {
      expect(minutes(one(['UID:s', 'DTSTART:20300620T193000'])), (1170, null));
    });

    test('an all-day event has no times', () {
      expect(
        minutes(
          one([
            'UID:all',
            'DTSTART;VALUE=DATE:20300620',
            'DTEND;VALUE=DATE:20300621',
          ]),
        ),
        (null, null),
      );
    });

    test("round-trips this app's own timed export", () {
      final ics = programsToICalendar([
        ProgramCalendarEvent(
          programId: 'p-1',
          title: 'Contra',
          date: DateTime.utc(2030, 6, 20),
          updatedAt: DateTime.utc(2030, 1, 1),
          start: const CalendarTimeOfDay(21, 0),
          end: const CalendarTimeOfDay(0, 30),
        ),
      ], now: DateTime.utc(2030));
      final c = plan(ics).candidates.single;
      expect(c.date, utcDay(2030, 6, 20));
      expect(minutes(c), (1260, 30));
    });

    test('every occurrence of a series keeps its times; an override has its '
        'own', () {
      final p = plan(
        _cal([
          [
            'UID:r',
            'DTSTART:20300615T193000',
            'DTEND:20300615T223000',
            'RRULE:FREQ=WEEKLY;COUNT=3',
          ],
          [
            'UID:r',
            'RECURRENCE-ID:20300622T193000',
            'DTSTART:20300622T200000',
            'DTEND:20300622T230000',
          ],
        ]),
      );
      expect(
        [for (final c in p.candidates) (c.date, c.startMinute, c.endMinute)],
        [
          (utcDay(2030, 6, 15), 1170, 1350),
          (utcDay(2030, 6, 22), 1200, 1380),
          (utcDay(2030, 6, 29), 1170, 1350),
        ],
      );
    });
  });

  group('calendarFingerprintChanges (#2354)', () {
    String fp({
      String title = 'T',
      int day = 20,
      String? venue = 'Hall',
      int? start = 1140,
      int? end = 1320,
    }) => calendarEventFingerprint(
      title: title,
      date: DateTime.utc(2030, 6, day),
      venueLabel: venue,
      startMinute: start,
      endMinute: end,
    );

    test('names each field that changed, start and end apart', () {
      expect(calendarFingerprintChanges(fp(), fp(end: 1350)), (
        title: false,
        date: false,
        venue: false,
        start: false,
        end: true,
      ));
      expect(calendarFingerprintChanges(fp(), fp(start: null, end: null)), (
        title: false,
        date: false,
        venue: false,
        start: true,
        end: true,
      ));
      expect(calendarFingerprintChanges(fp(), fp(title: 'U', day: 27)), (
        title: true,
        date: true,
        venue: false,
        start: false,
        end: false,
      ));
    });

    test('calendarFingerprintLocalDateMoved compares the event\'s own '
        'local date, whatever wrote the fingerprint', () {
      DateTime minus4(DateTime u) => u.subtract(const Duration(hours: 4));
      // Now: 20 June locally (UTC-4), written as UTC.
      CalendarImportCandidate utcAt(DateTime utcDate, int minute) =>
          CalendarImportCandidate(
            eventKey: 'k',
            title: 'T',
            date: DateTime.utc(2030, 6, 20),
            asWritten: (date: utcDate, startMinute: minute, endMinute: null),
            startsInUtc: true,
          );
      final now = utcAt(DateTime.utc(2030, 6, 21), 30); // 00:30Z = 20:30
      // Stored from UTC: 23:30Z on 20 June is 19:30 on 20 June: not moved.
      expect(
        calendarFingerprintLocalDateMoved(
          utcAt(DateTime.utc(2030, 6, 20), 23 * 60 + 30).fingerprint,
          now,
          minus4,
        ),
        isFalse,
      );
      // Stored from UTC: 23:30Z on 21 June is 21 June locally: moved.
      expect(
        calendarFingerprintLocalDateMoved(
          utcAt(DateTime.utc(2030, 6, 21), 23 * 60 + 30).fingerprint,
          now,
          minus4,
        ),
        isTrue,
      );
      // Stored from a local time or all-day, on 20 June: not moved; on 21
      // June: moved. Its minute is never read as UTC.
      for (final (day, moved) in [(20, false), (21, true)]) {
        for (final minute in [null, 23 * 60]) {
          expect(
            calendarFingerprintLocalDateMoved(
              calendarEventFingerprint(
                title: 'T',
                date: DateTime.utc(2030, 6, day),
                startMinute: minute,
              ),
              now,
              minus4,
            ),
            moved,
            reason: '$day June, minute $minute',
          );
        }
      }
      // Stored from UTC on the date that is now the local date: 02:00Z on
      // 21 June was 20 June locally, so a reading of 21 June has moved. The
      // UTC mark keeps it from passing as a local 21 June.
      final now21 = CalendarImportCandidate(
        eventKey: 'k',
        title: 'T',
        date: DateTime.utc(2030, 6, 21),
        asWritten: (
          date: DateTime.utc(2030, 6, 21),
          startMinute: 20 * 60,
          endMinute: null,
        ),
        startsInUtc: true,
      );
      expect(
        calendarFingerprintLocalDateMoved(
          utcAt(DateTime.utc(2030, 6, 21), 2 * 60).fingerprint,
          now21,
          minus4,
        ),
        isTrue,
      );
      expect(calendarFingerprintLocalDateMoved(null, now, minus4), isNull);
      expect(
        calendarFingerprintLocalDateMoved('v1:a:b:c', now, minus4),
        isNull,
      );
    });

    test('an unknown or v1 fingerprint, or none, reads as unknown', () {
      expect(calendarFingerprintChanges(null, fp()), isNull);
      expect(calendarFingerprintChanges('v1:a:b:c', fp()), isNull);
      expect(calendarFingerprintChanges('v3:a:b:c:d:e', fp()), isNull);
    });
  });

  group('sanitizing and what is kept', () {
    test('bidi overrides and zero-width characters are stripped from SUMMARY '
        'and LOCATION', () {
      final p = plan(
        _cal([
          [
            'UID:a',
            'DTSTART:20300620',
            'SUMMARY:Con\u202Etra\u200B Night',
            'LOCATION:Glen\u200B Echo\u202D Park\\, 7300 MacArthur Blvd',
          ],
        ]),
      );
      final c = p.candidates.single;
      expect(c.title, 'Contra Night');
      expect(c.venueLabel, 'Glen Echo Park');
    });

    test('only the first LOCATION segment is kept, on one line', () {
      final p = plan(
        _cal([
          [
            'UID:a',
            'DTSTART:20300620',
            r'LOCATION:Glen Echo Park\, 7300 MacArthur Blvd\, Glen Echo\, MD',
          ],
          ['UID:b', 'DTSTART:20300620', r'LOCATION:Town\nHall'],
        ]),
      );
      expect(p.candidates.map((c) => c.venueLabel), [
        'Glen Echo Park',
        isNot(contains('\n')),
      ]);
    });

    test('the venue is the first line before its first comma; a street line '
        'is never kept', () {
      // LOCATION as written in the feed (escaped) => the venue label.
      const cases = <String, String?>{
        // A name, then the address on the following lines.
        r'The Smiths\n12 Elm Street\nSpringfield\, MA 01101': 'The Smiths',
        r'Town Hall\NElm St': 'Town Hall',
        r'\nGlen Echo Park\, 7300 MacArthur Blvd': 'Glen Echo Park',
        // A name holding an ordinal is a name.
        r'1st Church\, 4 Elm St': '1st Church',
        r'4th Street Hall': '4th Street Hall',
        // Only an address, in the shapes calendars and maps write.
        r'12 Elm Street\, Springfield\, MA 01101\, USA': null,
        r'12B Elm Street\nSpringfield': null,
        r'Hauptstraße 5\, 10115 Berlin': null,
        r'#12 Elm Street\, Springfield': null,
        r'No.12 Elm Street': null,
        '12–14 Elm Street\\, Springfield': null,
        r'1-2-3 Jingumae\, Shibuya-ku': null,
        r'12bis Rue de Rivoli\, Paris': null,
        '１２ Elm Street': null,
        'The Smiths\t12 Elm Street': null,
        // A tab still separates an ordinal from the rest of the name.
        '1st\tChurch': '1st Church',
        // Punctuation, brackets or invisible characters around the number.
        '(12) Elm Street': null,
        'Smith residence (12 Elm St)': null,
        'Smiths:12 Elm St': null,
        // A feed that escapes its line breaks twice.
        r'The Smiths\\n12 Elm Street': null,
        'The Smiths\u200B12 Elm Street': null,
        // A comma that is not ASCII splits off the address; an address with
        // no spaces is dropped whole.
        'The Smiths\uFF0C12 Elm Street': 'The Smiths',
        '\u65E5\u672C\u3001\u3012150-0001 \u6771\u4EAC\u90FD': null,
        '\u4E2D\u56FD\u5317\u4EAC\u5E0288\u53F7': null,
        // Numerals other than decimal digits.
        '\u5317\u4EAC\u5E02\u5EFA\u56FD\u8DEF\u516B\u5341\u516B\u53F7': null,
        '\u795E\u5BAE\u524D\u4E00\u4E01\u76EE\\, \u6E0B\u8C37\u533A': null,
        '\u00B9\u00B2 Elm St\\, Springfield': null,
        '\u2460\u2461 Elm Street': null,
        '\u216B Elm Street': null,
        // A street, then its house number in the next part.
        'Calle Mayor\\, n\u00BA 5\\, Madrid': null,
        r'Elm St.\, No. 12': null,
        // A name with an ordinal floor after it is a name.
        r'Grange Hall\, 2nd floor': 'Grange Hall',
        r'Via Roma\, 10\, 20121 Milano': null,
        // A name that holds a number goes with it; the caller can type it.
        r'Studio 54': null,
      };
      final locations = cases.keys.toList();
      final p = plan(
        _cal([
          for (var i = 0; i < locations.length; i++)
            ['UID:loc-$i', 'DTSTART:20300620', 'LOCATION:${locations[i]}'],
        ]),
      );
      expect({
        for (var i = 0; i < locations.length; i++)
          locations[i]: p.candidates
              .singleWhere((c) => c.eventKey == calendarEventKey('loc-$i', ''))
              .venueLabel,
      }, cases);
    });

    test('a title that sanitizes to nothing is empty, for the app to fill', () {
      final p = plan(
        _cal([
          ['UID:a', 'DTSTART:20300620', 'SUMMARY:\u200B\u202E'],
          ['UID:b', 'DTSTART:20300620'],
        ]),
      );
      expect(p.candidates.map((c) => c.title), ['', '']);
    });

    test('the event key is a digest, never the UID', () {
      const uid = 'pat.organiser@example.com';
      final p = plan(
        _cal([
          ['UID:$uid', 'DTSTART:20300620'],
        ]),
      );
      final key = p.candidates.single.eventKey;
      expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(key.contains('example'), isFalse);
      expect(key, calendarEventKey(uid, ''));
    });

    test('an event this app exported names its program', () {
      final p = plan(
        _cal([
          ['UID:abc-123@callers-compendium', 'DTSTART:20300620'],
          ['UID:other@example.com', 'DTSTART:20300620'],
        ]),
      );
      expect(p.candidates.map((c) => c.exportedProgramId), ['abc-123', null]);
    });

    test("round-trips this app's own calendar export", () {
      final ics = programsToICalendar([
        ProgramCalendarEvent(
          programId: 'p-1',
          title: 'Contra, with; a\nbreak ♪ ${'x' * 80}',
          date: DateTime.utc(2030, 6, 20),
          updatedAt: DateTime.utc(2030, 1, 1),
          location: 'Grange Hall, 123 Main St',
        ),
      ], now: DateTime.utc(2030));
      final c = plan(ics).candidates.single;
      expect(c.exportedProgramId, 'p-1');
      expect(c.date, utcDay(2030, 6, 20));
      // The line break is sanitized away (single-line title).
      expect(c.title, startsWith('Contra, with; a'));
      expect(c.title, contains('♪ xxxx'));
      expect(c.venueLabel, 'Grange Hall');
    });
  });

  group('repeating events', () {
    test('a weekly series yields occurrences through day 30, none after', () {
      // Saturdays from 2030-06-15 (a Saturday). Day 30 is 2030-07-15, a
      // Monday; the last Saturday within it is 2030-07-13.
      final p = plan(
        _cal([
          [
            'UID:w',
            'DTSTART;VALUE=DATE:20300601',
            'RRULE:FREQ=WEEKLY;BYDAY=SA',
          ],
        ]),
      );
      expect(dates(p), [
        utcDay(2030, 6, 15),
        utcDay(2030, 6, 22),
        utcDay(2030, 6, 29),
        utcDay(2030, 7, 6),
        utcDay(2030, 7, 13),
      ]);
    });

    test('an occurrence on day 30 is included', () {
      // Day 30 from 2030-06-15 is 2030-07-15, a Monday.
      final p = plan(
        _cal([
          ['UID:m', 'DTSTART:20300527T190000', 'RRULE:FREQ=WEEKLY'],
        ]),
      );
      expect(dates(p).last, utcDay(2030, 7, 15));
      expect(dates(p).first, utcDay(2030, 6, 17));
    });

    test('each occurrence has its own key, from UID and start', () {
      final p = plan(
        _cal([
          ['UID:w', 'DTSTART:20300615T190000', 'RRULE:FREQ=WEEKLY;COUNT=2'],
        ]),
      );
      expect(p.candidates.map((c) => c.eventKey), [
        calendarEventKey('w', '20300615T190000'),
        calendarEventKey('w', '20300622T190000'),
      ]);
    });

    test('a monthly BYDAY=2SA series yields the second Saturday', () {
      final p = plan(
        _cal([
          [
            'UID:m',
            'DTSTART;VALUE=DATE:20300112',
            'RRULE:FREQ=MONTHLY;BYDAY=2SA',
          ],
        ]),
        on: DateTime(2030, 6, 1),
      );
      // June 2030: the 1st is a Saturday, so the second is the 8th.
      expect(dates(p), [utcDay(2030, 6, 8)]);
    });

    test('a monthly last-Friday (-1FR) and BYMONTHDAY=-1 rule', () {
      final p = plan(
        _cal([
          ['UID:f', 'DTSTART:20300125', 'RRULE:FREQ=MONTHLY;BYDAY=-1FR'],
          ['UID:d', 'DTSTART:20300131', 'RRULE:FREQ=MONTHLY;BYMONTHDAY=-1'],
        ]),
        on: DateTime(2030, 6, 1),
      );
      expect(dates(p), [utcDay(2030, 6, 28), utcDay(2030, 6, 30)]);
    });

    test('COUNT is counted from the series start', () {
      // Daily from 2030-06-10, five times: the 10th to the 14th, all before
      // today, so nothing is offered.
      expect(
        plan(
          _cal([
            ['UID:c', 'DTSTART:20300610', 'RRULE:FREQ=DAILY;COUNT=5'],
          ]),
        ).candidates,
        isEmpty,
      );
      expect(
        dates(
          plan(
            _cal([
              ['UID:c', 'DTSTART:20300610', 'RRULE:FREQ=DAILY;COUNT=7'],
            ]),
          ),
        ),
        [utcDay(2030, 6, 15), utcDay(2030, 6, 16)],
      );
    });

    test('UNTIL is inclusive', () {
      final p = plan(
        _cal([
          [
            'UID:u',
            'DTSTART:20300615T190000',
            'RRULE:FREQ=DAILY;UNTIL=20300617T190000',
          ],
          [
            'UID:v',
            'DTSTART;VALUE=DATE:20300615',
            'RRULE:FREQ=DAILY;UNTIL=20300616',
          ],
        ]),
      );
      expect(dates(p), [
        utcDay(2030, 6, 15),
        utcDay(2030, 6, 15),
        utcDay(2030, 6, 16),
        utcDay(2030, 6, 16),
        utcDay(2030, 6, 17),
      ]);
    });

    test('a UTC UNTIL ends a TZID series at the right occurrence, for a '
        'device east or west of UTC', () {
      // 19:00 Berlin (UTC+1 in December) is 18:00Z: UNTIL names the last
      // occurrence exactly, as Google and Apple write it.
      final berlin = _cal([
        [
          'UID:b',
          'DTSTART;TZID=Europe/Berlin:20301201T190000',
          'RRULE:FREQ=WEEKLY;UNTIL=20301215T180000Z',
        ],
      ]);
      expect(
        dates(
          plan(
            berlin,
            on: DateTime(2030, 12, 1),
            toLocal: (u) => u.add(const Duration(hours: 1)),
          ),
        ),
        [utcDay(2030, 12, 1), utcDay(2030, 12, 8), utcDay(2030, 12, 15)],
      );
      // 19:00 Los Angeles (UTC-8) is 03:00Z the next day; a daily series
      // must not gain a day after its last.
      final la = _cal([
        [
          'UID:l',
          'DTSTART;TZID=America/Los_Angeles:20301201T190000',
          'RRULE:FREQ=DAILY;UNTIL=20301204T030000Z',
        ],
      ]);
      expect(
        dates(
          plan(
            la,
            on: DateTime(2030, 12, 1),
            toLocal: (u) => u.subtract(const Duration(hours: 8)),
          ),
        ),
        [utcDay(2030, 12, 1), utcDay(2030, 12, 2), utcDay(2030, 12, 3)],
      );
    });

    test('EXDATE removes an occurrence', () {
      final p = plan(
        _cal([
          [
            'UID:x',
            'DTSTART:20300615T190000',
            'RRULE:FREQ=WEEKLY;COUNT=3',
            'EXDATE:20300622T190000',
          ],
        ]),
      );
      expect(dates(p), [utcDay(2030, 6, 15), utcDay(2030, 6, 29)]);
    });

    test('a RECURRENCE-ID override replaces its occurrence; a cancelled one '
        'removes it', () {
      final p = plan(
        _cal([
          [
            'UID:r',
            'DTSTART:20300615T190000',
            'RRULE:FREQ=WEEKLY;COUNT=3',
            'SUMMARY:Weekly',
          ],
          [
            'UID:r',
            'RECURRENCE-ID:20300622T190000',
            'DTSTART:20300623T190000',
            'SUMMARY:Moved to Sunday',
          ],
          [
            'UID:r',
            'RECURRENCE-ID:20300629T190000',
            'DTSTART:20300629T190000',
            'STATUS:CANCELLED',
          ],
        ]),
      );
      expect(
        [for (final c in p.candidates) (c.date, c.title)],
        [
          (utcDay(2030, 6, 15), 'Weekly'),
          (utcDay(2030, 6, 23), 'Moved to Sunday'),
        ],
      );
      expect(
        p.candidates[1].eventKey,
        calendarEventKey('r', '20300622T190000'),
        reason: 'the override keeps the key of the occurrence it replaces',
      );
    });

    test('an override moved into the window from an occurrence beyond it is '
        'offered on its new date', () {
      final p = plan(
        _cal([
          [
            'UID:r',
            'DTSTART:20300615T190000',
            'RRULE:FREQ=WEEKLY',
            'SUMMARY:Weekly',
          ],
          [
            'UID:r',
            // Saturday 3 August, past day 30; moved to Sunday 7 July.
            'RECURRENCE-ID:20300803T190000',
            'DTSTART:20300707T190000',
            'SUMMARY:Moved in',
          ],
        ]),
      );
      expect(
        [
          for (final c in p.candidates)
            if (c.title == 'Moved in') (c.date, c.eventKey),
        ],
        [(utcDay(2030, 7, 7), calendarEventKey('r', '20300803T190000'))],
      );
    });

    test(
      'FREQ=YEARLY repeats once a year: one occurrence within day 30, and '
      'written and equivalent keys per anniversary across a 12-month window',
      () {
        // The second anniversary is a year on, past day 30.
        final offered = plan(
          _cal([
            [
              'UID:y',
              'DTSTART:20290620T190000',
              'RRULE:FREQ=YEARLY',
              'SUMMARY:Festival',
            ],
          ]),
        );
        expect(
          [for (final c in offered.candidates) (c.date, c.eventKey)],
          [(utcDay(2030, 6, 20), calendarEventKey('y', '20300620T190000'))],
        );
        // The known keys run from 31 days back to the end of the window, so
        // a 12-month window holds two anniversaries: 1 June 2030 and 2031.
        final known = plan(
          _cal([
            [
              'UID:y',
              'DTSTART:20290601T190000',
              'RRULE:FREQ=YEARLY',
              'SUMMARY:Festival',
            ],
          ]),
          windowMonths: 12,
        );
        expect(known.candidates, isEmpty);
        expect(known.knownKeys, {
          calendarEventKey('y', '20300601T190000'),
          calendarEventKey('y', '20300601T190000Z'),
          calendarEventKey('y', '20310601T190000'),
          calendarEventKey('y', '20310601T190000Z'),
        });
      },
    );

    test('an override whose series is not in the feed is offered on its own '
        'date', () {
      final p = plan(
        _cal([
          [
            'UID:r',
            'RECURRENCE-ID:20300622T190000',
            'DTSTART:20300623T190000',
            'SUMMARY:Moved to Sunday',
          ],
        ]),
      );
      expect(
        [for (final c in p.candidates) (c.date, c.title, c.eventKey)],
        [
          (
            utcDay(2030, 6, 23),
            'Moved to Sunday',
            calendarEventKey('r', '20300622T190000'),
          ),
        ],
      );
    });

    test('a rule part outside the supported set yields no programs and a '
        'preview entry', () {
      final p = plan(
        _cal([
          [
            'UID:a',
            'DTSTART:20300615',
            'SUMMARY:Odd one',
            'RRULE:FREQ=WEEKLY;BYSETPOS=1;BYDAY=SA',
          ],
          ['UID:b', 'DTSTART:20300615', 'SUMMARY:Hourly', 'RRULE:FREQ=HOURLY'],
          [
            'UID:c',
            'DTSTART:20300615',
            'SUMMARY:Positional weekly',
            'RRULE:FREQ=WEEKLY;BYDAY=2SA',
          ],
        ]),
      );
      expect(p.candidates, isEmpty);
      expect(p.unreadableSeries, ['Odd one', 'Hourly', 'Positional weekly']);
    });

    test('under a title filter, an unreadable series is listed, and stops '
        'programs being judged missing, only when its title matches', () {
      CalendarImportPlan withUnreadable(String title) => plan(
        _cal([
          ['UID:a', 'DTSTART:20300620', 'SUMMARY:Contra A'],
          ['UID:u', 'DTSTART:20300615', 'SUMMARY:$title', 'RRULE:FREQ=HOURLY'],
        ]),
        titleFilter: 'contra',
      );
      final matching = withUnreadable('Contra night');
      expect(matching.unreadableSeries, ['Contra night']);
      expect(matching.canJudgeMissing, isFalse);
      final other = withUnreadable('Yoga');
      expect(other.unreadableSeries, isEmpty);
      expect(other.canJudgeMissing, isTrue);
    });

    test('WKST is read, and moves weeks for an every-other-week rule', () {
      // Every other week on Sunday and Monday, from Sunday 2030-06-16.
      String body(String wkst) => _cal([
        [
          'UID:k',
          'DTSTART;VALUE=DATE:20300616',
          'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=SU,MO;WKST=$wkst;COUNT=4',
        ],
      ]);
      // Weeks from Monday: Sun 16 is in the week of Mon 10; Mon 17 opens the
      // next week, which is skipped.
      expect(dates(plan(body('MO'))), [
        utcDay(2030, 6, 16),
        utcDay(2030, 6, 24),
        utcDay(2030, 6, 30),
        utcDay(2030, 7, 8),
      ]);
      // Weeks from Sunday: Sun 16 and Mon 17 are one week.
      expect(dates(plan(body('SU'))), [
        utcDay(2030, 6, 16),
        utcDay(2030, 6, 17),
        utcDay(2030, 6, 30),
        utcDay(2030, 7, 1),
      ]);
    });

    test('guard: a series with no end never yields more than 30 days', () {
      for (final rule in [
        'FREQ=DAILY',
        'FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR,SA,SU',
        'FREQ=MONTHLY;BYMONTHDAY=1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,'
            '19,20,21,22,23,24,25,26,27,28,29,30,31',
      ]) {
        final p = plan(
          _cal([
            ['UID:n', 'DTSTART;VALUE=DATE:20000101', 'RRULE:$rule'],
          ]),
          windowMonths: 12,
        );
        expect(p.candidates, hasLength(31), reason: rule);
        expect(dates(p).first, utcDay(2030, 6, 15), reason: rule);
        expect(dates(p).last, utcDay(2030, 7, 15), reason: rule);
      }
    });

    test('a series is read 30 days ahead even when the window is shorter', () {
      // One walk serves the offers and the known keys: it must reach the
      // later of the window's end and day 30.
      for (final months in [0, 1]) {
        final p = plan(
          _cal([
            ['UID:d', 'DTSTART;VALUE=DATE:20300101', 'RRULE:FREQ=DAILY'],
          ]),
          windowMonths: months,
          on: DateTime(2031, 2, 1),
        );
        expect(p.candidates, hasLength(31), reason: '$months months');
        expect(dates(p).last, utcDay(2031, 3, 3), reason: '$months months');
      }
    });

    test('moving the clock forward a week offers the newly in-range '
        'occurrences', () {
      final body = _cal([
        ['UID:w', 'DTSTART;VALUE=DATE:20300601', 'RRULE:FREQ=WEEKLY;BYDAY=SA'],
      ]);
      final first = plan(body).candidates.map((c) => c.eventKey).toSet();
      final later = plan(body, on: DateTime(2030, 6, 22)).candidates;
      final fresh = [
        for (final c in later)
          if (!first.contains(c.eventKey)) c.date,
      ];
      expect(fresh, [utcDay(2030, 7, 20)]);
    });
  });

  // Pre-release audit findings SEC-03, E1-02, E1-07, E1-10 and E1-11: feeds
  // that froze the import, the event cap, a cut-off feed, and dates written
  // in another form than DTSTART.
  group('slow and hostile feeds', () {
    test('year 0000 is not a date, so a start in it is unreadable', () {
      expect(ICalDateValue.tryParse('00000101'), isNull);
      expect(ICalDateValue.tryParse('00000101T190000Z'), isNull);
      expect(ICalDateValue.tryParse('00010101')?.year, 1);
      final feed = parseICalFeed(
        _cal([
          ['UID:z', 'DTSTART:00000101', 'RRULE:FREQ=DAILY;COUNT=999999999'],
        ]),
      );
      expect(feed.events, isEmpty);
      expect(feed.skippedNoStart, 1);
    });

    test('guard: a line folded hundreds of thousands of times after old-Mac '
        '(bare CR) line ends is unfolded in linear time', () async {
      // Unfixed, joining the lines one `+=` at a time took 2.8 s for 256,000
      // folds; eight times as many was still running after 400 s. That
      // time goes on copying strings, which no count of the reader's steps
      // can see, so the parse runs in its own isolate and the test waits
      // for it with a deadline: the fixed reader takes well under a second,
      // and the unfixed one is stopped at the deadline instead of holding
      // the run until the job's own time limit.
      const folds = 2048000;
      final summary = await _finishesWithin(const Duration(minutes: 1), () {
        final body = StringBuffer(
          'BEGIN:VCALENDAR\rBEGIN:VEVENT\rUID:a\r'
          'DTSTART;VALUE=DATE:20300620\rSUMMARY:x',
        );
        for (var i = 0; i < folds; i++) {
          body.write('\r y');
        }
        body.write('\rEND:VEVENT\rEND:VCALENDAR\r');
        return parseICalFeed(body.toString()).events.single.summary;
      });
      expect(summary, 'x${'y' * folds}');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('guard: COUNT series dated far back are counted within a fixed '
        'amount of work, and one that would take longer is not read', () {
      // Unfixed, a series dated from year 1 took about two seconds, walked one
      // day at a time: minutes for a feed of 200. The days tried are now a
      // count, capped across the feed at iCalCountWorkLimit, so this checks
      // the cap through which series are read rather than with a clock. Each
      // of the first two needs three fifths of the cap: the first is counted
      // and the second would pass it, so it is not read. Nor is the third,
      // with some 70 days to count before the window, which the days left
      // would cover: once the cap is reached, no later series with days to
      // count is read.
      String dtstart(int daysBack) {
        final d = DateTime.utc(2030, 6, 15).subtract(Duration(days: daysBack));
        return 'DTSTART:${d.year.toString().padLeft(4, '0')}'
            '${d.month.toString().padLeft(2, '0')}'
            '${d.day.toString().padLeft(2, '0')}';
      }

      List<String> daily(String title, int daysBack) => [
        'UID:$title',
        dtstart(daysBack),
        'RRULE:FREQ=DAILY;COUNT=999999999',
        'SUMMARY:$title',
      ];
      final farBack = iCalCountWorkLimit * 3 ~/ 5;
      expect(
        DateTime.utc(2030, 6, 15).subtract(Duration(days: farBack)).year,
        greaterThanOrEqualTo(1),
        reason:
            'iCalCountWorkLimit has grown past the days back to year 1, the '
            'earliest a feed can date a series',
      );
      final p = plan(
        _cal([
          daily('First', farBack),
          daily('Second', farBack),
          daily('Short', 100),
        ]),
        windowMonths: 12,
      );
      expect(p.unreadableSeries, ['Second', 'Short']);
      expect({for (final c in p.candidates) c.title}, {'First'});
      expect(p.canJudgeMissing, isFalse);
    });

    test('guard: a COUNT walk stops once it has tried as many days as it '
        'may, rather than finishing and then refusing', () {
      // The feed's cap reaches each series as the walk's maxTries. A daily
      // rule asks beforeOrAtUntil of every day it tries before the window,
      // so counting those calls shows where the walk stopped without a
      // clock: one that ran on from year 1 and only then compared its tries
      // with the cap would make about 740,000.
      final rule = ICalRecurrence.tryParse('FREQ=DAILY;COUNT=999999999')!;
      var asked = 0;
      final walk = rule.datesThrough(
        DateTime.utc(1, 1, 1),
        DateTime.utc(2030, 7, 15),
        from: DateTime.utc(2030, 5, 15),
        beforeOrAtUntil: (_) {
          asked++;
          return true;
        },
        maxTries: 1000,
      );
      expect(walk, isNull);
      expect(asked, lessThanOrEqualTo(1000));
    });

    test('an old COUNT series still running ends on its last occurrence', () {
      // Weekly on Saturdays from 6 Jan 1990: the 2,113th is 29 June 2030.
      List<DateTime> weekly(int count) => dates(
        plan(
          _cal([
            [
              'UID:w',
              'DTSTART;VALUE=DATE:19900106',
              'RRULE:FREQ=WEEKLY;COUNT=$count',
            ],
          ]),
        ),
      );
      expect(weekly(2113), [
        utcDay(2030, 6, 15),
        utcDay(2030, 6, 22),
        utcDay(2030, 6, 29),
      ]);
      expect(weekly(2112), [utcDay(2030, 6, 15), utcDay(2030, 6, 22)]);
      // DTSTART counts even off the rule's days: from Friday 5 January 1990,
      // the first of 2,113 is that Friday, so the last Saturday is the 22nd.
      expect(
        dates(
          plan(
            _cal([
              [
                'UID:f',
                'DTSTART;VALUE=DATE:19900105',
                'RRULE:FREQ=WEEKLY;BYDAY=SA;COUNT=2113',
              ],
            ]),
          ),
        ),
        [utcDay(2030, 6, 15), utcDay(2030, 6, 22)],
      );
      // The second Saturday of each month from January 1980: the 607th is
      // 13 July 2030, and the 606th is 8 June, before today.
      List<DateTime> monthly(int count) => dates(
        plan(
          _cal([
            [
              'UID:m',
              'DTSTART;VALUE=DATE:19800112',
              'RRULE:FREQ=MONTHLY;BYDAY=2SA;COUNT=$count',
            ],
          ]),
        ),
      );
      expect(monthly(607), [utcDay(2030, 7, 13)]);
      expect(monthly(606), isEmpty);
    });

    test('guard: many series sharing one UID offer its overrides once', () {
      // Unfixed, 2,500 series and 2,500 overrides with one UID gave
      // 1,682,500 candidates: every series offered every override.
      const n = 2500;
      final body = _cal([
        for (var i = 0; i < n; i++)
          ['UID:same', 'DTSTART:20300601T190000', 'RRULE:FREQ=YEARLY'],
        for (var i = 0; i < n; i++)
          [
            'UID:same',
            // Each names a different instant.
            'RECURRENCE-ID:2031'
                '${(i ~/ 28 % 12 + 1).toString().padLeft(2, '0')}'
                '${(i % 28 + 1).toString().padLeft(2, '0')}T'
                '${(i ~/ 336).toString().padLeft(2, '0')}0000',
            'DTSTART:20300620T190000',
            'SUMMARY:o$i',
          ],
      ]);
      final p = plan(body);
      // One per override; the series' own next occurrence is a year away.
      expect(p.candidates, hasLength(n));
    });

    test('every series sharing a UID offers its own dates, even after a '
        'cancelled one, and their overrides once', () {
      final p = plan(
        _cal([
          [
            'UID:s',
            'DTSTART;VALUE=DATE:20300601',
            'RRULE:FREQ=WEEKLY',
            'STATUS:CANCELLED',
            'SUMMARY:Cancelled',
          ],
          [
            'UID:s',
            'DTSTART;VALUE=DATE:20300602',
            'RRULE:FREQ=WEEKLY',
            'SUMMARY:Sunday',
          ],
          [
            'UID:s',
            'DTSTART;VALUE=DATE:20300604',
            'RRULE:FREQ=WEEKLY',
            'SUMMARY:Tuesday',
          ],
          [
            'UID:s',
            'RECURRENCE-ID;VALUE=DATE:20300618',
            'DTSTART;VALUE=DATE:20300619',
            'SUMMARY:Moved',
          ],
        ]),
      );
      final titles = [for (final c in p.candidates) c.title];
      expect(titles.where((t) => t == 'Sunday'), hasLength(5));
      // 18, 25 June, 2 and 9 July, less the 18th, which the override moves.
      expect(titles.where((t) => t == 'Tuesday'), hasLength(3));
      expect(titles.where((t) => t == 'Moved'), hasLength(1));
      expect(titles, isNot(contains('Cancelled')));
      expect(
        p.knownKeys,
        contains(calendarEventKey('s', '20300625')),
        reason: "a later series' dates are known, so never a false \"gone\"",
      );
      expect(
        [for (final c in p.candidates) c.date],
        isNot(contains(utcDay(2030, 6, 18))),
        reason: 'the moved occurrence is not offered as well',
      );
    });
  });

  group('the event cap', () {
    String feedOf(int past, {int upcoming = 1}) => _cal([
      for (var i = 0; i < past; i++)
        ['UID:p$i', 'DTSTART;VALUE=DATE:20200101', 'SUMMARY:Past $i'],
      for (var i = 0; i < upcoming; i++)
        ['UID:u$i', 'DTSTART;VALUE=DATE:20300620', 'SUMMARY:Upcoming $i'],
    ]);

    test('past one-off events do not count toward it', () {
      // Oldest first, as a long-lived calendar can be written: unfixed, the
      // cap was spent on the past and the upcoming gig was never read.
      final feed = parseICalFeed(feedOf(6), maxEvents: 3, today: today);
      expect(feed.truncated, isFalse);
      final p = planCalendarImport(
        feed,
        today: today,
        windowMonths: 6,
        toLocal: (u) => u,
      );
      expect(p.candidates.map((c) => c.title), ['Upcoming 0']);
      expect(p.canJudgeMissing, isTrue);
      expect(
        p.knownKeys,
        contains(calendarEventKey('p5', '')),
        reason: 'a past event is still in the calendar',
      );
    });

    test('upcoming events, series and overrides still count', () {
      final feed = parseICalFeed(
        feedOf(2, upcoming: 4),
        maxEvents: 3,
        today: today,
      );
      expect(feed.truncated, isTrue);
      expect(
        feed.events.where((e) => e.summary!.startsWith('Upcoming')),
        hasLength(3),
      );
      final series = parseICalFeed(
        _cal([
          for (var i = 0; i < 4; i++)
            ['UID:s$i', 'DTSTART;VALUE=DATE:20200101', 'RRULE:FREQ=YEARLY'],
        ]),
        maxEvents: 3,
        today: today,
      );
      expect(series.truncated, isTrue);
    });
  });

  group('a feed cut off', () {
    test('a body that ends inside an event, or before END:VCALENDAR, cannot '
        'say what is gone', () {
      final whole = _cal([
        ['UID:a', 'DTSTART;VALUE=DATE:20300620', 'SUMMARY:A'],
        ['UID:b', 'DTSTART;VALUE=DATE:20300625', 'SUMMARY:B'],
      ]);
      expect(parseICalFeed(whole).complete, isTrue);
      expect(plan(whole).canJudgeMissing, isTrue);
      for (final cut in [
        whole.substring(0, whole.indexOf('UID:b') + 4),
        whole.substring(0, whole.indexOf('END:VCALENDAR')),
        // An event never closed, then the calendar closed.
        whole.replaceFirst('SUMMARY:B\r\nEND:VEVENT\r\n', 'SUMMARY:B\r\n'),
      ]) {
        expect(parseICalFeed(cut).complete, isFalse);
        final p = plan(cut);
        expect(p.candidates.map((c) => c.title), contains('A'));
        expect(p.canJudgeMissing, isFalse);
      }
    });
  });

  group('dates written in another form than DTSTART', () {
    DateTime newYork(DateTime u) => u.subtract(const Duration(hours: 4));
    const series = [
      'UID:r',
      'DTSTART;TZID=America/New_York:20300606T190000',
      'DTEND;TZID=America/New_York:20300606T220000',
      'RRULE:FREQ=WEEKLY',
      'SUMMARY:Thursday contra',
    ];

    test(
      'recurrence aliases keep the original date, seconds, UID and zone',
      () {
        final p = plan(
          _cal([
            ['UID:r', 'DTSTART:20300620T001530', 'RRULE:FREQ=DAILY;COUNT=1'],
          ]),
          toLocal: (u) => u.add(const Duration(hours: 5, minutes: 30)),
        );
        final c = p.candidates.single;
        expect(c.matchingEventKeys, {
          calendarEventKey('r', '20300620T001530'),
          calendarEventKey('r', '20300619T184530Z'),
        });
        expect(p.knownKeys, c.matchingEventKeys.toSet());
      },
    );

    test('a rollback never aliases two distinct UTC occurrences', () {
      DateTime rollback(DateTime u) => u.subtract(
        Duration(hours: u.isBefore(DateTime.utc(2030, 11, 3, 6)) ? 4 : 5),
      );
      final p = plan(
        _cal([
          for (final time in ['053000Z', '063000Z'])
            ['UID:r', 'DTSTART:20301103T$time', 'RRULE:FREQ=DAILY;COUNT=1'],
        ]),
        on: DateTime(2030, 11, 1),
        toLocal: rollback,
      );
      expect(p.candidates, hasLength(2));
      expect(
        p.candidates.first.matchingEventKeys.toSet().intersection(
          p.candidates.last.matchingEventKeys.toSet(),
        ),
        isEmpty,
      );
      expect(p.knownKeys, {
        calendarEventKey('r', '20301103T053000Z'),
        calendarEventKey('r', '20301103T063000Z'),
      });
    });

    test('a RECURRENCE-ID in UTC replaces the occurrence it names', () {
      final p = plan(
        _cal([
          series,
          [
            'UID:r',
            'RECURRENCE-ID:20300620T230000Z',
            'DTSTART;TZID=America/New_York:20300621T190000',
            'SUMMARY:Moved to Friday',
          ],
        ]),
        toLocal: newYork,
      );
      expect(
        [for (final c in p.candidates) (c.date.day, c.title)],
        [
          (21, 'Moved to Friday'),
          (27, 'Thursday contra'),
          (4, 'Thursday contra'),
          (11, 'Thursday contra'),
        ],
      );
      expect(
        p.candidates.first.eventKey,
        calendarEventKey('r', '20300620T230000Z'),
        reason: 'keyed as the override writes it, as its known key is',
      );
      expect(p.knownKeys, contains(p.candidates.first.eventKey));
    });

    test('an EXDATE in UTC removes the occurrence it names', () {
      final p = plan(
        _cal([
          [...series, 'EXDATE:20300620T230000Z'],
        ]),
        toLocal: newYork,
      );
      expect([for (final c in p.candidates) c.date.day], [27, 4, 11]);
      expect(
        p.knownKeys,
        isNot(contains(calendarEventKey('r', '20300620T190000'))),
        reason: 'a deleted occurrence is gone',
      );
    });

    test('a UTC UNTIL on an all-day series ends on its own date, in any '
        'zone', () {
      final body = _cal([
        [
          'UID:a',
          'DTSTART;VALUE=DATE:20300616',
          'RRULE:FREQ=DAILY;UNTIL=20300618T000000Z',
        ],
      ]);
      for (final hours in [-5, 0, 9]) {
        expect(
          dates(plan(body, toLocal: (u) => u.add(Duration(hours: hours)))),
          [utcDay(2030, 6, 16), utcDay(2030, 6, 17), utcDay(2030, 6, 18)],
          reason: 'UTC$hours',
        );
      }
      // The last day's local midnight in a calendar two hours east of
      // Greenwich, read there.
      expect(
        dates(
          plan(
            body.replaceFirst('20300618T000000Z', '20300617T220000Z'),
            toLocal: (u) => u.add(const Duration(hours: 2)),
          ),
        ),
        [utcDay(2030, 6, 16), utcDay(2030, 6, 17), utcDay(2030, 6, 18)],
      );
      // The last day's end in UTC gains no day east of Greenwich.
      expect(
        dates(
          plan(
            body.replaceFirst('20300618T000000Z', '20300618T235959Z'),
            toLocal: (u) => u.add(const Duration(hours: 9)),
          ),
        ),
        [utcDay(2030, 6, 16), utcDay(2030, 6, 17), utcDay(2030, 6, 18)],
      );
    });
  });
}
