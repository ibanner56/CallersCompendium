import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'test_database.dart';
import '../figures_support.dart';

/// An import-gap custom figure carrying [text] as its stored scrubbed source.
Figure importGap(String text, {int beats = 0}) =>
    customFigure(text, beats: beats, origin: CustomOrigin.importGap);

void main() {
  late CompendiumDatabase db;
  late DanceRepository dances;
  late ChoreographerRepository choreographers;
  late TagRepository tags;
  late CustomFieldDefRepository customFieldDefs;

  final now = DateTime.utc(2026, 6, 1);

  setUp(() {
    db = openTestDatabase();
    dances = DanceRepository(db, contraTaxonomy);
    choreographers = ChoreographerRepository(db);
    tags = TagRepository(db);
    customFieldDefs = CustomFieldDefRepository(db);
  });

  tearDown(() => db.close());

  group('previewImportGapReparse', () {
    test('lists only dances with upgradeable import-gap customs', () async {
      await dances.create(
        sampleDance(
          id: 'a',
          title: 'Alpha',
          figures: [importGap('Neighbor swing')],
        ),
      );
      await dances.create(
        sampleDance(
          id: 'b',
          title: 'Bravo',
          figures: [importGap('hey for four')],
        ),
      );
      await dances.create(
        sampleDance(
          id: 'c',
          title: 'Charlie',
          figures: [customFigure('Neighbor swing')],
        ),
      );

      final previews = await dances.previewImportGapReparse(
        reparse: reparseImportGapFigures,
      );

      expect(previews.map((p) => p.danceId), ['a']);
      expect(previews.single.title, 'Alpha');
      expect(previews.single.upgradeCount, 1);
    });

    test('counts multiple upgradeable figures in one dance', () async {
      await dances.create(
        sampleDance(
          id: 'a',
          title: 'Alpha',
          figures: [
            importGap('Neighbor swing'),
            importGap('Partner swing'),
            importGap('hey for four'),
          ],
        ),
      );

      final previews = await dances.previewImportGapReparse(
        reparse: reparseImportGapFigures,
      );
      expect(previews.single.upgradeCount, 2);
    });

    test('is empty when nothing can be upgraded', () async {
      await dances.create(
        sampleDance(id: 'a', figures: [importGap('hey for four')]),
      );
      expect(
        await dances.previewImportGapReparse(reparse: reparseImportGapFigures),
        isEmpty,
      );
    });

    test('orders previews case-insensitively by title', () async {
      await dances.create(
        sampleDance(
          id: 'z',
          title: 'zebra',
          figures: [importGap('Neighbor swing')],
        ),
      );
      await dances.create(
        sampleDance(
          id: 'a',
          title: 'Apple',
          figures: [importGap('Neighbor swing')],
        ),
      );
      await dances.create(
        sampleDance(
          id: 'b',
          title: 'banana',
          figures: [importGap('Neighbor swing')],
        ),
      );

      final previews = await dances.previewImportGapReparse(
        reparse: reparseImportGapFigures,
      );
      expect(previews.map((p) => p.title), ['Apple', 'banana', 'zebra']);
    });

    test('writes nothing (dry-run leaves updatedAt untouched)', () async {
      await dances.create(
        sampleDance(id: 'a', figures: [importGap('Neighbor swing')]),
      );
      final before = (await dances.getById('a'))!.updatedAt;

      await dances.previewImportGapReparse(reparse: reparseImportGapFigures);

      expect((await dances.getById('a'))!.updatedAt, before);
      expect(figuresOf((await dances.getById('a'))!).single.isCustom, isTrue);
    });
  });

  group('reparseImportGapFiguresForMany', () {
    test('upgrades import-gap customs and reports the change count', () async {
      await dances.create(
        sampleDance(id: 'a', figures: [importGap('Neighbor swing', beats: 16)]),
      );

      final changed = await dances.reparseImportGapFiguresForMany(
        ['a'],
        reparse: reparseImportGapFigures,
        now: now,
      );

      expect(changed, 1);
      final f = figuresOf((await dances.getById('a'))!).single;
      expect(f.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.params['beats'], 16);
    });

    test('stamps updatedAt only on dances that actually change', () async {
      await dances.create(
        sampleDance(id: 'a', figures: [importGap('Neighbor swing')]),
      );
      await dances.create(
        sampleDance(id: 'b', figures: [importGap('hey for four')]),
      );
      final bBefore = (await dances.getById('b'))!.updatedAt;

      await dances.reparseImportGapFiguresForMany(
        ['a', 'b'],
        reparse: reparseImportGapFigures,
        now: now,
      );

      expect((await dances.getById('a'))!.updatedAt, now);
      expect((await dances.getById('b'))!.updatedAt, bBefore);
    });

    test('never touches user-entered customs or structured figures', () async {
      await dances.create(
        sampleDance(
          id: 'a',
          figures: [
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 8},
            ),
            customFigure('Neighbor swing'), // user-entered
          ],
        ),
      );

      final changed = await dances.reparseImportGapFiguresForMany(
        ['a'],
        reparse: reparseImportGapFigures,
        now: now,
      );

      expect(changed, 0);
      final figures = figuresOf((await dances.getById('a'))!);
      expect(figures[0].move, 'swing');
      expect(figures[1].isCustom, isTrue);
      expect(figures[1].customOrigin, CustomOrigin.userEntered);
    });

    test('preserves ALL dance metadata across the upgrade', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'c1', name: 'Ada'));
      // ignore: unused_result
      await tags.upsert(Tag(id: 't1', name: 'chestnut'));
      // ignore: unused_result
      await customFieldDefs.upsert(
        CustomFieldDef(
          id: 'f1',
          key: 'region',
          label: 'Region',
          type: CustomFieldType.text,
        ),
      );

      final original =
          sampleDance(
            id: 'a',
            title: 'Alpha',
            authorIds: ['c1'],
            tagIds: ['t1'],
            customFields: [
              CustomFieldValue(fieldId: 'f1', value: 'New England'),
            ],
            figures: [importGap('Neighbor swing')],
          ).copyWith(
            rating: 4,
            tunes: ['Reel of Rio'],
            callingNotes: 'Teach the swing.',
          );
      await dances.create(original);

      await dances.reparseImportGapFiguresForMany(
        ['a'],
        reparse: reparseImportGapFigures,
        now: now,
      );

      final loaded = (await dances.getById('a'))!;
      expect(loaded.title, 'Alpha');
      expect(loaded.authorIds, ['c1']);
      expect(loaded.tagIds, ['t1']);
      expect(loaded.customFields.single.fieldId, 'f1');
      expect(loaded.customFields.single.value, 'New England');
      expect(loaded.rating, 4);
      expect(tunesOf(loaded), ['Reel of Rio']);
      expect(loaded.callingNotes, 'Teach the swing.');
      // Only the figure changed.
      expect(figuresOf(loaded).single.move, 'swing');
      expect(figuresOf(loaded).single.isCustom, isFalse);
    });

    test('is idempotent — a second run changes nothing', () async {
      await dances.create(
        sampleDance(id: 'a', figures: [importGap('Neighbor swing')]),
      );

      expect(
        await dances.reparseImportGapFiguresForMany(
          ['a'],
          reparse: reparseImportGapFigures,
          now: now,
        ),
        1,
      );
      final afterFirst = (await dances.getById('a'))!;

      final secondNow = now.add(const Duration(days: 1));
      expect(
        await dances.reparseImportGapFiguresForMany(
          ['a'],
          reparse: reparseImportGapFigures,
          now: secondNow,
        ),
        0,
      );
      final afterSecond = (await dances.getById('a'))!;
      // No further change, and updatedAt was not re-stamped.
      expect(afterSecond.updatedAt, afterFirst.updatedAt);
      expect(figuresOf(afterSecond).single.move, 'swing');
    });

    test('empty ids is a no-op returning 0', () async {
      expect(
        await dances.reparseImportGapFiguresForMany(
          [],
          reparse: reparseImportGapFigures,
          now: now,
        ),
        0,
      );
    });

    test('skips unknown ids', () async {
      expect(
        await dances.reparseImportGapFiguresForMany(
          ['nope'],
          reparse: reparseImportGapFigures,
          now: now,
        ),
        0,
      );
    });

    test('rejects a non-UTC now', () async {
      expect(
        () => dances.reparseImportGapFiguresForMany(
          ['a'],
          reparse: reparseImportGapFigures,
          now: DateTime(2026, 6, 1),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
  // #2891 AC4: the preview and the apply read a star promenade line by the
  // dance's provenance alike. Mutation caught: either path dropping the
  // source, which leaves the line custom there while the other upgrades it.
  group('a star promenade re-check by provenance', () {
    Provenance from(ProvenanceSource source) =>
        Provenance(source: source, importedAt: now);

    Future<void> seed() async {
      for (final (id, source) in [
        ('contradb', ProvenanceSource.contradb),
        ('callersbox', ProvenanceSource.callersbox),
        ('manual', ProvenanceSource.manual),
        ('none', null),
      ]) {
        await dances.create(
          sampleDance(
            id: id,
            title: id,
            provenance: source == null ? null : from(source),
            figures: [importGap('ladles star promenade right ½', beats: 4)],
          ),
        );
      }
    }

    test('the preview lists what the apply upgrades', () async {
      await seed();
      final previews = await dances.previewImportGapReparse(
        reparse: reparseImportGapFigures,
      );
      expect(previews.map((p) => p.danceId), ['callersbox', 'contradb']);

      final changed = await dances.reparseImportGapFiguresForMany(
        ['contradb', 'callersbox', 'manual', 'none'],
        reparse: reparseImportGapFigures,
        now: now,
      );
      expect(changed, 2);

      final contradb = figuresOf((await dances.getById('contradb'))!).single;
      expect(contradb.move, 'star_promenade');
      expect(contradb.params['who'], 'unspecified');
      expect(contradb.params['center'], 'role2s');

      final callersbox = figuresOf(
        (await dances.getById('callersbox'))!,
      ).single;
      expect(callersbox.move, 'star_promenade');
      expect(callersbox.params['who'], 'role2s');
      expect(callersbox.params.containsKey('center'), isFalse);

      for (final id in ['manual', 'none']) {
        expect(figuresOf((await dances.getById(id))!).single.isCustom, isTrue);
      }
    });
  });
  // #2907: the preview and the apply read a Caller's Box trail buddy by the
  // dance's formation alike. Mutation caught: either path dropping the
  // formation, which leaves the line custom there while the other upgrades it.
  group('a trail buddy re-check by formation', () {
    test('the preview lists what the apply upgrades', () async {
      for (final (id, shape) in [
        ('fourFaceFour', FormationShape.fourFaceFour),
        ('dupleImproper', FormationShape.dupleImproper),
      ]) {
        await dances.create(
          sampleDance(
            id: id,
            title: id,
            provenance: Provenance(
              source: ProvenanceSource.callersbox,
              importedAt: now,
            ),
            figures: [importGap('Trail buddy swing', beats: 8)],
          ).copyWith(formation: Formation(shape)),
        );
      }
      final previews = await dances.previewImportGapReparse(
        reparse: reparseImportGapFigures,
      );
      expect(previews.map((p) => p.danceId), ['dupleImproper', 'fourFaceFour']);

      final changed = await dances.reparseImportGapFiguresForMany(
        ['fourFaceFour', 'dupleImproper'],
        reparse: reparseImportGapFigures,
        now: now,
      );
      expect(changed, 2);
      Future<Object?> who(String id) async =>
          figuresOf((await dances.getById(id))!).single.params['who'];
      expect(await who('fourFaceFour'), 'trailBuddies');
      expect(await who('dupleImproper'), 'shadows');
    });
  });
}
