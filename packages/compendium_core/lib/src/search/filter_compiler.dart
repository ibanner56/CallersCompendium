import '../dialect/canonicalize.dart';
import '../dialect/dialect.dart';
import '../dialect/role_canonicalizer.dart';
import '../dialect/substitution.dart';
import '../model/enums.dart';
import '../model/figure.dart' show customMoveId;
import '../taxonomy/alias_pins.dart';
import '../taxonomy/param_types.dart' show ParamKind;
import '../taxonomy/unset_flag.dart';
import '../taxonomy/taxonomy.dart';
import '../taxonomy/taxonomy_registry.dart' show danceFormMovePrefixes;
import '../taxonomy/user_figure_use.dart';
import 'ecd_set_filter.dart';
import 'filter.dart';
import 'fts_query.dart';
import 'search_enrichment.dart';
import 'search_fold.dart';
import 'search_sort.dart';
import '../storage/calling_history_scope.dart';

/// A compiled search: one parameterized SQL statement plus its ordered bind
/// list. Binds are emitted in pre-order, left-to-right, so bind index always
/// matches the `?` order in [sql].
class CompiledFilter {
  const CompiledFilter(this.sql, this.binds);

  final String sql;
  final List<Object?> binds;
}

/// Escapes SQLite `LIKE` metacharacters (`\`, `%`, `_`) in [term] so it can be
/// embedded in a `'%' || ? || '%'` substring-match pattern and treated as a
/// **literal**, not a wildcard. Every call site pairs this with a static
/// `ESCAPE '\'` clause on the same `LIKE`.
///
/// The backslash is escaped first — otherwise the backslashes just added for
/// `%`/`_` would themselves be re-escaped. Implemented as three linear
/// `replaceAll` calls on literal strings (no regex), so this is ReDoS-safe
/// and runs in O(n).
String escapeLikePattern(String term) =>
    term.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');

/// The `dance_fts` / `dance_substring_fts` columns that hold text exactly as
/// the caller typed it, so a raw (non-canonicalised) query can match them.
/// `figures_text` is deliberately absent: it is stored canonicalised, so a raw
/// role word would never match it (the canonical branch covers it).
const _rawTextColumns = 'title authors sources custom_values hook notes';

/// FTS5 `MATCH` expression restricting [query] to [_rawTextColumns]. The query
/// is parenthesised so the column filter covers every term of a multi-term
/// query, not only the first.
String _rawColumnsMatch(String query) => '{$_rawTextColumns} : ($query)';

/// Whether a phrase that a name or keyword of the move [id] covers is kept
/// whole even where the search reads a phrase word by word: a contra move's
/// (an ID with no form prefix). v0.10.0-beta searched with contra's taxonomy
/// alone, so it read every other phrase word by word; a phrase only an
/// English or square move names is read that way too, as well as whole
/// ([FilterCompiler._searchWords]). Contra's own names and keywords, those
/// added since included, stay one phrase (the audit lead's call on
/// pre-release audit B-04).
bool _contraKeepsWhole(String id) =>
    id != customMoveId &&
    !danceFormMovePrefixes.values.any((prefix) => id.startsWith(prefix));

/// Matches the names and keywords of [taxonomy]'s moves and aliases that
/// [_contraKeepsWhole] admits, as [moveKeywordSpans] matches all of them, or
/// `null` when it admits none. Built once per taxonomy.
Substitutor? _contraKeepsWholeMatcher(Taxonomy taxonomy) {
  final cached = _keptWholeMatchers[taxonomy];
  if (cached != null) return cached.matcher;
  final keywords = <String, String>{};
  void add(String id, String name, List<String> searchKeywords) {
    if (!_contraKeepsWhole(id)) return;
    for (final word in [name, ...searchKeywords]) {
      if (word.isNotEmpty) keywords[word.toLowerCase()] = id;
    }
  }

  for (final move in taxonomy.moves.values) {
    add(move.id, move.displayName, move.searchKeywords);
  }
  for (final alias in taxonomy.aliases.values) {
    add(alias.id, alias.displayName, alias.searchKeywords);
  }
  final matcher = keywords.isEmpty
      ? null
      : Substitutor(keywords, caseInsensitive: true);
  _keptWholeMatchers[taxonomy] = (matcher: matcher);
  return matcher;
}

final _keptWholeMatchers = Expando<({Substitutor? matcher})>(
  'contraKeepsWhole',
);

/// One word of a free-text query, as typed and in canonical form
/// (`FilterCompiler._searchWords`). `alternates` are the other canonical
/// forms it also matches, each different from `canonical` and from each
/// other: without the dialect's move names, and with no move name or keyword
/// rewritten at all (the words as typed, with only their role words made
/// tokens).
typedef _WordForms = ({String raw, String canonical, List<String> alternates});

/// One term of a free-text query, which [FilterCompiler._compileFullText]
/// ANDs with the others: its `whole` words, which must all match, **or** its
/// `apart` words, which must all match. `apart` is the same stretch of the
/// query split with only contra's names and keywords kept whole
/// ([_contraKeepsWhole]), as v0.10.0-beta split it, set only where an
/// English or square move's name or keyword made the split differ; it is
/// empty otherwise, and `whole` is then one word.
typedef _SearchTerm = ({List<_WordForms> whole, List<_WordForms> apart});

/// A run of whitespace, where a free-text query splits into words.
final _whitespace = RegExp(r'\s+');

/// A letter or digit: what the token-prefix index (`unicode61`) keeps.
final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// The canonical role tokens stored in `figures_text` (`dialect.dart`), which a
/// caller never types and must not find by accident.
const _internalRoleTokens = ['role1', 'role2', 'role1s', 'role2s'];

/// Whether any term of [canonicalText] is a *fragment* of an internal role
/// token — `ro`, `rol`, `ole`, `role` — rather than a whole token (a role word
/// canonicalises to a whole one, and that must still find figures). While a
/// caller types "Rolling Off a Log" or "Roodman" such a fragment would
/// otherwise match the `role1s` in nearly every dance's figure text.
///
/// [prefix] selects the matching the index will apply to the term: the
/// prefix index (queries of one or two characters) only reaches a token's
/// start, the trigram index reaches anywhere inside it.
///
/// Such a query still searches `figures_text`, but only after the role tokens
/// are removed from it ([_figureMatchWithoutRoleTokens]), so `rol` finds
/// "roll away" and not every dance that has a `role1s`.
bool _hasInternalRoleTokenFragment(
  String canonicalText, {
  required bool prefix,
}) {
  for (final term in canonicalText.toLowerCase().split(RegExp(r'\s+'))) {
    if (term.isEmpty || _internalRoleTokens.contains(term)) continue;
    for (final token in _internalRoleTokens) {
      if (prefix ? token.startsWith(term) : token.contains(term)) return true;
    }
  }
  return false;
}

/// `figures_text` with every internal role token removed (longest first, so
/// `role1s` goes before `role1`).
const _figuresTextWithoutRoleTokens =
    "replace(replace(replace(replace(figures_text, 'role1s', ''), "
    "'role2s', ''), 'role1', ''), 'role2', '')";

/// The `LIKE` pattern (with `ESCAPE '\'`) that re-checks [text] against
/// [_figuresTextWithoutRoleTokens] after an FTS match that a role token alone
/// could have satisfied. A [prefix] query must start a word; the SQL pairs it
/// with a leading space on the column. Otherwise it may sit anywhere.
String _figureLikePattern(String text, {required bool prefix}) {
  final escaped = escapeLikePattern(text.trim().toLowerCase());
  return prefix ? '% $escaped%' : '%$escaped%';
}

/// The characters after which [_wordStarts] starts a word.
final _wordSeparators = RegExp(r'[/(-]');

/// [column] with a space before it and before each word inside it, where a
/// word starts after a space, `/`, `-` or `(` ([_wordSeparators]), so a
/// `LIKE '% x%'` pattern matches the start of any word. Close to the
/// token-prefix index, which splits on every punctuation mark.
String _wordStarts(String column) =>
    "(' ' || replace(replace(replace($column, '/', ' '), '-', ' '), "
    "'(', ' '))";

