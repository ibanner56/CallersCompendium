import 'package:meta/meta.dart';

import '../model/custom_field.dart';
import '../model/enums.dart';
import '../model/ecd_formation_fields.dart';
import '../model/formation.dart';
import '../storage/calling_history_scope.dart';

/// The composable search filter tree (`docs/design/search.md`).
///
/// A search is a single [DanceFilter] value — a sealed tree that the
/// [FilterCompiler] turns into exactly one parameterized `SELECT` over the
/// derived indexes. Sealed so the compiler (and the 3.2c UI) exhaustively
/// switch over it.
///
/// **Naming note.** The design doc names the leaves `And`/`Or`/`Figure`/
/// `Formation`/etc., but several of those collide with exported domain types
/// (`Figure`, `Formation`, `Progression`, `Tag`, `Program`). To keep the AST
/// exportable from `compendium_core` without hiding domain types, every
/// `DanceFilter` node carries a `Filter` suffix. The narrower [FigureQuery]
/// nodes keep their design names (they already have a `Figure` prefix and do
/// not collide).
@immutable
sealed class DanceFilter {
  const DanceFilter();
}

/// Boolean AND of [children]. An empty list matches **everything** (`TRUE`).
@immutable
class AndFilter extends DanceFilter {
  const AndFilter(this.children);

  final List<DanceFilter> children;
}

/// Boolean OR of [children]. An empty list matches **nothing** (`FALSE`).
@immutable
class OrFilter extends DanceFilter {
  const OrFilter(this.children);

  final List<DanceFilter> children;
}

/// Boolean negation: `NOT (<child>)`.
@immutable
class NotFilter extends DanceFilter {
  const NotFilter(this.child);

  final DanceFilter child;
}

/// The local full-text scope. [omni] preserves the historical canonical
/// cross-field search and adds a raw-title fallback; [title] matches the
/// title column and the dance's other titles (`dances.alternate_titles`,
/// accents folded); [figure] restricts matching to one derived column;
/// [author] matches the
/// `authors` column and the names of the dance's interpreters, accents
/// folded.
enum FullTextScope { omni, title, author, figure }

/// Full-text search over the derived FTS5 indexes. [scope] defaults to
/// [FullTextScope.omni] so existing callers retain the historical cross-field
/// behavior. Query canonicalization and the short-prefix/long-substring
/// strategy are applied at the compiler boundary.
@immutable
class FullTextFilter extends DanceFilter {
  const FullTextFilter(this.query, {this.scope = FullTextScope.omni});

  final String query;
  final FullTextScope scope;
}

/// Dances authored by the choreographer with id [choreographerId].
@immutable
class AuthorFilter extends DanceFilter {
  const AuthorFilter(this.choreographerId);

  final String choreographerId;
}

/// Dances that cite a [PublishedSource] whose title or bibliographic author
/// contains [query] (case-insensitive substring match).
///
/// A targeted, field-scoped alternative to the bare [FullTextFilter] (which
/// also searches source text via the `dance_fts.sources` column): this leaf
/// restricts the match to the source's `title`/`author` via a subquery over
/// `dance_sources` joined to `published_sources`, mirroring how [AuthorFilter]
/// scopes to a choreographer. [query] is a plain substring (compiled to
/// `LIKE '%' || ? || '%'`), not an FTS expression — so `"` / `*` / `AND` are
/// treated literally.
@immutable
class SourceFilter extends DanceFilter {
  const SourceFilter(this.query);

  final String query;
}

/// Dances that cite the [PublishedSource] with id [sourceId]; the
/// identity-based counterpart to the text [SourceFilter].
///
/// Where [SourceFilter] does a substring match on the cited source's
/// title/author (for full-text / advanced search), this leaf matches by the
/// source's stable id via a subquery over `dance_sources` — the exact analog
/// of [AuthorFilter] scoping to a choreographer id. Used by the Collection
/// source facet, where the user picks a specific source (not free text) and an
/// id match avoids the title/author over-matching a substring query would.
@immutable
class SourceIdFilter extends DanceFilter {
  const SourceIdFilter(this.sourceId);

