import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/dance_organiser_mdb_reader.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/export/program_share_bundle.dart';

/// The Dance Organiser import end to end (#2806): a real Access file read by
/// `mdb_reader`, through the real adapter, into the review plan and the
/// commit. The file is synthetic, written by
/// `tools/dance_organiser_fixture/` (no real Dance Organiser database may be
/// used, #2806).
const String _fixture = 'test/fixtures/dance_organiser/synthetic_danceorg.mdb';
const String _notDanceOrganiser =
    'test/fixtures/dance_organiser/synthetic_not_danceorg.mdb';

Uint8List _read(String path) => File(path).readAsBytesSync();

void main() {
  late CompendiumDatabase db;
  late DanceRepository dances;
  late ImportPipeline pipeline;

  setUp(() {
    db = CompendiumDatabase(NativeDatabase.memory());
    dances = DanceRepository(db, contraTaxonomy);
    pipeline = ImportPipeline(dances, ChoreographerRepository(db));
  });
  tearDown(() => db.close());

  DanceOrganiserImporter importer() => DanceOrganiserImporter(
    pipeline,
    CustomFieldDefRepository(db),
    PublishedSourceRepository(db),
    programStore: ProgramRepository(db),
    venueStore: VenueRepository(db),
    adapter: DanceOrganiserAdapter(
      reader: (bytes) async => readDanceOrganiserDatabase(bytes),
    ),
  );

  test(
    'the fixture reads through the real adapter into the review plan',
    () async {
      final batch = await importer().plan(_read(_fixture));
      expect(batch.errors, isEmpty);
      final byTitle = {for (final r in batch.records) r.draft.dance.title: r};
      expect(byTitle.keys, {
        'The Example Phoenix',
        'Example Square',
        'Example Playford Air',
        'Example Ceilidh',
        'Example Strathspey',
        'Example Unread',
      });

      final phoenix = byTitle['The Example Phoenix']!.draft;
      expect(phoenix.dance.form, DanceForm.contra);
      expect(phoenix.authorNames, ['Ann Example']);
      expect(phoenix.dance.musicalKey, 'G');
      expect(
        phoenix.dance.links.single.url,
        'https://example.com/dances/phoenix.htm',
      );
      final figures = (phoenix.dance.figuresSource as DecodedFigures).figures;
      expect(figures.map((f) => f.move), [
        'circle',
        'pass_through',
        'swing',
        'long_lines',
        'swing',
      ]);
      expect(phoenix.dance.customFields.single.value, 5);
      expect(phoenix.raw.recordsProvenance, isFalse);

      expect(byTitle['Example Square']!.draft.dance.form, DanceForm.square);
      final air = byTitle['Example Playford Air']!.draft.dance;
      expect(air.form, DanceForm.ecd);
      expect(air.barnesReference, 'Barnes 1');
      for (final undecided in ['Example Ceilidh', 'Example Strathspey']) {
        expect(
          byTitle[undecided]!.draft.issues.map((i) => i.code),
          contains(DanceOrganiserIssueCodes.formUndecided),
        );
      }
      final unread = byTitle['Example Unread']!.draft.dance;
      expect(
        (unread.figuresSource as DecodedFigures).figures.single.isCustom,
        isTrue,
      );

      // The review's filter facts come through the plan.
      final facts = {
        for (final r in batch.records)
          r.draft.dance.title: danceOrganiserFactsOf(r.draft.raw)!,
      };
      expect(facts['The Example Phoenix']!.called, 12);
      expect(facts['The Example Phoenix']!.hasInstructions, isTrue);
      expect(facts['Example Ceilidh']!.hasInstructions, isFalse);
      expect(
        danceOrganiserRowsMatching(
          [for (final r in batch.records) danceOrganiserFactsOf(r.draft.raw)],
          const DanceOrganiserFilter(minCalled: 5),
        ).map((i) => batch.records[i].draft.dance.title),
        unorderedEquals(['The Example Phoenix', 'Example Ceilidh']),
      );

      // Planning wrote nothing.
      expect(await dances.listAll(), isEmpty);
    },
  );

  test('committing writes the dances with no provenance, and undo reverts '
      'them', () async {
    final imp = importer();
    final batch = await imp.plan(_read(_fixture));
    final result = await imp.commit(
      batch,
      now: DateTime.utc(2026, 12, 9),
      newId: uuidV4,
    );
    final written = await dances.listAll();
    expect(written, hasLength(6));
    expect(written.every((d) => d.provenance == null), isTrue);
    await imp.undo(result);
    expect(await dances.listAll(), isEmpty);
  });

  test('a re-imported file plans no new dances: each matches the one it '
      'wrote', () async {
    final imp = importer();
    await imp.commit(
      await imp.plan(_read(_fixture)),
      now: DateTime.utc(2026, 12, 9),
      newId: uuidV4,
    );
    final again = await importer().plan(_read(_fixture));
    expect(again.records, hasLength(6));
    expect(
      again.records.where((r) => r.verdict.kind == DedupeKind.isNew),
      isEmpty,
    );
  });

  group('events (#2807)', () {
    Future<DanceOrganiserImportResult> commitWithEvents({
      bool venueRecords = true,
    }) async {
      final imp = importer();
      final bytes = _read(_fixture);
      final batch = await imp.plan(bytes);
      final events = readDanceOrganiserDatabase(bytes).events;
      return imp.commit(
        batch,
        now: DateTime.utc(2026, 12, 9),
        newId: uuidV4,
        events: DanceOrganiserEvents(
          rows: events,
          // Injected, so the past and future events stay so whatever today
          // is.
          today: DateTime.utc(2026, 12, 9),
          locale: 'en_GB',
          venueRecords: venueRecords,
        ),
      );
    }

    test('the fixture\'s events read through the real reader', () {
      final events = readDanceOrganiserDatabase(_read(_fixture)).events;
      expect(events, hasLength(3));
      expect(events.first['EDate'], DateTime.utc(2025, 3, 14));
      expect(events.first['Programme'], startsWith('\u00B7N|Hall was cold'));
    });

    test(
      'become programs linked to the imported dances, with one venue',
      () async {
        final r = await commitWithEvents();
        final programs = await ProgramRepository(db).listAll();
        expect(programs, hasLength(3));
        final club = programs.firstWhere(
          (p) => p.title == 'Example Folk Club: Club Night',
        );
        expect(club.status, ProgramStatus.performed);
        expect(club.notes, 'Hall was cold\n\nSecond note');
        expect((club.startMinute, club.endMinute), (19 * 60 + 30, 23 * 60));
        expect((club.payMinorUnits, club.payCurrency), (8000, 'GBP'));
        expect(club.band, 'The Example Band');
        final byTitle = {for (final d in await dances.listAll()) d.id: d.title};
        expect(club.slots.map((s) => byTitle[s.danceId] ?? s.text), [
          'The Example Phoenix',
          'Example Square',
          'Interval',
          'Not In This File',
        ]);
        final summer = programs.firstWhere(
          (p) => p.title == 'Example Folk Club: Summer Dance',
        );
        expect(summer.status, ProgramStatus.draft);
        final workshop = programs.firstWhere(
          (p) => p.title == 'Sample Society: Workshop',
        );
        expect(workshop.venueId, isNull);
        expect(workshop.notes, 'Time: after tea\n\nFee: Expenses');
        final venue = (await VenueRepository(db).listAll()).single;
        expect(r.insertedVenueIds, [venue.id]);
        expect({club.venueId, summer.venueId}, {venue.id});
        expect(venue.contact1Email, 'pat@example.com');
      },
    );

    test(
      'a venue contact is left out of a shared program by default',
      () async {
        await commitWithEvents();
        final program = (await ProgramRepository(
          db,
        ).listAll()).firstWhere((p) => p.venueId != null);
        final venue = (await VenueRepository(db).listAll()).single;
        final json = buildProgramShareBundle(
          program,
          danceFor: (_) => null,
          blankedDanceSlotText: 'Deleted dance',
          choreographerFor: (_) => null,
          venueFor: (id) => id == venue.id ? venue : null,
          tagFor: (_) => null,
          publishedSourceFor: (_) => null,
          customFieldFor: (_) => null,
        );
        // Positive control: the venue itself travels.
        expect(json, contains('Example Hall'));
        for (final value in ['Pat Sample', '01234 567890', 'pat@example.com']) {
          expect(json, isNot(contains(value)), reason: value);
        }
      },
    );

    test('undo removes the programs and the venue it created', () async {
      final r = await commitWithEvents();
      await importer().undo(r);
      expect(await ProgramRepository(db).listAll(), isEmpty);
      expect(await VenueRepository(db).listAll(), isEmpty);
      expect(await dances.listAll(), isEmpty);
    });
  });

  test('the background-isolate reader reads the same rows', () async {
    final rows = (await readDanceOrganiserDatabaseInIsolate(
      _read(_fixture),
    )).dances;
    expect(rows.map((r) => r['Title']), contains('Example Phoenix, The'));
    expect(rows.first.keys, containsAll(['Title', 'Instructions', 'Called']));
  });

  group('a file that cannot be imported is refused with a clear reason', () {
    Future<ImportErrorCode> refusal(Uint8List bytes) async {
      final batch = await importer().plan(bytes);
      expect(batch.records, isEmpty);
      return batch.errors.single.code;
    }

    test('not an Access database', () async {
      expect(
        await refusal(Uint8List.fromList(List.filled(4096, 7))),
        ImportErrorCode.notAccessDatabase,
      );
      expect(
        await refusal(Uint8List.fromList('Title,Author\n'.codeUnits)),
        ImportErrorCode.notAccessDatabase,
      );
    });

    test('an encrypted database', () async {
      // The encoding key sits at 0x3E of the masked header; a non-zero key is
      // what marks a Jet 4 database as encoded. Flipping one of its bits
      // turns the synthetic file into one.
      final bytes = Uint8List.fromList(_read(_fixture));
      bytes[0x3E] ^= 0x01;
      expect(await refusal(bytes), ImportErrorCode.encryptedDatabase);
    });

    test('an Access database that is not Dance Organiser\'s', () async {
      expect(
        await refusal(_read(_notDanceOrganiser)),
        ImportErrorCode.notDanceOrganiserDatabase,
      );
    });
  });

  test('a .mdb names the Dance Organiser source', () {
    expect(
      importSourceKindForFileName('DanceOrg.MDB'),
      ImportSourceKind.danceOrganiser,
    );
    expect(
      defaultImportSources().where(
        (s) => s.kind == ImportSourceKind.danceOrganiser,
      ),
      hasLength(1),
    );
  });
}