/// The `figures_text` condition that matches an FTS query (bound first) and still
/// holds with the role tokens removed (pattern bound second).
String _figureMatchWithoutRoleTokens(String table, {required bool prefix}) =>
    'id IN (SELECT dance_id FROM $table WHERE figures_text MATCH ? '
    "AND (${prefix ? "' ' || " : ''}$_figuresTextWithoutRoleTokens) "
    "LIKE ? ESCAPE '\\')";

/// The conditions, after `p.deleted_at IS NULL`, that select the slots a
/// [CalledFilter] counts, over the `program_slots` alias `ps` joined to the
/// `programs` alias `p`: the alternate rule, [CalledFilter.performedOnly],
/// [CalledFilter.requireEventDate], the caller, then the venue, recency and
/// current-program scopes. Each starts with ` AND `. Appends their binds to
/// [binds] in the same order. [CalledFilter.called] is the caller's to apply.
///
/// [FilterCompiler] compiles a [CalledFilter] with it, and suggestions read
/// each dance's latest call at a venue with it
/// (`ProgramRepository.latestCallByDance`, #2343), so "called here" means one
/// thing in both.
String calledSlotConditionsSql(CalledFilter filter, List<Object?> binds) {
  final CalledFilter(
    :callerFilter,
    :performedOnly,
    :requireEventDate,
    :tracking,
    :venue,
    :since,
    :currentProgramId,
  ) = filter;
  final caller = normalizeCallingHistoryCaller(callerFilter);
  if (caller != null) binds.add(caller);
  final performed = performedOnly ? ' AND ps.performed_at IS NOT NULL' : '';
  final eventDate = requireEventDate
      ? ' ${callingHistoryEventDateClause(requireEventDate: true, programTable: 'p').trimRight()}'
      : '';
  final callerClause = caller == null
      ? ''
      : ' ${callingHistoryCallerClause(caller, callerColumn: 'p.caller').trimRight()}';
  // The scopes narrow the slots the rules above select, so a negated
  // scope is "no counted slot at V", never "a slot not at V". They
  // follow the caller clause in the SQL, so their binds follow its bind.
  final scopes = StringBuffer();
  if (venue != null) {
    if (venue.venueId case final venueId?) {
      scopes.write(' AND p.venue_id = ?');
      binds.add(venueId);
    } else {
      scopes.write(
        ' AND p.venue_id IS NULL'
        ' AND $callingHistoryVenueKeySqlFunction(p.venue) = ?',
      );
      binds.add(venue.typedVenue);
    }
  }
  if (since != null) {
    scopes.write(
      ' AND ${callingHistoryRecencyDateSql(slotTable: 'ps', programTable: 'p', requireEventDate: tracking.recencyRequireEventDate, requirePerformed: tracking.recencyRequirePerformed)} >= ?',
    );
    binds.add(_calledSince(since));
  }
  if (currentProgramId != null) {
    scopes.write(' AND p.id <> ?');
    binds.add(currentProgramId);
  }
  return ' ${callingHistoryAlternateClause(slotTable: 'ps').trimRight()}'
      '$performed$eventDate$callerClause'
      '$scopes';
}

/// Checks a [CalledFilter.since] cutoff and returns it as its bind.
///
/// The cutoff must be a calendar date stored the way an event date is,
/// UTC midnight, so a dated program compares `event_date >= cutoff`
/// exactly. A local or mid-day value would shift the boundary by the
/// device's offset, so it is rejected in every build, as an out-of-range
/// [RatingFilter] is.
DateTime _calledSince(DateTime since) {
  if (!since.isUtc ||
      since != DateTime.utc(since.year, since.month, since.day)) {
    throw ArgumentError.value(
      since,
      'CalledFilter.since',
      'must be a UTC calendar date, DateTime.utc(y, m, d)',
    );
  }
  return since;
}

/// Compiles a [DanceFilter] tree into a single parameterized `SELECT id FROM
/// dances …` (`docs/design/search.md` "SQL compilation").
///
/// Injection-safe by construction: every user value is a bind variable; only
/// an allow-list of column names, operators and JSON key paths is ever
/// interpolated (JSON keys are validated at [FigureLeaf] construction).
///
/// Dialect canonicalization happens at this boundary, once, before any bind is
/// produced: full-text queries and role-valued figure params are run through
/// [canonicalizeText], and move names are mapped back through the active
/// dialect's move substitutions (except a built-in move id, which binds as
/// given: see [_canonicalizeMove]) — mirroring how data was canonicalized on the
/// way in, so a dialect user's query matches the canonical tokens stored in
/// the derived indexes.
///
/// An optional [SearchEnrichment] adds always-on, dialect-agnostic reverse
/// synonyms drawn from the union of every saved dialect, so search resolves a
/// term configured in any saved dialect — not just the active one — exactly as
/// the built-in legacy synonyms already do. The active dialect (and legacy
/// synonyms) always win where they overlap the enrichment.
class FilterCompiler {
  FilterCompiler([
    Dialect? dialect,
    SearchEnrichment? enrichment,
    this.taxonomy,
  ]) : dialect = dialect ?? Dialect.canonical,
       enrichment = enrichment ?? SearchEnrichment.empty {
    // Reverse the dialect's move substitutions (display → canonical id),
    // skipping templated (`%S`) substitutions which aren't reversible by a
    // plain word match. Conservative: unknown/unmapped moves pass through.
    // The enrichment's union move synonyms are layered underneath, so the
    // active dialect's own move substitutions win where they overlap. A key
    // naming a figure of your own ([isUserFigureKey]) is not a move, so its
    // wording never maps a query back to it.
    final reverse = <String, String>{};
    reverse.addAll(this.enrichment.moveSynonyms);
    for (final entry in this.dialect.moves.entries) {
      if (isUserFigureKey(entry.key)) continue;
      final display = entry.value;
      if (display.contains('%S')) continue;
      reverse[display.toLowerCase()] = entry.key;
    }
    _moveReverse = reverse;
  }

  final Dialect dialect;
  final SearchEnrichment enrichment;
  final Taxonomy? taxonomy;
  late final Map<String, String> _moveReverse;

  /// The dialect's move names (and the enrichment's) as the search bar reads
  /// them (FIND-4): each [_moveReverse] key → the taxonomy display name of the
  /// move it names, which is how `figures_text` stores that move. `null`
  /// without a [taxonomy] (no display names to map to) or when no key names a
  /// move it knows; a key whose id it does not know is left out, so that word
  /// is searched as typed.
  late final Substitutor? _dialectMoveNames = () {
    final t = taxonomy;
    if (t == null) return null;
    final names = <String, String>{
      for (final e in _moveReverse.entries)
        e.key:
            ?(t.moves[e.value]?.displayName ?? t.aliases[e.value]?.displayName),
    };
    return names.isEmpty ? null : Substitutor(names, caseInsensitive: true);
  }();

  /// Compiles [filter] with the given [sort] (default [SearchSort.title]) and
  /// [direction]. When [direction] is omitted it resolves to the sort key's
  /// [SearchSortDirectionX.defaultDirection], so a caller that only passes a
  /// [sort] gets exactly the historical ordering.
  CompiledFilter compile(
    DanceFilter filter, {
    SearchSort sort = SearchSort.title,
    SortDirection? direction,
  }) {
    final dir = direction ?? sort.defaultDirection;
    // Relevance is only meaningful for a bare full-text search; it needs a
    // dedicated shape that can `ORDER BY bm25(dance_fts)`.
    if (sort == SearchSort.relevance &&
        filter is FullTextFilter &&
        filter.scope == FullTextScope.omni &&
        ftsQueryScalarLength(filter.query) <= 2) {
      return _compileRelevance(filter, dir);
    }

    final binds = <Object?>[];
    final pred = _dance(filter, binds);
    final sql =
        'SELECT id FROM dances '
        'WHERE deleted_at IS NULL AND ($pred) '
        'ORDER BY ${_orderBy(sort, dir)}';
    return CompiledFilter(sql, binds);
  }