  final String sourceId;
}

/// Dances with at least one suggested tune whose name contains [query]
/// (case-insensitive substring match).
///
/// [query] is a plain substring (compiled to `LIKE '%' || ? || '%'`), so `%`,
/// `_` and `\` are treated literally. Case folding is SQLite's `LIKE`: ASCII
/// only, as for [SourceFilter].
///
/// One leaf tests **one** value against the dance's whole tune list; a single
/// tune entry may satisfy several leaves. The Collection Tunes facet AND-s one
/// leaf per entered value, so it means "has every one of these" — the opposite
/// of the OR-within-facet Author, Tag and Source facets.
///
/// A dance whose stored `tunes_json` cannot be decoded (`UnreadableTunes`)
/// never matches: "cannot read it" is not "has this tune", and it must not
/// raise either. See the compiler case for how that is guaranteed in SQL.
@immutable
class TunesFilter extends DanceFilter {
  const TunesFilter(this.query);

  final String query;
}

/// Dances whose meter is [meter] (ADR-006 §9.2, F3), ignoring case, accents
/// and surrounding spaces: "6/8" finds a dance stored as " 6/8". The whole
/// value must match; "6/8" does not find "6/8 and 9/8". The Collection's Meter
/// filter offers the meters the collection already has.
@immutable
class MeterFilter extends DanceFilter {
  const MeterFilter(this.meter);

  final String meter;
}

/// Dances whose key is [musicalKey] (ADR-006 §9.2, F3), matched as
/// [MeterFilter] matches a meter: "d minor" finds "D minor", and "D" does not.
@immutable
class MusicalKeyFilter extends DanceFilter {
  const MusicalKeyFilter(this.musicalKey);

  final String musicalKey;
}

/// Dances whose tempo (`Dance.tempo`, beats per minute) is from [min] to
/// [max], both included (#2969): `TempoFilter(min: 110, max: 120)`. Either
/// bound may be left out, for "at least" or "at most", but not both. A dance
/// that states no tempo never matches, as an unrated dance never matches a
/// [RatingFilter]; only an English dance can state one.
@immutable
class TempoFilter extends DanceFilter {
  const TempoFilter({this.min, this.max})
    : assert(min != null || max != null, 'TempoFilter needs a bound');

  /// The slowest tempo that matches, or `null` for no lower bound.
  final int? min;

  /// The fastest tempo that matches, or `null` for no upper bound.
  final int? max;
}

/// Dances of a given [DanceForm] (roadmap "Type": contra / ecd / square).
@immutable
class FormFilter extends DanceFilter {
  const FormFilter(this.form);

  final DanceForm form;
}

/// Dances with a given [FormationShape]. Shape only; free-text formation
/// detail is searched via [FullTextFilter].
@immutable
class FormationFilter extends DanceFilter {
  const FormationFilter(this.shape);

  final FormationShape shape;
}

/// English dances by what their formation states beyond its shape (ADR-009): a
/// dance matches when, for every field given here, it states one of the values.
///
/// A dance that stores only a shape matches by what the shape says, so a set of
/// 4 finds a four-couple longways. One that does not state a field never
/// matches a value of it, and a dance of another form never matches at all.
@immutable
class EcdSetFilter extends DanceFilter {
  const EcdSetFilter({
    this.sizes = const [],
    this.units = const [],
    this.minorSets = const [],
    this.improperCouples = const [],
    this.improperUnstated = false,
    this.beckets = const [],
  });

  final List<EcdSetSize> sizes;
  final List<EcdSetUnit> units;
  final List<EcdMinorSet> minorSets;

  /// Couples that start improper: a dance matches when any of them does.
  final List<int> improperCouples;

