import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show UpdateKind, Variable;
import 'package:test/test.dart';

import '../support/fake_clock.dart';
import 'test_database.dart';

/// Tests for the reactive reads introduced by issue #768
/// ([ProgramRepository.watchCallingHistoryForDance] and
/// [ProgramRepository.watchProgramDerivedCounts]).
///
/// The interesting assertions here are the ones that write to `programs`
/// WITHOUT touching `program_slots` — a soft delete and its undo. Those are the
/// writes that fail silently if `programs` is missing from the streams'
/// declared `readsFrom` set: the query still returns the right rows when it is
/// re-run, so nothing looks broken, but nothing ever re-runs it. Drop
/// `_programDerivedTables` down to `{_db.programSlots}` and every test in this
/// file marked GUARD times out.
void main() {
  final now = DateTime.utc(2026, 1, 1);

  late CompendiumDatabase db;
  late ProgramRepository programs;
  late DanceRepository dances;

  setUp(() async {
    db = openTestDatabase();
    programs = ProgramRepository(db);
    dances = DanceRepository(db, contraTaxonomy);
    await dances.create(
      Dance(
        id: 'd1',
        title: 'Chase the Squirrel',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await dances.create(
      Dance(id: 'd2', title: 'Petronella', createdAt: now, updatedAt: now),
    );
  });

  tearDown(() => db.close());

  Program program({
    required String id,
    String title = 'Spring Dance',
    List<ProgramSlot> slots = const [],
    DateTime? updatedAt,
  }) => Program(
    id: id,
    title: title,
    slots: slots,
    createdAt: now,
    updatedAt: updatedAt ?? now,
  );

  group('watchFormsByProgram (ADR-006)', () {
    test('GUARD: follows a dance deleted and restored, which writes only '
        'dances', () async {
      await dances.create(
        Dance(
          id: 'e1',
          title: 'Hole in the Wall',
          form: DanceForm.ecd,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await programs.create(
        program(
          id: 'mixed',
          slots: [
            ProgramSlot(id: 'm1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 'm2', position: 1, danceId: 'e1'),
          ],
        ),
      );
      final probe = _Probe(programs.watchFormsByProgram());
      addTearDown(probe.cancel);
      expect(await probe.next(), {
        'mixed': {DanceForm.contra, DanceForm.ecd},
      });
      await dances.softDelete('e1', at: DateTime.utc(2026, 2));
      expect(await probe.next(), {
        'mixed': {DanceForm.contra},
      });
      await dances.restore('e1', at: DateTime.utc(2026, 3));
      expect(await probe.next(), {
        'mixed': {DanceForm.contra, DanceForm.ecd},
      });
    });
  });

  group('watchCallingHistoryForDance', () {
    test('derives venue counts from matching records', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd1'),
          ],
        ).copyWith(venue: '  Town   Hall '),
      );
      await programs.create(
        program(
          id: 'p2',
          slots: [ProgramSlot(id: 's3', position: 0, danceId: 'd1')],
        ).copyWith(venue: 'town hall'),
      );

      final history = await programs.watchCallingHistoryForDance('d1').first;

      expect(history.venueCounts, hasLength(1));
      expect(history.venueCounts.single.venueId, isNull);
      expect(history.venueCounts.single.venue, 'Town Hall');
      expect(history.venueCounts.single.count, 3);
    });

    test('emits the current history immediately on listen', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      final probe = _Probe(programs.watchCallingHistoryForDance('d1'));
      addTearDown(probe.cancel);

      final first = await probe.next();
      expect(first.records.map((r) => r.slotId), ['s1']);
    });

    test('re-emits when a slot referencing the dance is added', () async {
      final probe = _Probe(programs.watchCallingHistoryForDance('d1'));
      addTearDown(probe.cancel);
      expect((await probe.next()).records, isEmpty);

      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      expect((await probe.next()).records.map((r) => r.slotId), ['s1']);
    });

    test(
      'GUARD re-emits when the program is soft-deleted — a write that touches '
      'the programs table only',
      () async {
        await programs.create(
          program(
            id: 'p1',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );
        final probe = _Probe(programs.watchCallingHistoryForDance('d1'));
        addTearDown(probe.cancel);
        expect((await probe.next()).records, hasLength(1));

        await programs.softDelete('p1', at: DateTime.utc(2026, 2));

        expect((await probe.next()).records, isEmpty);
      },
    );

    test('GUARD re-emits when a soft-deleted program is restored — undo is a '
        'programs-only write too', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      await programs.softDelete('p1', at: DateTime.utc(2026, 2));
      final probe = _Probe(programs.watchCallingHistoryForDance('d1'));
      addTearDown(probe.cancel);
      expect((await probe.next()).records, isEmpty);

      await programs.restore('p1', at: DateTime.utc(2026, 3));

      expect((await probe.next()).records.map((r) => r.slotId), ['s1']);
    });

    test('half-calling stats ride the same stream', () async {
      // A break slot is what makes the halves derivable, so the stats have
      // something to attribute (see [Program.sectionsForSlots]).
      await programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 'b1', position: 1, text: Program.breakSlotText),
            ProgramSlot(id: 's2', position: 2, danceId: 'd2'),
          ],
        ),
      );
      final probe = _Probe(
        programs.watchCallingHistoryForDance('d1', performedOnly: true),
      );
      addTearDown(probe.cancel);
      expect((await probe.next()).halfStats.hasAny, isFalse);

      await programs.update(
        program(
          id: 'p1',
          updatedAt: DateTime.utc(2026, 2),
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 2),
            ),
            ProgramSlot(id: 'b1', position: 1, text: Program.breakSlotText),
            ProgramSlot(id: 's2', position: 2, danceId: 'd2'),
          ],
        ),
      );

      final after = await probe.next();
      expect(after.records.map((r) => r.slotId), ['s1']);
      expect(
        after.halfStats.hasAny,
        isTrue,
        reason:
            'the stats are derived from the same two tables, so they must '
            'arrive with the history rather than one emit later',
      );
    });

    test(
      'half-stats derived from the emitted rows equal the one-shot read, under '
      'both performedOnly settings',
      () async {
        // The case where the two program-id sets could diverge: `p2` contains
        // the dance but never performed it, so it is in
        // `halfCallingStatsForDance`'s id query yet absent from a
        // performed-only history. It must not change the answer.
        await programs.create(
          program(
            id: 'p1',
            slots: [
              ProgramSlot(
                id: 's1',
                position: 0,
                danceId: 'd1',
                performedAt: DateTime.utc(2026, 2),
              ),
              ProgramSlot(id: 'b1', position: 1, text: Program.breakSlotText),
              ProgramSlot(id: 's2', position: 2, danceId: 'd2'),
            ],
          ),
        );
        await programs.create(
          program(
            id: 'p2',
            title: 'Never performed',
            slots: [
              ProgramSlot(id: 's3', position: 0, danceId: 'd1'),
              ProgramSlot(id: 'b2', position: 1, text: Program.breakSlotText),
              ProgramSlot(id: 's4', position: 2, danceId: 'd2'),
            ],
          ),
        );

        for (final performedOnly in [false, true]) {
          final probe = _Probe(
            programs.watchCallingHistoryForDance(
              'd1',
              performedOnly: performedOnly,
            ),
          );
          addTearDown(probe.cancel);

          expect(
            (await probe.next()).halfStats,
            await programs.halfCallingStatsForDance(
              'd1',
              performedOnly: performedOnly,
            ),
            reason: 'performedOnly: $performedOnly',
          );
        }
      },
    );

    test('agrees with the one-shot read under performedOnly', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(
              id: 's2',
              position: 1,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 2),
            ),
          ],
        ),
      );
      final probe = _Probe(
        programs.watchCallingHistoryForDance('d1', performedOnly: true),
      );
      addTearDown(probe.cancel);

      expect(
        (await probe.next()).records.map((r) => r.slotId),
        (await programs.callingHistoryForDance(
          'd1',
          performedOnly: true,
        )).map((r) => r.slotId),
      );
    });

    testOnFakeClock('issue #340: one write produces exactly one emit', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      final probe = _Probe(programs.watchCallingHistoryForDance('d1'));
      addTearDown(probe.cancel);
      await probe.next();
      final before = probe.values.length;

      // One `update` rewrites the whole slot list (delete-then-reinsert) inside
      // a single transaction; drift coalesces per transaction, so the multiple
      // statements must still reach a subscriber as ONE rebuild.
      await programs.update(
        program(
          id: 'p1',
          title: 'Spring Dance (rev)',
          updatedAt: DateTime.utc(2026, 2),
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
          ],
        ),
      );
      await probe.next();
      await probe.quiet();

      expect(probe.values.length - before, 1);
    });

    testOnFakeClock('ignores writes about a different dance', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      final probe = _Probe(programs.watchCallingHistoryForDance('d1'));
      addTearDown(probe.cancel);
      await probe.next();

      // A write to an unrelated table must not wake this stream at all.
      await dances.update(
        Dance(
          id: 'd2',
          title: 'Petronella (rev)',
          createdAt: now,
          updatedAt: DateTime.utc(2026, 2),
        ),
      );
      await probe.quiet();

      expect(probe.values, hasLength(1));
    });
  });

  group('watchProgramDerivedCounts', () {
    test('emits the current tallies immediately on listen', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
            ProgramSlot(
              id: 's2',
              position: 1,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 2),
            ),
          ],
        ),
      );
      final probe = _Probe(programs.watchProgramDerivedCounts());
      addTearDown(probe.cancel);

      final first = await probe.next();
      expect(first.callCounts['d1']?.all, 2);
      expect(first.callCounts['d1']?.performed, 1);
      expect(first.lastCalled['d1'], DateTime.utc(2026, 2));
    });

    test('re-emits when a dance is added to a program', () async {
      final probe = _Probe(programs.watchProgramDerivedCounts());
      addTearDown(probe.cancel);
      expect((await probe.next()).callCounts, isEmpty);

      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );

      expect((await probe.next()).callCounts['d1']?.all, 1);
    });

    test(
      'GUARD re-emits when the program is soft-deleted — a write that touches '
      'the programs table only',
      () async {
        await programs.create(
          program(
            id: 'p1',
            slots: [
              ProgramSlot(
                id: 's1',
                position: 0,
                danceId: 'd1',
                performedAt: DateTime.utc(2026, 2),
              ),
            ],
          ),
        );
        final probe = _Probe(programs.watchProgramDerivedCounts());
        addTearDown(probe.cancel);
        final first = await probe.next();
        expect(first.callCounts['d1']?.all, 1);
        expect(first.lastCalled, contains('d1'));

        await programs.softDelete('p1', at: DateTime.utc(2026, 3));

        final after = await probe.next();
        expect(after.callCounts, isEmpty);
        expect(
          after.lastCalled,
          isEmpty,
          reason:
              'last-called rides this stream, so it must be refreshed by the '
              'same emit rather than lag a write behind the counts',
        );
      },
    );

    test('each emit is one consistent snapshot: tallies and last-called move '
        'together', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      final probe = _Probe(programs.watchProgramDerivedCounts());
      addTearDown(probe.cancel);
      final first = await probe.next();
      expect(first.callCounts['d1']?.performed, 0);
      expect(first.lastCalled, isNot(contains('d1')));

      // Marking the slot performed changes BOTH halves of the value. They
      // come from one query, so no emit can carry the new tally beside the
      // old timestamp (or the reverse) — which a second, separately-timed
      // read could produce.
      await programs.update(
        program(
          id: 'p1',
          updatedAt: DateTime.utc(2026, 2),
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 2),
            ),
          ],
        ),
      );

      final after = await probe.next();
      expect(after.callCounts['d1']?.performed, 1);
      expect(after.lastCalled['d1'], DateTime.utc(2026, 2));
    });

    test('agrees with the one-shot reads it shares a query with', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 2),
            ),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
          ],
        ),
      );
      final probe = _Probe(programs.watchProgramDerivedCounts());
      addTearDown(probe.cancel);

      final emitted = await probe.next();
      expect(emitted.callCounts, await programs.countByDance());
      expect(emitted.lastCalled, await programs.lastCalledByDance());
      // d2 has been called but never performed, so it carries a tally and no
      // last-called stamp — the case the shared query has to get right, since
      // the last-called `MAX(CASE WHEN performed_at IS NOT NULL …)` returns
      // NULL rather than dropping the row.
      expect(emitted.callCounts['d2']?.all, 1);
      expect(emitted.lastCalled, isNot(contains('d2')));
    });

    test('the one-shot sibling reads the same query, once', () async {
      await programs.create(
        program(
          id: 'p1',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'd1',
              performedAt: DateTime.utc(2026, 2),
            ),
            ProgramSlot(id: 's2', position: 1, danceId: 'd2'),
          ],
        ),
      );

      final both = await programs.programDerivedCounts();
      expect(both.callCounts, await programs.countByDance());
      expect(both.lastCalled, await programs.lastCalledByDance());
    });

    testOnFakeClock(
      'issue #340: one write produces exactly one emit',
      () async {
        await programs.create(
          program(
            id: 'p1',
            slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          ),
        );
        final probe = _Probe(programs.watchProgramDerivedCounts());
        addTearDown(probe.cancel);
        await probe.next();
        final before = probe.values.length;

        await programs.update(
          program(
            id: 'p1',
            updatedAt: DateTime.utc(2026, 2),
            slots: [
              ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
              ProgramSlot(id: 's2', position: 1, danceId: 'd1'),
            ],
          ),
        );
        await probe.next();
        await probe.quiet();

        expect(probe.values.length - before, 1);
      },
    );
  });

  group('watchAll', () {
    test('emits the current list immediately on listen', () async {
      await programs.create(program(id: 'p1', title: 'Spring Dance'));
      final probe = _Probe(programs.watchAll());
      addTearDown(probe.cancel);

      expect((await probe.next()).map((p) => p.id), ['p1']);
    });

    test('GUARD: a slot-only edit re-emits — the assertion drift\'s inferred '
        'read set fails', () async {
      // The single most valuable test in this file. `listAll` selects
      // `programs` and then fans out in Dart to `_slotsForMany`, so the
      // natural implementation — `select(programs).watch()` — depends on
      // `programs` alone and never hears about this write. It would pass
      // every other test here.
      await programs.create(
        program(
          id: 'p1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        ),
      );
      final probe = _Probe(programs.watchAll());
      addTearDown(probe.cancel);
      expect((await probe.next()).single.slots, hasLength(1));

      // Adding a slot through `ProgramRepository.update` would rewrite the
      // parent `programs` row in the same transaction, and that write alone
      // would wake the stream — masking a missing `program_slots` entry
      // entirely. So the slot goes in on its own, touching one table.
      //
      // `customUpdate` with an explicit `updates:` rather than
      // `customStatement`, because a bare statement is invisible to drift's
      // watchers (issues #932, #940) and the test would then fail for the
      // write's reason instead of the stream's.
      await db.customUpdate(
        'INSERT INTO ${db.programSlots.actualTableName} '
        '(id, program_id, position, dance_id) VALUES (?, ?, ?, ?)',
        variables: [
          Variable<String>('s2'),
          Variable<String>('p1'),
          Variable<int>(1),
          Variable<String>('d2'),
        ],
        updates: {db.programSlots},
        updateKind: UpdateKind.insert,
      );

      final next = await probe.next();
      expect(next.single.slots.map((s) => s.id), [
        's1',
        's2',
      ], reason: 'the new slot must reach a subscriber');
    });

    test('GUARD: renaming a program re-emits', () async {
      await programs.create(program(id: 'p1', title: 'Spring Dance'));
      final probe = _Probe(programs.watchAll());
      addTearDown(probe.cancel);
      expect((await probe.next()).single.title, 'Spring Dance');

      await programs.update(
        program(id: 'p1', title: 'Autumn Dance', updatedAt: now),
      );

      expect((await probe.next()).single.title, 'Autumn Dance');
    });

    test('GUARD: a soft delete drops the row from the list', () async {
      await programs.create(program(id: 'p1'));
      final probe = _Probe(programs.watchAll());
      addTearDown(probe.cancel);
      expect(await probe.next(), hasLength(1));

      await programs.softDelete('p1', at: now);

      expect(await probe.next(), isEmpty);
    });

    // `program_provenance` is the third table in the declared set and has NO
    // guard here, deliberately. Nothing writes it alone: the row is deleted and
    // re-inserted inside the same transaction as the `programs` upsert that
    // carries it, so a subscriber would be woken by `programs` even if the
    // entry were missing. A test would therefore pass with the table dropped
    // from the set — it would assert the transaction's shape, not the
    // declaration.
    //
    // It stays in the set because the declaration is a statement about what
    // `listAll` reads, which is checkable by reading `listAll`; a future path
    // that writes provenance on its own would then already be covered. This is
    // the same invariant the Collection sources rely on for join tables, and
    // the same reason it is written down rather than tested.
  });
}

