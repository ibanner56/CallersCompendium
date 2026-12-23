/// The receiving half of `app/test/privacy/share_bundle_egress_test.dart`
/// (#3231): what a share file leaves out, an import leaves out too, so a file
/// written by an older build, or by hand, cannot bring it in.
///
/// The columns come from the privacy registry, not from a list here: every
/// column marked [DataClassification.notInShareFiles], and every
/// [EgressClass.deviceLocal] venue or author column but the six venue contact
/// fields. Those six are the sender's to include, so a file that carries them
/// did so on purpose and they are kept (maintainer decision, 2026-12-23).
///
/// A sender's collection with every such column set is written as a full
/// archive, which nothing strips, and imported. No row the import wrote may
/// hold a value in any of them.
library;

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../storage/test_database.dart';

final _now = DateTime.utc(2026, 1, 1);

const _contactColumns = {
  'venues.contact1_name',
  'venues.contact1_phone',
  'venues.contact1_email',
  'venues.contact2_name',
  'venues.contact2_phone',
  'venues.contact2_email',
};

/// Checked on the decoded file instead of on a stored row: the core importer
/// writes no glossary entry (the app offers a file's figures afterwards).
const _figureNotes = 'user_glossary_entries.notes';

Set<String> _withheldColumns() => {
  for (final MapEntry(:key, :value) in fieldClassifications.entries)
    if (value.notInShareFiles ||
        (value.egress == EgressClass.deviceLocal &&
            (key.startsWith('venues.') || key.startsWith('choreographers.'))))
      if (!_contactColumns.contains(key)) key,
};

final _venue = Venue(
  id: 'v1',
  name: 'Grange Hall',
  address1: '1 Main St',
  address2: 'Upstairs',
  city: 'Exampleton',
  stateProv: 'VT',
  country: 'US',
  postalCode: '05602',
  plus4: '1234',
  website: 'https://grange.example',
  notes: 'Side door.',
  contact1Name: 'Contact One',
  contact1Phone: '555-0101',
  contact1Email: 'one@example.com',
  contact2Name: 'Contact Two',
  contact2Phone: '555-0102',
  contact2Email: 'two@example.com',
);

final _dance = Dance(
  id: 'd1',
  title: 'Petronella',
  authorIds: const ['c1'],
  rating: 4,
  callingNotes: 'Balance big.',
  createdAt: _now,
  updatedAt: _now,
);

