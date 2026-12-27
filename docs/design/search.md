# Design: Search

*Roadmap item 3.2 · v0.1 (2026-07-11). Fills what was the "future search design in
Phase 3" placeholder in [storage.md](storage.md) "Search execution", which now
links here. Search
lives in the core package as a composable filter tree that compiles to a single
SQL query over the derived indexes; the UI (3.2c) is a thin builder over that
tree. Conforms to [ux.md](ux.md) §1 and [dialect.md](dialect.md)
"Canonicalization on input".*

## Principles

1. **One tree, one query.** A search is a `DanceFilter` value (a sealed tree).
   It compiles to exactly one parameterized `SELECT` — never an in-memory scan,
   never N per-leaf queries stitched in Dart (ContraDB pitfall #2).
2. **Search the derived indexes, not the JSON.** Structural predicates hit
   `dance_figures`; free text is matched word by word, a word of one or two
   characters as a token prefix in `dance_fts` and a longer one as a literal
   substring in `dance_substring_fts`; scalars hit `dances` columns. The
   authoritative `figures_json` is never parsed during search.
3. **Canonical in, canonical matched.** Move names and free-text terms pass
   through `canonicalize()` at the compiler boundary, mirroring how data was
   canonicalized on the way in — so a dialect user's "robins allemande"
   query matches stored `role2s`/`allemande` (see [dialect.md](dialect.md)).
   Collection text search may explicitly scope to raw title text (with a
   dance's other titles), derived
   author names, or canonical figure text; Omni is the OR of the canonical
   cross-field query and a raw branch matching the query as typed over title,
   authors, sources, custom values, hook and notes (never `figures_text`, which
   is stored canonicalised), so a name or note containing a role word such as
   "Robin" or "ladies" is found verbatim. Custom values are indexed only for a
   live definition with `searchable` on, and never for a `boolean` one, whose
   value would index as "true" or "false" (maintainer decision search-index
   (a), 2026-10-29; `customFieldIndexesValueText`). The query is split into
   words and every word must match, each in any field and each with its own
   canonical-or-raw choice (2026-10-29, FIND-5; this reverses #1005's
   one-phrase rule — see "Dialect canonicalization of input"). Online
   collection search exposes the title,
   author, and figure criteria to Caller's Box and ContraDB, while by-phrase
   criteria remain available only to sources that support them. Caller's Box
   maps the free-text Figure criterion to global positive figure lines;
   ContraDB resolves Figure input against its exact canonical vocabulary and
   selects its fixed `figure` filter. The Advanced builder's tree is also sent
   to ContraDB, translated by `translateDanceFilterToContraDb` onto its
   `lib/filter_dances.rb` array language (`and`, `or`, `no`, `&`, `not`,
   `then`, `figure`) and combined with any text criterion under `and`. Figure
   conditions in all/any/none groups and `ThenFilter` translate; `ThenFilter`
   means the same as ContraDB's `then` (the second figure immediately follows
   the first, wrapping from the last figure to the first; a dance of one
   figure pairs that figure with itself on both sides). A tag, a phrase
   section (ContraDB stores none), a move with no exact ContraDB counterpart
   or an unknown move (in a figure or a `then` operand), or any
   local-only leaf makes the search refuse with
   `UrlFetchFailureReason.contraDbUnsupportedAdvanced` and send nothing: a
   condition silently dropped would answer a wider question than the panel
   shows. A figure's **parameters** do not refuse it (see *Figure
   parameters* below). The refuse-rather-than-drop rule is the implementing
   agent's, not the maintainer's; parameters are the one exception, by the
   user's instruction.

   **Moves translate by id, through an exact table.** A figure leaf carries
   the Collection's move id (`do_si_do`), not a ContraDB name, so
   `translateDanceFilterToContraDb` maps it through
   `_contraDbForCollectionMove`, which holds only the moves where the importer
   turns ContraDB's own rendering of exactly those figures into that move
   (typed `custom` prose is a separate, documented gap: see below).
   `pull_by` is
   an `or` of ContraDB's two pull-bys. The importer keeps `see_saw` and
   `swat_the_flea` apart from `do_si_do` and `box_the_gnat`, while ContraDB
   stores both as the target move and answers `see saw` with an alias filter,
   so `do_si_do` is sent as `["&", ["figure", "do si do"], ["not", ["figure",
   "see saw"]]]`. A display name, a ContraDB spelling or a dialect term is
   refused: the translator never sees the dialect. `meltdown_swing`, `custom`,
   `allemande_orbit`, `pass_the_ocean`, `form_short_waves` (two
   halves of ContraDB's one `form an ocean wave`) and the moves with no
   ContraDB figure are refused.

   **What the translation does and does not guarantee.** The translator sees
   only the query, so it is exact only where the importer turns a ContraDB
   figure into the same Collection figure one-to-one. It cannot be for a
   ContraDB figure the importer restructures: a typed `custom` figure ("ones
   swing while twos circle", "balance and swing") is one `custom` figure on
   ContraDB but structured figures (flattened leaves, #590) here; `form an
   ocean wave & balance` is one figure there and two here; a figure the
   importer cannot read (`*-hand chain`, a balanced `swat
   the flea`) is a `custom` leaf here, so the Collection under-matches it; and
   typed prose the importer structures (`ladles trade by the left shoulder`
   becomes `pass_by`, which ContraDB files under `custom`) over-matches. An `allemande orbit` is one figure on ContraDB and
   `meanwhile[allemande, orbit]` here, which is why an `allemande` query is
   sent as `allemande` or `allemande orbit`. Under a figure-level `not` (such as a
   Sequence side that is a "None of" group) it is sent as `allemande` alone:
   the group's orbit row is not an allemande, so the Collection still matches
   `not allemande` there, and ContraDB must not rule the orbit figure out. The importer half is
   pinned for two of these only, by `contradb_advanced_translation_import_test.dart`:
   the `allemande orbit` container and a typed `A while B` line. The others
   (`form an ocean wave & balance`, `*-hand chain`, a balanced `swat the flea`,
   `ladles trade by` becoming `pass_by`) are described from reading the
   importer and are not pinned by any test.

   The ContraDB half is derived by reading ContraDB's `lib/filter_dances.rb`
   and `lib/search_match.rb`, not measured: no engine runs here and nothing in
   the test suite contacts contradb.com. An earlier test-only Dart port of that
   engine was dropped on the user's instruction in the working session of
   2026-11-05 (functional parity, not a copy of ContraDB's source; the
   instruction is not recorded elsewhere), so a change on ContraDB's side is
   not caught by CI.
   `packages/compendium_core/tool/check_contradb_translation_live.dart` is an
   opt-in script (never run by CI) that sends one query per expression shape
   the translator emits and reports whether the server accepts it; on 2026-11-05
   it accepted all thirteen (`figure`, `or`, `and`, `no`, `&`, `not`, both alias
   filters, the `do si do` and `box the gnat` `& not` forms, `pull_by`'s `or`,
   and `then` with its wrap). It sends no undefined move name, so it cannot show
   that a bad name would be rejected. It shows that ContraDB accepts the expressions, not that the dances it
   returns are the right ones.

   **Results come 20 at a time, as the list is scrolled.** The app asks ContraDB
   for `titleA` order, `contraDbSearchCount` (20) rows per request. The first
   request has offset 0; the list's last item (`OnlineMoreFooter`) is built only
   once the end of the list is near the viewport, and then asks for the next page
   (`OnlineSearchQuery.withOffset(pages * 20)`, `_loadMoreOnline` in the
   Collection and the picker). One page is in flight at a time; a page for a
   search that has since been replaced is dropped by the same sequence number as
   the first page; a page that adds no new row ends it (`appendOnlinePage`,
   `onlineHasMore`); a failed page shows a retry instead of asking again.
   Whether more remain is the total when the source gave one (fewer rows shown
   than that), else whether the page just fetched was full. The response's `numberMatching` is the whole match
   count and does not change with the offset (checked live on 2026-11-06), so
   `parseContraDbNumberMatching` reads it and `ContraDbOnline` puts it on every
   row (`OnlineSearchResultRow.totalMatching`). `onlineResultCountLabel` then
   says "Showing 20 of 143 online results" when the total exceeds what is
   shown, and the plain count when it does not (a page that is exactly full of
   exactly that many matches is complete). "Scroll down to load more" follows
   the "of" line only while scrolling can load more: once paging has ended
   short of the total, or a page has failed and waits for its Try again
   button, the line has no such hint.

   The total is used only when one response answered: an apostrophe query
   sends the ASCII and curly spellings as two requests and merges the rows, so
   up to 40 can show, and their totals are not added because a dance matching
   both spellings would count twice. With no total (a merged query, a response
   without `numberMatching`, or a malformed one) the fallback is the earlier
   rule: a response that filled the page may have been cut off
   (`mayHaveMore`, judged per response), and the count line says there may be
   more ("There may be more: scroll down to load them", or just "There may be
   more." after a failed page, so it never reads as a complete result while
   Try again waits). Whether more may remain (`hasMore`) is taken from the
   latest page only, so an earlier full page does not keep the wording once
   the last one is in; `onlineResultCountLabel` takes that and `loadFailed` as
   separate facts. An apostrophe query pages both spellings at the same offset
   and merges each page's rows in as they arrive; rows are title-sorted within
   a page, so the order is only approximate across page boundaries.
   The footer is keyed by the search's sequence number and the row count, so a
   new search never inherits the previous footer's "already asked" state; a
   page still in flight for a replaced search is dropped and does not hold
   paging for the new one. After the first page a failed spelling fails the
   page (Try again), because both spellings page at the same offset and a page
   that quietly lost one would be counted as loaded, ending paging early or
   leaving a hole. The first page still tolerates a failed curly spelling (only
   the ASCII spelling decides failure there), so its curly rows can be missing
   if that one request failed; that is the earlier, deliberate behaviour.

   **A repeated request is not sent again.** `ContraDbOnline` remembers the last
   successful search for 60 seconds and answers an identical one from it,
   because each ContraDB request scans every dance. "Identical" is every
   spelling's filter, text, expression and offset **and** the parameters the
   translation left out, because those change no expression sent but decide
   the rows' `advancedPartlyApplied` note. An Advanced edit that changes
   neither (an empty row added, a group re-labelled around one condition)
   therefore costs no request. A failed search is not remembered, and neither
   is one whose extra apostrophe spelling failed (the repeat asks for it
   again).
   Typing, Advanced and By phrase edits were already debounced (500 ms online);
   that is unchanged.

   **Figure parameters.** ContraDB takes a figure's parameters by position
   after the move (`["figure", "swing", "partners", "*", 16]`).
   `contradb_advanced_params.dart` maps each parameter the Collection and
   ContraDB share onto its position and value spelling, from ContraDB's
   `figure.js` / `param.js`, with each value mapping checked against the
   importer on rendered figure lines (the renderings were composed by hand from
   ContraDB's `*Words` functions, not fetched from contradb.com).

   *Left out, not refused.* **Decided by the user, in the agent session that wrote this (2026-11-05; no issue or
   comment records it, only that session):** support every
   parameter ContraDB also has, and do not refuse a figure because some of its
   parameters have no ContraDB counterpart. Such a parameter, or an app value
   with no exact ContraDB value, is left out of the filter; the figure is still
   searched by its other parameters. The translation returns the left-out names
   (`ContraDbAdvancedExpression.ignoredParams`, `move.param`), `ContraDbOnline`
   sets `OnlineSearchResultRow.advancedPartlyApplied` on every row, and the
   count line adds a note after the count, because the search is then not the
   one the panel describes: usually broader, but narrower under a negation
   (**None of**), where a dropped condition makes the excluded set larger. The note rides on the rows, so a search that finds no
   dances shows no note. A value of `unspecified` means "not set" and is not
   reported. `contradb_advanced_params_test.dart` ("the params left out are
   exactly the documented ones") lists every parameter with no ContraDB
   counterpart, `balance.hand`, `hey.pass2` and `swing.endFacing` among them,
   and fails when the taxonomy adds another. Most are parameters the importer never sets (it sees only rendered prose).

   *Mechanics that are easy to get wrong.* `*` means "any" at every formal
   except a free-text one (`contra corners`, `turn alone`, position 1), which is
   filled with `''`; an alias (`see saw`, `swat the flea`) pins its parameter
   only when the filter has none, so an alias leaf with parameters pins it
   itself; a position past a figure's last formal makes ContraDB raise (the
   test checks every position against ContraDB's formal list); `beats` is the
   last formal of each figure and is sent as an integer; `allemande` adds an
   `allemande orbit` branch (positions of its own, no beats filter, and only for
   a pair and a beats value of 8); `pull_by` is two ContraDB figures, each with
   its own positions.

   *Approximate on purpose, because ContraDB cannot say more.* ContraDB maps a
   dancer to a category before comparing, so a `neighbors` filter also matches
   stored previous, next, third and fourth neighbors, and `shadows` also second
   shadows (over-match); the five dancer values that are only stored under
   another category (`prevNeighbors`, `nextNeighbors`, `thirdNeighbors`,
   `fourthNeighbors`, `secondShadows`) can never match and are left out, as
   are v40's `prevRole1s`, `prevRole2s`, `nextRole1s` and `nextRole2s`, and
   v41's `fives`, `fifthNeighbors`, `oppositeNeighbors` and `trailBuddies`
   (#2907), which ContraDB has no value for. A hey
   ricochet that is `true` over-matches when the first pass is not a pair. A
   hey length of `half`, a down/up hall `forward` facing, a pass-through
   `along`, a promenade `across` and its direction, and a long wave's `in` and
   `balance` under-match, because the importer reads the figures ContraDB stores
   differently as the default. A figure 8 `above` is stored two ways (`''` and
   `above`), so it is an `or`. The `poussette` direction maps clockwise to
   `true`, as ContraDB stores it: ContraDB renders a stored `true` as "back then
   left", and the importer reads that as clockwise. *(Changed in #2121: the
   importer used to read the sides the other way round, and this mapping was
   inverted to round-trip through it.)*

   *What is verified.* Positions against ContraDB's formal lists, the
   left-out set, and every value mapping are pinned by unit tests; the opt-in
   `tool/check_contradb_translation_live.dart` sent 31 expression shapes
   (including one per parameter shape above) and ContraDB accepted all of them.
   On 2026-11-06 the script was extended to print the figure text ContraDB
   matched, and the implementing agent read it for each shape: the text agreed
   with the condition (for example "full figure 8", "circle left 4 places",
   "wrist grip", "ladles ricochet", "do si do 1½"). Two shapes return no dances
   (`figure 8` below and full, and `down the hall` backward ending in a
   circle); each of their conditions alone does match (9 below, 2 full, 4
   circle, 2 backward), so those are rare combinations, not wrong values. The
   poussette direction was checked the same way: ContraDB's `true` renders
   "back then left" (53 dances) and `false` renders "back then right" (24),
   which is what the mapping above relies on (clockwise → `true` → "back then
   left"). This is a reading of rendered text by the
   agent, not an automated test, and it does not settle which way the dancers
   physically move.
   The mappings and who decided them: the per-parameter mappings are the
   implementing agent's, from a research pass over ContraDB's source.
4. **Injection-safe by construction.** Every user value is a bind variable;
   only a fixed vocabulary of column names, operators, and JSON key paths is
   ever interpolated, and each is validated against an allow-list.
5. **Common case one-tap, advanced behind a disclosure.** The UX maps the
   frequent searches (a facet, or a few facets AND-ed) to trivial trees, and
   only exposes the full boolean/sequence grammar under "Advanced"
   (ContraDB ez-query lesson, [ux.md](ux.md) §1).

## The filter AST

A new sealed type in `compendium_core` (`lib/src/search/`). Sealed so the
compiler and UI both exhaustively switch over it.

```
sealed DanceFilter
  // combinators
  AndFilter(List<DanceFilter> children)      // ∅ ⇒ TRUE  (matches everything)
  OrFilter(List<DanceFilter> children)       // ∅ ⇒ FALSE (matches nothing)
  NotFilter(DanceFilter child)

  // metadata leaves
  FullTextFilter(String query, {FullTextScope scope = omni})
                                              // → scoped FTS5 MATCH, one per word
  AuthorFilter(String choreographerId)
  SourceFilter(String query)                 // substring match on cited source title/author
  SourceIdFilter(String sourceId)            // identity match on cited source id
  TunesFilter(String query)                  // substring over the dance's tunes (dances.tunes_json), #1420
  MeterFilter(String meter)                  // whole meter, trimmed, case and accents folded (ADR-006 F3)
  MusicalKeyFilter(String musicalKey)        // whole key, matched as MeterFilter matches a meter
  FormFilter(DanceForm form)                 // roadmap "Type": contra | ecd | square
  FormationFilter(FormationShape shape)      // shape only; free-text detail via FullTextFilter
  EcdSetFilter({sizes, units, minorSets, improperCouples, improperUnstated, beckets})
                                               // what an English formation states beyond its shape (ADR-009)
  ProgressionFilter(Progression progression)
  StatusFilter(DanceStatus status)
  LevelFilter(String difficultyLevelId, [LevelOp op = eq]) // ordered scale; see LevelOp below
  MixedLevelFilter(bool mixed)               // → dances.mixed_level
  MixerFilter(bool mixer)                    // → dances.mixer (issue #732)
  CalledFilter(bool called, {String? callerFilter, bool performedOnly = false,
               bool requireEventDate = false, VenueKey? venue,
               DateTime? since, String? currentProgramId,
               CallingHistoryTracking tracking = CallingHistoryTracking.defaults})
                                               // → scoped calling-history EXISTS
  RatingFilter(int minimum)                  // minimum-star floor, 1..5
  TempoFilter({int? min, int? max})          // an English dance's tempo in BPM, inclusive; either end may be open (#2969)
  TagFilter(String tagId)
  UntaggedFilter()                           // dances with no live tag (issue #1422)
  CustomFieldFilter(CustomFieldDef def, CustomFieldOp op, Object? value)

  // structural leaf
  FigureFilter(FigureQuery query)            // sugar: FigureFilter.leaf(String move, {params, section})

  // sequence
  ThenFilter(FigureQuery before, FigureQuery after)
```

`CustomFieldOp` is typed by the field's `CustomFieldType` (validated when the
leaf is built against the field def, and again — defensively — at compile):

| Field type | Allowed operators | Column compared |
|---|---|---|
| `text`    | `contains`, `equals` | `value_text` |
| `number`  | `eq`, `lt`, `gt`, `between(lo, hi)` | `value_num` |
| `boolean` | `is` (true/false) | `value_num` (0/1) |
| `choice`  | `is`, `in(List<String>)` | `value_text` |

`LevelOp` is the ordered comparison for a `LevelFilter` leaf (`eq` / `lte` / `gte`
against the configured `DifficultyLevel.position` scale, with the stable level ID
as a deterministic tie-breaker). An unspecified level
(`dances.level_id IS NULL`)
never matches `lte` or `gte` — an unspecified difficulty is not a point on the
scale. `MixedLevelFilter` is a separate boolean axis orthogonal to `LevelFilter`.

`FigureQuery` (the operand grammar for `ThenFilter`, and the reusable shape of a
structural predicate) is deliberately **narrower** than `DanceFilter`:

```
sealed FigureQuery
  FigureLeaf(String move, {Map<String, Object?> params, String? section})
  FigureAnd(List<FigureQuery>)   // all match the SAME figure row
  FigureOr(List<FigureQuery>)    // any matches the same figure row
  FigureNot(FigureQuery)         // this figure row does NOT match

const anyFigure = FigureAnd([])  // matches every figure row
```

`anyFigure` is the empty `FigureAnd`, which the compiler already reads as true
(no clause to fail), given a name so the builder can offer it. A dance matches
`FigureFilter(anyFigure)` when it has at least one figure, and `Then(anyFigure,
x)` is "x, after whatever figure comes before it", wrapping from the last
figure to the first like any other `then`. ContraDB has the same thing,
`["figure", "*"]` (`filter_dances.rb`, the `'*' == filter_move` wildcard), and
the translator maps one to the other; checked live on 2026-11-06 that
`then(any figure, swing)` matches exactly the dances `swing` alone does.

Rationale for the split (see *Open questions* for the flagged decision): a
`ThenFilter` asks "does a figure matching Y immediately follow a figure matching X",
which is only meaningful for predicates evaluated **per `dance_figures` row**.
Metadata leaves (`AuthorFilter`, `FullTextFilter`, `FormFilter`, …) are
per-*dance*, not per-figure, so they have no position in the sequence and are
excluded from `FigureQuery`. `FigureAnd`/`FigureOr`/`FigureNot` combine
constraints *on one figure* (e.g. "a `swing` in B1 that is a progression"),
distinct from the dance-level `AndFilter`/`OrFilter`/`NotFilter`.
`FigureFilter(query)` wraps any `FigureQuery` as a dance-level predicate ("some
figure in the dance matches"); `FigureFilter.leaf(move, {params, section})` is
convenience sugar for the single-leaf case.

## SQL compilation

The compiler (`FilterCompiler` in `compendium_core`) walks the tree and emits
one statement plus an ordered list of bind values:

```sql
SELECT id FROM dances
WHERE deleted_at IS NULL
  AND (<predicate>)
ORDER BY <sort>;
```

Each node compiles to a **boolean predicate over the current `dances` row**.
Binds are collected in **pre-order, left-to-right** as the predicate string is
built, so the bind list index always matches the emitted `?` order. `AndFilter([])`
compiles to the literal `1` (TRUE); `OrFilter([])` to `0` (FALSE); the outer
`deleted_at IS NULL` always stands regardless of the tree.

### Metadata leaves

| Node | Predicate |
|---|---|
| `FullTextFilter(q)` | one predicate per word, AND-ed (a phrase that a move name, keyword or role term covers is kept as one word): a `MATCH` on `dance_fts` (one or two characters) or `dance_substring_fts` (three or more), plus the scope's folded branches (other titles, interpreters, meter, key, Barnes reference) described below |
| `AuthorFilter(cid)` | `id IN (SELECT da.dance_id FROM dance_authors da JOIN choreographers c ON c.id = da.choreographer_id WHERE da.choreographer_id = ? AND c.deleted_at IS NULL)` |
| `SourceFilter(q)` | `id IN (SELECT ds.dance_id FROM dance_sources ds JOIN published_sources ps ON ps.id = ds.source_id WHERE ps.deleted_at IS NULL AND (ps.title LIKE '%' \|\| ? \|\| '%' ESCAPE '\' OR ps.author LIKE '%' \|\| ? \|\| '%' ESCAPE '\'))` (2 binds) |
| `SourceIdFilter(sid)` | `id IN (SELECT ds.dance_id FROM dance_sources ds JOIN published_sources ps ON ps.id = ds.source_id WHERE ds.source_id = ? AND ps.deleted_at IS NULL)` |
| `TunesFilter(q)` | `CASE WHEN NOT json_valid(dances.tunes_json) THEN 0 WHEN json_type(dances.tunes_json) <> 'array' THEN 0 WHEN EXISTS (… json_each(dances.tunes_json) j WHERE j.type <> 'text') THEN 0 ELSE EXISTS (… json_each(dances.tunes_json) j WHERE j.value LIKE '%' \|\| ? \|\| '%' ESCAPE '\') END` (1 bind, LIKE-escaped). The `CASE` is load-bearing: `json_each` over malformed text raises for the whole query, and `AND` operand order is not guaranteed, so an undecodable list (`UnreadableTunes`) must be excluded by an *ordered* guard. Case folding is SQLite's `LIKE` (ASCII only). |
| `MeterFilter(m)` / `MusicalKeyFilter(k)` | `(meter <> '' AND (CASE WHEN length(meter) = length(CAST(meter AS BLOB)) THEN lower(trim(meter, char(9, 10, 11, 12, 13, 32))) ELSE cc_fold(meter) END) = ?)` (and the same over `musical_key`), 1 bind: the trimmed value folded by `foldForSearch`. An ASCII value is lowered and trimmed of ASCII whitespace in SQL; any other is folded by `cc_fold`, which trims with Dart's `trim` first. A blank value compiles to `0`. |
| `TagFilter(tid)` | `id IN (SELECT dt.dance_id FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id WHERE dt.tag_id = ? AND t.deleted_at IS NULL)` — a soft-deleted tag matches nothing, though its `dance_tags` rows survive the tombstone |
| `UntaggedFilter()` | `id NOT IN (SELECT dt.dance_id FROM dance_tags dt JOIN tags t ON t.id = dt.tag_id WHERE t.deleted_at IS NULL)` — no binds; a dance whose only tag is soft-deleted counts as untagged. `NOT IN` is NULL-safe because `dance_tags.dance_id` is `NOT NULL` (part of the primary key) |
| `FormFilter(f)` | `form = ?` (enum `.name`, e.g. `'contra'`) |
| `FormationFilter(s)` | `formation_shape = ?` (enum `.name`) |
| `EcdSetFilter(…)` | `CASE WHEN form = 'ecd' THEN cc_ecd_set(formation_shape, formation_improper, formation_detail, formation_fields_json, ?) ELSE 0 END`, 1 bind: the choices as JSON, in the form a saved search keeps them. `cc_ecd_set`, registered by `applyCompendiumSqliteSetup`, answers 1 or 0 from `Formation.fields`, the reading every label uses, so a dance that stores only a shape matches by what the shape says and fields that no longer agree with it are ignored. One call a dance, whatever is chosen. An unstated field matches nothing. A filter with no value cannot be compiled (it throws) |
| `ProgressionFilter(p)` | `progression = ?` (enum `.name`) |
| `StatusFilter(s)` | `status = ?` (enum `.name`) |
| `LevelFilter(l, eq)` | `level_id IN (SELECT id FROM difficulty_levels WHERE id = ? AND deleted_at IS NULL)` |
| `LevelFilter(l, lte/gte)` | `level_id IN (SELECT candidate.id FROM difficulty_levels candidate CROSS JOIN (SELECT position, id FROM difficulty_levels WHERE id = ? AND deleted_at IS NULL) target WHERE candidate.deleted_at IS NULL AND (candidate.position, candidate.id) <=/>= (target.position, target.id))` |
| `MixedLevelFilter(b)` | `mixed_level = ?` (bind `1`/`0`) |
| `MixerFilter(b)` | `mixer = ?` (bind `1`/`0`) |
| `CalledFilter(true, scope)` | `EXISTS` over `program_slots` joined to non-deleted `programs`. An alternate slot matches only once it is marked performed (`callingHistoryAlternateClause`). An optional caller scope includes matching, NULL, and blank host callers; `performedOnly` adds `performed_at IS NOT NULL`, and `requireEventDate` adds `event_date IS NOT NULL`. The scopes narrow the same slots: `venue` adds `p.venue_id = ?` for a record key, or `p.venue_id IS NULL AND cc_venue_key(p.venue) = ?` for a typed one; `since` adds `<date> >= ?`, where `<date>` is `callingHistoryRecencyDateSql`: `COALESCE(p.event_date, ps.performed_at, p.updated_at)`, NULL (in no window) for a slot whose program has no event date while the tracking setting `recencyRequireEventDate` is on (the default), or that is not marked performed while `recencyRequirePerformed` is on. No end date; `currentProgramId` adds `p.id <> ?` |
| `CalledFilter(false, scope)` | `NOT (EXISTS …)` with the same rules and scopes, so a scope reads "no counted slot at the venue, in the window", never "a slot elsewhere" |
| `RatingFilter(n)` | `rating >= ?` (unrated dances excluded — NULL is not on the scale) |
| `TempoFilter(min, max)` | `tempo IS NOT NULL AND tempo >= ? AND tempo <= ?` (unparenthesised; `AndFilter`, `OrFilter` and `NotFilter` wrap each child), each bound's clause only when that bound is given, so 0 to 2 binds; a dance with no tempo (every dance not ECD, and an English dance that states none) never matches. A min above the max matches nothing. A filter with neither bound cannot be built (the constructor asserts; the compiler throws) |

A `VenueKey` is the repeated-venues summary's key: `id:<venueId>` for a program
linked to a venue record, else `text:<folded typed venue>`, so a typed "Grange"
never matches the record "Grange" (N1-1). SQLite cannot fold the typed text the
way the summary does (it cannot collapse whitespace runs, and its `LOWER` is
ASCII-only), so `applyCompendiumSqliteSetup` registers `cc_venue_key(text)`, a
Dart function, on every connection. A connection opened without that setup
fails a typed-venue scope with "no such function". `since` must be a UTC
calendar date, like a stored event date; the compiler rejects any other value.
`ProgramRepository.calledVenues` lists the venue keys with a counted call, for
the venue chooser. Design: [history-filters.md](history-filters.md).

The Collection and Programs picker expose the calling-history facet only when
the active caller/performed scope has at least one qualifying call. An entirely
uncalled collection therefore has no redundant Called / Not called controls.

Enum leaves compare against the stored `EnumNameConverter` string (`.name`), so
`FormFilter(DanceForm.contra)` binds `'contra'`. The `IN (SELECT …)` subqueries stay
cheap because `dance_authors`, `dance_tags`, `dance_sources`, and `dance_fts` are
all keyed/indexed on `dance_id`.

### Custom fields

`CustomFieldFilter(def, op, value)` compiles to an `EXISTS` over the field's row,
joined to the field's definition:

```sql
EXISTS (SELECT 1 FROM custom_field_values v
        JOIN custom_field_defs d ON d.id = v.field_id
        WHERE v.dance_id = dances.id AND v.field_id = ?
          AND d.deleted_at IS NULL
          AND <op predicate>)
```

The definition join is the soft-delete guard required of every read through a
soft-deletable parent (sync-spec §3.1), matching the author, source, tag and
level leaves above. Soft-deleting a definition fires no FK cascade, so its
`custom_field_values` rows survive; without the join a tombstoned definition
kept matching dances whose detail view no longer shows the value (#1358). It is
written as a join rather than a second `EXISTS` so
`tools/ci/check_sync_invariants.py`, which ratchets joins through soft-deletable
parents, covers it. The join binds nothing, so the bind order below is
unaffected.

with `<op predicate>` selected by operator (all values bound):

| Op | Predicate |
|---|---|
| `contains` | `v.value_text LIKE '%' || ? || '%' ESCAPE '\'` (LIKE-escaped) |
| `equals` / `is` (text/choice) | `v.value_text = ?` |
| `in` (choice) | `v.value_text IN (?, ?, …)` |
| `eq` (number) | `v.value_num = ?` |
| `lt` / `gt` | `v.value_num < ?` / `v.value_num > ?` |
| `between` | `v.value_num BETWEEN ? AND ?` |
| `is` (boolean) | `v.value_num = ?` (bind `1`/`0`) |

`field_id` is bound, not interpolated. The operator token is chosen from the
allow-list above by exhaustive `switch` on `(CustomFieldType, CustomFieldOp)`;
an illegal pairing is rejected when the leaf is constructed.

### Structural: `FigureFilter` / `FigureLeaf`

A figure leaf compiles to an `id IN` subquery over `dance_figures`:

```sql
id IN (SELECT f.dance_id FROM dance_figures f
       WHERE f.move = ?
         [AND json_extract(f.params_json, '$.<key>') = ?]   -- per param
         [AND COALESCE(json_extract(f.params_json, '$.<key>'), ?) = ?]
                                               -- per flag param, below
         [AND f.section = ?])                                -- if section set
```

It is not a correlated `EXISTS`: driving the query from `dance_figures` lets
SQLite use the `(move, section)` index, which a correlated `EXISTS` under a scan
of `dances` could not.

- `move` is canonicalized (below) then bound.
- Each `params` entry adds one `json_extract(f.params_json, '$.<key>') = ?`
  clause. The `<key>` path segment is **not** a bind (SQLite JSON path syntax
  can't be parameterized); it is validated against `^[A-Za-z_][A-Za-z0-9_]*$`
  and rejected otherwise, so only well-formed identifiers reach the string.
  The value is always bound. Values are compared using `json_extract`'s natural
  typing (text/number/bool), so `{who: 'partners'}` binds the string
  `'partners'` and `{beats: 16}` binds the integer `16` — this differs from the
  existing `danceIdsWithFigure()` primitive, which compares pre-encoded JSON
  text; the compiler supersedes that primitive.
- A param that is a `ParamKind.flag` of the leaf's move compares as
  `COALESCE(json_extract(...), <unset>) = ?`: the index stores only what a
  figure states, and a figure that leaves a flag out reads as one fixed value,
  `unsetFlagReading` (`taxonomy/unset_flag.dart`), which the renderer reads
  too. That is the flag's default, so `{halfSashay: true}` on `roll_away`
  (default true, taxonomy v41, #2736) finds a roll away that stores no flag,
  except a box circulate's `balance`, which the figure line shows while it is
  unset (a ratified exception to its false default), so `{balance: true}`
  finds an unset one. Only flags: another kind can mean something else when
  left out (a chain's hand follows its `who`), and is matched only where it
  is stored.
- `section`, when present, binds the derived phrase label (`'B1'`, …).
- A use of a figure of your own (#1023) is asked for as the index stores it:
  `FigureLeaf('custom', params: {'userFigure': <id>})`. The index keeps that
  key only while the use renders live from its definition, so a detached use,
  or one whose figure is gone, is not found. The id is bound as given, never
  canonicalized (below): it is an id, not prose.

`FigureAnd` / `FigureOr` combine the *inner* clauses of a **single** subquery
(all constraints on the same `f` row), joined by `AND` / `OR`. Negation has two
distinct paths, because `FigureNot` lives in `FigureQuery`, not `DanceFilter`:

- **`FigureNot` nested inside a `FigureAnd`/`FigureOr`** negates that one
  figure-row clause, compiled as `NOT COALESCE((<clause>), 0)` — the
  `COALESCE` keeps SQL's three-valued logic (a NULL `json_extract` on a missing
  param) from swallowing the row.
- **A dance-level structural predicate wrapping a `FigureNot`** —
  `FigureFilter(FigureNot(FigureLeaf(...)))`, read as "the dance has no figure
  matching X" — compiles to
  `id NOT IN (SELECT dance_id FROM dance_figures f WHERE <clause>)`. This is
  NULL-safe because `dance_figures.dance_id` is `NOT NULL`, so the subquery can
  never yield a NULL that would break `NOT IN`.

Dance-level boolean negation of any *other* predicate stays `NotFilter(<child>)` →
`NOT (<child>)` (see Combinators below).

#### Headings, comments and diagrams have no row (ADR-014 §7)

A line that isn't a step (`FigureLines.isStep`) gets no `dance_figures` row and
takes no `group_idx`, so a figure search and the program matrix never find it,
and the steps on either side of it are neighbours to `ThenFilter`. Its words,
which are a heading's or a comment's text or a diagram's caption, go into
`dance_fts.figures_text` and `dance_substring_fts.figures_text` in their place,
so a text search finds them. The word "Diagram" on one with no caption, and the
picture itself, are not indexed. A dance that reached a device before the build
that knows these lines has rows for them, so that build rebuilds the derived
rows once (`kSectionRuleVersion` `'2'`).

A step left out of the count (ADR-014 §5) does have its rows, in list order and
under the label shown for it, so a figure search and "A then B" find it. "A then
B" therefore misses the join between the counted steps on either side of such a
passage. The rule that places these steps is one more rebuild
(`kSectionRuleVersion` `'3'`).

#### Structural containers are flattened per leaf constituent (#590/#1198)

A structural container figure holds ≥2 children. The indexer
(`_insertDerivedRows`) emits one `dance_figures` row per **leaf** child, so
every constituent stays individually matchable — a `FigureLeaf` matches either
side of a `meanwhile` or any leaf in a `modifier`, and FTS matches each leaf's
canonical text. `idx` runs over this flattened constituent stream (the
`{dance_id, idx}` primary key requires distinct idx per row), preserving child
order; the top-level container supplies shared section/beat placement.

The outer container's structural canonical render is also appended once to
`dance_fts.figures_text` and `dance_substring_fts.figures_text`. This preserves
searchability of structural tokens such as `meanwhile`, `modifier` and
`sequence` without trying to JSON-encode in-memory nested `Figure` values. A
second column, `group_idx`, is **shared** by every leaf flattened from one
top-level figure (including leaves below a nested container) and is monotonic
across top-level figures; it is what the `ThenFilter` operator correlates on
(see below), so simultaneous leaves — which share a group — are never read as
sequential. Ordered modifier children likewise remain one group for `Then`
purposes; their order is represented by child order within the structural
canonical text, not by sequential top-level groups.

The exception is a **top-level `sequence`**, whose steps are danced in order:
each step takes the next group (leaves below a step's own nested container
share that step's group), so a "balance and swing" kept as one sequence
matches `ThenFilter(balance, swing)` exactly as two adjacent figures would, and
not `ThenFilter(swing, balance)`. Each step also takes the section it starts
in, so a step that begins the next phrase is found in that phrase. In an
English or square sequence that states one span for steps with no timing of
their own (ADR-006 §5.5, ADR-007 Q10; `formHasSequenceSpan`), those steps share what the timed ones leave of the span,
evenly and in order, for placing them (`DanceRepository._sequenceStepBeats`).
A share of 0 (a span already full) puts such a step where the step before it
ends, so on a phrase boundary it takes the earlier phrase; the editor warns
about that span (`sequence_span_mismatch`). A sequence **nested** in a meanwhile or
modifier keeps its parent's single group: its steps are concurrent with the
other side, and one integer cannot order them against both, so `Then` does not
see inside it. For dances without a top-level sequence the groups are exactly
the top-level indices they always were, so no derived-index rebuild was
needed.

**Concurrency vs. sequence in `ThenFilter` (#748, was a #590 limitation).** Because a
container's concurrent sides get consecutive `idx` values, a positional
correlation on `a.idx < b.idx` could not tell them apart from a genuine
sequence: `ThenFilter(X, Y)` — and, symmetrically, `ThenFilter(Y, X)` — would both match an
`X while Y` container even though neither side happens before the other. The
signal needed to separate "two sides of one container" from "two sequential
figures" is not derivable from `idx`, `section` (sequential figures can share a
phrase) or `beats` (each side stores its own), so it is carried explicitly as
`group_idx`. `ThenFilter` correlates `a` with the **next** group after it
(`b.group_idx` is the smallest larger `group_idx`, else the smallest overall),
and pairs a row only with a row of a different group, or with itself (possible
only in a one-group dance; see the `Then` section below): two sides of one
container share a group and are excluded in **both** directions, while a real
sequence of adjacent top-level figures matches. This was originally
recorded as a limitation deferred to #594; #594 shipped without addressing it,
so #748 tracked and fixed it.

### Sequence: `ThenFilter(before, after)`

"A figure matching `after` immediately follows a figure matching `before`" →
a self-join on `dance_figures.group_idx` against the next group:

```sql
id IN (SELECT a.dance_id FROM dance_figures a
       JOIN dance_figures b
         ON a.dance_id = b.dance_id
        AND (a.group_idx <> b.group_idx OR a.idx = b.idx)
        AND b.group_idx = COALESCE(
              (SELECT MIN(m.group_idx) FROM dance_figures m
                WHERE m.dance_id = a.dance_id AND m.group_idx > a.group_idx),
              (SELECT MIN(m.group_idx) FROM dance_figures m
                WHERE m.dance_id = a.dance_id))
       WHERE (<before applied to a>)
         AND (<after applied to b>))
```

**Requested by the user on 2026-11-05 and implemented by the agent, not
independently ratified by the maintainer:** `Then` means what ContraDB's
`then` means (`lib/search_match.rb`: `abuts?` is
`(last + 1) % nfigures == other.first`), so the Advanced builder and the
ContraDB online search ask the same question. This replaces the earlier
"occurs somewhere earlier" meaning (`a.group_idx < b.group_idx`). Two
consequences: a figure between `before` and `after` ends a match, and the dance
is read as a loop, so `Then(allemande, allemande)` matches a dance that opens
and closes with an allemande, and in a two-figure dance both orders match.
"The next figure" is the next group that exists, not `group_idx + 1`, so a gap
in the numbering cannot hide a pair. `a.group_idx <> b.group_idx` keeps the
concurrent sides of one `meanwhile` (which share a `group_idx`; see the flatten
note above) from being read as one-after-the-other in a dance whose only group
is that container, where the wrap would otherwise pair the group with itself.

One exception, matching ContraDB: a dance with exactly one group is one
figure to ContraDB, whose `abuts?` pairs a lone figure with itself
(`(0 + 1) % 1 == 0`), so `Then(swing, swing)` matches a one-figure dance there.
A row may therefore pair with **itself** (`a.idx = b.idx`); that can hold only
when the dance has one group, because `b` is forced to the next group after
`a`'s, which is `a`'s own only then, so no separate group count is needed.
For a dance whose one figure is a typed `A while B` ContraDB sees one `custom`
figure, so its answer differs from the Collection's per row (the structural
gap above); the self-pair is exact only for a genuinely one-figure dance. Two *different* rows of that group, the concurrent sides of one
container, still never pair, so #748 holds. **Decided by the agent**: the
alternatives were to keep the divergence documented (the audit's pin) or to
drop the guard, which breaks #748; the user approved follow-ups for the
divergence but did not pick between them.

`<before applied to a>` / `<after applied to b>` are the `FigureQuery` clauses
compiled against aliases `a` and `b` respectively (same clause shapes as the
figure leaf's above).
Nested `ThenFilter` is not supported in v1 — `ThenFilter` operands are
`FigureQuery`, which excludes `ThenFilter` — keeping the compiled join to a
single pair of aliases.

### Combinators & sort

`AndFilter`/`OrFilter` wrap children in `( … AND … )` / `( … OR … )`; `NotFilter(child)` emits
`NOT (<child>)`.

**Execution model — one SELECT, plus a post-fetch sort for three cases.** The
single compiled `SELECT` performs *all filtering* and every **SQL-expressible**
sort: `title COLLATE NOCASE` (the default), `created_at DESC` / `updated_at
DESC` (recently added / edited, each with a `title COLLATE NOCASE` tiebreak,
since timestamps are stored at one-second precision and an import batch shares
one instant), `composed_on` and `rating` (missing values last, the same
tiebreak), and — only for a bare Omni `FullTextFilter` leaf with at most two
Unicode scalar values — `bm25(dance_fts)` relevance (each matching dance
keeps its best score over the branches it is found by; see "Meter, key and
interpreters" below). Three sorts are **not**
expressible in that one statement and are
applied as a **post-fetch pass in Dart** over the returned id set:

- `title` — SQL `COLLATE NOCASE` folds only ASCII case, so "École" would file
  after Z. The Dart pass sorts by `titleSortKey` (leading article dropped when
  the setting is on) or `foldForTitleMatch` (setting off), both of which strip
  combining marks, so É files with E (FIND-15). The SQL `title COLLATE NOCASE`
  stays as the base order for ties and for the other sorts' tiebreak. This is
  **accent folding, not locale-aware collation**: NFD leaves Æ and Ø (no
  decomposition) after Z and folds Danish Å to A, and non-English articles are
  not ignored. Decided in the 2026-10-29 maintainer decisions
  (`locale-sorting`, option a: fold accents, no new dependency);
- `author` — needs the author-name join/ordering, and compares the same
  accent-folded keys; and
- `last-called` — needs a per-dance aggregate over `program_slots`/`programs`
  (`DanceRepository._sortByLastCalled`), scoped by the same caller filter,
  performed setting and alternate rule as the "called ×N" count, and ordered by
  `COALESCE(event_date, performed_at, updated_at)`, the date the history list
  orders by (GIG-2). The tracking settings `orderIgnoreUndated` and
  `orderIgnoreUnperformed` (off by default) give a slot whose program has no
  event date, or that is not marked performed, no date: Last called ignores it
  (`callingHistoryDateSql`).

So the compiler always emits exactly one `SELECT` (filter + SQL sort); when the
requested sort is `title`, `author` or `last-called`, the id set it returns is reordered
by an explicit Dart post-processing step — not by the SQL. `bm25` relevance is
available only for a bare short Omni `FullTextFilter`; scoped queries,
long-substring queries, and any other tree fall back to the `title` default
because their result sets do not share the legacy rank source.

### Worked example

UX: *form = contra, has a `petronella` in B1, then a `swing`*:

```
AndFilter([
  FormFilter(DanceForm.contra),
  ThenFilter(
    FigureLeaf('petronella', section: 'B1'),
    FigureLeaf('swing'),
  ),
])
```

compiles to:

```sql
SELECT id FROM dances
WHERE deleted_at IS NULL
  AND ( form = ?                                     -- 'contra'
    AND id IN (SELECT a.dance_id FROM dance_figures a
               JOIN dance_figures b
                 ON a.dance_id = b.dance_id
                AND (a.group_idx <> b.group_idx OR <a lone row pairs with itself>)
                AND b.group_idx = <next group after a's, wrapping>
               WHERE (a.move = ? AND a.section = ?)  -- 'petronella','B1'
                 AND (b.move = ?)) )                 -- 'swing'
ORDER BY title COLLATE NOCASE;
```

Binds, in emission order: `['contra', 'petronella', 'B1', 'swing']`.

## Schema v2 migration

> **Historical.** This section records the v1 → v2 plan as it was written.
> v2 is below the schema floor (`kMinSupportedSchemaVersion`, v20 when #837
> set it and v40 now): no step here can fire, the
> `test/storage/fixtures/v1.sqlite` fixture it calls for is gone, and the
> indexes actually created are listed in `database.dart` (`searchIndexSql`).

3.2 adds indexed section-aware figure search, which needs the derived phrase
label persisted on each figure row. This is the project's **first real schema
migration** (v1 → v2).

**Change.** Add a nullable column to `dance_figures`:

```sql
ALTER TABLE dance_figures ADD COLUMN section TEXT;   -- e.g. 'A1','B2'; NULL if underivable
```

**How `section` is populated.** During `_rebuildDerived`, core already has the
`Dance`. The phrase label per figure is derived by the domain model — no new
derivation logic:

- `Dance.sectionedFigures` (dance.dart) returns
  `deriveSections(figures, phraseStructure)` (phrase_structure.dart), a
  `List<SectionedFigure>` where `SectionedFigure.label` is the phrase label of
  the phrase in which the figure **starts** (`labelAtBeat`, cumulative beats).
  Exception: a zero-beat figure at a phrase boundary (beat > 0) is attributed to
  the preceding phrase — it sits between two phrases and musically belongs with
  the one that just ended. A zero-beat figure at beat 0 stays in the first phrase,
  and one that starts a passage left out of the count, or has an author's label,
  is in the phrase that starts there.
  A heading, a comment or a diagram adds no beats, whatever count it was stored
  with, so it never moves a later figure into another phrase. A step left out of
  the count adds none either, and has a label from a place of its own. Where a
  step's author gave it a phrase label, `label` is that one (`TuneWalk`, ADR-014
  §6), such as `A3`, which no phrase structure need have. The **By phrase** panel
  offers every such label in the collection beside the structures' own
  (`sectionLabelsFor`).

`_rebuildDerived` iterates `dance.sectionedFigures` (instead of `figures`
alone) and writes `section: Value(sectioned.label)` into each
`DanceFiguresCompanion`. Other labels come from `PhraseStructure.labelAtBeat`, which
derives each label from the phrase index without building the full `labels`
list (`A1 A2 B1 B2 …`); a figure whose start beat can't be labelled (empty structure
never happens — it defaults to standard 4×16) yields a non-null label in all
current cases, but the column stays nullable to stay forward-compatible with
future structureless forms.

**Migration wiring** (`database.dart`):

- Bump `schemaVersion` `1 → 2`; extend the version-history doc comment.
- `MigrationStrategy.onUpgrade`:

  ```dart
  onUpgrade: (m, from, to) async {
    if (from < 2) {
      await m.addColumn(danceFigures, danceFigures.section);
      // Backfill section for every existing figure row.
      await repositories.dances.rebuildAllDerived();
    }
  }
  ```

  `rebuildAllDerived()` already recomputes every `dance_figures` +
  `dance_fts` row from `figures_json` for all dances including soft-deleted
  ones — exactly the "derived tables rebuilt after any migration touching
  figures" contract in [storage.md](storage.md) "Migrations". (Wiring note: the
  rebuild needs the repository/taxonomy; if that isn't reachable from inside
  `MigrationStrategy`, the equivalent rebuild SQL runs inline in `onUpgrade`
  and the repository rebuild is a post-open integrity pass — an implementation
  detail for 3.2b, flagged in *Open questions*.)

**Indexes.** Add, alongside the existing `dance_figures_move`:

```sql
CREATE INDEX dance_figures_move_section ON dance_figures(move, section);
```

- `(move, section)` serves the common `FigureFilter` leaf (`move = ? AND section = ?`).
- The `ThenFilter` self-join correlates on `dance_id`, which the implicit index
  on the `{dance_id, idx}` primary key already serves; a separate
  `(dance_id, idx)` index was planned here but never created.

**Migration test** (`test/storage/migration_test.dart`, replacing the scaffold's
placeholder note). Following the scaffold's own instructions for "when schema
v2 lands":

1. Check in a small `test/storage/fixtures/v1.sqlite` captured at schema v1
   (built by the current `onCreate`, seeded with a couple of dances whose
   figures span sections). Generation is scripted and documented so it can be
   regenerated.
2. Test: copy the fixture to a temp path, open it through
   `CompendiumDatabase` (triggering the real `onUpgrade` path), then assert:
   - `PRAGMA table_info(dance_figures)` now includes a `section` column;
   - `schema_version` (drift's stored version) is 2;
   - the seeded dances' figure rows have the expected `section` labels
     (e.g. the figure at beat 0 is `A1`, a figure starting at beat 32 is `B1`);
   - pre-existing non-derived data (titles, authors, custom values) survives
     unchanged.
3. Keep the existing "beforeOpen recreates `dance_fts`" test.

## Dialect canonicalization of input

Search input is canonicalized at the **compiler boundary**, once, before any
bind is produced — so storage/search stay dialect-agnostic exactly as writes
are ([dialect.md](dialect.md) "Canonicalization on input"):

- **`FullTextFilter(query)`**: the query is split into words, and the
  compiler ANDs one predicate per word (`filter_compiler.dart`,
  `_searchWords`), so "Kaynor petronella" finds a Kaynor dance with a
  petronella in it (2026-10-29, FIND-5). Everything that rewrites the query is
  decided on the **whole** query first, so no word is read out of context:
  - role terms, by the same rewriter as `canonicalizeText(query,
    activeDialect)` (`analyzeRoleTerms`), so a dialect term ("robins", "gents")
    maps to the canonical role token stored in `dance_fts.figures_text`, and
    "lead down" under Leads/Follows keeps its verb;
  - the active dialect's move names, and those of every saved dialect
    (`SearchEnrichment.moveSynonyms`), map through the reverse move map to the
    taxonomy display name the figure text stores, so "buzz" in a dialect that
    calls the swing "buzz" finds the swing (2026-10-29, FIND-4). A dialect's
    name wins over a role word inside it and over a taxonomy keyword. It adds
    a meaning rather than replacing one: the word also matches its canonical
    form as typed, ORed, so a dialect that calls the balance the ring
    "balance" still finds a plain balance by "balance";
  - taxonomy move names and keywords map to their display names
    (`canonicalizeMoveSearchText`), as before. Where the search taxonomy
    lays several dance forms together, the moves of its own form win a name
    or keyword that another form also uses: a search over every dance reads
    "hey" as contra does, and an ECD dance's taxonomy reads it as ECD does
    (ADR-006). A keyword adds a meaning too, rather than replacing the
    words: the word also matches with no move name or keyword rewritten
    (its role words still made tokens), ORed, because text a caller typed (a
    custom line, an imported line the parser did not recognize) is stored as
    written. So "docey doe" finds a line typed "Docey doe your corner" as
    well as a structured do si do, in a dance of any form, and "balance in
    the ring" finds a square's balance in the ring though "ring" is a
    keyword of the circle (pre-release audit B-04, B-03). A phrase kept
    whole only by an English or square move's name or keyword ("turn by the
    hand", "hand turn", "right and left thru") also matches when its words
    all match on their own, as v0.10.0-beta, which searched with contra's
    taxonomy alone, read it: "turn by the hand" and "hand turn" still find a
    line typed "Neighbors turn by the right hand". Where such a phrase
    crosses one of contra's, that stretch of the query matches either way it
    splits. Contra's own names and keywords, those added since v0.10.0-beta
    included ("cast off", "hand cast"), still count as one phrase (the audit
    lead's call; rejected: splitting every keyword, which would loosen "do
    si do"; splitting only the square calls' phrases, which would leave
    English ones hiding contra text; and a frozen list of v0.10.0-beta's
    phrases, which would need upkeep).

  A term of several words — a role ("Lady Birds"), a move ("do si do") or a
  dialect's move name — stays one word, so its spaces must still match (a
  phrase kept whole only by an English or square move's name or keyword also
  matches word by word, as above).
  Each word then picks its own index (one or two characters: the token-prefix
  `dance_fts`; more: the trigram `dance_substring_fts`), and in All fields
  matches its canonical form in any column **or** its typed form in the
  verbatim columns, so "Robin Hayden swing" finds Robin Hayden's dance with a
  swing. A word of one or two characters with no letter or digit (`&`, `-`)
  has no token for the prefix index and would empty the AND, so it is
  dropped. A word keeps its punctuation, so `do-si-do` and `(swing` are still
  substrings with their punctuation (spelled each way below), and FTS operators the user typed (`AND`, `"…"`, `*`)
  stay literal. The trigram index holds text as written, so a long word with
  an apostrophe, double quote or dash is matched in each of its spellings,
  ORed (`ftsPunctuationVariants` in `fts_query.dart`): quotes as typed, in
  ASCII and in smart punctuation, and dashes as a hyphen, an en dash and an
  em dash, in every pairing (at most ten). "Gene’s", as iOS Smart Punctuation
  types it, finds "Gene's", "Elsa's" finds "Elsa’s" (#3069), and
  "Quarter-Life" finds "Quarter–Life". This is query-side only: the index is
  not folded, so no rebuild is needed. Stored text that mixes styles within
  one word ("O’Hara's"), or uses a rarer dash (a Unicode hyphen, non-breaking
  hyphen, figure dash, horizontal bar or minus sign), is found only by a
  query spelled the same way. Best match
  (`bm25`) is offered only for a whole query of at most two characters, which
  is always one word.
  A word that is only a *fragment* of an internal role token (`ro`, `rol`,
  `ole`; not `roll`, not a whole `role1s`) would otherwise match the token in
  nearly every dance, so in the all-fields search `figures_text` is matched
  only where the text still holds with `role1`/`role2`/`role1s`/`role2s`
  removed (`filter_compiler.dart`, `_figureMatchWithoutRoleTokens`). The
  Figure scope is unchanged.
- **Meter, key and interpreters (ADR-006 F3, §9.2).** In All fields each word
  also matches the dance's `meter`, its `musical_key`, its
  `barnes_reference`, its other titles (`alternate_titles`, one per line, each
  line break read as a space; `_alternateTitleMatch`) and the names of its
  live interpreters (`dance_interpreters` joined to `choreographers` with
  `deleted_at IS NULL`), in a dance of any form (only an ECD dance holds a
  Barnes reference, `formHasBarnesReference`). They are read with a folded
  `LIKE` (below) from those rows rather than from the text index
  (`_musicAndInterpreterMatch`), as three `id IN` subqueries beside the index
  branches (the dance's own columns, its other titles, its interpreters), so they need no index column, no rebuild, and follow a rename at
  once. Measured with `benchmark/search_benchmark.dart` (20,000 dances, every
  one with a meter and a key, one in twenty with a key outside ASCII; median
  of 25 runs on one machine), All fields `swing` took 3.1 ms before the
  accent folding and 8.9 ms with it. Calling `cc_fold` on every row instead
  took 36 ms, and testing each value with `GLOB` and lowering and trimming it
  in SQL took 14.5 ms. All are inside the 50 ms target. The benchmark's fixture
  leaves `dance_substring_fts` empty, so these time the other branches, not a
  search whose word the text index finds.
  A word of one or two characters must start a word of the value, where a word
  starts after a space, `/`, `-` or `(` ("D" finds "D minor", "8", "6/" and
  "/8" find "6/8"; a separator the word starts or ends with is dropped), close to what the prefix index does (it splits on every
  punctuation mark); a longer one may sit anywhere. A word with no letter or
  digit matches none of them. Both sides are folded (`_folded`), so "emile"
  finds "Émile" and the reverse, as the text index's `remove_diacritics`
  does: the pattern in Dart (`foldForSearch`: lowercased, combining marks
  removed, as `foldForTitleMatch` does, and typographic apostrophes, quotes,
  dashes, the ellipsis and non-ASCII spaces made ASCII by
  `foldTypographicPunctuation`, so "Robin’s" and "Robin's" fold alike,
  #3069), and the value in SQL. An ASCII value
  (`length(x) = length(CAST(x AS BLOB))`) is left to `LIKE`, which ignores
  ASCII case; any other value goes through the `cc_fold` SQL function
  (`searchFoldSqlFunction`, registered per connection by
  `applyCompendiumSqliteSetup`), a Dart callback, so it is called only for
  the rows that need it. A connection opened without that
  setup fails these searches with "no such function". The Author scope reads
  the interpreters' names the same way (`_interpreterMatch`) beside the
  `authors` column, so it finds a dance by who wrote it or who interpreted it
  (Hudson, 2026-11-20); it does not read the meter or key. The Title scope
  reads the other titles the same way (`_alternateTitleMatch`) beside the
  `title` column, so it finds a dance by any name it goes by; it reads none
  of the rest. The Figure scope reads none of them.
  Best match adds them as one more branch with a score of 0, the worst a
  `bm25` score can be: a dance found only by its meter, key or interpreter
  ranks after every dance the text index scored, and before them when the
  direction is flipped.
- **`FigureLeaf.move` / `FigureQuery` moves**: the move name is canonicalized
  to its taxonomy id before binding to `f.move = ?`. A caller who typed a
  dialect/synonym move name resolves to the same canonical `move` stored in
  `dance_figures`, except a name that is itself a built-in move id, which binds
  as given (`_canonicalizeMove`): with `{swing: 'chain'}`, `chain` searches
  chains. A dialect `moves` key naming a figure of your own
  (`userFigure:<id>`, #1023) is not a move and is left out of this reverse
  map and of `SearchEnrichment`'s, so its wording never rewrites a query's
  move to a key no row has.
- **`params` string values** that name roles (e.g. `who: 'robins'`) are
  canonicalized the same way before binding, matching the canonical params
  written by the codec. The `userFigure` id is the exception, bound as given.

The active `Dialect` is passed into the compiler (the UI supplies the user's
current dialect). Non-role prose and unknown terms are left verbatim
(canonicalization is conservative — exact word-boundary matches only).

## Query-builder UX (3.2c)

Every UX affordance maps to an AST node; the panel is a thin editor over the
tree. This section specifies the mapping; the widget shipped as
`app/lib/src/widgets/advanced_query_builder.dart`.

| Affordance | AST |
|---|---|
| Unified FTS search bar | `FullTextFilter(query)` |
| One-tap facet: Form/Type | `FormFilter(form)` |
| One-tap facet: Formation | `FormationFilter(shape)` |
| One-tap facet: More about the set | One `EcdSetFilter` from `FacetSelections.ecdSet` (ADR-009 §8.5): labelled groups for set size, what it is danced in, minor set, Becket and the couples that start improper, OR-ed within a group and AND-ed across them. A group offers the values the collection's English dances state, plus any selected. Hidden under Settings ▸ Collection as `ecd-set` |
| One-tap facet: Progression | `ProgressionFilter(progression)` |
| One-tap facet: Author | `AuthorFilter(choreographerId)` |
| One-tap facet: Tunes | `TunesFilter(query)` per entered value, **AND-ed within the facet** (a dance must match every value), unlike the OR-within facets (Tags follows its **All tags / Any tag** choice, below); each leaf is a case-insensitive substring over the dance's tune list and never matches a dance whose stored `tunes_json` is undecodable (#1420) |
| One-tap facet: Meter, Key | `MeterFilter(meter)` / `MusicalKeyFilter(key)` per chip, OR-ed within each facet. A chip is one of the collection's distinct values (`distinctFolded`: trimmed, one spelling per value folded by `foldForSearch`); the leaf matches the column folded (in SQL for an ASCII value, else by `cc_fold`; see the leaves table) against the folded value bound, and never a blank meter or key. A picked value no dance still has stays as a chip so it can be removed (ADR-006 F3) |
| One-tap facet: Tag(s) | `TagFilter(tagId)` per selected tag, combined by the facet's **All tags / Any tag** choice (`FacetSelections.tagsMatchAll`, Q7): AND-ed by default, OR-ed under **Any tag**. The choice shows once two tags are selected; selecting a second tag resets it to **All tags**, and later tags keep it. The facet's **Untagged** chip (issue #1422) is always an OR alternative: `OrFilter([AndFilter(tags), UntaggedFilter()])` under **All tags**, one flat OR group under **Any tag**. Without Untagged, all-of tags are flattened into the top-level AND. The chip shows exactly when the Tags section does |
| One-tap facet: Status | `StatusFilter(status)` |
| One-tap facet: Level | `LevelFilter(level)` — multiple levels OR-ed |
| One-tap facet: Mixed level | `MixedLevelFilter(true)` |
| One-tap facet: Mixer | `MixerFilter(true)` — tri-state (null / show-mixers-only); shown only when the collection contains at least one mixer dance (issue #732) |
| One-tap facet: Rating | `RatingFilter(minimum)` — minimum-star floor |
| One-tap facet: Tempo | `TempoFilter(min: tempoMin, max: tempoMax)` — one range typed as **From** and **To**, digits only; an empty field leaves that end open, both empty clear the facet (`FacetSelections.setTempo`, #2969). Shown when a dance states a tempo or the facet holds a range. A whole-number range on the column itself, as a number custom field's "between" is, without that facet's operator chips: an open end already reads "at least" or "at most". Hidden under Settings ▸ Collection as `tempo` |
| One-tap facet: Custom field | `CustomFieldFilter(def, op, value)` — `def` is a `CustomFieldDef`; `op` is a `CustomFieldOp` |
| **Multiple facets selected** | `AndFilter([...leaves])` — the common case |
| Advanced ▸ boolean group | `AndFilter` / `OrFilter` / `NotFilter` group nodes |
| Advanced ▸ figure row | `FigureFilter(query)` with move + param + section pickers, or the **Any figure** chip (`BuilderFigure.isAnyFigure`, folding to `anyFigure`, with no move, section or params) |
| Advanced ▸ tag row | `TagFilter(tagId)` — a tag picker offering the tags carried by a live dance (a row whose tag no live dance carries keeps it, as one more entry named from every tag or "Not in your library", #2325); two rows in an all-of group AND their tags, as the facet's **All tags** does; rows can also mix with figure rows and sit under none-of. Against ContraDB (no tags) the **Has tag** entry is greyed out and naming the source, and choosing ContraDB takes existing tag rows out (`RemovedTagRows.take`, `OnlineSource.hidesAdvancedTags`) and returns them, with the tag picked, to the group and position they came from when the source no longer hides tags (online mode off, or another source); a group deleted meanwhile sends its rows to the top level, and clearing the search forgets them. The translator still refuses a tag as a safeguard. Wiping and greying out was the user's instruction on 2026-11-06, and so was restoring the rows afterwards ("I'd like a restore"), both in the agent session that wrote it; no issue or comment records them. Giving no notice when the rows are taken out is the implementing agent's choice and not yet ratified by the maintainer. |
| Advanced ▸ sequence row ("X then Y") | `ThenFilter(before, after)` — both operands are `FigureQuery` |

- **Common case**: the facet chips compose into a flat `AndFilter` of leaves. No tree
  UI is shown until the user opens **Advanced**, which reveals the nested
  group/figure/sequence editor (ez-query lesson).
- **Figure row pickers**: `move` = the dance editor's move type-ahead
  (`MoveAutocomplete`), so Advanced and By phrase suggest what the editor
  suggests, in the same ranking: matching the built-in name, the active
  dialect's own name for the move, the id and the keywords, the move named
  exactly first, at most eight. A dialect's move is shown by its dialect name
  and stored as the canonical move id, the same figure leaf as the search
  bar's reading of that name (no new query shape). With no dialect active only
  built-in names match; a dialect name that collides with a built-in move's
  offers both moves, as the editor does, and each searches its own move: the
  compiler never maps a built-in move id through the dialect's names
  (`FilterCompiler._canonicalizeMove`). Aliases are not offered (a figure leaf
  matches the stored id, and the aliases its params name below; the search
  bar reads an alias's name as text), except
  one listed as a move (`MoveAlias.listedAsMove`: `long_lines`, a move until
  taxonomy v39), whose figures are stored under its own id; its pinned
  `formation` is not offered as a param. A leaf that names at least one
  of an alias's pinned params, and gives every pin it names the pinned value,
  also matches the figures stored under that alias (`aliasesNamedByParams`, #2809's follow-ups): `balance`
  with `formation: ring` finds a `balance_the_ring`, `do_si_do` with the left
  shoulder a `see_saw`, `box_the_gnat` with the left hand a `swat_the_flea`.
  On the alias's row a pinned key the leaf names reads as the pin when the
  row leaves it out (a listed alias's row stores none of its pins) and must
  agree when the row states it. A leaf naming none of the pins does not
  reach the alias, and nor does a single-pin listed alias's value
  (`forward_and_back` in long lines), which is searched by picking the alias
  and which the saved-search resolver reports *(agent's call: keeps that
  contract)*. Aliases a save rewrites to their target (`pull_by_dancers`,
  `pull_by_direction`) are reached too, but no stored row holds their id.
  The ContraDB translation asks for the alias's figure as well (`or`), so
  its result stays at least as broad as the local one. The
  By phrase chips read in the active dialect. `params` = named-param pickers
  from the move's schema (a yes/no flag, such as a roll away's half sashay,
  gets "Any …", "Yes" or "No", stored as a bool); `section` = dropdown of the dance form's phrase labels (`A1 A2 B1 B2 …`).
- **Sequence row**: two figure-row editors joined by "then"; each side is a
  `FigureQuery` (a figure leaf, or a `FigureAnd`/`FigureOr` group of figure leaves).
- **Accessibility**: result counts are announced politely to AT via a live
  region ("42 dances"), per [ux.md](ux.md) §1 and the accessibility baseline;
  the builder is fully keyboard-operable and every control is labelled.

## Saved searches (#2325)

A saved search is the search panel's state, stored under a name, and resolved
against the collection as it is when it runs. This section is the format and
the resolver contract; both live in `compendium_core`
(`packages/compendium_core/lib/src/search/saved_search*.dart`). How a saved
search is stored, synced and kept consistent through merges and deletes is
specified in `sync-spec.md` §6.15 and `tags-and-people.md`; the menu that uses
it is [Using saved searches](#using-saved-searches), below, and the user guide's
`docs/user/collection.md`.

**What is stored: the panel state, not the compiled filter** (maintainer
decision). A compiled `DanceFilter` would freeze the computed recency cutoff and
the calling-history settings, cannot be built without the live `CustomFieldDef`,
and has no way back into the panels. `CollectionPanelState` is the live form
(text, **Search in**, `FacetSelections`, By phrase, the Advanced tree, the sort
and its direction); `SavedSearchSpec` is its persisted form, a validated, deeply
immutable JSON value:

```json
{ "v": 1, "text": "…", "scope": "omni", "sort": "title", "sortDirection": "ascending",
  "facets": { "tagIds": ["…"], "tagsMatchAll": false, "historyVenue": "id:…", "historyMonths": 12, … },
  "byPhrase": { "match": { "A1": ["swing"] }, "exclude": { "B2": ["star"] } },
  "advanced": { "t": "group", "kind": "all", "children": [ { "t": "tag", "tagId": "…" }, … ] } }
```

- Enums are stored by `name`; id sets and the keys of every id-keyed map are
  sorted, so the bytes depend only on the search. (`historyVenueLabel`, the chip
  text, is display-only and not stored: the chip names a venue from the
  chooser's row for it, else from the venue record, while it shows.) Builder row ids are session counters and are **never stored**;
  they are minted again on load.
- `tagsMatchAll` and the sort **direction** are stored: leaving them out would
  change which dances a saved search returns, or its order. The panel
  never persists `tagsMatchAll` itself; the Collection keeps the direction with
  its last-used sort.
- Settings that are not part of a search stay live: `performedOnly`,
  `requireEventDate` and `tracking` come from Settings ▸ Program ▸ Calling
  history, and `callerFilter` from the default caller (Settings ▸ Defaults ▸
  Program defaults), when the search runs, not when it was saved.

**A history window is a distance, never a date.** The panel holds the Called
filter's window as `historyMonths` or `historySince`; the spec stores
`historyMonths` only. A chosen date is saved as the whole number of calendar
months between it and the day of saving: the largest N whose window
(`calendarMonthsBefore(today, N)`) does not start before the date, **at least
1**, so "since three weeks ago" saves as 1 month and a
date in the future also as 1. The cutoff is recomputed from N every time the
search runs. A saved N that is not a preset (1, 3, 6) is a valid window, and a panel that
loads one shows it as one more selected **Within** chip, "12 months, saved"
(see *Opening a panel state* below).

"Today" is the caller's own calendar day: `calendarDayAt(instantUtc, offset)`.
A host reads both from a `SearchClock` and never calls `DateTime.now()` for it.
Just after local midnight in a zone far ahead of UTC it is already tomorrow, and
a window counted from the UTC day would start a day early.

The Tempo facet is stored as `"tempo": {"min": 100, "max": 120}`, each end
left out when open; an end is a whole number from 0 to 999, and an empty map
is unreadable (#2969). It joined format `v: 1` without a version bump: a
build that predates it reads a saved search that holds it as unreadable (an
unknown key, below) and lists it as needing attention, rather than running it
without the tempo; a saved search without it reads as before. *(Claude's call while implementing #2969; the
rejected alternative, a `v: 2`, makes the same search unreadable on those
builds and every other saved search no different.)*

The More about the set facet is stored as `"ecdSet"`, one map of lists under the
names a formation's own fields use:
`{"setSize": ["many", 8], "unit": ["trio"], "minorSet": ["2", "none"],
"improperCouples": [1, 3], "improperUnstated": true, "becket": ["clockwise"]}`.
A field with no choice is left out, and a map with no choice, or one naming an
`unspecified` size, unit or minor set, is unreadable. It joined `v: 1` as the
tempo did, with the same effect on a build that predates it, 1.0.0 included.
*(The maintainer approved one new optional key on 23 December 2026; its layout is
the implementer's call.)*

**Reading is strict and never throws.** `SavedSearchSpec.decode` returns the
spec or why it is unreadable. An unknown version, key, type or enum name, a row
nested deeper than 8, more than 200 rows, a string over 500 characters or a
value over 64 KiB of UTF-8 (all far under the sync server's own limits) is *unreadable*:
it is listed as needing attention and never partly applied. A value from a newer
build (`v` above this build's) is unreadable for the same reason.

**The sort.** A stored sort is read as stored, `relevance` (Best match) included;
a sort that is no longer offered falls back to **Title** when it is applied
(`CollectionPanelState.effectiveSort`, the rule `availableCollectionSorts`
states), so a Best-match search whose text is later emptied sorts by Title.

**Dialect.** Search text is stored canonicalized against the dialect it was
typed in and shown in the active dialect (`savedSearchTextCodec`, the same
`canonicalizeText` call and role synonyms the compiler uses), so a saved "larks
chain" means the same dances after a switch to a dialect with other role words.
Figure criteria are already canonical move ids. Loading shows
`renderFreeText(stored)`, which capitalizes the first letter; a search ignores
case. Only the scopes whose compiler reads the dialect are canonicalized:
**All fields** and **Figures**. **Title** and **Author** match the typed word
alone, a dialect never changes what they find, and their text is stored as
typed (canonicalizing "ladies chain" to `role2s chain` would stop it matching a
title that says "Ladies Chain"). Under **All fields** the typed form also
matches the verbatim columns (titles, authors, notes), and a reload shows the
dialect's word for a role, so that part of the match follows the word shown
rather than the one first typed.

### The resolver

`resolveSavedSearch(spec, context)` is the one function other features call to
turn a saved search into a `DanceFilter`. It builds through
`buildCollectionFilter`, the same translator the Collection and the picker use,
so there is no second translator to drift. `SavedSearchContext` carries what a
search needs from the present: today, the calling-history settings, an optional
`currentProgramId` (a program being built never counts as its own history,
N1-6), the live ids of tags, authors, sources, levels, venue records, figures of
your own, the custom field definitions, the taxonomy and the id aliases.

It returns a `ResolvedFilter`, or an `UnresolvableSavedSearch` naming everything
that is missing. **A missing reference is never dropped:** dropping a leaf
broadens an AND, narrows an OR and, under **None of**, inverts. Reported are a
deleted tag, author, source, level, venue record or custom field; a custom field
whose type changed (it would refuse to build) or whose choice was removed; a
figure of your own that was deleted; and a figure parameter the
Advanced panel could not show and clear: one the move does not declare, one
the figure's id already says (an alias pins it, or `Taxonomy.isParamNamedById`
names it: a pass through's `passType`), a yes/no flag (`ParamKind.flag`)
stored as anything but a bool, any other param without a closed domain, one
outside the **selectable** domain (`figureParamSelectableChoices`, so a stored
`unspecified` is refused as the panel refuses it), or a value stored under an
alias listed as a move instead (a forward and back's `formation: longLines` is
stored as `long_lines`, so a leaf for it could never match). The panel's side
of that rule is `advancedFigureParamChoices`, and `advancedFigureFlagOffered`
for flags; a test sweeps the shipped
taxonomy to keep the two in step. A typed venue (`text:` key) names
no record and is never missing. Ids are read through the aliases first
(`id_aliases`, losing id to surviving id, chains followed, a cycle left as it was
and reported), so a saved search that a peer edited with a merged-away id reads
as the survivor.

**Merges rewrite, aliases cover the rest.** Merging tags, authors or sources
rewrites each readable saved search that names a loser to name the survivor, in
the merge's own transaction, and an Undo puts it back only while it is still as
the merge left it (`tags-and-people.md`, Merge step 8). A merge that sync's own
reconciliation applies (two devices each created a tag, author, level or custom
field of the same name) rewrites them the same way, levels and custom fields
included, and so does a saved search that arrives from a peer still naming a
loser this device holds an alias for (`sync-spec.md` §6.6, "The remap"). The
alias is the safety net, not the mechanism: it covers a readable saved search
that comes to name the loser some other way, until the alias is retired (once no
peer lists the loser), after which a value naming the loser reports it as
missing, which is safe. It cannot help a saved
search this build cannot read (one in a newer format, left untouched by the
merge): the alias is applied only to a value that decodes, so only a build that
reads that format can use it, and only until it is retired. A host builds the
alias map once per run, from one read (`SyncLocalRepository.aliasMaps`), never
per reference. Deleting a tag has no survivor, so nothing is rewritten and the
resolver reports the missing tag.

A Collection that has the search loaded when the merge runs still shows the
loser. Two things keep it from undoing the rewrite: **Save** and **Update**
write the panel's ids through the same aliases (`movingReferences`), then load
what they wrote when that differs, so the panel is on the survivor too; and
when the Collection is shown again a loaded search whose stored form changed
meanwhile is loaded again, unless the panel was changed from it there or
Online search is on, and unless the user changes, clears or replaces the
search, or turns Online search on, before that load has read what it needs.

Moves and sections are not references to records, and are not reported here: a
move id the taxonomy does not know, or a By phrase section the dance form has no
label for, is built as written.

### Opening a panel state

The Collection (`DanceListCommands.applyPanelState`) and the picker
(`CollectionPicker.panelState`) can be handed a whole `CollectionPanelState` to
show, by a saved search or by another feature. Either shows **exactly** that
state, and nothing in it is silently dropped or left filtering out of sight:

- **Every part is replaced**, including what **Clear all** leaves alone:
  **Search in**, the sort and its direction (through `effectiveSort`, so a Best
  match no longer offered becomes Title), and the Advanced tag rows a ContraDB
  search had taken out. The sort is set directly, never as a user's choice:
  the Collection's last-used sort is not written, and the opening-sort read
  that runs after a picker mounts does not replace it. Online search is turned
  off first, which returns ContraDB's taken tag rows to the old tree; they are
  then forgotten, and only then is the tree replaced.
- **The picker applies a request once.** The request is a
  `CollectionPanelRequest`, marked applied by the first picker to take it, in
  `initState` (a sheet built with it) or `didUpdateWidget` (the program
  editor's inline picker, which stays mounted). A picker built again with the
  same request, by a narrow/wide switch or a sheet opened again, starts afresh
  instead of putting the search back; so the owner must keep the request in a
  field, since one built in `build()` would be new, and applied, on every
  rebuild. Each host takes the state's objects as its own.
- **Every selected value has a chip.** A Filters section offers the values the
  collection has, and every selected value besides: a level, author, tag,
  source, form, formation, a fact about the set, progression, status, meter, key, tune, custom-field
  choice, a "not mixer" / "not mixed level", a rating outside 1–5, a Called /
  Not called choice in a collection with no history, and a selection on a
  custom field that is no longer offered as a filter. The names come from every
  configured level, choreographer, tag and published source
  (`CollectionData.allLevels`, `choreographerNames`, `allTagNames`,
  `sourceTitles`); an id none of them knows reads "Not in your library".
- **Selected tags are kept.** `FacetSelections.retainTags` drops a selected tag
  no live dance carries, but not one the host opened with
  (`keepSelectedTags`): a search for a tag nobody has used yet must find the
  dances tagged later, not quietly find everything. A tag picked by hand is
  dropped as before.
- **A Within window outside 1/3/6 months** shows as its own selected chip,
  "12 months", or "12 months, saved" when the state came from a saved search
  (`CollectionPanelState.fromSavedSearch`).
- **A By phrase section no dance has** still gets its row, and an Advanced
  row's phrase no dance has stays its dropdown's value. An Advanced **Has
  tag** row whose tag no live dance carries keeps it and shows it (named from
  every tag, or "Not in your library"); it used to clear the tag a frame
  later, widening the search with no sign.
- **Untagged is a Tags selection.** A Tags section hidden in Settings that
  holds only Untagged is shown, and hiding Tags clears Untagged too
  (`hasSelectionFor` / `clearFacets`).
- **A figure parameter no dropdown offers** (the rule the resolver uses, above)
  is kept, shown as a notice "hands: not stated (not offered)" the user can
  remove. Removing it silently, as the Advanced panel did before a tree could
  be opened, would run a broader search than the one the resolver hands every
  other feature.
- A custom text or number filter's field shows the state's value, not the one
  it showed before, and a clear or another state empties text that was no
  value yet (a lone "-", Between's first bound, spaces). The field tells
  those apart from a rebuild its own typing caused by the facets' identity
  and `FacetSelections.clearCount`, a count kept in memory only.

### Using saved searches

The maintainer replaced the issue's toolbar **Saved** button (2026-11-24, in
the PR6 session): on a 390dp phone the row of tools has no room for it (the
three tools take 282dp of the 358dp inside the margins, 304dp with "Filters ·
3", and two 40dp icons need 80dp). Saved searches are used in three places
instead, all through one set of UI-free actions, `SavedSearchActions`
(`app/lib/src/widgets/saved_search_actions.dart`):

- **The search field's dropdown** (`SavedSearchField`,
  `app/lib/src/widgets/saved_search_field.dart`), in the Collection and the
  picker: a popover of its own (an `OverlayPortal` under the field, over the
  host's own controller and focus node), not Flutter's autocomplete widgets.
  Those decide whether to show only when focus or text changes, and write the
  chosen option into the field; this dropdown must open when the list
  arrives after focus, and must never touch what is typed (nor the cursor, nor
  an input method's composition). Nor is it `ResponsiveAutocomplete`, whose
  phone layout turns the field into a read-only launcher.
  - With the field focused it lists the saved searches by name (duplicates
    are allowed: two devices could not prevent them offline), narrowed to the
    names containing what is typed. The list is read again each time the
    field gains focus, and after the host saves, renames or deletes one.
  - While there is text, the first row is **Search for "…"** and is
    highlighted; with nothing typed no row is highlighted. That row, Enter
    with nothing highlighted, and a tap outside keep the ordinary search: the
    host's debounce runs it as it is typed, and Enter runs it at once, as
    before. A tap outside, while the field has focus, closes the popover
    without taking focus, as a text field on a phone keeps it.
  - Up and Down move the highlight (from none, Down lands on the first row and
    Up on the last) and Enter chooses it. A move is announced as the command
    palette does; "results found" is announced once each time typing opens
    the popover, not on focus, nor when a tap reopens it.
  - Escape is handled by a `Focus` key handler around the field, below the
    app's shortcuts, and only to close an open popover. With the popover
    closed it is ignored, so the app's Escape does exactly what it did before:
    leave the page, or close a dismissible sheet the picker is in (Perform's
    Insert a dance). No `DismissIntent` action is registered: the app's
    Escape offers its dismiss to the nearest one, and a disabled one would
    stop it there.
  - While an input method is composing, the arrow keys move nothing here, and
    Escape neither closes the popover nor reaches the app's Escape (the input
    method has already received it); the composition is never touched.
  - Choosing a saved search takes focus from the field, so the popover does
    not reopen over the results the load shows. The popover's height is
    bounded by the room above the window's own keyboard inset, and is worked
    out again whenever the window's metrics change (a keyboard that appears
    after the popover opened).
  - Disabled while Online search is on. A saved search this version cannot
    read is not listed there.
- **The Collection's ⋮ menu**: **Save this search…** (while a query is set,
  `CollectionPanelState.hasQuery`; the dialog says what is kept of a
  calling-history window, a chosen date as whole months back from today; a
  search over the format's limits, or one past `savedSearchMaxCount`, is
  refused with a message). While a saved search is loaded: **Update "…"**,
  enabled only once the panel's saved form differs from the form it had when
  loaded or last saved; **Save as a new search…** in place of Save this
  search…; **Rename "…"…**, which renames the stored search and does not save
  the panel's edits; **Delete "…"**. The screen keeps which search is loaded
  (`_loadedSearch`); clearing the search forgets it, and the entries go. The
  picker has no ⋮ menu: it only loads.
- **Settings ▸ Collection ▸ Saved searches**
  (`app/lib/src/screens/settings/collection_section.dart`, after the
  **Dances** group that moved there from General): every saved search, with
  Rename and Delete, and those this version cannot read last under **Needs
  attention**, explained and deletable. No Update there: it needs a panel.

**Writes re-read first.** Update, Rename and Delete read the stored search
again before writing (`SavedSearchActions._storedNow`): Update keeps the name
stored now, Rename keeps the content stored now, and a search deleted
meanwhile (in Settings, or by sync) is refused with a message and forgotten,
never brought back. The Collection reads its loaded search again, and Settings
▸ Collection its list, each time its destination is shown again (`isActive`,
passed down from the app shell, which keeps every destination mounted).

**Delete** follows the app's rule: `confirmDeleteIfEnabled`, then Undo
(`showUndoSnackBar`). The Undo writes the stored value back exactly as it was
read before the delete (`SettingsRepository.set` on the tombstoned key, which
revives it), so a value this version cannot read comes back byte for byte. A
delete that a registered dependent refuses (`SavedSearchInUse`) shows a message
listing each use and deletes nothing. The check and the removal run in one
transaction (#2529); a dependent that starts using a saved search checks that
it is stored (`isSavedSearchStored`) in its own write's transaction, and
throws `SavedSearchGone` when it is not.

**Loading** reads one `SavedSearchContext` (`readSavedSearchContext`,
`app/lib/src/search/saved_search_context.dart`): one read each of the live tags,
authors, sources, levels, venues, figures of your own and custom field
definitions, the merge aliases from one `SyncLocalRepository.aliasMaps()`, and
the host's live Calling history settings (the picker adds the program being
built). Then `resolveSavedSearch`:

- a `ResolvedFilter` is applied through the host's one entry point
  (`DanceListCommands.applyPanelState`; in the picker a
  `CollectionPanelRequest` held in a field), which never writes the last-used
  sort;
- an `UnresolvableSavedSearch` is **still applied, whole**: the spec's own
  panel state, read through the aliases, so nothing is dropped. The host shows
  a lasting notice naming each missing thing ("The tag Bouncey, which was
  deleted"; the name comes from the tombstoned record,
  `CompendiumRepositories.deletedRecordNames`, or "A tag that was deleted" when
  this device never knew it), and the user removes each criterion themselves.
  A Filters criterion on a deleted custom field is left out by
  `buildCollectionFilter`, so the notice also says that one is not in the
  results. The Filters panel gives each criterion on a deleted custom field,
  or on one whose type changed, a removable chip of its own (named from the
  load's missing references, or the live field), as it does a deleted tag or
  level. There is no "open anyway" step: the notice is what keeps the load
  from being silent.

Both hosts take "today" from a `SearchClock` (`DanceListScreen.clock`,
`CollectionPicker.clock`) through `calendarDayAt`, for the filter, for the
context and for saving, and never from `DateTime.now()`:
`app/test/search/host_today_source_test.dart` scans for it.

## Performance

Target (from [storage.md](storage.md)): **< 50 ms** for a representative query
over **20k dances** (TCB scale) on tablet-class hardware, with no full-table
in-memory scans.

- The design meets this by construction. Most predicates are a `dances`
  column compare or an `id IN` subquery; the one over
  `dance_figures` is served by the `(move, section)` index and the
  `{dance_id, idx}` primary key. `CalledFilter` and `CustomFieldFilter` are an
  `EXISTS` tested per dance, over rows indexed by `dance_id`. `figures_json` is never parsed at query time.
- `json_extract` on `params_json` is evaluated only for figure rows already
  narrowed by the indexed `(move, section)` predicate, keeping it off the hot
  path.

**CI benchmark harness**
(`packages/compendium_core/benchmark/search_benchmark.dart`, run in CI):

1. **Fixture generator**: build ~20k synthetic dances with realistic figure
   counts (≈8–12 figures each) and varied moves/sections/authors/tags/custom
   fields, into an on-disk SQLite DB (not in-memory, to reflect real I/O).
   Deterministic seed so runs are comparable.
2. **Query set**: a handful of representative trees — a bare `FullTextFilter`, a
   single facet, a multi-facet `AndFilter`, a `FigureFilter` leaf with a param+section, and
   a `ThenFilter` sequence — each executed after a warm-up. Today three of
   these match no dance, so their timings do not cover a search that finds
   something: the bare `FullTextFilter`, because the fixture leaves
   `dance_substring_fts` empty; the `ThenFilter`, because it leaves
   `dance_figures.group_idx` at 0; and the `AndFilter`, because every
   third dance is a contra and those are the ones the fixture gives no tag.
3. **Assertion**: measure median wall-clock per query; assert median **< 50 ms**
   (`failMedianMs`). Report timings in CI output.
4. **Location & gating**: runs on Ubuntu in the `core-tests` job of
   [_checks.yml](../../.github/workflows/_checks.yml). A median at or over the
   target fails the build; the reported medians are the earlier signal of a
   regression.

The picker's **Suggested** order (#2343) is not a query: it ranks the results
a query returned, off the UI thread. Its benchmark case and timing are in
[suggestions.md](suggestions.md#performance).

## Open questions

Flagged for coordinator/user input before 3.2b. 3.2b and 3.2c have since
shipped (see [Delivery](#delivery)); the list is kept as the record of what
was asked. `ThenFilter` takes `FigureQuery` operands, as Q1 recommends.

1. **`ThenFilter` operand grammar** *(want input)*. This doc recommends `ThenFilter`
   operands are `FigureQuery` (figure leaves + `FigureAnd`/`FigureOr`/
   `FigureNot`), **not** arbitrary `DanceFilter` and **not** nested `ThenFilter`.
   Metadata/`FullTextFilter` under `ThenFilter` has no per-position meaning and would force
   a much heavier compile. Confirm this restriction is acceptable, or specify
   the intended semantics if metadata-in-sequence is wanted.
2. **`NotFilter` semantics** *(want input)*. Recommended: dance-level `NotFilter(child)` =
   boolean `NOT (<child>)`; `FigureNot(leaf)` at dance level = `NOT EXISTS`
   ("no figure matches"). Note the subtlety that `NotFilter(FigureFilter(x))` (dance has no
   x) and `FigureFilter` under a De Morgan expansion behave differently around
   `EXISTS`/`NOT EXISTS`; confirm the "no figure matches" reading is what users
   expect. *(2026-12-22: it shipped with that reading, compiled as
   `id NOT IN (SELECT …)` rather than `NOT EXISTS`; see
   [Structural](#structural-figurefilter--figureleaf) above.)*
3. **Custom-field operator set** *(confirm)*. Proposed per-type operators are in
   the AST table. Open: should `text` support `startsWith`/regex? Should
   `number` `between` be inclusive (proposed: yes, `BETWEEN`)? Should `choice`
   `in` be offered in v1 UI or deferred?
4. **Section-label format** *(low risk)*. Reuse `PhraseStructure.labels`
   (`A1 A2 B1 B2 …`) verbatim as the `section` string. Non-standard structures
   (`6*8*2`) yield `A1 A2 B1 …` per the existing `labels` rule. Confirm no
   separate canonical section vocabulary is wanted.
5. **Mixing `FullTextFilter` with structural leaves** *(confirm)*. Freely allowed
   under `AndFilter`/`OrFilter` at dance level (each compiles independently); disallowed
   **inside `ThenFilter`** per Q1. Confirm.
6. **`bm25` relevance vs. metadata sort** *(settled for v1)*. Relevance ordering
   is offered only for a bare short Omni `FullTextFilter`; scoped,
   long-substring, and other trees use the fixed sort allow-list. A blended
   ranking can be revisited later.
7. **Multi-tag facet semantics** *(decided, FIND-14)*. When the user picks
   several tags in the Tag facet: AND (has all) or OR (has any)? First shipped
   as OR. The maintainer's 2026-10-30 decision on FIND-14 (entry R2-tag-tap in
   `docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-30.md`) made it
   the user's choice: an **All tags / Any tag** toggle shown once two tags are selected,
   **All tags** by default each time a second tag is added, later tags keeping
   the current choice. The facet's **Untagged** chip (issue #1422) stays an OR
   alternative in either mode, so `Untagged` + `TagA` + `TagB` under **All
   tags** lists untagged dances plus dances with both tags, and the group still
   ANDs with every other facet. The choice is session state, like every facet
   selection; only a saved search stores it.
8. **Migration rebuild wiring** *(implementation, 3.2b)*. Whether the v2
   backfill runs `rebuildAllDerived()` from within `onUpgrade` (needs
   repository/taxonomy access) or via inline SQL + a post-open integrity pass.
   No user-facing behaviour difference; noted so 3.2b picks the cleaner wiring.

## Delivery

Both follow-ups have shipped: **3.2b** (core — `DanceFilter`/`FigureQuery`,
`FilterCompiler`, the v2 migration, the benchmark, `search(DanceFilter)`) and
**3.2c** (app — FTS bar, facet chips, Advanced tree builder). See
`ROADMAP-archive.md` item 3.2.

## Future leaves (CC parity backfill, Phase 4b in ROADMAP-archive.md)

*Not part of 3.2; recorded so the AST/compiler grow consistently when the
dance-model backfill lands (design/domain-model.md "CC parity backfill").*

- Optional `composedOn`/`revisedOn` become scalar leaves + sort keys if those
  land as core columns rather than custom fields. *Update:* both landed as
  `Dance` fields; `composedOn` is a sort key (`SearchSort.composedOn`), and
  neither has a filter leaf.
