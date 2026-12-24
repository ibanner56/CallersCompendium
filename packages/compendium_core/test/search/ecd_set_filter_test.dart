import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';
import 'filter_describe.dart';

/// Search by what an English formation states (ADR-009 stage 2b).
void main() {
  final now = DateTime.utc(2026, 1, 1);
  late CompendiumDatabase db;
  late DanceRepository dances;

  setUp(() {
    db = openTestDatabase();
    dances = DanceRepository(db, contraTaxonomy);
  });
  tearDown(() => db.close());

  Future<void> add(
    String id,
    Formation formation, {
    DanceForm form = DanceForm.ecd,
  }) => dances.create(
    Dance(
      id: id,
      title: id,
      form: form,
      formation: formation,
      createdAt: now,
      updatedAt: now,
    ),
  );

  /// Writes the columns directly: a row as another version left it.
  Future<void> store(String id, String assignments) =>
      db.customStatement('UPDATE dances SET $assignments WHERE id = ?', [id]);

  Future<List<String>> find(void Function(EcdSetSelections s) choose) async {
    final set = EcdSetSelections();
    choose(set);
    return (await dances.search(set.toFilter())).toList()..sort();
  }

  EcdFormationFields longways({
    EcdSetSize size = EcdSetSize.many,
    EcdSetUnit unit = EcdSetUnit.couple,
    EcdMinorSet minor = EcdMinorSet.unspecified,
    List<int> improper = const [],
    EcdBecket? becket,
  }) => EcdFormationFields(
    shape: EcdSetShape.longways,
    setSize: size,
    unit: unit,
    minorSet: minor,
    improperCouples: improper,
    becket: becket,
  );

  test('a dance that stores only a shape is found by what the shape '
      'says', () async {
    await add('four', const Formation(FormationShape.fourCoupleLongways));
    await add('square', const Formation(FormationShape.square));
    await add('minor', const Formation(FormationShape.dupleMinor));
    await add(
      'improper',
      const Formation(FormationShape.dupleMinor, improper: true),
    );
    await add(
      'triple',
      const Formation(FormationShape.tripleMinor, improper: true),
    );
    await add(
      'ccw',
      const Formation(FormationShape.longways, detail: 'Becket CCW; slow'),
    );
    await add('circle', const Formation(FormationShape.circle));

    expect(await find((s) => s.sizes.add(EcdSetSize.of(4))), [
      'four',
      'square',
    ]);
    expect(await find((s) => s.sizes.add(EcdSetSize.many)), [
      'ccw',
      'improper',
      'minor',
      'triple',
    ]);
    expect(await find((s) => s.minorSets.add(EcdMinorSet.none)), [
      'four',
      'square',
    ]);
    expect(await find((s) => s.minorSets.add(EcdMinorSet.three)), ['triple']);
    expect(await find((s) => s.improperCouples.add(1)), ['improper']);
    expect(await find((s) => s.improperUnstated = true), ['triple']);
    expect(await find((s) => s.beckets.add(EcdBecket.counterclockwise)), [
      'ccw',
    ]);
  });

  test('a dance is found by the fields it states, any within a field and '
      'all across them', () async {
    await add(
      'eight',
      longways(size: EcdSetSize.of(8), improper: [1, 3]).toFormation(),
    );
    await add(
      'trios',
      longways(size: EcdSetSize.of(8), unit: EcdSetUnit.trio).toFormation(),
    );
    await add(
      'becket',
      longways(becket: EcdBecket.unspecified, improper: [2]).toFormation(),
    );

    expect(await find((s) => s.sizes.add(EcdSetSize.of(8))), [
      'eight',
      'trios',
    ]);
    expect(
      await find(
        (s) => s
          ..sizes.add(EcdSetSize.of(8))
          ..units.add(EcdSetUnit.trio),
      ),
      ['trios'],
    );
    expect(await find((s) => s.improperCouples.addAll([2, 3])), [
      'becket',
      'eight',
    ]);
    expect(
      await find(
        (s) => s
          ..improperCouples.add(3)
          ..improperUnstated = true,
      ),
      ['eight'],
    );
    expect(await find((s) => s.beckets.add(EcdBecket.unspecified)), ['becket']);
    expect(await find((s) => s.beckets.add(EcdBecket.clockwise)), isEmpty);
  });

  test('a dance of another form never matches, whatever it stores', () async {
    await add(
      'contra',
      const Formation(FormationShape.square),
      form: DanceForm.contra,
    );
    await store('contra', "formation_fields_json = '{\"setSize\":4}'");
    expect(await find((s) => s.sizes.add(EcdSetSize.of(4))), isEmpty);
  });

  test('fields that no longer agree with the shape, or that cannot be read, '
      'give way to the shape', () async {
    final eight = longways(size: EcdSetSize.of(8)).toFormation();
    for (final id in ['stale', 'newer', 'damaged']) {
      await add(id, eight);
    }
    await add('sound', eight);
    await store('stale', "formation_shape = 'fourCoupleLongways'");
    await store(
      'newer',
      "formation_shape = 'fourCoupleLongways', "
          "formation_fields_json = '{\"setSize\":8,\"later\":1}'",
    );
    await store(
      'damaged',
      "formation_shape = 'fourCoupleLongways', formation_fields_json = '{oops'",
    );

    expect(await find((s) => s.sizes.add(EcdSetSize.of(8))), ['sound']);
    expect(await find((s) => s.sizes.add(EcdSetSize.of(4))), [
      'damaged',
      'newer',
      'stale',
    ]);
  });

  test('negated, it finds every dance it would not, stated or not', () async {
    await add('four', const Formation(FormationShape.fourCoupleLongways));
    await add('unstated', const Formation(FormationShape.other));
    await add(
      'contra',
      const Formation(FormationShape.dupleImproper),
      form: DanceForm.contra,
    );
    final found = await dances.search(
      NotFilter(EcdSetFilter(sizes: [EcdSetSize.of(4)])),
    );
    expect(found.toSet(), {'unstated', 'contra'});
  });

  test('a filter that asks nothing, or for what is not a choice, cannot be '
      'compiled', () {
    for (final filter in [
      const EcdSetFilter(),
      const EcdSetFilter(sizes: [EcdSetSize.unspecified]),
      const EcdSetFilter(units: [EcdSetUnit.unspecified]),
      const EcdSetFilter(improperCouples: [100]),
    ]) {
      expect(() => FilterCompiler().compile(filter), throwsArgumentError);
    }
  });

  test('every shape is found by exactly what its label reads', () async {
    final offered = EcdSetSelections();
    final read = <String, EcdFormationFields>{};
    for (final shape in FormationShape.values) {
      for (final improper in [false, true]) {
        for (final detail in [null, 'Becket', 'becket  ccw ; x', 'Beckets']) {
          final formation = Formation(
            shape,
            improper: improper,
            detail: detail,
          );
          final id = '${shape.name} $improper $detail';
          await add(id, formation);
          read[id] = formation.fields;
          offered.addStated(formation.fields);
        }
      }
    }
    Future<void> check(
      void Function(EcdSetSelections s) choose,
      bool Function(EcdFormationFields f) states,
    ) async => expect(
      await find(choose),
      [
        for (final MapEntry(:key, :value) in read.entries)
          if (states(value)) key,
      ]..sort(),
    );

    for (final size in offered.sizes) {
      await check((s) => s.sizes.add(size), (f) => f.setSize == size);
    }
    for (final unit in offered.units) {
      await check((s) => s.units.add(unit), (f) => f.unit == unit);
    }
    for (final minor in offered.minorSets) {
      await check((s) => s.minorSets.add(minor), (f) => f.minorSet == minor);
    }
    for (final becket in offered.beckets) {
      await check((s) => s.beckets.add(becket), (f) => f.becket == becket);
    }
    expect(offered.sizes, hasLength(greaterThan(4)));
    expect(offered.beckets, hasLength(2));
  });

  test('two filters in one search each keep their own choices', () async {
    await add('four', const Formation(FormationShape.fourCoupleLongways));
    await add('three', const Formation(FormationShape.threeCoupleLongways));
    await add('square', const Formation(FormationShape.square));
    final found = await dances.search(
      OrFilter([
        EcdSetFilter(sizes: [EcdSetSize.of(3)]),
        EcdSetFilter(sizes: [EcdSetSize.of(4)]),
      ]),
    );
    expect(found.toSet(), {'four', 'three', 'square'});
  });

  group('facet', () {
    EcdSetSelections all(FacetSelections f) => f.ecdSet
      ..sizes.addAll([EcdSetSize.of(8), EcdSetSize.many])
      ..units.add(EcdSetUnit.trio)
      ..minorSets.addAll([EcdMinorSet.none, EcdMinorSet.two])
      ..improperCouples.addAll([3, 1])
      ..improperUnstated = true
      ..beckets.add(EcdBecket.clockwise);

    test('counts one per choice, compiles to one filter, and clears', () {
      final facets = FacetSelections();
      all(facets);
      expect(facets.activeCount, 9);
      expect(facets.isEmpty, isFalse);
      expect(facets.hasSelectionFor(CollectionFacetIds.ecdSet), isTrue);
      expect(
        buildCollectionFilter(ftsText: '', facets: facets, defs: const []),
        isA<EcdSetFilter>(),
      );
      expect(facets.clearFacets({CollectionFacetIds.ecdSet}), isTrue);
      expect(facets.isEmpty, isTrue);
      all(facets);
      facets.clear();
      expect(facets.ecdSet.count, 0);
    });

    test('is saved under one key, in a fixed order, and read back', () {
      final state = CollectionPanelState();
      all(state.facets);
      final spec = SavedSearchSpec.fromPanelState(
        state,
        today: DateTime.utc(2026, 1, 1),
      ).value!;
      expect((spec.toJson()['facets']! as Map)['ecdSet'], {
        'setSize': ['many', 8],
        'unit': ['trio'],
        'minorSet': ['2', 'none'],
        'improperCouples': [1, 3],
        'improperUnstated': true,
        'becket': ['clockwise'],
      });
      expect(
        describeFilter(spec.toPanelState().facets.ecdSet.toFilter()),
        describeFilter(state.facets.ecdSet.toFilter()),
      );
    });

    test('a search without it is saved as before', () {
      final state = CollectionPanelState()..facets.minRating = 3;
      final spec = SavedSearchSpec.fromPanelState(
        state,
        today: DateTime.utc(2026, 1, 1),
      ).value!;
      expect(spec.toJson()['facets'], {'minRating': 3});
    });

    for (final (name, value) in <(String, Object?)>[
      ('no choice', <String, Object?>{}),
      ('an empty list', {'setSize': <Object?>[]}),
      (
        'an unknown key',
        {
          'permutation': ['3142'],
          'unit': ['trio'],
        },
      ),
      (
        'an unstated size',
        {
          'setSize': ['unspecified'],
        },
      ),
      (
        'a list longer than its choices',
        {'improperCouples': List.filled(101, 1)},
      ),
      (
        'a null size',
        {
          'setSize': [null],
        },
      ),
      (
        'a size of none',
        {
          'setSize': [0],
        },
      ),
      (
        'an unstated unit',
        {
          'unit': ['unspecified'],
        },
      ),
      (
        'an unknown unit',
        {
          'unit': ['quad'],
        },
      ),
      (
        'an unstated minor set',
        {
          'minorSet': ['unspecified'],
        },
      ),
      (
        'a minor set as a number',
        {
          'minorSet': [2],
        },
      ),
      (
        'a couple past the largest set',
        {
          'improperCouples': [100],
        },
      ),
      ('a flag that is not one', {'improperUnstated': 1}),
      ('only a false flag', {'improperUnstated': false}),
      (
        'an unknown Becket',
        {
          'becket': ['widdershins'],
        },
      ),
      ('not a map', ['trio']),
    ]) {
      test('$name is unreadable', () {
        final result = SavedSearchSpec.decode({
          'v': 1,
          'facets': {'ecdSet': value},
        });
        expect(result.isOk, isFalse);
        expect(result.problem, contains('ecdSet'));
      });
    }
  });
}