/// Collects a stream's emissions and hands them out one at a time.
///
/// [next] resolves with the next value and FAILS THE TEST BY TIMEOUT if none
/// arrives, which is precisely the shape of the defect these tests guard: a
/// stream whose `readsFrom` set is missing a table does not error, it simply
/// never speaks again.
class _Probe<T> {
  _Probe(Stream<T> stream) {
    _sub = stream.listen((value) {
      values.add(value);
      final waiter = _waiter;
      if (waiter != null && !waiter.isCompleted) {
        _waiter = null;
        waiter.complete(value);
      }
    });
  }

  /// Every value seen so far, in order.
  final values = <T>[];
  late final StreamSubscription<T> _sub;
  Completer<T>? _waiter;
  int _taken = 0;

  /// The next unread emission — already-buffered if one is waiting, otherwise
  /// the next to arrive.
  Future<T> next() {
    if (_taken < values.length) return Future.value(values[_taken++]);
    final completer = Completer<T>();
    _waiter = completer;
    return completer.future
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () => throw TimeoutException(
            'the stream never re-emitted: a write that should have refreshed '
            'this read did not reach a subscriber (check the readsFrom set)',
          ),
        )
        .whenComplete(() => _taken++);
  }

  /// Waits long enough for a stray extra emission to have shown up, so a test
  /// can assert that one did NOT (the over-firing side of issue #340).
  Future<void> quiet() =>
      Future<void>.delayed(const Duration(milliseconds: 60));

  Future<void> cancel() => _sub.cancel();
}