  /// Whether a dance that starts improper without saying which couples matches,
  /// as one more value beside [improperCouples].
  final bool improperUnstated;

  final List<EcdBecket> beckets;

  bool get isEmpty =>
      sizes.isEmpty &&
      units.isEmpty &&
      minorSets.isEmpty &&
      improperCouples.isEmpty &&
      !improperUnstated &&
      beckets.isEmpty;

  /// Whether an English dance whose formation states [fields] matches.
  bool matches(EcdFormationFields fields) =>
      (sizes.isEmpty || sizes.contains(fields.setSize)) &&
      (units.isEmpty || units.contains(fields.unit)) &&
      (minorSets.isEmpty || minorSets.contains(fields.minorSet)) &&
      (beckets.isEmpty || beckets.contains(fields.becket)) &&
      ((improperCouples.isEmpty && !improperUnstated) ||
          (improperUnstated && fields.improperUnstated) ||
          fields.improperCouples.any(improperCouples.contains));
}

/// Dances with a given [Progression].
@immutable
class ProgressionFilter extends DanceFilter {
  const ProgressionFilter(this.progression);

  final Progression progression;
}

/// Dances with a given [DanceStatus].
@immutable
class StatusFilter extends DanceFilter {
  const StatusFilter(this.status);

  final DanceStatus status;
}

/// Ordered comparison operators for a [LevelFilter]. A level's persisted
/// position defines the scale, so callers can ask for a level exactly ([eq]),
/// "that level or easier" ([lte]), or "that level or harder" ([gte]) —
/// mirroring the numeric operators of [CustomFieldOp] but as a small dedicated
/// vocabulary (`docs/design/search.md` "Future leaves").
enum LevelOp {
  /// `level = ?` (exact difficulty).
  eq,

  /// The dance's difficulty is at or below the given level (easier-or-equal).
  lte,

  /// The dance's difficulty is at or above the given level (harder-or-equal).
  gte,
}

/// Dances at a given difficulty-level ID, compared with [op] on the configured
/// ordered scale.
///
/// Dances with an **unspecified** level (`dances.level_id IS NULL`) never match
/// an ordered comparison ([LevelOp.lte]/[LevelOp.gte]) — an unspecified
/// difficulty is not a point on the scale. "Mixed level" is a separate axis: see
/// [MixedLevelFilter].
@immutable
class LevelFilter extends DanceFilter {
  const LevelFilter(this.difficultyLevelId, [this.op = LevelOp.eq]);

  final String difficultyLevelId;
  final LevelOp op;
}

/// Dances whose "mixed level" flag equals [mixed] (`dances.mixed_level`).
///
/// A separate boolean leaf rather than a point on the ordered [LevelFilter]
/// scale: a mixed-level event spans the difficulty scale, so it is modelled
/// orthogonally to keep the ordered comparisons total (mirrors
/// [Dance.mixedLevel] being distinct from [Dance.difficultyLevelId]).
@immutable
class MixedLevelFilter extends DanceFilter {
  const MixedLevelFilter(this.mixed);

  final bool mixed;
}

/// Dances whose "mixer" flag equals [mixer] (`dances.mixer`).
///
/// A separate boolean leaf for the partner-changing flag added in issue #732.
/// Modelled orthogonally to [FormationShape] — a mixer can be in any shape
/// and not every circle dance is a mixer (see [Dance.mixer]).
///
/// In the UI this filter is only ever constructed with `mixer = true`
/// (the facet is tri-state null / "show mixers only"; "show non-mixers only"
/// is not offered). `false` is valid but unused by the facet panel — the same
/// pattern [MixedLevelFilter] uses for its `mixed` field.
@immutable
class MixerFilter extends DanceFilter {
  const MixerFilter(this.mixer);

  final bool mixer;
}

