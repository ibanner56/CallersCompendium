// A dance's stated beats per bar (`Dance.beatsPerBar`, #2970): how many
// beats (steps) a bar of an English dance is counted in, 1 to 12, as its
// source states it; null when not stated. It outranks the meter in counting
// the dance's bars. Schema v43 and archive v9 carry it, as Device Sync does,
// and a dance without one encodes exactly as it did before it existed.
import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/serialization/archive_entity_codec.dart'
    show archiveDanceToJson;
import 'package:test/test.dart';

import '../storage/fixtures.dart';
import '../storage/test_database.dart';

/// A sample dance in the one form that keeps a stated beats per bar.
Dance _ecd({String id = 'dance-1', String title = 'Hole in the Wall'}) =>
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
    test('an English dance keeps a count from 1 to 12, both included', () {
      expect(ecdMaxBeatsPerBar, 12);
      for (final beats in [1, 2, 3, 12]) {
        expect(
          _ecd().copyWith(beatsPerBar: beats).beatsPerBar,
          beats,
          reason: '$beats',
        );
      }
      for (final beats in [0, 13, -2]) {
        expect(
          _ecd().copyWith(beatsPerBar: beats).beatsPerBar,
          isNull,
          reason: '$beats',
        );
      }
    });

    test('only an English dance keeps one: moving a dance off ECD drops '
        'it', () {
      expect(formHasBeatsPerBar(DanceForm.ecd), isTrue);
      for (final form in DanceForm.values.where((f) => f != DanceForm.ecd)) {
        expect(formHasBeatsPerBar(form), isFalse, reason: form.name);
        expect(
          sampleDance().copyWith(form: form, beatsPerBar: 2).beatsPerBar,
          isNull,
          reason: form.name,
        );
      }
      final moved = _ecd()
          .copyWith(beatsPerBar: 2)
          .copyWith(form: DanceForm.contra);
      expect(moved.beatsPerBar, isNull);
      expect(moved.copyWith(form: DanceForm.ecd).beatsPerBar, isNull);
    });

    test('copyWith keeps, replaces and clears it; duplicate carries it; it '
        'counts for equality', () {
      final dance = _ecd().copyWith(beatsPerBar: 2);
      expect(dance.copyWith(title: 'Other').beatsPerBar, 2);
      expect(dance.copyWith(beatsPerBar: 3).beatsPerBar, 3);
      expect(dance.copyWith(clearBeatsPerBar: true).beatsPerBar, isNull);
      expect(
        dance.duplicate(newId: 'copy', now: DateTime.utc(2026, 2)).beatsPerBar,
        2,
      );
      expect(dance, isNot(dance.copyWith(beatsPerBar: 3)));
      expect(dance, isNot(dance.copyWith(clearBeatsPerBar: true)));
    });

    test('an import takes only a whole number in range', () {
      expect(danceBeatsPerBarFromImport(2), 2);
      expect(danceBeatsPerBarFromImport(' 3 '), 3);
      expect(danceBeatsPerBarFromImport('12'), 12);
      for (final raw in <Object?>[
        null,
        '',
        '0',
        13,
        '2.0',
        'in 2',
        '2/4',
        '-2',
      ]) {
        expect(danceBeatsPerBarFromImport(raw), isNull, reason: '$raw');
      }
    });
  });

  group('bar counting', () {
    final standard = PhraseStructure.standard;
    final inFours = PhraseStructure.parse('4*8*4');

    // The guard of #2970: a 4/4 dance counted in 2 counts its bars by 2.
    test('a stated count outranks the meter', () {
      expect(
        danceBeatsPerBar(DanceForm.ecd, standard, meter: '4/4', beatsPerBar: 2),
        2,
      );
      final dance = _ecd().copyWith(meter: '4/4', beatsPerBar: 2);
      final timing = barTimingForDance(dance)!;
      expect(timing, BarTiming.fixed(2));
      // A 4-bar figure is 8 beats, not 16.
      expect(timing.barsTextAt(0, 8)?.halfBars, 8);
    });

    test('and the phrase structure, when there is no meter', () {
      expect(danceBeatsPerBar(DanceForm.ecd, inFours, beatsPerBar: 3), 3);
    });

    test('with none stated, the meter and then the structure count as '
        'before', () {
      expect(danceBeatsPerBar(DanceForm.ecd, standard, meter: '4/4'), 4);
      expect(danceBeatsPerBar(DanceForm.ecd, inFours), 4);
      expect(danceBeatsPerBar(DanceForm.ecd, standard), 2);
      expect(
        barTimingForDance(_ecd().copyWith(meter: '3/2')),
        BarTiming.fixed(3),
      );
    });

    test('a tune whose phrases differ in beats per bar still counts phrase '
        'by phrase', () {
      final mixed = PhraseStructure.parse('A:2*8*3 + B:2*8*2');
      expect(mixed.hasMixedMeter, isTrue);
      expect(
        barTimingFor(DanceForm.ecd, mixed, meter: '4/4', beatsPerBar: 2),
        BarTiming.byPhrase(mixed),
      );
      expect(danceBeatsPerBar(DanceForm.ecd, mixed, beatsPerBar: 2), isNull);
    });

    test('another form is counted in beats whatever is passed', () {
      expect(barTimingFor(DanceForm.contra, standard, beatsPerBar: 2), isNull);
    });

    test('a typed bar range is counted by it', () {
      expect(ecdMeterForBars('4/4', inFours, beatsPerBar: 2), '2/4');
      expect(ecdMeterForBars('', inFours, beatsPerBar: 6), '6/2');
      expect(ecdMeterForBars('4/4', inFours), '4/4');
      expect(ecdMeterForBars('', inFours), '4/4');
      final meter = ecdMeterForBars('4/4', inFours, beatsPerBar: 2);
      expect(ecdBarCount('1-4 partners set', meter: meter)?.beats, 8);
    });

    test('the tune details show it only where the meter says otherwise', () {
      expect(danceBeatsPerBarToShow(_ecd()), isNull);
      expect(
        danceBeatsPerBarToShow(_ecd().copyWith(meter: '4/4', beatsPerBar: 2)),
        2,
      );
      expect(danceBeatsPerBarToShow(_ecd().copyWith(beatsPerBar: 2)), 2);
      expect(
        danceBeatsPerBarToShow(_ecd().copyWith(meter: 'jig', beatsPerBar: 2)),
        2,
      );
      expect(
        danceBeatsPerBarToShow(_ecd().copyWith(meter: '6/8', beatsPerBar: 2)),
        isNull,
      );
      // Phrases that differ in beats per bar count phrase by phrase, so a
      // count changes nothing there and is not shown.
      expect(
        danceBeatsPerBarToShow(
          _ecd().copyWith(
            meter: '3/4 and 6/8',
            phraseStructure: 'A:2*4*3 + B:1*8*2',
            beatsPerBar: 2,
          ),
        ),
        isNull,
      );
    });
  });

  group('exports', () {
    test('the card and text count the figures by it and say so beside '
        'the meter', () {
      final dance = _ecd().copyWith(
        meter: '4/4',
        beatsPerBar: 2,
        figures: [customFigure('Partners set and turn single', beats: 8)],
      );
      String text(Dance d) => danceToPlainText(
        d,
        dialect: Dialect.larksRobins,
        authorNames: const [],
        formationLabel: 'Duple minor',
        levelLabel: '',
        statusLabel: '',
        fields: DanceShareField.all,
      );
      final counted = text(dance);
      expect(counted, contains('Meter: 4/4 · Counted in 2'));
      expect(counted, contains('(4 bars)'));
      final plain = text(dance.copyWith(clearBeatsPerBar: true));
      expect(plain, isNot(contains('Counted in')));
      expect(plain, contains('(2 bars)'));
    });
  });

  group('archive', () {
    test('round-trips it, stamped v9', () {
      final dance = _ecd().copyWith(beatsPerBar: 2);
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026),
        dances: [dance],
      );
      expect(
        requiredSchemaVersion(archive),
        archiveSchemaVersionDanceBeatsPerBar,
      );
      expect(archiveSchemaVersionDanceBeatsPerBar, 9);
      final json = encodeArchive(archive);
      expect(jsonDecode(json)['schemaVersion'], 9);
      final read = decodeArchive(json);
      expect(read.errors, isEmpty);
      expect(read.archive.dances.single, dance);
    });

    test('a dance without one writes no key and keeps its earlier stamp', () {
      final dance = _ecd();
      expect(_danceJson(dance).keys, isNot(contains('beatsPerBar')));
      expect(
        requiredSchemaVersion(
          CompendiumArchive(exportedAt: DateTime.utc(2026), dances: [dance]),
        ),
        lessThan(archiveSchemaVersionDanceBeatsPerBar),
      );
    });

    test('a file that gives one out of range, or on a contra dance, reads it '
        'as none', () {
      for (final (dance, value) in [(_ecd(), 40), (sampleDance(), 2)]) {
        final body = _danceJson(dance)..['beatsPerBar'] = value;
        final read = decodeArchive(
          jsonEncode({
            'schemaVersion': archiveSchemaVersionDanceBeatsPerBar,
            'exportedAt': '2026-01-01T00:00:00.000Z',
            'dances': [body],
          }),
        );
        expect(read.errors, isEmpty);
        expect(read.archive.dances.single.beatsPerBar, isNull);
        expect(read.archive.dances.single.title, dance.title);
      }
    });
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
      expect(blob.body.keys, isNot(contains('beatsPerBar')));
      final known = syncInboundKnownBody(blob);
      expect(known.containsKey('beatsPerBar'), isTrue);
      expect(known['beatsPerBar'], isNull);
    });

    test('a body that carries it keeps it', () {
      final blob = blobOf(_ecd().copyWith(beatsPerBar: 2));
      expect(blob.body['beatsPerBar'], 2);
      expect(syncInboundKnownBody(blob)['beatsPerBar'], 2);
    });
  });

  group('storage', () {
    test('a dance round-trips it, and clearing it clears the column', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      final dance = _ecd().copyWith(beatsPerBar: 2);
      await dances.create(dance);
      expect(await dances.getById(dance.id), dance);
      await dances.update(
        dance.copyWith(
          clearBeatsPerBar: true,
          updatedAt: DateTime.utc(2026, 3),
        ),
      );
      expect((await dances.getById(dance.id))!.beatsPerBar, isNull);
    });

    test('a stored value outside the range, or on a contra dance, reads as '
        'none rather than failing the load', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      await dances.create(_ecd(id: 'big'));
      await dances.create(sampleDance(id: 'contra'));
      await db.customStatement(
        "UPDATE dances SET beats_per_bar = 99 WHERE id = 'big'",
      );
      await db.customStatement(
        "UPDATE dances SET beats_per_bar = 2 WHERE id = 'contra'",
      );
      expect((await dances.getById('big'))!.beatsPerBar, isNull);
      expect((await dances.getById('contra'))!.beatsPerBar, isNull);
    });
  });

  group('re-import', () {
    test('a form change away from English drops it', () {
      final existing = _ecd().copyWith(beatsPerBar: 2);
      final incoming = sampleDance().copyWith(
        figures: [customFigure('Circle left', beats: 8)],
      );
      final after = withReimportedChoreography(
        existing,
        incoming,
        updatedAt: DateTime.utc(2026, 4),
      );
      expect(after.form, DanceForm.contra);
      expect(after.beatsPerBar, isNull);
    });

    test('an English re-import keeps the count the dance states, and takes '
        'the incoming one only with its phrase structure', () {
      final figures = [customFigure('Partners set', beats: 8)];
      final stating = _ecd().copyWith(beatsPerBar: 2);
      final incoming = _ecd().copyWith(beatsPerBar: 3, figures: figures);
      expect(
        withReimportedChoreography(
          stating,
          incoming,
          updatedAt: DateTime.utc(2026, 4),
        ).beatsPerBar,
        2,
      );
      expect(
        withReimportedChoreography(
          _ecd(),
          incoming,
          updatedAt: DateTime.utc(2026, 4),
        ).beatsPerBar,
        3,
      );
      expect(
        withReimportedChoreography(
          _ecd().copyWith(phraseStructure: '4*8*4'),
          incoming,
          updatedAt: DateTime.utc(2026, 4),
        ).beatsPerBar,
        isNull,
      );
    });

    test('the incoming phrase structure comes only with the incoming count: '
        'a dance that states a count keeps both its own', () {
      // A 4/4 dance counted in 2 on the standard structure (two beats a
      // bar), re-imported from a 4/4 source whose phrases are 4 beats a bar.
      final stating = _ecd().copyWith(meter: '4/4', beatsPerBar: 2);
      final incoming = _ecd().copyWith(
        meter: '4/4',
        phraseStructure: '4*8*4',
        figures: [customFigure('Partners set', beats: 8)],
      );
      final after = withReimportedChoreography(
        stating,
        incoming,
        updatedAt: DateTime.utc(2026, 4),
      );
      expect(after.beatsPerBar, 2);
      expect(after.phraseStructure.raw, isEmpty);
      // With no count stated, the standard structure still takes the
      // incoming one, as before.
      expect(
        withReimportedChoreography(
          _ecd().copyWith(meter: '4/4'),
          incoming,
          updatedAt: DateTime.utc(2026, 4),
        ).phraseStructure.raw,
        '4*8*4',
      );
    });
  });
}