  /// Compiles [filter] restricted to the dances [ids] (#2340): which of the
  /// dances a program holds match a saved search. Unlike [compile], a dance
  /// in Recently deleted is included: it is still in the program. The
  /// predicate is [compile]'s own, so a rule and Collection agree on what a
  /// saved search means. Unordered; [ids] must not be empty.
  CompiledFilter compileAmong(DanceFilter filter, List<String> ids) {
    if (ids.isEmpty) throw ArgumentError.value(ids, 'ids', 'must not be empty');
    final binds = <Object?>[...ids];
    final pred = _dance(filter, binds);
    final placeholders = List.filled(ids.length, '?').join(', ');
    return CompiledFilter(
      'SELECT id FROM dances WHERE id IN ($placeholders) AND ($pred)',
      binds,
    );
  }

  CompiledFilter _compileRelevance(FullTextFilter filter, SortDirection dir) {
    final canonicalText = canonicalizeText(
      filter.query,
      dialect,
      extraRoleSynonyms: enrichment.roleSynonyms,
    );
    final canonicalQuery = toFtsPrefixMatchQuery(canonicalText);
    final rawTextQuery = toFtsPrefixMatchQuery(filter.query);
    final fragment = _hasInternalRoleTokenFragment(canonicalText, prefix: true);
    final query =
        '(${fragment ? _rawColumnsMatch(canonicalQuery) : canonicalQuery} '
        'OR ${_rawColumnsMatch(rawTextQuery)})';
    // bm25 returns lower (more negative) for better matches, so ascending
    // (the default) is best-match-first; descending flips to worst-match-first.
    // Each branch scores its own rows and a dance found by several keeps its
    // best (lowest) score, so the direction orders by that.
    final direction = dir == SortDirection.descending ? ' DESC' : '';
    final binds = <Object?>[query];
    final branches = [
      'SELECT dance_fts.dance_id AS dance_id, bm25(dance_fts) AS score '
          'FROM dance_fts JOIN dances ON dances.id = dance_fts.dance_id '
          'WHERE dance_fts MATCH ? AND dances.deleted_at IS NULL',
    ];
    if (fragment) {
      // The figure text arrives as a second, role-token-free branch.
      binds
        ..add(canonicalQuery)
        ..add(_figureLikePattern(canonicalText, prefix: true));
      branches.add(
        'SELECT dance_fts.dance_id, bm25(dance_fts) FROM dance_fts '
        'JOIN dances ON dances.id = dance_fts.dance_id '
        'WHERE figures_text MATCH ? AND dances.deleted_at IS NULL '
        "AND (' ' || $_figuresTextWithoutRoleTokens) LIKE ? ESCAPE '\\'",
      );
    }
    // The meter, key, Barnes reference, other titles and interpreters are
    // not in the text index ([_musicAndInterpreterMatch]); a dance found only by them has no bm25
    // score and takes 0, the worst a score can be (bm25 is never above 0):
    // last in the default direction, first when it is flipped.
    branches.add(
      'SELECT id, 0 FROM dances WHERE deleted_at IS NULL AND '
      '${_musicAndInterpreterMatch(filter.query.trim(), true, binds)}',
    );
    final sql =
        'SELECT dance_id FROM (${branches.join(' UNION ALL ')}) '
        'GROUP BY dance_id ORDER BY MIN(score)$direction';
    return CompiledFilter(sql, binds);
  }

  /// SQL `ORDER BY` fragment for a [SearchSort] in [direction]. [SearchSort.author]
  /// and [SearchSort.lastCalled] are applied in Dart after the id fetch, so they
  /// use the stable ascending [title] base ordering here (their requested
  /// direction is applied by the Dart post-sort); [relevance] on a non-bare tree
  /// likewise degrades to that base.
  ///
  /// [direction] flips only the *primary* comparison. The `IS NULL` guards keep
  /// NULL/absent values sorting **last** in both directions, and the trailing
  /// `title COLLATE NOCASE` stays the ascending tiebreak on every key that has
  /// a primary column (the timestamp keys too: timestamps are stored at
  /// one-second precision, so an import batch shares one instant). Ascending
  /// omits the `ASC` keyword so the default fragments are byte-identical to
  /// before.
  static String _orderBy(SearchSort sort, SortDirection direction) {
    final d = direction == SortDirection.descending ? ' DESC' : '';
    return switch (sort) {
      SearchSort.recentlyAdded => 'created_at$d, title COLLATE NOCASE',
      SearchSort.recentlyEdited => 'updated_at$d, title COLLATE NOCASE',
      // Canonical PartialDate strings sort lexicographically == chronologically.
      // NULLs (no composed date) sort last; ties break by title.
      SearchSort.composedOn =>
        'composed_on IS NULL, composed_on$d, title COLLATE NOCASE',
      // Highest rating first (default); the explicit `rating IS NULL` guard
      // forces unrated (NULL) rows last regardless of direction.
      SearchSort.rating => 'rating IS NULL, rating$d, title COLLATE NOCASE',
      SearchSort.title => 'title COLLATE NOCASE$d',
      SearchSort.author ||
      SearchSort.lastCalled ||
      SearchSort.relevance => 'title COLLATE NOCASE',
    };
  }

  /// An [EcdSetFilter] over the set as the app reads it ([ecdSetSqlFunction]).
  ///
  /// A `CASE`, so the function runs only for English dances; a field the dance
  /// does not state is NULL, which `COALESCE` makes no match, so the filter can
  /// be negated.
  String _ecdSet(EcdSetFilter filter, List<Object?> binds) {
    const set =
        '$ecdSetSqlFunction(formation_shape, formation_improper, '
        'formation_detail, formation_fields_json)';
    String oneOf(String field, Iterable<Object> values) {
      binds.addAll(values);
      final marks = List.filled(values.length, '?').join(', ');
      return "json_extract($set, '\$.$field') IN ($marks)";
    }

    final improper = <String>[];
    final clauses = [
      if (filter.sizes.isNotEmpty)
        oneOf('setSize', [for (final s in filter.sizes) s.wireValue]),
      if (filter.units.isNotEmpty)
        oneOf('unit', [for (final u in filter.units) u.name]),
      if (filter.minorSets.isNotEmpty)
        oneOf('minorSet', [for (final m in filter.minorSets) m.wireName]),
      if (filter.beckets.isNotEmpty)
        oneOf('becket', [for (final b in filter.beckets) b.name]),
    ];
    if (filter.improperCouples.isNotEmpty) {
      binds.addAll(filter.improperCouples);
      final marks = List.filled(filter.improperCouples.length, '?').join(', ');
      improper.add(
        "EXISTS (SELECT 1 FROM json_each($set, '\$.improperCouples') c "
        'WHERE c.value IN ($marks))',
      );
    }
    if (filter.improperUnstated) {
      improper.add("json_extract($set, '\$.improperUnstated') IS 1");
    }
    if (improper.isNotEmpty) clauses.add('(${improper.join(' OR ')})');
    // Defensive, as for [TempoFilter]: a filter that asks nothing is a bug.
    if (clauses.isEmpty) throw ArgumentError('EcdSetFilter needs a value');
    return "CASE WHEN form = '${DanceForm.ecd.name}' "
        'THEN COALESCE(${clauses.join(' AND ')}, 0) ELSE 0 END';
  }

  // ---- DanceFilter -> predicate over the current `dances` row ----