/// Dances with at least one matching program slot, or with no matching slot,
/// under the supplied calling-history scope.
///
/// [callerFilter] follows the calling-history convention: null or blank means
/// all callers; a configured caller includes matching host callers and
/// programs whose host caller is null or blank. [performedOnly] restricts the
/// matching slots to those with a non-null performed timestamp.
/// [requireEventDate] restricts them to programs that have an event date. In
/// every mode an alternate slot matches only once it is marked performed
/// (`ProgramSlot.countsTowardCallingHistory`).
///
/// [venue], [since] and [currentProgramId] are scopes: each narrows the set of
/// slots those rules select, before [called] applies. So `called: false` with
/// a venue is "no counted slot at that venue", never "a slot somewhere else".
/// Every scope ANDs with the others and with the rules above.
///
/// - [venue] keeps the slots of programs at that venue, matched by
///   [VenueKey] exactly as the repeated-venues summary groups them (N1-1,
///   maintainer decision 2026-10-30).
/// - [since] keeps the slots whose recency date
///   (`callingHistoryRecencyDateSql`: the event date, else the performed
///   time, else the program's last edit; see [tracking]) is on or after it.
///   The window has no end, so a program dated next month falls in it (N1-9),
///   and a slot with no recency date falls in no window (N1-3). It must be a calendar date, `DateTime.utc(y, m, d)`, like a
///   stored event date; the compiler rejects any other value.
/// - [tracking] says which slots have a recency date at all (its
///   `recencyRequireEventDate` and `recencyRequirePerformed`). It narrows only
///   [since]; whether a slot is called is decided by [performedOnly] and
///   [requireEventDate] alone.
/// - [currentProgramId] leaves out every slot of that program, performed or
///   not (N1-6), so the program being edited never counts as its own history.
///   Collection never sets it.
@immutable
class CalledFilter extends DanceFilter {
  const CalledFilter({
    required this.called,
    this.callerFilter,
    this.performedOnly = false,
    this.requireEventDate = false,
    this.venue,
    this.since,
    this.currentProgramId,
    this.tracking = CallingHistoryTracking.defaults,
  });

  final bool called;
  final String? callerFilter;
  final bool performedOnly;
  final bool requireEventDate;
  final VenueKey? venue;
  final DateTime? since;
  final String? currentProgramId;
  final CallingHistoryTracking tracking;
}

/// Which venue a program was at, as calling history groups programs: by the
/// linked venue record when there is one, and otherwise by the program's typed
/// venue, folded by `callingHistoryVenueText`.
///
/// A record key never matches a typed one, even when the names agree: a typed
/// "Grange" and a record named "Grange" are two venues until the old programs
/// are linked to the record (GIG-7 = (b), maintainer decision 2026-10-29;
/// N1-1). Two records with the same name are two venues as well, because
/// venues have no natural key in sync.
///
/// [storageKey] is the summary's string form: `id:<venueId>` or
/// `text:<folded venue>`.
@immutable
class VenueKey {
  /// The key of programs linked to the venue record [venueId].
  const VenueKey.record(String this.venueId) : typedVenue = null;

  /// The key of programs with no linked record whose typed venue folds to the
  /// same text as [venue]. Throws [ArgumentError] for a blank [venue], which
  /// has no key.
  factory VenueKey.typed(String venue) {
    final folded = callingHistoryVenueText(venue);
    if (folded == null) {
      throw ArgumentError.value(venue, 'venue', 'must not be blank');
    }
    return VenueKey._typed(folded);
  }

  const VenueKey._typed(String this.typedVenue) : venueId = null;

  /// The key a [storageKey] string names, or null when it is not one: no
  /// `id:`/`text:` prefix, a blank rest, or a `text:` rest that is not already
  /// folded (a stored key is always folded, so one that is not was not written
  /// by [storageKey]). Never throws.
  static VenueKey? fromStorageKey(String key) {
    if (key.startsWith('id:')) {
      final id = key.substring(3);
      return id.trim().isEmpty || id != id.trim() ? null : VenueKey.record(id);
    }
    if (key.startsWith('text:')) {
      final text = key.substring(5);
      if (callingHistoryVenueText(text) != text) return null;
      return VenueKey._typed(text);
    }
    return null;
  }

