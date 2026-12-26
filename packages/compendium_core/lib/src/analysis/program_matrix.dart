/// The programming matrix (figures × dances) — CC's Elements matrix, but
/// **derived for free** from the structured [Dance.figuresSource] we already
/// store rather than a manually ticked checklist (CC's failure mode).
///
/// Pure, Flutter-free, and unit-tested: the UI (`ProgramMatrixTable` in the
/// app) is a thin renderer over this model. Columns are the moves actually
/// present across the given dances; each cell records whether a dance uses a
/// move.
///
/// Three independent highlights are derived:
///  * **Dance's first figure** (per row): the move each dance *opens* with
///    ([MatrixRow.firstMoveId] / [MatrixRow.isFirst] / [ProgramMatrix.isFirst]).
///    This mirrors Caller's Companion's per-dance "First figure" field.
///  * **Program debut** (per column): the first dance in program (row) order
///    whose figures contain that move *anywhere* — "this move is introduced
///    here" ([ProgramMatrix.isProgramDebut]). A move used by several dances is
///    a debut only on the earliest row; the collapsed custom column debuts on
///    its first appearance too.
///  * **Same-figure collision** (per cell): the move repeats in a
///    *strictly-adjacent* dance (the row immediately above or below in program
///    order — or, where a slot has alternates, any dance that could be called
///    directly before or after it, see [MatrixRow.alternateGroup]), and never
///    across a break: rows in different numbered [MatrixRow.section]s are not
///    neighbours — the repeat a caller wants to reconsider
///    ([ProgramMatrix.isCollision]). Positions are derived from cumulative
///    **effective** beats ([Taxonomy.effectiveParams], so figures with no
///    explicitly-stored count still land correctly) and threaded through
///    [MatrixRow.phraseLabelsByMove] / [MatrixRow.beatSpansByMove]; the
///    un-comparable custom column never collides, while a figure of your own's
///    column (#1023) collides like a built-in move's. [ProgramMatrix.collisionMode]
///    (issue #962) selects which of two comparisons decides a collision:
///     * [MatrixCollisionMode.exactBeats] (the default): the move's beat
///       *span* actually overlaps between the two dances — guards against,
///       say, one dance's 8-count swing and another's 10-count swing landing
///       in the same named phrase without their beats overlapping at all.
///     * [MatrixCollisionMode.phrase]: the move merely *starts* in the same
///       named phrase (A1/A2/B1/B2…) — the original (#582) behaviour, kept as
///       an opt-in via the "exact beat overlap" setting.
library;

import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../dialect/dialect.dart';
import '../dialect/renderer.dart';
import '../model/dance.dart';
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/figure_source.dart';
import '../model/formation.dart';
import '../model/phrase_structure.dart';
import '../model/program.dart';
import '../model/step_marks.dart';
import '../model/tune_place.dart';
import '../search/title_sort_key.dart' show foldForTitleMatch;
import '../taxonomy/taxonomy_registry.dart';
import '../taxonomy/move_def.dart' show MoveAlias;
import '../taxonomy/taxonomy.dart';
import '../taxonomy/user_figure_use.dart';
import 'matrix_column_config.dart';

/// What kind of move a [MatrixColumn] represents, so the UI can label and
/// order it appropriately.
enum MatrixColumnKind {
  /// A move found in the taxonomy — labelled via its `MoveDef`/dialect.
  known,

  /// A move id not present in the taxonomy — labelled with its raw id so
  /// nothing is silently dropped (mirrors the renderer's unknown-move fallback).
  unknown,

  /// The single collapsed column for custom (free-text) figures. Custom moves
  /// are un-taxonomised and can't be reliably compared, so they share one
  /// column; only a use of a figure of your own that renders live gets a
  /// [userFigure] column instead (#1023). First-figure highlighting still works when a dance opens custom.
  custom,

  /// A sub-column of a move that is split by one of its params so callers can
  /// see variety at a glance: `swing`, `allemande`, and `chain` are split by
  /// role (`who`) — `swing` additionally by its `prefix` (none/balance/
  /// meltdown) — and `hey` by length (issue #933). The column's
  /// [MatrixColumn.moveId] is a compound key (`<baseMoveId>:<variant>`, e.g.
  /// `swing:partner`, `swing:partner:balance`, `allemande:larks`, `hey:full`);
  /// the parent move and the variant are carried in [MatrixColumn.baseMoveId]
  /// / [MatrixColumn.variant] so the label function can render the header.
  split,

  /// A user-defined [ParameterizedColumn] (issue #935) — a specific figure
  /// captured with priority over the built-in columns (Phase 4). Its
  /// [MatrixColumn.moveId] is the opaque `param:<uuid>` id; it has no built-in
  /// label, so [matrixColumnLabel] renders its header from
  /// [MatrixColumnConfig.renames]. Defined in Phase 2; routing is Phase 4.
  parameterized,

  /// A user-defined [CompoundColumn] (issue #935) — a contiguous figure
  /// sequence flagged per dance (Phase 5). Its [MatrixColumn.moveId] is the
  /// opaque `compound:<uuid>` id, labelled from
  /// [MatrixColumnConfig.renames]. Defined in Phase 2; matching is Phase 5.
  compound,

  /// One figure of your own (#1023): its uses, each of which renders live
  /// from the figure's definition, get a column of their own rather than the
  /// collapsed [custom] one. Its [MatrixColumn.moveId] is
  /// `userFigure:<id>` ([userFigureKeyFor]) and its [MatrixColumn.label] is
  /// the figure's name when the matrix was built.
  userFigure,
}

/// The parent move id for [swingColumnKey]-style split columns.
const String swingMoveId = 'swing';

/// The parent move id for [heyColumnKey]-style split columns.
const String heyMoveId = 'hey';

/// The parent move id for [allemandeColumnKey]-style split columns
/// (issue #933).
const String allemandeMoveId = 'allemande';

/// The parent move id for [chainColumnKey]-style split columns (issue #933).
const String chainMoveId = 'chain';

/// Swing role variants in header order: [swingBaselineVariants] first (always
/// shown for swing — see [buildProgramMatrix]'s baseline behaviour), then the
/// present-only variants shared by swing, allemande, and chain's role split.
/// Anything not mapped lands in `other` so nothing is silently dropped.
const List<String> swingBaselineVariants = ['partner', 'neighbor'];
const List<String> _roleGroupPresentOnlyVariants = [
  'larks',
  'robins',
  'shadow',
  'ones',
  'twos',
  'corners',
  'same',
  'other',
];
const List<String> _swingVariantOrder = [
  ...swingBaselineVariants,
  ..._roleGroupPresentOnlyVariants,
];

/// Role-group variant order for [allemandeMoveId] / [chainMoveId] split
/// columns (issue #933): present-only — unlike swing (which appears in nearly
/// every dance and so gets a fixed partner/neighbor baseline), most programs
/// use zero or one allemande/chain role, so neither is a baseline here.
/// `partner`/`neighbor` still come first when present, for the same
/// left-to-right reading order as swing.
const List<String> _roleVariantOrder = [
  ...swingBaselineVariants,
  ..._roleGroupPresentOnlyVariants,
];

/// Hey length variants in header order (both present-only — no baseline).
const List<String> _heyVariantOrder = ['half', 'full'];

/// Swing's `prefix` variants that get their own sub-column, in header order.
/// `none` is NOT here — it folds into the bare role column (`swing:<role>`),
/// unchanged from before issue #933's split, so every pre-existing
/// `swing:<role>`-keyed assertion keeps testing exactly what it tested.
const List<String> _swingPrefixVariantOrder = ['balance', 'meltdown'];

/// Maps a dancer-set `who` value to its role-group variant, shared by swing,
/// allemande, and chain's role split (issue #933 mirrors swing/hey's existing
/// split mechanism onto allemande/chain). Callers pass the ALREADY-resolved
/// effective value (taxonomy default / alias pin folded in via
/// [Taxonomy.effectiveParams]) — this function does no defaulting of its own.
String _roleVariant(Object? who) {
  switch (who) {
    case 'partners':
      return 'partner';
    case 'neighbors':
      return 'neighbor';
    case 'shadows':
    case 'secondShadows':
      return 'shadow';
    // v40: a role among the previous or next neighbours is still that role
    // (`N2 Women chain` is a robins chain), so it shares the role's column.
    case 'role1s' || 'prevRole1s' || 'nextRole1s':
      return 'larks';
    case 'role2s' || 'prevRole2s' || 'nextRole2s':
      return 'robins';
    case 'ones':
      return 'ones';
    case 'twos':
      return 'twos';
    case 'firstCorners':
    case 'secondCorners':
    case 'thirdCorners':
      return 'corners';
    case 'sameRoles':
      return 'same';
    default:
      return 'other';
  }
}

/// Maps a hey's `length` value (defaulting to the taxonomy default `half` when
/// unset) to its length-group variant. Mirrors the taxonomy's own `paramBeats`
/// grouping: {lessThanHalf, half} → half (8 beats); {betweenHalfAndFull, full}
/// → full (16 beats).
String _heyLengthVariant(Object? length) {
  switch (length) {
    case 'betweenHalfAndFull':
    case 'full':
      return 'full';
    default:
      return 'half';
  }
}

/// Normalizes a swing's `prefix` value to a split-column suffix, or `null` for
/// `none` (folds into the bare role column). An unrecognized/missing value is
/// treated as `none`, matching the taxonomy default.
String? _swingPrefixVariant(Object? prefix) {
  switch (prefix) {
    case 'balance':
      return 'balance';
    case 'meltdown':
      return 'meltdown';
    default:
      return null;
  }
}

/// Compound column key for a swing of the given [who] role and [prefix]
/// (`none`/`balance`/`meltdown`, defaulting to `none` when omitted or
/// unrecognized — issue #933). A `none` prefix folds into the bare role
/// column (`swing:<role>`); `balance`/`meltdown` widen it to
/// `swing:<role>:<prefix>`. Defaults [who] to `partners` — the taxonomy's own
/// default for `swing.who` — when omitted.
String swingColumnKey(Object? who, [Object? prefix]) {
  final role = _roleVariant(who ?? 'partners');
  final prefixVariant = _swingPrefixVariant(prefix);
  return prefixVariant == null
      ? '$swingMoveId:$role'
      : '$swingMoveId:$role:$prefixVariant';
}

/// Compound column key for a hey of the given [length].
String heyColumnKey(Object? length) =>
    '$heyMoveId:${_heyLengthVariant(length)}';

/// Compound column key for an allemande of the given [who] role (issue #933).
/// Defaults to `neighbors` — the taxonomy's own default for `allemande.who`
/// — when [who] is omitted.
String allemandeColumnKey(Object? who) =>
    '$allemandeMoveId:${_roleVariant(who ?? 'neighbors')}';