  String _dance(DanceFilter filter, List<Object?> binds) {
    switch (filter) {
      case AndFilter(:final children):
        if (children.isEmpty) return '1';
        return '(${children.map((c) => _dance(c, binds)).join(' AND ')})';
      case OrFilter(:final children):
        if (children.isEmpty) return '0';
        return '(${children.map((c) => _dance(c, binds)).join(' OR ')})';
      case NotFilter(:final child):
        return 'NOT (${_dance(child, binds)})';
      case FullTextFilter(:final query, :final scope):
        return _compileFullText(scope, query, binds);
      case AuthorFilter(:final choreographerId):
        // Joined to `choreographers` since schema v25 (#898) so a tombstoned
        // author matches nothing: soft delete leaves the `dance_authors` rows
        // in place (no FK cascade fires), so the bare subquery would keep
        // returning dances for an author the user deleted.
        binds.add(choreographerId);
        return 'id IN (SELECT da.dance_id FROM dance_authors da '
            'JOIN choreographers c ON c.id = da.choreographer_id '
            'WHERE da.choreographer_id = ? AND c.deleted_at IS NULL)';
      case SourceFilter(:final query):
        // Substring match on the cited source's title OR author. `author` is
        // nullable — a NULL yields NULL (not-true) under LIKE, so the OR still
        // matches on title alone. Field-scoped counterpart to the bare
        // full-text search over the `dance_fts.sources` column.
        final escaped = escapeLikePattern(query);
        binds.add(escaped);
        binds.add(escaped);
        return 'id IN (SELECT ds.dance_id FROM dance_sources ds '
            'JOIN published_sources ps ON ps.id = ds.source_id '
            'WHERE ps.deleted_at IS NULL AND ('
            "ps.title LIKE '%' || ? || '%' ESCAPE '\\' "
            "OR ps.author LIKE '%' || ? || '%' ESCAPE '\\'))";
      case SourceIdFilter(:final sourceId):
        // Identity match on the cited source's id — the exact analog of
        // AuthorFilter's dance_authors subquery, including its v25 tombstone
        // join.
        binds.add(sourceId);
        return 'id IN (SELECT ds.dance_id FROM dance_sources ds '
            'JOIN published_sources ps ON ps.id = ds.source_id '
            'WHERE ds.source_id = ? AND ps.deleted_at IS NULL)';
      case TunesFilter(:final query):
        // `dances.tunes_json` is free-form stored text: it can be malformed,
        // or valid JSON that is not a list of strings (#1347). Dart loads such
        // a row as `UnreadableTunes`; here it must match nothing and, above
        // all, must not abort the whole query — `json_each` over malformed
        // text raises "malformed JSON" for every dance in the result set.
        //
        // A `CASE`, not an `AND` chain: SQLite is free to evaluate the operands
        // of `AND` in any order, so `json_valid(..) AND EXISTS(json_each(..))`
        // gives no guarantee the guard runs first. `CASE` evaluates its
        // branches in order. The checks mirror `_tunesSourceFor`: parseable,
        // a list, and every element a string. (`json_valid` is the strict
        // RFC 8259 check, so JSON5 that `json_each` would accept is refused,
        // as Dart's `jsonDecode` refuses it.)
        binds.add(escapeLikePattern(query));
        return 'CASE '
            'WHEN NOT json_valid(dances.tunes_json) THEN 0 '
            "WHEN json_type(dances.tunes_json) <> 'array' THEN 0 "
            'WHEN EXISTS (SELECT 1 FROM json_each(dances.tunes_json) j '
            "WHERE j.type <> 'text') THEN 0 "
            'ELSE EXISTS (SELECT 1 FROM json_each(dances.tunes_json) j '
            "WHERE j.value LIKE '%' || ? || '%' ESCAPE '\\') END";
      case MeterFilter(:final meter):
        return _musicValueMatch('meter', meter, binds);
      case MusicalKeyFilter(:final musicalKey):
        return _musicValueMatch('musical_key', musicalKey, binds);
      case TempoFilter(:final min, :final max):
        // Defensive, as for [RatingFilter]: the assert is stripped in release.
        if (min == null && max == null) {
          throw ArgumentError('TempoFilter needs a bound');
        }
        // A NULL tempo (not stated) satisfies neither comparison, so a dance
        // without one never matches. Bounds the wrong way round match nothing
        // rather than being swapped: the filter says what it was given.
        final clauses = ['tempo IS NOT NULL'];
        if (min != null) {
          binds.add(min);
          clauses.add('tempo >= ?');
        }
        if (max != null) {
          binds.add(max);
          clauses.add('tempo <= ?');
        }
        return clauses.join(' AND ');
      case TagFilter(:final tagId):
        // Joined to `tags` since schema v25 (#898). Tags have no referential
        // guard, so this is the one of these three where a tombstone with live
        // join rows is reachable by ordinary use rather than only defensively.
        binds.add(tagId);
        return 'id IN (SELECT dt.dance_id FROM dance_tags dt '
            'JOIN tags t ON t.id = dt.tag_id '
            'WHERE dt.tag_id = ? AND t.deleted_at IS NULL)';
      case UntaggedFilter():
        // The `tags` join with `deleted_at IS NULL` is load-bearing, not
        // decoration: a tag tombstone leaves its `dance_tags` rows in place, so
        // a bare `NOT IN (SELECT dance_id FROM dance_tags)` would call a dance
        // whose only tag was deleted *tagged* while its card shows no tag.
        // `NOT IN` is NULL-safe: `dance_tags.dance_id` is NOT NULL (primary key).
        return 'id NOT IN (SELECT dt.dance_id FROM dance_tags dt '
            'JOIN tags t ON t.id = dt.tag_id '
            'WHERE t.deleted_at IS NULL)';
      case FormFilter(:final form):
        binds.add(form.name);
        return 'form = ?';
      case FormationFilter(:final shape):
        binds.add(shape.name);
        return 'formation_shape = ?';
      case EcdSetFilter():
        return _ecdSet(filter, binds);
      case ProgressionFilter(:final progression):
        binds.add(progression.name);
        return 'progression = ?';
      case StatusFilter(:final status):
        binds.add(status.name);
        return 'status = ?';
      case LevelFilter(:final difficultyLevelId, :final op):
        return _level(difficultyLevelId, op, binds);
      case MixedLevelFilter(:final mixed):
        binds.add(mixed ? 1 : 0);
        return 'mixed_level = ?';
      case MixerFilter(:final mixer):
        binds.add(mixer ? 1 : 0);
        return 'mixer = ?';
      case CalledFilter(:final called):
        final exists =
            'EXISTS (SELECT 1 FROM program_slots ps '
            'JOIN programs p ON p.id = ps.program_id '
            'WHERE ps.dance_id = dances.id AND p.deleted_at IS NULL'
            '${calledSlotConditionsSql(filter, binds)})';
        return called ? exists : 'NOT ($exists)';
      case RatingFilter(:final minimum):
        // Defensive: construction already asserts this, but never trust the
        // tree at compile time (asserts are stripped in release) — throw
        // loudly in all builds for an out-of-range floor.
        if (minimum < 1 || minimum > 5) {
          throw ArgumentError.value(
            minimum,
            'RatingFilter.minimum',
            'must be 1..5',
          );
        }

        // `rating >= ?`: NULL (unrated) never satisfies the comparison, so
        // unrated dances are excluded — an unspecified rating is not a point
        // on the scale (mirrors the LevelFilter ordered-op NULL guard).
        binds.add(minimum);
        return 'rating >= ?';
      case CustomFieldFilter():
        return _customField(filter, binds);
      case FigureFilter(:final query):
        return _figureIn(query, binds);
      case ThenFilter(:final before, :final after):
        return _then(before, after, binds);
    }
  }

  /// A free-text search (FIND-5): the query is split into words and every
  /// word must match, each in any field, so "Kaynor petronella" finds a
  /// Kaynor dance with a petronella in it. A term of several words — a role
  /// ("Lady Birds"), a move ("do si do") or a dialect's move name — is one
  /// word, so its spaces still have to match; one kept whole only by an
  /// English or square move's name or keyword also matches word by word
  /// ([_compileSearchTerm]).
  /// Each word picks its own index
  /// (one or two characters: the token-prefix `dance_fts`; more: the trigram
  /// `dance_substring_fts`) and its own canonical-or-raw match
  /// ([_compileFullTextWord]).
  String _compileFullText(
    FullTextScope scope,
    String rawQuery,
    List<Object?> binds,
  ) {
    final words = _searchWords(rawQuery);
    // Nothing to search for (no words, or only short punctuation): one empty
    // word, which matches nothing.
    if (words.isEmpty) {
      return _compileFullTextWord(scope, '', const [''], binds);
    }
    final predicates = [
      for (final term in words) _compileSearchTerm(scope, term, binds),
    ];
    return predicates.length == 1
        ? predicates.single
        : '(${predicates.join(' AND ')})';
  }