  /// The key of a program with this linked [venueId] and typed [venue], or
  /// null when it has neither. A linked record wins over the typed text.
  static VenueKey? forProgram({String? venueId, String? venue}) {
    if (venueId != null) return VenueKey.record(venueId);
    final folded = callingHistoryVenueText(venue);
    return folded == null ? null : VenueKey._typed(folded);
  }

  /// The linked venue record's id, for a record key.
  final String? venueId;

  /// The folded typed venue, for a typed key.
  final String? typedVenue;

  String get storageKey => venueId != null ? 'id:$venueId' : 'text:$typedVenue';

  @override
  bool operator ==(Object other) =>
      other is VenueKey &&
      other.venueId == venueId &&
      other.typedVenue == typedVenue;

  @override
  int get hashCode => Object.hash(venueId, typedVenue);

  @override
  String toString() => 'VenueKey($storageKey)';
}

/// Dances whose curatorial rating is **at least** [minimum] (`rating >= N`) on
/// the closed `1..5` scale.
///
/// A minimum-rating floor (mirrors [LevelFilter]'s ordered `gte`): "show me
/// dances I rated [minimum] stars or better". Unrated dances (`dances.rating
/// IS NULL`) never match — a NULL rating is not a point on the scale, so the
/// SQL `rating >= ?` comparison against NULL is not-true (excluded).
///
/// [minimum] must be on the `1..5` scale (asserted at construction, mirroring
/// how [Dance.rating] validates its own range): an out-of-range floor is
/// meaningless — `0` would match every rated dance and `6` none — so it is a
/// caller bug, not a valid query. The [FilterCompiler] re-checks defensively.
@immutable
class RatingFilter extends DanceFilter {
  const RatingFilter(this.minimum)
    : assert(minimum >= 1 && minimum <= 5, 'RatingFilter.minimum must be 1..5');

  final int minimum;
}

/// Dances tagged with the tag id [tagId].
@immutable
class TagFilter extends DanceFilter {
  const TagFilter(this.tagId);

  final String tagId;
}

/// Dances with **no live tag** — the complement of "has any tag".
///
/// "Live" is the same rule [TagFilter] applies: a `dance_tags` row only counts
/// when its `tags` row is not soft-deleted. Deleting a tag leaves its join rows
/// in place (so a revived tag comes back with its dances), which means a dance
/// whose only tag was deleted has a join row yet shows no tag on its card; this
/// leaf treats it as untagged, matching what the card shows.
///
/// Compiles to `id NOT IN (SELECT dt.dance_id FROM dance_tags dt JOIN tags t …
/// WHERE t.deleted_at IS NULL)`. (`NOT IN` is safe here because
/// `dance_tags.dance_id` is `NOT NULL`, part of the primary key, so the
/// subquery never yields a NULL to trip up `NOT IN` — the same argument
/// [FigureFilter] makes.)
///
/// The Collection Tags facet OR-s this with any selected [TagFilter]s: it is
/// one more member of that facet, not a separate facet.
@immutable
class UntaggedFilter extends DanceFilter {
  const UntaggedFilter();
}

/// Comparison operators for a [CustomFieldFilter], typed by the field's
/// [CustomFieldType]. Illegal `(type, op)` pairings are rejected when the
/// filter is constructed (see [CustomFieldFilter]) and again, defensively,
/// at compile time.
enum CustomFieldOp {
  /// text: `value_text LIKE '%' || ? || '%'`.
  contains,

  /// text: `value_text = ?`.
  equals,

  /// number: `value_num = ?`.
  eq,

  /// number: `value_num < ?`.
  lt,