/// Compound column key for a chain of the given [who] role (issue #933).
/// Defaults to `role2s` — the taxonomy's own default for `chain.who` — when
/// [who] is omitted.
String chainColumnKey(Object? who) =>
    '$chainMoveId:${_roleVariant(who ?? 'role2s')}';

/// One column of the matrix: a move (or the collapsed custom bucket).
@immutable
class MatrixColumn {
  const MatrixColumn({
    required this.moveId,
    required this.kind,
    this.baseMoveId,
    this.variant,
    this.label,
  }) : assert(
         (kind == MatrixColumnKind.split) == (baseMoveId != null),
         'split columns require baseMoveId; non-split columns must omit it',
       ),
       assert(
         (baseMoveId != null) == (variant != null),
         'baseMoveId and variant are set together or not at all',
       ),
       assert(
         (kind == MatrixColumnKind.userFigure) == (label != null),
         'a figure of your own\'s column carries its name; no other does',
       );

  /// Canonical move id, an unknown raw id, [customMove] for the custom bucket,
  /// or a compound `<baseMoveId>:<variant>` key for a [MatrixColumnKind.split]
  /// column.
  final String moveId;
  final MatrixColumnKind kind;

  /// For [MatrixColumnKind.split] columns, the parent move id (`swing`/`hey`);
  /// `null` for every other kind.
  final String? baseMoveId;

  /// For [MatrixColumnKind.split] columns, the variant token (e.g. `partner`,
  /// `full`); `null` for every other kind.
  final String? variant;

  /// For a [MatrixColumnKind.userFigure] column, the figure's name, read
  /// from the catalog the matrix was built with, so a header needs no
  /// catalog of its own; `null` for every other kind.
  final String? label;

  bool get isCustom => kind == MatrixColumnKind.custom;
  bool get isSplit => kind == MatrixColumnKind.split;

  @override
  bool operator ==(Object other) =>
      other is MatrixColumn &&
      other.moveId == moveId &&
      other.kind == kind &&
      other.baseMoveId == baseMoveId &&
      other.variant == variant &&
      other.label == label;

  @override
  int get hashCode => Object.hash(moveId, kind, baseMoveId, variant, label);

  @override
  String toString() => 'MatrixColumn($moveId, ${kind.name})';
}

const SetEquality<String> _setEq = SetEquality<String>();
const MapEquality<String, Set<String>> _phraseMapEq =
    MapEquality<String, Set<String>>(values: _setEq);
const ListEquality<BeatSpan> _beatSpanListEq = ListEquality<BeatSpan>();
const MapEquality<String, List<BeatSpan>> _beatSpanMapEq =
    MapEquality<String, List<BeatSpan>>(values: _beatSpanListEq);

/// A figure's cumulative-beat extent within a dance: `[start, start + beats)`.
/// [beats] is the figure's **effective** beat count ([Taxonomy.effectiveParams]),
/// so a figure with no explicitly-stored count still carries a real span.
/// [beats] may be `0` (e.g. `form_long_waves`, a bare formation label, or the
/// later clause of a `;` line, #2602) — such a figure is compared as a single
/// **point** rather than an empty range: the beat just before [start] (beat 0
/// when [start] is 0), as it is danced at the tail of the figure before it, or
/// [start] itself where it [opens] there (see [overlaps]).
@immutable
class BeatSpan {
  const BeatSpan(this.start, this.beats, {this.opens = false})
    : assert(start >= 0, 'start must be >= 0'),
      assert(beats >= 0, 'beats must be >= 0'),
      assert(!opens || beats == 0, 'only a figure with no beats opens');

  /// Cumulative beat offset at which the figure starts (0-based).
  final int start;

  /// The figure's effective beat length. May be 0 (see class doc).
  final int beats;

  /// Whether an author's label, or the passage left out of the count that it
  /// opens, puts a figure with no beats at [start] itself, not at the tail of the
  /// figure before it ([TunePlace.opens]). False at beat 0, where it makes no
  /// difference.
  final bool opens;

  /// Whether this span overlaps [other] under the exact-beat-overlap rule
  /// (issue #962): half-open range intersection for two non-zero-length spans;
  /// a zero-length span is treated as a **point** ([_point]) that must fall
  /// within (or equal, for two zero-length spans) the other span.
  ///
  /// The point is the beat before [start]: a zero-beat figure is danced at
  /// the tail of the figure before it, as [TunePlace.labelAt] counts one at a
  /// phrase boundary (by the phrase that just ended), so at a boundary the two
  /// collision modes agree on its side of it. One that [opens] is at [start],
  /// for the same reason. A `;` line's later clause at the
  /// end of its line collides with a figure that ends there, not with one that
  /// starts there (#2602). Inside a phrase this is finer than the phrase
  /// check, as exact-beat mode always is. A point at beat 0 is beat 0, so it is
  /// also the point of one at beat 1 (after a one-beat figure).
  bool overlaps(BeatSpan other) {
    if (beats == 0 && other.beats == 0) return _point == other._point;
    if (beats == 0) {
      return other.start <= _point && _point < other.start + other.beats;
    }
    if (other.beats == 0) {
      return start <= other._point && other._point < start + beats;
    }
    return start < other.start + other.beats && other.start < start + beats;
  }

  /// The beat a zero-length span occupies: the one before [start], or 0, or
  /// [start] where it [opens].
  int get _point => start > 0 && !opens ? start - 1 : start;

  @override
  bool operator ==(Object other) =>
      other is BeatSpan &&
      other.start == start &&
      other.beats == beats &&
      other.opens == opens;

  @override
  int get hashCode => Object.hash(start, beats, opens);

  @override
  String toString() => 'BeatSpan($start, +$beats${opens ? ', opens' : ''})';
}

/// Which comparison decides a same-figure collision between two
/// strictly-adjacent dances (issue #962). See [ProgramMatrix.isCollision].
enum MatrixCollisionMode {
  /// The move's beat span actually overlaps between the two dances. The
  /// default: guards against e.g. one dance's 8-count swing and another's
  /// 10-count swing landing in the same named phrase without their beats
  /// overlapping at all.
  exactBeats,

  /// The move merely starts in the same named phrase (A1/A2/B1/B2…) in both
  /// dances — the original (#582) behaviour, now opt-in.
  phrase,
}

/// One row of the matrix: a dance and the moves it contains.
@immutable
class MatrixRow {
  MatrixRow({
    required this.danceId,
    required this.title,
    required this.firstMoveId,
    required Set<String> presentMoveIds,
    Map<String, Set<String>> phraseLabelsByMove = const {},
    Map<String, List<BeatSpan>> beatSpansByMove = const {},
    this.section,
    this.alternateGroup,
    this.formation = const Formation(FormationShape.dupleImproper),
  }) : presentMoveIds = Set.unmodifiable(presentMoveIds),
       phraseLabelsByMove = Map.unmodifiable({
         for (final entry in phraseLabelsByMove.entries)
           entry.key: Set.unmodifiable(entry.value),
       }),
       beatSpansByMove = Map.unmodifiable({
         for (final entry in beatSpansByMove.entries)
           entry.key: List<BeatSpan>.unmodifiable(entry.value),
       });

  final String danceId;
  final String title;

  /// The numbered program section this dance's slot falls in
  /// (see [Program.sectionAtIndex]), or `null` when the program has no break
  /// or the slot itself is a break. Drives the ordinal badge on the matrix row
  /// header, and decides adjacency for [ProgramMatrix.isCollision]: dances in
  /// different sections are separated by a break and never neighbours.
  final int? section;

  /// The alternate group this row's slot belongs to (see
  /// [Program.alternateGroupsForSlots]), or `null` when the matrix was built
  /// without group information (`buildProgramMatrix`'s `alternateGroups` was
  /// omitted). `null` is not "a slot with no alternates": a slot alone in its
  /// group still carries an integer id. A `null` row is treated as a group of
  /// one, so it is compared with the row above and below.
  /// Rows sharing a group are mutually exclusive choices for one program
  /// position — a primary and its alternates — so they are never danced in
  /// sequence. [ProgramMatrix.isCollision] never compares rows of one group and
  /// instead compares every row of a group with every row of the groups
  /// immediately before and after it.
  final int? alternateGroup;

  /// Column key of the dance's FIRST figure (the first-figure highlight), or
  /// `null` when the dance has no figures. Custom first figures use
  /// [customMove]. When non-null it is always contained in [presentMoveIds].
  final String? firstMoveId;

  /// Column keys (see [columnKeyForFigure]) of every move present in the dance.
  final Set<String> presentMoveIds;

  /// For each comparable move (column key) present in the dance, the set of
  /// phrase labels (A1/A2/B1/B2…) in which that move *starts*. Positions are
  /// derived from cumulative **effective** beats (taxonomy defaults folded in
  /// via [Taxonomy.effectiveParams]), so a figure whose beat count isn't
  /// explicitly stored still lands in the right phrase. A move used in more
  /// than one phrase carries every label. Drives the phrase-mode collision
  /// check ([ProgramMatrix.isCollision] with [MatrixCollisionMode.phrase]).
  ///
  /// The collapsed [customMove] and compound columns are intentionally
  /// **absent** here: custom (free-text) figures aren't reliably comparable,
  /// and compound columns are per-dance booleans rather than comparable figure
  /// occurrences.
  final Map<String, Set<String>> phraseLabelsByMove;

  /// For each comparable move (column key) present in the dance, every
  /// occurrence's [BeatSpan] (cumulative effective-beat start + length). Drives
  /// the default exact-beat-overlap collision check ([ProgramMatrix.isCollision]
  /// with [MatrixCollisionMode.exactBeats], issue #962). Computed alongside
  /// [phraseLabelsByMove] from the same beat cursor; the collapsed [customMove]
  /// and compound columns are excluded here for the same reason they are
  /// excluded there.
  final Map<String, List<BeatSpan>> beatSpansByMove;

  /// The dance's formation (Becket, 4x4, triplet, …) — surfaced as its own
  /// pinned column in the matrix (#663), never folded into [presentMoveIds]
  /// since it's a per-dance attribute, not a move a dance either does or
  /// doesn't contain.
  final Formation formation;

  bool contains(MatrixColumn column) => presentMoveIds.contains(column.moveId);

  bool isFirst(MatrixColumn column) => firstMoveId == column.moveId;

  @override
  bool operator ==(Object other) =>
      other is MatrixRow &&
      other.danceId == danceId &&
      other.title == title &&
      other.firstMoveId == firstMoveId &&
      other.section == section &&
      other.alternateGroup == alternateGroup &&
      other.formation == formation &&
      _setEq.equals(other.presentMoveIds, presentMoveIds) &&
      _phraseMapEq.equals(other.phraseLabelsByMove, phraseLabelsByMove) &&
      _beatSpanMapEq.equals(other.beatSpansByMove, beatSpansByMove);

