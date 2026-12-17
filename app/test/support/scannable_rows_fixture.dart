import 'package:compendium_core/compendium_core.dart';

/// The dense-row scenario of #3095: a richly catalogued Draft among ordinary
/// dances and similar titles, so a test can measure how much of the list one
/// rich row takes and check that none of its values is lost.
///
/// [stressId] is the issue's stress fixture: a named author, Improper, 12
/// counted program appearances, Intermediate, mixed level, mixer, rating 5,
/// three tags and one list-enabled Tempo field. [richIds] are two more rows
/// catalogued as densely, so the list is not one rich row among plain ones.
/// [unreadableId] has figures that cannot be read.
abstract final class ScannableRowsFixture {
  static const stressId = 'harbour-lights';
  static const stressTitle = 'Harbour Lights';
  static const richIds = ['harbour-lantern', 'harbour-light-reel'];
  static const linesId = 'harbour-lines';
  static const eveningId = 'harbour-evening';
  static const unreadableId = 'harbour-breeze';

  /// The stress row's three tags, in the order the row lists them.
  static const stressTags = ['Gentle', 'Waltz-friendly', 'Workshop'];

  /// The stress row's list-enabled custom field, as the row shows it.
  static const tempo = 'Tempo: 116';

  static final _at = DateTime.utc(2026, 1, 1);

  /// Seeds [repos]. Returns nothing: read the rows back through the screen.
  static Future<void> seed(CompendiumRepositories repos) async {
    for (final (id, name) in [
      ('a-ann', 'Ann Author'),
      ('a-writer', 'B. Writer'),
      ('a-maker', 'C. Maker'),
      ('a-caller', 'D. Caller'),
    ]) {
      // ignore: unused_result
      await repos.choreographers.upsert(Choreographer(id: id, name: name));
    }
    for (final (id, name) in [
      ('t-workshop', 'Workshop'),
      ('t-gentle', 'Gentle'),
      ('t-waltz', 'Waltz-friendly'),
      ('t-easy', 'Easy'),
    ]) {
      // ignore: unused_result
      await repos.tags.upsert(Tag(id: id, name: name));
    }
    // ignore: unused_result
    await repos.customFieldDefs.upsert(
      CustomFieldDef(
        id: 'f-tempo',
        key: 'tempo',
        label: 'Tempo',
        type: CustomFieldType.number,
        showInList: true,
      ),
    );

    Dance rich(String id, String title) => Dance(
      id: id,
      title: title,
      authorIds: const ['a-ann'],
      tagIds: const ['t-workshop', 't-gentle', 't-waltz'],
      form: DanceForm.contra,
      formation: const Formation(FormationShape.dupleImproper),
      status: DanceStatus.draft,
      difficultyLevelId: DifficultyLevel.intermediateId,
      mixedLevel: true,
      mixer: true,
      rating: 5,
      figures: const [],
      customFields: [CustomFieldValue(fieldId: 'f-tempo', value: 116)],
      createdAt: _at,
      updatedAt: _at,
    );
    Dance plain(
      String id,
      String title, {
      String? author,
      FormationShape shape = FormationShape.dupleImproper,
      List<String> tagIds = const [],
      int? rating,
      String? levelId,
    }) => Dance(
      id: id,
      title: title,
      authorIds: [?author],
      tagIds: tagIds,
      form: DanceForm.contra,
      formation: Formation(shape),
      status: DanceStatus.active,
      difficultyLevelId: levelId,
      rating: rating,
      figures: const [],
      customFields: const [],
      createdAt: _at,
      updatedAt: _at,
    );

    await repos.dances.create(rich(stressId, stressTitle));
    await repos.dances.create(rich(richIds[0], 'Harbour Lantern'));
    await repos.dances.create(rich(richIds[1], 'Harbour Light Reel'));
    await repos.dances.create(
      plain(
        linesId,
        'Harbour Lines',
        author: 'a-writer',
        shape: FormationShape.becketCw,
        tagIds: const ['t-easy'],
      ),
    );
    await repos.dances.create(
      plain(eveningId, 'Harbour Evening', author: 'a-maker', rating: 4),
    );
    await repos.dances.create(
      plain(
        unreadableId,
        'Harbour Breeze',
        author: 'a-caller',
        shape: FormationShape.dupleProper,
      ),
    );
    for (final (id, title) in [
      ('quay-1', 'Quayside Jig'),
      ('quay-2', 'Quayside Reel'),
      ('quay-3', 'Quayside Waltz'),
      ('quay-4', 'Quayside Morning'),
    ]) {
      await repos.dances.create(plain(id, title, author: 'a-writer'));
    }
    await repos.db.customStatement(
      'UPDATE dances SET figures_json = ? WHERE id = ?',
      ['[{"kind":', unreadableId],
    );

    // Counted appearances: 12 for each rich row, 3 for Harbour Lines.
    var slot = 0;
    List<ProgramSlot> slots(String danceId, int count) => [
      for (var i = 0; i < count; i++)
        ProgramSlot(
          id: 's${slot++}',
          position: i,
          danceId: danceId,
          performedAt: DateTime.utc(2026, 5, 1),
        ),
    ];
    var program = 0;
    for (final (danceId, count) in [
      (stressId, 12),
      (richIds[0], 12),
      (richIds[1], 12),
      (linesId, 3),
    ]) {
      await repos.programs.create(
        Program(
          id: 'p${program++}',
          title: 'Evening $program',
          slots: slots(danceId, count),
          createdAt: _at,
          updatedAt: _at,
        ),
      );
    }
  }
}