  /// number: `value_num > ?`.
  gt,

  /// number: `value_num BETWEEN ? AND ?` (inclusive).
  between,

  /// boolean: `value_num = ?` (1/0); choice: `value_text = ?`.
  is_,

  /// choice: `value_text IN (?, ?, …)`.
  in_,
}

/// The operators legal for each [CustomFieldType] (`docs/design/search.md`).
const Map<CustomFieldType, Set<CustomFieldOp>> customFieldOpsByType = {
  CustomFieldType.text: {CustomFieldOp.contains, CustomFieldOp.equals},
  CustomFieldType.number: {
    CustomFieldOp.eq,
    CustomFieldOp.lt,
    CustomFieldOp.gt,
    CustomFieldOp.between,
  },
  CustomFieldType.boolean: {CustomFieldOp.is_},
  CustomFieldType.choice: {CustomFieldOp.is_, CustomFieldOp.in_},
};

/// A custom-field predicate. Built against the field's [CustomFieldDef] so the
/// `(type, op, value)` triple is validated at construction — an illegal
/// operator for the field type, or a value whose shape doesn't match the
/// operator, throws [ArgumentError].
///
/// - `between` requires a two-element `[lo, hi]` list of numbers.
/// - `in_` requires a non-empty `List<String>`.
/// - `is_` on a boolean field requires a `bool`; on a choice field a `String`.
@immutable
class CustomFieldFilter extends DanceFilter {
  CustomFieldFilter(CustomFieldDef def, this.op, Object? value)
    : fieldId = def.id,
      fieldType = def.type,
      // Snapshot list values so a later caller mutation can't slip a
      // different shape past validation into the compiler.
      value = value is List ? List<Object?>.unmodifiable(value) : value {
    final legal = customFieldOpsByType[def.type] ?? const {};
    if (!legal.contains(op)) {
      throw ArgumentError.value(
        op,
        'op',
        'operator ${op.name} is not valid for a ${def.type.name} field '
            '"${def.key}"',
      );
    }
    _validateValueShape(def, op, this.value);
  }

  final String fieldId;
  final CustomFieldType fieldType;
  final CustomFieldOp op;
  final Object? value;

  static void _validateValueShape(
    CustomFieldDef def,
    CustomFieldOp op,
    Object? value,
  ) {
    switch (op) {
      case CustomFieldOp.between:
        if (value is! List ||
            value.length != 2 ||
            value.any((v) => v is! num)) {
          throw ArgumentError.value(
            value,
            'value',
            'between requires a [lo, hi] list of two numbers',
          );
        }
      case CustomFieldOp.in_:
        if (value is! List || value.isEmpty || value.any((v) => v is! String)) {
          throw ArgumentError.value(
            value,
            'value',
            'in requires a non-empty list of choice strings',
          );
        }
      case CustomFieldOp.eq:
      case CustomFieldOp.lt:
      case CustomFieldOp.gt:
        if (value is! num) {
          throw ArgumentError.value(
            value,
            'value',
            '${op.name} requires a number',
          );
        }
      case CustomFieldOp.is_:
        if (def.type == CustomFieldType.boolean && value is! bool) {
          throw ArgumentError.value(
            value,
            'value',
            'is on a boolean field requires a bool',
          );
        }
        if (def.type == CustomFieldType.choice && value is! String) {
          throw ArgumentError.value(
            value,
            'value',
            'is on a choice field requires a String',
          );
        }
      case CustomFieldOp.contains:
      case CustomFieldOp.equals:
        if (value is! String) {
          throw ArgumentError.value(
            value,
            'value',
            '${op.name} requires a String',
          );
        }
    }
  }
}