  @override
  int get hashCode => Object.hash(
    danceId,
    title,
    firstMoveId,
    section,
    alternateGroup,
    formation,
    _setEq.hash(presentMoveIds),
    _phraseMapEq.hash(phraseLabelsByMove),
    _beatSpanMapEq.hash(beatSpansByMove),
  );
}

/// The derived matrix: [columns] × [rows] with per-cell presence, per-row
/// dance-opening flags, and per-column program-debut flags. Immutable and cheap
/// to rebuild whenever the program's dances change.
@immutable
class ProgramMatrix {
  const ProgramMatrix({
    required this.columns,
    required this.rows,
    this.programDebutRowByMove = const {},
    this.collisionMode = MatrixCollisionMode.exactBeats,
  });

  final List<MatrixColumn> columns;
  final List<MatrixRow> rows;

  /// Which comparison [isCollision] uses (issue #962). Defaults to
  /// [MatrixCollisionMode.exactBeats] — the product default changed by #962;
  /// [MatrixCollisionMode.phrase] restores the original (#582) behaviour via
  /// the "flag exact beat overlap only" setting when the caller turns it off.
  final MatrixCollisionMode collisionMode;

  /// For each move (column key, including [customMove]) present in any dance,
  /// the index of the first [rows] entry — in program order — whose dance
  /// contains that move anywhere. Drives [isProgramDebut]. Moves that no dance
  /// uses are absent from the map.
  final Map<String, int> programDebutRowByMove;

  /// True when the matrix has no columns. Because the partner/neighbor swing
  /// baseline is emitted whenever the program has at least one dance, this is
  /// true only for a program with **no dances** at all — not merely one whose
  /// dances carry no figures. Gates the empty-state (on-screen table and PDF)
  /// and the matrix-export control.
  bool get isEmpty => columns.isEmpty;

  /// Whether [rows]`[rowIndex]` uses [columns]`[colIndex]`.
  bool isPresent(int rowIndex, int colIndex) =>
      rows[rowIndex].contains(columns[colIndex]);

  /// Whether [columns]`[colIndex]` is the dance's opening figure for
  /// [rows]`[rowIndex]` (Caller's Companion "First figure" parity).
  bool isFirst(int rowIndex, int colIndex) =>
      rows[rowIndex].isFirst(columns[colIndex]);

  /// Whether [rows]`[rowIndex]` is where [columns]`[colIndex]`'s move first
  /// appears in program order — its program debut ("introduced here").
  bool isProgramDebut(int rowIndex, int colIndex) =>
      programDebutRowByMove[columns[colIndex].moveId] == rowIndex;

  /// Whether the move at [rows]`[rowIndex]` × [columns]`[colIndex]` is a
  /// **same-figure collision** with a strictly-adjacent dance: the same move
  /// appears in a dance that can be called immediately before OR after this one
  /// in program order — the row above or below, except that a primary and its
  /// alternates ([MatrixRow.alternateGroup]) are one choice for a single
  /// position, and a row in a different numbered [MatrixRow.section] (a break
  /// lies between them) is never a neighbour — under whichever comparison [collisionMode] selects:
  ///
  ///  * [MatrixCollisionMode.exactBeats] (the default, issue #962): the move's
  ///    beat span actually overlaps ([BeatSpan.overlaps]) with an occurrence in
  ///    the neighbouring dance — the beat count itself, not just the named
  ///    phrase it starts in.
  ///  * [MatrixCollisionMode.phrase] (issue #582's original behaviour): the
  ///    move merely *starts* in the same phrase (A1/A2/B1/B2…) as an
  ///    occurrence in the neighbouring dance.
  ///
  /// Adjacency is strictly the previous/next program position in both modes
  /// (issue #582's locked design — not a configurable window). Rows sharing a
  /// [MatrixRow.alternateGroup] are alternatives for one position: they are
  /// never compared with each other (at most one is danced), and each is
  /// compared with every row of the group before and the group after (issue
  /// #1413), because any of them may be the one actually called. Without
  /// groups, every row is its own position, i.e. the previous/next row unless a
  /// break separates them. The collapsed [customMove] and
  /// compound columns never collide in either mode (custom figures aren't
  /// reliably comparable, and compounds are per-dance booleans), because
  /// neither [MatrixRow.phraseLabelsByMove] nor [MatrixRow.beatSpansByMove]
  /// carries them. Returns `false` when the move isn't present in this cell.
  bool isCollision(int rowIndex, int colIndex) {
    final kind = columns[colIndex].kind;
    if (kind == MatrixColumnKind.custom || kind == MatrixColumnKind.compound) {
      return false;
    }
    return isCollisionOnMove(rowIndex, columns[colIndex].moveId);
  }

  /// [isCollision] by the move's column key rather than a column index, for a
  /// row whose moves need not have a column in [columns] (a candidate row
  /// added to a program's rows, as suggestions compare one, #2343). The custom
  /// and compound keys never collide here either: neither
  /// [MatrixRow.phraseLabelsByMove] nor [MatrixRow.beatSpansByMove] carries
  /// them.
  bool isCollisionOnMove(int rowIndex, String moveId) =>
      collidingNeighborRowIndices(rowIndex, moveId).isNotEmpty;

  /// The neighbours ([neighborRowIndices], in that order) whose [moveId]
  /// collides with [rowIndex]'s under [collisionMode]: the rows that make
  /// [isCollisionOnMove] true. Suggestions name the first one in a reason
  /// (#2344), so the dance named is one that really collides, not merely one
  /// that has the move.
  Iterable<int> collidingNeighborRowIndices(int rowIndex, String moveId) =>
      switch (collisionMode) {
        MatrixCollisionMode.exactBeats => _exactBeatCollisions(
          rowIndex,
          moveId,
        ),
        MatrixCollisionMode.phrase => _phraseCollisions(rowIndex, moveId),
      };

  /// The rows [rowIndex] can be danced directly next to, exactly as
  /// [isCollision] compares them: every row of the alternate group before and
  /// after its own, never across a break.
  Iterable<int> neighborRowIndices(int rowIndex) =>
      _neighborRowIndices(rowIndex);

  /// The rows [rowIndex] can be danced directly next to: every row of the
  /// alternate group immediately before its own and every row of the group
  /// immediately after it (see [MatrixRow.alternateGroup]). Rows of its own
  /// group are alternatives to it and are never neighbours. A row with no group
  /// is a group of one, so without groups this is just the row above and below.
  ///
  /// A break separates two dances: a neighbour whose [MatrixRow.section] differs from this row's is dropped when
  /// both are known. A waltz or note between two dances does not separate them;
  /// it shares its neighbours' section, and a `null` section (a program with no
  /// break, or a matrix built without sections) never separates anything.
  Iterable<int> _neighborRowIndices(int rowIndex) => programNeighbourIndices(
    sections: [for (final row in rows) row.section],
    alternateGroups: [for (final row in rows) row.alternateGroup],
    index: rowIndex,
  );

  Iterable<int> _exactBeatCollisions(int rowIndex, String moveId) sync* {
    final here = rows[rowIndex].beatSpansByMove[moveId];
    if (here == null || here.isEmpty) return;
    for (final neighbor in _neighborRowIndices(rowIndex)) {
      final there = rows[neighbor].beatSpansByMove[moveId];
      if (there == null) continue;
      if (here.any((h) => there.any(h.overlaps))) yield neighbor;
    }
  }

  Iterable<int> _phraseCollisions(int rowIndex, String moveId) sync* {
    final here = rows[rowIndex].phraseLabelsByMove[moveId];
    if (here == null || here.isEmpty) return;
    for (final neighbor in _neighborRowIndices(rowIndex)) {
      final there = rows[neighbor].phraseLabelsByMove[moveId];
      if (there != null && here.any(there.contains)) yield neighbor;
    }
  }
}

/// Column key for a [figure] under [taxonomy] and optional [config]: a matching
/// parameterized column captures the figure before the built-in route. A use
/// of a figure of your own in [userFigures] that renders live maps to its
/// figure's `userFigure:<id>` key ([userFigureColumnKeyOf], #1023); every other
/// custom figure maps to
/// [customMove]; `swing` maps to a compound `swing:<role>` key (widened to
/// `swing:<role>:<prefix>` for a `balance`/`meltdown` prefix); `allemande` and
/// `chain` map to `allemande:<role>` / `chain:<role>`; `hey` maps to
/// `hey:<length>` (issue #933 extends the existing swing/hey split mechanism
/// to allemande, chain, and swing's prefix). Every other figure maps to its
/// raw move id — aliases are intentionally NOT resolved for a non-split
/// target, so a "see saw" column stays distinct from "do si do" — EXCEPT when
/// a parameterized column captures the alias's canonical target, or when its
/// target move is itself split, like `meltdown_swing` -> `swing`: reading
/// [Taxonomy.effectiveParams] (which folds the alias's pinned params in)
/// naturally routes it to `swing:<role>:meltdown` instead of a stray column of
/// its own, with no special-case code needed here.
String columnKeyForFigure(
  Figure figure,
  Taxonomy taxonomy, [
  MatrixColumnConfig config = MatrixColumnConfig.empty,
  UserFigureCatalog userFigures = UserFigureCatalog.empty,
]) {
  if (figure.isCustom) {
    return userFigureColumnKeyOf(figure, taxonomy, userFigures) ?? customMove;
  }
  final canonicalId = taxonomy.resolve(figure.move)?.id;
  if (canonicalId != null && config.parameterized.isNotEmpty) {
    final effective = taxonomy.effectiveParams(figure);
    ParameterizedColumn? best;
    var bestSpecificity = -1;
    for (final column in config.parameterized) {
      final constraint = _resolvedConstraint(
        column.baseMove,
        column.params,
        taxonomy,
      );
      if (constraint.move != canonicalId) continue;
      if (_storedApartFrom(figure, column.baseMove, column.params, taxonomy)) {
        continue;
      }
      final matches = constraint.params.entries.every(
        (entry) =>
            effective.containsKey(entry.key) &&
            Taxonomy.pinHolds(effective[entry.key], entry.value),
      );
      if (!matches) continue;
      // Counted on the resolved constraint, so a column saved on an alias
      // ranks as the same column saved on its target with the pin.
      final specificity = constraint.params.length;
      if (specificity > bestSpecificity) {
        best = column;
        bestSpecificity = specificity;
      }
    }
    if (best != null) return best.id;
  }
  switch (canonicalId) {
    case swingMoveId:
      final effective = taxonomy.effectiveParams(figure);
      return swingColumnKey(effective['who'], effective['prefix']);
    case heyMoveId:
      return heyColumnKey(figure.params['length']);
    case allemandeMoveId:
      return allemandeColumnKey(taxonomy.effectiveParams(figure)['who']);
    case chainMoveId:
      return chainColumnKey(taxonomy.effectiveParams(figure)['who']);
    default:
      return figure.move;
  }
}