  /// Splits [query] into the terms [_compileFullText] ANDs ([_SearchTerm]),
  /// each word as typed (`raw`) and as the canonical text the figures are
  /// stored in (`canonical`).
  ///
  /// Everything that rewrites the query is decided on the **whole** query
  /// before it is split, so a word is never read out of its context:
  /// - a role term, by [analyzeRoleTerms] ("lead down" keeps its verb, "mad
  ///   robin" its move);
  /// - a dialect's move name ([_dialectMoveNames]), which wins over a role
  ///   word inside it;
  /// - a taxonomy move name or keyword ([moveKeywordSpans]).
  ///
  /// Any of those that spans whitespace is kept as one word. A stretch where an
  /// English or square move's name or keyword decides the split differently
  /// from contra's names and keywords alone ([_contraKeepsWhole]) is also
  /// split as contra's alone split it, and the two splits are one term. The
  /// canonical
  /// form then applies the role tokens and dialect move names that fall in the
  /// word, followed by [canonicalizeMoveSearchText], as the whole query used
  /// to. The word also keeps two alternate forms ([_compileWordForms]): one
  /// without the dialect's move names, and one with only its role words made
  /// tokens and no move name or keyword rewritten, since text a caller typed
  /// is stored as written (pre-release audit B-04).
  List<_SearchTerm> _searchWords(String query) {
    final text = query.trim();
    if (text.isEmpty) return const [];
    final roles = analyzeRoleTerms(
      text,
      dialect,
      extraRoleSynonyms: enrichment.roleSynonyms,
    );
    final dialectMoves = [
      for (final m
          in _dialectMoveNames?.matches(text) ??
              const <({String text, int start})>[])
        (start: m.start, end: m.start + m.text.length),
    ];
    final t = taxonomy;
    final kept = List.filled(text.length, false);
    void keep(int start, int end) => kept.fillRange(start, end, true);
    for (final r in roles) {
      keep(r.start, r.end);
    }
    for (final m in dialectMoves) {
      keep(m.start, m.end);
    }
    // The ranges kept whole by everything but a name or keyword of a form
    // other than contra ([_contraKeepsWhole]): how v0.10.0-beta, which
    // searched with contra's taxonomy alone, split the query.
    final keptApart = List.of(kept);
    if (t != null) {
      for (final m in moveKeywordSpans(text, t)) {
        keep(m.start, m.start + m.text.length);
      }
      for (final m
          in _contraKeepsWholeMatcher(t)?.matches(text) ??
              const <({String text, int start})>[]) {
        keptApart.fillRange(m.start, m.start + m.text.length, true);
      }
    }

    bool inDialectMove(int start, int end) =>
        dialectMoves.any((m) => start < m.end && m.start < end);

    String canonical(
      int start,
      int end, {
      bool dialectNames = true,
      bool moveNames = true,
    }) {
      final out = StringBuffer();
      var i = start;
      while (i < end) {
        final move = dialectNames
            ? dialectMoves.where((m) => m.start == i).firstOrNull
            : null;
        if (move != null) {
          out.write(
            _dialectMoveNames!.apply(text.substring(move.start, move.end)),
          );
          i = move.end;
          continue;
        }
        // A role with no token (a case-folded match `RoleCanonicalizer` does
        // not rewrite either) stays as typed.
        final role = roles
            .where(
              (r) =>
                  r.start == i &&
                  r.kind == RoleSpanKind.role &&
                  r.canonical != null &&
                  !(dialectNames && inDialectMove(r.start, r.end)),
            )
            .firstOrNull;
        if (role != null) {
          out.write(role.canonical);
          i = role.end;
          continue;
        }
        out.write(text[i]);
        i++;
      }
      final roleCanonical = out.toString();
      final moveCanonical = t == null || !moveNames
          ? roleCanonical
          : canonicalizeMoveSearchText(roleCanonical, t);
      // Stored figure text is single-spaced, so a kept term is too.
      return moveCanonical.replaceAll(_whitespace, ' ');
    }

    // The ranges of the words of the query split at the whitespace [whole]
    // does not keep. A word of one or two characters with no letter or digit
    // ("&", "-") has no token for the prefix index, so it would match no row
    // and empty the whole AND; it constrains nothing, so it is dropped.
    List<({int start, int end})> split(List<bool> whole) {
      final out = <({int start, int end})>[];
      int? wordStart;
      for (var i = 0; i <= text.length; i++) {
        final breaks =
            i == text.length || (!whole[i] && _whitespace.hasMatch(text[i]));
        if (!breaks) {
          wordStart ??= i;
        } else if (wordStart != null) {
          final raw = text.substring(wordStart, i);
          if (ftsQueryScalarLength(raw) > 2 || _letterOrDigit.hasMatch(raw)) {
            out.add((start: wordStart, end: i));
          }
          wordStart = null;
        }
      }
      return out;
    }

    _WordForms forms(({int start, int end}) word) {
      final (:start, :end) = word;
      final mapped = canonical(start, end);
      final alternates = <String>{
        canonical(start, end, dialectNames: false),
        canonical(start, end, dialectNames: false, moveNames: false),
      }..remove(mapped);
      return (
        raw: text.substring(start, end),
        canonical: mapped,
        alternates: alternates.toList(),
      );
    }

    // The two splits grouped into the shortest stretches that both end at
    // the same place, so a phrase of the one that crosses a word of the
    // other is in one term with it.
    final wholeWords = split(kept);
    final apartWords = split(keptApart);
    final words = <_SearchTerm>[];
    var w = 0;
    var a = 0;
    while (w < wholeWords.length || a < apartWords.length) {
      final wholeStart = w;
      final apartStart = a;
      var end = -1;
      do {
        if (w < wholeWords.length && (end < 0 || wholeWords[w].start < end)) {
          if (wholeWords[w].end > end) end = wholeWords[w].end;
          w++;
        } else if (a < apartWords.length &&
            (end < 0 || apartWords[a].start < end)) {
          if (apartWords[a].end > end) end = apartWords[a].end;
          a++;
        } else {
          break;
        }
      } while (true);
      final whole = wholeWords.sublist(wholeStart, w);
      final apart = apartWords.sublist(apartStart, a);
      final same =
          whole.length == apart.length &&
          [
            for (var k = 0; k < whole.length; k++) whole[k] == apart[k],
          ].every((e) => e);
      words.add((
        whole: [for (final word in whole) forms(word)],
        apart: same ? const [] : [for (final word in apart) forms(word)],
      ));
    }
    return words;
  }

  /// A [word] matches its canonical form **or** any of its alternate forms
  /// ([_WordForms]):
  /// - without the dialect's move names, so a dialect that calls the balance
  ///   the ring "balance" still finds a plain balance by "balance" (FIND-4
  ///   adds the dialect's meaning; it takes none away);
  /// - with no move name or keyword rewritten, so "docey doe" finds a typed
  ///   line "Docey doe your corner" as well as a structured do si do, and
  ///   "balance in the ring" finds a square's balance in the ring though
  ///   "ring" is a keyword of the circle (pre-release audit B-04, B-03). A
  ///   keyword adds the move's meaning; it takes none of the words away.
  ///
  /// Title and Author read only the typed word, so they compile it once.
  String _compileWordForms(
    FullTextScope scope,
    _WordForms word,
    List<Object?> binds,
  ) => _compileFullTextWord(scope, word.raw, [
    word.canonical,
    ...word.alternates,
  ], binds);

  /// A [term] matches when its `whole` words all match **or** its `apart`
  /// words all match ([_SearchTerm]). A phrase kept whole only by an English
  /// or square move's name or keyword ("turn by the hand", "hand turn") is
  /// read word by word too, as v0.10.0-beta read it, so "turn by the hand"
  /// still finds a line typed "Turn by the right hand"; a contra move's name
  /// or keyword ("do si do", "cast off") stays one word (the audit lead's
  /// call on pre-release audit B-04).
  String _compileSearchTerm(
    FullTextScope scope,
    _SearchTerm term,
    List<Object?> binds,
  ) {
    String all(List<_WordForms> words) {
      final each = [for (final w in words) _compileWordForms(scope, w, binds)];
      return each.length == 1 ? each.single : '(${each.join(' AND ')})';
    }

    // A term always has a whole word: every word of the apart split shares
    // its characters with one. Should one not, the term is its apart words.
    if (term.whole.isEmpty) return all(term.apart);
    final whole = all(term.whole);
    if (term.apart.isEmpty) return whole;
    return '($whole OR ${all(term.apart)})';
  }

