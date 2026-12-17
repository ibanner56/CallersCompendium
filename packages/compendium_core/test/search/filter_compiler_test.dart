import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// The five `LIKE` binds an All fields word adds for the meter, the key, the
/// Barnes reference, the other titles and the interpreters' names
/// (`_musicAndInterpreterMatch`), folded as the values are (`cc_fold`:
/// lowercased, accents removed, typographic punctuation made ASCII).
List<String> _music(String word, {bool prefix = false}) {
  final folded = foldForSearch(word);
  final p = prefix ? '% $folded%' : '%$folded%';
  return [p, p, p, p, p];
}

/// The SQL an All fields word of three or more characters adds for the
/// meter, the key and the interpreters' names.
/// [column] folded as the compiler folds a meter, key or name for a `LIKE`:
/// left as stored when it is ASCII, `cc_fold` for anything else.
String _f(String column) =>
    '(CASE WHEN length($column) = length(CAST($column AS BLOB)) '
    'THEN $column ELSE cc_fold($column) END)';

/// [column] folded for a whole-value `=` match.
String _eq(String column) =>
    '(CASE WHEN length($column) = length(CAST($column AS BLOB)) '
    'THEN lower(trim($column, char(9, 10, 11, 12, 13, 32))) '
    'ELSE cc_fold($column) END)';

/// The other titles, one per line, with each line break read as a space.
const _otherTitles = "replace(alternate_titles, char(10), ' ')";

/// The SQL a word of three or more characters adds for the other titles.
final _otherTitlesSql =
    "id IN (SELECT id FROM dances WHERE alternate_titles <> '' "
    "AND ${_f(_otherTitles)} LIKE ? ESCAPE '\\')";

final _musicSql =
    "(id IN (SELECT id FROM dances WHERE (meter <> '' OR musical_key <> '' "
    "OR barnes_reference <> '') "
    "AND (${_f('meter')} LIKE ? ESCAPE '\\' "
    "OR ${_f('musical_key')} LIKE ? ESCAPE '\\' "
    "OR ${_f('barnes_reference')} LIKE ? ESCAPE '\\')) "
    'OR $_otherTitlesSql '
    'OR id IN (SELECT di.dance_id FROM dance_interpreters di '
    'JOIN choreographers c ON c.id = di.choreographer_id '
    'WHERE c.deleted_at IS NULL '
    "AND ${_f('c.name')} LIKE ? ESCAPE '\\'))";

