// Tests for #2850 (ECD taxonomy v2): `ecd_set.bothSides`, whether a set goes
// to its `direction` and back to the other side (true, the default) or to that
// side only (false), and the one-time pass that writes the default into every
// set stored before the flag existed. The parser and display cases are in
// `ecd_figure_parser_test.dart` and `ecd_taxonomy_test.dart`.

import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:test/test.dart';

import '../figures_support.dart';
import '../storage/test_database.dart';

CompendiumRepositories _repos(CompendiumDatabase db) => CompendiumRepositories(
  db,
  contraTaxonomy,
  taxonomyForForm: shippedTaxonomies.forForm,
);

Figure _set(Map<String, Object?> params) => testFigure(
  move: 'ecd_set',
  params: {
    'who': ['partners'],
    'beats': 4,
    ...params,
  },
);

Dance _dance(String id, List<Figure> figures) => Dance(
  id: id,
  title: 'Seeded',
  form: DanceForm.ecd,
  figures: figures,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  test('the flag is true when left out, and the editor seeds it true', () {
    final taxonomy = shippedTaxonomies.forForm(DanceForm.ecd);
    expect(
      taxonomy.effectiveParams(Figure(move: 'ecd_set'))[ecdSetBothSidesParam],
      isTrue,
    );
    expect(taxonomy.entryParams('ecd_set')[ecdSetBothSidesParam], isTrue);
    expect(
      taxonomy.validateFigure(_set({ecdSetBothSidesParam: false})),
      isEmpty,
    );
  });

  group('the bothSides backfill', () {
    late Directory dir;
    late String dbPath;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('ecd-set-both-sides-');
      dbPath = '${dir.path}/db.sqlite';
    });

    tearDown(() => dir.delete(recursive: true));

    /// Stores [figures] as a build before the flag left them, with the pass's
    /// marker cleared so the next open runs it.
    Future<void> seed(List<Figure> figures) async {
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      final repos = _repos(db);
      await repos.ensureMigrated();
      await repos.dances.create(_dance('d1', figures));
      await db.customStatement('DELETE FROM settings WHERE key = ?', [
        ecdSetBothSidesBackfillDoneKey,
      ]);
      await db.close();
    }

    Future<List<Figure>> reopen() async {
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      addTearDown(db.close);
      await _repos(db).ensureMigrated();
      return figuresOf((await _repos(db).dances.getById('d1'))!);
    }

    // Mutation caught: a pass that skips containers, or writes the flag on a
    // move other than a set.
    test('a set that states no flag gets the default, inside a sequence '
        'too', () async {
      await seed([
        _set({'direction': 'left'}),
        Figure.sequence(
          figures: [
            _set({}),
            testFigure(
              move: 'ecd_turn_single',
              params: {'shoulder': 'right', 'beats': 4},
            ),
          ],
          beats: 8,
        ),
      ]);
      final figures = await reopen();
      expect(figures[0].params, {
        'who': ['partners'],
        'beats': 4,
        'direction': 'left',
        ecdSetBothSidesParam: true,
      });
      final steps = figures[1].subFigures;
      expect(steps[0].params[ecdSetBothSidesParam], isTrue);
      expect(steps[1].params.containsKey(ecdSetBothSidesParam), isFalse);
    });

    // Mutation caught: a pass that overwrites a stated flag with the default.
    test('a set that states the flag is left alone', () async {
      final untouched = [
        _set({'direction': 'left', ecdSetBothSidesParam: false}),
        _set({'direction': 'right', ecdSetBothSidesParam: true}),
        testFigure(move: 'ecd_honor', params: {'beats': 4}),
      ];
      await seed(untouched);
      expect(await reopen(), untouched);
    });

    // The pass changes each row's stored params, which structured search
    // reads, so the derived rows must be rebuilt. The seeded row was written
    // with no flag (the figure had none), so it is stale going in.
    test('derived rows are rebuilt and the marker written once', () async {
      await seed([
        _set({'direction': 'left'}),
      ]);
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      addTearDown(db.close);
      Future<Map<String, Object?>> derivedParams() async {
        final row = await db
            .customSelect(
              'SELECT params_json FROM dance_figures WHERE dance_id = ?',
              variables: [Variable.withString('d1')],
            )
            .getSingle();
        return jsonDecode(row.data['params_json'] as String)
            as Map<String, Object?>;
      }

      expect(
        (await derivedParams()).containsKey(ecdSetBothSidesParam),
        isFalse,
      );
      final repos = _repos(db);
      await repos.ensureMigrated();
      expect((await derivedParams())[ecdSetBothSidesParam], isTrue);
      expect(
        await repos.dances.danceIdsWithFigure(
          'ecd_set',
          paramKey: ecdSetBothSidesParam,
          paramJsonValue: 'true',
        ),
        ['d1'],
      );
      final marker = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ?',
            variables: [Variable.withString(ecdSetBothSidesBackfillDoneKey)],
          )
          .get();
      expect(marker.single.data['value_json'], '"done"');
      expect(
        repos.oneTimeRepairMarkers,
        contains(ecdSetBothSidesBackfillDoneKey),
      );
    });

    // Idempotent: a second open with the marker cleared finds nothing to do
    // and leaves the rows as the first run wrote them.
    test('running it again changes nothing', () async {
      await seed([
        _set({'direction': 'right'}),
      ]);
      final first = await reopen();
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      await db.customStatement('DELETE FROM settings WHERE key = ?', [
        ecdSetBothSidesBackfillDoneKey,
      ]);
      await db.close();
      expect(await reopen(), first);
    });

    // A backup written before the flag may be restored after the startup pass
    // has run, so only the restore can write it. Mutation caught: restoring
    // without `backfillEcdSetBothSidesPublic`.
    test('a restored backup is backfilled too', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = _repos(db);
      await repos.ensureMigrated();
      final result = await ArchiveRestorer(repos).restore(
        CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [
            _dance('legacy-set', [
              _set({'direction': 'left'}),
            ]),
          ],
        ),
        mode: RestoreMode.merge,
      );
      expect(result.hasErrors, isFalse, reason: result.errors.join('\n'));
      final figure = figuresOf(
        (await repos.dances.getById('legacy-set'))!,
      ).single;
      expect(figure.params[ecdSetBothSidesParam], isTrue);
      expect(figure.params['direction'], 'left');
    });
  });
}