/// The `userFigure:<id>` column key of [figure] when it is a use of a figure
/// of your own in [userFigures] that renders live, else null (#1023).
///
/// "Renders live" is the test the dance index applies before it keeps a
/// use's reference ([FigureRenderer.renderUserFigureCanonical]), so a use
/// the "has figure" search would not find is not counted in its figure's
/// column either: a detached use, one whose figure was deleted, or one with
/// an argument the figure no longer takes stays in the custom column.
String? userFigureColumnKeyOf(
  Figure figure,
  Taxonomy taxonomy,
  UserFigureCatalog userFigures,
) {
  if (userFigures.isEmpty) return null;
  final use = userFigureUseOf(figure);
  if (use == null) return null;
  final renderer = FigureRenderer(taxonomy, userFigures: userFigures);
  if (renderer.renderUserFigureCanonical(figure) == null) return null;
  return userFigureKeyFor(use.id);
}

/// A column's base [move] and [params] as a constraint on the move it
/// resolves to. A move is its own constraint. An alias constrains its target
/// with its pinned params as well as [params], so a column saved on
/// `long_lines` while it was a move (before taxonomy v39) still matches long
/// lines, now an alias of `forward_and_back`, and not other formations.
({String move, Map<String, Object?> params}) _resolvedConstraint(
  String move,
  Map<String, Object?> params,
  Taxonomy taxonomy,
) {
  final alias = taxonomy.aliases[move];
  if (alias == null) {
    // The target of a listed alias's pair whose own default is not the pin
    // (`pass_through`, whose `passType` is `through` unless it is a pass by,
    // taxonomy v40) constrains that param to its default too: a column on
    // pass through counts pass throughs, as it did while pass by was a move
    // of its own. A forward and back's default is its alias's pin, so a
    // column on it still leaves the formation open.
    for (final listed in taxonomy.aliases.values) {
      if (!listed.listedAsMove ||
          listed.targetMove != move ||
          listed.inversePairId != move ||
          listed.pinnedParams.length != 1) {
        continue;
      }
      final MapEntry(:key, value: pin) = listed.pinnedParams.entries.single;
      final own = taxonomy.moves[move]?.params[key]?.defaultValue;
      if (own != pin && !params.containsKey(key)) {
        return (move: move, params: {key: own, ...params});
      }
    }
    return (move: move, params: params);
  }
  return (move: alias.targetMove, params: {...alias.pinnedParams, ...params});
}

/// Whether [figure], stored under an alias listed as a move whose pair pins
/// more than one param (`balance_the_ring`, taxonomy v41, #2809), is kept
/// out of a constraint on that alias's target [move]: a column on `balance`
/// counts balances, as it did while balance the ring was a move of its own.
/// [_resolvedConstraint] does the same for a pair on one param by adding the
/// target's own default (a pass through's `passType`); with several pins
/// there is no one value to add. A constraint that holds every pin
/// ([_constraintHoldsPins]) still counts the figure, as one on the alias
/// itself does.
bool _storedApartFrom(
  Figure figure,
  String move,
  Map<String, Object?> params,
  Taxonomy taxonomy,
) {
  final alias = taxonomy.aliases[figure.move];
  if (alias == null ||
      !alias.listedAsMove ||
      alias.targetMove != move ||
      alias.inversePairId != move ||
      alias.pinnedParams.length < 2) {
    return false;
  }
  return !_constraintHoldsPins(alias, params, taxonomy);
}

/// Whether a constraint's [params] on [alias]'s target are that alias: it
/// states at least one pin, and each pin is stated at its value or left at
/// the target's own default. A column on balance by everyone in a ring
/// leaves the hand unstated, as `balance_the_ring` pins it (taxonomy v41),
/// and is that alias; one on forward and back that leaves the formation
/// unstated is not long lines, though long lines is its default.
bool _constraintHoldsPins(
  MoveAlias alias,
  Map<String, Object?> params,
  Taxonomy taxonomy,
) {
  final target = taxonomy.moves[alias.targetMove];
  var stated = false;
  for (final MapEntry(:key, value: pin) in alias.pinnedParams.entries) {
    if (params.containsKey(key)) {
      if (!Taxonomy.pinHolds(params[key], pin)) return false;
      stated = true;
    } else if (!Taxonomy.pinHolds(target?.params[key]?.defaultValue, pin)) {
      return false;
    }
  }
  return stated;
}

/// A column constraint ([ParameterizedColumn.baseMove] and params, or a
/// [StepMatcher]'s) as it is saved: one on [move] that states the value an
/// alias of it listed as a move pins ([MoveAlias.listedAsMove]) is saved on
/// that alias without the pin, the inverse of [_resolvedConstraint]. So a
/// column on forward and back in long lines is saved on `long_lines`, which a
/// build before taxonomy v39 reads, where `forward_and_back` and `formation`
/// would match nothing. A constraint that leaves the param unstated is kept:
/// it is not a long lines column.
({String move, Map<String, Object?> params}) savedMatrixConstraint(
  String move,
  Map<String, Object?> params,
  Taxonomy taxonomy,
) {
  for (final alias in taxonomy.aliases.values) {
    if (!alias.listedAsMove || alias.targetMove != move) continue;
    if (alias.pinnedParams.isEmpty ||
        !_constraintHoldsPins(alias, params, taxonomy)) {
      continue;
    }
    return (
      move: alias.id,
      params: taxonomy.withoutListedAliasPins(alias.id, params),
    );
  }
  return (move: move, params: params);
}

bool _stepMatchesFigure(Figure figure, StepMatcher step, Taxonomy taxonomy) {
  final canonicalId = taxonomy.resolve(figure.move)?.id;
  final constraint = _resolvedConstraint(step.move, step.params, taxonomy);
  if (canonicalId != constraint.move) return false;
  if (_storedApartFrom(figure, step.move, step.params, taxonomy)) return false;
  final effective = taxonomy.effectiveParams(figure);
  return constraint.params.entries.every(
    (entry) =>
        effective.containsKey(entry.key) &&
        Taxonomy.pinHolds(effective[entry.key], entry.value),
  );
}

bool _containsCompoundRun(
  List<Figure> figures,
  CompoundColumn compound,
  Taxonomy taxonomy,
) {
  final steps = compound.steps;
  if (steps.length < 2 || steps.length > figures.length) return false;
  for (var start = 0; start <= figures.length - steps.length; start++) {
    var matches = true;
    for (var offset = 0; offset < steps.length; offset++) {
      if (!_stepMatchesFigure(
        figures[start + offset],
        steps[offset],
        taxonomy,
      )) {
        matches = false;
        break;
      }
    }
    if (matches) return true;
  }
  return false;
}

/// Effective beat length of [figure] under [taxonomy], for phrase math: the
/// figure's explicit/alias-pinned `beats`, else the move's `paramBeats`/spec
/// default, else the neutral unknown-move fallback ([Taxonomy.effectiveParams]).
/// A move that legitimately carries no beat cost (absent from `effectiveParams`)
/// contributes 0. Never negative. This is the phrase-safe counterpart to raw
/// [Figure.beats], which reads 0 for any figure whose count wasn't stored. A
/// stored 0 counts 0: an importer, or a shorthand seeded from an insert button,
/// stores it on the later clauses of a `;` line, whose count rides on the
/// first clause (issue #2602).
int _effectiveBeats(Taxonomy taxonomy, Figure figure) {
  final beats = taxonomy.effectiveParams(figure)['beats'];
  return beats is int && beats > 0 ? beats : 0;
}

MatrixColumn _splitColumn(String baseMoveId, String variant) => MatrixColumn(
  moveId: '$baseMoveId:$variant',
  kind: MatrixColumnKind.split,
  baseMoveId: baseMoveId,
  variant: variant,
);

/// One dance routed into matrix columns: its [MatrixRow], the column keys it
/// adds to the matrix's columns (every routed key but [customMove] and a
/// routed key that names a compound, plus every compound sequence it
/// contains), whether it has a custom figure, and which partner/neighbor swing
/// baseline columns a plain swing of it would fill.
typedef _RoutedDance = ({
  MatrixRow row,
  Set<String> columnKeys,
  bool hasCustom,
  Set<String> plainSwingBaselineCandidates,
});

/// The figures of [dance] as the matrix reads them: its whole list, since a
/// heading or a comment ends a passage left out of the count ([TuneWalk]), and
/// in a free-form square with no phrase labels, which it keeps but doesn't show
/// (ADR-014 §5). Empty where the transcription can't be decoded.
List<Figure> matrixFiguresOf(Dance dance) => switch (dance.figuresSource) {
  DecodedFigures(:final figures) when dance.isFreeForm => [
    for (final figure in figures)
      figure.withStepMarks(uncounted: figure.isUncounted),
  ],
  DecodedFigures(:final figures) => figures,
  UnreadableFigures() => const [],
};

_RoutedDance _routeDance(
  Dance dance,
  Taxonomy tax,
  MatrixColumnConfig config,
  UserFigureCatalog userFigures, {
  int? section,
  int? alternateGroup,
}) => _routeFigures(
  danceId: dance.id,
  title: dance.title,
  structure: dance.phraseStructure,
  danceFigures: matrixFiguresOf(dance),
  formation: dance.shownFormation,
  tax: tax,
  config: config,
  userFigures: userFigures,
  section: section,
  alternateGroup: alternateGroup,
);