void main() {
  final compiler = FilterCompiler();

  String pred(DanceFilter f) {
    // Extract just the predicate between `AND (` … `) ORDER BY`.
    final sql = compiler.compile(f).sql;
    final start = sql.indexOf('AND (') + 'AND ('.length;
    final end = sql.lastIndexOf(') ORDER BY');
    return sql.substring(start, end);
  }

  group('Meter and Key leaves (ADR-006 F3)', () {
    test('compile to a folded whole-value match', () {
      final meter = compiler.compile(const MeterFilter(' Ré 6/8 '));
      expect(meter.sql, contains("(meter <> '' AND ${_eq('meter')} = ?)"));
      expect(meter.binds, ['re 6/8']);
      final key = compiler.compile(const MusicalKeyFilter('D minor'));
      expect(
        key.sql,
        contains("(musical_key <> '' AND ${_eq('musical_key')} = ?)"),
      );
      expect(key.binds, ['d minor']);
    });

    test('a blank value matches nothing', () {
      final c = compiler.compile(const MeterFilter('  '));
      expect(c.sql, contains('AND (0)'));
      expect(c.binds, isEmpty);
    });
  });

  group('outer shape', () {
    test('wraps predicate with deleted_at guard and default title sort', () {
      final c = compiler.compile(const FormFilter(DanceForm.contra));
      expect(
        c.sql,
        'SELECT id FROM dances WHERE deleted_at IS NULL AND (form = ?) '
        'ORDER BY title COLLATE NOCASE',
      );
      expect(c.binds, ['contra']);
    });

    test('recentlyEdited sorts by updated_at DESC with a title tiebreak', () {
      final c = compiler.compile(
        const FormFilter(DanceForm.contra),
        sort: SearchSort.recentlyEdited,
      );
      expect(c.sql, endsWith('ORDER BY updated_at DESC, title COLLATE NOCASE'));
    });

    test('recentlyAdded sorts by created_at DESC with a title tiebreak', () {
      final c = compiler.compile(
        const FormFilter(DanceForm.contra),
        sort: SearchSort.recentlyAdded,
      );
      expect(c.sql, endsWith('ORDER BY created_at DESC, title COLLATE NOCASE'));
    });

    test('author and lastCalled use the stable title base order', () {
      for (final s in [SearchSort.author, SearchSort.lastCalled]) {
        final c = compiler.compile(const FormFilter(DanceForm.contra), sort: s);
        expect(c.sql, endsWith('ORDER BY title COLLATE NOCASE'));
      }
    });

    test('rating sorts highest-first with NULLs last and a title tiebreak', () {
      final c = compiler.compile(
        const FormFilter(DanceForm.contra),
        sort: SearchSort.rating,
      );
      expect(
        c.sql,
        endsWith('ORDER BY rating IS NULL, rating DESC, title COLLATE NOCASE'),
      );
    });
  });

  group('metadata leaves', () {
    test('CalledFilter scopes caller and performed slots', () {
      const filter = CalledFilter(
        called: true,
        callerFilter: '  Alice ',
        performedOnly: true,
      );
      expect(
        pred(filter),
        'EXISTS (SELECT 1 FROM program_slots ps '
        'JOIN programs p ON p.id = ps.program_id '
        'WHERE ps.dance_id = dances.id AND p.deleted_at IS NULL '
        'AND (NOT ps.is_alt OR ps.performed_at IS NOT NULL) '
        'AND ps.performed_at IS NOT NULL '
        'AND (p.caller IS NULL OR TRIM(p.caller) = \'\' '
        'OR LOWER(TRIM(p.caller)) = LOWER(TRIM(?))))',
      );
      expect(compiler.compile(filter).binds, ['Alice']);
    });

    test('CalledFilter negates the same existence predicate', () {
      const filter = CalledFilter(called: false);
      expect(
        pred(filter),
        'NOT (EXISTS (SELECT 1 FROM program_slots ps '
        'JOIN programs p ON p.id = ps.program_id '
        'WHERE ps.dance_id = dances.id AND p.deleted_at IS NULL '
        'AND (NOT ps.is_alt OR ps.performed_at IS NOT NULL)))',
      );
      expect(compiler.compile(filter).binds, isEmpty);
    });

    test('CalledFilter preserves pre-order bind order in a boolean tree', () {
      final filter = AndFilter([
        const FormFilter(DanceForm.contra),
        const CalledFilter(called: true, callerFilter: 'Alice'),
        const StatusFilter(DanceStatus.active),
      ]);
      expect(compiler.compile(filter).binds, ['contra', 'Alice', 'active']);
    });

    test('FullText', () {
      final c = compiler.compile(const FullTextFilter('swing'));
      expect(
        pred(const FullTextFilter('swing')),
        '(id IN (SELECT dance_id FROM dance_substring_fts '
        'WHERE dance_substring_fts MATCH ?) '
        'OR id IN (SELECT dance_id FROM dance_substring_fts '
        'WHERE dance_substring_fts MATCH ?) OR $_musicSql)',
      );
      // Canonical bind first, then the raw bind restricted to the verbatim
      // columns (never figures_text).
      expect(c.binds, [
        '"swing"',
        '{title authors sources custom_values hook notes} : ("swing")',
        ..._music('swing'),
      ]);
    });

    test('Author', () {
      // Joined to `choreographers` since schema v25 (#898): soft delete leaves
      // the `dance_authors` rows behind (no FK cascade fires), so without the
      // tombstone predicate this would keep matching a deleted author's dances.
      expect(
        pred(const AuthorFilter('c1')),
        'id IN (SELECT da.dance_id FROM dance_authors da '
        'JOIN choreographers c ON c.id = da.choreographer_id '
        'WHERE da.choreographer_id = ? AND c.deleted_at IS NULL)',
      );
      expect(compiler.compile(const AuthorFilter('c1')).binds, ['c1']);
    });

    test('Source', () {
      expect(
        pred(const SourceFilter('Zesty')),
        'id IN (SELECT ds.dance_id FROM dance_sources ds '
        'JOIN published_sources ps ON ps.id = ds.source_id '
        'WHERE ps.deleted_at IS NULL AND ('
        "ps.title LIKE '%' || ? || '%' ESCAPE '\\' "
        "OR ps.author LIKE '%' || ? || '%' ESCAPE '\\'))",
      );
      // The query is bound once per LIKE clause (title, then author).
      expect(compiler.compile(const SourceFilter('Zesty')).binds, [
        'Zesty',
        'Zesty',
      ]);
    });

    test('Source escapes LIKE metacharacters in the bound value', () {
      // `%`, `_` and `\` in the user's query must survive as literals, not
      // be interpreted as SQL wildcards/escape by the static ESCAPE clause.
      expect(compiler.compile(const SourceFilter('100%')).binds, [
        r'100\%',
        r'100\%',
      ]);
      expect(compiler.compile(const SourceFilter('do_si')).binds, [
        r'do\_si',
        r'do\_si',
      ]);
      expect(compiler.compile(const SourceFilter(r'back\slash')).binds, [
        r'back\\slash',
        r'back\\slash',
      ]);
      // Plain alphanumeric queries are unaffected (regression).
      expect(compiler.compile(const SourceFilter('Zesty')).binds, [
        'Zesty',
        'Zesty',
      ]);
    });

    test('SourceId', () {
      expect(
        pred(const SourceIdFilter('s1')),
        'id IN (SELECT ds.dance_id FROM dance_sources ds '
        'JOIN published_sources ps ON ps.id = ds.source_id '
        'WHERE ds.source_id = ? AND ps.deleted_at IS NULL)',
      );
      expect(compiler.compile(const SourceIdFilter('s1')).binds, ['s1']);
    });

    test('Tunes', () {
      // The guard chain is a `CASE`, not an `AND`: SQLite does not promise
      // `AND` operand order, and `json_each` over malformed text raises.
      expect(
        pred(const TunesFilter('Dmaj')),
        'CASE WHEN NOT json_valid(dances.tunes_json) THEN 0 '
        "WHEN json_type(dances.tunes_json) <> 'array' THEN 0 "
        'WHEN EXISTS (SELECT 1 FROM json_each(dances.tunes_json) j '
        "WHERE j.type <> 'text') THEN 0 "
        'ELSE EXISTS (SELECT 1 FROM json_each(dances.tunes_json) j '
        "WHERE j.value LIKE '%' || ? || '%' ESCAPE '\\') END",
      );
      expect(compiler.compile(const TunesFilter('Dmaj')).binds, ['Dmaj']);
    });

    test('Tunes escapes LIKE metacharacters in the bound value', () {
      expect(compiler.compile(const TunesFilter('100%')).binds, [r'100\%']);
      expect(compiler.compile(const TunesFilter('a_b')).binds, [r'a\_b']);
      expect(compiler.compile(const TunesFilter(r'a\b')).binds, [r'a\\b']);
    });

    test('Tunes leaves under And bind once each, in order', () {
      final c = compiler.compile(
        const AndFilter([TunesFilter('Dmaj'), TunesFilter('6/8')]),
      );
      expect(c.binds, ['Dmaj', '6/8']);
      expect('?'.allMatches(c.sql).length, 2);
    });

    test('Tag', () {
      expect(
        pred(const TagFilter('t1')),
        'id IN (SELECT dt.dance_id FROM dance_tags dt '
        'JOIN tags t ON t.id = dt.tag_id '
        'WHERE dt.tag_id = ? AND t.deleted_at IS NULL)',
      );
    });

    test('Untagged excludes dances with a live tag and binds nothing', () {
      expect(
        pred(const UntaggedFilter()),
        'id NOT IN (SELECT dt.dance_id FROM dance_tags dt '
        'JOIN tags t ON t.id = dt.tag_id '
        'WHERE t.deleted_at IS NULL)',
      );
      expect(compiler.compile(const UntaggedFilter()).binds, isEmpty);
    });

    test('Untagged OR Tag keeps bind order', () {
      final c = compiler.compile(
        const OrFilter([UntaggedFilter(), TagFilter('t1')]),
      );
      expect(c.binds, ['t1']);
    });

    test('Form / Formation / Progression / Status bind enum names', () {
      expect(pred(const FormFilter(DanceForm.ecd)), 'form = ?');
      expect(compiler.compile(const FormFilter(DanceForm.ecd)).binds, ['ecd']);
      expect(
        pred(const FormationFilter(FormationShape.becketCw)),
        'formation_shape = ?',
      );
      expect(
        compiler.compile(const FormationFilter(FormationShape.becketCw)).binds,
        ['becketCw'],
      );
      expect(
        pred(const ProgressionFilter(Progression.double)),
        'progression = ?',
      );
      expect(pred(const StatusFilter(DanceStatus.broken)), 'status = ?');
      expect(compiler.compile(const StatusFilter(DanceStatus.broken)).binds, [
        'broken',
      ]);
    });
  });

  group('level leaves', () {
    test('LevelFilter eq matches only a live configured ID', () {
      expect(
        pred(const LevelFilter(DifficultyLevel.intermediateId)),
        'level_id IN (SELECT id FROM difficulty_levels '
        'WHERE id = ? AND deleted_at IS NULL)',
      );
      expect(
        compiler
            .compile(const LevelFilter(DifficultyLevel.intermediateId))
            .binds,
        [DifficultyLevel.intermediateId],
      );
    });

    test('LevelFilter lte resolves the configured level position', () {
      expect(
        pred(const LevelFilter(DifficultyLevel.intermediateId, LevelOp.lte)),
        'level_id IN (SELECT candidate.id FROM difficulty_levels candidate '
        'CROSS JOIN (SELECT position AS target_position, id AS target_id '
        'FROM difficulty_levels WHERE id = ? AND deleted_at IS NULL) target '
        'WHERE candidate.deleted_at IS NULL AND (candidate.position < '
        'target.target_position OR (candidate.position = '
        'target.target_position AND candidate.id <= target.target_id)))',
      );
      expect(
        compiler
            .compile(
              const LevelFilter(DifficultyLevel.intermediateId, LevelOp.lte),
            )
            .binds,
        [DifficultyLevel.intermediateId],
      );
    });

    test('LevelFilter gte resolves the configured level position', () {
      expect(
        pred(const LevelFilter(DifficultyLevel.advancedId, LevelOp.gte)),
        'level_id IN (SELECT candidate.id FROM difficulty_levels candidate '
        'CROSS JOIN (SELECT position AS target_position, id AS target_id '
        'FROM difficulty_levels WHERE id = ? AND deleted_at IS NULL) target '
        'WHERE candidate.deleted_at IS NULL AND (candidate.position > '
        'target.target_position OR (candidate.position = '
        'target.target_position AND candidate.id >= target.target_id)))',
      );
      expect(
        compiler
            .compile(const LevelFilter(DifficultyLevel.advancedId, LevelOp.gte))
            .binds,
        [DifficultyLevel.advancedId],
      );
    });

    test('MixedLevelFilter matches mixed_level with a 1/0 bind', () {
      expect(pred(const MixedLevelFilter(true)), 'mixed_level = ?');
      expect(compiler.compile(const MixedLevelFilter(true)).binds, [1]);
      expect(compiler.compile(const MixedLevelFilter(false)).binds, [0]);
    });

    test('RatingFilter compiles a minimum-rating floor with the bind', () {
      expect(pred(const RatingFilter(4)), 'rating >= ?');
      expect(compiler.compile(const RatingFilter(4)).binds, [4]);
      // The scale boundaries compile fine.
      expect(compiler.compile(const RatingFilter(1)).binds, [1]);
      expect(compiler.compile(const RatingFilter(5)).binds, [5]);
    });

    test('TempoFilter compiles a range, either end open, and never matches '
        'a NULL tempo (#2969)', () {
      expect(
        pred(const TempoFilter(min: 110, max: 120)),
        'tempo IS NOT NULL AND tempo >= ? AND tempo <= ?',
      );
      expect(compiler.compile(const TempoFilter(min: 110, max: 120)).binds, [
        110,
        120,
      ]);
      expect(
        pred(const TempoFilter(min: 110)),
        'tempo IS NOT NULL AND tempo >= ?',
      );
      expect(compiler.compile(const TempoFilter(min: 110)).binds, [110]);
      expect(
        pred(const TempoFilter(max: 120)),
        'tempo IS NOT NULL AND tempo <= ?',
      );
      expect(compiler.compile(const TempoFilter(max: 120)).binds, [120]);
    });

    test('level leaves compose under And/Or with pre-order binds', () {
      final c = compiler.compile(
        const AndFilter([
          LevelFilter(DifficultyLevel.beginnerId, LevelOp.gte),
          MixedLevelFilter(false),
        ]),
      );
      expect(c.binds, [DifficultyLevel.beginnerId, 0]);
    });
  });

  group('combinators', () {
    test('empty And is TRUE, empty Or is FALSE', () {
      expect(compiler.compile(const AndFilter([])).sql, contains('AND (1)'));
      expect(compiler.compile(const OrFilter([])).sql, contains('AND (0)'));
    });

    test('And joins with AND, Or with OR, Not negates', () {
      expect(
        pred(
          const AndFilter([
            FormFilter(DanceForm.contra),
            StatusFilter(DanceStatus.active),
          ]),
        ),
        '(form = ? AND status = ?)',
      );
      expect(
        pred(
          const OrFilter([
            FormFilter(DanceForm.contra),
            FormFilter(DanceForm.ecd),
          ]),
        ),
        '(form = ? OR form = ?)',
      );
      expect(
        pred(const NotFilter(FormFilter(DanceForm.square))),
        'NOT (form = ?)',
      );
    });

    test('binds are collected pre-order, left-to-right', () {
      final c = compiler.compile(
        const AndFilter([
          FormFilter(DanceForm.contra),
          OrFilter([AuthorFilter('a1'), TagFilter('t1')]),
          StatusFilter(DanceStatus.active),
        ]),
      );
      expect(c.binds, ['contra', 'a1', 't1', 'active']);
    });
  });

  group('custom fields', () {
    CustomFieldDef def(CustomFieldType t, {List<String>? choices}) =>
        CustomFieldDef(
          id: 'fid',
          key: 'k',
          label: 'K',
          type: t,
          choices: choices,
        );

    test('contains', () {
      final f = CustomFieldFilter(
        def(CustomFieldType.text),
        CustomFieldOp.contains,
        'jig',
      );
      expect(
        pred(f),
        "EXISTS (SELECT 1 FROM custom_field_values v "
        "JOIN custom_field_defs d ON d.id = v.field_id "
        "WHERE v.dance_id = dances.id AND v.field_id = ? "
        "AND d.deleted_at IS NULL "
        "AND v.value_text LIKE '%' || ? || '%' ESCAPE '\\')",
      );
      // The definition join binds nothing, so the bind order is unchanged:
      // `field_id` first, then the operator's own values (#1358).
      expect(compiler.compile(f).binds, ['fid', 'jig']);
    });

    test('every custom-field operator filters the tombstoned definition', () {
      // The snapshot above pins one operator's SQL. This pins the *property*
      // for all of them: the parent predicate is emitted by `_customField`,
      // not by any per-operator branch, so no operator can be added that
      // silently omits it (#1358).
      final cases = <CustomFieldFilter>[
        CustomFieldFilter(
          def(CustomFieldType.text),
          CustomFieldOp.contains,
          'j',
        ),
        CustomFieldFilter(def(CustomFieldType.text), CustomFieldOp.equals, 'j'),
        CustomFieldFilter(def(CustomFieldType.number), CustomFieldOp.eq, 1),
        CustomFieldFilter(def(CustomFieldType.number), CustomFieldOp.lt, 1),
        CustomFieldFilter(def(CustomFieldType.number), CustomFieldOp.gt, 1),
        CustomFieldFilter(def(CustomFieldType.number), CustomFieldOp.between, [
          1,
          2,
        ]),
        CustomFieldFilter(
          def(CustomFieldType.boolean),
          CustomFieldOp.is_,
          true,
        ),
        CustomFieldFilter(
          def(CustomFieldType.choice, choices: const ['a', 'b']),
          CustomFieldOp.in_,
          const ['a'],
        ),
      ];
      for (final f in cases) {
        expect(
          pred(f),
          allOf(
            contains('JOIN custom_field_defs d ON d.id = v.field_id'),
            contains('d.deleted_at IS NULL'),
          ),
          reason: 'operator ${f.op.name} must filter the tombstoned definition',
        );
      }
    });

    test('contains escapes LIKE metacharacters in the bound value', () {
      final f = CustomFieldFilter(
        def(CustomFieldType.text),
        CustomFieldOp.contains,
        '50%_off',
      );
      expect(compiler.compile(f).binds, ['fid', r'50\%\_off']);
    });

    test('equals / number ops / between', () {
      expect(
        compiler
            .compile(
              CustomFieldFilter(
                def(CustomFieldType.number),
                CustomFieldOp.between,
                [2, 8],
              ),
            )
            .binds,
        ['fid', 2, 8],
      );
      expect(
        pred(
          CustomFieldFilter(
            def(CustomFieldType.number),
            CustomFieldOp.between,
            [2, 8],
          ),
        ),
        endsWith('AND v.value_num BETWEEN ? AND ?)'),
      );
      expect(
        pred(
          CustomFieldFilter(def(CustomFieldType.number), CustomFieldOp.lt, 4),
        ),
        endsWith('AND v.value_num < ?)'),
      );
    });

    test('boolean is binds 1/0', () {
      expect(
        compiler
            .compile(
              CustomFieldFilter(
                def(CustomFieldType.boolean),
                CustomFieldOp.is_,
                true,
              ),
            )
            .binds,
        ['fid', 1],
      );
      expect(
        compiler
            .compile(
              CustomFieldFilter(
                def(CustomFieldType.boolean),
                CustomFieldOp.is_,
                false,
              ),
            )
            .binds,
        ['fid', 0],
      );
    });

    test('choice in expands placeholders and binds each value', () {
      final f = CustomFieldFilter(
        def(CustomFieldType.choice, choices: ['a', 'b', 'c']),
        CustomFieldOp.in_,
        ['a', 'c'],
      );
      expect(pred(f), endsWith('AND v.value_text IN (?, ?))'));
      expect(compiler.compile(f).binds, ['fid', 'a', 'c']);
    });
  });

  group('structural: FigureFilter', () {
    test('leaf with move only', () {
      expect(
        pred(FigureFilter.leaf('swing')),
        'id IN (SELECT f.dance_id FROM dance_figures f WHERE f.move = ?)',
      );
    });

    test('leaf with params (sorted) and section', () {
      final f = FigureFilter.leaf(
        'swing',
        params: const {'who': 'partners', 'beats': 8},
        section: 'A1',
      );
      expect(
        pred(f),
        'id IN (SELECT f.dance_id FROM dance_figures f WHERE '
        "(f.move = ? "
        "AND json_extract(f.params_json, '\$.beats') = ? "
        "AND json_extract(f.params_json, '\$.who') = ? "
        'AND f.section = ?))',
      );
      // Params emitted in sorted key order: beats before who.
      expect(compiler.compile(f).binds, ['swing', 8, 'partners', 'A1']);
    });

    test('FigureAnd combines clauses on one row', () {
      final f = FigureFilter(
        FigureAnd([FigureLeaf('swing', section: 'B1'), FigureLeaf('balance')]),
      );
      expect(
        pred(f),
        'id IN (SELECT f.dance_id FROM dance_figures f WHERE '
        '((f.move = ? AND f.section = ?) AND f.move = ?))',
      );
      expect(compiler.compile(f).binds, ['swing', 'B1', 'balance']);
    });

    test('FigureOr combines with OR', () {
      final f = FigureFilter(
        FigureOr([FigureLeaf('swing'), FigureLeaf('balance')]),
      );
      expect(pred(f), endsWith('WHERE (f.move = ? OR f.move = ?))'));
    });

    test('top-level FigureNot compiles to NOT IN', () {
      final f = FigureFilter(FigureNot(FigureLeaf('swing')));
      expect(
        pred(f),
        'id NOT IN (SELECT f.dance_id FROM dance_figures f WHERE f.move = ?)',
      );
    });

    test('FigureNot nested inside FigureAnd negates that clause', () {
      final f = FigureFilter(
        FigureAnd([FigureLeaf('swing'), FigureNot(FigureLeaf('balance'))]),
      );
      expect(
        pred(f),
        endsWith('WHERE (f.move = ? AND NOT COALESCE((f.move = ?), 0)))'),
      );
    });
  });

  group('sequence: ThenFilter', () {
    test('self-join on the next group_idx with before/after clauses and bind '
        'order', () {
      final f = ThenFilter(
        FigureLeaf('petronella', section: 'B1'),
        FigureLeaf('swing'),
      );
      expect(
        pred(f),
        'id IN (SELECT a.dance_id FROM dance_figures a '
        'JOIN dance_figures b ON a.dance_id = b.dance_id '
        'AND (a.group_idx <> b.group_idx OR a.idx = b.idx) '
        'AND b.group_idx = COALESCE('
        '(SELECT MIN(m.group_idx) FROM dance_figures m '
        'WHERE m.dance_id = a.dance_id AND m.group_idx > a.group_idx), '
        '(SELECT MIN(m.group_idx) FROM dance_figures m '
        'WHERE m.dance_id = a.dance_id)) '
        'WHERE ((a.move = ? AND a.section = ?)) AND (b.move = ?))',
      );
      expect(compiler.compile(f).binds, ['petronella', 'B1', 'swing']);
    });
  });

  group('worked example (search.md)', () {
    test('binds in emission order', () {
      final f = AndFilter([
        const FormFilter(DanceForm.contra),
        ThenFilter(
          FigureLeaf('petronella', section: 'B1'),
          FigureLeaf('swing'),
        ),
      ]);
      final c = compiler.compile(f);
      expect(c.binds, ['contra', 'petronella', 'B1', 'swing']);
      expect(c.sql, endsWith('ORDER BY title COLLATE NOCASE'));
    });
  });

  group('relevance / bm25', () {
    test('short bare FullText with relevance sort orders by bm25', () {
      final c = compiler.compile(
        const FullTextFilter('re'),
        sort: SearchSort.relevance,
      );
      expect(
        c.sql,
        startsWith(
          'SELECT dance_id FROM (SELECT dance_fts.dance_id AS dance_id, '
          'bm25(dance_fts) AS score FROM dance_fts '
          'JOIN dances ON dances.id = dance_fts.dance_id '
          'WHERE dance_fts MATCH ? AND dances.deleted_at IS NULL '
          'UNION ALL SELECT id, 0 FROM dances WHERE deleted_at IS NULL AND ',
        ),
      );
      expect(c.sql, endsWith('GROUP BY dance_id ORDER BY MIN(score)'));
      expect(c.binds, [
        '("re"* OR {title authors sources custom_values hook notes} : ("re"*))',
        ..._music('re', prefix: true),
      ]);
    });

    test(
      'long bare FullText relevance degrades to the substring result set',
      () {
        final c = compiler.compile(
          const FullTextFilter('reel'),
          sort: SearchSort.relevance,
        );
        expect(c.sql, contains('dance_substring_fts'));
        expect(c.sql, isNot(contains('bm25')));
      },
    );

    test('relevance on a non-bare tree degrades to title order', () {
      final c = compiler.compile(
        const AndFilter([FullTextFilter('reel'), FormFilter(DanceForm.contra)]),
        sort: SearchSort.relevance,
      );
      expect(c.sql, endsWith('ORDER BY title COLLATE NOCASE'));
      expect(c.sql, isNot(contains('bm25')));
    });
  });

  group('sort direction', () {
    const f = FormFilter(DanceForm.contra);

    test('defaultDirection matches each key historical order', () {
      expect(SearchSort.title.defaultDirection, SortDirection.ascending);
      expect(SearchSort.author.defaultDirection, SortDirection.ascending);
      expect(SearchSort.composedOn.defaultDirection, SortDirection.ascending);
      expect(SearchSort.relevance.defaultDirection, SortDirection.ascending);
      expect(
        SearchSort.recentlyAdded.defaultDirection,
        SortDirection.descending,
      );
      expect(
        SearchSort.recentlyEdited.defaultDirection,
        SortDirection.descending,
      );
      expect(SearchSort.rating.defaultDirection, SortDirection.descending);
      expect(SearchSort.lastCalled.defaultDirection, SortDirection.descending);
    });

    test('omitted direction is byte-identical to the historical fragment', () {
      // Ascending-default keys omit the ASC keyword.
      expect(
        compiler.compile(f, sort: SearchSort.title).sql,
        endsWith('ORDER BY title COLLATE NOCASE'),
      );
      expect(
        compiler.compile(f, sort: SearchSort.composedOn).sql,
        endsWith(
          'ORDER BY composed_on IS NULL, composed_on, title COLLATE NOCASE',
        ),
      );
      // Descending-default keys keep their DESC.
      expect(
        compiler.compile(f, sort: SearchSort.recentlyAdded).sql,
        endsWith('ORDER BY created_at DESC, title COLLATE NOCASE'),
      );
      expect(
        compiler.compile(f, sort: SearchSort.rating).sql,
        endsWith('ORDER BY rating IS NULL, rating DESC, title COLLATE NOCASE'),
      );
    });

    test('title flips ASC/DESC', () {
      expect(
        compiler
            .compile(
              f,
              sort: SearchSort.title,
              direction: SortDirection.ascending,
            )
            .sql,
        endsWith('ORDER BY title COLLATE NOCASE'),
      );
      expect(
        compiler
            .compile(
              f,
              sort: SearchSort.title,
              direction: SortDirection.descending,
            )
            .sql,
        endsWith('ORDER BY title COLLATE NOCASE DESC'),
      );
    });

    test('recentlyAdded / recentlyEdited flip to ascending', () {
      expect(
        compiler
            .compile(
              f,
              sort: SearchSort.recentlyAdded,
              direction: SortDirection.ascending,
            )
            .sql,
        endsWith('ORDER BY created_at, title COLLATE NOCASE'),
      );
      expect(
        compiler
            .compile(
              f,
              sort: SearchSort.recentlyEdited,
              direction: SortDirection.ascending,
            )
            .sql,
        endsWith('ORDER BY updated_at, title COLLATE NOCASE'),
      );
    });

    test('composedOn keeps NULLs last + title tiebreak when descending', () {
      expect(
        compiler
            .compile(
              f,
              sort: SearchSort.composedOn,
              direction: SortDirection.descending,
            )
            .sql,
        endsWith(
          'ORDER BY composed_on IS NULL, composed_on DESC, title COLLATE NOCASE',
        ),
      );
    });

    test('rating keeps NULLs last + title tiebreak when ascending', () {
      expect(
        compiler
            .compile(
              f,
              sort: SearchSort.rating,
              direction: SortDirection.ascending,
            )
            .sql,
        endsWith('ORDER BY rating IS NULL, rating, title COLLATE NOCASE'),
      );
    });

    test('author / lastCalled keep the ascending title base in SQL', () {
      // Their requested direction is applied by the Dart post-sort, so the SQL
      // base order stays the stable ascending title order regardless.
      for (final s in [SearchSort.author, SearchSort.lastCalled]) {
        expect(
          compiler.compile(f, sort: s, direction: SortDirection.descending).sql,
          endsWith('ORDER BY title COLLATE NOCASE'),
        );
      }
    });

    test('relevance flips bm25 direction', () {
      expect(
        compiler
            .compile(
              const FullTextFilter('re'),
              sort: SearchSort.relevance,
              direction: SortDirection.descending,
            )
            .sql,
        endsWith('ORDER BY MIN(score) DESC'),
      );
    });
  });

  group('free text is split into words and ANDed (FIND-5)', () {
    const raw = '{title authors sources custom_values hook notes}';

    test('each word is its own canonical-or-raw match, ANDed', () {
      final c = compiler.compile(const FullTextFilter('Kaynor petronella'));
      final word =
          '(id IN (SELECT dance_id FROM dance_substring_fts '
          'WHERE dance_substring_fts MATCH ?) '
          'OR id IN (SELECT dance_id FROM dance_substring_fts '
          'WHERE dance_substring_fts MATCH ?) OR $_musicSql)';
      expect(c.sql, contains('($word AND $word)'));
      expect(c.binds, [
        '"Kaynor"',
        '$raw : ("Kaynor")',
        ..._music('Kaynor'),
        '"petronella"',
        '$raw : ("petronella")',
        ..._music('petronella'),
      ]);
    });

    test('a word of one or two characters uses the prefix index', () {
      final c = compiler.compile(const FullTextFilter('of Kaynor'));
      expect(
        c.sql,
        contains(
          '((id IN (SELECT dance_id FROM dance_fts WHERE dance_fts MATCH ?) '
          'OR id IN (SELECT dance_id FROM dance_fts WHERE dance_fts MATCH ?) '
          'OR (id IN (SELECT id FROM dances',
        ),
      );
      expect(c.binds, [
        '"of"*',
        '$raw : ("of"*)',
        ..._music('of', prefix: true),
        '"Kaynor"',
        '$raw : ("Kaynor")',
        ..._music('Kaynor'),
      ]);
    });

    test('a move name of several words stays one word', () {
      final c = FilterCompiler(
        null,
        null,
        contraTaxonomy,
      ).compile(const FullTextFilter('do si do Kaynor'));
      // The keyword reads as the move's name, and as typed too, for text a
      // caller typed (pre-release audit B-04).
      expect(c.binds, [
        '"dosido"',
        '"do si do"',
        '$raw : ("do si do")',
        ..._music('do si do'),
        '"Kaynor"',
        '$raw : ("Kaynor")',
        ..._music('Kaynor'),
      ]);
    });

    test('a square name that crosses a contra phrase is also read as '
        'contra alone splits it (pre-release audit B-04)', () {
      // "allemande right" is a square call's name; "right left through" is
      // contra's. Contra alone (v0.10.0-beta) read "allemande" and "right
      // left through"; the stretch also matches as that.
      final c = FilterCompiler(null, null, shippedTaxonomies.anyForm).compile(
        const FullTextFilter(
          'allemande right left through',
          scope: FullTextScope.figure,
        ),
      );
      expect(
        c.binds,
        containsAllInOrder(['"allemande"', '"right left through"']),
      );
      final contraOnly = FilterCompiler(null, null, contraTaxonomy).compile(
        const FullTextFilter(
          'allemande right left through',
          scope: FullTextScope.figure,
        ),
      );
      expect(contraOnly.binds, ['"allemande"', '"right left through"']);
    });

    test('a role of several words stays one word', () {
      final dialect = Dialect(
        name: 'Birds',
        roles: const {
          'role1': RoleTerm('lady bird', plural: 'lady birds'),
          'role2': RoleTerm('gent bird', plural: 'gent birds'),
        },
      );
      final c = FilterCompiler(
        dialect,
      ).compile(const FullTextFilter('Lady Birds chain'));
      expect(c.binds, [
        '"role1s"',
        '$raw : ("Lady Birds")',
        ..._music('Lady Birds'),
        '"chain"',
        '$raw : ("chain")',
        ..._music('chain'),
      ]);
    });

    test('the role-token guard applies to each word on its own', () {
      final c = compiler.compile(const FullTextFilter('Kaynor ro'));
      // "Kaynor" has the plain shape; "ro" alone gets the figure re-check.
      expect(c.binds, [
        '"Kaynor"',
        '$raw : ("Kaynor")',
        ..._music('Kaynor'),
        '$raw : ("ro"*)',
        '$raw : ("ro"*)',
        '"ro"*',
        '% ro%',
        ..._music('ro', prefix: true),
      ]);
    });

    test('a role word is decided in the context of the whole query', () {
      // "lead" before "down" is the verb under Leads/Follows, so it is not
      // rewritten to role1 although the words are matched one by one.
      final c = FilterCompiler(
        Dialect.leadsFollows,
      ).compile(const FullTextFilter('lead down', scope: FullTextScope.figure));
      expect(c.binds, ['"lead"', '"down"']);
    });

    test('scoped searches AND their words too', () {
      final c = compiler.compile(
        const FullTextFilter('nice combination', scope: FullTextScope.title),
      );
      // Each word matches the title or one of the other titles.
      expect(
        c.sql,
        contains(
          '((id IN (SELECT dance_id FROM dance_substring_fts '
          'WHERE title MATCH ?) OR $_otherTitlesSql) AND '
          '(id IN (SELECT dance_id FROM dance_substring_fts '
          'WHERE title MATCH ?) OR $_otherTitlesSql))',
        ),
      );
      expect(c.binds, ['"nice"', '%nice%', '"combination"', '%combination%']);
    });

    test('the Author scope also reads the interpreters, folded', () {
      final c = compiler.compile(
        const FullTextFilter('Émile Du', scope: FullTextScope.author),
      );
      const interpreters =
          'id IN (SELECT di.dance_id FROM dance_interpreters di '
          'JOIN choreographers c ON c.id = di.choreographer_id '
          'WHERE c.deleted_at IS NULL ';
      expect(
        c.sql,
        contains(
          '((id IN (SELECT dance_id FROM dance_substring_fts '
          'WHERE authors MATCH ?) OR $interpreters'
          "AND ${_f('c.name')} LIKE ? ESCAPE '\\')) AND "
          '(id IN (SELECT dance_id FROM dance_fts WHERE authors MATCH ?) OR '
          "${interpreters}AND (' ' || replace(replace(replace("
          "${_f('c.name')}, '/', ' '), '-', ' '), '(', ' ')) "
          "LIKE ? ESCAPE '\\')))",
        ),
      );
      // Only the interpreters: a meter or a key is not an author.
      expect(c.sql, isNot(contains('meter')));
      expect(c.binds, ['"Émile"', '%emile%', '"Du"*', '% du%']);
    });
  });

  group("the search bar reads the dialect's move names (FIND-4)", () {
    const raw = '{title authors sources custom_values hook notes}';
    final buzz = Dialect(
      name: 'Buzz',
      moves: const {'swing': 'buzz', 'mad_robin': 'dizzy robin'},
    );

    test('a dialect move name is searched as the stored move name', () {
      final c = FilterCompiler(
        buzz,
        null,
        contraTaxonomy,
      ).compile(const FullTextFilter('buzz'));
      // Canonical side: the taxonomy name the figure text holds, then the
      // same word without the dialect's meaning, ORed, so "buzz" still finds
      // what it found before (FIND-4 adds); raw side: the word as typed.
      expect(c.binds, [
        '"swing"',
        '"buzz"',
        '$raw : ("buzz")',
        ..._music('buzz'),
      ]);
    });

    test('a dialect move name of several words is one word; a role word '
        'inside it is a role only in the as-typed form', () {
      final c = FilterCompiler(buzz, null, contraTaxonomy).compile(
        const FullTextFilter('dizzy robin Kaynor', scope: FullTextScope.figure),
      );
      expect(c.binds, ['"mad robin"', '"dizzy role2"', '"Kaynor"']);
    });

    test('the Figure scope maps it too', () {
      final c = FilterCompiler(
        buzz,
        null,
        contraTaxonomy,
      ).compile(const FullTextFilter('buzz', scope: FullTextScope.figure));
      expect(c.binds, ['"swing"', '"buzz"']);
    });

    test("a saved dialect's move name (enrichment) is read too", () {
      final c =
          FilterCompiler(
            null,
            SearchEnrichment(
              moveSynonyms: const {'gypsy dance': 'shoulder_round'},
            ),
            contraTaxonomy,
          ).compile(
            const FullTextFilter('gypsy dance', scope: FullTextScope.figure),
          );
      // The last form is the words as typed (pre-release audit B-04).
      expect(c.binds, [
        '"shoulder round"',
        '"shoulder round dance"',
        '"gypsy dance"',
      ]);
    });

    test('without a taxonomy the word is searched as typed', () {
      final c = FilterCompiler(
        buzz,
      ).compile(const FullTextFilter('buzz', scope: FullTextScope.figure));
      expect(c.binds, ['"buzz"']);
    });
  });

  group('dialect canonicalization at the compiler boundary', () {
    test('FullText role terms are canonicalized', () {
      final c = FilterCompiler(
        Dialect.larksRobins,
      ).compile(const FullTextFilter('robins allemande'));
      // Each word is canonicalized on its own (FIND-5): the role word becomes
      // its token on the canonical side and stays as typed on the raw side.
      expect(c.binds, [
        '"role2s"',
        '{title authors sources custom_values hook notes} : ("robins")',
        ..._music('robins'),
        '"allemande"',
        '{title authors sources custom_values hook notes} : ("allemande")',
        ..._music('allemande'),
      ]);
    });

    test('role-valued figure params are canonicalized', () {
      final c = FilterCompiler(
        Dialect.larksRobins,
      ).compile(FigureFilter.leaf('swing', params: const {'who': 'larks'}));
      expect(c.binds, ['swing', 'role1s']);
    });

    test('non-role param values pass through verbatim', () {
      final c = FilterCompiler(
        Dialect.larksRobins,
      ).compile(FigureFilter.leaf('swing', params: const {'who': 'partners'}));
      expect(c.binds, ['swing', 'partners']);
    });

    test('a figure of your own is matched by its id as given (#1023)', () {
      // An id is not text: one that happens to read as a role word is not
      // canonicalized to a role token.
      final c = FilterCompiler(Dialect.larksRobins).compile(
        FigureFilter.leaf(
          customMove,
          params: const {userFigureRefKey: 'larks'},
        ),
      );
      expect(c.binds, [customMove, 'larks']);
      expect(
        c.sql,
        contains("json_extract(f.params_json, '\$.userFigure') = ?"),
      );
    });

    test('a dialect key naming a figure of your own is not a move (#1023)', () {
      // Its wording must not map a query's move to `userFigure:<id>`, which
      // no index row has.
      final dialect = Dialect(
        name: 'Mine',
        moves: {userFigureKeyFor('fig-1'): 'swing'},
      );
      final c = FilterCompiler(dialect).compile(FigureFilter.leaf('swing'));
      expect(c.binds, ['swing']);
    });
  });
  group('a dialect name equal to a built-in move id (FIND-4)', () {
    final clash = Dialect(name: 'Clash', moves: const {'swing': 'chain'});

    test('the built-in id searches its own move', () {
      for (final compiler in [
        FilterCompiler(clash, null, contraTaxonomy),
        // A saved, inactive dialect feeds the same reverse map.
        FilterCompiler(
          null,
          SearchEnrichment.fromDialects([clash]),
          contraTaxonomy,
        ),
      ]) {
        expect(compiler.compile(FigureFilter.leaf('chain')).binds, ['chain']);
        expect(compiler.compile(FigureFilter.leaf('swing')).binds, ['swing']);
      }
    });

    test('a dialect-only name still maps to its move', () {
      final buzz = Dialect(name: 'Buzz', moves: const {'swing': 'buzz'});
      expect(
        FilterCompiler(
          buzz,
          null,
          contraTaxonomy,
        ).compile(FigureFilter.leaf('Buzz')).binds,
        ['swing'],
      );
    });
  });
}