  /// One word of a free-text search ([_compileFullText]): [raw] as typed and
  /// [canonicalForms] the canonical forms it may take (the first is its
  /// canonical form; see [_compileWordForms] for the others), any of which
  /// matches.
  ///
  /// In All fields the word matches a canonical form in any column **or** its
  /// typed form in the verbatim columns ([_rawTextColumns]), so a title such as
  /// "Hey Man", an author such as "Robin Hayden" or a note containing "ladies"
  /// cannot be rewritten away by the role synonym map, while "Robin Hayden
  /// swing" still finds Robin Hayden's dance with a swing in it.
  /// `figures_text` is matched by the canonical forms only (it is stored
  /// canonicalised). The word's own length picks the index, so a long word
  /// stays a literal substring rather than falling back to unicode61 token
  /// semantics.
  String _compileFullTextWord(
    FullTextScope scope,
    String raw,
    List<String> canonicalForms,
    List<Object?> binds,
  ) {
    final isPrefix = ftsQueryScalarLength(raw) <= 2;
    final table = isPrefix ? 'dance_fts' : 'dance_substring_fts';
    final queryBuilder = isPrefix
        ? toFtsPrefixMatchQuery
        : toFtsSubstringMatchQuery;
    final rawTextQuery = queryBuilder(raw);

    String columnMatch(String column, String query) {
      binds.add(query);
      return 'id IN (SELECT dance_id FROM $table WHERE $column MATCH ?)';
    }

    String any(List<String> branches) =>
        branches.length == 1 ? branches.single : '(${branches.join(' OR ')})';

    switch (scope) {
      case FullTextScope.title:
        // A dance's other titles count as its title here.
        final title = columnMatch('title', rawTextQuery);
        return '($title OR ${_alternateTitleMatch(raw, isPrefix, binds)})';
      case FullTextScope.author:
        // The people who interpreted the dance count as its authors here.
        final authors = columnMatch('authors', rawTextQuery);
        return '($authors OR ${_interpreterMatch(raw, isPrefix, binds)})';
      case FullTextScope.figure:
        return any([
          for (final form in canonicalForms)
            columnMatch('figures_text', queryBuilder(form)),
        ]);
      case FullTextScope.omni:
        // Each branch adds its binds as it is built, in the order the SQL
        // reads them: every form's column match, the typed word in the
        // verbatim columns, the forms' role-token-free figure matches, then
        // the meter, key and interpreters.
        final columns = <String>[];
        final fragments = <String>[];
        for (final form in canonicalForms) {
          final canonicalQuery = queryBuilder(form);
          if (!_hasInternalRoleTokenFragment(form, prefix: isPrefix)) {
            binds.add(canonicalQuery);
            columns.add(
              'id IN (SELECT dance_id FROM $table WHERE $table MATCH ?)',
            );
          } else {
            // The form is only a fragment of an internal role token (see
            // [_hasInternalRoleTokenFragment]), so `figures_text` is matched
            // only where the form still holds with the role tokens removed.
            binds.add(_rawColumnsMatch(canonicalQuery));
            columns.add(
              'id IN (SELECT dance_id FROM $table WHERE $table MATCH ?)',
            );
            fragments.add(form);
          }
        }
        binds.add(_rawColumnsMatch(rawTextQuery));
        final rawMatch =
            'id IN (SELECT dance_id FROM $table WHERE $table MATCH ?)';
        final figures = <String>[];
        for (final form in fragments) {
          binds
            ..add(queryBuilder(form))
            ..add(_figureLikePattern(form, prefix: isPrefix));
          figures.add(_figureMatchWithoutRoleTokens(table, prefix: isPrefix));
        }
        final music = _musicAndInterpreterMatch(raw, isPrefix, binds);
        return '(${[...columns, rawMatch, ...figures, music].join(' OR ')})';
    }
  }

  /// One word of an All fields search ([raw], as typed) against the dance's
  /// meter, its key, its Barnes reference, its other titles
  /// ([_alternateTitleMatch]) and the names of the people who interpreted it,
  /// in a dance of any form (ADR-006 §9.2, F3: "meter and key MUST be
  /// searchable"). These are read from the dance's own row and its live
  /// interpreters, not from the text index, so they need no index rebuild and
  /// follow a rename at once.
  ///
  /// A word of one or two characters ([prefix]) must start a word of the
  /// value, where a word starts after a space, `/`, `-` or `(` ([_wordStarts];
  /// "D" finds "D minor", "8" and "3/" find "6/8" and "3/2", "in" does not
  /// find "D minor"), close to what the token-prefix index does; a longer word
  /// may sit anywhere in it. Both sides are folded by [searchFoldSqlFunction]
  /// (lowercased, accents removed, typographic punctuation made ASCII), so
  /// "emile" finds "Émile" and "Émile" finds "Emile", as the text index's
  /// `remove_diacritics` does, and "O’Hara" finds "O'Hara".
  String _musicAndInterpreterMatch(
    String raw,
    bool prefix,
    List<Object?> binds,
  ) {
    final pattern = _foldedLikePattern(raw, prefix);
    // A word with no letter or digit (or no word at all) would make a
    // pattern that matches every value; it names no meter, key or person.
    if (pattern == null) return '0';
    String value(String column) => _foldedValue(column, prefix);
    binds
      ..add(pattern)
      ..add(pattern)
      ..add(pattern);
    // Two `id IN` subqueries, like the text-index branches beside them, so
    // SQLite evaluates each once per word and probes its result, rather than
    // testing every dance against each branch. Measured with
    // `benchmark/search_benchmark.dart` (20,000 dances, none with a meter),
    // a bare search took
    // 0.47 ms before this match, 5.7 ms with the branches tested per row and
    // 2.5 ms in this shape.
    return "(id IN (SELECT id FROM dances WHERE (meter <> '' OR "
        "musical_key <> '' OR barnes_reference <> '') "
        "AND (${value('meter')} LIKE ? ESCAPE '\\' "
        "OR ${value('musical_key')} LIKE ? ESCAPE '\\' "
        "OR ${value('barnes_reference')} LIKE ? ESCAPE '\\')) "
        'OR ${_alternateTitleMatch(raw, prefix, binds)} '
        'OR ${_interpreterMatch(raw, prefix, binds)})';
  }

  /// One word of a search ([raw], as typed) against a dance's other titles
  /// (`Dance.alternateTitles`), matched as [_musicAndInterpreterMatch] matches
  /// a meter. The column holds one title per line; each line break is read as
  /// a space, so a short word can start the second title as it can the first.
  /// The Title scope and All fields both read it. Like the meter, the titles
  /// are read from the dance's own row rather than the text index, so no
  /// index rebuild is needed.
  String _alternateTitleMatch(String raw, bool prefix, List<Object?> binds) {
    final pattern = _foldedLikePattern(raw, prefix);
    if (pattern == null) return '0';
    binds.add(pattern);
    return "id IN (SELECT id FROM dances WHERE alternate_titles <> '' "
        "AND ${_foldedValue("replace(alternate_titles, char(10), ' ')", prefix)} "
        "LIKE ? ESCAPE '\\')";
  }

  /// One word of a search ([raw], as typed) against the names of the people
  /// who interpreted a dance, matched as [_musicAndInterpreterMatch] matches
  /// a meter. All fields and the Author scope both read it, so an Author
  /// search finds a dance by the person who interpreted it as well as by the
  /// person who wrote it.
  String _interpreterMatch(String raw, bool prefix, List<Object?> binds) {
    final pattern = _foldedLikePattern(raw, prefix);
    if (pattern == null) return '0';
    binds.add(pattern);
    // Joined to `choreographers` with `deleted_at IS NULL`, as the author
    // leaf is, so a deleted interpreter matches nothing.
    return 'id IN (SELECT di.dance_id FROM dance_interpreters di '
        'JOIN choreographers c ON c.id = di.choreographer_id '
        'WHERE c.deleted_at IS NULL '
        "AND ${_foldedValue('c.name', prefix)} LIKE ? ESCAPE '\\')";
  }