final _program = Program(
  id: 'p1',
  title: 'Saturday Contra',
  venueId: 'v1',
  notes: 'Bring water.',
  dialectName: 'Leads/Follows',
  payMinorUnits: 25050,
  payCurrency: 'USD',
  archivedAt: DateTime.utc(2025, 12, 31),
  calendarEventKey: 'e1' * 32,
  calendarEventFingerprint: 'fingerprint',
  calendarWrittenAt: DateTime.utc(2025, 12, 30),
  calendarFlag: 'cancelled',
  calendarFeedDigest: 'f2' * 32,
  eventRuleIds: const ['rule-1'],
  slots: [
    ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
    ProgramSlot(
      id: 's2',
      position: 1,
      text: 'Easy opener',
      placeholderSearchId: 'search-1',
    ),
  ],
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  late CompendiumDatabase senderDb;
  late CompendiumDatabase receiverDb;
  late CompendiumRepositories sender;
  late CompendiumRepositories receiver;
  late String payload;

  Future<void> receive({
    Map<int, DedupeResolution> resolutions = const {},
  }) async {
    final importer = CompendiumArchiveImporter(
      ImportPipeline(receiver.dances, receiver.choreographers),
      receiver.programs,
      receiver.venues,
      repositories: receiver,
      difficultyLevels: receiver.difficultyLevels,
    );
    await importer.commit(
      await importer.plan(payload),
      decodeArchive(payload).archive,
      now: _now,
      resolutions: resolutions,
    );
  }

  setUp(() async {
    senderDb = openTestDatabase();
    receiverDb = openTestDatabase();
    sender = CompendiumRepositories(senderDb, contraTaxonomy);
    receiver = CompendiumRepositories(receiverDb, contraTaxonomy);
    final authorId = await sender.choreographers.upsert(
      Choreographer(
        id: 'c1',
        name: 'Ada Caller',
        email: 'ada@example.com',
        location: 'Exampleton',
        deceased: true,
      ),
    );
    expect(authorId, 'c1');
    await sender.venues.upsert(_venue);
    await sender.dances.create(_dance);
    await sender.programs.create(_program);
    payload = encodeArchive(
      await ArchiveExporter(sender).export(exportedAt: _now),
    );
  });

  tearDown(() async {
    await senderDb.close();
    await receiverDb.close();
  });

  /// How many rows of [column]'s table hold something other than nothing: not
  /// null, false, or an empty text or list.
  Future<int> rowsHolding(CompendiumDatabase db, String column) async {
    final [table, name] = column.split('.');
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS n FROM "$table" WHERE "$name" IS NOT NULL '
          "AND \"$name\" NOT IN (0, '', '[]')",
        )
        .getSingle();
    return row.read<int>('n');
  }

  test('no column a share file leaves out is stored from a file that carries '
      'it', () async {
    final columns = _withheldColumns().difference({_figureNotes});
    expect(columns, contains('dances.rating'));
    expect(columns, contains('venues.address1'));

    // What makes the check below able to fail. A newly flagged column lands
    // here until the sender's records above set it.
    expect(
      {
        for (final column in columns)
          if (await rowsHolding(senderDb, column) == 0) column,
      },
      isEmpty,
      reason: 'set these columns on the sender\'s records in this test',
    );

    await receive();

    for (final table in ['dances', 'programs', 'venues', 'choreographers']) {
      final row = await receiverDb
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      expect(row.read<int>('n'), 1, reason: table);
    }
    expect(
      {
        for (final column in columns)
          if (await rowsHolding(receiverDb, column) > 0) column,
      },
      isEmpty,
      reason:
          'a share file leaves these out, so an import must not store '
          'them (CompendiumArchiveImporter, GenericJsonAdapter)',
    );
  });

  test('what a share file does carry still arrives, the venue contacts '
      'included', () async {
    await receive();
    final venue = (await receiver.venues.listAll()).single;
    expect(venue.name, 'Grange Hall');
    expect(venue.website, 'https://grange.example');
    expect(venue.notes, 'Side door.');
    for (final column in _contactColumns) {
      expect(await rowsHolding(receiverDb, column), 1, reason: column);
    }
    final program = (await receiver.programs.listAll()).single;
    expect(program.notes, 'Bring water.');
    expect(program.venueId, venue.id);
    expect(
      (await receiver.dances.listAll()).single.callingNotes,
      'Balance big.',
    );
  });

  test(
    'replacing a dance with the file\'s keeps the receiver\'s rating',
    () async {
      for (final mine in [2, null]) {
        final id = 'mine-$mine';
        await receiver.dances.create(
          Dance(
            id: id,
            title: 'Petronella',
            rating: mine,
            createdAt: _now,
            updatedAt: _now,
          ),
        );
        await receive(resolutions: {0: DedupeResolution.link(id)});
        final dance = await receiver.dances.getById(id);
        expect(dance!.callingNotes, 'Balance big.', reason: 'replaced');
        expect(dance.rating, mine);
        await receiverDb.customUpdate(
          'DELETE FROM dances WHERE id = ?',
          variables: [Variable.withString(id)],
        );
      }
    },
  );

  test('a file opened as dances alone brings in no rating', () async {
    final pipeline = ImportPipeline(receiver.dances, receiver.choreographers);
    final session = await pipeline.commit(
      await pipeline.plan(
        GenericJsonAdapter(),
        ImportRequest(payload: payload),
      ),
      now: _now,
      newId: () => 'new-dance',
    );
    expect(session.records.single.succeeded, isTrue);
    expect((await receiver.dances.getById('new-dance'))!.rating, isNull);
  });

  test('a figure\'s notes are not read from a file that carries them', () {
    expect(_withheldColumns(), contains(_figureNotes));
    final figure = UserGlossaryEntry(
      id: 'uf1',
      kindName: UserGlossaryEntryKind.customFigure.name,
      name: 'Own figure',
      definition: 'A figure.',
      description: '',
      payload: const {
        'form': 'contra',
        'template': '{move}',
        'defaultBeats': 8,
        'params': <Object?>[],
      },
      createdAt: _now,
    );
    final root =
        jsonDecode(
              encodeArchive(
                CompendiumArchive(
                  exportedAt: _now,
                  dances: [
                    _dance.copyWith(
                      authorIds: const [],
                      figures: [
                        userFigureUseFigure(
                          id: 'uf1',
                          args: const {},
                          text: 'Own figure',
                        ),
                      ],
                    ),
                  ],
                  userFigures: [figure],
                ),
                mode: ArchiveSerializationMode.share,
              ),
            )
            as Map<String, Object?>;
    ((root['userFigures']! as List).single as Map)['notes'] = 'Private.';
    final read = decodeArchive(jsonEncode(root)).archive.userFigures.single;
    expect(read.id, 'uf1');
    expect(read.notes, isNull);
  });
}