/// [_routeDance] over the parts of a dance it reads, for a caller that holds
/// only those ([buildMatrixRowFromFigures]).
_RoutedDance _routeFigures({
  required String danceId,
  required String title,
  required PhraseStructure structure,
  required List<Figure> danceFigures,
  required Formation formation,
  required Taxonomy tax,
  required MatrixColumnConfig config,
  required UserFigureCatalog userFigures,
  int? section,
  int? alternateGroup,
}) {
  // A heading, a comment or a diagram isn't danced (ADR-014 §7): it takes no
  // cell and no time, is never the dance's first figure, and doesn't part the
  // figures either side of it.
  final steps = danceFigures.steps;
  final compoundIds = {for (final compound in config.compound) compound.id};
  final rowMoves = <String>{};
  final columnKeys = <String>{};
  final plainSwingBaselineCandidates = <String>{};
  var hasCustom = false;
  final phraseLabels = <String, Set<String>>{};
  final beatSpans = <String, List<BeatSpan>>{};
  // Phrase/beat positions are derived from cumulative *effective* beats
  // ([Taxonomy.effectiveParams]) — the taxonomy defaults and unknown-move
  // fallback the rest of the analysis uses — NOT raw [Figure.beats] (which is
  // 0 when a figure carries no explicitly-stored count, mislabelling every
  // such figure as A1 and producing false collisions). A figure is labelled
  // by the phrase it *starts* in; every figure (custom included) advances the
  // beat cursor so later figures land in the right phrase/position.
  // An author's phrase label and a passage left out of the count have a place
  // of their own, as everywhere ([TuneWalk]); the lines that end a passage are
  // walked past.
  final walk = TuneWalk(structure);
  for (final figure in danceFigures) {
    if (!figure.isStep) {
      walk.line(endsPassage: figure.lineKind != FigureLineKind.diagram);
      continue;
    }
    final key = columnKeyForFigure(figure, tax, config, userFigures);
    final canonicalId = tax.resolve(figure.move)?.id;
    if (canonicalId == swingMoveId) {
      final effective = tax.effectiveParams(figure);
      final fallbackKey = swingColumnKey(effective['who'], effective['prefix']);
      if (swingBaselineVariants.any(
        (variant) => '$swingMoveId:$variant' == fallbackKey,
      )) {
        plainSwingBaselineCandidates.add(fallbackKey);
      }
    }
    final effBeats = _effectiveBeats(tax, figure);
    final place = walk.step(
      effBeats,
      phraseLabel: figure.phraseLabel,
      uncounted: figure.isUncounted,
    );
    rowMoves.add(key);
    if (key == customMove) {
      hasCustom = true;
    } else if (compoundIds.contains(key)) {
      // Compound ids are per-dance booleans and are never collision
      // candidates, just like the collapsed custom column.
    } else {
      columnKeys.add(key);
      // Track the phrase in which this move starts, and its exact beat
      // span, so strictly-adjacent dances can be checked for same-figure
      // collisions under either [MatrixCollisionMode]. Custom and compound
      // columns are excluded (they are un-comparable) but still advance the
      // beat cursor below.
      (phraseLabels[key] ??= <String>{}).add(
        place.labelAt(place.beat, effBeats),
      );
      (beatSpans[key] ??= <BeatSpan>[]).add(
        BeatSpan(place.beat, effBeats, opens: effBeats == 0 && place.opens),
      );
    }
  }
  for (final compound in config.compound) {
    if (_containsCompoundRun(steps, compound, tax)) {
      rowMoves.add(compound.id);
      columnKeys.add(compound.id);
    }
  }
  return (
    row: MatrixRow(
      danceId: danceId,
      title: title,
      firstMoveId: switch (steps
          .where((figure) => !figure.isUncounted)
          .firstOrNull) {
        // One left out of the count may not be danced the first time through
        // (ADR-014 §7).
        null => null,
        final first => columnKeyForFigure(first, tax, config, userFigures),
      },
      presentMoveIds: rowMoves,
      phraseLabelsByMove: phraseLabels,
      beatSpansByMove: beatSpans,
      section: section,
      alternateGroup: alternateGroup,
      formation: formation,
    ),
    columnKeys: columnKeys,
    hasCustom: hasCustom,
    plainSwingBaselineCandidates: plainSwingBaselineCandidates,
  );
}

/// The [MatrixRow] [buildProgramMatrix] builds for [dance], with the same
/// routing ([columnKeyForFigure]), phrase labels and beat spans, for a caller
/// that compares one dance with a matrix's rows without rebuilding the whole
/// matrix (suggestions, #2343). [taxonomy], [config] and [userFigures] mean
/// what they mean to [buildProgramMatrix]; pass the same values, or the row's
/// column keys will not match the matrix's.
MatrixRow buildMatrixRow(
  Dance dance, {
  Taxonomy? taxonomy,
  int? section,
  int? alternateGroup,
  MatrixColumnConfig config = MatrixColumnConfig.empty,
  UserFigureCatalog userFigures = UserFigureCatalog.empty,
}) => _routeDance(
  dance,
  taxonomy ?? shippedTaxonomies.anyForm,
  config,
  userFigures,
  section: section,
  alternateGroup: alternateGroup,
).row;

/// [buildMatrixRow] for a dance known only by the parts a row reads: its id,
/// phrase structure, figures and formation. Suggestions (#2343) send these to
/// another isolate instead of whole dances.
MatrixRow buildMatrixRowFromFigures({
  required String danceId,
  required List<Figure> figures,
  PhraseStructure phraseStructure = PhraseStructure.standard,
  Formation formation = const Formation(FormationShape.dupleImproper),
  String title = '',
  Taxonomy? taxonomy,
  int? section,
  int? alternateGroup,
  MatrixColumnConfig config = MatrixColumnConfig.empty,
  UserFigureCatalog userFigures = UserFigureCatalog.empty,
}) => _routeFigures(
  danceId: danceId,
  title: title,
  structure: phraseStructure,
  danceFigures: figures,
  formation: formation,
  tax: taxonomy ?? shippedTaxonomies.anyForm,
  config: config,
  userFigures: userFigures,
  section: section,
  alternateGroup: alternateGroup,
).row;

