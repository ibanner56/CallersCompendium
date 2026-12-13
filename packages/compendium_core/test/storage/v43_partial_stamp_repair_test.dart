// A test build stamped `user_version` 43 while v43 was unreleased, with
// `dances.tempo` (#2969) and before `dances.beats_per_bar` (#2970) joined
// it, so such a file lacks that column, and no `onUpgrade` step adds it (it
// is already at 43). Only `beforeOpen` repairs it.
//
// Mutation this catches: drop the `_ensureV43Schema` call from `beforeOpen`,
// or its step that adds `beats_per_bar`.
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:test/test.dart';

void main() {
  test('a file stamped v43 without beats_per_bar is repaired on open, and its '
      'dances read', () async {
    final raw = sqlite3.sqlite3.openInMemory();
    addTearDown(raw.close);

    final fresh = CompendiumDatabase(
      NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
    );
    final stamp = DateTime.utc(2026, 12, 13);
    await CompendiumRepositories(fresh, contraTaxonomy).dances.create(
      Dance(
        id: 'd1',
        title: 'Counted',
        form: DanceForm.ecd,
        tempo: 112,
        createdAt: stamp,
        updatedAt: stamp,
      ),
    );
    await fresh.close();

    raw.execute('ALTER TABLE dances DROP COLUMN beats_per_bar');
    raw.execute('PRAGMA user_version = 43');

    final reopened = CompendiumDatabase(
      NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
    );
    addTearDown(reopened.close);
    final dance = await CompendiumRepositories(
      reopened,
      contraTaxonomy,
    ).dances.getById('d1');

    final columns = raw
        .select("SELECT name FROM pragma_table_info('dances')")
        .map((r) => r['name'])
        .toSet();
    expect(columns, containsAll(['tempo', 'beats_per_bar']));
    expect(dance!.tempo, 112);
    expect(dance.beatsPerBar, isNull);
  });
}
