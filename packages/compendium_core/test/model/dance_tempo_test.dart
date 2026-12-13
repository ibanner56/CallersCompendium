// A dance's tempo (`Dance.tempo`, #2969): a whole number of beats per minute,
// 30 to 300, on an English dance only; null when not stated. Schema v43 and
// archive v9 carry it; storage, backup, sync and the Tempo range filter each
// do, and a dance without one encodes exactly as it did before it existed.
import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/serialization/archive_entity_codec.dart'
    show archiveDanceToJson;
import 'package:test/test.dart';

import '../storage/fixtures.dart';
import '../storage/test_database.dart';

/// A sample dance in the one form that keeps a tempo.
Dance _ecd({String id = 'dance-1', String title = 'Chase the Squirrel'}) =>
    // As a save stores it: the sample's contra figures that have an English
    // twin are that twin in an English dance (ADR-010 §4.6), so a stored
    // dance reads back equal.
    upgradeBorrowedTwins(
      sampleDance(id: id, title: title).copyWith(form: DanceForm.ecd),
    ).dance;

Map<String, Object?> _danceJson(Dance dance) =>
    archiveDanceToJson(dance, const {}, includeOptionalFields: true);

void main() {
  group('model', () {
    test('an English dance keeps a tempo from 30 to 300, both included', () {
      expect(kMinDanceTempo, 30);
      expect(kMaxDanceTempo, 300);
      for (final bpm in [30, 112, 300]) {
        expect(_ecd().copyWith(tempo: bpm).tempo, bpm, reason: '$bpm');
      }
    });

    test('a tempo outside the range reads as none, as a file or sync body '
        'that holds one would', () {
      for (final bpm in [0, 29, 301, -120]) {
        expect(_ecd().copyWith(tempo: bpm).tempo, isNull, reason: '$bpm');
      }
    });

    test('only an English dance keeps a tempo: another form clears it, so '
        'moving a dance off ECD drops it', () {
      expect(formHasTempo(DanceForm.ecd), isTrue);
      for (final form in DanceForm.values.where((f) => f != DanceForm.ecd)) {
        expect(formHasTempo(form), isFalse, reason: form.name);
        expect(
          sampleDance().copyWith(form: form, tempo: 112).tempo,
          isNull,
          reason: form.name,
        );
      }
      final english = _ecd().copyWith(tempo: 112);
      final moved = english.copyWith(form: DanceForm.contra);
      expect(moved.tempo, isNull);
      expect(moved.copyWith(form: DanceForm.ecd).tempo, isNull);
    });

    test('copyWith keeps, replaces and clears it; duplicate carries it; it '
        'counts for equality', () {
      final dance = _ecd().copyWith(tempo: 112);
      expect(dance.copyWith(title: 'Other').tempo, 112);
      expect(dance.copyWith(tempo: 120).tempo, 120);
      expect(dance.copyWith(clearTempo: true).tempo, isNull);
      expect(dance.copyWith(tempo: 120, clearTempo: true).tempo, isNull);
      expect(
        dance.duplicate(newId: 'copy', now: DateTime.utc(2026, 2)).tempo,
        112,
      );
      expect(dance, isNot(dance.copyWith(tempo: 120)));
      expect(dance, isNot(dance.copyWith(clearTempo: true)));
      expect(dance, dance.copyWith());
    });

    test('an import takes only a whole number in range', () {
      expect(danceTempoFromImport(112), 112);
      expect(danceTempoFromImport('112'), 112);
      expect(danceTempoFromImport('  112 '), 112);
      expect(danceTempoFromImport('0112'), 112);
      expect(danceTempoFromImport(30), 30);
      expect(danceTempoFromImport('300'), 300);
      for (final raw in <Object?>[
        null,
        '',
        '29',
        301,
        '301',
        '-112',
        '+112',
        '112.0',
        112.0,
        '112 bpm',
        'about 112',
        'MM 112',
        '1 12',
        '١١٢', // Arabic-Indic digits: not the digits an import reads
        '9' * 40,
      ]) {
        expect(danceTempoFromImport(raw), isNull, reason: '$raw');
      }
    });
  });

  group('archive', () {
    test('round-trips it, stamped v9', () {
      final dance = _ecd().copyWith(tempo: 112);
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026),
        dances: [dance],
      );
      expect(requiredSchemaVersion(archive), archiveSchemaVersionDanceTempo);
      expect(archiveSchemaVersionDanceTempo, 9);
      final json = encodeArchive(archive);
      expect(jsonDecode(json)['schemaVersion'], 9);
      final read = decodeArchive(json);
      expect(read.errors, isEmpty);
      expect(read.archive.dances.single, dance);
    });

    test('a dance without one writes no tempo key and keeps its earlier '
        'stamp', () {
      final dance = _ecd();
      expect(_danceJson(dance).keys, isNot(contains('tempo')));
      expect(
        requiredSchemaVersion(
          CompendiumArchive(exportedAt: DateTime.utc(2026), dances: [dance]),
        ),
        lessThan(archiveSchemaVersionDanceTempo),
      );
    });

    for (final (name, value) in <(String, Object?)>[
      ('a contra dance', 112),
      ('a tempo out of range', 400),
    ]) {
      test('a file that gives $name reads it as no tempo, and the rest of '
          'the dance still reads', () {
        final dance = name.contains('contra') ? sampleDance() : _ecd();
        final body = _danceJson(dance)..['tempo'] = value;
        final read = decodeArchive(
          jsonEncode({
            'schemaVersion': archiveSchemaVersionDanceTempo,
            'exportedAt': '2026-01-01T00:00:00.000Z',
            'dances': [body],
          }),
        );
        expect(read.errors, isEmpty);
        expect(read.archive.dances.single.tempo, isNull);
        expect(read.archive.dances.single.title, dance.title);
      });
    }
  });

  group('sync', () {
    SyncRecordBlob blobOf(Dance dance) => syncRecordBlobForEntity(
      SyncRecordKind.dance,
      dance,
      updatedAt: dance.updatedAt,
      existenceAt: dance.updatedAt,
    )!;

    test('a body that leaves it out clears it when applied', () {
      final blob = blobOf(_ecd());
      expect(blob.body.keys, isNot(contains('tempo')));
      final known = syncInboundKnownBody(blob);
      expect(known.containsKey('tempo'), isTrue);
      expect(known['tempo'], isNull);
    });

    test('a body that carries it keeps it', () {
      final blob = blobOf(_ecd().copyWith(tempo: 112));
      expect(blob.body['tempo'], 112);
      expect(syncInboundKnownBody(blob)['tempo'], 112);
    });

    test('the choreography fingerprint ignores it, as an older build '
        'does', () {
      expect(
        choreographyFingerprintForDance(_ecd().copyWith(tempo: 112)),
        choreographyFingerprintForDance(_ecd()),
      );
    });
  });

  group('storage', () {
    test('a dance round-trips it, and clearing it clears the column', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      final dance = _ecd().copyWith(tempo: 112);
      await dances.create(dance);
      expect(await dances.getById(dance.id), dance);
      final cleared = dance.copyWith(
        clearTempo: true,
        updatedAt: DateTime.utc(2026, 3),
      );
      await dances.update(cleared);
      expect((await dances.getById(dance.id))!.tempo, isNull);
    });

    test('a stored value outside the range, or on a contra dance, reads as '
        'no tempo rather than failing the load', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      await dances.create(_ecd(id: 'fast'));
      await dances.create(sampleDance(id: 'contra'));
      await db.customStatement(
        "UPDATE dances SET tempo = 999 WHERE id = 'fast'",
      );
      await db.customStatement(
        "UPDATE dances SET tempo = 112 WHERE id = 'contra'",
      );
      expect((await dances.getById('fast'))!.tempo, isNull);
      expect((await dances.getById('contra'))!.tempo, isNull);
    });
  });

  group('search', () {
    late CompendiumDatabase db;
    late DanceRepository dances;

    setUp(() async {
      db = openTestDatabase();
      dances = DanceRepository(db, contraTaxonomy);
      for (final (id, bpm) in [
        ('slow', 100),
        ('low', 110),
        ('mid', 116),
        ('high', 120),
        ('fast', 132),
      ]) {
        await dances.create(_ecd(id: id, title: id).copyWith(tempo: bpm));
      }
      await dances.create(_ecd(id: 'unstated', title: 'unstated'));
      await dances.create(sampleDance(id: 'contra', title: 'contra'));
    });
    tearDown(() => db.close());

    Future<Set<String>> find(DanceFilter filter) async =>
        (await dances.search(filter)).toSet();

    test('a range finds the dances from its first bound to its second, both '
        'included', () async {
      expect(await find(const TempoFilter(min: 110, max: 120)), {
        'low',
        'mid',
        'high',
      });
      expect(await find(const TempoFilter(min: 116, max: 116)), {'mid'});
    });

    test('one bound leaves the other end open', () async {
      expect(await find(const TempoFilter(min: 120)), {'high', 'fast'});
      expect(await find(const TempoFilter(max: 110)), {'slow', 'low'});
    });

    test('a dance that states no tempo never matches, even an open '
        'range', () async {
      expect(
        await find(const TempoFilter(min: 0)),
        isNot(anyOf(contains('unstated'), contains('contra'))),
      );
      expect(
        await find(const NotFilter(TempoFilter(min: 0))),
        containsAll(['unstated', 'contra']),
      );
    });

    test('bounds the wrong way round match nothing', () async {
      expect(await find(const TempoFilter(min: 120, max: 110)), isEmpty);
    });
  });
}
