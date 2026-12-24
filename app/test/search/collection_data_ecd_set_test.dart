import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_repositories.dart';

void main() {
  test('offers what English dances state about their sets, and nothing from '
      'another form', () async {
    final repos = openTestRepositories();
    final now = DateTime.utc(2026);
    Future<void> add(String id, DanceForm form, Formation formation) =>
        repos.dances.create(
          Dance(
            id: id,
            title: id,
            form: form,
            formation: formation,
            createdAt: now,
            updatedAt: now,
          ),
        );

    await add(
      'contra',
      DanceForm.contra,
      const Formation(FormationShape.square),
    );
    expect((await CollectionData.load(repos)).ecdSet.isEmpty, isTrue);

    await add(
      'shape only',
      DanceForm.ecd,
      const Formation(FormationShape.dupleMinor, improper: true),
    );
    await add(
      'eight',
      DanceForm.ecd,
      EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
        unit: EcdSetUnit.trio,
        improperCouples: const [3],
      ).toFormation(),
    );
    final set = (await CollectionData.load(repos)).ecdSet;
    expect(set.sortedSizes, [EcdSetSize.many, EcdSetSize.of(8)]);
    expect(set.sortedUnits, [EcdSetUnit.couple, EcdSetUnit.trio]);
    expect(set.sortedMinorSets, [EcdMinorSet.two]);
    expect(set.sortedImproperCouples, [1, 3]);
    expect(set.improperUnstated, isFalse);
    expect(set.beckets, isEmpty);
  });
}
