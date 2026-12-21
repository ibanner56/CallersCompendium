import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'test_database.dart';

/// #3158: a contra dance imported before 0.12 can hold a `while` line whose
/// second half only a lending form reads ("twos siding" is English). One
/// Re-check run must read both halves, as the editor does for the same line.
void main() {
  test('one Re-check run structures both halves of a contra `while` line '
      '(#3158)', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repo = DanceRepository(
      db,
      shippedTaxonomies.anyForm,
      taxonomyForForm: shippedTaxonomies.forForm,
    );
    await repo.create(
      sampleDance(
        id: 'while-line',
        title: 'While line',
        figures: [
          customFigure(
            'ones swing while twos siding',
            beats: 8,
            origin: CustomOrigin.importGap,
          ),
        ],
      ).copyWith(form: DanceForm.contra),
    );

    // The same two calls the Re-check screen makes.
    final previews = await repo.previewImportGapReparse(
      reparse: reparseImportGapFigures,
    );
    expect(previews.map((p) => p.danceId), ['while-line']);
    await repo.reparseImportGapFiguresForMany(
      ['while-line'],
      reparse: reparseImportGapFigures,
      now: DateTime.utc(2026, 6, 1),
    );

    final stored = (await repo.getById('while-line'))!;
    final figures = (stored.figuresSource as DecodedFigures).figures;
    final leaves = [
      for (final f in figures)
        if (f.isContainer) ...f.subFigures else f,
    ];
    expect(leaves, isNotEmpty);
    expect(
      leaves.where((f) => f.isCustom).map((f) => f.params['text']),
      isEmpty,
      reason: 'both halves structured in one run',
    );
    expect(leaves.map((f) => f.move), containsAll(['swing', 'ecd_siding']));

    // Nothing is left for a second run.
    expect(
      await repo.previewImportGapReparse(reparse: reparseImportGapFigures),
      isEmpty,
    );
  });
}
