import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../figure_lines_support.dart';
import 'fixtures.dart';
import 'test_database.dart';

/// Search over a dance with headings, comments and diagrams (ADR-014 §7):
/// text search finds their words, and a figure search and "X then Y" skip
/// them, so the index holds no row for one.
void main() {
  late CompendiumDatabase db;
  late CompendiumRepositories repos;

  setUp(() {
    db = openTestDatabase();
    repos = CompendiumRepositories(db, contraTaxonomy);
  });

  tearDown(() => db.close());

  final circle = Figure(
    move: 'circle',
    params: const {'direction': 'left', 'beats': 16},
  );
  final star = Figure(move: 'star', params: const {'hand': 'left', 'beats': 8});
  final swing = Figure(
    move: 'swing',
    params: const {'who': 'partners', 'beats': 8},
  );

  /// The steps, and the same with a line around each, given the count an
  /// older build may have stored.
  final steps = [circle, star, swing];
  final lined = [
    headingLine('Lantern procession', beats: 8),
    circle,
    commentLine('Everyone home', beats: 8),
    star,
    diagramLine('zigzag marks', caption: 'Halfway picture', beats: 8),
    diagramLine('squiggle'),
    swing,
  ];

  Future<List<Object?>> rowsOf(String danceId) async {
    final rows = await (db.select(
      db.danceFigures,
    )..where((t) => t.danceId.equals(danceId))).get();
    rows.sort((a, b) => a.idx.compareTo(b.idx));
    return [
      for (final row in rows)
        (row.idx, row.groupIdx, row.move, row.section, row.beats),
    ];
  }

  Future<String> figuresTextOf(String danceId) async {
    final row = await db
        .customSelect(
          'SELECT figures_text FROM dance_fts WHERE dance_id = ?',
          variables: [Variable.withString(danceId)],
        )
        .getSingle();
    return row.read<String>('figures_text');
  }

  test(
    'a dance with such lines has the figure rows it has without them',
    () async {
      await repos.dances.create(sampleDance(id: 'plain', figures: steps));
      await repos.dances.create(sampleDance(id: 'lined', figures: lined));
      final plain = await rowsOf('plain');
      expect(plain.map((row) => (row! as (int, int, String, String, int)).$4), [
        'A1',
        'A2',
        'A2',
      ]);
      expect(await rowsOf('lined'), plain);
    },
  );

  test('text search finds the words of each kind, and not the drawing or the '
      'stand-in for a caption', () async {
    await repos.dances.create(sampleDance(id: 'lined', figures: lined));
    for (final words in [
      'lantern procession',
      'everyone home',
      'halfway picture',
      'swing',
    ]) {
      expect(await repos.dances.searchText(words), ['lined'], reason: words);
    }
    for (final words in ['zigzag', 'squiggle', 'diagram']) {
      expect(await repos.dances.searchText(words), isEmpty, reason: words);
    }
    // A free-text line's own words are still found, "Diagram" included.
    await repos.dances.create(
      sampleDance(id: 'text', figures: [customFigureOf('Diagram dance')]),
    );
    expect(await repos.dances.searchText('diagram'), ['text']);
  });

  test(
    'role words in a line are indexed as in a note or a free-text line',
    () async {
      await repos.dances.create(
        sampleDance(id: 'heading', figures: [headingLine('Role1s lead')]),
      );
      await repos.dances.create(
        sampleDance(id: 'text', figures: [customFigureOf('Role1s lead')]),
      );
      expect(await figuresTextOf('heading'), await figuresTextOf('text'));
    },
  );

  test('a figure search and "X then Y" skip the lines', () async {
    await repos.dances.create(sampleDance(id: 'lined', figures: lined));
    await repos.dances.create(
      sampleDance(id: 'text', figures: [circle, customFigureOf('Rest'), star]),
    );
    expect(
      await repos.dances.search(
        ThenFilter(FigureLeaf('circle'), FigureLeaf('star')),
      ),
      ['lined'],
    );
    expect(await repos.dances.search(FigureFilter.leaf(customMove)), ['text']);
  });

  test("a marked step is found in its own place, under its author's label "
      '(ADR-014 §6)', () async {
    final figures = [
      circle,
      star.withStepMarks(uncounted: false, phraseLabel: 'A3'),
      circle.withStepMarks(uncounted: false, phraseLabel: 'B2'),
      commentLine('Last time'),
      swing.withStepMarks(uncounted: true),
    ];
    await repos.dances.create(sampleDance(id: 'marked', figures: figures));
    expect(
      [
        for (final row in await rowsOf('marked'))
          (row! as (int, int, String, String, int)).$4,
      ],
      ['A1', 'A3', 'B2', 'B2'],
    );
    expect(
      await repos.dances.search(FigureFilter.leaf('star', section: 'A3')),
      ['marked'],
    );
    expect(
      await repos.dances.search(FigureFilter.leaf('star', section: 'A2')),
      isEmpty,
    );
    // Read in list order, whatever is counted.
    expect(
      await repos.dances.search(
        ThenFilter(FigureLeaf('circle'), FigureLeaf('swing')),
      ),
      ['marked'],
    );
    final saved = await repos.dances.getById('marked');
    expect((saved!.figuresSource as DecodedFigures).figures, figures);
  });

  group('the index of a dance stored by an earlier build', () {
    /// Puts back the row an earlier build, which takes a heading for a step,
    /// wrote for it.
    Future<void> insertStaleRow() => db.customStatement(
      'INSERT INTO dance_figures '
      '(dance_id, idx, group_idx, move, beats, progression, params_json, '
      'canonical_text, section) '
      "VALUES ('lined', 99, 99, 'custom', 8, 0, '{}', 'stale', 'A1')",
    );

    test('is rebuilt with the places of its marked steps', () async {
      await repos.dances.create(
        sampleDance(
          id: 'marked',
          figures: [
            circle,
            star.withStepMarks(uncounted: false, phraseLabel: 'B2'),
          ],
        ),
      );
      await repos.ensureMigrated();
      await repos.settings.set(sectionRuleVersionKey, '2');
      await db.customStatement("UPDATE dance_figures SET section = 'A2'");
      await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
      expect(
        (await rowsOf('marked')).last,
        isA<(int, int, String, String, int)>().having(
          (row) => row.$4,
          'section',
          'B2',
        ),
      );
    });

    test('is rebuilt once', () async {
      await repos.dances.create(sampleDance(id: 'lined', figures: lined));
      // As a database last opened by a build before this one is marked.
      await repos.ensureMigrated();
      await repos.settings.set(sectionRuleVersionKey, '1');
      await insertStaleRow();
      expect(await rowsOf('lined'), hasLength(4));

      // Migration runs once per opened app, so each opening is a new one.
      await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
      expect(await rowsOf('lined'), hasLength(3));
      expect(
        await repos.settings.get(sectionRuleVersionKey),
        kSectionRuleVersion,
      );

      // Not again: a row put back after it stays.
      await insertStaleRow();
      await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
      expect(await rowsOf('lined'), hasLength(4));
    });
  });
}

/// A plain free-text step.
Figure customFigureOf(String text) =>
    testFigure(move: customMove, params: {'text': text, 'beats': 8});