/// Builds the [ProgramMatrix] for [dances] (rows, in the given order) using
/// [taxonomy] (defaults to [TaxonomyRegistry.anyForm], since a program can mix
/// forms) to order and classify columns.
///
/// Column order: taxonomy canonical order (the [Taxonomy.moves] definition
/// order) for known moves that appear, then any alias-only ids in taxonomy
/// alias-declaration order (e.g. `see_saw`, `swat_the_flea` — an alias whose
/// target move is itself split, like `meltdown_swing`, never reaches this
/// bucket; see [columnKeyForFigure]), then any truly unknown move ids (sorted,
/// for determinism), then a column per figure of your own in [userFigures]
/// that some dance uses ([MatrixColumnKind.userFigure], by name then id —
/// the name as stored, role words as tokens), then a single trailing custom
/// column when any other custom figure is present. This is stable — it doesn't reshuffle as the program
/// changes — and groups related moves the way the taxonomy authors intended.
///
/// `swing`, `allemande`, `chain`, and `hey` are split into sub-columns at
/// their taxonomy position (issue #933): swing and allemande/chain split by
/// role (`who`) into per-role columns (`larks`, `robins`, `shadow`, `ones`,
/// `twos`, `corners`, `same`, `other`, in that order); swing additionally
/// splits each role by `prefix` into a bare (`none`-prefix) column plus
/// `balance`/`meltdown` sub-columns. `partner`/`neighbor`'s BARE column is a
/// legacy baseline, shown whenever the program has any dances unless every
/// plain candidate for that role was captured by a parameterized column; every
/// other swing role's bare column,
/// and every role's `balance`/`meltdown` sub-column regardless of role, is
/// present-only — so a program with only a `larks` swing that is ALWAYS
/// balance-prefixed shows `larks bal & swing` but no empty plain `larks
/// swing` column beside it (matching the present-only convention `hey` and
/// every non-baseline swing role already followed before this split). Only
/// `partner`/`neighbor`'s bare column is ever shown without a corresponding
/// present figure. Allemande/chain have no baseline at all, since most
/// programs use zero or one role for either. Hey splits into `half` then
/// `full`, both present-only.
///
/// Presence is boolean (a repeated move counts once, matching CC's checklist
/// semantics). Figure-less or deleted dances still produce a row (with an empty
/// presence set) so the gap is visible; they contribute no columns of their own
/// (but the swing baseline still appears while any dance exists).
///
/// [sections], when provided, is a parallel list aligned to [dances] (same
/// order and length) supplying each row's derived numbered section (see
/// [Program.sectionsForSlots] / [Program.sectionAtIndex]); a `null` entry means
/// the dance has no section (the program has no break, or the slot is itself
/// the break). It must be exactly the same length as [dances] — a mismatch
/// throws [ArgumentError] (enforced at runtime, in release builds too). Omit
/// it to leave every row's [MatrixRow.section] `null`.
///
/// [alternateGroups], when provided, is likewise a parallel list aligned to
/// [dances] (see [Program.alternateGroupsForSlots]): rows with the same id are a
/// primary and its alternates — mutually exclusive choices for one program
/// position — and each group's rows must be consecutive. A length mismatch or a
/// non-contiguous group throws [ArgumentError]. Omit it to treat every row as
/// its own group, i.e. plain row-by-row adjacency. It only affects
/// [ProgramMatrix.isCollision].
///
/// [collisionMode] sets [ProgramMatrix.collisionMode] (issue #962), defaulting
/// to [MatrixCollisionMode.exactBeats] — the callers deriving the on-screen
/// matrix and its PDF export both read this from the "flag exact beat overlap
/// only" setting.
///
/// [config] applies the app-wide [MatrixColumnConfig] (issue #935): matching
/// parameterized columns replace built-in membership; matching compound
/// sequences add present-only boolean columns; and hidden/reordered ids are
/// transformed at display time. Compound matching scans each dance's own
/// figures, as stored and without its headings, comments and diagrams, for a
/// strictly-adjacent run and never changes the routed first figure. Presence,
/// program-debut, collision, and first-figure analysis are computed over every
/// routed/custom column and are independent of display hiding/reordering. [MatrixColumnConfig.renames] is a label-only override
/// applied by [matrixColumnLabel].
/// [config] defaults to [MatrixColumnConfig.empty], which reproduces the matrix
/// exactly as it built before this config existed.
ProgramMatrix buildProgramMatrix(
  List<Dance> dances, {
  Taxonomy? taxonomy,
  List<int?>? sections,
  List<int>? alternateGroups,
  MatrixCollisionMode collisionMode = MatrixCollisionMode.exactBeats,
  MatrixColumnConfig config = MatrixColumnConfig.empty,
  UserFigureCatalog userFigures = UserFigureCatalog.empty,
}) {
  final tax = taxonomy ?? shippedTaxonomies.anyForm;
  if (sections != null && sections.length != dances.length) {
    throw ArgumentError.value(
      sections.length,
      'sections',
      'must be aligned to dances (same length: ${dances.length})',
    );
  }
  if (alternateGroups != null) {
    if (alternateGroups.length != dances.length) {
      throw ArgumentError.value(
        alternateGroups.length,
        'alternateGroups',
        'must be aligned to dances (same length: ${dances.length})',
      );
    }
    // A group is one program position's primary and its alternates, so its
    // rows are consecutive; a group id that reappears after another group has
    // no meaning and would make the neighbour lookup silently wrong.
    final seen = <int>{};
    for (var i = 0; i < alternateGroups.length; i++) {
      final group = alternateGroups[i];
      if (i > 0 && alternateGroups[i - 1] == group) continue;
      if (!seen.add(group)) {
        throw ArgumentError.value(
          alternateGroups,
          'alternateGroups',
          'group $group is not contiguous (reappears at row $i)',
        );
      }
    }
  }

  final rows = <MatrixRow>[];
  final present = <String>{};
  var hasCustom = false;
  final plainSwingBaselineCandidates = <String>{};

  for (var i = 0; i < dances.length; i++) {
    final routed = _routeDance(
      dances[i],
      tax,
      config,
      userFigures,
      section: sections == null ? null : sections[i],
      alternateGroup: alternateGroups == null ? null : alternateGroups[i],
    );
    rows.add(routed.row);
    present.addAll(routed.columnKeys);
    hasCustom = hasCustom || routed.hasCustom;
    plainSwingBaselineCandidates.addAll(routed.plainSwingBaselineCandidates);
  }

  final columns = <MatrixColumn>[];
  final hasDances = dances.isNotEmpty;

  // Known moves in taxonomy definition order. `swing`, `allemande`, `chain`,
  // and `hey` expand into their split sub-columns (grouped, in variant order)
  // in place of a single column (issue #933); every other known move emits
  // one column when present.
  for (final id in tax.moves.keys) {
    if (id == swingMoveId) {
      // For EACH role variant: the bare (none-prefix) column is a fixed
      // baseline ONLY for partner/neighbor (`hasDances`); every other role's
      // bare column is present-only, keyed independently of its
      // balance/meltdown sub-columns — so a role that's ALWAYS prefixed
      // (e.g. only ever a `larks bal & swing`) shows just that sub-column,
      // never an empty plain `larks swing` beside it (issue #933 code
      // review: confirmed intentional, matching `hey`'s present-only
      // convention, and locked in by a test).
      for (final variant in _swingVariantOrder) {
        final baseline = swingBaselineVariants.contains(variant);
        final baseKey = '$swingMoveId:$variant';
        final basePresent = present.remove(baseKey);
        final keepBaseline =
            !plainSwingBaselineCandidates.contains(baseKey) || basePresent;
        if (baseline ? hasDances && keepBaseline : basePresent) {
          columns.add(_splitColumn(swingMoveId, variant));
        }
        for (final prefixVariant in _swingPrefixVariantOrder) {
          if (present.remove('$swingMoveId:$variant:$prefixVariant')) {
            columns.add(_splitColumn(swingMoveId, '$variant:$prefixVariant'));
          }
        }
      }
    } else if (id == heyMoveId) {
      for (final variant in _heyVariantOrder) {
        if (present.remove('$heyMoveId:$variant')) {
          columns.add(_splitColumn(heyMoveId, variant));
        }
      }
    } else if (id == allemandeMoveId) {
      for (final variant in _roleVariantOrder) {
        if (present.remove('$allemandeMoveId:$variant')) {
          columns.add(_splitColumn(allemandeMoveId, variant));
        }
      }
    } else if (id == chainMoveId) {
      for (final variant in _roleVariantOrder) {
        if (present.remove('$chainMoveId:$variant')) {
          columns.add(_splitColumn(chainMoveId, variant));
        }
      }
    } else if (present.remove(id)) {
      columns.add(MatrixColumn(moveId: id, kind: MatrixColumnKind.known));
    }
    // An alias listed as a move follows its target, where it stood as a move
    // (`forward_and_back` took `long_lines`' place at taxonomy v39).
    for (final alias in _listedAliasesOf(id, tax)) {
      if (present.remove(alias)) {
        columns.add(MatrixColumn(moveId: alias, kind: MatrixColumnKind.known));
      }
    }
  }

  // Aliases (other than those listed as moves, placed above) whose TARGET
  // move is not itself split (e.g. `see_saw` ->
  // `do_si_do`, `swat_the_flea` -> `box_the_gnat`) keep their own column,
  // distinct from their target's ([columnKeyForFigure] never resolves them) —
  // but they ARE taxonomy entities, not unrecognized ids, so they're
  // classified [MatrixColumnKind.known] (issue #933) rather than falling into
  // the sorted-unknown bucket below, ordered here in taxonomy alias
  // declaration order. An alias whose target IS split (`meltdown_swing` ->
  // `swing`) never reaches this loop: [columnKeyForFigure] folds it into the
  // target's split column via its pinned param, so its raw alias id is never
  // added to `present`.
  for (final alias in tax.aliases.values) {
    if (present.remove(alias.id)) {
      columns.add(MatrixColumn(moveId: alias.id, kind: MatrixColumnKind.known));
    }
  }

  // A column per figure of your own that some dance uses (#1023), ordered by
  // name, then id. Taken out of `present` here so none reads as an unknown
  // move below.
  final userFigureColumns = <MatrixColumn>[];
  for (final view in userFigures.figures) {
    final key = userFigureKeyFor(view.id);
    if (present.remove(key)) {
      userFigureColumns.add(_userFigureColumn(key, view.name));
    }
  }
  userFigureColumns.sort(_compareUserFigureColumns);

  // Anything left in `present` other than declared parameterized ids is an
  // unknown move id (not in the taxonomy), sorted for deterministic output.
  final customIds = config.customColumnIds;
  final unknown = present.where((id) => !customIds.contains(id)).toList()
    ..sort();
  for (final id in unknown) {
    columns.add(MatrixColumn(moveId: id, kind: MatrixColumnKind.unknown));
  }

  columns.addAll(userFigureColumns);

  // Single trailing custom column.
  if (hasCustom) {
    columns.add(
      const MatrixColumn(moveId: customMove, kind: MatrixColumnKind.custom),
    );
  }

  for (final parameterized in config.parameterized) {
    if (present.remove(parameterized.id)) {
      columns.add(
        MatrixColumn(
          moveId: parameterized.id,
          kind: MatrixColumnKind.parameterized,
        ),
      );
    }
  }
  for (final compound in config.compound) {
    if (present.remove(compound.id)) {
      columns.add(
        MatrixColumn(moveId: compound.id, kind: MatrixColumnKind.compound),
      );
    }
  }

  // Program debut per move: the first row (program order) whose dance contains
  // that move anywhere, keyed by column moveId (including the collapsed custom
  // column). Built from rows directly so it's independent of column ordering.
  final programDebutRowByMove = <String, int>{};
  for (var r = 0; r < rows.length; r++) {
    for (final moveId in rows[r].presentMoveIds) {
      programDebutRowByMove.putIfAbsent(moveId, () => r);
    }
  }

  // Apply the app-wide column config to DISPLAY only (issue #935): hide, then
  // reorder. Analysis maps above are built over every column and stay intact.
  final displayColumns = _applyColumnConfig(columns, config);

  return ProgramMatrix(
    columns: displayColumns,
    rows: rows,
    programDebutRowByMove: programDebutRowByMove,
    collisionMode: collisionMode,
  );
}

/// Applies [config]'s [MatrixColumnConfig.hidden] and [MatrixColumnConfig.order]
/// to a built column list, returning the columns to display. Hidden ids are
/// dropped; the rest are ordered by their id's position in
/// [MatrixColumnConfig.order], with ids absent from `order` keeping their
/// original relative order **after** the listed ones (a stable partition —
/// never `List.sort`, which is not guaranteed stable). Ids in `order`/`hidden`
/// that aren't present in [columns] are inert. Returns [columns] unchanged for
/// the empty (default) config — today's behaviour, no allocation on the hot path.
List<MatrixColumn> _applyColumnConfig(
  List<MatrixColumn> columns,
  MatrixColumnConfig config,
) {
  if (config.isEmpty) return columns;

  final visible = config.hidden.isEmpty
      ? columns
      : [
          for (final c in columns)
            if (!config.hidden.contains(c.moveId)) c,
        ];

  if (config.order.isEmpty) return visible;

  final orderIndex = <String, int>{};
  for (var i = 0; i < config.order.length; i++) {
    orderIndex.putIfAbsent(config.order[i], () => i);
  }

  final listed = <MatrixColumn>[];
  final unlisted = <MatrixColumn>[];
  for (final c in visible) {
    (orderIndex.containsKey(c.moveId) ? listed : unlisted).add(c);
  }
  listed.sort((a, b) => orderIndex[a.moveId]!.compareTo(orderIndex[b.moveId]!));
  return [...listed, ...unlisted];
}

/// Human label for a matrix [column] under [dialect], routed through the same
/// display path as figure rendering so column headers honour the active
/// dialect.
///
/// - custom → "Custom";
/// - split → the parent move's dialect-aware name qualified by the variant:
///   swing/allemande/chain role columns read `<role> <move>` ('partner swing',
///   'lark allemande', …) — larks/robins route through
///   [FigureRenderer.displayToken] so role dialects (Larks/Robins,
///   Gents/Ladies, …) are honoured; swing's `balance`/`meltdown` prefix
///   widens the move word to a short HEADER-ONLY form (`bal & swing`,
///   `meltdown swing` — issue #933); hey columns read `<length> <hey>`
///   ('half hey' / 'full hey');
/// - known → an ALIAS column (e.g. `see_saw`) is labelled under its OWN
///   display name, never its target's — resolving through to the target
///   would make two visually distinct figures share one header (issue #933).
///   The dialect-substitution lookup keys off the CANONICAL move id either
///   way, except for an alias listed as a move ([MoveAlias.listedAsMove],
///   `long_lines`), keyed off its own id (both matching
///   [FigureRenderer.displayMoveName]'s rule). Side-dependent
///   substitutions (those using `%S`, which need a specific figure's
///   shoulder/hand) can't be resolved at the column level, so they fall back
///   to the display name;
/// - unknown → the raw move id (nothing silently dropped);
/// - userFigure → [dialect]'s name for the figure ([dialectUserFigureName]),
///   else the figure's own ([MatrixColumn.label]), as free text, so its role
///   words read in the dialect (#1023);
/// - parameterized / compound → the user-defined header from
///   [MatrixColumnConfig.renames] (Phase 4/5 columns have no built-in label),
///   falling back to the raw id if none is set.
///
/// [config] supplies renames (issue #935): a [MatrixColumnConfig.renames] entry
/// for [column]'s id **overrides** every default above, so a caller can rename
/// any column — built-in or custom — with one code path. Defaults to
/// [MatrixColumnConfig.empty] so existing callers and tests are unaffected.
String matrixColumnLabel(
  MatrixColumn column,
  Taxonomy taxonomy,
  Dialect dialect, {
  MatrixColumnConfig config = MatrixColumnConfig.empty,
}) {
  final rename = config.renames[column.moveId];
  if (rename != null) return rename;
  switch (column.kind) {
    case MatrixColumnKind.parameterized:
    case MatrixColumnKind.compound:
      // No built-in label; a header comes only from renames (handled above).
      // Fall back to the raw id so nothing renders blank before Phase 3's UI
      // guarantees a label.
      return column.moveId;
    case MatrixColumnKind.userFigure:
      // The dialect's own name for the figure, when it gives one (#1023).
      final id = column.moveId.substring(userFigureRefPrefix.length);
      return FigureRenderer(taxonomy).renderFreeText(
        dialectUserFigureName(dialect, id) ?? column.label ?? column.moveId,
        dialect,
      );
    case MatrixColumnKind.custom:
    case MatrixColumnKind.split:
    case MatrixColumnKind.known:
    case MatrixColumnKind.unknown:
      break;
  }
  if (column.isCustom) return 'Custom';
  if (column.isSplit) return _splitColumnLabel(column, taxonomy, dialect);
  final def = taxonomy.resolve(column.moveId);
  if (def == null) return column.moveId;
  final alias = taxonomy.aliases[column.moveId];
  final displayName = alias?.displayName ?? def.displayName;
  // An alias listed as a move (`long_lines`) is named by its own id only.
  final substitution =
      dialect.moves[alias?.listedAsMove ?? false ? alias!.id : def.id];
  if (substitution != null && !substitution.contains('%S')) {
    return substitution;
  }
  return displayName;
}