  /// The `LIKE` pattern for one typed word against a folded value
  /// ([_foldedValue]), or `null` when the word has no letter or digit.
  ///
  /// The word is folded the way the value is ([foldForSearch]). A short word
  /// ([prefix]) has the same separators made spaces as the value it must
  /// start a word of, then trimmed, so "/8" starts a word as "8" does.
  static String? _foldedLikePattern(String raw, bool prefix) {
    if (!_letterOrDigit.hasMatch(raw)) return null;
    final word = foldForSearch(raw.trim());
    return prefix
        ? '% ${escapeLikePattern(word.replaceAll(_wordSeparators, ' ').trim())}%'
        : '%${escapeLikePattern(word)}%';
  }

  /// [column] folded by [_folded], with its word starts marked
  /// ([_wordStarts]) when [prefix].
  static String _foldedValue(String column, bool prefix) {
    final folded = '(${_folded(column)})';
    return prefix ? _wordStarts(folded) : folded;
  }

  /// [column] folded as [foldForSearch] folds it, for a `LIKE`.
  ///
  /// An ASCII value (as many bytes as characters) is left as stored: `LIKE`
  /// already ignores ASCII case, and the pattern is folded. Only any other
  /// value calls [searchFoldSqlFunction], a Dart callback per row: called for
  /// every row, it took an All fields search over 20,000 dances that all have
  /// a meter from 8.9 ms to 36 ms (`benchmark/search_benchmark.dart`).
  static String _folded(String column) =>
      'CASE WHEN ${_isAscii(column)} THEN $column '
      'ELSE $searchFoldSqlFunction($column) END';

  /// Whether [column] holds only ASCII: as many bytes as characters.
  static String _isAscii(String column) =>
      'length($column) = length(CAST($column AS BLOB))';

  /// A whole-value match of [column] (the meter or the key) against [value],
  /// with both sides trimmed and folded ([searchFoldSqlFunction]). A blank
  /// value matches nothing: it is not a meter or key the filter offers.
  static String _musicValueMatch(
    String column,
    String value,
    List<Object?> binds,
  ) {
    final folded = foldForSearch(value.trim());
    if (folded.isEmpty) return '0';
    binds.add(folded);
    // `=` is case-sensitive, so an ASCII value is lowered here, and trimmed
    // of the ASCII whitespace Dart's `trim` removes (tab to carriage return,
    // and space), as the Meter and Key facets trim what they offer.
    return "($column <> '' AND (CASE WHEN ${_isAscii(column)} "
        'THEN lower(trim($column, char(9, 10, 11, 12, 13, 32))) '
        'ELSE $searchFoldSqlFunction($column) END) = ?)';
  }

  String _customField(CustomFieldFilter f, List<Object?> binds) {
    binds.add(f.fieldId);
    final legal = customFieldOpsByType[f.fieldType] ?? const {};
    if (!legal.contains(f.op)) {
      // Defensive: construction already rejects this, but never trust the
      // tree at compile time.
      throw ArgumentError(
        'operator ${f.op.name} is not valid for a ${f.fieldType.name} field',
      );
    }
    final opPred = _customFieldOp(f, binds);
    // Joined to `custom_field_defs` (#1358) so a tombstoned definition matches
    // nothing, exactly as the author, source, tag and level leaves above
    // already do. Soft-deleting a definition fires no FK cascade, so its
    // `custom_field_values` rows survive and the bare subquery kept returning
    // dances for a field the user deleted — while hydration
    // (`DanceRepository._customFieldsForMany`) inner-joins the definition and
    // hides those same values, so search and the record disagreed.
    //
    // Deliberately a JOIN rather than a second EXISTS: the shape
    // `tools/ci/check_sync_invariants.py` ratchets is "every join through a
    // soft-deletable parent carries `deleted_at IS NULL`", and a subquery with
    // no join is invisible to it. The join binds nothing, so the bind order
    // (`field_id`, then the operator's values) is unchanged.
    return 'EXISTS (SELECT 1 FROM custom_field_values v '
        'JOIN custom_field_defs d ON d.id = v.field_id '
        'WHERE v.dance_id = dances.id AND v.field_id = ? '
        'AND d.deleted_at IS NULL AND $opPred)';
  }

  String _customFieldOp(CustomFieldFilter f, List<Object?> binds) {
    switch (f.op) {
      case CustomFieldOp.contains:
        binds.add(escapeLikePattern(f.value as String));
        return "v.value_text LIKE '%' || ? || '%' ESCAPE '\\'";
      case CustomFieldOp.equals:
        binds.add(f.value);
        return 'v.value_text = ?';
      case CustomFieldOp.eq:
        binds.add(f.value);
        return 'v.value_num = ?';
      case CustomFieldOp.lt:
        binds.add(f.value);
        return 'v.value_num < ?';
      case CustomFieldOp.gt:
        binds.add(f.value);
        return 'v.value_num > ?';
      case CustomFieldOp.between:
        final range = f.value as List;
        binds.add(range[0]);
        binds.add(range[1]);
        return 'v.value_num BETWEEN ? AND ?';
      case CustomFieldOp.is_:
        if (f.fieldType == CustomFieldType.boolean) {
          binds.add((f.value as bool) ? 1 : 0);
          return 'v.value_num = ?';
        }
        binds.add(f.value);
        return 'v.value_text = ?';
      case CustomFieldOp.in_:
        final values = f.value as List;
        binds.addAll(values);
        final placeholders = List.filled(values.length, '?').join(', ');
        return 'v.value_text IN ($placeholders)';
    }
  }

  /// Compiles a [LevelFilter] against the configured difficulty vocabulary.
  ///
  /// Ordered comparisons resolve the requested level's current position in a
  /// scalar subquery. This keeps the query parameterized while making a user
  /// reorder effective immediately, with no dance-row rewrite.
  String _level(String difficultyLevelId, LevelOp op, List<Object?> binds) {
    switch (op) {
      case LevelOp.eq:
        binds.add(difficultyLevelId);
        return 'level_id IN (SELECT id FROM difficulty_levels '
            'WHERE id = ? AND deleted_at IS NULL)';
      case LevelOp.lte:
      case LevelOp.gte:
        final positionCmp = op == LevelOp.lte ? '<' : '>';
        final idCmp = op == LevelOp.lte ? '<=' : '>=';
        binds.add(difficultyLevelId);
        return 'level_id IN (SELECT candidate.id FROM difficulty_levels '
            'candidate CROSS JOIN (SELECT position AS target_position, '
            'id AS target_id FROM difficulty_levels '
            'WHERE id = ? AND deleted_at IS NULL) target '
            'WHERE candidate.deleted_at IS NULL AND (candidate.position '
            '$positionCmp target.target_position OR (candidate.position = '
            'target.target_position AND candidate.id $idCmp target.target_id)))';
    }
  }

  // ---- Structural predicates ----

  /// A dance-level structural predicate over `dance_figures`, compiled as an
  /// `id IN (SELECT dance_id FROM dance_figures …)` subquery.
  ///
  /// It is not a correlated `EXISTS` (`docs/design/search.md`): driving
  /// *from* `dance_figures` lets SQLite use
  /// the `dance_figures_move_section` index on `move (, section)`, whereas a
  /// correlated `EXISTS` under a full `dances` scan cannot. A top-level
  /// [FigureNot] flips to `NOT IN` ("the dance has no figure matching");
  /// `dance_id` is `NOT NULL`, so `NOT IN` is safe from the NULL pitfall.
  String _figureIn(FigureQuery query, List<Object?> binds) {
    final negate = query is FigureNot;
    final body = negate ? query.child : query;
    final clause = _figureClause(body, 'f', binds);
    final subquery = 'SELECT f.dance_id FROM dance_figures f WHERE $clause';
    return negate ? 'id NOT IN ($subquery)' : 'id IN ($subquery)';
  }

