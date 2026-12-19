import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2026, 7, 10);

  group('ProgramSlot invariants', () {
    test('requires at least one of danceId or text', () {
      expect(() => ProgramSlot(id: 's1', position: 0), throwsArgumentError);
    });

    test('accepts danceId only, text only, and both together', () {
      expect(ProgramSlot(id: 's1', position: 0, danceId: 'd1').danceId, 'd1');
      final textOnly = ProgramSlot(id: 's2', position: 1, text: 'Waltz');
      expect(textOnly.danceId, isNull);
      final both = ProgramSlot(
        id: 's3',
        position: 2,
        danceId: 'd1',
        text: 'call from the floor',
      );
      expect(both.danceId, 'd1');
      expect(both.text, 'call from the floor');
    });

    test('requires purge markers to identify text-only captions', () {
      final tombstone = ProgramSlot(
        id: 's1',
        position: 0,
        text: 'Lady of the Lake',
        isPurgedDance: true,
      );
      expect(tombstone.isPurgedDance, isTrue);
      expect(
        () => ProgramSlot(
          id: 's2',
          position: 1,
          danceId: 'd1',
          text: 'caption',
          isPurgedDance: true,
        ),
        throwsArgumentError,
      );
    });

    test('rejects negative positions', () {
      expect(
        () => ProgramSlot(id: 's1', position: -1, danceId: 'd1'),
        throwsArgumentError,
      );
    });
  });

  group('Program invariants', () {
    test('rejects empty titles', () {
      expect(
        () => Program(id: 'p1', title: ' ', createdAt: now, updatedAt: now),
        throwsArgumentError,
      );
    });

    test('orders slots by position regardless of input order', () {
      final p = Program(
        id: 'p1',
        title: 'Friday night',
        slots: [
          ProgramSlot(id: 's2', position: 1, text: 'break'),
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
        ],
        createdAt: now,
        updatedAt: now,
      );
      expect(p.slots.map((s) => s.id), ['s1', 's2']);
    });

    test('slot list is unmodifiable', () {
      final p = Program(id: 'p1', title: 'T', createdAt: now, updatedAt: now);
      expect(
        () => p.slots.add(ProgramSlot(id: 'x', position: 0, text: 'y')),
        throwsUnsupportedError,
      );
    });
  });

  group('Program.duplicate', () {
    test('deep-copies slots with fresh ids, draft status, no history', () {
      final original = Program(
        id: 'p1',
        title: 'Friday night',
        status: ProgramStatus.performed,
        venue: 'Grange Hall',
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1', performedAt: now),
          ProgramSlot(id: 's2', position: 1, text: 'waltz', isAlt: true),
        ],
        createdAt: now,
        updatedAt: now,
      );
      var n = 0;
      final later = now.add(const Duration(days: 7));
      final copy = original.duplicate(
        newId: 'p2',
        newSlotId: () => 'new${n++}',
        now: later,
      );

      expect(copy.id, 'p2');
      expect(copy.status, ProgramStatus.draft);
      expect(copy.title, original.title);
      expect(copy.venue, original.venue);
      expect(copy.slots, hasLength(2));
      expect(copy.slots.map((s) => s.id), ['new0', 'new1']);
      expect(copy.slots[0].danceId, 'd1');
      expect(copy.slots[0].performedAt, isNull, reason: 'history cleared');
      expect(copy.slots[1].isAlt, isTrue);
      expect(copy.createdAt, later);
    });

    test('clears the event date but keeps the venue (LIFE-7)', () {
      // Duplicating last month's program for next month must not give every
      // dance a second calling-history entry on last month's date.
      final original = Program(
        id: 'p1',
        title: 'Friday night',
        eventDate: now,
        venue: 'Grange Hall',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        createdAt: now,
        updatedAt: now,
      );
      final copy = original.duplicate(
        newId: 'p2',
        newSlotId: () => 'new',
        now: now,
      );
      expect(copy.eventDate, isNull);
      expect(copy.venue, 'Grange Hall');
    });

    test('can retitle the copy', () {
      final p = Program(id: 'p1', title: 'Old', createdAt: now, updatedAt: now);
      expect(
        p
            .duplicate(
              newId: 'p2',
              newSlotId: () => 'x',
              now: now,
              newTitle: 'New',
            )
            .title,
        'New',
      );
    });
  });

  group('soft delete', () {
    test('copyWith sets and clearDeletedAt restores', () {
      final p = Program(id: 'p1', title: 'T', createdAt: now, updatedAt: now);
      final deleted = p.copyWith(deletedAt: now);
      expect(deleted.isDeleted, isTrue);
      expect(deleted.copyWith(clearDeletedAt: true).isDeleted, isFalse);
    });
  });

  group('copyWith clearing nullable fields', () {
    final p = Program(
      id: 'p1',
      title: 'Friday night',
      eventDate: now,
      venue: 'Grange Hall',
      createdAt: now,
      updatedAt: now,
    );

    test('clearEventDate clears the event date', () {
      expect(p.copyWith(clearEventDate: true).eventDate, isNull);
    });

    test('clearVenue clears the venue', () {
      expect(p.copyWith(clearVenue: true).venue, isNull);
    });

    test('without the clear flag the value is preserved', () {
      final unchanged = p.copyWith(title: 'Saturday night');
      expect(unchanged.eventDate, now);
      expect(unchanged.venue, 'Grange Hall');
    });

    test('a set clear flag wins over a passed value', () {
      final later = now.add(const Duration(days: 1));
      expect(
        p.copyWith(eventDate: later, clearEventDate: true).eventDate,
        isNull,
      );
      expect(p.copyWith(venue: 'Elsewhere', clearVenue: true).venue, isNull);
    });
  });

  group('event metadata fields', () {
    test('Program carries band, caller, and dancerLevel', () {
      final p = Program(
        id: 'p1',
        title: 'Contra Night',
        band: 'The Fiddleheads',
        caller: 'Alice',
        dancerLevel: 'intermediate',
        createdAt: now,
        updatedAt: now,
      );
      expect(p.band, 'The Fiddleheads');
      expect(p.caller, 'Alice');
      expect(p.dancerLevel, 'intermediate');
    });

    test('ProgramSlot carries guestCaller and split planned minutes', () {
      final s = ProgramSlot(
        id: 's1',
        position: 0,
        danceId: 'd1',
        guestCaller: 'Bob',
        walkthroughMinutes: 3,
        danceMinutes: 9,
      );
      expect(s.guestCaller, 'Bob');
      expect(s.walkthroughMinutes, 3);
      expect(s.danceMinutes, 9);
      expect(s.plannedTotalMinutes, 12);
    });

    test('split planned minutes are non-negative and allow zero', () {
      expect(
        () => ProgramSlot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          walkthroughMinutes: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () =>
            ProgramSlot(id: 's1', position: 0, danceId: 'd1', danceMinutes: -1),
        throwsArgumentError,
      );
      expect(
        ProgramSlot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          danceMinutes: 0,
        ).danceMinutes,
        0,
      );
    });

    test('Program.copyWith clears band/caller/dancerLevel via flags', () {
      final p = Program(
        id: 'p1',
        title: 'T',
        band: 'B',
        caller: 'C',
        dancerLevel: 'L',
        createdAt: now,
        updatedAt: now,
      );
      final cleared = p.copyWith(
        clearBand: true,
        clearCaller: true,
        clearDancerLevel: true,
      );
      expect(cleared.band, isNull);
      expect(cleared.caller, isNull);
      expect(cleared.dancerLevel, isNull);
      // A set clear flag wins over a passed value.
      expect(p.copyWith(band: 'X', clearBand: true).band, isNull);
      // Without the flag, values pass through / are preserved.
      final updated = p.copyWith(band: 'New');
      expect(updated.band, 'New');
      expect(updated.caller, 'C');
    });

    test(
      'ProgramSlot.copyWith clears guestCaller and split timing via flags',
      () {
        final s = ProgramSlot(
          id: 's1',
          position: 0,
          danceId: 'd1',
          guestCaller: 'Bob',
          walkthroughMinutes: 3,
          danceMinutes: 10,
        );
        final cleared = s.copyWith(
          clearGuestCaller: true,
          clearWalkthroughMinutes: true,
          clearDanceMinutes: true,
        );
        expect(cleared.guestCaller, isNull);
        expect(cleared.walkthroughMinutes, isNull);
        expect(cleared.danceMinutes, isNull);
        expect(
          s.copyWith(danceMinutes: 20, clearDanceMinutes: true).danceMinutes,
          isNull,
        );
        expect(s.copyWith(walkthroughMinutes: 20).walkthroughMinutes, 20);
      },
    );

    test('ProgramSlot.copyWith sets and clears performedAt via flag', () {
      final now = DateTime.utc(2026, 5, 1, 20, 30);
      final s = ProgramSlot(id: 's1', position: 0, danceId: 'd1');
      final marked = s.copyWith(performedAt: now);
      expect(marked.performedAt, now);
      expect(marked.copyWith(clearPerformedAt: true).performedAt, isNull);
      // A set clear flag wins over any value passed for the same field.
      expect(
        marked.copyWith(performedAt: now, clearPerformedAt: true).performedAt,
        isNull,
      );
    });

    test('Program.copyWith sets and clears dialectName via its flag', () {
      final p = Program(
        id: 'p1',
        title: 'T',
        dialectName: 'Leads/Follows',
        createdAt: now,
        updatedAt: now,
      );
      expect(p.copyWith(title: 'U').dialectName, 'Leads/Follows');
      expect(
        p.copyWith(dialectName: 'Larks/Robins').dialectName,
        'Larks/Robins',
      );
      expect(p.copyWith(clearDialectName: true).dialectName, isNull);
      // A set clear flag wins over a passed value.
      expect(
        p.copyWith(dialectName: 'X', clearDialectName: true).dialectName,
        isNull,
      );
      // `==` distinguishes programs that differ only by dialectName.
      expect(p == p.copyWith(clearDialectName: true), isFalse);
      expect(p == p.copyWith(), isTrue);
    });

    group('pay (issue #1418)', () {
      Program make({int? minor, String? currency}) => Program(
        id: 'p1',
        title: 'T',
        payMinorUnits: minor,
        payCurrency: currency,
        createdAt: now,
        updatedAt: now,
      );

      test('defaults to no pay', () {
        final p = make();
        expect(p.payMinorUnits, isNull);
        expect(p.payCurrency, isNull);
      });

      test('amount and currency must be set together', () {
        expect(() => make(minor: 100), throwsArgumentError);
        expect(() => make(currency: 'USD'), throwsArgumentError);
        expect(make(minor: 0, currency: 'USD').payMinorUnits, 0);
      });

      test('rejects a negative amount and a malformed currency', () {
        expect(() => make(minor: -1, currency: 'USD'), throwsArgumentError);
        for (final bad in ['usd', 'US', 'USDX', 'U\$D', '']) {
          expect(() => make(minor: 1, currency: bad), throwsArgumentError);
        }
      });

      test('copyWith sets, keeps and clears via clearPay', () {
        final p = make(minor: 25000, currency: 'USD');
        expect(p.copyWith(title: 'U').payMinorUnits, 25000);
        final changed = p.copyWith(payMinorUnits: 30000, payCurrency: 'EUR');
        expect(changed.payMinorUnits, 30000);
        expect(changed.payCurrency, 'EUR');
        final cleared = p.copyWith(clearPay: true);
        expect(cleared.payMinorUnits, isNull);
        expect(cleared.payCurrency, isNull);
        expect(
          p.copyWith(payMinorUnits: 1, payCurrency: 'EUR', clearPay: true),
          cleared,
        );
        expect(p == p.copyWith(clearPay: true), isFalse);
        expect(p == p.copyWith(payCurrency: 'EUR'), isFalse);
        expect(p == p.copyWith(), isTrue);
        expect(p.hashCode, p.copyWith().hashCode);
      });

      test('duplicate does not carry pay', () {
        final copy = make(
          minor: 25000,
          currency: 'USD',
        ).duplicate(newId: 'p2', newSlotId: () => 'ns1', now: now);
        expect(copy.payMinorUnits, isNull);
        expect(copy.payCurrency, isNull);
      });
    });

    group('times (#2350)', () {
      Program make({int? start, int? end, int? lesson, int? arrival}) =>
          Program(
            id: 'p1',
            title: 'T',
            startMinute: start,
            endMinute: end,
            lessonMinute: lesson,
            arrivalMinute: arrival,
            createdAt: now,
            updatedAt: now,
          );

      test('default to none', () {
        final p = make();
        expect(p.startMinute, isNull);
        expect(p.endMinute, isNull);
        expect(p.lessonMinute, isNull);
        expect(p.arrivalMinute, isNull);
        expect(p.hasTimes, isFalse);
      });

      test('accept 0 and 1439 and reject values outside 0-1439, each on its '
          'own', () {
        final makers = <String, Program Function(int)>{
          'start': (v) => make(start: v),
          'end': (v) => make(end: v),
          'lesson': (v) => make(lesson: v),
          'arrival': (v) => make(arrival: v),
        };
        for (final MapEntry(key: name, value: build) in makers.entries) {
          expect(build(0).hasTimes, isTrue, reason: name);
          expect(build(1439).hasTimes, isTrue, reason: name);
          expect(() => build(-1), throwsArgumentError, reason: name);
          expect(() => build(1440), throwsArgumentError, reason: name);
        }
        expect(Program.isValidMinuteOfDay(1439), isTrue);
        expect(Program.isValidMinuteOfDay(1440), isFalse);
      });

      test('an end before the start is the next day; an equal end is not', () {
        expect(make(start: 1170, end: 60).endsNextDay, isTrue);
        expect(make(start: 1170, end: 1350).endsNextDay, isFalse);
        expect(make(start: 1170, end: 1170).endsNextDay, isFalse);
        expect(make(end: 60).endsNextDay, isFalse);
        expect(make(start: 1170).endsNextDay, isFalse);
      });

      test('copyWith sets, keeps and clears each time on its own', () {
        final p = make(start: 1170, end: 1350, lesson: 1140, arrival: 1110);
        expect(p.copyWith(title: 'U').startMinute, 1170);
        expect(p.copyWith(endMinute: 1380).endMinute, 1380);
        final cleared = p.copyWith(
          clearStartMinute: true,
          clearLessonMinute: true,
        );
        expect(cleared.startMinute, isNull);
        expect(cleared.lessonMinute, isNull);
        expect(cleared.endMinute, 1350);
        expect(cleared.arrivalMinute, 1110);
        expect(
          p.copyWith(arrivalMinute: 1, clearArrivalMinute: true).arrivalMinute,
          isNull,
        );
        expect(p.copyWith(clearEndMinute: true).endMinute, isNull);
        expect(() => p.copyWith(startMinute: 1440), throwsArgumentError);
      });

      test('== tells apart programs that differ in one time only', () {
        final p = make(start: 1170, end: 1350, lesson: 1140, arrival: 1110);
        expect(p == p.copyWith(), isTrue);
        expect(p == p.copyWith(startMinute: 1171), isFalse);
        expect(p == p.copyWith(endMinute: 1351), isFalse);
        expect(p == p.copyWith(lessonMinute: 1141), isFalse);
        expect(p == p.copyWith(arrivalMinute: 1111), isFalse);
      });

      test('duplicate keeps every time, and still clears the date and pay', () {
        final original = Program(
          id: 'p1',
          title: 'Night',
          eventDate: DateTime.utc(2026, 5, 1),
          payMinorUnits: 25000,
          payCurrency: 'USD',
          startMinute: 1170,
          endMinute: 1350,
          lessonMinute: 1140,
          arrivalMinute: 1110,
          createdAt: now,
          updatedAt: now,
        );
        final copy = original.duplicate(
          newId: 'p2',
          newSlotId: () => 'ns1',
          now: now,
        );
        expect(copy.startMinute, 1170);
        expect(copy.endMinute, 1350);
        expect(copy.lessonMinute, 1140);
        expect(copy.arrivalMinute, 1110);
        expect(copy.eventDate, isNull);
        expect(copy.payMinorUnits, isNull);
      });
    });

    test('duplicate carries dialectName through', () {
      final original = Program(
        id: 'p1',
        title: 'Night',
        dialectName: 'Leads/Follows',
        createdAt: now,
        updatedAt: now,
      );
      final copy = original.duplicate(
        newId: 'p2',
        newSlotId: () => 'ns1',
        now: now,
      );
      expect(copy.dialectName, 'Leads/Follows');
    });

    test('duplicate carries the new fields through', () {
      final original = Program(
        id: 'p1',
        title: 'Night',
        band: 'The Fiddleheads',
        caller: 'Alice',
        dancerLevel: 'beginner',
        venueId: 'grange-hall',
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            guestCaller: 'Bob',
            walkthroughMinutes: 3,
            danceMinutes: 9,
            performedAt: now,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final copy = original.duplicate(
        newId: 'p2',
        newSlotId: () => 'ns1',
        now: now,
      );
      expect(copy.band, 'The Fiddleheads');
      expect(copy.caller, 'Alice');
      expect(copy.dancerLevel, 'beginner');
      // The app-local venue link rides through to the duplicate (the copy is a
      // clone of the same event, so it keeps the same venue).
      expect(copy.venueId, 'grange-hall');
      expect(copy.slots.single.guestCaller, 'Bob');
      expect(copy.slots.single.walkthroughMinutes, 3);
      expect(copy.slots.single.danceMinutes, 9);
      // performedAt still resets per existing behavior.
      expect(copy.slots.single.performedAt, isNull);
    });
  });

  group('Program.danceNumbersForSlots (GIG-10)', () {
    test('numbers planned dances only; the last number is the count', () {
      final slots = [
        ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
        ProgramSlot(id: 'b', position: 1, danceId: 'd2', isAlt: true),
        ProgramSlot(id: 'c', position: 2, text: Program.breakSlotText),
        ProgramSlot(id: 'd', position: 3, text: 'Waltz'),
        ProgramSlot(id: 'e', position: 4, danceId: 'd3'),
      ];
      expect(Program.danceNumbersForSlots(slots), [1, null, null, 2, 3]);
      expect(Program.plannedDanceCountOf(slots), 3);
    });

    test('leaves a leading alternate unnumbered', () {
      expect(
        Program.danceNumbersForSlots([
          ProgramSlot(id: 'a', position: 0, danceId: 'd1', isAlt: true),
          ProgramSlot(id: 'b', position: 1, danceId: 'd2'),
        ]),
        [null, 1],
      );
    });
  });

  group('Program.removeSlotPromotingAlternate (LIFE-10)', () {
    final slots = [
      ProgramSlot(id: 'brk', position: 0, text: Program.breakSlotText),
      ProgramSlot(id: 'b', position: 1, danceId: 'd1'),
      ProgramSlot(id: 'b-alt1', position: 2, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 'b-alt2', position: 3, danceId: 'd3', isAlt: true),
      ProgramSlot(id: 'c', position: 4, danceId: 'd4'),
    ];

    test('promotes the first alternate of a removed primary', () {
      final next = Program.removeSlotPromotingAlternate(slots, 1);
      expect(next.map((s) => s.id), ['brk', 'b-alt1', 'b-alt2', 'c']);
      expect(next.map((s) => s.isAlt), [false, false, true, false]);
      // The remaining alternate now belongs to the promoted slot, not to the
      // break above.
      expect(Program.alternateGroupsForSlots(next), [0, 1, 1, 2]);
      expect(Program.alternatePromotedByRemoving(slots, 1), 2);
    });

    test('promotes nothing when an alternate or a lone primary is removed', () {
      final withoutAlt = Program.removeSlotPromotingAlternate(slots, 2);
      expect(withoutAlt.map((s) => s.id), ['brk', 'b', 'b-alt2', 'c']);
      expect(withoutAlt.map((s) => s.isAlt), [false, false, true, false]);
      expect(Program.alternatePromotedByRemoving(slots, 2), isNull);

      final withoutLast = Program.removeSlotPromotingAlternate(slots, 4);
      expect(withoutLast.map((s) => s.isAlt), [false, false, true, true]);
      expect(Program.alternatePromotedByRemoving(slots, 4), isNull);
      expect(Program.alternatePromotedByRemoving(slots, 0), isNull);
    });
  });

  group('moving alternate groups', () {
    // brk | b, b-alt1, b-alt2 | c, c-alt | d
    final slots = [
      ProgramSlot(id: 'brk', position: 0, text: Program.breakSlotText),
      ProgramSlot(id: 'b', position: 1, danceId: 'd1'),
      ProgramSlot(id: 'b-alt1', position: 2, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 'b-alt2', position: 3, danceId: 'd3', isAlt: true),
      ProgramSlot(id: 'c', position: 4, danceId: 'd4'),
      ProgramSlot(id: 'c-alt', position: 5, danceId: 'd5', isAlt: true),
      ProgramSlot(id: 'd', position: 6, danceId: 'd6'),
    ];
    List<String> ids(List<ProgramSlot> s) => [for (final x in s) x.id];
    List<bool> alts(List<ProgramSlot> s) => [for (final x in s) x.isAlt];

    test('alternateGroupRanges lists each primary with its alternates', () {
      expect(Program.alternateGroupRanges(slots), [
        (start: 0, end: 1),
        (start: 1, end: 4),
        (start: 4, end: 6),
        (start: 6, end: 7),
      ]);
      expect(Program.alternateGroupRanges(const []), isEmpty);
    });

    test('a moved primary takes its alternates with it', () {
      // b's group down past c's group (onReorderItem: 1 -> 2).
      final down = Program.moveAlternateGroup(slots, 1, 2);
      expect(ids(down), ['brk', 'c', 'c-alt', 'b', 'b-alt1', 'b-alt2', 'd']);
      expect(alts(down), [false, false, true, false, true, true, false]);

      // d up to the top.
      final up = Program.moveAlternateGroup(slots, 3, 0);
      expect(ids(up), ['d', 'brk', 'b', 'b-alt1', 'b-alt2', 'c', 'c-alt']);
      expect(alts(up), [false, false, false, true, true, false, true]);
      // Every group is the same group it was.
      expect(Program.alternateGroupsForSlots(up), [0, 1, 2, 2, 2, 3, 3]);
    });

    test('a group moved past a stack never lands inside it', () {
      // d up one: it goes above c's whole group, not between c and c-alt.
      final next = Program.moveAlternateGroup(slots, 3, 2);
      expect(ids(next), ['brk', 'b', 'b-alt1', 'b-alt2', 'd', 'c', 'c-alt']);
      expect(alts(next), [false, false, true, true, false, false, true]);
    });

    test('an orphaned leading run keeps its slots when a group moves', () {
      final orphaned = [
        ProgramSlot(id: 'o1', position: 0, danceId: 'd1', isAlt: true),
        ProgramSlot(id: 'o2', position: 1, danceId: 'd2', isAlt: true),
        ProgramSlot(id: 'p', position: 2, danceId: 'd3'),
      ];
      // p above the run: the run's first slot is promoted rather than the
      // run becoming p's alternates.
      final above = Program.moveAlternateGroup(orphaned, 1, 0);
      expect(ids(above), ['p', 'o1', 'o2']);
      expect(alts(above), [false, false, true]);
      // The run moved below p: likewise promoted rather than joining p.
      final below = Program.moveAlternateGroup(orphaned, 0, 1);
      expect(ids(below), ['p', 'o1', 'o2']);
      expect(alts(below), [false, false, true]);
    });

    test('an alternate reorders within its own group only', () {
      final next = Program.moveAlternateWithinGroup(slots, 3, 2);
      expect(ids(next), ['brk', 'b', 'b-alt2', 'b-alt1', 'c', 'c-alt', 'd']);
      expect(alts(next), alts(slots));
      // Not above its primary, not into the next group, not a primary.
      expect(
        () => Program.moveAlternateWithinGroup(slots, 2, 1),
        throwsRangeError,
      );
      expect(
        () => Program.moveAlternateWithinGroup(slots, 3, 4),
        throwsRangeError,
      );
      expect(
        () => Program.moveAlternateWithinGroup(slots, 1, 2),
        throwsRangeError,
      );
    });

    test('an alternate taken out becomes a primary at the boundary', () {
      // b-alt1 out below c's group (gap 3, before d).
      final next = Program.moveAlternateOutOfGroup(
        slots,
        2,
        gap: 3,
        asAlternate: false,
      );
      expect(ids(next), ['brk', 'b', 'b-alt2', 'c', 'c-alt', 'b-alt1', 'd']);
      expect(alts(next), [false, false, true, false, true, false, false]);
    });

    test('an alternate taken out joins the group above the boundary', () {
      final next = Program.moveAlternateOutOfGroup(
        slots,
        2,
        gap: 3,
        asAlternate: true,
      );
      expect(ids(next), ['brk', 'b', 'b-alt2', 'c', 'c-alt', 'b-alt1', 'd']);
      expect(alts(next), [false, false, true, false, true, true, false]);
      expect(Program.alternateGroupsForSlots(next), [0, 1, 1, 2, 2, 2, 3]);
      // There is no group above the first boundary to join.
      expect(
        () => Program.moveAlternateOutOfGroup(
          slots,
          2,
          gap: 0,
          asAlternate: true,
        ),
        throwsRangeError,
      );
    });

    test('a primary is not taken out as an alternate', () {
      expect(
        () => Program.moveAlternateOutOfGroup(
          slots,
          1,
          gap: 3,
          asAlternate: false,
        ),
        throwsArgumentError,
      );
    });

    test('a new primary above an orphaned run promotes its first slot', () {
      final orphaned = [
        ProgramSlot(id: 'o1', position: 0, danceId: 'd1', isAlt: true),
        ProgramSlot(id: 'p', position: 1, danceId: 'd3'),
        ProgramSlot(id: 'p-alt', position: 2, danceId: 'd4', isAlt: true),
      ];
      final next = Program.moveAlternateOutOfGroup(
        orphaned,
        2,
        gap: 0,
        asAlternate: false,
      );
      expect(ids(next), ['p-alt', 'o1', 'p']);
      expect(alts(next), [false, false, false]);
    });
  });

  group('Program.swapSlotDanceKeepingAlternate (#2346)', () {
    final played = DateTime.utc(2026, 7, 9, 20);
    final slots = [
      ProgramSlot(id: 'a', position: 0, danceId: 'd0', performedAt: played),
      ProgramSlot(
        id: 'b',
        position: 1,
        danceId: 'd1',
        text: 'band: slow reel',
        guestCaller: 'Sam',
        walkthroughMinutes: 3,
        danceMinutes: 9,
      ),
      ProgramSlot(id: 'b-alt', position: 2, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 'c', position: 3, danceId: 'd3'),
    ];

    test('keeps the slot and its fields, and the old dance as its first '
        'alternate', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        slots,
        1,
        danceId: 'new',
        alternateId: 'kept',
      );
      expect(next.map((s) => s.id), ['a', 'b', 'kept', 'b-alt', 'c']);
      final swapped = next[1];
      expect(swapped.danceId, 'new');
      expect(swapped.text, 'band: slow reel');
      expect(swapped.guestCaller, 'Sam');
      expect(swapped.walkthroughMinutes, 3);
      expect(swapped.danceMinutes, 9);
      expect(swapped.isAlt, isFalse);
      final kept = next[2];
      expect(kept.danceId, 'd1');
      expect(kept.isAlt, isTrue);
      expect(kept.text, isNull);
      expect(kept.performedAt, isNull);
      // One group: the old dance is an alternate of the new one.
      expect(Program.alternateGroupsForSlots(next), [0, 1, 1, 1, 2]);
    });

    test('the swapped-out dance does not count toward calling history', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        slots,
        1,
        danceId: 'new',
        alternateId: 'kept',
      );
      final counted = {
        for (final s in next)
          if (s.countsTowardCallingHistory) s.danceId,
      };
      expect(counted, isNot(contains('d1')));
      expect(counted, containsAll(['d0', 'new', 'd3']));
    });

    test('choosing one of the slot\'s alternates trades the two dances', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        slots,
        1,
        danceId: 'd2',
        alternateId: 'unused',
      );
      expect(next.map((s) => s.id), ['a', 'b', 'b-alt', 'c']);
      expect(next[1].danceId, 'd2');
      expect(next[1].text, 'band: slow reel');
      expect(next[2].danceId, 'd1');
      expect(next[2].isAlt, isTrue);
    });

    test('an alternate already marked performed is not traded', () {
      final marked = [
        ...slots.take(2),
        slots[2].copyWith(performedAt: played),
        slots[3],
      ];
      final next = Program.swapSlotDanceKeepingAlternate(
        marked,
        1,
        danceId: 'd2',
        alternateId: 'kept',
      );
      expect(next.map((s) => s.id), ['a', 'b', 'kept', 'b-alt', 'c']);
      expect(next[3].danceId, 'd2');
      expect(next[3].performedAt, played);
    });

    // Calling history counts the dance being called and never the one
    // swapped out, in every trade and insert case.
    Set<String?> counted(List<ProgramSlot> list) => {
      for (final s in list)
        if (s.countsTowardCallingHistory) s.danceId,
    };
    final group = [
      ProgramSlot(id: 'p', position: 0, danceId: 'dp', text: 'plan'),
      ProgramSlot(id: 'x', position: 1, danceId: 'dx', isAlt: true),
      ProgramSlot(id: 'y', position: 2, danceId: 'dy', isAlt: true),
      ProgramSlot(id: 'q', position: 3, danceId: 'dq'),
    ];

    test('on the primary, choosing another alternate trades with it', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        group,
        0,
        danceId: 'dy',
        alternateId: 'unused',
      );
      expect(next.map((s) => s.id), ['p', 'x', 'y', 'q']);
      expect(next.map((s) => s.danceId), ['dy', 'dx', 'dp', 'dq']);
      expect(counted(next), {'dy', 'dq'});
    });

    test('on an alternate, a new dance becomes the group\'s primary and the '
        'old primary an alternate', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        group,
        1,
        danceId: 'new',
        alternateId: 'kept',
      );
      expect(next.map((s) => s.id), ['x', 'kept', 'p', 'y', 'q']);
      expect(next.map((s) => s.danceId), ['new', 'dx', 'dp', 'dy', 'dq']);
      expect(next.map((s) => s.isAlt), [false, true, true, true, false]);
      expect(next[2].text, 'plan', reason: 'each slot keeps its own fields');
      expect(counted(next), {'new', 'dq'});
      expect(Program.alternateGroupsForSlots(next), [0, 0, 0, 0, 1]);
    });

    test('on an alternate, choosing the primary\'s dance puts the bailed-on '
        'dance on an alternate, not the primary', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        group,
        1,
        danceId: 'dp',
        alternateId: 'unused',
      );
      expect(next.map((s) => s.id), ['x', 'p', 'y', 'q']);
      expect(next.map((s) => s.danceId), ['dp', 'dx', 'dy', 'dq']);
      expect(next.map((s) => s.isAlt), [false, true, true, false]);
      expect(counted(next), {'dp', 'dq'});
    });

    test('on an alternate, choosing another alternate trades with it and '
        'leads the group', () {
      final next = Program.swapSlotDanceKeepingAlternate(
        group,
        2,
        danceId: 'dx',
        alternateId: 'unused',
      );
      expect(next.map((s) => s.id), ['y', 'p', 'x', 'q']);
      expect(next.map((s) => s.danceId), ['dx', 'dp', 'dy', 'dq']);
      expect(next.map((s) => s.isAlt), [false, true, true, false]);
      expect(counted(next), {'dx', 'dq'});
    });

    test('on an alternate in a group led by a break, the slot is swapped in '
        'place and the break never becomes an alternate', () {
      final led = [
        ProgramSlot(id: 'brk', position: 0, text: Program.breakSlotText),
        ProgramSlot(id: 'x', position: 1, danceId: 'dx', isAlt: true),
        ProgramSlot(id: 'y', position: 2, danceId: 'dy', isAlt: true),
      ];
      final next = Program.swapSlotDanceKeepingAlternate(
        led,
        1,
        danceId: 'new',
        alternateId: 'kept',
      );
      expect(next.map((s) => s.id), ['brk', 'x', 'kept', 'y']);
      expect(next.map((s) => s.danceId), [null, 'new', 'dx', 'dy']);
      expect(next.map((s) => s.isAlt), [false, true, true, true]);
      expect(counted(next), isNot(contains('dx')));
    });

    test('a slot with no dance, or the same dance, is left alone', () {
      final note = [ProgramSlot(id: 'n', position: 0, text: 'Waltz')];
      expect(
        Program.swapSlotDanceKeepingAlternate(
          note,
          0,
          danceId: 'new',
          alternateId: 'kept',
        ),
        note,
      );
      expect(
        Program.swapSlotDanceKeepingAlternate(
          slots,
          1,
          danceId: 'd1',
          alternateId: 'kept',
        ),
        slots,
      );
    });
  });

  group('Program.insertSlotAtGroupBoundary (#2339)', () {
    final slots = [
      ProgramSlot(id: 'a', position: 0, danceId: 'd0'),
      ProgramSlot(id: 'b', position: 1, danceId: 'd1'),
      ProgramSlot(id: 'b-alt1', position: 2, danceId: 'd2', isAlt: true),
      ProgramSlot(id: 'b-alt2', position: 3, danceId: 'd3', isAlt: true),
      ProgramSlot(id: 'brk', position: 4, text: Program.breakSlotText),
      ProgramSlot(id: 'c', position: 5, danceId: 'd4'),
    ];
    ProgramSlot fresh() => ProgramSlot(id: 'new', position: 0, danceId: 'dn');
    List<String> ids(List<ProgramSlot> list) => [for (final s in list) s.id];

    test('before a leading run of orphaned alternates keeps the run its own '
        'group, as it is shown', () {
      final orphans = [
        ProgramSlot(id: 'o', position: 0, danceId: 'd0', isAlt: true),
        ProgramSlot(id: 'o2', position: 1, danceId: 'd1', isAlt: true),
        ProgramSlot(id: 'p', position: 2, danceId: 'd2'),
      ];
      final before = Program.alternateGroupsForSlots(orphans);
      final next = Program.insertSlotAtGroupBoundary(
        orphans,
        1,
        fresh(),
        after: false,
      );
      expect(ids(next), ['new', 'o', 'o2', 'p']);
      expect(next.first.isAlt, isFalse);
      // o is promoted to a planned dance of its own: new, o and p.
      expect(next[1].isAlt, isFalse);
      expect(Program.plannedDanceCountOf(next), 3);
      // The new dance is a group of its own; o and o2 still share theirs.
      final groups = Program.alternateGroupsForSlots(next);
      expect(groups[0], isNot(groups[1]));
      expect(groups[1], groups[2]);
      expect(before[0], before[1]);
    });

    test('before a primary with alternates goes ahead of the whole group', () {
      final next = Program.insertSlotAtGroupBoundary(
        slots,
        1,
        fresh(),
        after: false,
      );
      expect(ids(next), ['a', 'new', 'b', 'b-alt1', 'b-alt2', 'brk', 'c']);
      // The group is untouched: both alternates still belong to b.
      expect(Program.alternateGroupsForSlots(next), [0, 1, 2, 2, 2, 3, 4]);
    });

    test('after a primary goes after its last alternate', () {
      final next = Program.insertSlotAtGroupBoundary(
        slots,
        1,
        fresh(),
        after: true,
      );
      expect(ids(next), ['a', 'b', 'b-alt1', 'b-alt2', 'new', 'brk', 'c']);
      expect(Program.alternateGroupsForSlots(next), [0, 1, 1, 1, 2, 3, 4]);
    });

    test("an alternate's positions are its primary's", () {
      for (final altIndex in [2, 3]) {
        for (final after in [false, true]) {
          expect(
            ids(
              Program.insertSlotAtGroupBoundary(
                slots,
                altIndex,
                fresh(),
                after: after,
              ),
            ),
            ids(
              Program.insertSlotAtGroupBoundary(
                slots,
                1,
                fresh(),
                after: after,
              ),
            ),
            reason: 'alternate at $altIndex, after: $after',
          );
        }
      }
    });

    test('a break or a lone dance is a group of one', () {
      expect(
        ids(Program.insertSlotAtGroupBoundary(slots, 4, fresh(), after: false)),
        ['a', 'b', 'b-alt1', 'b-alt2', 'new', 'brk', 'c'],
      );
      expect(
        ids(Program.insertSlotAtGroupBoundary(slots, 4, fresh(), after: true)),
        ['a', 'b', 'b-alt1', 'b-alt2', 'brk', 'new', 'c'],
      );
      expect(
        ids(Program.insertSlotAtGroupBoundary(slots, 0, fresh(), after: false)),
        ['new', 'a', 'b', 'b-alt1', 'b-alt2', 'brk', 'c'],
      );
      expect(
        ids(Program.insertSlotAtGroupBoundary(slots, 5, fresh(), after: true)),
        ['a', 'b', 'b-alt1', 'b-alt2', 'brk', 'c', 'new'],
      );
    });

    test('the inserted slot is always a primary', () {
      final altSlot = ProgramSlot(
        id: 'new',
        position: 0,
        danceId: 'dn',
        isAlt: true,
      );
      final next = Program.insertSlotAtGroupBoundary(
        slots,
        0,
        altSlot,
        after: true,
      );
      expect(next[1].id, 'new');
      expect(next[1].isAlt, isFalse);
    });

    test('alternateGroupRange spans the primary and its alternates', () {
      expect(Program.alternateGroupRange(slots, 1), (start: 1, end: 4));
      expect(Program.alternateGroupRange(slots, 3), (start: 1, end: 4));
      expect(Program.alternateGroupRange(slots, 4), (start: 4, end: 5));
      // A leading alternate with no primary above starts its own group.
      final orphan = [
        ProgramSlot(id: 'o', position: 0, danceId: 'd0', isAlt: true),
        ProgramSlot(id: 'o2', position: 1, danceId: 'd1', isAlt: true),
        ProgramSlot(id: 'p', position: 2, danceId: 'd2'),
      ];
      expect(Program.alternateGroupRange(orphan, 1), (start: 0, end: 2));
      expect(() => Program.alternateGroupRange(slots, 6), throwsRangeError);
    });
  });

  group('Program.danceSlotCount', () {
    Program program(List<ProgramSlot> slots) => Program(
      id: 'p1',
      title: 'T',
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );

    test('counts primaries and alternates, and skips text and breaks', () {
      final p = program([
        ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
        ProgramSlot(id: 'b', position: 1, danceId: 'd1', isAlt: true),
        ProgramSlot(id: 'c', position: 2, danceId: 'd2', isAlt: true),
        ProgramSlot(id: 'd', position: 3, text: 'd1'),
        ProgramSlot(id: 'e', position: 4, text: Program.breakSlotText),
      ]);
      expect(p.danceSlotCount('d1'), 2);
      expect(p.danceSlotCount('d2'), 1, reason: 'an alternate-only match');
      expect(p.danceSlotCount('absent'), 0);
    });

    test('the static form agrees with the getter for every dance', () {
      final slots = [
        ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
        ProgramSlot(id: 'b', position: 1, danceId: 'd2', isAlt: true),
        ProgramSlot(id: 'c', position: 2, danceId: 'd1'),
      ];
      final counts = Program.danceSlotCountsOf(slots);
      expect(counts, {'d1': 2, 'd2': 1});
      for (final id in ['d1', 'd2', 'd3']) {
        expect(program(slots).danceSlotCount(id), counts[id] ?? 0);
      }
    });
  });

  group('Program.plannedDanceCount', () {
    Program program(List<ProgramSlot> slots) => Program(
      id: 'p1',
      title: 'T',
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );

    test('counts every slot when there are no alternates or break', () {
      expect(
        program([
          ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
          ProgramSlot(id: 'b', position: 1, danceId: 'd2'),
        ]).plannedDanceCount,
        2,
      );
    });

    test('excludes alternates', () {
      expect(
        program([
          ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
          ProgramSlot(id: 'b', position: 1, danceId: 'd2', isAlt: true),
          ProgramSlot(id: 'c', position: 2, text: 'alt stub', isAlt: true),
          ProgramSlot(id: 'd', position: 3, danceId: 'd3'),
        ]).plannedDanceCount,
        2,
      );
    });

    test('excludes the break, including a hand-typed one', () {
      expect(
        program([
          ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
          ProgramSlot(id: 'b', position: 1, text: Program.breakSlotText),
          ProgramSlot(id: 'c', position: 2, danceId: 'd2'),
        ]).plannedDanceCount,
        2,
      );
      expect(
        program([
          ProgramSlot(id: 'a', position: 0, danceId: 'd1'),
          ProgramSlot(id: 'b', position: 1, text: '  bReAk '),
        ]).plannedDanceCount,
        1,
      );
    });

    test(
      'counts text stubs, purge captions, and dance slots noted "Break"',
      () {
        expect(
          program([
            ProgramSlot(id: 'a', position: 0, text: 'bouncy'),
            ProgramSlot(id: 'b', position: 1, text: 'set ender'),
            ProgramSlot(
              id: 'c',
              position: 2,
              text: 'Purged Reel',
              isPurgedDance: true,
            ),
            ProgramSlot(id: 'd', position: 3, text: 'Breakdown'),
            ProgramSlot(id: 'e', position: 4, danceId: 'd1', text: 'Break'),
          ]).plannedDanceCount,
          5,
        );
      },
    );

    test('does not count an orphaned leading alternate', () {
      expect(
        program([
          ProgramSlot(id: 'a', position: 0, danceId: 'd1', isAlt: true),
          ProgramSlot(id: 'b', position: 1, danceId: 'd2'),
        ]).plannedDanceCount,
        1,
      );
    });

    test('is zero for an empty program or one with only a break', () {
      expect(program(const []).plannedDanceCount, 0);
      expect(
        program([
          ProgramSlot(id: 'a', position: 0, text: Program.breakSlotText),
        ]).plannedDanceCount,
        0,
      );
    });
  });

  group('ALT grouping (Program.grouped)', () {
    Program program(List<ProgramSlot> slots) => Program(
      id: 'p1',
      title: 'T',
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );

    ProgramSlot slot(String id, int pos, {bool alt = false}) =>
        ProgramSlot(id: id, position: pos, text: id, isAlt: alt);

    test('all primaries produce one group each with no alternates', () {
      final g = program([slot('a', 0), slot('b', 1), slot('c', 2)]).grouped;
      expect(g.map((x) => x.primary.id), ['a', 'b', 'c']);
      expect(g.every((x) => x.alternates.isEmpty), isTrue);
    });

    test('groups multiple alts under the nearest preceding primary', () {
      final g = program([
        slot('a', 0),
        slot('a1', 1, alt: true),
        slot('a2', 2, alt: true),
        slot('b', 3),
        slot('b1', 4, alt: true),
      ]).grouped;
      expect(g.map((x) => x.primary.id), ['a', 'b']);
      expect(g[0].alternates.map((s) => s.id), ['a1', 'a2']);
      expect(g[1].alternates.map((s) => s.id), ['b1']);
    });

    test('leading/orphaned alt renders without throwing as its own group', () {
      final g = program([
        slot('orphan', 0, alt: true),
        slot('a', 1),
        slot('a1', 2, alt: true),
      ]).grouped;
      expect(g.map((x) => x.primary.id), ['orphan', 'a']);
      expect(g[0].alternates, isEmpty);
      expect(g[1].alternates.map((s) => s.id), ['a1']);
      // Every slot appears exactly once across all groups.
      final all = [
        for (final grp in g) grp.primary.id,
        for (final grp in g) ...grp.alternates.map((s) => s.id),
      ];
      expect(all.toSet(), {'orphan', 'a', 'a1'});
      expect(all, hasLength(3));
    });

    test('empty program yields no groups', () {
      expect(program(const []).grouped, isEmpty);
    });
  });

  group('Program.validate', () {
    Program program(List<ProgramSlot> slots) => Program(
      id: 'p1',
      title: 'T',
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );

    test('is clean for a well-formed program', () {
      final issues = program([
        ProgramSlot(id: 'a', position: 0, text: 'a'),
        ProgramSlot(id: 'a1', position: 1, text: 'a1', isAlt: true),
      ]).validate();
      expect(issues, isEmpty);
    });

    test('warns (non-blocking) about a leading/orphaned alt', () {
      final issues = program([
        ProgramSlot(id: 'orphan', position: 0, text: 'x', isAlt: true),
        ProgramSlot(id: 'a', position: 1, text: 'a'),
      ]).validate();
      expect(issues, hasLength(1));
      expect(issues.single.severity, ValidationSeverity.warning);
      expect(issues.single.code, 'orphaned_alt');
      // User-facing message references position/text, not the internal id.
      expect(issues.single.message, isNot(contains('orphan')));
      expect(issues.single.message, contains('position 1'));
      expect(issues.single.message, contains('"x"'));
    });
  });

  group('break recognition & derived section', () {
    Program program(List<ProgramSlot> slots) => Program(
      id: 'p1',
      title: 'T',
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );

    ProgramSlot dance(String id, int pos) =>
        ProgramSlot(id: id, position: pos, danceId: 'dance-$id');
    ProgramSlot free(String id, int pos, String text) =>
        ProgramSlot(id: id, position: pos, text: text);
    ProgramSlot breakSlot(String id, int pos) =>
        ProgramSlot(id: id, position: pos, text: Program.breakSlotText);

    group('ProgramSlot.isBreak', () {
      test('the canonical break token is a break', () {
        expect(breakSlot('b', 0).isBreak, isTrue);
      });

      test('is case- and whitespace-insensitive on the token', () {
        expect(free('b', 0, ' break ').isBreak, isTrue);
        expect(free('b', 0, 'BREAK').isBreak, isTrue);
        expect(free('b', 0, 'Break').isBreak, isTrue);
      });

      test('does not match other free text or partial tokens', () {
        expect(free('b', 0, 'breakdown').isBreak, isFalse);
        expect(free('b', 0, 'short break after this one').isBreak, isFalse);
        expect(free('b', 0, 'Waltz').isBreak, isFalse);
      });

      test('a dance slot is never a break even if text says break', () {
        expect(
          ProgramSlot(
            id: 'd',
            position: 0,
            danceId: 'd1',
            text: 'break',
          ).isBreak,
          isFalse,
        );
      });
    });

    test('no break: no sections, no first-break index', () {
      final p = program([dance('a', 0), dance('b', 1), free('n', 2, 'Waltz')]);
      expect(p.hasBreak, isFalse);
      expect(p.firstBreakSlotIndex, isNull);
      expect(p.sectionAtIndex(0), isNull);
      expect(p.sectionAtIndex(1), isNull);
      expect(p.sectionAtIndex(2), isNull);
    });

    test('break in the middle splits sections, break slot is neither', () {
      final p = program([
        dance('a', 0),
        dance('b', 1),
        breakSlot('brk', 2),
        dance('c', 3),
        dance('d', 4),
      ]);
      expect(p.hasBreak, isTrue);
      expect(p.firstBreakSlotIndex, 2);
      expect(p.sectionAtIndex(0), 1);
      expect(p.sectionAtIndex(1), 1);
      expect(p.sectionAtIndex(2), isNull);
      expect(p.sectionAtIndex(3), 2);
      expect(p.sectionAtIndex(4), 2);
    });

    test('break first: everything after is second section', () {
      final p = program([breakSlot('brk', 0), dance('a', 1), dance('b', 2)]);
      expect(p.firstBreakSlotIndex, 0);
      expect(p.sectionAtIndex(0), isNull);
      expect(p.sectionAtIndex(1), 2);
      expect(p.sectionAtIndex(2), 2);
    });

    test('break last: everything before is first section', () {
      final p = program([dance('a', 0), dance('b', 1), breakSlot('brk', 2)]);
      expect(p.firstBreakSlotIndex, 2);
      expect(p.sectionAtIndex(0), 1);
      expect(p.sectionAtIndex(1), 1);
      expect(p.sectionAtIndex(2), isNull);
    });

    test('multiple breaks derive numbered sections', () {
      final p = program([
        dance('a', 0),
        breakSlot('brk1', 1),
        dance('b', 2),
        breakSlot('brk2', 3),
        dance('c', 4),
      ]);
      expect(p.firstBreakSlotIndex, 1);
      expect(p.sectionAtIndex(0), 1);
      expect(p.sectionAtIndex(1), isNull);
      expect(p.sectionAtIndex(2), 2);
      expect(p.sectionAtIndex(3), isNull);
      expect(p.sectionAtIndex(4), 3);
    });

    test('sectionAtIndex is null for out-of-range indices', () {
      final p = program([dance('a', 0), breakSlot('brk', 1), dance('b', 2)]);
      expect(p.sectionAtIndex(-1), isNull);
      expect(p.sectionAtIndex(3), isNull);
    });

    group('Program.alternateGroupsForSlots', () {
      ProgramSlot alt(String id, int pos) =>
          ProgramSlot(id: id, position: pos, danceId: 'd$pos', isAlt: true);
      ProgramSlot text(String id, int pos) =>
          ProgramSlot(id: id, position: pos, text: 'Waltz');

      test('a primary and its trailing alternates share a group', () {
        final slots = [
          dance('a', 0),
          dance('b', 1),
          alt('b2', 2),
          alt('b3', 3),
          dance('c', 4),
        ];
        expect(Program.alternateGroupsForSlots(slots), [0, 1, 1, 1, 2]);
      });

      test('a leading orphaned alternate starts its own group', () {
        final slots = [alt('o', 0), alt('o2', 1), dance('a', 2)];
        expect(Program.alternateGroupsForSlots(slots), [0, 0, 1]);
      });

      test('a text-only primary owns the alternates that follow it', () {
        final slots = [dance('a', 0), text('w', 1), alt('x', 2), dance('c', 3)];
        expect(Program.alternateGroupsForSlots(slots), [0, 1, 1, 2]);
      });

      test('empty slot list yields no groups', () {
        expect(Program.alternateGroupsForSlots(const []), isEmpty);
      });

      test('agrees with Program.grouped about who alternates for whom', () {
        final slots = [
          alt('o', 0),
          dance('a', 1),
          alt('a2', 2),
          text('w', 3),
          alt('w2', 4),
          alt('w3', 5),
          dance('c', 6),
        ];
        final program = Program(
          id: 'p',
          title: 'P',
          slots: slots,
          createdAt: now,
          updatedAt: now,
        );
        final ids = Program.alternateGroupsForSlots(slots);
        final byGroup = <int, List<String>>{};
        for (var i = 0; i < slots.length; i++) {
          byGroup.putIfAbsent(ids[i], () => []).add(slots[i].id);
        }
        expect(byGroup.values.toList(), [
          for (final g in program.grouped)
            [g.primary.id, for (final a in g.alternates) a.id],
        ]);
      });
    });

    group('Program.sectionsForSlots', () {
      test('aligns to the slot list and matches sectionAtIndex', () {
        final slots = [
          dance('a', 0),
          dance('b', 1),
          breakSlot('brk', 2),
          dance('c', 3),
        ];
        expect(Program.sectionsForSlots(slots), [1, 1, null, 2]);
      });

      test('all null when there is no break', () {
        final slots = [dance('a', 0), dance('b', 1)];
        expect(Program.sectionsForSlots(slots), [null, null]);
      });

      test('empty slot list yields empty sections', () {
        expect(Program.sectionsForSlots(const []), isEmpty);
      });

      // #3121 F11 (maintainer's option A): the builder no longer makes a break
      // an alternate, but one saved as an alternate is not reinterpreted. It
      // still divides the sections, is not numbered and is not counted.
      test('a break saved as an alternate still counts as a break', () {
        final slots = [
          dance('a', 0),
          ProgramSlot(
            id: 'brk',
            position: 1,
            text: Program.breakSlotText,
            isAlt: true,
          ),
          dance('c', 2),
        ];
        expect(slots[1].isBreak, isTrue);
        expect(Program.sectionsForSlots(slots), [1, null, 2]);
        expect(Program.danceNumbersForSlots(slots), [1, null, 2]);
        expect(Program.plannedDanceCountOf(slots), 2);
      });
    });
  });

  group('Program.stampDanceSlotsPerformed', () {
    Program program({
      DateTime? eventDate,
      List<ProgramSlot> slots = const [],
    }) => Program(
      id: 'p1',
      title: 'Spring Dance',
      eventDate: eventDate,
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );

    test('stamps dance-linked slots that lack performedAt with eventDate', () {
      final eventDate = DateTime.utc(2026, 3, 15);
      final p = program(
        eventDate: eventDate,
        slots: [
          ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ],
      );
      final stamped = p.stampDanceSlotsPerformed(
        fallback: DateTime.utc(2026, 7, 20),
      );
      expect(stamped.slots.map((s) => s.performedAt), [eventDate, eventDate]);
    });

    test('preserves venueId on the stamped copy', () {
      final eventDate = DateTime.utc(2026, 3, 15);
      final p = Program(
        id: 'p1',
        title: 'Spring Dance',
        eventDate: eventDate,
        venueId: 'grange-hall',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        createdAt: now,
        updatedAt: now,
      );
      final stamped = p.stampDanceSlotsPerformed(
        fallback: DateTime.utc(2026, 7, 20),
      );
      // Stamping rebuilds via copyWith, so the app-local venue link must ride
      // through unchanged — guards a future refactor to a direct Program(...)
      // construction that could forget venueId.
      expect(stamped.venueId, 'grange-hall');
      expect(stamped.slots.single.performedAt, eventDate);
    });

    test('uses fallback when the program has no eventDate', () {
      final fallback = DateTime.utc(2026, 7, 20);
      final p = program(
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
      );
      final stamped = p.stampDanceSlotsPerformed(fallback: fallback);
      expect(stamped.slots.single.performedAt, fallback);
    });

    test('never overwrites an existing performedAt (idempotent)', () {
      final existing = DateTime.utc(2025, 1, 1);
      final p = program(
        eventDate: DateTime.utc(2026, 3, 15),
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            performedAt: existing,
          ),
        ],
      );
      final stamped = p.stampDanceSlotsPerformed(
        fallback: DateTime.utc(2026, 7, 20),
      );
      expect(stamped.slots.single.performedAt, existing);
      // Applying twice yields the same result.
      final twice = stamped.stampDanceSlotsPerformed(
        fallback: DateTime.utc(2026, 7, 20),
      );
      expect(twice.slots.single.performedAt, existing);
    });

    test('moves new performed stamps past same-second existing stamps', () {
      final existing = DateTime.utc(2026, 3, 15);
      final p = program(
        eventDate: existing.add(const Duration(milliseconds: 900)),
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            performedAt: existing,
          ),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
        ],
      );

      final stamped = p.stampDanceSlotsPerformed(fallback: now);

      expect(stamped.slots[1].performedAt, existing.add(existenceStampTick));
    });

    test('leaves free-text / note slots untouched', () {
      final p = program(
        eventDate: DateTime.utc(2026, 3, 15),
        slots: [
          ProgramSlot(id: 's1', position: 0, text: 'Waltz break'),
          ProgramSlot(id: 's2', position: 1, text: Program.breakSlotText),
        ],
      );
      final stamped = p.stampDanceSlotsPerformed(
        fallback: DateTime.utc(2026, 7, 20),
      );
      expect(stamped.slots.every((s) => s.performedAt == null), isTrue);
      expect(identical(stamped, p), isTrue);
    });

    test('returns the same instance when nothing needs stamping', () {
      final p = program(
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            performedAt: DateTime.utc(2025, 1, 1),
          ),
        ],
      );
      expect(identical(p.stampDanceSlotsPerformed(fallback: now), p), isTrue);
    });

    // F5: an unused alternate stamped by the status transition would count as
    // called. Skipping alternates here is inferred from the maintainer's
    // ruling that Mark all performed skips them; this is the same bulk stamp.
    test('stamps primaries only, leaving alternates for a hand mark', () {
      final eventDate = DateTime.utc(2026, 3, 15);
      final handMarked = DateTime.utc(2026, 3, 16);
      final p = program(
        eventDate: eventDate,
        slots: [
          ProgramSlot(id: 'chorus', position: 0, danceId: 'chorus-jig'),
          ProgramSlot(
            id: 'hulls',
            position: 1,
            danceId: 'hulls-victory',
            isAlt: true,
          ),
          ProgramSlot(
            id: 'marked-alt',
            position: 2,
            danceId: 'd3',
            isAlt: true,
            performedAt: handMarked,
          ),
        ],
      );
      final stamped = p.stampDanceSlotsPerformed(fallback: now);
      expect(stamped.slots.map((s) => s.performedAt), [
        eventDate,
        null,
        handMarked,
      ]);
    });

    test('returns the same instance when only alternates are unmarked', () {
      final p = program(
        slots: [
          ProgramSlot(
            id: 's1',
            position: 0,
            danceId: 'd1',
            performedAt: DateTime.utc(2025, 1, 1),
          ),
          ProgramSlot(id: 's2', position: 1, danceId: 'd2', isAlt: true),
        ],
      );
      expect(identical(p.stampDanceSlotsPerformed(fallback: now), p), isTrue);
    });
  });

  group('ProgramSlot calling-history predicates', () {
    final stamp = DateTime.utc(2026, 3, 15);
    ProgramSlot slot({
      String? danceId = 'd1',
      bool isAlt = false,
      DateTime? performedAt,
    }) => ProgramSlot(
      id: 's1',
      position: 0,
      danceId: danceId,
      text: danceId == null ? 'Waltz' : null,
      isAlt: isAlt,
      performedAt: performedAt,
    );

    test('a primary counts whether or not it is marked', () {
      expect(slot().countsTowardCallingHistory, isTrue);
      expect(slot(performedAt: stamp).countsTowardCallingHistory, isTrue);
    });

    test('an alternate counts only once it is marked performed', () {
      expect(slot(isAlt: true).countsTowardCallingHistory, isFalse);
      expect(
        slot(isAlt: true, performedAt: stamp).countsTowardCallingHistory,
        isTrue,
      );
    });

    test('a text slot never counts', () {
      expect(slot(danceId: null).countsTowardCallingHistory, isFalse);
    });

    test('a bulk mark targets unmarked primary dance slots only', () {
      expect(slot().isBulkMarkPerformedTarget, isTrue);
      expect(slot(performedAt: stamp).isBulkMarkPerformedTarget, isFalse);
      expect(slot(isAlt: true).isBulkMarkPerformedTarget, isFalse);
      expect(slot(danceId: null).isBulkMarkPerformedTarget, isFalse);
    });
  });
}