/// Dialect-aware display word for a (taxonomy-known) [moveId] — the same
/// resolution [matrixColumnLabel] uses for known columns, reused for the
/// parent-move word of a split column.
String _splitMoveWord(String moveId, Taxonomy taxonomy, Dialect dialect) {
  final substitution = dialect.moves[moveId];
  if (substitution != null && !substitution.contains('%S')) return substitution;
  return taxonomy.resolve(moveId)?.displayName ?? moveId;
}

/// Dialect-aware role-group column label: `<role term> <moveWord>` (e.g.
/// 'partner swing', 'lark allemande'), shared by swing/allemande/chain's role
/// split (issue #933 mirrors swing's existing role split onto
/// allemande/chain). Role columns honour the active dialect's role term
/// (singular) for larks/robins; `same` reads 'same-role'; an unrecognized
/// role (`other`) reads `<moveWord> (other)` rather than a role prefix, since
/// there's no role term to show.
String _roleColumnLabel(String role, String moveWord, Dialect dialect) {
  switch (role) {
    // Role columns honour the active dialect's role term (singular). `spec`
    // is intentionally `null`: role1/role2 are in [roleTokens], so
    // [FigureRenderer.displayToken] resolves them from the dialect's role
    // term alone and never consults `spec`.
    case 'larks':
      return '${FigureRenderer.displayToken('role1', null, dialect)} '
          '$moveWord';
    case 'robins':
      return '${FigureRenderer.displayToken('role2', null, dialect)} '
          '$moveWord';
    case 'partner':
      return 'partner $moveWord';
    case 'neighbor':
      return 'neighbor $moveWord';
    case 'shadow':
      return 'shadow $moveWord';
    case 'ones':
      return 'ones $moveWord';
    case 'twos':
      return 'twos $moveWord';
    case 'corners':
      return 'corners $moveWord';
    case 'same':
      return 'same-role $moveWord';
    default:
      return '$moveWord (other)';
  }
}

/// Header for a [MatrixColumnKind.split] column.
String _splitColumnLabel(
  MatrixColumn column,
  Taxonomy taxonomy,
  Dialect dialect,
) {
  final variant = column.variant!;
  if (column.baseMoveId == heyMoveId) {
    // variant is 'half' / 'full'.
    return '$variant ${_splitMoveWord(heyMoveId, taxonomy, dialect)}';
  }
  if (column.baseMoveId == allemandeMoveId) {
    return _roleColumnLabel(
      variant,
      _splitMoveWord(allemandeMoveId, taxonomy, dialect),
      dialect,
    );
  }
  if (column.baseMoveId == chainMoveId) {
    return _roleColumnLabel(
      variant,
      _splitMoveWord(chainMoveId, taxonomy, dialect),
      dialect,
    );
  }
  // swing: variant is `<role>` (prefix `none`) or `<role>:<prefix>` (issue
  // #933's balance/meltdown prefix split). The prefix word here is a short
  // HEADER-ONLY abbreviation ('bal &' for balance) distinct from the figure
  // renderer's fuller wording ('balance and'/'balance &' — see
  // `renderer.dart`'s `_renderPrefix`): the 64px column header has no room
  // for the longer form (maintainer decision), so the two intentionally
  // diverge rather than sharing one vocabulary.
  final parts = variant.split(':');
  final role = parts[0];
  final prefix = parts.length > 1 ? parts[1] : null;
  final swing = _splitMoveWord(swingMoveId, taxonomy, dialect);
  final moveWord = switch (prefix) {
    'balance' => 'bal & $swing',
    'meltdown' => 'meltdown $swing',
    _ => swing,
  };
  return _roleColumnLabel(role, moveWord, dialect);
}

MatrixColumn _userFigureColumn(String key, String name) =>
    MatrixColumn(moveId: key, kind: MatrixColumnKind.userFigure, label: name);

int _compareUserFigureColumns(MatrixColumn a, MatrixColumn b) {
  final byName = a.label!.toLowerCase().compareTo(b.label!.toLowerCase());
  return byName != 0 ? byName : a.moveId.compareTo(b.moveId);
}

/// A column for every figure of your own in [userFigures] (#1023), ordered as
/// [buildProgramMatrix] orders the ones a program uses: by name, then id.
/// The column editor lists these beside [builtInColumnCatalog], so each can
/// be hidden, moved or renamed before any program uses it.
/// A figure that no longer decodes is left out: none of its uses can render
/// live, so it never has a column.
List<MatrixColumn> userFigureColumnCatalog(UserFigureCatalog userFigures) => [
  for (final view in userFigures.figures)
    if (view.definition != null)
      _userFigureColumn(userFigureKeyFor(view.id), view.name),
]..sort(_compareUserFigureColumns);

/// The parent move ids that [buildProgramMatrix] expands into split columns.
const Set<String> _splitParentMoveIds = {
  swingMoveId,
  heyMoveId,
  allemandeMoveId,
  chainMoveId,
};

/// Every **possible** built-in matrix column under [taxonomy], in the same
/// order [buildProgramMatrix] would emit them if every move were present
/// (issue #935). This is the enumeration Phase 3's column editor lists and
/// Phase 4/5 match against — the built-in matrix is present-only and derived at
/// build time, so there is no stored structure to read the configurable columns
/// from; this reconstructs the full set.
///
/// Emits, in order: for each move in [Taxonomy.moves] definition order, either
/// its split sub-columns (swing: every role, each as a bare column plus its
/// `balance`/`meltdown` sub-columns; hey: `half`/`full`; allemande/chain: every
/// role) or a single [MatrixColumnKind.known] column, followed by any alias of
/// it listed as a move ([MoveAlias.listedAsMove]: `long_lines`); then each
/// other alias whose target move is **not** itself split (a split-target alias
/// folds into the target's split column and never gets its own — see
/// [columnKeyForFigure]); then the single trailing [customMove] bucket. The emitted [MatrixColumn.moveId]
/// strings are exactly the ids used as column keys elsewhere (`swing:partner`,
/// `swing:partner:balance`, `hey:full`, `do_si_do`, `customMove`, …), so a
/// config keyed by them lines up with a built matrix's columns.
List<MatrixColumn> builtInColumnCatalog(Taxonomy taxonomy) {
  final columns = <MatrixColumn>[];
  for (final id in taxonomy.moves.keys) {
    if (id == swingMoveId) {
      for (final variant in _swingVariantOrder) {
        columns.add(_splitColumn(swingMoveId, variant));
        for (final prefixVariant in _swingPrefixVariantOrder) {
          columns.add(_splitColumn(swingMoveId, '$variant:$prefixVariant'));
        }
      }
    } else if (id == heyMoveId) {
      for (final variant in _heyVariantOrder) {
        columns.add(_splitColumn(heyMoveId, variant));
      }
    } else if (id == allemandeMoveId) {
      for (final variant in _roleVariantOrder) {
        columns.add(_splitColumn(allemandeMoveId, variant));
      }
    } else if (id == chainMoveId) {
      for (final variant in _roleVariantOrder) {
        columns.add(_splitColumn(chainMoveId, variant));
      }
    } else {
      columns.add(MatrixColumn(moveId: id, kind: MatrixColumnKind.known));
    }
    for (final alias in _listedAliasesOf(id, taxonomy)) {
      columns.add(MatrixColumn(moveId: alias, kind: MatrixColumnKind.known));
    }
  }

  for (final alias in taxonomy.aliases.values) {
    if (alias.listedAsMove) continue; // placed after its target above
    final targetId = taxonomy.resolve(alias.id)?.id;
    if (targetId != null && _splitParentMoveIds.contains(targetId)) continue;
    columns.add(MatrixColumn(moveId: alias.id, kind: MatrixColumnKind.known));
  }

  columns.add(
    const MatrixColumn(moveId: customMove, kind: MatrixColumnKind.custom),
  );
  return columns;
}

/// The ids of [taxonomy]'s aliases of [moveId] listed as moves
/// ([MoveAlias.listedAsMove]), in declaration order: the built-in catalog and
/// a built matrix place each right after its target, where `long_lines` stood
/// while it was a move.
Iterable<String> _listedAliasesOf(String moveId, Taxonomy taxonomy) => [
  for (final alias in taxonomy.aliases.values)
    if (alias.listedAsMove && alias.targetMove == moveId) alias.id,
];

/// The [MatrixColumn] that [buildProgramMatrix] would make for the column key
/// [key] (a key [buildMatrixRow] routes a figure to), so a caller holding only
/// a key — a suggestion's reason names the move it is about (#2343) — can
/// label it with [matrixColumnLabel]. [taxonomy], [config] and [userFigures]
/// must be the ones the key was routed with.
MatrixColumn matrixColumnForKey(
  String key, {
  Taxonomy? taxonomy,
  MatrixColumnConfig config = MatrixColumnConfig.empty,
  UserFigureCatalog userFigures = UserFigureCatalog.empty,
}) {
  if (key == customMove) {
    return const MatrixColumn(
      moveId: customMove,
      kind: MatrixColumnKind.custom,
    );
  }
  if (isUserFigureKey(key)) {
    final id = key.substring(userFigureRefPrefix.length);
    return _userFigureColumn(key, userFigures[id]?.name ?? id);
  }
  if (config.parameterized.any((column) => column.id == key)) {
    return MatrixColumn(moveId: key, kind: MatrixColumnKind.parameterized);
  }
  if (config.compound.any((column) => column.id == key)) {
    return MatrixColumn(moveId: key, kind: MatrixColumnKind.compound);
  }
  final colon = key.indexOf(':');
  if (colon > 0) {
    final base = key.substring(0, colon);
    if (base == swingMoveId ||
        base == heyMoveId ||
        base == allemandeMoveId ||
        base == chainMoveId) {
      return _splitColumn(base, key.substring(colon + 1));
    }
  }
  final tax = taxonomy ?? shippedTaxonomies.anyForm;
  if (tax.resolve(key) != null) {
    return MatrixColumn(moveId: key, kind: MatrixColumnKind.known);
  }
  return MatrixColumn(moveId: key, kind: MatrixColumnKind.unknown);
}