  String _then(FigureQuery before, FigureQuery after, List<Object?> binds) {
    final a = _figureClause(before, 'a', binds);
    final b = _figureClause(after, 'b', binds);
    // `after` must IMMEDIATELY follow `before`, as in ContraDB's `then`
    // (`SearchMatch#abuts?`: `(last + 1) % nfigures == other.first`): the next
    // figure after `before`, and the first figure again after the last one, so
    // a dance that opens and closes with an allemande matches
    // `Then(allemande, allemande)`.
    //
    // Correlate on `group_idx`, not `idx` (#748). A `meanwhile` container is
    // flattened into one `dance_figures` row per concurrent side (#590), and
    // the `{dance_id, idx}` PK forces those sides onto consecutive `idx`
    // values, so `idx` would treat two *simultaneous* sides as adjacent.
    // `group_idx` is shared by all rows flattened from one top-level figure,
    // except that a top-level `sequence` gives each child its own (see
    // `_insertDerivedRows`). "The next figure" is therefore the next group that
    // exists after `a`'s (the smallest larger `group_idx`, else the smallest
    // overall: the wrap), not `group_idx + 1`, so a gap in the numbering could
    // never hide a pair.
    //
    // A row is paired with a row of a DIFFERENT group, so two concurrent
    // sides of one container, which share a group, are never read as
    // one-after-the-other. The one exception is the dance ContraDB reads as
    // a single figure: with exactly one group, `abuts?` pairs that figure
    // with itself (`(0 + 1) % 1 == 0`), so a row may pair with ITSELF there
    // (`a.idx = b.idx`). Two different rows of that group still do not pair.
    // No separate count of groups is needed: `b` is forced to the next group
    // after `a`'s, which is `a`'s own only when the dance has one group, so
    // `a.idx = b.idx` can hold only there.
    return 'id IN (SELECT a.dance_id FROM dance_figures a '
        'JOIN dance_figures b ON a.dance_id = b.dance_id '
        'AND (a.group_idx <> b.group_idx OR a.idx = b.idx) '
        'AND b.group_idx = COALESCE('
        '(SELECT MIN(m.group_idx) FROM dance_figures m '
        'WHERE m.dance_id = a.dance_id AND m.group_idx > a.group_idx), '
        '(SELECT MIN(m.group_idx) FROM dance_figures m '
        'WHERE m.dance_id = a.dance_id)) '
        'WHERE ($a) AND ($b))';
  }

  /// Compiles a [FigureQuery] to a boolean clause over the columns of the
  /// `dance_figures` row aliased [alias].
  String _figureClause(FigureQuery query, String alias, List<Object?> binds) {
    switch (query) {
      case FigureLeaf():
        return _figureLeaf(query, alias, binds);
      case FigureAnd(:final children):
        if (children.isEmpty) return '1';
        return '(${children.map((c) => _figureClause(c, alias, binds)).join(' AND ')})';
      case FigureOr(:final children):
        if (children.isEmpty) return '0';
        return '(${children.map((c) => _figureClause(c, alias, binds)).join(' OR ')})';
      case FigureNot(:final child):
        // COALESCE the child to 0 (false) before negating, so a NULL child
        // (e.g. `json_extract` of an absent key) negates to TRUE rather than
        // NULL under SQL three-valued logic — "this figure does not match".
        return 'NOT COALESCE((${_figureClause(child, alias, binds)}), 0)';
    }
  }

  static final RegExp _paramKeyPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  /// A leaf for a move matches the rows stored under it, and also those
  /// stored under each alias of it its params name ([aliasesNamedByParams]):
  /// `balance` in a ring matches a stored `balance_the_ring` (taxonomy v41,
  /// #2809's follow-ups). On an alias's row a pinned key the leaf names reads
  /// as the pin when the row leaves it out, as a listed alias's row does.
  String _figureLeaf(FigureLeaf leaf, String alias, List<Object?> binds) {
    final move = _canonicalizeMove(leaf.move);
    final t = taxonomy;
    final clauses = [
      _figureLeafFor(move, leaf.params, leaf, alias, binds),
      if (t != null)
        for (final a in aliasesNamedByParams(t, move, leaf.params))
          _figureLeafFor(
            a.id,
            leaf.params,
            leaf,
            alias,
            binds,
            pinned: a.pinnedParams,
          ),
    ];
    return clauses.length == 1 ? clauses.single : '(${clauses.join(' OR ')})';
  }

  String _figureLeafFor(
    String move,
    Map<String, Object?> params,
    FigureLeaf leaf,
    String alias,
    List<Object?> binds, {
    Map<String, Object?> pinned = const {},
  }) {
    final parts = <String>['$alias.move = ?'];
    binds.add(move);
    // Deterministic param order so emitted SQL and binds are stable.
    final keys = params.keys.toList()..sort();
    for (final key in keys) {
      // Defensive: keys are validated at [FigureLeaf] construction, but never
      // trust the tree — only well-formed identifiers may be interpolated.
      if (!_paramKeyPattern.hasMatch(key)) {
        throw ArgumentError.value(key, 'params key', 'illegal JSON path key');
      }
      final extract = "json_extract($alias.params_json, '\$.$key')";
      // On an alias's row a pinned key is usually left out, meaning the pin
      // (`balance_the_ring` stores none of its three); one the row states
      // must still agree with the leaf.
      final absent = pinned.containsKey(key)
          ? _paramBind(key, pinned[key])
          : _flagDefault(move, key);
      if (absent == null) {
        parts.add('$extract = ?');
      } else {
        // A figure that leaves a flag out means its default, and the index
        // stores only what a figure states, so an absent flag reads as the
        // default (#2736: `roll_away.halfSashay` defaults to true).
        parts.add('COALESCE($extract, ?) = ?');
        binds.add(absent);
      }
      binds.add(_paramBind(key, params[key]));
    }
    if (leaf.section != null) {
      parts.add('$alias.section = ?');
      binds.add(leaf.section);
    }
    return parts.length == 1 ? parts.first : '(${parts.join(' AND ')})';
  }

  /// What a figure of [move] means by leaving the flag [key] out
  /// ([unsetFlagReading]), bound as `json_extract` reads a bool (1/0); null
  /// when [key] is not a [ParamKind.flag] of [move] or there is no taxonomy.
  ///
  /// Only flags: a flag left out reads as one fixed value, whereas a figure
  /// can mean something else by leaving another kind of param out (a chain's
  /// hand follows its `who`, and `beats` is derived from other params), so a
  /// stored row without the key is matched only for a flag.
  int? _flagDefault(String move, String key) {
    final t = taxonomy;
    if (t == null) return null;
    final value = unsetFlagReading(t, _canonicalizeMove(move), key);
    if (value == null) return null;
    return value ? 1 : 0;
  }

  /// Canonicalizes a move name via the active dialect's (reversed) move
  /// substitutions. Unknown/unmapped names pass through unchanged.
  ///
  /// A built-in move's id names that move and is never mapped: the type-aheads
  /// store ids, and a dialect may call another move by a built-in id's word
  /// (`{swing: 'chain'}`). Mapping the id would make picking the built-in chain
  /// search swings, and leave chain itself unsearchable under that dialect.
  String _canonicalizeMove(String move) {
    // An alias's id is a built-in id too (`long_lines`, a move until taxonomy
    // v39, and every other alias the type-aheads offer).
    final t = taxonomy;
    if (t != null &&
        (t.moves.containsKey(move) || t.aliases.containsKey(move))) {
      return move;
    }
    return _moveReverse[move.toLowerCase()] ?? move;
  }

  /// Prepares a figure-param value for binding against `json_extract`'s
  /// natural typing. Role-valued strings are canonicalized; booleans compare
  /// against `json_extract`'s 1/0. The id of a figure of your own
  /// ([userFigureRefKey]) is bound as given: it is an id, not text, and
  /// canonicalizing it could turn a role word inside it into a token.
  Object? _paramBind(String key, Object? value) {
    if (key == userFigureRefKey) return value;
    if (value is String) {
      return canonicalizeText(
        value,
        dialect,
        extraRoleSynonyms: enrichment.roleSynonyms,
      );
    }
    if (value is bool) return value ? 1 : 0;
    return value;
  }
}