/// A structural predicate: the dance has a figure matching [query]
/// ("some `dance_figures` row of the dance satisfies this figure query").
///
/// Sugar for the common case is [FigureFilter.leaf]. When [query] is a
/// top-level [FigureNot], the predicate compiles to
/// `id NOT IN (SELECT dance_id FROM dance_figures …)` — "the dance has **no**
/// figure matching" — per the confirmed `Not` semantics. (`NOT IN` is safe
/// here because `dance_figures.dance_id` is `NOT NULL`, part of the primary
/// key, so the subquery never yields a NULL to trip up `NOT IN`.)
@immutable
class FigureFilter extends DanceFilter {
  const FigureFilter(this.query);

  /// Convenience for a single [FigureLeaf].
  FigureFilter.leaf(
    String move, {
    Map<String, Object?> params = const {},
    String? section,
  }) : query = FigureLeaf(move, params: params, section: section);

  final FigureQuery query;
}

/// Sequence: a figure matching [after] **immediately follows** a figure
/// matching [before], as in ContraDB's `then`. The dance is read as a loop, so
/// the first figure follows the last: a dance that opens and closes with an
/// allemande matches `Then(allemande, allemande)`, and a dance of a single
/// figure matches `Then(X, X)` for a figure X that satisfies both sides, as
/// ContraDB's does (the figure follows itself). Figures are compared by
/// `group_idx`, the next group after `before`'s (else the first), so two
/// concurrent sides of one `meanwhile` container — which share a group — are
/// never one-after-the-other (#748), and a figure between the two stops a
/// match. Operands are [FigureQuery] only — metadata leaves and nested
/// [ThenFilter] have no per-position meaning and are excluded by the type.
@immutable
class ThenFilter extends DanceFilter {
  const ThenFilter(this.before, this.after);

  final FigureQuery before;
  final FigureQuery after;
}

/// The operand grammar for [ThenFilter] and the reusable shape of a
/// structural predicate. Deliberately narrower than [DanceFilter]: it only
/// composes constraints evaluated **per `dance_figures` row**.
@immutable
sealed class FigureQuery {
  const FigureQuery();
}

/// A single figure constraint: a figure whose canonical [move] matches, with
/// optional [params] (compared via `json_extract` natural typing) and an
/// optional derived phrase [section] label (e.g. `'B1'`).
///
/// Param keys must be well-formed identifiers (`^[A-Za-z_][A-Za-z0-9_]*$`) —
/// they are interpolated into the JSON path and so cannot be bound; an
/// invalid key throws [ArgumentError] at construction.
@immutable
class FigureLeaf extends FigureQuery {
  FigureLeaf(this.move, {Map<String, Object?> params = const {}, this.section})
    : params = Map.unmodifiable(params) {
    for (final key in this.params.keys) {
      if (!_paramKeyPattern.hasMatch(key)) {
        throw ArgumentError.value(
          key,
          'params key',
          'must match ${_paramKeyPattern.pattern}',
        );
      }
    }
  }

  static final RegExp _paramKeyPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  final String move;
  final Map<String, Object?> params;
  final String? section;
}

/// All of [children] match the **same** figure row (`AND` of clauses).
@immutable
class FigureAnd extends FigureQuery {
  const FigureAnd(this.children);

  final List<FigureQuery> children;
}

/// Any figure at all: it matches every figure row, so a dance matches it when
/// it has at least one figure, and `Then(anyFigure, x)` is "x, after whatever
/// figure comes before it". It is the empty [FigureAnd] (no clause to fail),
/// which the compiler already reads as true.
///
/// ContraDB's filter language has the same thing, `["figure", "*"]`, and
/// starts a `then` with it on both sides.
const FigureQuery anyFigure = FigureAnd([]);

/// Any of [children] matches the **same** figure row (`OR` of clauses).
@immutable
class FigureOr extends FigureQuery {
  const FigureOr(this.children);

  final List<FigureQuery> children;
}

/// This figure row does **not** match [child] (`NOT` of a clause).
@immutable
class FigureNot extends FigureQuery {
  const FigureNot(this.child);

  final FigureQuery child;
}
