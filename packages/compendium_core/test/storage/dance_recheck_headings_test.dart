import 'dart:collection';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'test_database.dart';

/// Re-check offers the lines that read as headings and changes only the ones
/// accepted (ADR-014 §7).
void main() {
  final now = DateTime.utc(2026, 6, 1);
  Figure gap(String text) =>
      customFigure(text, origin: CustomOrigin.importGap).copyWith(note: 'n');

  late CompendiumDatabase db;
  late DanceRepository repo;
  setUp(() {
    db = openTestDatabase();
    repo = DanceRepository(db, contraTaxonomy);
  });
  tearDown(() => db.close());

  Future<List<CustomReparsePreview>> preview() => repo.previewImportGapReparse(
    reparse: reparseImportGapFigures,
    isHeading: readsAsHeading,
  );
  Future<List<Figure>> figuresOf(String id) async =>
      ((await repo.getById(id))!.figuresSource as DecodedFigures).figures;

  HeadingOffer offer(int index, String text) => (index: index, line: gap(text));

  Future<({int upgradedDances, int headings})> apply(
    Map<String, List<HeadingOffer>> headings, {
    List<String> upgrade = const [],
  }) => repo.applyImportRecheck(
    upgrade: upgrade,
    headings: headings,
    reparse: reparseImportGapFigures,
    now: now,
  );

  test(
    'each line is offered with its place and words, beside upgrades',
    () async {
      await repo.create(
        sampleDance(
          id: 'a',
          title: 'Annabel',
          figures: [gap('Part 1'), gap('Neighbor swing'), gap('Chorus')],
        ),
      );
      await repo.create(
        sampleDance(id: 'b', title: 'Bertha', figures: [gap('First figure')]),
      );
      await repo.create(
        sampleDance(id: 'c', title: 'Clara', figures: [gap('Part hands')]),
      );
      final previews = await preview();
      expect(
        [for (final p in previews) (p.danceId, p.upgradeCount)],
        [('a', 1), ('b', 0)],
      );
      expect(previews.first.headings, [offer(0, 'Part 1'), offer(2, 'Chorus')]);
      expect(previews.last.headings, [offer(0, 'First figure')]);
      // Not asked for them, the scan is as it was.
      expect(
        [
          for (final p in await repo.previewImportGapReparse(
            reparse: reparseImportGapFigures,
          ))
            (p.danceId, p.headings.length),
        ],
        [('a', 0)],
      );
    },
  );

  test('a line that is upgraded is never offered', () async {
    await repo.create(
      sampleDance(id: 'a', figures: [gap('Neighbor swing'), gap('Part 2')]),
    );
    final previews = await repo.previewImportGapReparse(
      reparse: reparseImportGapFigures,
      isHeading: (figure) => figure.isCustom,
    );
    expect(previews.single.headings, [offer(1, 'Part 2')]);
  });

  test('a line after one that a lesson makes several is found', () async {
    final reparse = reparseImportGapFiguresIn(
      DialectsByForm.defaults,
      lessonsFor: (_) => LearnedWordings([
        WordingLesson(
          id: '1',
          text: 'zork and wibble',
          figures: [
            for (final who in ['partners', 'neighbors'])
              testFigure(move: 'swing', params: {'who': who, 'beats': 8}),
          ],
        ),
      ], taxonomy: contraTaxonomy),
    );
    await repo.create(
      sampleDance(id: 'a', figures: [gap('zork and wibble'), gap('Part 2')]),
    );
    final [preview] = await repo.previewImportGapReparse(
      reparse: reparse,
      isHeading: readsAsHeading,
    );
    expect(preview.upgradeCount, 1);
    expect(preview.headings, [offer(2, 'Part 2')]);
    final done = await repo.applyImportRecheck(
      upgrade: ['a'],
      headings: {'a': preview.headings},
      reparse: reparse,
      now: now,
    );
    expect(done, (upgradedDances: 1, headings: 1));
    final [first, second, heading] = await figuresOf('a');
    expect(
      [first.params['who'], second.params['who']],
      ['partners', 'neighbors'],
    );
    expect(heading.lineKind, FigureLineKind.heading);
  });

  test('only the lines accepted change, and are typed by the user', () async {
    await repo.create(
      sampleDance(
        id: 'a',
        figures: [gap('Part 1'), gap('Neighbor swing'), gap('Part 2')],
      ),
    );
    final before = await figuresOf('a');
    final offers = (await preview()).single.headings;

    expect(
      await apply({
        'a': [offers.last],
      }),
      (upgradedDances: 0, headings: 1),
    );

    final heading = figureLineOf(
      FigureLineKind.heading,
      text: 'Part 2',
    ).copyWith(note: 'n');
    expect(await figuresOf('a'), [before[0], before[1], heading]);
    expect(heading.customOrigin, CustomOrigin.userEntered);
    expect((await repo.getById('a'))!.updatedAt, now);

    // The other is offered again; the heading never is, nor is it re-read.
    expect((await preview()).single.headings, [offers.first]);
    await apply({}, upgrade: ['a']);
    expect((await figuresOf('a')).last, heading);
  });

  test('upgrades and headings are one change', () async {
    await repo.create(
      sampleDance(id: 'a', figures: [gap('Neighbor swing'), gap('Part 2')]),
    );
    final offers = (await preview()).single.headings;
    expect(await apply({'a': offers}, upgrade: ['a']), (
      upgradedDances: 1,
      headings: 1,
    ));
    final after = await figuresOf('a');
    expect(after.first.move, 'swing');
    expect(after.last.lineKind, FigureLineKind.heading);
    expect(await preview(), isEmpty);
  });

  test('a line that has moved or changed since is left alone', () async {
    await repo.create(sampleDance(id: 'a', figures: [gap('Part 2')]));
    final offers = (await preview()).single.headings;
    final edited = [gap('Circle in a ring'), gap('Part 2')];
    await repo.update(sampleDance(id: 'a', figures: edited));
    final updatedAt = (await repo.getById('a'))!.updatedAt;

    expect(
      await apply({
        'a': [...offers, offer(9, 'Part 2')],
        'gone': offers,
      }),
      (upgradedDances: 0, headings: 0),
    );
    expect((await figuresOf('a')).every((f) => f.isStep), isTrue);
    expect((await repo.getById('a'))!.updatedAt, updatedAt);
  });

  test(
    'a line given a count, the progression mark, a step\'s marks or a figure '
    "of the user's own since is left alone, since a heading would lose it",
    () async {
      final line = gap('Part 2');
      for (final edited in [
        line.copyWith(params: {...line.params, 'beats': 16}),
        line.copyWith(progression: true),
        line.withStepMarks(uncounted: false, phraseLabel: 'A3'),
        line.withStepMarks(uncounted: true),
        line.copyWith(
          params: {
            ...line.params,
            userFigureRefKey: 'mine',
            userFigureArgsKey: const <String, Object?>{},
            userFigureCheckKey: userFigureTextCheck('Part 2'),
          },
        ),
      ]) {
        await repo.create(sampleDance(id: 'a', figures: [line]));
        final offers = (await preview()).single.headings;
        await repo.update(sampleDance(id: 'a', figures: [edited]));
        expect(await apply({'a': offers}), (upgradedDances: 0, headings: 0));
        expect(await figuresOf('a'), [edited]);
        // A note is kept, so a new one is no reason to leave the line.
        await repo.update(
          sampleDance(
            id: 'a',
            figures: [line.copyWith(note: 'new')],
          ),
        );
        expect(await apply({'a': offers}), (upgradedDances: 0, headings: 1));
        expect((await figuresOf('a')).single.note, 'new');
        await repo.hardDelete(['a']);
      }
    },
  );

  test(
    'a line with the count the editor fills in is offered with it',
    () async {
      final line = gap('Part 2');
      final counted = line.copyWith(
        params: {...line.params, 'beats': filledInCustomBeats},
      );
      await repo.create(sampleDance(id: 'a', figures: [counted]));
      final offers = (await preview()).single.headings;
      expect(offers, [(index: 0, line: counted)]);
      expect(await apply({'a': offers}), (upgradedDances: 0, headings: 1));
      expect((await figuresOf('a')).single, figureAsLine(line, .heading));
    },
  );

  test('an error undoes the upgrades too', () async {
    await repo.create(
      sampleDance(id: 'a', figures: [gap('Neighbor swing'), gap('Part 2')]),
    );
    final before = await figuresOf('a');
    final offers = (await preview()).single.headings;
    // Read only once the upgrades are in, inside the same transaction.
    final failing = _ThrowsOnRead({'a': offers});
    await expectLater(apply(failing, upgrade: ['a']), throwsStateError);
    expect(failing.read, isTrue);
    expect(await figuresOf('a'), before);
  });
}

/// Offers that fail when the lines of a dance are read.
class _ThrowsOnRead extends MapView<String, List<HeadingOffer>> {
  _ThrowsOnRead(super.map);

  bool read = false;

  @override
  List<HeadingOffer>? operator [](Object? key) {
    read = true;
    throw StateError('no lines');
  }
}