/// The rows the row at [index] can be danced directly next to, in a list of
/// a program's dance rows described by two parallel lists: each row's
/// numbered section ([sections], from `Program.sectionsForSlots`) and its
/// alternate group ([alternateGroups], from
/// `Program.alternateGroupsForSlots`).
///
/// Every row of the alternate group immediately before the row's own group
/// and every row of the group immediately after it. Rows of its own group are
/// alternatives to it and are never neighbours; a row with a `null` group is a
/// group of one, so without groups this is just the row above and below.
///
/// A break separates two dances: a neighbour whose section differs from the
/// row's is dropped when both are known. A waltz or note between two dances
/// does not separate them (the caller leaves free-text slots out of the rows),
/// and a `null` section (a program with no break) never separates anything.
///
/// The one definition of a neighbour, shared by the matrix's adjacent-dance
/// alert ([ProgramMatrix.isCollision]) and the event rules' neighbouring
/// scope (#2340), so the two never disagree.
Iterable<int> programNeighbourIndices({
  required List<int?> sections,
  required List<int?> alternateGroups,
  required int index,
}) sync* {
  final section = sections[index];
  for (final r in _adjacentIndices(alternateGroups, index)) {
    final other = sections[r];
    if (section != null && other != null && section != other) continue;
    yield r;
  }
}

Iterable<int> _adjacentIndices(List<int?> groups, int index) sync* {
  final length = groups.length;
  final group = groups[index];
  bool inGroup(int r, int? g) => g != null && groups[r] == g;

  var start = index;
  while (start > 0 && inGroup(start - 1, group)) {
    start--;
  }
  var end = index;
  while (end < length - 1 && inGroup(end + 1, group)) {
    end++;
  }
  if (start > 0) {
    final previous = groups[start - 1];
    var r = start - 1;
    yield r;
    while (r > 0 && inGroup(r - 1, previous)) {
      yield --r;
    }
  }
  if (end < length - 1) {
    final next = groups[end + 1];
    var r = end + 1;
    yield r;
    while (r < length - 1 && inGroup(r + 1, next)) {
      yield ++r;
    }
  }
}

/// The order a weekend or series of [programs] reads in (#2349): by event
/// date, earliest first, and on one date by start time
/// ([Program.startMinute]), so an afternoon and an evening on one day read in
/// the order they happen; a program with no start time comes after the timed
/// ones that day. Programs with no date come after every dated one, by title.
/// Remaining ties fall back to title, then id, so the order never depends on
/// the order the programs were selected in.
List<Program> orderProgramsForSeries(Iterable<Program> programs) {
  int byTitle(Program a, Program b) {
    final t = foldForTitleMatch(a.title).compareTo(foldForTitleMatch(b.title));
    return t != 0 ? t : a.id.compareTo(b.id);
  }

  return programs.toList()..sort((a, b) {
    final ad = a.eventDate;
    final bd = b.eventDate;
    if (ad == null && bd == null) return byTitle(a, b);
    if (ad == null) return 1;
    if (bd == null) return -1;
    final d = ad.compareTo(bd);
    if (d != 0) return d;
    final aStart = a.startMinute;
    final bStart = b.startMinute;
    if (aStart != bStart) {
      if (aStart == null) return 1;
      if (bStart == null) return -1;
      return aStart.compareTo(bStart);
    }
    return byTitle(a, b);
  });
}

/// The inputs [buildProgramMatrix] takes for one matrix over several programs
/// (#2349), built by [combineProgramsForMatrix]. Every list is aligned to
/// [dances], one entry per row.
@immutable
class CombinedProgramMatrixInput {
  const CombinedProgramMatrixInput({
    required this.programs,
    required this.dances,
    required this.sections,
    required this.alternateGroups,
    required this.programIndexByRow,
    required this.altRowIndices,
    required this.omittedFreeTextCount,
  });

  /// The programs, in the order their blocks appear
  /// ([orderProgramsForSeries]).
  final List<Program> programs;

  /// One dance per dance slot, program by program, in slot order.
  final List<Dance> dances;

  /// Each row's section, for [buildProgramMatrix]: never `null`, and never
  /// shared between two programs, so a program's boundary separates its dances
  /// from the next program's as a break does, whether or not either program
  /// has a break of its own. Within a program, its own breaks still separate
  /// as they do on its own matrix. A number here is not one a caller would
  /// recognise (the second program's first section is not "1st"), so it is not
  /// for display: show [programIndexByRow]'s block instead.
  final List<int> sections;

  /// Each row's alternate group, for [buildProgramMatrix]: the program's own
  /// groups ([Program.alternateGroupsForSlots]), offset so no two programs
  /// share one.
  final List<int> alternateGroups;

  /// The index in [programs] of the program each row belongs to.
  final List<int> programIndexByRow;

  /// The rows whose slot is an alternate.
  final Set<int> altRowIndices;

  /// The free-text slots (breaks, waltzes, notes) left out of the rows,
  /// across every program.
  final int omittedFreeTextCount;
}

/// The rows of one matrix over several [programs] (#2349): each program's
/// dance slots in slot order, the programs in [orderProgramsForSeries] order.
///
/// [resolveDance] gives the dance a slot's id names, as each program's own
/// matrix would show it (a dance in Recently deleted marked as such, a dance
/// that is gone as a stand-in row). Free-text slots are left out and counted,
/// as on a program's own matrix.
///
/// The matrix built from the result marks **Introduced here** once across the
/// whole set (the first row, in this order, to use a move), and its
/// adjacent-dance alert works within each program exactly as on that
/// program's own matrix but never between the last dance of one program and
/// the first of the next ([CombinedProgramMatrixInput.sections]).
CombinedProgramMatrixInput combineProgramsForMatrix(
  Iterable<Program> programs, {
  required Dance Function(String danceId) resolveDance,
}) {
  final ordered = orderProgramsForSeries(programs);
  final dances = <Dance>[];
  final sections = <int>[];
  final groups = <int>[];
  final programIndexByRow = <int>[];
  final altRows = <int>{};
  var omitted = 0;
  var sectionOffset = 0;
  var groupOffset = 0;
  for (var p = 0; p < ordered.length; p++) {
    final slots = _slotsInOrder(ordered[p]);
    final programSections = Program.sectionsForSlots(slots);
    final programGroups = Program.alternateGroupsForSlots(slots);
    var maxSection = 1;
    var maxGroup = -1;
    for (var i = 0; i < slots.length; i++) {
      final section = programSections[i] ?? 1;
      if (section > maxSection) maxSection = section;
      if (programGroups[i] > maxGroup) maxGroup = programGroups[i];
      final danceId = slots[i].danceId;
      if (danceId == null) {
        omitted++;
        continue;
      }
      if (slots[i].isAlt) altRows.add(dances.length);
      dances.add(resolveDance(danceId));
      sections.add(sectionOffset + section);
      groups.add(groupOffset + programGroups[i]);
      programIndexByRow.add(p);
    }
    sectionOffset += maxSection;
    groupOffset += maxGroup + 1;
  }
  return CombinedProgramMatrixInput(
    programs: List.unmodifiable(ordered),
    dances: List.unmodifiable(dances),
    sections: List.unmodifiable(sections),
    alternateGroups: List.unmodifiable(groups),
    programIndexByRow: List.unmodifiable(programIndexByRow),
    altRowIndices: Set.unmodifiable(altRows),
    omittedFreeTextCount: omitted,
  );
}

List<ProgramSlot> _slotsInOrder(Program program) =>
    program.slots.sorted((a, b) => a.position.compareTo(b.position));

/// One place a repeated dance appears ([RepeatedDance.uses]).
@immutable
class RepeatedDanceUse {
  const RepeatedDanceUse({
    required this.programIndex,
    required this.danceNumber,
    required this.isAlternate,
  });

  /// The index of the program in the list [findRepeatedDances] was given.
  final int programIndex;

  /// The program's set-list number for the position
  /// ([Program.danceNumbersForSlots]): the slot's own for a primary, its
  /// primary's for an alternate. `null` for an alternate with no numbered
  /// primary (an alternate at the very top of a program).
  final int? danceNumber;

  /// Whether the slot is an alternate.
  final bool isAlternate;

  @override
  bool operator ==(Object other) =>
      other is RepeatedDanceUse &&
      other.programIndex == programIndex &&
      other.danceNumber == danceNumber &&
      other.isAlternate == isAlternate;

  @override
  int get hashCode => Object.hash(programIndex, danceNumber, isAlternate);

  @override
  String toString() =>
      'RepeatedDanceUse($programIndex, #$danceNumber'
      '${isAlternate ? ', alt' : ''})';
}

/// A dance that appears in two or more programs of a set
/// ([findRepeatedDances]).
@immutable
class RepeatedDance {
  const RepeatedDance({required this.danceId, required this.uses});

  final String danceId;

  /// Every slot that holds the dance, program by program, in slot order.
  final List<RepeatedDanceUse> uses;

  /// How many different programs the dance is in.
  int get programCount => {for (final u in uses) u.programIndex}.length;

  /// Whether every use is an alternate: the dance is planned in none of the
  /// programs, only a standby in each.
  bool get isOnlyAlternate => uses.every((u) => u.isAlternate);

  /// Whether every use in at least one program is an alternate: the dance
  /// is only a standby there. True too when [isOnlyAlternate].
  bool get isAlternateSomewhere {
    final primaryIn = {
      for (final u in uses)
        if (!u.isAlternate) u.programIndex,
    };
    return uses.any((u) => !primaryIn.contains(u.programIndex));
  }
}

/// The dances that appear in two or more of [programs] (#2349), with every
/// slot that holds each one.
///
/// Counts **programs**, not slots: a dance used twice in one program and in
/// no other is not listed. Primaries and alternates both count, and each use
/// says which it is, so a dance that is a primary in one program and only an
/// alternate in another is listed and can be shown as such. Only the given
/// programs are looked at; calling history and other programs play no part.
///
/// Listed in the order each dance is first used, program by program in the
/// order given (pass [orderProgramsForSeries]' order to read like the
/// matrix).
List<RepeatedDance> findRepeatedDances(List<Program> programs) {
  final uses = <String, List<RepeatedDanceUse>>{};
  for (var p = 0; p < programs.length; p++) {
    final slots = _slotsInOrder(programs[p]);
    final numbers = Program.danceNumbersForSlots(slots);
    int? primaryNumber;
    for (var i = 0; i < slots.length; i++) {
      final slot = slots[i];
      if (!slot.isAlt) primaryNumber = numbers[i];
      final danceId = slot.danceId;
      if (danceId == null) continue;
      (uses[danceId] ??= []).add(
        RepeatedDanceUse(
          programIndex: p,
          danceNumber: slot.isAlt ? primaryNumber : numbers[i],
          isAlternate: slot.isAlt,
        ),
      );
    }
  }
  return [
    for (final entry in uses.entries)
      if ({for (final u in entry.value) u.programIndex}.length >= 2)
        RepeatedDance(danceId: entry.key, uses: List.unmodifiable(entry.value)),
  ];
}
